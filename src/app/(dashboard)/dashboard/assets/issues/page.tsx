'use client'
import { useState } from 'react'
import Link from 'next/link'
import { Plus, ClipboardList } from 'lucide-react'
import { AssetIssueDialog } from '@/components/assets/asset-issue-dialog'
import { assetButton, assetPrimary } from '@/components/assets/asset-request-dialog'
import { IssueTable } from '@/components/assets/issue-table'
export default function AssetIssuesDashboardPage() {
  const [showForm, setShowForm] = useState(false)
  return <div className="space-y-6">
      <Link href="/dashboard/assets" className="inline-flex text-sm font-medium text-primary-600 hover:text-primary-800">
        ← Back to Assets
      </Link>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Equipment Issues</h1>
          <p className="text-sm text-gray-600">All reported issues across your fleet</p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
        <Link
          href="/dashboard/assets/work-orders"
          className={assetButton}
        >
          <ClipboardList className="h-4 w-4" />
          Work Orders
        </Link>
        <button type="button" className={assetPrimary} onClick={() => setShowForm(true)}><Plus aria-hidden="true" className="h-4 w-4" />Add issue</button>
        </div>
      </div>

      {showForm && <AssetIssueDialog close={() => setShowForm(false)} created={() => setShowForm(false)} />}
      <IssueTable />
    </div>
}
