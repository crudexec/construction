import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { lockMaintenanceSchedule } from '@/lib/maintenance/template'
import { IssueLinkError } from '@/lib/work-orders/issue-links'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'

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

    const body = await request.json()
    const { performedDate, cost, description, notes, performedById } = body

    // Validate performed by user if provided
    const actualPerformerId = performedById || user.id
    if (performedById && performedById !== user.id) {
      const performer = await prisma.user.findFirst({
        where: {
          id: performedById,
          companyId: user.companyId
        }
      })

      if (!performer) {
        return NextResponse.json(
          { error: 'Performer not found' },
          { status: 404 }
        )
      }
    }

    const completedAt = performedDate ? new Date(performedDate) : new Date()
    if (!Number.isFinite(completedAt.getTime())) return NextResponse.json({ error: 'Enter a valid completion date.' }, { status: 400 })
    const result = await prisma.$transaction(async tx => {
      const schedule = await lockMaintenanceSchedule(tx, id, user.companyId)
      if (!schedule.isActive || (body.cycle !== undefined && schedule.cycle !== body.cycle)) {
        throw new IssueLinkError('This occurrence is already complete.', 409)
      }
      const record = await tx.maintenanceRecord.create({
        data: { assetId: schedule.assetId, scheduleId: id, title: schedule.title, performedDate: completedAt,
          cost: cost ?? null, description: description || null, notes: notes || null, performedById: actualPerformerId },
        include: { performedBy: { select: { id: true, firstName: true, lastName: true } }, schedule: { select: { id: true, title: true } } }
      })
      const recurring = schedule.type === 'RECURRING'
      const nextDueDate = new Date(completedAt)
      if (recurring && schedule.intervalDays) nextDueDate.setUTCDate(nextDueDate.getUTCDate() + schedule.intervalDays)
      await tx.maintenanceSchedule.update({ where: { id }, data: {
        lastCompletedDate: completedAt, cycle: { increment: 1 }, ...(recurring ? { nextDueDate } : { isActive: false })
      } })
      const asset = await tx.asset.findUniqueOrThrow({ where: { id: schedule.assetId }, select: { currentAssigneeId: true } })
      await tx.asset.updateMany({ where: { id: schedule.assetId, status: 'UNDER_MAINTENANCE' },
        data: { status: asset.currentAssigneeId ? 'IN_USE' : 'AVAILABLE' } })
      return { message: 'Maintenance completed successfully', record, nextDueDate: recurring ? nextDueDate : null }
    })
    return NextResponse.json(result)

  } catch (error) {
    if (error instanceof IssueLinkError) return NextResponse.json({ error: error.message }, { status: error.status })
    console.error('Error completing maintenance:', error)
    return NextResponse.json(
      { error: 'Failed to complete maintenance' },
      { status: 500 }
    )
  }
}


export const POST = auditedRoute('/api/maintenance/[id]/complete', 'POST', POSTHandler)
