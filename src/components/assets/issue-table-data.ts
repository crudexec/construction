import { statusLabels, urgencyLabels } from '@/lib/work-orders/issues'

export interface TriageIssue {
  id: string
  title: string
  description: string | null
  status: keyof typeof statusLabels
  urgency: keyof typeof urgencyLabels
  createdAt: string
  updatedAt: string
  asset: { id: string; name: string; equipmentId?: string | null }
  reportedBy: { firstName: string; lastName: string } | null
  reporterName: string | null
  meterReading: { readingType: 'HOURS' | 'MILES'; value: number } | null
  _count: { comments: number }
}
export const assetLabel = (asset: TriageIssue['asset']) => [asset.equipmentId, asset.name].filter(Boolean).join(' · ')
export const reporter = (issue: TriageIssue) => issue.reportedBy
  ? [issue.reportedBy.firstName, issue.reportedBy.lastName].join(' ')
  : issue.reporterName || 'Unknown'

export const columnLabels = {
  title: 'Issue', asset: 'Asset', reporter: 'Reported by', status: 'Status',
  urgency: 'Urgency', createdAt: 'Date reported', meter: 'Meter at report'
}
export type SortField = keyof typeof columnLabels

const collator = new Intl.Collator(undefined, { numeric: true, sensitivity: 'base' })

export function compareIssues(a: TriageIssue, b: TriageIssue, key: SortField, descending: boolean) {
  let order: number
  switch (key) {
    case 'meter':
      if (!a.meterReading || !b.meterReading) return Number(!a.meterReading) - Number(!b.meterReading) || a.id.localeCompare(b.id)
      // Hours and miles have different units. Sort numerically within each unit.
      order = collator.compare(a.meterReading.readingType, b.meterReading.readingType) || a.meterReading.value - b.meterReading.value
      break
    case 'reporter': order = collator.compare(reporter(a), reporter(b)); break
    case 'asset': order = collator.compare(assetLabel(a.asset), assetLabel(b.asset)); break
    case 'status': order = Object.keys(statusLabels).indexOf(a.status) - Object.keys(statusLabels).indexOf(b.status); break
    case 'urgency': order = Object.keys(urgencyLabels).indexOf(a.urgency) - Object.keys(urgencyLabels).indexOf(b.urgency); break
    default: order = collator.compare(a[key], b[key])
  }
  return (descending ? -order : order) || a.id.localeCompare(b.id)
}
