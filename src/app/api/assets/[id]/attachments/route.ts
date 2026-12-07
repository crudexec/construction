import { auditedRoute } from '@/lib/platform/route-audit'
import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { ordersForAsset } from '@/lib/work-orders/asset-scope'
import { validateUser } from '@/lib/auth'
import { writeFile, mkdir, unlink } from 'fs/promises'
import path from 'path'

const ALLOWED_PHOTO_TYPES = ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
const MAX_SIZE = 10 * 1024 * 1024

const fileFields = { id: true, fileName: true, fileSize: true, mimeType: true, url: true, createdAt: true } as const

function repairFileCategory(file: { mimeType: string; fileName: string }) {
  const type = file.mimeType.toLowerCase()
  if (type.startsWith('image/')) return 'PHOTO'
  if ((!type || type === 'application/octet-stream') && /\.(jpe?g|png|gif|webp|heic|heif|avif|bmp|tiff?)$/i.test(file.fileName)) return 'PHOTO'
  return 'DOCUMENT'
}

async function GETHandler(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  try {
    const token = request.headers.get('authorization')?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value
    const user = token && await validateUser(token)
    if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    const { id: assetId } = await params
    const asset = await prisma.asset.findFirst({
      where: { id: assetId, companyId: user.companyId },
      select: { attachments: { select: { ...fileFields, category: true } } }
    })
    if (!asset) return NextResponse.json({ error: 'Asset not found' }, { status: 404 })
    const [issues, orders] = await Promise.all([
      prisma.assetIssueAttachment.findMany({
        where: { issue: { assetId, asset: { companyId: user.companyId } } },
        select: { ...fileFields, issue: { select: { id: true, title: true } } }
      }),
      prisma.workOrderAttachment.findMany({
        where: { workOrder: { companyId: user.companyId, ...ordersForAsset(assetId) } },
        select: { ...fileFields, workOrder: { select: { id: true, title: true } } }
      })
    ])
    const files = [
      ...asset.attachments.map(file => ({ ...file, source: null })),
      ...issues.map(({ issue, ...file }) => ({ ...file, category: repairFileCategory(file), source: { kind: 'issue', ...issue } })),
      ...orders.map(({ workOrder, ...file }) => ({ ...file, category: repairFileCategory(file), source: { kind: 'order', ...workOrder } }))
    ]
    files.sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime() || a.id.localeCompare(b.id))
    return NextResponse.json(files, { headers: { 'Cache-Control': 'private, no-store' } })
  } catch (error) {
    console.error('Error fetching asset attachments:', error)
    return NextResponse.json({ error: 'Failed to load photos and documents' }, { status: 500 })
  }
}

 async function POSTHandler(
  request: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const authHeader = request.headers.get('authorization')
    const token = authHeader?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value

    if (!token) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const user = await validateUser(token)
    if (!user) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const { id } = await params

    const asset = await prisma.asset.findFirst({
      where: { id, companyId: user.companyId }
    })

    if (!asset) {
      return NextResponse.json({ error: 'Asset not found' }, { status: 404 })
    }

    const formData = await request.formData()
    const file = formData.get('file') as File | null
    const categoryRaw = formData.get('category')
    const category = categoryRaw === 'DOCUMENT' ? 'DOCUMENT' : 'PHOTO'

    if (!file) {
      return NextResponse.json({ error: 'No file provided' }, { status: 400 })
    }

    if (category === 'PHOTO' && !ALLOWED_PHOTO_TYPES.includes(file.type)) {
      return NextResponse.json(
        { error: 'Invalid file type. Only JPEG, PNG, GIF, and WebP are allowed for photos.' },
        { status: 400 }
      )
    }

    if (file.size > MAX_SIZE) {
      return NextResponse.json(
        { error: 'File too large. Maximum size is 10MB.' },
        { status: 400 }
      )
    }

    const uploadDir = path.join(process.cwd(), 'public', 'uploads', 'assets', id)
    await mkdir(uploadDir, { recursive: true })

    const ext = path.extname(file.name)
    const filename = `${Date.now()}-${Math.random().toString(36).substring(7)}${ext}`
    const filePath = path.join(uploadDir, filename)

    const bytes = await file.arrayBuffer()
    const buffer = Buffer.from(bytes)
    await writeFile(filePath, buffer)

    // Also save to standalone public directory if it exists (for standalone builds)
    const standaloneDir = path.join(process.cwd(), '.next', 'standalone', 'public', 'uploads', 'assets', id)
    try {
      await mkdir(standaloneDir, { recursive: true })
      await writeFile(path.join(standaloneDir, filename), buffer)
    } catch (error) {
      // Standalone directory doesn't exist, which is fine in dev mode
      console.log('Skipping standalone directory upload (dev mode)')
    }

    const url = `/uploads/assets/${id}/${filename}`

    const attachment = await prisma.assetAttachment.create({
      data: {
        assetId: id,
        category,
        fileName: file.name,
        fileSize: file.size,
        mimeType: file.type,
        url,
        uploadedById: user.id
      }
    })

    return NextResponse.json(attachment, { status: 201 })

  } catch (error) {
    console.error('Error uploading asset attachment:', error)
    return NextResponse.json(
      { error: 'Failed to upload attachment' },
      { status: 500 }
    )
  }
}

 async function DELETEHandler(
  request: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const authHeader = request.headers.get('authorization')
    const token = authHeader?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value

    if (!token) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const user = await validateUser(token)
    if (!user) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    const { id } = await params
    const { searchParams } = new URL(request.url)
    const attachmentId = searchParams.get('attachmentId')

    if (!attachmentId) {
      return NextResponse.json({ error: 'attachmentId is required' }, { status: 400 })
    }

    const asset = await prisma.asset.findFirst({
      where: { id, companyId: user.companyId }
    })

    if (!asset) {
      return NextResponse.json({ error: 'Asset not found' }, { status: 404 })
    }

    const attachment = await prisma.assetAttachment.findFirst({
      where: { id: attachmentId, assetId: id }
    })

    if (!attachment) {
      return NextResponse.json({ error: 'Attachment not found' }, { status: 404 })
    }

    await prisma.assetAttachment.delete({
      where: { id: attachmentId }
    })

    // Delete from root public directory
    try {
      const filePath = path.join(process.cwd(), 'public', attachment.url)
      await unlink(filePath)
    } catch (fileError) {
      console.warn('Could not delete file from root public directory:', fileError)
    }

    // Also delete from standalone public directory if it exists
    try {
      const standaloneFilePath = path.join(process.cwd(), '.next', 'standalone', 'public', attachment.url)
      await unlink(standaloneFilePath)
    } catch (fileError) {
      console.warn('Could not delete file from standalone directory:', fileError)
    }

    return NextResponse.json({ message: 'Attachment deleted successfully' })

  } catch (error) {
    console.error('Error deleting asset attachment:', error)
    return NextResponse.json(
      { error: 'Failed to delete attachment' },
      { status: 500 }
    )
  }
}


export const POST = auditedRoute('/api/assets/[id]/attachments', 'POST', POSTHandler)
export const DELETE = auditedRoute('/api/assets/[id]/attachments', 'DELETE', DELETEHandler)

export const GET = auditedRoute('/api/assets/[id]/attachments', 'GET', GETHandler)
