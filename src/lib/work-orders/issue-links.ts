import { Prisma } from '@prisma/client'
import { activeIssuesFirst, finished, linkOrder } from './issues'

export class IssueLinkError extends Error {
  constructor(message: string, readonly status: number) { super(message) }
}

// Serialize membership and ordering changes on the parent, including creation
// of a new issue from inside the order.
export async function lockWorkOrder(tx: Prisma.TransactionClient, id: string, companyId: string) {
  const [order] = await tx.$queryRaw<{ assetId: string | null; status: string }[]>`
    SELECT "assetId", status FROM "WorkOrder" WHERE id = ${id} AND "companyId" = ${companyId} FOR UPDATE
  `
  if (!order) throw new IssueLinkError('Work order not found', 404)
  return order
}

export async function appendIssueLinks(tx: Prisma.TransactionClient, workOrderId: string, ids: string[]) {
  const { _max } = await tx.workOrderIssue.aggregate({ where: { workOrderId }, _max: { position: true } })
  const first = (_max.position ?? -1) + 1
  await tx.workOrderIssue.createMany({ data: ids.map((issueId, index) => ({ workOrderId, issueId, position: first + index })) })
  await tx.workOrder.update({ where: { id: workOrderId }, data: { updatedAt: new Date() } })
}

export async function moveIssue(tx: Prisma.TransactionClient, workOrderId: string, issueId: string, neighborId: string, direction: 'up' | 'down') {
  const links = activeIssuesFirst(await tx.workOrderIssue.findMany({
    where: { workOrderId }, orderBy: linkOrder,
    select: { issueId: true, position: true, issue: { select: { status: true } } }
  }))
  const index = links.findIndex(link => link.issueId === issueId)
  const target = index + (direction === 'up' ? -1 : 1)
  if (index < 0 || links[target]?.issueId !== neighborId || finished(links[index].issue.status) !== finished(links[target].issue.status)) {
    throw new IssueLinkError('The issue list changed. Review the current order and try again.', 409)
  }
  const [moved] = links.splice(index, 1)
  links.splice(target, 0, moved)
  const changes = links.flatMap((link, position) => link.position === position ? [] : [Prisma.sql`(${link.issueId}, ${position}::int)`])
  if (changes.length) {
    await tx.$executeRaw`UPDATE "WorkOrderIssue" AS link SET position = moved.position
      FROM (VALUES ${Prisma.join(changes)}) AS moved(id, position)
      WHERE link."workOrderId" = ${workOrderId} AND link."issueId" = moved.id`
  }
  await tx.workOrder.update({ where: { id: workOrderId }, data: { updatedAt: new Date() } })
}
