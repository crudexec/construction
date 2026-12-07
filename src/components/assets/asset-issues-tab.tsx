'use client'

import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Plus, X } from 'lucide-react'
import toast from 'react-hot-toast'

import { IssueTable } from './issue-table'

interface NotificationSettings {
  id: string
  notifyAdmins: boolean
  notifyStaff: boolean
  recipientUserIds: string[]
}

interface UserOption {
  id: string
  firstName: string
  lastName: string
  email: string
}

function getToken() {
  return document.cookie
    .split('; ')
    .find(row => row.startsWith('auth-token='))
    ?.split('=')[1]
}

async function fetchNotificationSettings(): Promise<NotificationSettings> {
  const response = await fetch('/api/asset-issue-notification-settings', {
    headers: { 'Authorization': `Bearer ${getToken()}` }
  })
  if (!response.ok) throw new Error('Failed to fetch notification settings')
  return response.json()
}

async function fetchUsers(): Promise<UserOption[]> {
  const response = await fetch('/api/users', {
    headers: { 'Authorization': `Bearer ${getToken()}` }
  })
  if (!response.ok) return []
  return response.json()
}

export function AssetIssuesTab({ assetId, initialIssueId }: { assetId: string; initialIssueId?: string | null }) {
  const queryClient = useQueryClient()
  const [showForm, setShowForm] = useState(false)
  const [form, setForm] = useState({
    title: '', description: '', status: 'OPEN', urgency: 'MEDIUM', meterReadingType: 'HOURS', meterReadingValue: ''
  })

  const { data: notificationSettings } = useQuery({
    queryKey: ['asset-issue-notification-settings'],
    queryFn: fetchNotificationSettings,
    enabled: showForm
  })

  const { data: users = [] } = useQuery({
    queryKey: ['company-users'],
    queryFn: fetchUsers,
    enabled: showForm
  })

  const createMutation = useMutation({
    mutationFn: async (data: typeof form) => {
      const response = await fetch(`/api/assets/${assetId}/issues`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${getToken()}` },
        body: JSON.stringify({
          title: data.title,
          description: data.description || undefined,
          status: data.status,
          urgency: data.urgency,
          meterReadingType: data.meterReadingType,
          meterReadingValue: data.meterReadingValue
        })
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to create issue')
      return result
    },
    onSuccess: () => {
      toast.success('Issue logged')
      queryClient.invalidateQueries({ queryKey: ['all-asset-issues'] })
      queryClient.invalidateQueries({ queryKey: ['asset-issues', assetId] })
      queryClient.invalidateQueries({ queryKey: ['asset', assetId] })
      queryClient.invalidateQueries({ queryKey: ['asset-meter-readings', assetId] })
      queryClient.invalidateQueries({ queryKey: ['assets'] })
      setShowForm(false)
      setForm({ title: '', description: '', status: 'OPEN', urgency: 'MEDIUM', meterReadingType: 'HOURS', meterReadingValue: '' })
    },
    onError: (error: Error) => toast.error(error.message)
  })

  const updateNotificationMutation = useMutation({
    mutationFn: async (patch: Partial<NotificationSettings>) => {
      const response = await fetch('/api/asset-issue-notification-settings', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${getToken()}` },
        body: JSON.stringify({
          notifyAdmins: notificationSettings?.notifyAdmins ?? true,
          notifyStaff: notificationSettings?.notifyStaff ?? false,
          recipientUserIds: notificationSettings?.recipientUserIds ?? [],
          ...patch
        })
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || 'Failed to update notification settings')
      return result
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['asset-issue-notification-settings'] })
      toast.success('Notification routing updated')
    },
    onError: (error: Error) => toast.error(error.message)
  })

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    if (!form.title.trim()) return
    if (!form.meterReadingType || !form.meterReadingValue) {
      toast.error('Meter type and reading are required when logging an issue')
      return
    }
    createMutation.mutate(form)
  }

  const toggleRecipient = (userId: string) => {
    const currentIds = notificationSettings?.recipientUserIds ?? []
    updateNotificationMutation.mutate({
      recipientUserIds: currentIds.includes(userId)
        ? currentIds.filter((id) => id !== userId)
        : [...currentIds, userId]
    })
  }

  return (
    <div className="bg-white rounded-lg shadow border">
      <div className="px-6 py-4 border-b flex justify-between items-center">
        <h3 className="text-lg font-medium text-gray-900">Issues</h3>
        <button
          onClick={() => setShowForm(true)}
          className="bg-primary-600 text-white px-4 py-2 rounded-md hover:bg-primary-700 flex items-center gap-2"
        >
          <Plus className="h-4 w-4" />
          Log Issue
        </button>
      </div>

      <IssueTable key={`${assetId}-${initialIssueId ?? ''}`} assetId={assetId} initialIssueId={initialIssueId} />

      {showForm && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50 px-4">
          <div className="bg-white rounded-lg shadow-xl max-w-md w-full max-h-[90vh] overflow-y-auto">
            <div className="px-6 py-4 border-b flex justify-between items-center">
              <h3 className="text-lg font-medium text-gray-900">Log an Issue</h3>
              <button onClick={() => setShowForm(false)} className="text-gray-400 hover:text-gray-500">
                <X className="h-5 w-5" />
              </button>
            </div>
            <form onSubmit={handleSubmit} className="p-6 space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Title *</label>
                <input type="text" required value={form.title} onChange={(e) => setForm({ ...form, title: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2" placeholder="e.g., Hydraulic leak on left arm" />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Description</label>
                <textarea value={form.description} onChange={(e) => setForm({ ...form, description: e.target.value })} rows={3} className="w-full border border-gray-300 rounded-md px-3 py-2" />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Urgency</label>
                <select value={form.urgency} onChange={(e) => setForm({ ...form, urgency: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2">
                  <option value="LOW">Low</option>
                  <option value="MEDIUM">Medium</option>
                  <option value="HIGH">High</option>
                  <option value="URGENT">Urgent</option>
                </select>
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Initial Issue Status</label>
                <select value={form.status} onChange={(e) => setForm({ ...form, status: e.target.value })} className="w-full border border-gray-300 rounded-md px-3 py-2">
                  <option value="OPEN">Open</option>
                  <option value="IN_PROGRESS">In Progress</option>
                  <option value="RESOLVED">Resolved</option>
                  <option value="CLOSED">Closed</option>
                </select>
              </div>
              <div className="border-t pt-4">
                <p className="text-xs font-medium text-gray-700 mb-1">Meter reading at issue report *</p>
                <p className="text-xs text-gray-500 mb-2">Every issue captures the asset's current hours or miles and stores it as a dated meter history entry.</p>
                <div className="grid grid-cols-2 gap-3">
                  <select required aria-label="Issue meter type" value={form.meterReadingType} onChange={(e) => setForm({ ...form, meterReadingType: e.target.value })} className="border border-gray-300 rounded-md px-3 py-2">
                    <option value="HOURS">Hours</option>
                    <option value="MILES">Miles</option>
                  </select>
                  <input
                    type="number"
                    step="0.1"
                    required
                    value={form.meterReadingValue}
                    onChange={(e) => setForm({ ...form, meterReadingValue: e.target.value })}
                    className="border border-gray-300 rounded-md px-3 py-2 disabled:bg-gray-50"
                    placeholder={form.meterReadingType === 'MILES' ? 'Odometer miles' : 'Hour meter'}
                  />
                </div>
              </div>
              <div className="border-t pt-4 space-y-3">
                <div>
                  <p className="text-xs font-medium text-gray-700">Notification Routing</p>
                  <p className="text-xs text-gray-500">New issue alerts follow these company-level recipients.</p>
                </div>
                <label className="flex items-center gap-2 text-sm text-gray-700">
                  <input
                    type="checkbox"
                    checked={notificationSettings?.notifyAdmins ?? true}
                    onChange={(e) => updateNotificationMutation.mutate({ notifyAdmins: e.target.checked })}
                    disabled={updateNotificationMutation.isPending}
                  />
                  Notify admins
                </label>
                <label className="flex items-center gap-2 text-sm text-gray-700">
                  <input
                    type="checkbox"
                    checked={notificationSettings?.notifyStaff ?? false}
                    onChange={(e) => updateNotificationMutation.mutate({ notifyStaff: e.target.checked })}
                    disabled={updateNotificationMutation.isPending}
                  />
                  Notify staff
                </label>
                <div className="space-y-1">
                  <p className="text-xs font-medium text-gray-500">Specific users</p>
                  <div className="max-h-24 overflow-y-auto rounded-md border border-gray-200 p-2 space-y-1">
                    {users.length === 0 ? (
                      <p className="text-xs text-gray-400">No users available</p>
                    ) : users.map((user) => (
                      <label key={user.id} className="flex items-center gap-2 text-xs text-gray-700">
                        <input
                          type="checkbox"
                          checked={(notificationSettings?.recipientUserIds ?? []).includes(user.id)}
                          onChange={() => toggleRecipient(user.id)}
                          disabled={updateNotificationMutation.isPending}
                        />
                        <span>{user.firstName} {user.lastName} <span className="text-gray-400">({user.email})</span></span>
                      </label>
                    ))}
                  </div>
                </div>
              </div>
              <div className="flex justify-end gap-3 pt-2">
                <button type="button" onClick={() => setShowForm(false)} className="px-4 py-2 text-gray-700 border border-gray-300 rounded-md hover:bg-gray-50">Cancel</button>
                <button type="submit" disabled={createMutation.isPending} className="px-4 py-2 bg-primary-600 text-white rounded-md hover:bg-primary-700 disabled:opacity-50">
                  {createMutation.isPending ? 'Logging...' : 'Log Issue'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  )
}
