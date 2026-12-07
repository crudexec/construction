'use client'

import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import Link from 'next/link'
import { ClipboardList } from 'lucide-react'
import { WorkOrderStatusSelect, workOrderStatusLabels } from './work-order-status-select'
import { assetLabel } from '@/components/assets/issue-table-data'
import { formatSchedule } from '@/lib/work-orders/schedule'
import { useFleetTable } from '@/components/assets/use-fleet-table'
import { useCurrency } from '@/hooks/useCurrency'

type Asset = { id: string; name: string; equipmentId: string | null }

interface WorkOrder {
  id: string
  title: string
  status: 'SCHEDULED' | 'IN_PROGRESS' | 'COMPLETED' | 'CANCELLED'
  scheduledDate: string | null
  scheduledEndDate: string | null
  updatedAt: string
  asset: Asset | null
  estimatedCost: number | null
  actualCost: number | null
  assignedTo: { id: string; firstName: string; lastName: string } | null
  issues: { issue: { id: string; title: string; asset: Asset } }[]
  _count: { comments: number; attachments: number }
}

async function fetchWorkOrders(forAssetId?: string): Promise<WorkOrder[]> {
  const response = await fetch(forAssetId ? `/api/work-orders?assetId=${encodeURIComponent(forAssetId)}` : '/api/work-orders')
  if (!response.ok) throw new Error('Failed to fetch work orders')
  return response.json()
}

function orderAssets(order: WorkOrder): Asset[] {
  if (order.asset) return [order.asset]
  // Older orders can be associated with assets solely through their issues.
  return [...new Map(order.issues.map(({ issue }) => [issue.asset.id, issue.asset])).values()]
}

export function WorkOrderTable({ forAssetId }: { forAssetId?: string }) {
  const { format: formatCurrency } = useCurrency()
  const [assetId, setAssetId] = useState('')
  const [status, setStatus] = useState('')
  const { data: workOrders = [], isLoading, isError, refetch } = useQuery({
    queryKey: forAssetId ? ['work-orders', 'asset', forAssetId] : ['work-orders'],
    queryFn: () => fetchWorkOrders(forAssetId),
    refetchOnWindowFocus: 'always'
  })

  const assets = [...new Map(workOrders.flatMap(orderAssets).map(asset => [asset.id, asset])).values()]
    .sort((a, b) => assetLabel(a).localeCompare(assetLabel(b), undefined, { numeric: true }))
  const filteredOrders = workOrders.filter(order =>
    (!assetId || orderAssets(order).some(asset => asset.id === assetId)) && (!status || order.status === status)
  )
  const table = useFleetTable(filteredOrders, {
    title: o => o.title, asset: o => orderAssets(o).map(assetLabel).join(', '), issues: o => o.issues.length,
    scheduledDate: o => o.scheduledDate ? new Date(o.scheduledDate) : null, updatedAt: o => new Date(o.updatedAt),
    cost: o => o.estimatedCost, assigned: o => o.assignedTo && o.assignedTo.firstName + ' ' + o.assignedTo.lastName,
    status: o => workOrderStatusLabels[o.status]
  }, 'work orders')
  const { rows: visibleOrders, header: sortHeader } = table

  return (
    <div className="bg-white rounded-lg shadow border overflow-hidden">
      {workOrders.length > 0 && (
        <div className="flex flex-wrap items-end gap-3 border-b p-4 text-sm">
          {!forAssetId && <label className="grid gap-1">Asset
            <select aria-label="Filter by asset" value={assetId} onChange={event => setAssetId(event.target.value)} className="max-w-full rounded border bg-white px-2 py-1.5">
              <option value="">All assets</option>
              {assets.map(asset => <option key={asset.id} value={asset.id}>{assetLabel(asset)}</option>)}
            </select>
          </label>}
          <label className="grid gap-1">Status
            <select aria-label="Filter by status" value={status} onChange={event => setStatus(event.target.value)} className="rounded border bg-white px-2 py-1.5">
              <option value="">All statuses</option>
              {Object.entries(workOrderStatusLabels).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
            </select>
          </label>
          {table.search}
          {(assetId || status || table.query) && <button className="px-2 py-1.5 underline" onClick={() => { setAssetId(''); setStatus(''); table.clearSearch() }}>Clear filters</button>}
        </div>
      )}
      {isError ? (
        <p role="alert" className="p-4">Could not load work orders. <button className="underline" onClick={() => refetch()}>Retry</button></p>
      ) : isLoading ? (
        <div className="flex justify-center items-center h-32">
          <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary-600"></div>
        </div>
      ) : workOrders.length === 0 ? (
        <div className="text-center py-12">
          <ClipboardList className="h-12 w-12 mx-auto text-gray-300 mb-3" />
          <p className="text-gray-500">{forAssetId ? 'No work orders for this asset yet.' : 'No work orders yet'}</p>
        </div>
      ) : !visibleOrders.length ? (
        <p role="status" className="p-6 text-center text-gray-500">No work orders match these filters.</p>
      ) : (
        <div className="overflow-x-auto">
          <table className="min-w-full divide-y divide-gray-200">
            <thead className="bg-gray-50">
              <tr>
                {sortHeader('title', 'Title')}
                {!forAssetId && sortHeader('asset', 'Asset')}
                {sortHeader('issues', 'Issues')}
                {sortHeader('scheduledDate', 'Scheduled')}
                {sortHeader('updatedAt', 'Last updated', true)}
                {sortHeader('cost', 'Est. Cost')}
                {sortHeader('assigned', 'Assigned')}
                {sortHeader('status', 'Status')}
              </tr>
            </thead>
            <tbody className="bg-white divide-y divide-gray-200">
              {visibleOrders.map((wo) => (
                <tr key={wo.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4">
                    <Link href={`/dashboard/assets/work-orders/${wo.id}`} className="text-sm font-medium text-primary-600 hover:text-primary-800">{wo.title}</Link>
                  </td>
                  {!forAssetId && <td className="px-6 py-4">
                    {orderAssets(wo).map(asset => <p key={asset.id} className="text-xs text-gray-500">{assetLabel(asset)}</p>)}
                  </td>}
                  <td className="px-6 py-4 text-sm text-gray-500">{wo.issues.length} issue{wo.issues.length !== 1 ? 's' : ''}</td>
                  <td className="px-6 py-4 text-sm text-gray-500">{formatSchedule(wo.scheduledDate, wo.scheduledEndDate)}</td>
                  <td className="px-6 py-4 text-sm text-gray-500"><time dateTime={wo.updatedAt}>{new Date(wo.updatedAt).toLocaleString(undefined, { dateStyle: 'short', timeStyle: 'short' })}</time></td>
                  <td className="px-6 py-4 text-sm text-gray-500">{wo.estimatedCost != null ? formatCurrency(wo.estimatedCost) : '—'}</td>
                  <td className="px-6 py-4 text-sm text-gray-500">{wo.assignedTo ? `${wo.assignedTo.firstName} ${wo.assignedTo.lastName}` : '—'}</td>
                  <td className="px-6 py-4"><WorkOrderStatusSelect order={wo} label={`Status for ${wo.title}`} /></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
