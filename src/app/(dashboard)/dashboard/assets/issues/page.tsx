import Link from 'next/link'
import { ClipboardList } from 'lucide-react'
import { IssueTable } from '@/components/assets/issue-table'

export default function AssetIssuesDashboardPage() {
  return (
    <div className="space-y-6">
      <Link href="/dashboard/assets" className="inline-flex text-sm font-medium text-primary-600 hover:text-primary-800">
        ← Back to Assets
      </Link>
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Equipment Issues</h1>
          <p className="text-sm text-gray-600">All reported issues across your fleet</p>
        </div>
        <Link
          href="/dashboard/assets/work-orders"
          className="bg-primary-600 text-white px-4 py-2 rounded-md hover:bg-primary-700 flex items-center gap-2"
        >
          <ClipboardList className="h-4 w-4" />
          Work Orders
        </Link>
      </div>

      <IssueTable />
    </div>
  )
}
