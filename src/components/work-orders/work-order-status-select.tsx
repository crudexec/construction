'use client'

import type { ReactNode } from 'react'
import toast from 'react-hot-toast'
import { useIssueAction } from './use-issue-action'

export const workOrderStatusLabels = {
  SCHEDULED: 'Scheduled',
  IN_PROGRESS: 'In progress',
  COMPLETED: 'Completed',
  CANCELLED: 'Cancelled',
}

type Status = keyof typeof workOrderStatusLabels
const colors: Record<Status, string> = {
  SCHEDULED: 'bg-blue-100 text-blue-800',
  IN_PROGRESS: 'bg-orange-100 text-orange-800',
  COMPLETED: 'bg-green-100 text-green-800',
  CANCELLED: 'bg-gray-100 text-gray-800',
}

export function WorkOrderStatusSelect({ order, label, disabled, children }: {
  order: { id: string; title: string; status: Status; updatedAt: string }
  label: string
  disabled?: boolean
  children?: ReactNode
}) {
  const action = useIssueAction()

  async function changeStatus(status: Status) {
    try {
      await action.mutateAsync({
        url: `/api/work-orders/${order.id}`, method: 'PATCH',
        body: { status, expectedUpdatedAt: order.updatedAt },
      })
      toast.success(`${order.title} updated to ${workOrderStatusLabels[status]}.`)
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'Could not update work order status.')
    }
  }

  return <fieldset disabled={action.isPending} className="flex flex-wrap items-center gap-2">
    <select aria-label={label} disabled={disabled} value={order.status}
      onChange={event => changeStatus(event.target.value as Status)}
      className={`rounded-md border px-2 py-1.5 text-sm font-medium disabled:opacity-60 ${colors[order.status]}`}>
      {Object.entries(workOrderStatusLabels).map(([value, text]) => <option key={value} value={value}>{text}</option>)}
    </select>
    {children}
  </fieldset>
}
