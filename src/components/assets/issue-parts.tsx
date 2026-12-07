'use client'

import { useRef, useState } from 'react'
import { X } from 'lucide-react'
import { useIssueAction } from '@/components/work-orders/use-issue-action'

export interface IssuePart { id: string; name: string; checked: boolean }

export function IssueParts({ issueId, parts }: { issueId: string; parts: IssuePart[] }) {
  const [name, setName] = useState('')
  const pendingId = useRef<string | null>(null)
  const [pendingCheck, setPendingCheck] = useState<{ id: string; checked: boolean } | null>(null)
  const isChecked = (part: IssuePart) => pendingCheck?.id === part.id ? pendingCheck.checked : part.checked
  const action = useIssueAction()
  const url = `/api/assets/issues/${issueId}/parts`
  return <details className="rounded border bg-white px-3 py-2">
    <summary className="cursor-pointer text-sm font-medium">Parts needed <span className="text-gray-500">({parts.filter(isChecked).length}/{parts.length} ready)</span></summary>
    <fieldset disabled={action.isPending} className="mt-2 space-y-2">
      {parts.map(part => <div key={part.id} className="flex items-center justify-between gap-2 text-sm">
        <label className="flex min-w-0 items-center gap-2 break-words py-1">
          <input type="checkbox" checked={isChecked(part)} onChange={event => {
            const checked = event.target.checked
            setPendingCheck({ id: part.id, checked })
            action.mutate({ url: url + '?partId=' + encodeURIComponent(part.id), method: 'PATCH', body: { checked } },
              { onSettled: () => setPendingCheck(null) })
          }} />{part.name}
        </label>
        <button type="button" aria-label={`Remove part ${part.name}`} className="rounded p-2 text-gray-600 hover:bg-gray-100"
          onClick={() => action.mutate({ url: url + '?partId=' + encodeURIComponent(part.id), method: 'DELETE' })}><X size={15} /></button>
      </div>)}
      <form className="flex gap-2" onSubmit={event => {
        event.preventDefault()
        if (!name.trim()) return
        pendingId.current ??= crypto.randomUUID()
        action.mutate({ url, method: 'POST', body: { name, clientPartId: pendingId.current } }, {
          onSuccess: () => { setName(''); pendingId.current = null }
        })
      }}>
        <input aria-label="Part name" placeholder="Part name" className="min-w-0 flex-1 rounded border px-2 py-1.5 text-sm" value={name} onChange={e => { setName(e.target.value); pendingId.current = null }} />
        <button disabled={!name.trim()} className="rounded border px-3 py-1 text-sm disabled:opacity-50">Add part</button>
      </form>
    </fieldset>
    {action.error && <p role="alert" className="text-sm text-red-700">{action.error.message}</p>}
  </details>
}
