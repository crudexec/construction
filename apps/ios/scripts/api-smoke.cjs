// Creates a disposable local company, runs the iOS API integration test, then cleans up.
const { PrismaClient } = require('@prisma/client')
const bcrypt = require('bcryptjs')
const { spawnSync } = require('node:child_process')
const { rmSync } = require('node:fs')
const url = process.env.ASSET_SETTINGS_TEST_DATABASE_URL
if (!url || !['localhost', '127.0.0.1'].includes(new URL(url).hostname)) throw new Error('Disposable local ASSET_SETTINGS_TEST_DATABASE_URL required')
const server = process.env.BUILDFLO_TEST_URL || 'http://127.0.0.1:3012'
if (server !== 'http://127.0.0.1:3012') throw new Error('The integration test requires http://127.0.0.1:3012')
const prisma = new PrismaClient({ datasources: { db: { url } } })
;(async () => {
  let company
  try {
    company = await prisma.company.create({ data: { name: 'Native smoke test' } })
    const email = 'native-ios-smoke@example.test', password = 'disposable-native-test-only'
    const fixtureUser = await prisma.user.create({ data: { companyId: company.id, email, password: await bcrypt.hash(password, 10), firstName: 'Native', lastName: 'Tester', role: 'ADMIN' } })
    await prisma.assetIssueNotificationSetting.create({ data: { companyId: company.id, notifyAdmins: false, notifyStaff: false } })
    const fixtureStage = await prisma.stage.create({ data: { name: 'Projects', color: '#2563eb', order: 0, companyId: company.id } })
    const fixtureProject = await prisma.card.create({ data: { title: 'Native schedule fixture', companyId: company.id, stageId: fixtureStage.id, ownerId: fixtureUser.id } })
    await prisma.scheduleActivity.create({ data: { projectId: fixtureProject.id, activityId: 'TEST-010', name: 'Local foundation work', plannedStart: new Date('2026-11-01'), plannedFinish: new Date('2026-11-20'), status: 'IN_PROGRESS', percentComplete: 45, isCritical: true } })
    const result = spawnSync('xcodebuild', ['-project', 'apps/ios/BuildFlo.xcodeproj', '-scheme', 'BuildFlo', '-destination', `platform=iOS Simulator,id=${process.env.BUILDFLO_SIMULATOR_ID || '5975BF5E-F1A7-42E7-A5D6-57347F5E4F3C'}`, '-derivedDataPath', process.env.BUILDFLO_DERIVED_DATA || '/tmp/buildflo-ios-derived', '-parallel-testing-enabled', 'NO', '-only-testing:BuildFloTests/APIClientTests/testLocalAPIRoundTrip', ...(process.env.BUILDFLO_EXTRA_TESTS || '').split(',').filter(Boolean).map(name => '-only-testing:' + name), 'BUILDFLO_LIVE_API=YES', 'CODE_SIGN_IDENTITY=-', 'test'], { encoding: 'utf8', timeout: 600000, maxBuffer: 10 * 1024 * 1024 })
    process.stdout.write(result.stdout || ''); process.stderr.write(result.stderr || '')
    if (!(result.stdout || '').includes("testLocalAPIRoundTrip]' passed") || (result.stdout || '').includes('Test skipped')) throw new Error('The local API test did not execute successfully')
    if (result.status !== 0) throw new Error('Native smoke test failed')
  } finally {
    if (company) {
      const assets = await prisma.asset.findMany({ where: { companyId: company.id }, select: { id: true } })
      for (const asset of assets) for (const root of ['public', '.next/standalone/public']) rmSync(`${root}/uploads/assets/${asset.id}`, { recursive: true, force: true })
      await prisma.assetPersonAssignment.deleteMany({ where: { asset: { companyId: company.id } } })
      await prisma.asset.deleteMany({ where: { companyId: company.id } })
      // Remove projects before users: project activity retains a restrictive user FK.
      await prisma.card.deleteMany({ where: { companyId: company.id } })
      await prisma.company.delete({ where: { id: company.id } })
    }
    await prisma.$disconnect()
  }
})().catch(error => { console.error(error.message); process.exitCode = 1 })
