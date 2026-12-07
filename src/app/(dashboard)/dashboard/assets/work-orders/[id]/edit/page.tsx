'use client'

import { useEffect, useState } from 'react'
import Link from 'next/link'
import { useParams, useRouter } from 'next/navigation'
import { WorkOrderEditor } from '@/components/work-orders/work-order-editor'
import { draftStorageKey, orderDraft, readStoredDraft, type EditableWorkOrder, type WorkOrderDraft } from '@/lib/work-orders/draft'
import { useAuthStore } from '@/store/auth'

interface EditSession {
  owner: string
  order: EditableWorkOrder
  initial: WorkOrderDraft
  baseline: WorkOrderDraft
  key?: string
}

export default function EditWorkOrderPage() {
  const { id } = useParams<{ id: string }>()
  const userId = useAuthStore(state => state.user?.id)
  const router = useRouter()
  const detail = '/dashboard/assets/work-orders/' + encodeURIComponent(id)
  const [session, setSession] = useState<EditSession | null>(null)
  const [error, setError] = useState('')
  useEffect(() => {
    if (!userId) return
    const controller = new AbortController()
    async function load(owner: string) {
      const res = await fetch('/api/work-orders/' + encodeURIComponent(id), { signal: controller.signal })
      if (!res.ok) throw new Error('Could not load work order.')
      const order: EditableWorkOrder = await res.json()
      const draft = new URLSearchParams(window.location.search).get('draft')
      const key = draft ? draftStorageKey(owner, draft) : undefined
      let baseline = orderDraft(order), initial = baseline
      if (key) {
        const saved = JSON.parse(sessionStorage.getItem(key + ':edit') ?? 'null')
        if (saved?.id !== id || typeof saved.version !== 'string') throw new Error('This edit draft is unavailable in this tab.')
        initial = readStoredDraft(sessionStorage.getItem(key))
        baseline = readStoredDraft(JSON.stringify(saved.baseline))
        order.updatedAt = saved.version
      }
      if (!controller.signal.aborted) { setSession({ order, initial, baseline, key, owner }); setError('') }
    }
    load(userId).catch(err => { if (!controller.signal.aborted) setError(err.message) })
    return () => controller.abort()
  }, [id, userId])
  if (error) return <p role="alert">{error} <Link href={detail}>View work order</Link></p>
  if (!session || session.owner !== userId || session.order.id !== id) return <p role="status">Loading work order…</p>
  return <WorkOrderEditor order={session.order} initial={session.initial} baseline={session.baseline} storageKey={session.key}
    onSaved={() => router.replace(detail)} onClose={() => {
      if (session.key) { sessionStorage.removeItem(session.key); sessionStorage.removeItem(session.key + ':edit') }
      router.replace(detail)
    }} />
}
