'use client'

import { useEffect, useRef, useState } from 'react'
import type { AssetStatus } from '@prisma/client'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import toast from 'react-hot-toast'
import { AssetCategoryField } from './asset-category-field'
import { AssetStatusSelect } from './asset-status-select'
import { AssetLocationSelect, locationFields } from './asset-context-fields'

const labels = { type: 'Type', category: 'Category', status: 'Status', location: 'Location' }
type Field = keyof typeof labels
type StatusChoice = { status: AssetStatus; statusDefinitionId: string }

export function AssetBulkEditor({ assetIds, onClose, onSaved }: {
  assetIds: string[]; onClose: () => void; onSaved: () => void
}) {
  const dialog = useRef<HTMLDialogElement>(null)
  const client = useQueryClient()
  const [enabled, setEnabled] = useState({ type: false, category: false, status: false, location: false })
  const [type, setType] = useState('')
  const [category, setCategory] = useState('')
  const [clearCategory, setClearCategory] = useState(false)
  const [status, setStatus] = useState<StatusChoice>({ status: 'AVAILABLE', statusDefinitionId: '' })
  const [location, setLocation] = useState('choose')
  const definitions = useQuery({
    queryKey: ['asset-statuses', 'active'],
    queryFn: async (): Promise<{ id: string; name: string; baseStatus: AssetStatus }[]> => {
      const res = await fetch('/api/asset-statuses')
      if (!res.ok) throw new Error('Could not load company statuses.')
      return res.json()
    },
    enabled: enabled.status,
  })

  useEffect(() => {
    const element = dialog.current!
    element.showModal()
    return () => element.close()
  }, [])

  const save = useMutation({
    mutationFn: async () => {
      const changes = {
        ...(enabled.type && { type }),
        ...(enabled.category && { category: clearCategory ? null : category.trim() }),
        ...(enabled.status && { status: status.status, statusDefinitionId: status.statusDefinitionId || null }),
        ...(enabled.location && locationFields(location)),
      }
      const response = await fetch('/api/assets', {
        method: 'PATCH', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ assetIds, changes })
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Could not update selected assets.')
      return result.count as number
    },
    onSuccess: async count => {
      const keys = ['assets', 'asset', 'asset-categories', 'asset-statuses', 'asset-history', 'asset-job-assignments']
      await Promise.all(keys.map(key => client.invalidateQueries({ queryKey: [key] })))
      toast.success(`Updated ${count} ${count === 1 ? 'asset' : 'assets'}`)
      onSaved()
    }
  })
  const valid = Object.values(enabled).some(Boolean) && (!enabled.type || !!type) &&
    (!enabled.category || clearCategory || !!category.trim()) && (!enabled.location || location !== 'choose')
  const countLabel = `${assetIds.length} ${assetIds.length === 1 ? 'asset' : 'assets'}`

  return <dialog ref={dialog} aria-labelledby="bulk-edit-title" onCancel={event => {
    event.preventDefault()
    if (!save.isPending) onClose()
  }} className="m-auto max-h-[90dvh] w-[min(30rem,94vw)] overflow-y-auto rounded-lg border bg-white p-5 shadow-xl backdrop:bg-black/40">
    <h2 id="bulk-edit-title" className="text-lg font-semibold">Bulk edit assets</h2>
    <p className="mt-1 text-sm text-gray-600">Choose which fields to update on {countLabel}.</p>
    <fieldset disabled={save.isPending} className="my-4 space-y-2">
      {(Object.keys(labels) as Field[]).map(field => <div key={field} className="rounded-md border p-3">
        <label className="flex items-center gap-2 text-sm font-medium">
          <input type="checkbox" aria-label={`Change ${labels[field].toLowerCase()}`} checked={enabled[field]}
            onChange={event => setEnabled({ ...enabled, [field]: event.target.checked })} />{labels[field]}
        </label>
        {enabled[field] && <div className="mt-2">
          {field === 'type' && <select aria-label="Asset type" value={type} onChange={event => setType(event.target.value)}
            className="w-full rounded-md border px-3 py-2">
            <option value="" disabled>Choose a type</option><option value="VEHICLE">Vehicle</option>
            <option value="EQUIPMENT">Equipment</option><option value="TOOL">Tool</option>
          </select>}
          {field === 'category' && <>
            {!clearCategory && <AssetCategoryField type={enabled.type && type || 'all'} value={category} onChange={setCategory} />}
            <label className="mt-2 flex items-center gap-2 text-sm"><input type="checkbox" checked={clearCategory}
              onChange={event => setClearCategory(event.target.checked)} />Clear category</label>
          </>}
          {field === 'status' && <>
            <label htmlFor="bulk-asset-status" className="sr-only">New status</label>
            <AssetStatusSelect id="bulk-asset-status" {...status} definitions={definitions.data ?? []} onChange={setStatus} />
            {definitions.isError && <p role="alert" className="text-sm text-red-700">Could not load company statuses. <button onClick={() => definitions.refetch()} className="underline">Retry</button></p>}
          </>}
          {field === 'location' && <AssetLocationSelect value={location} onChange={setLocation} currentLabel="Choose a job or yard" />}
        </div>}
      </div>)}
    </fieldset>
    {save.error && <p role="alert" className="mb-3 text-sm text-red-700">{save.error.message}</p>}
    <div className="flex justify-end gap-2">
      <button disabled={save.isPending} onClick={onClose} className="rounded-md border px-3 py-2 text-sm">Cancel</button>
      <button disabled={!valid || save.isPending} onClick={() => save.mutate()} className="rounded-md bg-primary-600 px-3 py-2 text-sm text-white disabled:opacity-50">
        {save.isPending ? 'Updating…' : `Update ${countLabel}`}
      </button>
    </div>
  </dialog>
}
