'use client'

import { useEffect, useRef, useState } from 'react'
import { Columns3 } from 'lucide-react'

export const assetColumns = [
  { id: 'equipmentId', label: 'Equipment ID', width: 120 },
  { id: 'name', label: 'Asset', width: 210 },
  { id: 'makeModel', label: 'Make / Model', width: 150 },
  { id: 'type', label: 'Type', width: 100 },
  { id: 'category', label: 'Category', width: 120 },
  { id: 'status', label: 'Status', width: 112 },
  { id: 'location', label: 'Location', width: 140 },
  { id: 'assignee', label: 'Assignment', width: 135 },
  { id: 'hours', label: 'Hours', width: 95 },
  { id: 'cost', label: 'Purchase price', width: 130 },
  { id: 'licensePlate', label: 'License plate', width: 120 },
] as const
export type ColumnId = typeof assetColumns[number]['id']
type Layout = { hidden: ColumnId[]; widths: Partial<Record<ColumnId, number>> }
const defaults: Layout = { hidden: ['hours', 'licensePlate'], widths: {} }
const minWidth = 72
const maxWidth = 720
function clamp(width: number) {
  return Math.min(maxWidth, Math.max(minWidth, Math.round(width)))
}

function readLayout(key: string): Layout {
  try {
    const saved = JSON.parse(localStorage.getItem(key) ?? 'null')
    if (!saved || !Array.isArray(saved.hidden)) return defaults
    const hidden = assetColumns.map(c => c.id).filter(id => saved.hidden.includes(id))
    if (hidden.length === assetColumns.length) return defaults
    const widths: Layout['widths'] = {}
    for (const { id } of assetColumns) {
      if (Number.isFinite(saved.widths?.[id])) widths[id] = clamp(saved.widths[id])
    }
    return { hidden, widths }
  } catch { return defaults }
}

export function useAssetTableColumns(companyId?: string, userId?: string) {
  const key = companyId && userId ? `asset-table-columns:v1:${companyId}:${userId}` : null
  const [stored, setStored] = useState<{ key: string | null; layout: Layout }>({ key: null, layout: defaults })
  useEffect(() => {
    setStored({ key, layout: key ? readLayout(key) : defaults })
  }, [key])
  const layout = stored.key === key ? stored.layout : defaults
  const columns = assetColumns.filter(c => !layout.hidden.includes(c.id))
  function update(next: Layout) {
    setStored({ key, layout: next })
    if (key) {
      try { localStorage.setItem(key, JSON.stringify(next)) } catch { /* Layout still applies for this session. */ }
    }
  }
  return {
    columns, layout,
    resize: (id: ColumnId, width: number) => update({ ...layout, widths: { ...layout.widths, [id]: clamp(width) } }),
    toggle: (id: ColumnId) => {
      const hidden = layout.hidden.includes(id) ? layout.hidden.filter(item => item !== id) : [...layout.hidden, id]
      if (hidden.length < assetColumns.length) update({ ...layout, hidden })
    },
    reset: () => update(defaults),
  }
}

export function AssetColumnSettings({ settings }: { settings: ReturnType<typeof useAssetTableColumns> }) {
  const dialog = useRef<HTMLDialogElement>(null)
  return <>
    <button type="button" onClick={() => dialog.current?.showModal()} className="flex min-h-11 items-center justify-center gap-1 rounded border px-2 text-xs hover:bg-gray-50 sm:min-h-8">
      <Columns3 className="h-3.5 w-3.5" />Columns
    </button>
    <dialog ref={dialog} aria-labelledby="asset-columns-title" className="m-auto max-h-[90dvh] w-[min(94vw,26rem)] overflow-y-auto rounded-lg border bg-white p-4 shadow-xl backdrop:bg-black/40">
      <h2 id="asset-columns-title" className="text-lg font-semibold">Asset columns</h2>
      <p className="mt-1 text-sm text-gray-600">Choose columns and adjust their widths.</p>
      <div className="my-3 divide-y">{assetColumns.map(({ id, label, width }) => {
        const visible = !settings.layout.hidden.includes(id)
        const pixels = settings.layout.widths[id] ?? width
        return <div key={id} className="grid grid-cols-[1fr_6rem_3rem] items-center gap-2 py-1.5 text-sm">
          <label className="flex items-center gap-2"><input type="checkbox" checked={visible}
            disabled={visible && settings.columns.length === 1} onChange={() => settings.toggle(id)} />{label}</label>
          <input type="range" aria-label={`${label} width`} min={minWidth} max={maxWidth} value={pixels} disabled={!visible}
            onChange={e => settings.resize(id, Number(e.target.value))} className="w-full" />
          <span className="text-right text-xs tabular-nums text-gray-600">{pixels} px</span>
        </div>
      })}</div>
      <div className="flex items-center justify-between">
        <button type="button" onClick={settings.reset} className="text-sm underline">Restore defaults</button>
        <button type="button" onClick={() => dialog.current?.close()} className="rounded bg-primary-600 px-3 py-2 text-sm text-white">Done</button>
      </div>
    </dialog>
  </>
}

export function ResizeHandle({ label, width, resize }: { label: string; width: number; resize: (width: number) => void }) {
  const drag = useRef<{ x: number; width: number } | null>(null)
  return <span role="separator" aria-orientation="vertical" aria-label={`Resize ${label}`} tabIndex={0}
    aria-valuemin={minWidth} aria-valuemax={maxWidth} aria-valuenow={width}
    className="absolute inset-y-0 right-0 w-2 cursor-col-resize touch-none border-r border-gray-300 hover:border-primary-600 focus-visible:bg-primary-200"
    onKeyDown={e => {
      if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
        e.preventDefault()
        resize(width + (e.key === 'ArrowLeft' ? -8 : 8))
      }
    }}
    onPointerDown={e => {
      if (e.button !== 0) return
      drag.current = { x: e.clientX, width }
      e.currentTarget.setPointerCapture(e.pointerId)
    }}
    onPointerMove={e => { if (drag.current) resize(drag.current.width + e.clientX - drag.current.x) }}
    onLostPointerCapture={() => { drag.current = null }}
  />
}
