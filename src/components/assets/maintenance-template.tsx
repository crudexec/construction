'use client'

import { useState } from 'react'
import Link from 'next/link'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import toast from 'react-hot-toast'

export type TaskDraft = { id?: string; title: string; description: string }
type Task = { id: string; title: string; description: string | null; issueId: string | null }
export interface MaintenanceSchedule {
  id: string; title: string; description: string | null; type: 'ONE_TIME' | 'RECURRING'
  intervalDays: number | null; nextDueDate: string; isActive: boolean
  cycle: number; updatedAt: string; tasks: Task[]
}
const button = 'rounded border bg-white px-3 py-1.5 text-sm hover:bg-gray-50 disabled:opacity-50'
const field = 'w-full rounded border px-2 py-1.5 text-sm'

export function TaskFields({ tasks, change }: { tasks: TaskDraft[]; change: (tasks: TaskDraft[]) => void }) {
  function update(index: number, patch: Partial<TaskDraft>) {
    change(tasks.map((task, i) => i === index ? { ...task, ...patch } : task))
  }
  return <fieldset className="space-y-2">
    <legend className="text-sm font-medium">Service items</legend>
    {tasks.map((task, index) => <div key={task.id ?? index} className="space-y-1 rounded border p-2">
      <input aria-label={`Service item ${index + 1}`} placeholder="Service item title" required value={task.title}
        onChange={e => update(index, { title: e.target.value })} className={field} />
      <textarea aria-label={`Instructions for item ${index + 1}`} placeholder="Instructions (optional)" rows={2}
        value={task.description} onChange={e => update(index, { description: e.target.value })} className={field} />
      <button type="button" className="text-xs text-gray-600 underline" aria-label={`Remove item ${index + 1}`}
        onClick={() => change(tasks.filter((_, i) => i !== index))}>Remove</button>
    </div>)}
    <button type="button" className={button} onClick={() => change([...tasks, { title: '', description: '' }])}>Add service item</button>
  </fieldset>
}

export function MaintenanceTemplate({ assetId, schedule }: { assetId: string; schedule: MaintenanceSchedule }) {
  const client = useQueryClient()
  const [edit, setEdit] = useState<TaskDraft[] | null>(null)
  const [editVersion, setEditVersion] = useState(schedule.updatedAt)
  const [selected, setSelected] = useState<string[]>([])
  const [destination, setDestination] = useState('')
  const [complete, setComplete] = useState(false)
  const [savedOrder, setSavedOrder] = useState('')
  const targets = useQuery({
    queryKey: ['work-orders', 'issue-targets', assetId], enabled: selected.length > 0,
    queryFn: async (): Promise<{ id: string; title: string; scheduledDate: string | null; status: string }[]> => {
      const res = await fetch('/api/work-orders?view=issue-targets&assetId=' + encodeURIComponent(assetId))
      if (!res.ok) throw new Error('Could not load work orders.')
      return res.json()
    }
  })
  const mutation = useMutation({
    mutationFn: async (action: 'save' | 'apply' | 'complete') => {
      const body = action === 'save' ? { tasks: edit } : action === 'apply' ? {
        taskIds: selectedIds.map(task => task.id), workOrderId: destination === 'new' ? null : destination
      } : {}
      const res = await fetch(`/api/maintenance/${schedule.id}/${action === 'complete' ? 'complete' : 'template'}`, {
        method: action === 'save' ? 'PATCH' : 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ ...body, cycle: schedule.cycle, version: action === 'save' ? editVersion : schedule.updatedAt })
      })
      const result = await res.json()
      if (!res.ok) throw new Error(result.error || 'Could not save this schedule.')
      return result
    },
    onSuccess: async (result, action) => {
      setSavedOrder(result.workOrderId ?? '')
      setEdit(null); setSelected([]); setDestination(''); setComplete(false)
      toast.success(action === 'apply' ? 'Service items added to work order' : action === 'save' ? 'Service items saved' : 'Completion recorded')
      await Promise.all(['asset-maintenance', 'asset', 'work-orders', 'work-order', 'asset-issues', 'all-asset-issues', 'asset-history', 'assets'].map(key =>
        client.invalidateQueries({ queryKey: [key] })))
    },
    onError: error => {
      toast.error(error.message)
      client.invalidateQueries({ queryKey: ['asset-maintenance', assetId] })
    }
  })
  const tasks = schedule.tasks ?? []
  const available = tasks.filter(task => !task.issueId)
  const selectedIds = available.filter(task => selected.includes(task.id))
  if (!schedule.isActive) return <p className="mt-2 text-sm">Schedule completed</p>
  return <fieldset disabled={mutation.isPending} className="mt-3 space-y-3 border-t pt-3">
    {edit ? <form onSubmit={e => { e.preventDefault(); mutation.mutate('save') }} className="space-y-2">
      <TaskFields tasks={edit} change={setEdit} />
      <div className="flex gap-2">
        <button className={button} disabled={!edit.length || edit.some(t => !t.title.trim())}>Save service items</button>
        <button type="button" className={button} onClick={() => setEdit(null)}>Cancel</button>
      </div>
    </form> : <>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <span className="text-sm font-medium">Service items</span>
        <button type="button" className="text-sm text-primary-700 underline" onClick={() => {
          setEditVersion(schedule.updatedAt)
          setEdit(tasks.map(t => ({ id: t.id, title: t.title, description: t.description ?? '' })))
        }}>Edit service items</button>
      </div>
      <ul className="space-y-1">{tasks.map(task => <li key={task.id} className="rounded border px-3 py-2">
        {task.issueId ? <Link href={`/dashboard/assets/${assetId}?tab=issues&issueId=${task.issueId}`} className="text-sm text-primary-700 underline">
          {task.title} · View issue
        </Link> : <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={selected.includes(task.id)}
          onChange={e => setSelected(e.target.checked ? [...selectedIds.map(t => t.id), task.id] : selected.filter(id => id !== task.id))} />{task.title}</label>}
        {task.description && <p className="mt-1 whitespace-pre-wrap text-sm text-gray-600">{task.description}</p>}
      </li>)}</ul>
      {selectedIds.length > 0 && <div className="flex flex-wrap items-end gap-2">
        <label className="grid gap-1 text-sm">Destination work order<select aria-label="Destination work order" className={field}
          value={destination} onChange={e => setDestination(e.target.value)}>
          <option value="">Choose a work order</option><option value="new">Create new work order</option>
          {targets.data?.map(t => <option key={t.id} value={t.id}>{t.title} · {t.status === 'SCHEDULED' ? 'Scheduled' : 'In progress'}{t.scheduledDate ? ' · ' + t.scheduledDate.slice(0, 10) : ''}</option>)}
        </select></label>
        <button className={button} disabled={!destination || (destination !== 'new' && !targets.data?.some(t => t.id === destination))}
          onClick={() => mutation.mutate('apply')}>{destination === 'new' ? 'Create work order' : 'Add selected items'}</button>
        {targets.isFetching && <span className="text-sm">Loading work orders…</span>}
        {targets.isError && <span role="alert" className="text-sm">{targets.error.message} <button onClick={() => targets.refetch()} className="underline">Retry</button></span>}
      </div>}
      {savedOrder && <Link className="block text-sm text-primary-700 underline" href={`/dashboard/assets/work-orders/${savedOrder}`}>Open work order</Link>}
      {complete ? <div className="space-y-2 text-sm">
        <p>Record this service as performed today{schedule.type === 'RECURRING' ? ' and start the next interval' : ''}?</p>
        <button className={button} onClick={() => mutation.mutate('complete')}>Record completion</button>{' '}
        <button className={button} onClick={() => setComplete(false)}>Cancel</button>
      </div> : <button className="text-sm text-primary-700 underline" onClick={() => setComplete(true)}>Mark service performed</button>}
    </>}
    {mutation.error && <p role="alert" className="text-sm text-red-700">{mutation.error.message}</p>}
  </fieldset>
}
