import { statusLabels } from './issues'
import { isDescriptionDocument, type DescriptionDocument } from './description'

export const emptyDraft = {
  assetId: '', title: '', description: [] as DescriptionDocument, scheduledDate: '', scheduledEndDate: '',
  assignedToId: '', estimatedDuration: '', actualDuration: '', estimatedCost: '', actualCost: '',
  issueIds: [] as string[]
}
export type WorkOrderDraft = typeof emptyDraft & {
  reviewedStatuses?: Record<string, keyof typeof statusLabels>
  confirmedUnlinkIds?: string[]
}

export type EditableWorkOrder = {
  id: string
  issues?: { issue: { id: string; title: string; asset: { id: string } } }[]
  importedServiceEntries?: { id: string; title: string; assetId: string }[]
  updatedAt: string
  asset?: { id: string; name: string } | null
  title: string
  description: string | null
  descriptionFormat: DescriptionDocument | null
  scheduledDate: string | null
  scheduledEndDate: string | null
  assignedTo: { id: string; firstName: string; lastName: string } | null
  estimatedDuration: number | null
  actualDuration: number | null
  estimatedCost: number | null
  actualCost: number | null
}

export function orderDraft(order: EditableWorkOrder): WorkOrderDraft {
  return {
    assetId: order.asset?.id ?? '', title: order.title,
    description: order.descriptionFormat ?? (order.description ? [order.description] : []),
    scheduledDate: order.scheduledDate?.slice(0, 10) ?? '',
    scheduledEndDate: order.scheduledEndDate?.slice(0, 10) ?? '',
    assignedToId: order.assignedTo?.id ?? '',
    estimatedCost: order.estimatedCost?.toString() ?? '', actualCost: order.actualCost?.toString() ?? '',
    estimatedDuration: order.estimatedDuration?.toString() ?? '', actualDuration: order.actualDuration?.toString() ?? '',
    issueIds: []
  }
}

export function readStoredDraft(raw: string | null): WorkOrderDraft {
  if (!raw) throw new Error('This draft is unavailable in this tab.')
  const draft = JSON.parse(raw)
  if (!draft || !Object.keys(emptyDraft).every(key => {
    if (key === 'description') return isDescriptionDocument(draft.description)
    if (key === 'issueIds') return Array.isArray(draft.issueIds) && draft.issueIds.every((id: unknown) => typeof id === 'string')
    return typeof draft[key] === 'string'
  })) throw new Error('This draft could not be read.')
  if (draft.reviewedStatuses !== undefined && (
    !draft.reviewedStatuses || typeof draft.reviewedStatuses !== 'object' || Array.isArray(draft.reviewedStatuses) ||
    Object.values(draft.reviewedStatuses).some(status => typeof status !== 'string' || !Object.hasOwn(statusLabels, status))
  )) throw new Error('Invalid issue selection.')
  if (draft.confirmedUnlinkIds !== undefined && (!Array.isArray(draft.confirmedUnlinkIds) ||
    !draft.confirmedUnlinkIds.every((id: unknown) => typeof id === 'string'))) throw new Error('Invalid work order links.')
  return draft
}

export function draftStorageKey(userId: string, draftId: string) {
  return `work-order-draft:${userId}:${draftId}`
}
