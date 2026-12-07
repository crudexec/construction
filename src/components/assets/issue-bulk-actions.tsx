'use client'

import { useState } from 'react'
import Link from 'next/link'
import { useRouter } from 'next/navigation'
import { useQuery } from '@tanstack/react-query'
import { WorkOrderEditor } from '@/components/work-orders/work-order-editor'
import { useIssueAction } from '@/components/work-orders/use-issue-action'
import { emptyDraft, type WorkOrderDraft } from '@/lib/work-orders/draft'
import { assetLabel, type TriageIssue } from './issue-table-data'

type Target = { id: string; title: string; status: string; scheduledDate: string | null; issues: { issueId: string }[] }
const ordersPath = '/dashboard/assets/work-orders'
const button = 'rounded border bg-white px-3 py-1.5 text-sm font-medium hover:bg-gray-50 disabled:opacity-50'

export function IssueBulkActions({ selected, clear, onLinked }: {
  selected: TriageIssue[]; clear: () => void; onLinked: (order: Target) => void
}) {
  const router = useRouter()
  const [choosing, setChoosing] = useState(false)
  const [targetId, setTargetId] = useState('')
  const [draft, setDraft] = useState<WorkOrderDraft | null>(null)
  const action = useIssueAction()
  const asset = selected[0].asset
  const targets = useQuery({
    queryKey: ['work-orders', 'issue-targets', asset.id],
    queryFn: async (): Promise<Target[]> => {
      const response = await fetch('/api/work-orders?view=issue-targets&assetId=' + encodeURIComponent(asset.id))
      if (!response.ok) throw new Error('Could not load work orders.')
      return response.json()
    }, enabled: choosing
  })
  const target = targets.data?.find(t => t.id === targetId)
  const alreadyLinked = selected.filter(issue => target?.issues.some(link => link.issueId === issue.id)).length
  async function addSelected() {
    if (!target) return
    try {
      await action.mutateAsync({ method: 'POST', url: `/api/work-orders/${target.id}/issues`,
        body: { issueIds: selected.map(i => i.id), addMissing: true } })
      onLinked(target)
    } catch { /* The action error is displayed beside the destination picker. */ }
  }
  function startOrder() {
    setDraft({ ...emptyDraft, assetId: asset.id, issueIds: selected.map(i => i.id),
      reviewedStatuses: Object.fromEntries(selected.map(i => [i.id, i.status])) })
  }
  return <div className="flex flex-wrap items-center gap-2 rounded-md bg-blue-50 p-3 text-sm">
    <span className="mr-2 font-medium">{selected.length} selected · {assetLabel(asset)}</span>
    {choosing ? <>
      <label>Work order <select aria-label="Destination work order" className={button} disabled={action.isPending}
        value={target?.id ?? ''} onChange={e => setTargetId(e.target.value)}>
        <option value="">Choose a work order</option>
        {targets.data?.map(t => <option key={t.id} value={t.id}>{t.title}{targets.data?.some(other => other.id !== t.id && other.title === t.title) ? ' (#' + t.id.slice(-6) + ')' : ''} · {t.status === 'SCHEDULED' ? 'Scheduled' : 'In progress'}{t.scheduledDate ? ' · ' + t.scheduledDate.slice(0, 10) : ''}</option>)}
      </select></label>
      <button className={button} disabled={!target || alreadyLinked === selected.length || action.isPending} onClick={addSelected}>{action.isPending ? 'Adding…' : 'Add selected issues'}</button>
      <button className={button} disabled={action.isPending} onClick={() => { setChoosing(false); action.reset() }}>Cancel</button>
      {targets.isPending && <span role="status">Loading work orders…</span>}
      {targets.error && <span role="alert">{targets.error.message} <button className="underline" onClick={() => targets.refetch()}>Retry</button></span>}
      {targets.data?.length === 0 && <span>No active work orders for this asset. <button className="underline" onClick={startOrder}>Create work order</button></span>}
      {target && alreadyLinked > 0 && <span>{alreadyLinked} already on <Link className="underline" href={ordersPath + '/' + target.id}>{target.title}</Link>.</span>}
      {action.error && <span role="alert" className="text-red-700">{action.error.message}</span>}
    </> : <>
      <button className={button} onClick={() => setChoosing(true)}>Add to existing work order</button>
      <button className={button} onClick={startOrder}>Create work order</button>
      <button className="px-2 underline" onClick={clear}>Clear selection</button>
    </>}
    {draft && <WorkOrderEditor modal initial={draft} onClose={() => setDraft(null)} onTransfer={clear}
      onSaved={id => { clear(); router.push(ordersPath + '/' + id) }} />}
  </div>
}
