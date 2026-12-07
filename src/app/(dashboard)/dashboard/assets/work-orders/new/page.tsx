'use client'

import { useEffect, useState } from 'react'
import Link from 'next/link'
import { useRouter } from 'next/navigation'
import { WorkOrderEditor } from '@/components/work-orders/work-order-editor'
import { draftStorageKey, emptyDraft, readStoredDraft, type WorkOrderDraft } from '@/lib/work-orders/draft'
import { useAuthStore } from '@/store/auth'

const ordersUrl = '/dashboard/assets/work-orders'

export default function NewWorkOrderPage() {
  const router = useRouter()
  const userId = useAuthStore(state => state.user?.id)
  const [draft, setDraft] = useState<{ owner: string; key?: string; value: WorkOrderDraft } | null>(null)
  const [error, setError] = useState('')
  useEffect(() => {
    if (!userId) return
    const id = new URLSearchParams(window.location.search).get('draft')
    try {
      const key = id ? draftStorageKey(userId, id) : undefined
      setDraft({ owner: userId, key, value: key ? readStoredDraft(sessionStorage.getItem(key)) : emptyDraft })
      setError('')
    } catch {
      setError('This draft is unavailable in this tab. Open a new work order from the list.')
    }
  }, [userId])
  if (error) return <div role="alert">{error} <Link className="underline" href={ordersUrl}>Work Orders</Link></div>
  if (!draft || draft.owner !== userId) return <p role="status">Loading draft…</p>
  return <WorkOrderEditor initial={draft.value} storageKey={draft.key}
    onSaved={id => router.replace(ordersUrl + '/' + id)}
    onClose={() => {
      if (draft.key) sessionStorage.removeItem(draft.key)
      router.replace(ordersUrl)
    }} />
}
