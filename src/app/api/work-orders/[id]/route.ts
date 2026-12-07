import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { parseSchedule, WorkOrderScheduleError } from '@/lib/work-orders/schedule'
import { Prisma } from '@prisma/client'
import { descriptionFields, workOrderTitle, WorkOrderFieldError } from '@/lib/work-orders/fields'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'

import { IssueLinkError, lockWorkOrder } from '@/lib/work-orders/issue-links'
import { activeIssuesFirst, linkOrder } from '@/lib/work-orders/issues'

const VALID_STATUSES = ['SCHEDULED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED']

 async function GETHandler(
  request: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const authHeader = request.headers.get('authorization')
    const token = authHeader?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value

    if (!token) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const user = await validateUser(token)
    if (!user) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const { id } = await params

    const workOrder = await prisma.workOrder.findFirst({
      where: { id, companyId: user.companyId },
      include: {
        asset: { select: { id: true, name: true } },
        assignedTo: { select: { id: true, firstName: true, lastName: true } },
        createdBy: { select: { id: true, firstName: true, lastName: true } },
        issues: {
          orderBy: linkOrder,
          include: {
            issue: {
              select: {
                id: true, title: true, description: true, urgency: true, status: true, updatedAt: true,
                createdAt: true, reportedById: true, reporterName: true,
                reportedBy: { select: { id: true, firstName: true, lastName: true } },
                meterReading: { select: { readingType: true, value: true } },
                parts: { orderBy: [{ createdAt: 'asc' }, { id: 'asc' }] },
                comments: {
                  where: { deletedAt: null }, orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
                  select: { id: true, content: true, createdAt: true, author: { select: { firstName: true, lastName: true } } }
                },
                asset: { select: { id: true, name: true } }
              }
            }
          }
        },
        importedServiceEntries: { select: { id: true, title: true, assetId: true } },
        comments: {
          where: { deletedAt: null },
          include: { author: { select: { id: true, firstName: true, lastName: true } } },
          orderBy: { createdAt: 'asc' }
        },
        attachments: { orderBy: { createdAt: 'desc' } }
      }
    })

    if (!workOrder) {
      return NextResponse.json({ error: 'Work order not found' }, { status: 404 })
    }

    return NextResponse.json({ ...workOrder, issues: activeIssuesFirst(workOrder.issues) })
  } catch (error) {
    console.error('Error fetching work order:', error)
    return NextResponse.json({ error: 'Failed to fetch work order' }, { status: 500 })
  }
}

 async function PATCHHandler(
  request: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const authHeader = request.headers.get('authorization')
    const token = authHeader?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value

    if (!token) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const user = await validateUser(token)
    if (!user) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const { id } = await params

    const existing = await prisma.workOrder.findFirst({
      where: { id, companyId: user.companyId },
      include: { asset: { select: { name: true, equipmentId: true } } }
    })

    if (!existing) {
      return NextResponse.json({ error: 'Work order not found' }, { status: 404 })
    }

    const body = await request.json()
    const {
      title, description, status, scheduledDate, scheduledEndDate,
      estimatedDuration, actualDuration, estimatedCost, actualCost, assignedToId
    } = body

    if (body.expectedUpdatedAt !== undefined && body.expectedUpdatedAt !== existing.updatedAt.toISOString()) {
      return NextResponse.json({ error: 'This order has changed. Review the latest version and try again.' }, { status: 409 })
    }
    if (status !== undefined && !VALID_STATUSES.includes(status)) {
      return NextResponse.json({ error: 'Invalid status' }, { status: 400 })
    }

    if (assignedToId) {
      const assignee = await prisma.user.findFirst({
        where: { id: assignedToId, companyId: user.companyId }
      })
      if (!assignee) {
        return NextResponse.json({ error: 'Assigned user not found' }, { status: 404 })
      }
    }

    const schedule = scheduledDate !== undefined || scheduledEndDate !== undefined
      ? parseSchedule(
          scheduledDate === undefined ? existing.scheduledDate?.toISOString() : scheduledDate,
          scheduledEndDate === undefined ? existing.scheduledEndDate?.toISOString() : scheduledEndDate
        )
      : undefined

    const becomingCompleted = status === 'COMPLETED' && existing.status !== 'COMPLETED'

    const workOrder = await prisma.$transaction(async tx => {
      let titleAsset = existing.asset
      if (body.assetId !== undefined) {
        if (typeof body.assetId !== 'string' || !body.assetId) throw new WorkOrderFieldError('Choose an asset.')
        const locked = await lockWorkOrder(tx, id, user.companyId)
        if (body.assetId !== locked.assetId) {
          titleAsset = await tx.asset.findFirst({ where: { id: body.assetId, companyId: user.companyId }, select: { name: true, equipmentId: true } })
          if (!titleAsset) throw new IssueLinkError('Asset not found.', 404)
          const otherIssues = { workOrderId: id, issue: { assetId: { not: body.assetId } } }
          const otherEntries = { workOrderId: id, assetId: { not: body.assetId } }
          const issues = await tx.workOrderIssue.findMany({ where: otherIssues, select: { issueId: true } })
          const entries = await tx.assetServiceEntry.findMany({ where: otherEntries, select: { id: true } })
          const reviewed = new Set(Array.isArray(body.unlinkIds) ? body.unlinkIds : [])
          if (issues.some(i => !reviewed.has(i.issueId)) || entries.some(e => !reviewed.has(e.id))) {
            throw new IssueLinkError('Review the issues and service records that belong to the previous asset before changing it.', 409)
          }
          if (issues.length) await tx.workOrderIssue.deleteMany({ where: otherIssues })
          if (entries.length) await tx.assetServiceEntry.updateMany({ where: otherEntries, data: { workOrderId: null } })
        }
      }
      const updated = await tx.workOrder.update({
        where: { id, ...(body.expectedUpdatedAt !== undefined && { updatedAt: existing.updatedAt }) },
        data: {
          ...(body.assetId !== undefined && { assetId: body.assetId }),
          ...(title !== undefined && { title: workOrderTitle(title, titleAsset) }),
          ...descriptionFields(description, body.descriptionFormat),
          ...(status !== undefined && { status }),
          ...schedule,
          ...(estimatedDuration !== undefined && { estimatedDuration }),
          ...(actualDuration !== undefined && { actualDuration }),
          ...(estimatedCost !== undefined && { estimatedCost }),
          ...(actualCost !== undefined && { actualCost }),
          ...(assignedToId !== undefined && { assignedToId: assignedToId || null }),
          ...(becomingCompleted && { completedAt: new Date() })
        },
        include: {
          assignedTo: { select: { id: true, firstName: true, lastName: true } },
          createdBy: { select: { id: true, firstName: true, lastName: true } },
          issues: { include: { issue: { select: { id: true, title: true, status: true } } } }
        }
      })

      // When a work order is completed, resolve any bundled issues still open/in-progress
      if (becomingCompleted) {
        const linkedIssueIds = updated.issues.map(wi => wi.issue.id)
        if (linkedIssueIds.length > 0) {
          await tx.assetIssue.updateMany({
            where: { id: { in: linkedIssueIds }, status: { in: ['OPEN', 'IN_PROGRESS'] } },
            data: { status: 'RESOLVED', resolvedAt: new Date(), resolvedById: user.id }
          })
        }
      }

      return updated
    })
    return NextResponse.json(workOrder)
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2025') {
      return NextResponse.json({ error: 'This order has changed. Review the latest version and try again.' }, { status: 409 })
    }
    if (error instanceof IssueLinkError) return NextResponse.json({ error: error.message }, { status: error.status })
    if (error instanceof WorkOrderScheduleError || error instanceof WorkOrderFieldError) return NextResponse.json({ error: error.message }, { status: 400 })
    console.error('Error updating work order:', error)
    return NextResponse.json({ error: 'Failed to update work order' }, { status: 500 })
  }
}

 async function DELETEHandler(
  request: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const authHeader = request.headers.get('authorization')
    const token = authHeader?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value

    if (!token) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const user = await validateUser(token)
    if (!user) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    if (user.role !== 'ADMIN') {
      return NextResponse.json({ error: 'Only admins can delete work orders' }, { status: 403 })
    }

    const { id } = await params

    const existing = await prisma.workOrder.findFirst({
      where: { id, companyId: user.companyId }
    })

    if (!existing) {
      return NextResponse.json({ error: 'Work order not found' }, { status: 404 })
    }

    if (await prisma.assetServiceEntry.count({ where: { workOrderId: id } })) {
      return NextResponse.json({ error: 'This work order has imported service history and cannot be deleted.' }, { status: 409 })
    }

    await prisma.workOrder.delete({ where: { id } })

    return NextResponse.json({ success: true })
  } catch (error) {
    console.error('Error deleting work order:', error)
    return NextResponse.json({ error: 'Failed to delete work order' }, { status: 500 })
  }
}


export const GET = auditedRoute('/api/work-orders/[id]', 'GET', GETHandler)
export const PATCH = auditedRoute('/api/work-orders/[id]', 'PATCH', PATCHHandler)
export const DELETE = auditedRoute('/api/work-orders/[id]', 'DELETE', DELETEHandler)
