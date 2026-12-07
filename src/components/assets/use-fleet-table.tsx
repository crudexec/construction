'use client'

import { useState } from 'react'

type Cell = string | number | Date | null | undefined
type Column<Row> = (row: Row) => Cell
const collator = new Intl.Collator(undefined, { sensitivity: 'base', numeric: true })

function searchable(value: Cell) {
  if (value instanceof Date) return value.toISOString() + ' ' + value.toLocaleDateString()
  return String(value ?? '')
}

export function useFleetTable<Row, Key extends string>(
  records: Row[], columns: Record<Key, Column<Row>>, label: string
) {
  const [query, setQuery] = useState('')
  const [sort, setSort] = useState<{ key: Key; descending: boolean } | null>(null)
  const terms = query.trim().toLocaleLowerCase().split(/\s+/).filter(Boolean)
  const rows = records.filter(row => {
    if (!terms.length) return true
    const values = (Object.values(columns) as Column<Row>[]).map(get => searchable(get(row))).join(' ').toLocaleLowerCase()
    return terms.every(term => values.includes(term))
  })
  if (sort) rows.sort((a, b) => {
    const left = columns[sort.key](a)?.valueOf(), right = columns[sort.key](b)?.valueOf()
    if (left == null || right == null) return Number(left == null) - Number(right == null)
    const delta = typeof left === 'number' && typeof right === 'number' ? left - right : collator.compare(String(left), String(right))
    return sort.descending ? -delta : delta
  })
  function header(key: Key, name: string, startDescending = false) {
    const active = sort?.key === key
    return <th key={key} scope="col" aria-sort={active ? (sort.descending ? 'descending' : 'ascending') : undefined}
      className="px-6 py-3 text-left text-xs font-medium text-gray-500">
      <button type="button" aria-label={'Sort by ' + name} className="whitespace-nowrap uppercase hover:text-gray-900"
        onClick={() => setSort({ key, descending: active ? !sort.descending : startDescending })}>
        {name} <span aria-hidden="true">{active ? (sort.descending ? '↓' : '↑') : '↕'}</span>
      </button>
    </th>
  }
  const search = <input type="search" value={query} onChange={event => setQuery(event.target.value)}
    className="max-w-full rounded border px-3 py-1.5 text-sm" aria-label={'Search ' + label} placeholder={'Search ' + label} />
  return { rows, header, search, query, clearSearch: () => setQuery('') }
}
