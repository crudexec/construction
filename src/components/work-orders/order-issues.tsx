'use client'

import { useState } from 'react'
import Link from 'next/link'
import { useQuery } from '@tanstack/react-query'
import { ArrowDown, ArrowUp, ChevronDown, ChevronRight } from 'lucide-react'
import { IssueParts, type IssuePart } from '@/components/assets/issue-parts'
import { finished, statusLabels, urgencyLabels } from '@/lib/work-orders/issues'
import { useIssueAction } from './use-issue-action'

type Status = keyof typeof statusLabels
type Urgency = keyof typeof urgencyLabels
interface Reporter { id: string; firstName: string; lastName: string }
type Meter = { readingType: 'HOURS' | 'MILES'; value: number }
interface ReportCorrection { reportedById?: string | null; reporterName?: string | null; reportedAt?: string; meterReading?: Meter }
interface IssueFields { title: string; description: string | null; urgency: Urgency; status: Status }
export interface OrderIssue extends IssueFields {
  id: string
  updatedAt: string
  createdAt: string
  reportedById: string | null
  reportedBy: Reporter | null
  reporterName: string | null
  meterReading: Meter | null
  asset: { id: string; name: string }
  parts: IssuePart[]
  comments: { id: string; content: string; createdAt: string; author: { firstName: string; lastName: string } }[]
}
const field = 'block w-full rounded-md border border-gray-300 bg-white px-3 py-2 text-sm'
const button = 'rounded-md border border-gray-300 bg-white px-3 py-1.5 text-sm font-medium hover:bg-gray-50 disabled:opacity-50'
const primary = 'rounded-md bg-primary-600 px-3 py-1.5 text-sm font-medium text-white hover:bg-primary-700 disabled:opacity-50'

function localDateTime(value?: string) {
  if (!value) return ''
  const date = new Date(value)
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 16)
}

function IssueForm({ issue, saving, onSave, onCancel }: {
  issue?: OrderIssue; saving: boolean
  onSave: (fields: IssueFields & ReportCorrection, expectedUpdatedAt?: string) => void; onCancel: () => void
}) {
  const [title, setTitle] = useState(issue?.title ?? '')
  const [description, setDescription] = useState(issue?.description ?? '')
  const [urgency, setUrgency] = useState<Urgency>(issue?.urgency ?? 'MEDIUM')
  const [status, setStatus] = useState<Status>(issue?.status ?? 'IN_PROGRESS')
  const [version] = useState(issue?.updatedAt)
  const [reporterId, setReporterId] = useState(issue?.reportedById ?? '')
  const [guest, setGuest] = useState(issue?.reporterName ?? '')
  const [date, setDate] = useState(localDateTime(issue?.createdAt))
  const [unit, setUnit] = useState<Meter['readingType']>(issue?.meterReading?.readingType ?? 'HOURS')
  const [reading, setReading] = useState(String(issue?.meterReading?.value ?? ''))
  const reporters = useQuery({
    queryKey: ['company-users'], enabled: !!issue, queryFn: async (): Promise<Reporter[]> => {
      const response = await fetch('/api/users')
      if (!response.ok) throw new Error('Could not load reporters.')
      return response.json()
    }
  })
  return <form onSubmit={event => {
    event.preventDefault()
    const correction: ReportCorrection = {}
    if (issue) {
      if (reporterId !== (issue.reportedById ?? '') || (!reporterId && guest !== (issue.reporterName ?? ''))) {
        correction.reportedById = reporterId || null
        correction.reporterName = reporterId ? null : guest.trim() || null
      }
      if (date !== localDateTime(issue.createdAt)) correction.reportedAt = new Date(date).toISOString()
      if (reading !== '' && (unit !== issue.meterReading?.readingType || Number(reading) !== issue.meterReading?.value)) {
        correction.meterReading = { readingType: unit, value: Number(reading) }
      }
    }
    if (title.trim()) onSave({ ...correction, title: title.trim(), description: description.trim() || null, urgency, status }, version)
  }}>
    <fieldset disabled={saving} className="space-y-3">
      <label className="block text-sm font-medium">Issue title<input className={field} required value={title} onChange={e => setTitle(e.target.value)} /></label>
      <label className="block text-sm font-medium">Issue description<textarea className={field} rows={3} value={description} onChange={e => setDescription(e.target.value)} /></label>
      <div className="grid grid-cols-2 gap-3">
        <label className="text-sm font-medium">Urgency<select className={field} value={urgency} onChange={e => setUrgency(e.target.value as Urgency)}>
          {Object.entries(urgencyLabels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
        </select></label>
        {issue && <label className="text-sm font-medium">Issue status<select className={field} value={status} onChange={e => setStatus(e.target.value as Status)}>
          {Object.entries(statusLabels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
        </select></label>}
      </div>
      {issue && <div className="grid gap-3 sm:grid-cols-2">
        <label className="text-sm font-medium">Reported by<select className={field} value={reporterId} onChange={e => setReporterId(e.target.value)}>
          <option value="">Guest or unknown</option>
          {issue.reportedBy && !reporters.data?.some(r => r.id === issue.reportedById) &&
            <option value={issue.reportedBy.id}>{issue.reportedBy.firstName} {issue.reportedBy.lastName}</option>}
          {reporters.data?.map(r => <option key={r.id} value={r.id}>{r.firstName} {r.lastName}</option>)}
        </select></label>
        {reporters.isError && <button type="button" className={button} onClick={() => reporters.refetch()}>Retry loading reporters</button>}
        {!reporterId && <label className="text-sm font-medium">Guest reporter name<input className={field} value={guest} onChange={e => setGuest(e.target.value)} /></label>}
        <label className="text-sm font-medium">Reported date<input className={field} required type="datetime-local" value={date} onChange={e => setDate(e.target.value)} /></label>
        <label className="text-sm font-medium">Meter reading<input className={field} type="number" step="any" min="0" required={!!issue.meterReading} value={reading} onChange={e => setReading(e.target.value)} /></label>
        <label className="text-sm font-medium">Meter unit<select className={field} value={unit} onChange={e => setUnit(e.target.value as Meter['readingType'])}>
          <option value="HOURS">Hours</option><option value="MILES">Miles</option>
        </select></label>
      </div>}
      <div className="flex flex-wrap gap-2">
        <button type="submit" className={primary} disabled={!title.trim()}>{issue ? 'Save issue' : 'Create and add issue'}</button>
        <button type="button" className={button} onClick={onCancel}>Cancel</button>
      </div>
    </fieldset>
  </form>
}

function AddIssues({ orderId, assetId, linked }: { orderId: string; assetId: string; linked: string[] }) {
  const [mode, setMode] = useState<'existing' | 'new' | null>(null)
  const [selected, setSelected] = useState<string[]>([])
  const [clientIssueId, setClientIssueId] = useState('')
  const [includeFinished, setIncludeFinished] = useState(false)
  const action = useIssueAction()
  const issues = useQuery({
    queryKey: ['asset-issues', assetId],
    queryFn: async (): Promise<Pick<OrderIssue, 'id' | 'title' | 'status'>[]> => {
      const response = await fetch(`/api/assets/${assetId}/issues`)
      if (!response.ok) throw new Error('Could not load asset issues.')
      return response.json()
    }, enabled: mode === 'existing'
  })
  const available = (issues.data ?? []).filter(i => (includeFinished || !finished(i.status)) && !linked.includes(i.id))
  function close() { setMode(null); setSelected([]); setIncludeFinished(false); action.reset() }
  return <div className="space-y-3">
    {!mode && <div className="flex flex-wrap gap-2">
      <button className={button} onClick={() => setMode('existing')}>Add existing issues</button>
      <button className={button} onClick={() => { setClientIssueId(crypto.randomUUID()); setMode('new') }}>Create issue</button>
    </div>}
    {mode === 'existing' && <fieldset disabled={action.isPending} className="space-y-3 rounded border bg-gray-50 p-3">
      <legend className="px-1 text-sm font-medium">Available issues</legend>
      <label className="flex items-center gap-2 text-sm">
        <input type="checkbox" checked={includeFinished} onChange={e => setIncludeFinished(e.target.checked)} />Include resolved and closed issues
      </label>
      {issues.isPending ? <p role="status">Loading issues…</p> : issues.error ? <p role="alert">{issues.error.message} <button className="underline" onClick={() => issues.refetch()}>Retry</button></p> :
        available.length ? <div className="max-h-56 overflow-auto">{available.map(issue => <label key={issue.id} className="flex items-center gap-2 py-1 text-sm">
          <input type="checkbox" checked={selected.includes(issue.id)} onChange={e => setSelected(e.target.checked ? [...selected, issue.id] : selected.filter(id => id !== issue.id))} />
          {issue.title} <span className="ml-auto text-xs text-gray-600">{statusLabels[issue.status]}</span>
        </label>)}</div> : <p className="text-sm">{includeFinished ? 'No other issues for this asset.' : 'No other active issues for this asset.'}</p>}
      <div className="flex gap-2"><button className={primary} disabled={!available.some(i => selected.includes(i.id))} onClick={() => action.mutate({
        url: `/api/work-orders/${orderId}/issues`, method: 'POST', body: { issueIds: available.filter(i => selected.includes(i.id)).map(i => i.id) }
      }, { onSuccess: close })}>Add selected</button><button className={button} onClick={close}>Cancel</button></div>
    </fieldset>}
    {mode === 'new' && <div className="rounded border bg-gray-50 p-3"><IssueForm saving={action.isPending} onCancel={close}
      onSave={fields => action.mutate({ url: `/api/assets/${assetId}/issues`, method: 'POST', body: { ...fields, workOrderId: orderId, clientIssueId } }, { onSuccess: close })} /></div>}
    {action.error && <p role="alert" className="text-sm text-red-700">{action.error.message}</p>}
  </div>
}

function IssueRow({ issue, up, down, orderId }: { issue: OrderIssue; up?: string; down?: string; orderId: string }) {
  const [expanded, setExpanded] = useState(false)
  const [comment, setComment] = useState('')
  const action = useIssueAction()
  const url = `/api/work-orders/${orderId}/issues`
  const issueUrl = `/api/assets/issues/${issue.id}`
  const done = finished(issue.status)
  return <li className="space-y-3 rounded-md border p-3">
    <div className="flex flex-wrap items-center gap-2">
      <button type="button" aria-expanded={expanded} aria-controls={`issue-${issue.id}`} disabled={action.isPending}
        className="flex min-w-0 flex-1 items-center gap-2 text-left font-medium" onClick={() => { action.reset(); setExpanded(!expanded) }}>
        {expanded ? <ChevronDown size={17} className="shrink-0" /> : <ChevronRight size={17} className="shrink-0" />}
        <span className={done ? 'break-words text-gray-600 line-through' : 'break-words'}>{issue.title}</span>
      </button>
      <span className="text-xs text-gray-600">{urgencyLabels[issue.urgency]} · {statusLabels[issue.status]}</span>
      {(['up', 'down'] as const).map(direction => {
        const neighborId = direction === 'up' ? up : down
        const Icon = direction === 'up' ? ArrowUp : ArrowDown
        return <button key={direction} aria-label={`Move ${issue.title} ${direction}`} title={`Move ${direction}`}
          className="rounded border p-1.5 hover:bg-gray-50 disabled:opacity-30" disabled={!neighborId || action.isPending}
          onClick={() => action.mutate({ url, method: 'PATCH', body: { issueId: issue.id, neighborId, direction } })}><Icon size={15} /></button>
      })}
    </div>
    {expanded && <div id={`issue-${issue.id}`} className="space-y-3 rounded-md bg-gray-50 p-3">
      <IssueForm issue={issue} saving={action.isPending} onCancel={() => setExpanded(false)}
        onSave={(fields, version) => action.mutate({ url: issueUrl, method: 'PATCH', body: { ...fields, expectedUpdatedAt: version } }, { onSuccess: () => setExpanded(false) })} />
      <div className="flex flex-wrap items-center justify-between gap-2 border-t pt-3">
        <Link href={`/dashboard/assets/${issue.asset.id}?tab=issues`} className="text-sm text-primary-700 hover:underline">View issues for {issue.asset.name}</Link>
        <button className={button} disabled={action.isPending} onClick={() => action.mutate({ url: url + '?issueId=' + encodeURIComponent(issue.id), method: 'DELETE' })}>Remove from work order</button>
      </div>
    </div>}
    <IssueParts issueId={issue.id} parts={issue.parts} />
    <details className="rounded border px-3 py-2">
      <summary className="cursor-pointer text-sm font-medium">Comments <span className="text-gray-500">({issue.comments.length})</span></summary>
      {issue.comments.map(c => <div key={c.id} className="mt-2 border-b pb-2">
        <p className="whitespace-pre-wrap break-words text-sm">{c.content}</p>
        <p className="text-xs text-gray-500">{c.author.firstName} {c.author.lastName} · {new Date(c.createdAt).toLocaleString()}</p>
      </div>)}
      <form className="mt-2 flex gap-2" onSubmit={e => { e.preventDefault(); if (comment.trim()) action.mutate({
        url: issueUrl + '/comments', method: 'POST', body: { content: comment }
      }, { onSuccess: () => setComment('') }) }}>
        <input aria-label="Issue comment" placeholder="Add a comment" disabled={action.isPending} className={field} value={comment} onChange={e => setComment(e.target.value)} />
        <button className={button} disabled={action.isPending || !comment.trim()}>Post</button>
      </form>
    </details>
    {action.error && <p role="alert" className="text-sm text-red-700">{action.error.message}</p>}
  </li>
}

export function OrderIssues({ orderId, assetId, links }: { orderId: string; assetId?: string; links: { issue: OrderIssue }[] }) {
  return <section aria-label="Work order issues" className="space-y-4 rounded-lg border bg-white p-4 shadow-sm sm:p-6">
    <h2 className="text-lg font-medium text-gray-900">Issues ({links.length})</h2>
    {assetId ? <AddIssues orderId={orderId} assetId={assetId} linked={links.map(link => link.issue.id)} /> :
      <p className="text-sm text-gray-600">Adding issues requires an asset on this work order.</p>}
    {!links.length && <p className="text-sm text-gray-500">No issues on this work order.</p>}
    <ol className="space-y-3">{links.map(({ issue }, index) => {
      const up = links[index - 1]?.issue, down = links[index + 1]?.issue
      return <IssueRow key={issue.id} issue={issue} orderId={orderId}
        up={up && finished(up.status) === finished(issue.status) ? up.id : undefined}
        down={down && finished(down.status) === finished(issue.status) ? down.id : undefined} />
    })}</ol>
  </section>
}
