'use client'

import { useState } from 'react'

type Value = string | number | null

export function InlineHistoryField({ label, value, display, numeric, required, save, busy }: {
  label: string; value: Value; display?: string; numeric?: boolean; required?: boolean; busy: boolean
  save: (next: Value, previous: Value) => Promise<unknown>
}) {
  const [edit, setEdit] = useState<{ previous: Value; input: string } | null>(null)
  if (!edit) return <button type="button" className="text-left text-primary-700 hover:underline"
    aria-label={['Edit', label.toLowerCase(), display ?? value].filter(v => v != null).join(' ')}
    onClick={() => setEdit({ previous: value, input: String(value ?? '') })}>{display ?? value ?? '—'}</button>
  return <form className="flex items-center gap-2" onSubmit={async event => {
    event.preventDefault()
    const text = edit.input.trim()
    if (required && !text) return
    try {
      await save(text ? (numeric ? Number(text) : text) : null, edit.previous)
      setEdit(null)
    } catch { /* The table reports the error and retains the input for correction. */ }
  }}>
    <input className="w-32 rounded border px-2" aria-label={label} required={required} disabled={busy}
      type={numeric ? 'number' : 'text'} step={numeric ? 'any' : undefined} value={edit.input}
      onChange={event => setEdit({ ...edit, input: event.target.value })} />
    <button type="submit" disabled={busy || (required && !edit.input.trim())}>Save</button>
    <button type="button" disabled={busy} onClick={() => setEdit(null)}>Cancel</button>
  </form>
}
