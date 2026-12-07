import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { validateUser } from '@/lib/auth'

export async function GET(request: NextRequest) {
  const token = request.headers.get('authorization')?.replace('Bearer ', '') || request.cookies.get('auth-token')?.value
  const user = token && await validateUser(token)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  const requests = await prisma.assetRequest.findMany({
    where: { asset: { companyId: user.companyId } },
    include: {
      requester: { select: { id: true, firstName: true, lastName: true, email: true } },
      asset: { select: { id: true, name: true, equipmentId: true, type: true } },
      project: { select: { id: true, title: true } }
    },
    orderBy: [{ createdAt: 'desc' }, { id: 'asc' }]
  })
  return NextResponse.json(requests)
}
