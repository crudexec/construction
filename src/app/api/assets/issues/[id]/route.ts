import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { Prisma } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'

const VALID_STATUSES = ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED']
const VALID_URGENCIES = ['LOW', 'MEDIUM', 'HIGH', 'URGENT']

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

    const issue = await prisma.assetIssue.findFirst({
      where: { id, asset: { companyId: user.companyId } },
      include: {
        asset: { select: { id: true, name: true } },
        reportedBy: { select: { id: true, firstName: true, lastName: true } },
        resolvedBy: { select: { id: true, firstName: true, lastName: true } },
        meterReading: { select: { id: true, readingType: true, value: true, recordedAt: true } },
        parts: { orderBy: [{ createdAt: 'asc' }, { id: 'asc' }] },
        comments: {
          where: { deletedAt: null },
          include: { author: { select: { id: true, firstName: true, lastName: true } } },
          orderBy: { createdAt: 'asc' }
        },
        attachments: {
          include: { uploadedBy: { select: { id: true, firstName: true, lastName: true } } },
          orderBy: { createdAt: 'desc' }
        },
        workOrders: {
          include: {
            workOrder: { select: { id: true, title: true, status: true, scheduledDate: true } }
          }
        }
      }
    })

    if (!issue) {
      return NextResponse.json({ error: 'Issue not found' }, { status: 404 })
    }

    return NextResponse.json(issue)
  } catch (error) {
    console.error('Error fetching asset issue:', error)
    return NextResponse.json({ error: 'Failed to fetch asset issue' }, { status: 500 })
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

    const existing = await prisma.assetIssue.findFirst({
      where: { id, asset: { companyId: user.companyId } }
    })

    if (!existing) {
      return NextResponse.json({ error: 'Issue not found' }, { status: 404 })
    }

    const body = await request.json()
    const { title, description, status, urgency } = body

    if (body.expectedUpdatedAt !== undefined && body.expectedUpdatedAt !== existing.updatedAt.toISOString()) {
      return NextResponse.json({ error: 'This issue changed. Reopen its details to edit the latest version.' }, { status: 409 })
    }
    if (title !== undefined && (typeof title !== 'string' || !title.trim())) {
      return NextResponse.json({ error: 'Enter an issue title.' }, { status: 400 })
    }
    if (description != null && typeof description !== 'string') {
      return NextResponse.json({ error: 'Description must be text.' }, { status: 400 })
    }
    if (status !== undefined && !VALID_STATUSES.includes(status)) {
      return NextResponse.json({ error: 'Invalid status' }, { status: 400 })
    }

    if (urgency !== undefined && !VALID_URGENCIES.includes(urgency)) {
      return NextResponse.json({ error: 'Invalid urgency' }, { status: 400 })
    }

    const becomingResolved = status && ['RESOLVED', 'CLOSED'].includes(status) && !['RESOLVED', 'CLOSED'].includes(existing.status)
    const becomingReopened = status && !['RESOLVED', 'CLOSED'].includes(status) && ['RESOLVED', 'CLOSED'].includes(existing.status)

    const reporterId = body.reportedById
    if (reporterId !== undefined && reporterId !== null && (typeof reporterId !== 'string' || !await prisma.user.findFirst({
      where: { id: reporterId, companyId: user.companyId }, select: { id: true }
    }))) return NextResponse.json({ error: 'Choose a reporter from your company.' }, { status: 400 })
    if (body.reporterName != null && typeof body.reporterName !== 'string') {
      return NextResponse.json({ error: 'Enter a reporter name.' }, { status: 400 })
    }
    const reportedAt = body.reportedAt === undefined ? undefined : new Date(body.reportedAt)
    if (reportedAt && (typeof body.reportedAt !== 'string' || !Number.isFinite(reportedAt.getTime()))) {
      return NextResponse.json({ error: 'Enter a valid reported date.' }, { status: 400 })
    }
    const reading = body.meterReading
    if (reading !== undefined && (!reading || !['HOURS', 'MILES'].includes(reading.readingType) ||
      !Number.isFinite(reading.value) || reading.value < 0)) {
      return NextResponse.json({ error: 'Enter a nonnegative meter reading in hours or miles.' }, { status: 400 })
    }

    const issue = await prisma.$transaction(async tx => {
      let meterReadingId = existing.meterReadingId
      if (meterReadingId && (reading || reportedAt)) {
        await tx.assetMeterReading.update({ where: { id: meterReadingId, assetId: existing.assetId },
          data: { ...(reading && { readingType: reading.readingType, value: reading.value }), recordedAt: reportedAt } })
      } else if (reading) {
        const meter = await tx.assetMeterReading.create({ data: {
          assetId: existing.assetId, readingType: reading.readingType, value: reading.value,
          recordedAt: reportedAt ?? existing.createdAt, recordedById: user.id,
          notes: 'Entered while correcting the issue report'
        } })
        meterReadingId = meter.id
      }
      return tx.assetIssue.update({
        where: { id, updatedAt: existing.updatedAt },
        data: {
          ...(reportedAt && { createdAt: reportedAt }),
          ...(reporterId !== undefined && { reportedById: reporterId, reporterName: reporterId ? null : body.reporterName?.trim() || null }),
          ...(meterReadingId && { meterReadingId }),
          ...(title !== undefined && { title: title.trim() }),
          ...(description !== undefined && { description }),
          ...(status !== undefined && { status }),
          ...(urgency !== undefined && { urgency }),
          ...(becomingResolved && { resolvedAt: new Date(), resolvedById: user.id }),
          ...(becomingReopened && { resolvedAt: null, resolvedById: null })
        },
        include: {
          reportedBy: { select: { id: true, firstName: true, lastName: true } },
          resolvedBy: { select: { id: true, firstName: true, lastName: true } },
          meterReading: { select: { id: true, readingType: true, value: true, recordedAt: true } }
        }
      })
    })

    return NextResponse.json(issue)
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2025') {
      return NextResponse.json({ error: 'This issue changed. Reopen its details to edit the latest version.' }, { status: 409 })
    }
    console.error('Error updating asset issue:', error)
    return NextResponse.json({ error: 'Failed to update asset issue' }, { status: 500 })
  }
}


export const GET = auditedRoute('/api/assets/issues/[id]', 'GET', GETHandler)
export const PATCH = auditedRoute('/api/assets/issues/[id]', 'PATCH', PATCHHandler)
