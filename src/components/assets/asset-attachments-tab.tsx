'use client'

import { useRef, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Camera, Upload, Trash2, FileText, Image as ImageIcon } from 'lucide-react'
import Link from 'next/link'
import toast from 'react-hot-toast'

interface Attachment {
  id: string
  category: 'PHOTO' | 'DOCUMENT'
  fileName: string
  fileSize: number
  mimeType: string
  url: string
  source: { kind: 'issue' | 'order'; id: string; title: string } | null
  createdAt: string
}

function getToken() {
  return document.cookie
    .split('; ')
    .find(row => row.startsWith('auth-token='))
    ?.split('=')[1]
}

function formatFileSize(bytes: number) {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

function FileSource({ assetId, source }: { assetId: string; source: Attachment['source'] }) {
  if (!source) return <span className="text-xs text-gray-500">Asset upload</span>
  const isIssue = source.kind === 'issue'
  const href = isIssue ? `/dashboard/assets/${assetId}?tab=issues&issueId=${encodeURIComponent(source.id)}` : `/dashboard/assets/work-orders/${source.id}`
  return <Link href={href} className="text-xs text-primary-700 hover:underline">
    {isIssue ? 'Issue' : 'Work order'} · {source.title}
  </Link>
}

export function AssetAttachmentsTab({ assetId }: { assetId: string }) {
  const queryClient = useQueryClient()
  const { data: attachments = [], isPending, isError, refetch } = useQuery({
    queryKey: ['asset-files', assetId],
    queryFn: async (): Promise<Attachment[]> => {
      const response = await fetch(`/api/assets/${assetId}/attachments`)
      if (!response.ok) throw new Error('Could not load photos and documents.')
      return response.json()
    },
    staleTime: 0,
    refetchOnWindowFocus: 'always'
  })
  const photoInputRef = useRef<HTMLInputElement>(null)
  const docInputRef = useRef<HTMLInputElement>(null)
  const [uploadingCategory, setUploadingCategory] = useState<'PHOTO' | 'DOCUMENT' | null>(null)

  const uploadMutation = useMutation({
    mutationFn: async ({ file, category }: { file: File; category: 'PHOTO' | 'DOCUMENT' }) => {
      const formData = new FormData()
      formData.append('file', file)
      formData.append('category', category)

      const response = await fetch(`/api/assets/${assetId}/attachments`, {
        method: 'POST',
        headers: { 'Authorization': `Bearer ${getToken()}` },
        body: formData
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to upload')
      return result
    },
    onSuccess: () => {
      toast.success('Uploaded successfully')
      queryClient.invalidateQueries({ queryKey: ['asset', assetId] })
      queryClient.invalidateQueries({ queryKey: ['asset-files', assetId] })
      setUploadingCategory(null)
    },
    onError: (error: Error) => {
      toast.error(error.message)
      setUploadingCategory(null)
    }
  })

  const deleteMutation = useMutation({
    mutationFn: async (attachmentId: string) => {
      const response = await fetch(`/api/assets/${assetId}/attachments?attachmentId=${attachmentId}`, {
        method: 'DELETE',
        headers: { 'Authorization': `Bearer ${getToken()}` }
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to delete')
      return result
    },
    onSuccess: () => {
      toast.success('Deleted')
      queryClient.invalidateQueries({ queryKey: ['asset', assetId] })
      queryClient.invalidateQueries({ queryKey: ['asset-files', assetId] })
    },
    onError: (error: Error) => toast.error(error.message)
  })

  const handleFileSelect = (e: React.ChangeEvent<HTMLInputElement>, category: 'PHOTO' | 'DOCUMENT') => {
    const file = e.target.files?.[0]
    if (file) {
      setUploadingCategory(category)
      uploadMutation.mutate({ file, category })
    }
    e.target.value = ''
  }

  if (isPending) return <p role="status" className="p-4">Loading photos and documents…</p>
  if (isError) return <p role="alert" className="p-4">Could not load photos and documents. <button className="underline" onClick={() => refetch()}>Retry</button></p>

  const photos = attachments.filter(a => a.category === 'PHOTO')
  const documents = attachments.filter(a => a.category === 'DOCUMENT')

  return (
    <div className="space-y-6">
      <div className="bg-white rounded-lg shadow border p-6">
        <div className="flex justify-between items-center mb-6">
          <h3 className="text-lg font-medium text-gray-900 flex items-center gap-2">
            <ImageIcon className="h-5 w-5 text-gray-400" />
            Photos
          </h3>
          <input ref={photoInputRef} type="file" accept="image/jpeg,image/png,image/gif,image/webp" className="hidden" onChange={(e) => handleFileSelect(e, 'PHOTO')} />
          <button
            onClick={() => photoInputRef.current?.click()}
            disabled={uploadingCategory === 'PHOTO'}
            className="bg-primary-600 text-white px-4 py-2 rounded-md hover:bg-primary-700 flex items-center space-x-2 disabled:opacity-50"
          >
            <Camera className="h-4 w-4" />
            <span>{uploadingCategory === 'PHOTO' ? 'Uploading...' : 'Upload Photo'}</span>
          </button>
        </div>
        {photos.length === 0 ? (
          <div className="text-center py-12">
            <ImageIcon className="h-12 w-12 mx-auto text-gray-400 mb-4" />
            <p className="text-gray-500">No photos uploaded yet</p>
          </div>
        ) : (
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            {photos.map((photo) => (
              <div key={`${photo.source?.kind ?? 'asset'}-${photo.id}`} className="min-w-0">
                <a href={photo.url} target="_blank" rel="noreferrer" aria-label={photo.fileName} className="block text-sm font-medium text-primary-700 hover:underline">
                  <img src={photo.url} alt="" className="aspect-square w-full rounded-lg bg-gray-100 object-cover" />
                  <span className="mt-1 block break-words">{photo.fileName}</span>
                </a>
                <div className="flex items-center justify-between gap-2">
                  <FileSource assetId={assetId} source={photo.source} />
                  {!photo.source && <button aria-label={`Delete ${photo.fileName}`} onClick={() => deleteMutation.mutate(photo.id)}
                    disabled={deleteMutation.isPending} className="p-1 text-gray-500 hover:text-red-600"><Trash2 className="h-4 w-4" /></button>}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      <div className="bg-white rounded-lg shadow border overflow-hidden">
        <div className="px-6 py-4 border-b flex justify-between items-center">
          <h3 className="text-lg font-medium text-gray-900 flex items-center gap-2">
            <FileText className="h-5 w-5 text-gray-400" />
            Documents
          </h3>
          <input ref={docInputRef} type="file" className="hidden" onChange={(e) => handleFileSelect(e, 'DOCUMENT')} />
          <button
            onClick={() => docInputRef.current?.click()}
            disabled={uploadingCategory === 'DOCUMENT'}
            className="bg-white text-gray-700 px-4 py-2 rounded-md border hover:bg-gray-50 flex items-center space-x-2 disabled:opacity-50"
          >
            <Upload className="h-4 w-4" />
            <span>{uploadingCategory === 'DOCUMENT' ? 'Uploading...' : 'Upload Document'}</span>
          </button>
        </div>
        {documents.length === 0 ? (
          <div className="p-12 text-center text-gray-500">No documents uploaded yet</div>
        ) : (
          <table className="w-full text-sm">
            <tbody>
              {documents.map((doc) => (
                <tr key={`${doc.source?.kind ?? 'asset'}-${doc.id}`} className="border-b border-gray-100 hover:bg-gray-50">
                  <td className="px-6 py-3">
                    <a href={doc.url} target="_blank" rel="noreferrer" className="flex items-center gap-2 text-primary-600 hover:text-primary-800">
                      <FileText className="h-4 w-4 flex-shrink-0" />
                      {doc.fileName}
                    </a>
                    <FileSource assetId={assetId} source={doc.source} />
                  </td>
                  <td className="px-6 py-3 text-gray-500 text-right w-24">{formatFileSize(doc.fileSize)}</td>
                  <td className="px-6 py-3 text-gray-500 text-right w-28">{new Date(doc.createdAt).toLocaleDateString()}</td>
                  <td className="px-6 py-3 text-right w-16">
                    {!doc.source && <button aria-label={`Delete ${doc.fileName}`} onClick={() => deleteMutation.mutate(doc.id)} disabled={deleteMutation.isPending} className="p-1 text-gray-400 hover:text-red-600">
                      <Trash2 className="h-4 w-4" />
                    </button>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}
