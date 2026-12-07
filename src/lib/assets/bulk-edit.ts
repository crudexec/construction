import { AssetStatus, AssetType, Prisma, type Asset } from '@prisma/client'
import { parseAssetIdentity } from './identity'
import { AssetContextError, locationChanged, recordAssetMoves, resolveLocation } from './context'

const editable = new Set(['type', 'category', 'status', 'statusDefinitionId', 'currentProjectId', 'currentYardId'])

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
}

export async function bulkEditAssets(tx: Prisma.TransactionClient, actor: { id: string; companyId: string }, body: unknown) {
  if (!isObject(body) || !Array.isArray(body.assetIds) || !body.assetIds.length ||
    !body.assetIds.every((id): id is string => typeof id === 'string' && !!id.trim())) {
    throw new AssetContextError('Select at least one asset.')
  }
  const assetIds = [...new Set(body.assetIds)]
  const changes = body.changes
  if (!isObject(changes) || !Object.keys(changes).length || Object.keys(changes).some(key => !editable.has(key))) {
    throw new AssetContextError('Choose a type, category, status or location to update.')
  }
  const data: Prisma.AssetUncheckedUpdateManyInput = {}
  if ('type' in changes) {
    if (!Object.values(AssetType).some(type => type === changes.type)) throw new AssetContextError('Select a valid asset type.')
    data.type = changes.type as AssetType
  }
  if ('category' in changes) data.category = parseAssetIdentity({ category: changes.category }).category
  if ('statusDefinitionId' in changes && changes.statusDefinitionId !== null) {
    if (typeof changes.statusDefinitionId !== 'string' || !changes.statusDefinitionId) throw new AssetContextError('Select a valid company status.')
    const definition = await tx.assetStatusDefinition.findFirst({
      where: { id: changes.statusDefinitionId, companyId: actor.companyId, isActive: true }, select: { id: true, baseStatus: true }
    })
    if (!definition) throw new AssetContextError('Company status is no longer available.', 404)
    if ('status' in changes && changes.status !== definition.baseStatus) throw new AssetContextError('Company status has changed. Select it again.', 409)
    data.status = definition.baseStatus
    data.statusDefinitionId = definition.id
  } else if ('status' in changes || 'statusDefinitionId' in changes) {
    if (!Object.values(AssetStatus).some(status => status === changes.status)) throw new AssetContextError('Select a valid asset status.')
    data.status = changes.status as AssetStatus
    data.statusDefinitionId = null
  }

  // A stable lock order serializes overlapping edits and protects the location history.
  const assets = await tx.$queryRaw<Pick<Asset, 'id' | 'currentProjectId' | 'currentYardId' | 'currentLocation'>[]>`
    SELECT id, "currentProjectId", "currentYardId", "currentLocation" FROM "Asset"
    WHERE "companyId" = ${actor.companyId} AND id IN (${Prisma.join(assetIds)}) ORDER BY id FOR UPDATE
  `
  if (assets.length !== assetIds.length) throw new AssetContextError('One or more selected assets are unavailable. Refresh the list and select again.', 404)
  if ('currentProjectId' in changes || 'currentYardId' in changes) {
    const location = await resolveLocation(tx, actor.companyId, changes.currentProjectId, changes.currentYardId)
    const movedIds = assets.filter(asset => locationChanged(asset, location)).map(asset => asset.id)
    await recordAssetMoves(tx, movedIds, location, actor.id, new Date())
    Object.assign(data, location)
  }
  await tx.asset.updateMany({ where: { companyId: actor.companyId, id: { in: assetIds } }, data })
  return { count: assets.length }
}
