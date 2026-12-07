import type { Prisma } from '@prisma/client'

export function ordersForAsset(assetId: string): Prisma.WorkOrderWhereInput {
  return {
    OR: [
      { assetId },
      { assetId: null, issues: { some: { issue: { assetId } } } }
    ]
  }
}
