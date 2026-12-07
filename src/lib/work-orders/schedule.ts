import { isValid, parseISO } from 'date-fns'

export class WorkOrderScheduleError extends Error {}

function scheduleDay(value: unknown) {
  if (value == null || value === '') return null
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}(?:T|$)/.test(value) || !isValid(parseISO(value))) {
    throw new WorkOrderScheduleError('Enter a valid scheduled date.')
  }
  return new Date(value.slice(0, 10) + 'T00:00:00Z')
}

export function parseSchedule(start: unknown, end: unknown) {
  const scheduledDate = scheduleDay(start)
  const scheduledEndDate = scheduleDay(end)
  if (scheduledEndDate && !scheduledDate) throw new WorkOrderScheduleError('Choose a start date before adding an end date.')
  if (scheduledDate && scheduledEndDate && scheduledEndDate < scheduledDate) {
    throw new WorkOrderScheduleError('End date must be on or after the start date.')
  }
  return { scheduledDate, scheduledEndDate }
}

export function formatSchedule(start: string | null, end: string | null) {
  if (!start) return '—'
  const format = (value: string) => new Date(value).toLocaleDateString(undefined, { timeZone: 'UTC' })
  if (!end || start.slice(0, 10) === end.slice(0, 10)) return format(start)
  return `${format(start)} – ${format(end)}`
}
