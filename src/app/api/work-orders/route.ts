import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { Prisma, AssetIssueStatus, WorkOrderStatus } from '@prisma/client'
import { ordersForAsset } from '@/lib/work-orders/asset-scope'
import { parseSchedule, WorkOrderScheduleError } from '@/lib/work-orders/schedule'
import { descriptionFields, workOrderTitle, WorkOrderFieldError } from '@/lib/work-orders/fields'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'

 async function GETHandler(request: NextRequest) {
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

    const { searchParams } = new URL(request.url)
    if (searchParams.get('view') === 'issue-targets') {
      const assetId = searchParams.get('assetId')
      if (!assetId) return NextResponse.json({ error: 'Choose an asset.' }, { status: 400 })
      const orders = await prisma.workOrder.findMany({
        where: { assetId, companyId: user.companyId, status: { in: ['SCHEDULED', 'IN_PROGRESS'] } },
        select: { id: true, title: true, status: true, scheduledDate: true, issues: { select: { issueId: true } } },
        orderBy: [{ createdAt: 'desc' }, { id: 'asc' }]
      })
      return NextResponse.json(orders)
    }
    const assetId = searchParams.get('assetId')
    const status = searchParams.get('status')

    const whereClause: Prisma.WorkOrderWhereInput = { companyId: user.companyId, ...(assetId ? ordersForAsset(assetId) : {}) }
    if (status) {
      if (!Object.hasOwn(WorkOrderStatus, status)) {
        return NextResponse.json({ error: 'Invalid work order status.' }, { status: 400 })
      }
      whereClause.status = WorkOrderStatus[status as keyof typeof WorkOrderStatus]
    }

    const workOrders = await prisma.workOrder.findMany({
      where: whereClause,
      include: {
        asset: { select: { id: true, name: true, equipmentId: true } },
        assignedTo: { select: { id: true, firstName: true, lastName: true } },
        createdBy: { select: { id: true, firstName: true, lastName: true } },
        issues: {
          include: {
            issue: { select: { id: true, title: true, urgency: true, status: true, assetId: true, asset: { select: { id: true, name: true, equipmentId: true } } } }
          }
        },
        _count: { select: { comments: true, attachments: true } }
      },
      orderBy: { createdAt: 'desc' }
    })

    return NextResponse.json(workOrders)
  } catch (error) {
    console.error('Error fetching work orders:', error)
    return NextResponse.json({ error: 'Failed to fetch work orders' }, { status: 500 })
  }
}

class IssueSelectionChanged extends Error {}

 async function POSTHandler(request: NextRequest) {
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

    const body = await request.json()
    const {
      assetId, title, description, scheduledDate, scheduledEndDate, estimatedDuration, actualDuration, estimatedCost, actualCost, assignedToId, issueIds
    } = body

    if (issueIds !== undefined && (!Array.isArray(issueIds) || issueIds.some(id => typeof id !== 'string' || !id))) {
      return NextResponse.json({ error: 'Invalid issue selection' }, { status: 400 })
    }
    const selectedIds = [...new Set<string>(issueIds)]
    const reviewed = body.reviewedStatuses ?? {}
    if (typeof reviewed !== 'object' || Array.isArray(reviewed) ||
        Object.entries(reviewed).some(([id, status]) => !selectedIds.includes(id) || !Object.values(AssetIssueStatus).includes(status as AssetIssueStatus))) {
      return NextResponse.json({ error: 'Invalid reviewed issue selection.' }, { status: 400 })
    }
    const schedule = parseSchedule(scheduledDate, scheduledEndDate)
    const notes = descriptionFields(description, body.descriptionFormat)
    // Older clients supplied only issue IDs. A single asset can be inferred from
    // the first issue because the transaction checks every selection against it.
    let selectedAssetId = assetId
    if (assetId === undefined && selectedIds.length) {
      const issue = await prisma.assetIssue.findFirst({
        where: { id: selectedIds[0], asset: { companyId: user.companyId } },
        select: { assetId: true }
      })
      selectedAssetId = issue?.assetId
    }
    if (!selectedAssetId || typeof selectedAssetId !== 'string') {
      return NextResponse.json({ error: 'Select an asset' }, { status: 400 })
    }
    const asset = await prisma.asset.findFirst({
      where: { id: selectedAssetId, companyId: user.companyId },
      select: { id: true, name: true, equipmentId: true }
    })
    if (!asset) return NextResponse.json({ error: 'Asset not found' }, { status: 404 })

    if (assignedToId) {
      const assignee = await prisma.user.findFirst({
        where: { id: assignedToId, companyId: user.companyId }
      })
      if (!assignee) {
        return NextResponse.json({ error: 'Assigned user not found' }, { status: 404 })
      }
    }

    const workOrder = await prisma.$transaction(async tx => {
      if (selectedIds.length) {
        // Normal creation claims open issues. The triage table can also include
        // explicitly reviewed issues, provided their status still matches.
        const rows = await tx.$queryRaw<{ id: string; status: AssetIssueStatus }[]>`
          SELECT id, status FROM "AssetIssue" WHERE "assetId" = ${asset.id}
          AND id IN (${Prisma.join(selectedIds)}) ORDER BY id FOR UPDATE
        `
        if (rows.length !== selectedIds.length || rows.some(row => row.status !== (reviewed[row.id] ?? 'OPEN'))) {
          throw new IssueSelectionChanged()
        }
        await tx.assetIssue.updateMany({
          where: { id: { in: selectedIds }, assetId: asset.id, status: 'OPEN' },
          data: { status: 'IN_PROGRESS' }
        })
      }

      return tx.workOrder.create({
        data: {
          companyId: user.companyId,
          assetId: asset.id,
          title: workOrderTitle(title, asset),
          ...notes,
          ...schedule,
          estimatedDuration: estimatedDuration ?? null,
          actualDuration: actualDuration ?? null,
          estimatedCost: estimatedCost ?? null,
          actualCost: actualCost ?? null,
          assignedToId: assignedToId || null,
          createdById: user.id,
          issues: { create: selectedIds.map((issueId, position) => ({ issueId, position })) }
        },
        include: {
          asset: { select: { id: true, name: true } },
          assignedTo: { select: { id: true, firstName: true, lastName: true } },
          createdBy: { select: { id: true, firstName: true, lastName: true } },
          issues: {
            include: {
              issue: { select: { id: true, title: true, urgency: true, status: true, asset: { select: { id: true, name: true } } } }
            }
          }
        }
      })
    })

    return NextResponse.json(workOrder, { status: 201 })
  } catch (error) {
    if (error instanceof IssueSelectionChanged) {
      return NextResponse.json({ error: 'The selected issues changed. Review the selection and try again.' }, { status: 409 })
    }
    if (error instanceof WorkOrderScheduleError || error instanceof WorkOrderFieldError) {
      return NextResponse.json({ error: error.message }, { status: 400 })
    }
    console.error('Error creating work order:', error)
    return NextResponse.json({ error: 'Failed to create work order' }, { status: 500 })
  }
}


export const GET = auditedRoute('/api/work-orders', 'GET', GETHandler)
export const POST = auditedRoute('/api/work-orders', 'POST', POSTHandler)
