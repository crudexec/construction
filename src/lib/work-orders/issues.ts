export const statusLabels = { OPEN: 'Open', IN_PROGRESS: 'In progress', RESOLVED: 'Resolved', CLOSED: 'Closed' }
export const urgencyLabels = { LOW: 'Low', MEDIUM: 'Medium', HIGH: 'High', URGENT: 'Urgent' }
export function finished(status: string) {
  return status === 'RESOLVED' || status === 'CLOSED'
}

export function activeIssuesFirst<T extends { issue: { status: string } }>(links: T[]) {
  return [...links].sort((a, b) => Number(finished(a.issue.status)) - Number(finished(b.issue.status)))
}

export const linkOrder = [{ position: 'asc' as const }, { createdAt: 'asc' as const }, { id: 'asc' as const }]
