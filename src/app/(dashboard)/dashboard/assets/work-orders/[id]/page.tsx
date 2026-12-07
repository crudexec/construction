'use client'

import { useState } from 'react'
import { useParams } from 'next/navigation'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import Link from 'next/link'
import { ArrowLeft, AlertCircle, Upload, FileText, Pencil } from 'lucide-react'
import toast from 'react-hot-toast'
import { useCurrency } from '@/hooks/useCurrency'
import { formatSchedule } from '@/lib/work-orders/schedule'
import { ImportSourceDetails } from '@/components/assets/import-source-details'

import { OrderIssues, type OrderIssue } from '@/components/work-orders/order-issues'
import { WorkOrderStatusSelect } from '@/components/work-orders/work-order-status-select'
import { WorkOrderEditor } from '@/components/work-orders/work-order-editor'
import { WorkOrderDescription } from '@/components/work-orders/description-editor'
import { orderDraft, type EditableWorkOrder } from '@/lib/work-orders/draft'

interface WorkOrderDetail extends EditableWorkOrder {
  createdAt: string
  sourceData?: unknown
  sourceCreatedByName?: string | null
  status: 'SCHEDULED' | 'IN_PROGRESS' | 'COMPLETED' | 'CANCELLED'
  createdBy: { id: string; firstName: string; lastName: string }
  issues: { issue: OrderIssue }[]
  comments: { id: string; content: string; createdAt: string; author: { id: string; firstName: string; lastName: string } }[]
  attachments: { id: string; fileName: string; fileSize: number; url: string; createdAt: string }[]
}

function getToken() {
  return document.cookie
    .split('; ')
    .find(row => row.startsWith('auth-token='))
    ?.split('=')[1]
}

async function fetchWorkOrder(id: string): Promise<WorkOrderDetail> {
  const response = await fetch(`/api/work-orders/${id}`, { headers: { 'Authorization': `Bearer ${getToken()}` } })
  if (!response.ok) throw new Error('Failed to fetch work order')
  return response.json()
}

function formatFileSize(bytes: number) {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

export default function WorkOrderDetailPage() {
  const params = useParams()
  const queryClient = useQueryClient()
  const { format: formatCurrency } = useCurrency()
  const id = params.id as string
  const [commentDraft, setCommentDraft] = useState('')
  const [editing, setEditing] = useState<WorkOrderDetail | null>(null)

  const { data: wo, isLoading, refetch } = useQuery({
    queryKey: ['work-order', id], refetchOnWindowFocus: 'always',
    queryFn: () => fetchWorkOrder(id)
  })

  const commentMutation = useMutation({
    mutationFn: async (content: string) => {
      const response = await fetch(`/api/work-orders/${id}/comments`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${getToken()}` },
        body: JSON.stringify({ content })
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to add comment')
      return result
    },
    onSuccess: () => {
      setCommentDraft('')
      refetch()
    },
    onError: (error: Error) => toast.error(error.message)
  })

  const uploadMutation = useMutation({
    mutationFn: async (file: File) => {
      const formData = new FormData()
      formData.append('file', file)
      const response = await fetch(`/api/work-orders/${id}/attachments`, {
        method: 'POST',
        headers: { 'Authorization': `Bearer ${getToken()}` },
        body: formData
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to upload')
      return result
    },
    onSuccess: () => {
      toast.success('Uploaded')
      refetch()
      queryClient.invalidateQueries({ queryKey: ['asset-files'] })
    },
    onError: (error: Error) => toast.error(error.message)
  })

  if (isLoading) {
    return (
      <div className="flex justify-center items-center h-64">
        <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-primary-600"></div>
      </div>
    )
  }

  if (!wo) {
    return (
      <div className="text-center py-12">
        <AlertCircle className="h-12 w-12 text-red-500 mx-auto mb-4" />
        <h2 className="text-xl font-semibold text-gray-900 mb-2">Work Order Not Found</h2>
        <Link href="/dashboard/assets/work-orders" className="bg-primary-600 text-white px-4 py-2 rounded-md hover:bg-primary-700">Back to Work Orders</Link>
      </div>
    )
  }

  return (
    <div className="space-y-6 max-w-4xl">
      <div className="flex items-center space-x-4">
        <Link href="/dashboard/assets/work-orders" aria-label="Back to Work Orders" className="text-gray-600 hover:text-gray-900">
          <ArrowLeft className="h-6 w-6" />
        </Link>
        <div className="flex-1">
          <h1 className="text-2xl font-bold text-gray-900">{wo.title}</h1>
          {wo.asset && <Link className="text-sm text-primary-700" href={`/dashboard/assets/${wo.asset.id}`}>{wo.asset.name}</Link>}
          <ImportSourceDetails value={wo.sourceData} />
        </div>
        <WorkOrderStatusSelect order={wo} label="Work order status" disabled={!!editing}>
          <button type="button" onClick={() => setEditing(wo)}
            className="flex items-center gap-2 rounded-md border bg-white px-3 py-2 text-sm font-medium"><Pencil size={15} />Edit work order</button>
        </WorkOrderStatusSelect>
      </div>

      <section aria-label="Description" className="rounded-lg border bg-white p-6 shadow-sm">
        <h2 className="mb-3 text-lg font-medium text-gray-900">Description</h2>
        {wo.descriptionFormat ? <WorkOrderDescription value={wo.descriptionFormat} /> :
          <p className="whitespace-pre-wrap break-words text-base leading-7">{wo.description || 'No description added.'}</p>}
      </section>
      <div className="bg-white rounded-lg shadow border p-6 grid grid-cols-2 md:grid-cols-4 gap-4">
        <div>
          <label className="block text-xs font-medium text-gray-500 mb-1">Scheduled</label>
          <p className="text-sm text-gray-900 py-1.5">{formatSchedule(wo.scheduledDate, wo.scheduledEndDate)}</p>
        </div>
        <div>
          <label className="block text-xs font-medium text-gray-500 mb-1">Assigned To</label>
          <p className="text-sm text-gray-900 py-1.5">{wo.assignedTo ? `${wo.assignedTo.firstName} ${wo.assignedTo.lastName}` : '—'}</p>
        </div>
        <div>
          <label className="block text-xs font-medium text-gray-500 mb-1">Created By</label>
          <p className="text-sm text-gray-900 py-1.5">{wo.sourceData ? wo.sourceCreatedByName || 'Not recorded in source' : `${wo.createdBy.firstName} ${wo.createdBy.lastName}`}</p>
        </div>
        <div>
          <label className="block text-xs font-medium text-gray-500 mb-1">Estimated Duration</label>
          <p className="text-sm text-gray-900 py-1.5">{wo.estimatedDuration != null ? `${wo.estimatedDuration} hrs` : '—'}</p>
        </div>
        <div>
          <label className="block text-xs font-medium text-gray-500 mb-1">Actual Duration (hrs)</label>
          <p className="text-sm text-gray-900 py-1.5">{wo.actualDuration ?? '—'}</p>
        </div>
        <div>
          <label className="block text-xs font-medium text-gray-500 mb-1">Estimated Cost</label>
          <p className="text-sm text-gray-900 py-1.5">{wo.estimatedCost != null ? formatCurrency(wo.estimatedCost) : '—'}</p>
        </div>
        <div>
          <label className="block text-xs font-medium text-gray-500 mb-1">Actual Cost</label>
          <p className="text-sm text-gray-900 py-1.5">{wo.actualCost != null ? formatCurrency(wo.actualCost) : '—'}</p>
        </div>
        {[['Created', wo.createdAt], ['Last updated', wo.updatedAt]].map(([label, value]) => (
          <div key={label}>
            <p className="text-xs font-medium text-gray-500">{label}</p>
            <time dateTime={value} className="text-sm text-gray-900">{new Date(value).toLocaleString()}</time>
          </div>
        ))}
      </div>
      {editing && <WorkOrderEditor modal initial={orderDraft(editing)} order={editing}
        onTransfer={() => setEditing(null)} onClose={() => setEditing(null)} onSaved={() => setEditing(null)} />}

      <OrderIssues orderId={id} assetId={wo.asset?.id} links={wo.issues} />

      <div className="bg-white rounded-lg shadow border p-6">
        <h3 className="text-lg font-medium text-gray-900 mb-3 flex items-center gap-2"><FileText className="h-4 w-4" /> Attachments</h3>
        <label className="inline-flex items-center gap-2 text-sm bg-white border border-gray-300 text-gray-700 px-3 py-1.5 rounded-md hover:bg-gray-50 cursor-pointer mb-3">
          <Upload className="h-4 w-4" /> Upload File
          <input type="file" className="hidden" onChange={(e) => { const f = e.target.files?.[0]; if (f) uploadMutation.mutate(f); e.target.value = '' }} />
        </label>
        {wo.attachments.length === 0 ? (
          <p className="text-sm text-gray-400">No attachments</p>
        ) : (
          <div className="space-y-1">
            {wo.attachments.map((a) => (
              <a key={a.id} href={a.url} target="_blank" rel="noreferrer" className="flex items-center justify-between text-sm hover:bg-gray-50 rounded-md px-2 py-1.5">
                <span className="text-primary-600">{a.fileName}</span>
                <span className="text-xs text-gray-400">{formatFileSize(a.fileSize)}</span>
              </a>
            ))}
          </div>
        )}
      </div>

      <div className="bg-white rounded-lg shadow border p-6">
        <h3 className="text-lg font-medium text-gray-900 mb-3">Comments</h3>
        <div className="space-y-2 mb-3">
          {wo.comments.length === 0 ? (
            <p className="text-sm text-gray-400">No comments yet</p>
          ) : wo.comments.map((c) => (
            <div key={c.id} className="bg-gray-50 rounded-md border p-3 text-sm">
              <p className="text-gray-800">{c.content}</p>
              <p className="text-xs text-gray-400 mt-1">{c.author.firstName} {c.author.lastName} · {new Date(c.createdAt).toLocaleString()}</p>
            </div>
          ))}
        </div>
        <div className="flex gap-2">
          <input type="text" value={commentDraft} onChange={(e) => setCommentDraft(e.target.value)} placeholder="Add a comment..." className="flex-1 text-sm border border-gray-300 rounded-md px-3 py-2" />
          <button
            onClick={() => commentDraft.trim() && commentMutation.mutate(commentDraft.trim())}
            disabled={commentMutation.isPending || !commentDraft.trim()}
            className="text-sm bg-primary-600 text-white px-4 py-2 rounded-md hover:bg-primary-700 disabled:opacity-50"
          >
            Post
          </button>
        </div>
      </div>
    </div>
  )
}
