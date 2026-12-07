import { Prisma } from '@prisma/client'
import { appendIssueLinks, IssueLinkError, lockWorkOrder } from '@/lib/work-orders/issue-links'
import { parseSchedule } from '@/lib/work-orders/schedule'

export const taskOrder = [{ position: 'asc' as const }, { id: 'asc' as const }]
type Actor = { companyId: string; id: string }
type DraftTask = { id?: string; title: string; description: string | null }

export function parseTasks(input: unknown): DraftTask[] {
  if (!Array.isArray(input) || !input.length) throw new IssueLinkError('Add at least one service item.', 400)
  const seen = new Set<string>()
  return input.map(item => {
    if (!item || typeof item.title !== 'string' || !item.title.trim() ||
        (item.description != null && typeof item.description !== 'string')) {
      throw new IssueLinkError('Each service item needs a title and an optional text description.', 400)
    }
    if (item.id !== undefined) {
      if (typeof item.id !== 'string' || !item.id || seen.has(item.id)) throw new IssueLinkError('Invalid service item ID.', 400)
      seen.add(item.id)
    }
    return { id: item.id, title: item.title.trim(), description: item.description?.trim() || null }
  })
}

export async function lockMaintenanceSchedule(tx: Prisma.TransactionClient, id: string, companyId: string) {
  const rows = await tx.$queryRaw<{ id: string }[]>`
    SELECT s.id FROM "MaintenanceSchedule" s JOIN "Asset" a ON a.id = s."assetId"
    WHERE s.id = ${id} AND a."companyId" = ${companyId} FOR UPDATE OF s
  `
  if (!rows.length) throw new IssueLinkError('Maintenance schedule not found.', 404)
  return tx.maintenanceSchedule.findUniqueOrThrow({ where: { id }, include: { tasks: { orderBy: taskOrder } } })
}

type Schedule = Awaited<ReturnType<typeof lockMaintenanceSchedule>>

export async function saveTasks(tx: Prisma.TransactionClient, schedule: Schedule, input: unknown) {
  const items = parseTasks(input)
  const retained = items.flatMap(item => item.id ? [item.id] : [])
  if (retained.some(id => !schedule.tasks.some(task => task.id === id))) throw new IssueLinkError('The service item list has changed.', 409)
  await tx.maintenanceTask.deleteMany({ where: { scheduleId: schedule.id, id: { notIn: retained } } })
  for (const [position, item] of items.entries()) {
    const data = { position, title: item.title, description: item.description }
    if (item.id) await tx.maintenanceTask.update({ where: { id: item.id }, data })
    else await tx.maintenanceTask.create({ data: { ...data, scheduleId: schedule.id } })
  }
  await tx.maintenanceSchedule.update({ where: { id: schedule.id }, data: { updatedAt: new Date() } })
}

export async function applyTasks(tx: Prisma.TransactionClient, schedule: Schedule, actor: Actor, input: {
  taskIds?: unknown; workOrderId?: unknown
}) {
  if (!schedule.isActive) throw new IssueLinkError('This schedule is complete.', 409)
  if (!Array.isArray(input.taskIds) || !input.taskIds.length || !input.taskIds.every(id => typeof id === 'string')) {
    throw new IssueLinkError('Select at least one service item.', 400)
  }
  const ids = new Set(input.taskIds)
  const tasks = schedule.tasks.filter(task => ids.has(task.id))
  if (tasks.length !== ids.size) throw new IssueLinkError('The selected items have changed. Review the schedule.', 409)
  const alreadyUsed = await tx.assetIssue.count({ where: { maintenanceTaskId: { in: [...ids] }, maintenanceCycle: schedule.cycle } })
  if (alreadyUsed) throw new IssueLinkError('A selected item is already on the issue list for this occurrence. Review the remaining items.', 409)

  let orderId: string
  if (input.workOrderId === null) {
    const order = await tx.workOrder.create({ data: {
      assetId: schedule.assetId, companyId: actor.companyId, title: schedule.title,
      description: schedule.description, createdById: actor.id, assignedToId: schedule.assignedToId,
      ...parseSchedule(schedule.nextDueDate.toISOString(), null),
      estimatedCost: tasks.length === schedule.tasks.length ? schedule.estimatedCost : null,
    } })
    orderId = order.id
  } else {
    if (typeof input.workOrderId !== 'string' || !input.workOrderId) throw new IssueLinkError('Choose a work order.', 400)
    const order = await lockWorkOrder(tx, input.workOrderId, actor.companyId)
    if (order.assetId !== schedule.assetId || !['SCHEDULED', 'IN_PROGRESS'].includes(order.status)) {
      throw new IssueLinkError('Choose an active work order for this asset.', 409)
    }
    orderId = input.workOrderId
  }
  const issues = await tx.assetIssue.createManyAndReturn({ data: tasks.map(task => ({
    assetId: schedule.assetId, title: task.title, description: task.description, status: 'IN_PROGRESS',
    reportedById: actor.id, maintenanceTaskId: task.id, maintenanceCycle: schedule.cycle,
  })), select: { id: true, maintenanceTaskId: true } })
  const issueIds = new Map(issues.map(issue => [issue.maintenanceTaskId, issue.id]))
  await appendIssueLinks(tx, orderId, tasks.map(task => issueIds.get(task.id)!))
  return { workOrderId: orderId, count: tasks.length }
}
