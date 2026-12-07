import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { parseTasks, taskOrder } from '@/lib/maintenance/template'
import { IssueLinkError } from '@/lib/work-orders/issue-links'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'

// Get maintenance schedules and records for an asset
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

    // Verify asset exists and belongs to user's company
    const asset = await prisma.asset.findFirst({
      where: {
        id,
        companyId: user.companyId
      }
    })

    if (!asset) {
      return NextResponse.json({ error: 'Asset not found' }, { status: 404 })
    }

    const [importedRecords, schedules, records] = await Promise.all([
      prisma.assetServiceEntry.findMany({ where: { assetId: id }, include: { workOrder: { select: { id: true, title: true } } }, orderBy: [{ performedDate: 'desc' }, { id: 'asc' }] }),
      prisma.maintenanceSchedule.findMany({
        where: { assetId: id },
        orderBy: { nextDueDate: 'asc' },
        include: { tasks: { orderBy: taskOrder } }
      }),
      prisma.maintenanceRecord.findMany({
        where: { assetId: id },
        include: {
          performedBy: {
            select: {
              id: true,
              firstName: true,
              lastName: true
            }
          },
          schedule: {
            select: {
              id: true,
              title: true
            }
          }
        },
        orderBy: [{ performedDate: 'desc' }, { id: 'asc' }],
        take: request.nextUrl.searchParams.get('history') === 'all' ? undefined : 20
      })
    ])

    const applied = schedules.length ? await prisma.assetIssue.findMany({
      where: { assetId: id, OR: schedules.map(s => ({ maintenanceTask: { scheduleId: s.id }, maintenanceCycle: s.cycle })) },
      select: { id: true, maintenanceTaskId: true }
    }) : []
    const issuesByTask = new Map(applied.map(issue => [issue.maintenanceTaskId, issue.id]))
    return NextResponse.json({ schedules: schedules.map(s => ({ ...s,
      tasks: s.tasks.map(task => ({ ...task, issueId: issuesByTask.get(task.id) ?? null }))
    })), records, importedRecords })

  } catch (error) {
    console.error('Error fetching maintenance data:', error)
    return NextResponse.json(
      { error: 'Failed to fetch maintenance data' },
      { status: 500 }
    )
  }
}

// Create a new maintenance schedule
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

    // Verify asset exists and belongs to user's company
    const asset = await prisma.asset.findFirst({
      where: {
        id,
        companyId: user.companyId
      }
    })

    if (!asset) {
      return NextResponse.json({ error: 'Asset not found' }, { status: 404 })
    }

    const body = await request.json()
    const { title, description, type, intervalDays, nextDueDate, alertUserIds, estimatedCost, assignedToId } = body

    if (typeof title !== 'string' || !title.trim()) {
      return NextResponse.json(
        { error: 'Title is required' },
        { status: 400 }
      )
    }

    if (!type || !['ONE_TIME', 'RECURRING'].includes(type)) {
      return NextResponse.json(
        { error: 'Valid type is required (ONE_TIME or RECURRING)' },
        { status: 400 }
      )
    }

    if (type === 'RECURRING' && (!Number.isInteger(intervalDays) || intervalDays < 1)) {
      return NextResponse.json(
        { error: 'Interval days is required for recurring schedules' },
        { status: 400 }
      )
    }

    if (!nextDueDate || !Number.isFinite(new Date(nextDueDate).getTime())) {
      return NextResponse.json(
        { error: 'Next due date is required' },
        { status: 400 }
      )
    }

    // Validate alert user IDs if provided
    if (alertUserIds && alertUserIds.length > 0) {
      const validUsers = await prisma.user.findMany({
        where: {
          id: { in: alertUserIds },
          companyId: user.companyId
        },
        select: { id: true }
      })

      if (validUsers.length !== alertUserIds.length) {
        return NextResponse.json(
          { error: 'One or more alert users not found' },
          { status: 404 }
        )
      }
    }

    if (assignedToId) {
      const assignee = await prisma.user.findFirst({
        where: { id: assignedToId, companyId: user.companyId }
      })
      if (!assignee) {
        return NextResponse.json({ error: 'Assigned user not found' }, { status: 404 })
      }
    }

    const tasks = parseTasks(body.tasks === undefined ? [{ title, description }] : body.tasks)
    const schedule = await prisma.maintenanceSchedule.create({
      data: {
        assetId: id,
        title: title.trim(),
        description: description || null,
        type,
        intervalDays: type === 'RECURRING' ? intervalDays : null,
        nextDueDate: new Date(nextDueDate),
        alertUserIds: alertUserIds || [],
        estimatedCost: estimatedCost ?? null,
        assignedToId: assignedToId || null,
        isActive: true,
        tasks: { create: tasks.map(({ title, description }, position) => ({ title, description, position })) }
      }
    })

    return NextResponse.json(schedule, { status: 201 })

  } catch (error) {
    if (error instanceof IssueLinkError) return NextResponse.json({ error: error.message }, { status: error.status })
    console.error('Error creating maintenance schedule:', error)
    return NextResponse.json(
      { error: 'Failed to create maintenance schedule' },
      { status: 500 }
    )
  }
}


export const GET = auditedRoute('/api/assets/[id]/maintenance', 'GET', GETHandler)
export const POST = auditedRoute('/api/assets/[id]/maintenance', 'POST', POSTHandler)
