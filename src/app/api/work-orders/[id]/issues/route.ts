import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'
import { appendIssueLinks, IssueLinkError, lockWorkOrder, moveIssue } from '@/lib/work-orders/issue-links'

type Context = { params: Promise<{ id: string }> }

async function changeLinks(request: NextRequest, { params }: Context) {
  try {
    const token = request.headers.get('authorization')?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value
    const user = token && await validateUser(token)
    if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    const { id } = await params
    const body = request.method === 'DELETE' ? {} : await request.json()
    await prisma.$transaction(async tx => {
      const order = await lockWorkOrder(tx, id, user.companyId)
      if (request.method === 'DELETE') {
        const issueId = request.nextUrl.searchParams.get('issueId')
        if (!issueId) throw new IssueLinkError('Choose an issue to remove.', 400)
        const result = await tx.workOrderIssue.deleteMany({ where: { workOrderId: id, issueId } })
        if (result.count) await tx.workOrder.update({ where: { id }, data: { updatedAt: new Date() } })
        return
      }
      if (request.method === 'PATCH') {
        const { issueId, neighborId, direction } = body
        if (typeof issueId !== 'string' || typeof neighborId !== 'string' || !['up', 'down'].includes(direction)) {
          throw new IssueLinkError('Choose an issue and a direction.', 400)
        }
        await moveIssue(tx, id, issueId, neighborId, direction)
        return
      }
      const ids = body.issueIds ?? [body.issueId]
      if (!Array.isArray(ids) || !ids.length || ids.some(value => typeof value !== 'string' || !value) || new Set(ids).size !== ids.length) {
        throw new IssueLinkError('Choose one or more issues.', 400)
      }
      if (!order.assetId) throw new IssueLinkError('This work order has no assigned asset.', 409)
      const matches = await tx.assetIssue.findMany({
        where: { assetId: order.assetId, id: { in: ids }, asset: { companyId: user.companyId } },
        select: { id: true, workOrders: { where: { workOrderId: id }, select: { id: true } } }
      })
      if (matches.length !== ids.length) throw new IssueLinkError('Choose issues from this work order’s asset.', 400)
      if (body.addMissing === true && !['SCHEDULED', 'IN_PROGRESS'].includes(order.status)) {
        throw new IssueLinkError('This order is no longer active. Choose another work order.', 409)
      }
      if (body.addMissing !== true && matches.some(issue => issue.workOrders.length)) throw new IssueLinkError('An issue is already on this order. Review your selection.', 409)
      const linked = new Set(matches.filter(issue => issue.workOrders.length).map(issue => issue.id))
      const missing = ids.filter(id => !linked.has(id))
      if (!missing.length) return
      await tx.assetIssue.updateMany({ where: { id: { in: missing }, status: 'OPEN' }, data: { status: 'IN_PROGRESS' } })
      await appendIssueLinks(tx, id, missing)
    })
    return NextResponse.json({ success: true }, { status: request.method === 'POST' ? 201 : 200 })
  } catch (error) {
    if (error instanceof IssueLinkError) return NextResponse.json({ error: error.message }, { status: error.status })
    console.error('Work order issue change failed', error)
    return NextResponse.json({ error: 'Could not update work order issues.' }, { status: 500 })
  }
}

export const POST = auditedRoute('/api/work-orders/[id]/issues', 'POST', changeLinks)
export const PATCH = auditedRoute('/api/work-orders/[id]/issues', 'PATCH', changeLinks)
export const DELETE = auditedRoute('/api/work-orders/[id]/issues', 'DELETE', changeLinks)
