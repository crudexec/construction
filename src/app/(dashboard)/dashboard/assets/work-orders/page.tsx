'use client'

import { useState } from 'react'
import { Plus } from 'lucide-react'
import { WorkOrderTable } from '@/components/work-orders/work-order-table'
import { WorkOrderEditor } from '@/components/work-orders/work-order-editor'
import { emptyDraft } from '@/lib/work-orders/draft'

export default function WorkOrdersPage() {
  const [showForm, setShowForm] = useState(false)
  const [draft, setDraft] = useState(emptyDraft)

  function resetEditor() {
    setShowForm(false)
    setDraft(emptyDraft)
  }

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Work Orders</h1>
          <p className="text-sm text-gray-600">Scheduled repairs and service for your assets</p>
        </div>
        <button onClick={() => setShowForm(true)} className="bg-primary-600 text-white px-4 py-2 rounded-md hover:bg-primary-700 flex items-center gap-2">
          <Plus className="h-4 w-4" />
          New Work Order
        </button>
      </div>

      <WorkOrderTable />

      {showForm && <WorkOrderEditor modal initial={draft}
        onClose={value => { setDraft(value); setShowForm(false) }}
        onSaved={resetEditor} onTransfer={resetEditor} />}
    </div>
  )
}
