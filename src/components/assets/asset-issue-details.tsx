'use client'

import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Upload, FileText, Trash2 } from 'lucide-react'
import toast from 'react-hot-toast'
import { IssueParts, type IssuePart } from './issue-parts'
import type { TriageIssue } from './issue-table-data'

interface IssueDetail extends TriageIssue {
  resolvedBy: { firstName: string; lastName: string } | null
  parts: IssuePart[]
  comments: { id: string; content: string; createdAt: string; author: { id: string; firstName: string; lastName: string } }[]
  attachments: {
    id: string
    fileName: string
    fileSize: number
    url: string
    createdAt: string
    uploadedBy: { id: string; firstName: string; lastName: string } | null
  }[]
}

function getToken() {
  return document.cookie
    .split('; ')
    .find(row => row.startsWith('auth-token='))
    ?.split('=')[1]
}

async function fetchIssueDetail(issueId: string): Promise<IssueDetail> {
  const response = await fetch(`/api/assets/issues/${issueId}`, {
    headers: { 'Authorization': `Bearer ${getToken()}` }
  })
  if (!response.ok) throw new Error('Failed to fetch issue')
  return response.json()
}

function formatFileSize(bytes: number) {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

export function AssetIssueDetails({ issue }: { issue: TriageIssue }) {
  const queryClient = useQueryClient()
  const assetId = issue.asset.id
  const [commentDraft, setCommentDraft] = useState('')
  const { data: detail, isPending, isError, refetch } = useQuery({
    queryKey: ['asset-issue-detail', issue.id], queryFn: () => fetchIssueDetail(issue.id)
  })
  const commentMutation = useMutation({
    mutationFn: async ({ issueId, content }: { issueId: string; content: string }) => {
      const response = await fetch(`/api/assets/issues/${issueId}/comments`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${getToken()}` },
        body: JSON.stringify({ content })
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to add comment')
      return result
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['work-order'] })
      queryClient.invalidateQueries({ queryKey: ['asset-issue-detail', issue.id] })
      queryClient.invalidateQueries({ queryKey: ['asset-issues', assetId] })
      queryClient.invalidateQueries({ queryKey: ['all-asset-issues'] })
      setCommentDraft('')
    },
    onError: (error: Error) => toast.error(error.message)
  })

  const uploadAttachmentMutation = useMutation({
    mutationFn: async ({ issueId, file }: { issueId: string; file: File }) => {
      const formData = new FormData()
      formData.append('file', file)

      const response = await fetch(`/api/assets/issues/${issueId}/attachments`, {
        method: 'POST',
        headers: { 'Authorization': `Bearer ${getToken()}` },
        body: formData
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to upload attachment')
      return result
    },
    onSuccess: (_, variables) => {
      toast.success('Attachment uploaded')
      queryClient.invalidateQueries({ queryKey: ['asset-files', assetId] })
      queryClient.invalidateQueries({ queryKey: ['asset-issue-detail', variables.issueId] })
      queryClient.invalidateQueries({ queryKey: ['asset-issues', assetId] })
    },
    onError: (error: Error) => toast.error(error.message)
  })

  const deleteAttachmentMutation = useMutation({
    mutationFn: async ({ issueId, attachmentId }: { issueId: string; attachmentId: string }) => {
      const response = await fetch(`/api/assets/issues/${issueId}/attachments?attachmentId=${attachmentId}`, {
        method: 'DELETE',
        headers: { 'Authorization': `Bearer ${getToken()}` }
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to delete attachment')
      return result
    },
    onSuccess: (_, variables) => {
      toast.success('Attachment deleted')
      queryClient.invalidateQueries({ queryKey: ['asset-files', assetId] })
      queryClient.invalidateQueries({ queryKey: ['asset-issue-detail', variables.issueId] })
      queryClient.invalidateQueries({ queryKey: ['asset-issues', assetId] })
    },
    onError: (error: Error) => toast.error(error.message)
  })

  if (isPending) return <p role="status" className="p-4">Loading issue details…</p>
  if (isError) return <p role="alert" className="p-4">Could not load issue details. <button className="underline" onClick={() => refetch()}>Retry</button></p>
  return (
    <div className="p-4 bg-gray-50 space-y-4">
      {issue.description && <p className="text-sm text-gray-700">{issue.description}</p>}

      {detail.resolvedBy && <p className="text-sm text-gray-600">Resolved by {detail.resolvedBy.firstName} {detail.resolvedBy.lastName}</p>}
      {detail.parts && <IssueParts issueId={issue.id} parts={detail.parts} />}
      <div>
        <h4 className="text-xs font-semibold text-gray-500 uppercase mb-2">Comments</h4>
        <div className="space-y-2 mb-3">
          {detail?.id === issue.id && detail.comments.length > 0 ? (
            detail.comments.map((c) => (
              <div key={c.id} className="bg-white rounded-md border p-2 text-sm">
                <p className="text-gray-800">{c.content}</p>
                <p className="text-xs text-gray-400 mt-1">{c.author.firstName} {c.author.lastName} · {new Date(c.createdAt).toLocaleString()}</p>
              </div>
            ))
          ) : (
            <p className="text-xs text-gray-400">No comments yet</p>
          )}
        </div>
        <div className="flex gap-2">
          <input
            type="text"
            value={commentDraft}
            onChange={(e) => setCommentDraft(e.target.value)}
            placeholder="Add a comment..."
            className="flex-1 text-sm border border-gray-300 rounded-md px-3 py-1.5"
          />
          <button
            onClick={() => commentDraft.trim() && commentMutation.mutate({ issueId: issue.id, content: commentDraft.trim() })}
            disabled={commentMutation.isPending || !commentDraft.trim()}
            className="text-sm bg-white border border-gray-300 text-gray-700 px-3 py-1.5 rounded-md hover:bg-gray-100 disabled:opacity-50"
          >
            Post
          </button>
        </div>
      </div>

      <div>
        <div className="flex items-center justify-between mb-2">
          <h4 className="text-xs font-semibold text-gray-500 uppercase">Attachments</h4>
          <label className="inline-flex items-center gap-1 text-xs bg-white border border-gray-300 text-gray-700 px-2 py-1 rounded-md hover:bg-gray-100 cursor-pointer">
            <Upload className="h-3 w-3" />
            Upload
            <input
              type="file"
              className="hidden"
              onChange={(e) => {
                const file = e.target.files?.[0]
                if (file) uploadAttachmentMutation.mutate({ issueId: issue.id, file })
                e.target.value = ''
              }}
            />
          </label>
        </div>
        {detail?.id === issue.id && detail.attachments.length > 0 ? (
          <div className="space-y-1">
            {detail.attachments.map((attachment) => (
              <div key={attachment.id} className="flex items-center justify-between bg-white rounded-md border px-2 py-1.5 text-sm">
                <a href={attachment.url} target="_blank" rel="noreferrer" className="flex items-center gap-2 text-primary-600 hover:text-primary-800 min-w-0">
                  <FileText className="h-4 w-4 flex-shrink-0" />
                  <span className="truncate">{attachment.fileName}</span>
                </a>
                <div className="flex items-center gap-2 flex-shrink-0">
                  <span className="text-xs text-gray-400">{formatFileSize(attachment.fileSize)}</span>
                  <button
                    onClick={() => deleteAttachmentMutation.mutate({ issueId: issue.id, attachmentId: attachment.id })}
                    disabled={deleteAttachmentMutation.isPending}
                    className="text-gray-400 hover:text-red-600"
                  >
                    <Trash2 className="h-4 w-4" />
                  </button>
                </div>
              </div>
            ))}
          </div>
        ) : (
          <p className="text-xs text-gray-400">No attachments yet</p>
        )}
      </div>
    </div>
  )
}
