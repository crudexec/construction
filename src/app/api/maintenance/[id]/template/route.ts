import { NextRequest, NextResponse } from 'next/server'
import { validateUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { applyTasks, lockMaintenanceSchedule, saveTasks } from '@/lib/maintenance/template'
import { IssueLinkError } from '@/lib/work-orders/issue-links'

type Params = { params: Promise<{ id: string }> }

async function update(request: NextRequest, context: Params) {
  try {
    const token = request.headers.get('authorization')?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value
    const user = token && await validateUser(token)
    if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    const { id } = await context.params
    const body = await request.json()
    const result = await prisma.$transaction(async tx => {
      const schedule = await lockMaintenanceSchedule(tx, id, user.companyId)
      if (body?.version !== schedule.updatedAt.toISOString() || body?.cycle !== schedule.cycle) {
        throw new IssueLinkError('The schedule changed. Reload it and review your selections.', 409)
      }
      if (request.method === 'PATCH') {
        await saveTasks(tx, schedule, body.tasks)
        return { saved: true }
      }
      return applyTasks(tx, schedule, user, body)
    })
    return NextResponse.json(result)
  } catch (error) {
    if (error instanceof SyntaxError) return NextResponse.json({ error: 'Invalid request body.' }, { status: 400 })
    if (error instanceof IssueLinkError) return NextResponse.json({ error: error.message }, { status: error.status })
    console.error('Error updating maintenance template:', error)
    return NextResponse.json({ error: 'Could not update maintenance template.' }, { status: 500 })
  }
}

export { update as PATCH, update as POST }
