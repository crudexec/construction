'use client'

import { useState } from 'react'
import Link from 'next/link'
import { useQuery } from '@tanstack/react-query'
import { ChevronDown, ChevronRight, MessageSquare, Pencil } from 'lucide-react'
import { statusLabels, urgencyLabels } from '@/lib/work-orders/issues'
import { useIssueAction } from '@/components/work-orders/use-issue-action'
import { IssueBulkActions } from './issue-bulk-actions'
import { AssetIssueDetails } from './asset-issue-details'
import { assetLabel, columnLabels, compareIssues, reporter, type SortField, type TriageIssue } from './issue-table-data'

const control = 'rounded border border-gray-300 bg-white px-2 py-1.5 text-sm'
const cell = 'px-3 py-2 align-middle'
const pageSize = 25
const initialFilters = { asset: '', status: '', urgency: '', search: '', reporter: '', from: '', through: '', unit: '', min: '', max: '' }

function localDay(timestamp: string) {
  const date = new Date(timestamp)
  return [date.getFullYear(), String(date.getMonth() + 1).padStart(2, '0'), String(date.getDate()).padStart(2, '0')].join('-')
}

function matches(issue: TriageIssue, filter: typeof initialFilters) {
  if (filter.asset && issue.asset.id !== filter.asset || filter.status && issue.status !== filter.status ||
      filter.urgency && issue.urgency !== filter.urgency || filter.reporter && reporter(issue) !== filter.reporter) return false
  if (filter.search && !issue.title.toLowerCase().includes(filter.search.trim().toLowerCase())) return false
  const date = localDay(issue.createdAt)
  if (filter.from && date < filter.from || filter.through && date > filter.through) return false
  const meter = issue.meterReading
  if (filter.unit && meter?.readingType !== filter.unit) return false
  if (filter.min && (!meter || meter.value < Number(filter.min))) return false
  if (filter.max && (!meter || meter.value > Number(filter.max))) return false
  return true
}

function IssueRow({ issue, selected, disabled, toggle, expanded, expand }: {
  issue: TriageIssue; selected: boolean; disabled: boolean; toggle: () => void; expanded: boolean; expand: () => void
}) {
  const action = useIssueAction()
  const [edit, setEdit] = useState<{ title: string; version: string } | null>(null)
  const patch = (fields: object, version = issue.updatedAt) => action.mutate({
    url: `/api/assets/issues/${issue.id}`, method: 'PATCH', body: { ...fields, expectedUpdatedAt: version }
  }, { onSuccess: () => setEdit(null) })
  return <>
    <tr className={selected ? 'bg-blue-50' : 'hover:bg-gray-50'}>
      <td className={cell}><input type="checkbox" aria-label={`Select ${issue.title}`} checked={selected} disabled={disabled} onChange={toggle} /></td>
      <td className={`${cell} min-w-48`}>
        {edit ? <form className="flex flex-wrap items-center gap-1" onSubmit={e => { e.preventDefault(); if (edit.title.trim()) patch({ title: edit.title.trim() }, edit.version) }}>
          <input aria-label="Issue title" autoFocus className={control} value={edit.title} disabled={action.isPending} onChange={e => setEdit({ ...edit, title: e.target.value })}
            onKeyDown={e => { if (e.key === 'Escape') { setEdit(null); action.reset() } }} />
          <button disabled={action.isPending || !edit.title.trim()} className="text-primary-700">Save</button>
          <button type="button" disabled={action.isPending} className="text-gray-600" onClick={() => { setEdit(null); action.reset() }}>Cancel</button>
        </form> : <div className="flex items-center gap-2">
          <button type="button" className="flex items-center gap-1 text-left font-medium text-primary-700" aria-expanded={expanded} onClick={expand}>
            {expanded ? <ChevronDown size={15} className="shrink-0" /> : <ChevronRight size={15} className="shrink-0" />}{issue.title}
          </button>
          {issue._count.comments > 0 && <span className="inline-flex items-center gap-1 text-xs text-gray-500" aria-label={`${issue._count.comments} comments`}>
            <MessageSquare size={13} />{issue._count.comments}
          </span>}
          <button type="button" aria-label="Rename issue" title="Rename issue" className="rounded p-1.5 text-gray-600 hover:bg-gray-100"
            onClick={() => { setEdit({ title: issue.title, version: issue.updatedAt }); action.reset() }}><Pencil size={14} /></button>
        </div>}
        {action.error && <p role="alert" className="text-xs text-red-700">{action.error.message}</p>}
      </td>
      <td className={cell}><Link className="text-primary-700 hover:underline" href={`/dashboard/assets/${issue.asset.id}?tab=issues`}>{assetLabel(issue.asset)}</Link></td>
      <td className={cell}>{reporter(issue)}</td>
      <td className={cell}><select aria-label="Issue status" className={control} value={issue.status} disabled={action.isPending || !!edit}
        onChange={e => patch({ status: e.target.value })}>{Object.entries(statusLabels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></td>
      <td className={cell}><select aria-label="Issue urgency" className={control} value={issue.urgency} disabled={action.isPending || !!edit}
        onChange={e => patch({ urgency: e.target.value })}>{Object.entries(urgencyLabels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></td>
      <td className={`${cell} whitespace-nowrap`}><time dateTime={issue.createdAt}>{new Date(issue.createdAt).toLocaleDateString()}</time></td>
      <td className={`${cell} whitespace-nowrap tabular-nums`}>{issue.meterReading ? `${issue.meterReading.value.toLocaleString()} ${issue.meterReading.readingType.toLowerCase()}` : '—'}</td>
    </tr>
    {expanded && <tr><td colSpan={8}><AssetIssueDetails issue={issue} /></td></tr>}
  </>
}

export function IssueTable({ assetId, initialIssueId }: { assetId?: string; initialIssueId?: string | null }) {
  const [filters, setFilters] = useState({ ...initialFilters, status: assetId ? '' : 'OPEN' })
  const [sort, setSort] = useState<{ field: SortField; desc: boolean }>({ field: 'createdAt', desc: true })
  const [page, setPage] = useState<number | null>(null)
  const [ids, setIds] = useState<string[]>([])
  const [expanded, setExpanded] = useState(initialIssueId ?? '')
  const [linked, setLinked] = useState<{ id: string; title: string } | null>(null)
  const query = useQuery({
    queryKey: ['all-asset-issues', 'triage', assetId ?? 'fleet'],
    queryFn: async (): Promise<TriageIssue[]> => {
      const res = await fetch('/api/assets/issues' + (assetId ? '?assetId=' + encodeURIComponent(assetId) : ''))
      if (!res.ok) throw new Error('Could not load issues.')
      return res.json()
    }
  })
  const issues = query.data ?? []
  const assets = Array.from(new Map(issues.map(i => [i.asset.id, i.asset])).values()).sort((a, b) => assetLabel(a).localeCompare(assetLabel(b)))
  const reporters = [...new Set(issues.map(reporter))].sort()
  const filtered = issues.filter(i => matches(i, filters)).sort((a, b) => compareIssues(a, b, sort.field, sort.desc))
  const pages = Math.max(1, Math.ceil(filtered.length / pageSize))
  const initialIndex = initialIssueId && page === null ? filtered.findIndex(issue => issue.id === initialIssueId) : 0
  const current = Math.min(page ?? Math.floor(Math.max(0, initialIndex) / pageSize) + 1, pages)
  const rows = filtered.slice((current - 1) * pageSize, current * pageSize)
  const selected = filtered.filter(i => ids.includes(i.id))
  const selectedAsset = selected[0]?.asset.id
  const pageAssets = new Set(rows.map(i => i.asset.id))
  const pageAsset = selectedAsset ?? (pageAssets.size === 1 ? rows[0].asset.id : '')
  const selectable = rows.filter(i => i.asset.id === pageAsset)
  const allChecked = selectable.length > 0 && selectable.every(i => ids.includes(i.id))

  function filter(key: keyof typeof filters, value: string) {
    setFilters(prev => ({ ...prev, [key]: value }))
    setPage(1); setIds([]); setExpanded(''); setLinked(null)
  }
  function sortBy(field: SortField) {
    setSort({ field, desc: sort.field === field ? !sort.desc : ['urgency', 'createdAt', 'meter'].includes(field) })
    setPage(1)
  }
  function select(next: string[]) { setIds(next); setLinked(null) }
  if (query.isPending) return <p role="status" className="p-5">Loading issues…</p>
  if (query.isError) return <p role="alert" className="p-5">{query.error.message} <button className="underline" onClick={() => query.refetch()}>Retry</button></p>
  return <section aria-label="Issue triage" className="min-w-0 space-y-3 rounded-lg border bg-white p-3 sm:p-4">
    {!assetId && <div aria-label="Fleet issue totals" className="flex flex-wrap gap-4 border-b pb-3 text-sm text-gray-700">
      <span>Open <strong>{issues.filter(i => i.status === 'OPEN').length}</strong></span>
      <span>In progress <strong>{issues.filter(i => i.status === 'IN_PROGRESS').length}</strong></span>
      <span>Resolved / closed <strong>{issues.filter(i => ['RESOLVED','CLOSED'].includes(i.status)).length}</strong></span>
    </div>}
    <div className="flex flex-wrap items-end gap-3 text-sm">
      <label className="grid gap-1">Issue title<input type="search" className={control} value={filters.search} onChange={e => filter('search', e.target.value)} /></label>
      {!assetId && <label className="grid gap-1">Asset<select aria-label="Asset" className={control} value={filters.asset} onChange={e => filter('asset', e.target.value)}>
        <option value="">All assets</option>{assets.map(a => <option key={a.id} value={a.id}>{assetLabel(a)}</option>)}</select></label>}
      <label className="grid gap-1">Status<select aria-label="Status" className={control} value={filters.status} onChange={e => filter('status', e.target.value)}>
        <option value="">All statuses</option>{Object.entries(statusLabels).map(([key,label]) => <option key={key} value={key}>{label}</option>)}</select></label>
      <label className="grid gap-1">Urgency<select aria-label="Urgency" className={control} value={filters.urgency} onChange={e => filter('urgency', e.target.value)}>
        <option value="">All urgencies</option>{Object.entries(urgencyLabels).map(([key,label]) => <option key={key} value={key}>{label}</option>)}</select></label>
      <button className="rounded px-2 py-1.5 underline" onClick={() => { setFilters(initialFilters); setIds([]); setPage(1); setExpanded(''); setLinked(null) }}>Clear filters</button>
    </div>
    <details><summary className="w-fit cursor-pointer text-sm font-medium">More filters</summary>
      <div className="mt-2 flex flex-wrap gap-3 text-sm">
        <label className="grid gap-1">Reported by<select aria-label="Reported by" className={control} value={filters.reporter} onChange={e => filter('reporter', e.target.value)}>
          <option value="">All reporters</option>{reporters.map(name => <option key={name}>{name}</option>)}</select></label>
        <label className="grid gap-1">Reported from<input type="date" className={control} value={filters.from} onChange={e => filter('from', e.target.value)} /></label>
        <label className="grid gap-1">Reported through<input type="date" className={control} value={filters.through} onChange={e => filter('through', e.target.value)} /></label>
        <label className="grid gap-1">Meter unit<select aria-label="Meter unit" className={control} value={filters.unit} onChange={e => filter('unit', e.target.value)}>
          <option value="">Hours and miles</option><option value="HOURS">Hours</option><option value="MILES">Miles</option></select></label>
        {(['min', 'max'] as const).map(key => <label key={key} className="grid gap-1">{key === 'min' ? 'Minimum reading' : 'Maximum reading'}
          <input type="number" step="any" className={`${control} w-32`} value={filters[key]} onChange={e => filter(key, e.target.value)} /></label>)}
      </div>
    </details>
    {selected.length > 0 && <IssueBulkActions key={selectedAsset} selected={selected} clear={() => setIds([])}
      onLinked={order => { setIds([]); setLinked(order) }} />}
    {linked && <p role="status" className="text-sm">Issues on work order <Link className="font-medium text-primary-700 underline" href={`/dashboard/assets/work-orders/${linked.id}`}>{linked.title}</Link></p>}
    <div className="overflow-x-auto rounded border">
      <table aria-label="Equipment issues" className="w-full divide-y text-left text-sm">
        <thead className="bg-gray-50"><tr>
          <th className={cell}><input type="checkbox" aria-label="Select page for one asset" checked={allChecked} disabled={!selectable.length}
            title={pageAsset ? 'Select issues on this page for this asset' : 'Filter by asset or select one issue first'}
            ref={el => { if (el) el.indeterminate = !allChecked && selectable.some(i => ids.includes(i.id)) }}
            onChange={() => select(allChecked ? ids.filter(id => !selectable.some(i => i.id === id)) : [...new Set([...selected.map(i => i.id), ...selectable.map(i => i.id)])])} /></th>
          {(Object.keys(columnLabels) as SortField[]).map(key => <th key={key} scope="col" className={`${cell} whitespace-nowrap`}
            aria-sort={sort.field === key ? sort.desc ? 'descending' : 'ascending' : undefined}>
            <button type="button" aria-label={`Sort by ${columnLabels[key]}`} onClick={() => sortBy(key)}>
              {columnLabels[key]} <span aria-hidden="true">{sort.field === key ? sort.desc ? '↓' : '↑' : '↕'}</span>
            </button></th>)}
        </tr></thead>
        <tbody className="divide-y">{rows.map(issue => <IssueRow key={issue.id} issue={issue} selected={ids.includes(issue.id)}
          disabled={!!selectedAsset && selectedAsset !== issue.asset.id} toggle={() => select(ids.includes(issue.id) ? ids.filter(id => id !== issue.id) : [...selected.map(i => i.id), issue.id])}
          expanded={expanded === issue.id} expand={() => setExpanded(expanded === issue.id ? '' : issue.id)} />)}
          {!rows.length && <tr><td colSpan={8} className="p-6 text-center text-gray-500">{issues.length ? 'No issues match these filters.' : 'No issues logged yet.'}</td></tr>}
        </tbody>
      </table>
    </div>
    <div className="flex items-center justify-between gap-3 text-sm">
      <span>{filtered.length} {filtered.length === 1 ? 'issue' : 'issues'}</span>
      {pages > 1 && <nav aria-label="Issue pages" className="flex items-center gap-2">
        <button className={control} disabled={current === 1} onClick={() => setPage(current - 1)}>Previous</button> {current} / {pages}
        <button className={control} disabled={current === pages} onClick={() => setPage(current + 1)}>Next</button>
      </nav>}
    </div>
  </section>
}
