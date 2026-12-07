'use client'

import { useEffect, useRef, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { ExternalLink, X } from 'lucide-react'
import toast from 'react-hot-toast'
import { useAuthStore } from '@/store/auth'
import { draftStorageKey, type WorkOrderDraft, type EditableWorkOrder } from '@/lib/work-orders/draft'
import { DescriptionEditor } from './description-editor'

interface AssetOption { id: string; name: string; equipmentId: string | null }
interface OpenIssue { id: string; title: string; urgency: string; status: string }
interface UserOption { id: string; firstName: string; lastName: string }

async function getOptions<T>(url: string): Promise<T[]> {
  const response = await fetch(url)
  if (!response.ok) throw new Error('Could not load options.')
  return response.json()
}

type Props = {
  initial: WorkOrderDraft
  baseline?: WorkOrderDraft
  order?: EditableWorkOrder
  modal?: boolean
  storageKey?: string
  onClose: (draft: WorkOrderDraft) => void
  onSaved: (id: string) => void
  onTransfer?: () => void
}

export function WorkOrderEditor({ initial, baseline = initial, order, modal, storageKey, onClose, onSaved, onTransfer }: Props) {
  const dialog = useRef<HTMLDialogElement>(null)
  const [form, setForm] = useState(initial)
  useEffect(() => {
    const element = dialog.current
    if (!element) return
    element.showModal()
    return () => element.close()
  }, [])
  const userId = useAuthStore(state => state.user?.id)
  const queryClient = useQueryClient()
  const [storageError, setStorageError] = useState(false)
  useEffect(() => {
    if (!storageKey) return
    try {
      sessionStorage.setItem(storageKey, JSON.stringify(form))
      setStorageError(false)
    } catch {
      setStorageError(true)
    }
  }, [storageKey, form])

  function popOut() {
    if (!userId) return
    const tab = window.open('about:blank', '_blank')
    if (!tab) {
      toast.error('Allow a new tab to continue there. Your draft is still here.')
      return
    }
    try {
      const draftId = crypto.randomUUID()
      const key = draftStorageKey(userId, draftId)
      tab.sessionStorage.setItem(key, JSON.stringify(form))
      if (order) tab.sessionStorage.setItem(key + ':edit', JSON.stringify({ id: order.id, version: order.updatedAt, baseline }))
      tab.opener = null
      tab.location.replace('/dashboard/assets/work-orders/' + (order ? encodeURIComponent(order.id) + '/edit' : 'new') + '?draft=' + draftId)
      onTransfer?.()
    } catch {
      tab.close()
      toast.error('Could not move the draft. You can continue here.')
    }
  }

  const assets = useQuery({
    queryKey: ['work-order-asset-options'], queryFn: () => getOptions<AssetOption>('/api/assets?view=options')
  })
  const reviewed = form.reviewedStatuses
  const issues = useQuery({
    queryKey: ['asset-issues', form.assetId, reviewed ? 'triage-options' : 'open'],
    queryFn: () => getOptions<OpenIssue>(`/api/assets/${form.assetId}/issues${reviewed ? '' : '?status=OPEN'}`),
    enabled: !order && !!form.assetId
  })
  const eligible = (issue: OpenIssue) => issue.status === 'OPEN' || reviewed?.[issue.id] === issue.status
  const openIssues = (issues.data ?? []).filter(eligible)
  const assignees = useQuery({ queryKey: ['company-users'], queryFn: () => getOptions<UserOption>('/api/users') })
  const users = assignees.data ?? []

  const linksToRemove = order && form.assetId !== baseline.assetId ? [
    ...(order.issues ?? []).filter(link => link.issue.asset.id !== form.assetId).map(link => link.issue),
    ...(order.importedServiceEntries ?? []).filter(entry => entry.assetId !== form.assetId)
  ] : []
  const unlinkConfirmed = linksToRemove.every(link => form.confirmedUnlinkIds?.includes(link.id))
  const save = useMutation({
    mutationFn: async () => {
      const data = {
        assetId: form.assetId, title: form.title, descriptionFormat: form.description,
        assignedToId: form.assignedToId || null,
        scheduledDate: form.scheduledDate || null, scheduledEndDate: form.scheduledEndDate || null,
        estimatedDuration: form.estimatedDuration ? Number(form.estimatedDuration) : null,
        actualDuration: form.actualDuration ? Number(form.actualDuration) : null,
        estimatedCost: form.estimatedCost ? Number(form.estimatedCost) : null,
        actualCost: form.actualCost ? Number(form.actualCost) : null
      }
      // Preserve untouched imported fields, including original scheduled timestamps.
      const changed = Object.entries(data).filter(([key]) => {
        const field = key === 'descriptionFormat' ? 'description' : key as keyof WorkOrderDraft
        return field === 'description' ? JSON.stringify(form.description) !== JSON.stringify(baseline.description) : form[field] !== baseline[field]
      })
      const response = await fetch(order ? `/api/work-orders/${order.id}` : '/api/work-orders', {
        method: order ? 'PATCH' : 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(order ? { ...Object.fromEntries(changed), unlinkIds: unlinkConfirmed ? linksToRemove.map(link => link.id) : [], expectedUpdatedAt: order.updatedAt }
          : { ...data, assetId: form.assetId, issueIds: form.issueIds,
              reviewedStatuses: reviewed && Object.fromEntries(form.issueIds.filter(id => reviewed[id]).map(id => [id, openIssues.find(i => i.id === id)?.status ?? reviewed[id]])) })
      })
      const result = await response.json()
      if (!response.ok) {
        if (response.status === 409 && !order) {
          const refreshed = await issues.refetch()
          if (refreshed.data) {
            const available = new Set(refreshed.data.filter(i => eligible(i) && (!reviewed?.[i.id] || reviewed[i.id] === i.status)).map(i => i.id))
            setForm(prev => ({ ...prev, issueIds: prev.issueIds.filter(id => available.has(id)) }))
          }
        }
        if (order && response.status === 409) await queryClient.invalidateQueries({ queryKey: ['work-order', order.id] })
        throw new Error(result.error || 'Could not save the work order.')
      }
      return result.id as string
    },
    onSuccess: async id => {
      if (storageKey) {
        try { sessionStorage.removeItem(storageKey); sessionStorage.removeItem(storageKey + ':edit') } catch { /* Storage may have become unavailable. */ }
      }
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['work-order', id] }),
        queryClient.invalidateQueries({ queryKey: ['work-orders'] }),
        ...['asset-history', 'asset-files', 'asset-maintenance', 'asset'].map(key => queryClient.invalidateQueries({ queryKey: [key] })),
        queryClient.invalidateQueries({ queryKey: ['asset-issues', form.assetId] }),
        queryClient.invalidateQueries({ queryKey: ['all-asset-issues'] }),
        queryClient.invalidateQueries({ queryKey: ['asset-issue-detail'] })
      ])
      toast.success(order ? 'Work order updated' : 'Work order created')
      onSaved(id)
    }
  })

  const toggleIssue = (id: string) => setForm(prev => ({
    ...prev, issueIds: prev.issueIds.includes(id) ? prev.issueIds.filter(item => item !== id) : [...prev.issueIds, id]
  }))
  const busy = save.isPending || save.isSuccess
  const body = <section aria-labelledby="order-editor-title"
    className={`bg-white rounded-lg border shadow-sm w-full ${modal ? 'max-w-4xl max-h-[94dvh] overflow-y-auto' : 'max-w-5xl'}`}>
    <header className="flex flex-wrap items-center justify-between gap-3 border-b px-4 py-3 sm:px-6">
      <h2 id="order-editor-title" className="text-xl font-semibold text-gray-900">{order ? 'Edit Work Order' : 'New Work Order'}</h2>
      <div className="flex items-center gap-3">
        {onTransfer && <button type="button" disabled={!userId || busy} onClick={popOut}
          className="flex items-center gap-2 rounded border px-3 py-2 text-sm"><ExternalLink size={16} />Open in new tab</button>}
        {modal && <button aria-label="Close" disabled={busy} onClick={() => onClose(form)} className="p-2"><X size={18} /></button>}
      </div>
    </header>
    <form onSubmit={event => { event.preventDefault(); if (!busy) save.mutate() }}>
      <fieldset disabled={busy} className="min-w-0 space-y-4 px-4 py-4 sm:px-6">
          <div>
            <label htmlFor="order-asset" className="block text-sm font-medium text-gray-700 mb-1">Asset *</label>
            <select id="order-asset" required={!order || !!baseline.assetId} value={form.assetId} disabled={assets.isPending || save.isPending}
              onChange={e => setForm({ ...form, assetId: e.target.value, issueIds: [], reviewedStatuses: undefined, confirmedUnlinkIds: undefined })}
              className="w-full border border-gray-300 rounded-md px-3 py-2">
              <option value="" disabled={!!order && !!baseline.assetId}>{assets.isPending ? 'Loading assets…' : 'Select an asset'}</option>
              {assets.data?.map(asset => <option key={asset.id} value={asset.id}>
                {asset.equipmentId ? `${asset.equipmentId} · ${asset.name}` : asset.name}
              </option>)}
            </select>
            {assets.isError && <p role="alert" className="text-sm text-red-700">Could not load assets. <button type="button" className="underline" onClick={() => assets.refetch()}>Retry</button></p>}
            {assets.data?.length === 0 && <p className="text-sm text-gray-600">Add an asset before creating a work order.</p>}
          </div>
          {linksToRemove.length > 0 && <label className="flex items-start gap-2 rounded border p-3 text-sm">
            <input type="checkbox" checked={unlinkConfirmed} onChange={e =>
              setForm({ ...form, confirmedUnlinkIds: e.target.checked ? linksToRemove.map(link => link.id) : undefined })} />
            <span>Remove the following links from this work order. Their history stays with the original asset.
              <span className="block font-medium">{linksToRemove.map(link => link.title).join(', ')}</span>
            </span>
          </label>}
          {!order && form.assetId && <fieldset>
            <legend className="text-sm font-medium text-gray-700">{reviewed ? 'Issues for this work order' : 'Open issues'}</legend>
            {issues.isPending ? <p role="status" className="text-sm text-gray-600">Loading issues…</p>
              : issues.isError ? <p role="alert" className="text-sm text-red-700">Could not load open issues. <button type="button" className="underline" onClick={() => issues.refetch()}>Retry</button></p>
              : openIssues.length === 0 ? <p className="text-sm text-gray-600">No open issues for this asset.</p>
              : <>
                <div className="flex gap-4 my-2 text-sm">
                  <button type="button" className="text-primary-700" onClick={() => setForm({ ...form, issueIds: openIssues.map(i => i.id) })}>Select all</button>
                  <button type="button" className="text-primary-700" onClick={() => setForm({ ...form, issueIds: [] })}>Clear all</button>
                </div>
                <div className="max-h-40 overflow-y-auto border rounded-md p-2">
                  {openIssues.map(issue => <label key={issue.id} className="flex items-center gap-2 py-1 text-sm cursor-pointer">
                    <input type="checkbox" checked={form.issueIds.includes(issue.id)} onChange={() => toggleIssue(issue.id)} />
                    <span>{issue.title}{issue.status !== 'OPEN' && ` · ${issue.status.replace('_', ' ').toLowerCase()}`}</span><span className="ml-auto text-xs text-gray-500">{issue.urgency}</span>
                  </label>)}
                </div>
              </>}
          </fieldset>}
        <div>
          <label htmlFor="order-title" className="block text-sm font-medium text-gray-700 mb-1">Title (optional)</label>
          <input id="order-title" type="text" value={form.title} onChange={(e) => setForm({ ...form, title: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2" />
        </div>
        <div>
          <p id="order-description-label" className="block text-sm font-medium text-gray-700 mb-1">Description (optional)</p>
          <DescriptionEditor disabled={busy} initial={initial.description} onChange={description => setForm(prev => ({ ...prev, description }))} />
        </div>
        <div className="grid grid-cols-2 gap-4">
          <div>
            <label htmlFor="order-start" className="block text-sm font-medium text-gray-700 mb-1">Start date</label>
            <input id="order-start" type="date" value={form.scheduledDate} required={!!form.scheduledEndDate}
              onChange={e => setForm({ ...form, scheduledDate: e.target.value })}
              className="w-full min-w-0 border border-gray-300 rounded-md px-3 py-2" />
          </div>
          <div>
            <label htmlFor="order-end" className="block text-sm font-medium text-gray-700 mb-1">End date</label>
            <input id="order-end" type="date" value={form.scheduledEndDate} min={form.scheduledDate || undefined}
              onChange={e => setForm({ ...form, scheduledEndDate: e.target.value })}
              className="w-full min-w-0 border border-gray-300 rounded-md px-3 py-2" />
          </div>
        </div>
        <div>
          <label htmlFor="order-assignee" className="block text-sm font-medium text-gray-700 mb-1">Assigned To</label>
          <select id="order-assignee" value={form.assignedToId} onChange={(e) => setForm({ ...form, assignedToId: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2">
            <option value="">Unassigned</option>
            {order?.assignedTo && !users.some(user => user.id === order.assignedTo?.id) &&
              <option value={order.assignedTo.id}>{order.assignedTo.firstName} {order.assignedTo.lastName}</option>}
            {users.map((u) => <option key={u.id} value={u.id}>{u.firstName} {u.lastName}</option>)}
          </select>
        </div>
        <div className="grid grid-cols-2 gap-4">
          <div>
            <label htmlFor="order-estimatedDuration" className="block text-sm font-medium text-gray-700 mb-1">Estimated Duration (hrs)</label>
            <input id="order-estimatedDuration" type="number" step="any" value={form.estimatedDuration} onChange={(e) => setForm({ ...form, estimatedDuration: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2" />
          </div>
          <div>
            <label htmlFor="order-actualDuration" className="block text-sm font-medium text-gray-700 mb-1">Actual Duration (hrs)</label>
            <input id="order-actualDuration" type="number" step="any" value={form.actualDuration} onChange={(e) => setForm({ ...form, actualDuration: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2" />
          </div>
        </div>
        <div className="grid grid-cols-2 gap-4">
          <div>
            <label htmlFor="order-estimatedCost" className="block text-sm font-medium text-gray-700 mb-1">Estimated Cost</label>
            <input id="order-estimatedCost" type="number" step="any" value={form.estimatedCost} onChange={(e) => setForm({ ...form, estimatedCost: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2" />
          </div>
          <div>
            <label htmlFor="order-actualCost" className="block text-sm font-medium text-gray-700 mb-1">Actual Cost</label>
            <input id="order-actualCost" type="number" step="any" value={form.actualCost} onChange={(e) => setForm({ ...form, actualCost: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2" />
          </div>
        </div>

        {assignees.isError && <p role="alert" className="text-sm text-red-700">Could not load assignees. <button type="button" className="underline" onClick={() => assignees.refetch()}>Retry</button></p>}
        {storageError && <p role="alert">This tab cannot retain recent draft changes on refresh.</p>}
        {save.isError && <p role="alert" className="text-sm text-red-700">{save.error.message}</p>}
        <div className="flex justify-end gap-3 border-t pt-4">
          <button type="button" onClick={() => onClose(form)} className="rounded-md border px-4 py-2">Cancel</button>
          <button type="submit" disabled={busy || (linksToRemove.length > 0 && !unlinkConfirmed) || (!order && (!form.assetId || !issues.isSuccess))}
            className="rounded-md bg-primary-600 px-4 py-2 text-white hover:bg-primary-700 disabled:opacity-50">
            {save.isPending ? 'Saving…' : order ? 'Save changes' : 'Create Work Order'}
          </button>
        </div>
      </fieldset>
    </form>
  </section>
  if (!modal) return body
  return <div className="fixed inset-0 z-50">
    <dialog ref={dialog} aria-labelledby="order-editor-title"
      className="m-auto w-[calc(100%-1rem)] max-w-4xl rounded-lg border-0 bg-transparent p-0 backdrop:bg-black/50"
      onCancel={event => { event.preventDefault(); if (!busy) onClose(form) }}>{body}</dialog>
  </div>
}
