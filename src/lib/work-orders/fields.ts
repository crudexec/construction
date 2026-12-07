import { Prisma } from '@prisma/client'
import { descriptionText, isDescriptionDocument } from './description'

export class WorkOrderFieldError extends Error {}

// A plain-text API write replaces any previous formatting. Omitted fields on
// a PATCH leave both representations untouched.
export function descriptionFields(text: unknown, format: unknown) {
  if (format != null) {
    if (!isDescriptionDocument(format)) throw new WorkOrderFieldError('Invalid description formatting.')
    const plain = descriptionText(format).replace(/\n{3,}/g, '\n\n').trim()
    return { description: plain || null, descriptionFormat: plain ? format : Prisma.DbNull }
  }
  if (text === undefined && format === undefined) return {}
  if (text != null && typeof text !== 'string') throw new WorkOrderFieldError('Description must be text.')
  return { description: text?.trim() || null, descriptionFormat: Prisma.DbNull }
}

export function workOrderTitle(title: unknown, asset?: { name: string; equipmentId: string | null } | null) {
  if (title != null && typeof title !== 'string') throw new WorkOrderFieldError('Title must be text.')
  return title?.trim() || (asset ? `Work order for ${asset.equipmentId || asset.name}` : 'Work order')
}
