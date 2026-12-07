'use client'
import { useState } from 'react'
import { Plus } from 'lucide-react'
import { IssueTable } from './issue-table'
import { AssetIssueDialog } from './asset-issue-dialog'
export function AssetIssuesTab({ assetId, initialIssueId }: { assetId: string; initialIssueId?: string | null }) {
  const [showForm, setShowForm] = useState(false)
  return <div className="bg-white rounded-lg shadow border">
      <div className="px-6 py-4 border-b flex justify-between items-center">
        <h3 className="text-lg font-medium text-gray-900">Issues</h3>
        <button
          onClick={() => setShowForm(true)}
          className="bg-primary-600 text-white px-4 py-2 rounded-md hover:bg-primary-700 flex items-center gap-2"
        >
          <Plus className="h-4 w-4" />
          Log Issue
        </button>
      </div>

      <IssueTable key={`${assetId}-${initialIssueId ?? ''}`} assetId={assetId} initialIssueId={initialIssueId} />

{showForm && <AssetIssueDialog assetId={assetId} close={() => setShowForm(false)} />}
    </div>
}
