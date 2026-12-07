'use client'

import { useMutation, useQueryClient } from '@tanstack/react-query'

type IssueAction = { url: string; method: 'POST' | 'PATCH' | 'DELETE'; body?: object }

export function useIssueAction() {
  const client = useQueryClient()
  const refresh = () => Promise.all([
    'work-order', 'work-orders', 'asset', 'asset-issues', 'asset-issue-detail', 'all-asset-issues', 'asset-history', 'assets', 'asset-meter-readings', 'asset-job-assignments', 'asset-person-assignments'
  ].map(key => client.invalidateQueries({ queryKey: [key] })))
  return useMutation({
    mutationFn: async ({ url, method, body }: IssueAction) => {
      const response = await fetch(url, {
        method, headers: { 'Content-Type': 'application/json' },
        ...(body && { body: JSON.stringify(body) })
      })
      const result = await response.json()
      if (!response.ok) {
        if (response.status === 409) await refresh()
        throw new Error(result.error || 'Could not save. Please try again.')
      }
    },
    onSuccess: refresh
  })
}
