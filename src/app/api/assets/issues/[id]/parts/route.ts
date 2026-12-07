import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'

async function changePart(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  try {
    const token = request.headers.get('authorization')?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value
    const user = token && await validateUser(token)
    if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    const { id: issueId } = await params
    const issue = await prisma.assetIssue.findFirst({ where: { id: issueId, asset: { companyId: user.companyId } }, select: { id: true } })
    if (!issue) return NextResponse.json({ error: 'Issue not found' }, { status: 404 })

    if (request.method === 'POST') {
      const { name, clientPartId } = await request.json()
      if (typeof name !== 'string' || !name.trim()) return NextResponse.json({ error: 'Enter a part name.' }, { status: 400 })
      if (clientPartId !== undefined && (typeof clientPartId !== 'string' || !/^[0-9a-f-]{36}$/i.test(clientPartId))) {
        return NextResponse.json({ error: 'Invalid checklist item.' }, { status: 400 })
      }
      // Reusing the ID on a retry keeps a lost response from duplicating a part.
      const id = clientPartId ?? crypto.randomUUID()
      await prisma.assetIssuePart.createMany({ data: [{ id, issueId, name: name.trim() }], skipDuplicates: true })
      const part = await prisma.assetIssuePart.findFirst({ where: { id, issueId } })
      if (!part) return NextResponse.json({ error: 'Could not add this checklist item.' }, { status: 409 })
      return NextResponse.json(part, { status: 201 })
    }
    const id = request.nextUrl.searchParams.get('partId')
    if (!id) return NextResponse.json({ error: 'Choose a part.' }, { status: 400 })
    if (request.method === 'DELETE') {
      await prisma.assetIssuePart.deleteMany({ where: { id, issueId } })
    } else {
      const { checked } = await request.json()
      if (typeof checked !== 'boolean') return NextResponse.json({ error: 'Choose a checklist state.' }, { status: 400 })
      const result = await prisma.assetIssuePart.updateMany({ where: { id, issueId }, data: { checked } })
      if (!result.count) return NextResponse.json({ error: 'Part not found.' }, { status: 404 })
    }
    return NextResponse.json({ success: true })
  } catch (error) {
    console.error('Issue checklist change failed', error)
    return NextResponse.json({ error: 'Could not update the parts checklist.' }, { status: 500 })
  }
}

export { changePart as POST, changePart as PATCH, changePart as DELETE }
