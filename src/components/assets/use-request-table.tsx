'use client'
import { useState } from 'react'

export function useRequestTable(resetPage: () => void) {
  const [query, setQuery] = useState('')
  const [sort, setSort] = useState({ field: 'Date', direction: 'desc' })
  const params = new URLSearchParams({ q: query, sort: sort.field, direction: sort.direction })
  const search = <input type="search" aria-label="Search asset requests" placeholder="Search asset requests" className="min-h-9 rounded border px-2 text-sm" value={query} onChange={event => {
    setQuery(event.target.value)
    resetPage()
  }} />
  function heading(label: string) {
    if (label === '#' || label === 'Actions') return label
    return <button type="button" aria-label={`Sort by ${label}`} onClick={() => {
      setSort({ field: label, direction: sort.field === label && sort.direction === 'asc' ? 'desc' : 'asc' })
      resetPage()
    }}>{label} {sort.field === label && (sort.direction === 'asc' ? '↑' : '↓')}</button>
  }
  return { params: params.toString(), search, heading }
}
