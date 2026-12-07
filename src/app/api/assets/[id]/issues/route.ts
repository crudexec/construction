import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'
import { meterContext } from '@/lib/assets/context'

import { appendIssueLinks, IssueLinkError, lockWorkOrder } from '@/lib/work-orders/issue-links'

const VALID_URGENCIES = ['LOW', 'MEDIUM', 'HIGH', 'URGENT']
const VALID_METER_TYPES = ['HOURS', 'MILES']
const VALID_STATUSES = ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED']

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
    const { searchParams } = new URL(request.url)
    const status = searchParams.get('status')

    const asset = await prisma.asset.findFirst({
      where: { id, companyId: user.companyId }
    })

    if (!asset) {
      return NextResponse.json({ error: 'Asset not found' }, { status: 404 })
    }

    const whereClause: any = { assetId: id }
    if (status) {
      whereClause.status = status
    }

    const issues = await prisma.assetIssue.findMany({
      where: whereClause,
      include: {
        reportedBy: { select: { id: true, firstName: true, lastName: true } },
        resolvedBy: { select: { id: true, firstName: true, lastName: true } },
        meterReading: { select: { id: true, readingType: true, value: true, recordedAt: true } },
        _count: { select: { comments: true } }
      },
      orderBy: { createdAt: 'desc' }
    })

    return NextResponse.json(issues)
  } catch (error) {
    console.error('Error fetching asset issues:', error)
    return NextResponse.json({ error: 'Failed to fetch asset issues' }, { status: 500 })
  }
}

 async function POSTHandler(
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

    const asset = await prisma.asset.findFirst({
      where: { id, companyId: user.companyId }
    })

    if (!asset) {
      return NextResponse.json({ error: 'Asset not found' }, { status: 404 })
    }

    const body = await request.json()
    const { title, description, status, urgency, meterReadingType, meterReadingValue } = body

    if (typeof title !== 'string' || !title.trim()) {
      return NextResponse.json({ error: 'Title is required' }, { status: 400 })
    }

    if (urgency && !VALID_URGENCIES.includes(urgency)) {
      return NextResponse.json({ error: 'Invalid urgency' }, { status: 400 })
    }

    if (status && !VALID_STATUSES.includes(status)) {
      return NextResponse.json({ error: 'Invalid status' }, { status: 400 })
    }

    if (meterReadingType && !VALID_METER_TYPES.includes(meterReadingType)) {
      return NextResponse.json({ error: 'Invalid meter reading type' }, { status: 400 })
    }

    if (meterReadingType && (meterReadingValue === undefined || meterReadingValue === null || meterReadingValue === '')) {
      return NextResponse.json({ error: 'Meter reading value is required when a reading type is provided' }, { status: 400 })
    }

    const { workOrderId, clientIssueId } = body
    if ((workOrderId !== undefined && (typeof workOrderId !== 'string' || !workOrderId)) ||
        (clientIssueId !== undefined && (typeof clientIssueId !== 'string' || !/^[0-9a-f-]{36}$/i.test(clientIssueId)))) {
      return NextResponse.json({ error: 'Invalid work order or issue ID.' }, { status: 400 })
    }
    const issue = await prisma.$transaction(async tx => {
      if (workOrderId) {
        const order = await lockWorkOrder(tx, workOrderId, user.companyId)
        if (order.assetId !== id) throw new IssueLinkError('Choose the asset assigned to this work order.', 400)
        if (clientIssueId) {
          const previous = await tx.assetIssue.findFirst({
            where: { id: clientIssueId, assetId: id, reportedById: user.id, workOrders: { some: { workOrderId } } }
          })
          if (previous) return previous
        }
      }
      let meterReadingId: string | undefined
      if (meterReadingType) {
        const meterReading = await tx.assetMeterReading.create({
          data: {
            ...await meterContext(tx, id, user.companyId),
            assetId: id,
            readingType: meterReadingType,
            value: Number(meterReadingValue),
            recordedById: user.id,
            notes: 'Recorded automatically when issue was logged'
          }
        })
        meterReadingId = meterReading.id
      }

      const issue = await tx.assetIssue.create({
        data: {
          ...(workOrderId && clientIssueId ? { id: clientIssueId } : {}),
          assetId: id,
          title: title.trim(),
          description: description || null,
          status: workOrderId ? 'IN_PROGRESS' : status || 'OPEN',
          urgency: urgency || 'MEDIUM',
          meterReadingId,
          reportedById: user.id
        },
        include: {
          reportedBy: { select: { id: true, firstName: true, lastName: true } },
          meterReading: { select: { id: true, readingType: true, value: true, recordedAt: true } }
        }
      })

      if (workOrderId) await appendIssueLinks(tx, workOrderId, [issue.id])

      const notificationSetting = await tx.assetIssueNotificationSetting.upsert({
        where: { companyId: user.companyId },
        update: {},
        create: { companyId: user.companyId }
      })

      const recipientFilters = []
      if (notificationSetting.notifyAdmins) {
        recipientFilters.push({ role: 'ADMIN' as const })
      }
      if (notificationSetting.notifyStaff) {
        recipientFilters.push({ role: 'STAFF' as const })
      }
      if (notificationSetting.recipientUserIds.length > 0) {
        recipientFilters.push({ id: { in: notificationSetting.recipientUserIds } })
      }

      if (recipientFilters.length > 0) {
        const recipients = await tx.user.findMany({
          where: {
            companyId: user.companyId,
            isActive: true,
            OR: recipientFilters
          },
          select: { id: true }
        })

        await tx.notification.createMany({
          data: recipients.filter(recipient => recipient.id !== user.id).map(recipient => ({
            type: 'asset_issue',
            title: 'New Equipment Issue',
            message: `${user.firstName} ${user.lastName} reported an issue on "${asset.name}": ${title}`,
            userId: recipient.id,
            metadata: JSON.stringify({ assetId: id, issueId: issue.id })
          }))
        })
      }

      return issue
    })
    return NextResponse.json(issue, { status: 201 })
  } catch (error) {
    if (error instanceof IssueLinkError) return NextResponse.json({ error: error.message }, { status: error.status })
    console.error('Error creating asset issue:', error)
    return NextResponse.json({ error: 'Failed to create asset issue' }, { status: 500 })
  }
}


export const GET = auditedRoute('/api/assets/[id]/issues', 'GET', GETHandler)
export const POST = auditedRoute('/api/assets/[id]/issues', 'POST', POSTHandler)
