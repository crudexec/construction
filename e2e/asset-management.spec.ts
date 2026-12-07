import { expect, test, type APIRequestContext, type Locator } from '@playwright/test'
import { login } from './helpers/auth'
import {
  closePrisma,
  createContractComplianceFixture,
  deleteFixtureCompany,
  type ContractComplianceFixture,
} from './helpers/test-data'

let fixture: ContractComplianceFixture

async function loginToken(request: APIRequestContext) {
  const loginResponse = await request.post('/api/auth/login', {
    data: {
      email: fixture.user.email,
      password: fixture.user.password,
    },
  })
  expect(loginResponse.ok()).toBeTruthy()
  const body = await loginResponse.json()
  return body.token as string
}

async function createAsset(request: APIRequestContext, token: string) {
  const response = await request.post('/api/assets', {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      name: 'E2E Excavator 310',
      description: 'ACA asset management coverage asset',
      type: 'EQUIPMENT',
      serialNumber: 'E2E-SN-310',
      status: 'AVAILABLE',
      currentLocation: 'Yard A',
      make: 'CAT',
      model: '310',
      year: 2024,
      vin: '1HTE2EASSET000001',
      licensePlate: 'E2E310',
      purchaseCost: 125_000,
      purchaseDate: '2026-01-15',
      warrantyExpiry: '2028-01-15',
      notes: 'Created by Playwright',
    },
  })
  expect(response.status()).toBe(201)
  return response.json()
}

function fieldByLabel(container: Locator, label: string) {
  return container.locator('label', { hasText: label }).first().locator('xpath=..').locator('input, textarea, select').first()
}

function modalByTitle(page: { locator: (selector: string, options?: { hasText?: string }) => Locator }, title: string) {
  return page.locator('div.fixed', { hasText: title }).last()
}

test.beforeEach(async () => {
  fixture = await createContractComplianceFixture()
})

test.afterEach(async () => {
  await deleteFixtureCompany(fixture.companyId)
})

test.afterAll(async () => {
  await closePrisma()
})

test('covers asset identity, purchase data, custom fields, assignment, rental history, meters, service, and DOT inspection', async ({ request }) => {
  const token = await loginToken(request)

  const statusResponse = await request.post('/api/asset-statuses', {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      name: 'E2E Ready for Dispatch',
      baseStatus: 'AVAILABLE',
      color: '#16a34a',
    },
  })
  expect(statusResponse.status()).toBe(201)
  const status = await statusResponse.json()

  const asset = await createAsset(request, token)
  expect(asset).toMatchObject({
    name: 'E2E Excavator 310',
    type: 'EQUIPMENT',
    make: 'CAT',
    model: '310',
    year: 2024,
    serialNumber: 'E2E-SN-310',
  })

  const updateResponse = await request.patch(`/api/assets/${asset.id}`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      statusDefinitionId: status.id,
      customStatusNote: 'Ready after pre-trip check',
      currentAssigneeId: fixture.user.id,
      purchasedFromVendorId: fixture.vendorId,
      poNumber: 'E2E-PO-ASSET',
      invoiceNumber: 'E2E-INV-ASSET',
      financingType: 'FINANCED',
      financedAmount: 100_000,
      lender: 'E2E Equipment Finance',
      loanTermMonths: 48,
      depreciationMethod: 'Straight line',
      usefulLifeYears: 7,
      salvageValue: 20_000,
    },
  })
  expect(updateResponse.ok()).toBeTruthy()
  const updated = await updateResponse.json()
  expect(updated).toMatchObject({
    statusDefinitionId: status.id,
    status: 'AVAILABLE',
    customStatusNote: 'Ready after pre-trip check',
    currentAssigneeId: fixture.user.id,
    purchasedFromVendorId: fixture.vendorId,
    poNumber: 'E2E-PO-ASSET',
    invoiceNumber: 'E2E-INV-ASSET',
    financingType: 'FINANCED',
    financedAmount: 100_000,
    lender: 'E2E Equipment Finance',
    loanTermMonths: 48,
  })

  const customFieldResponse = await request.post('/api/asset-custom-fields', {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      name: 'E2E Fleet Category',
      fieldType: 'SELECT',
      selectOptions: ['Earthwork', 'Concrete'],
    },
  })
  expect(customFieldResponse.status()).toBe(201)
  const customField = await customFieldResponse.json()

  const customValueResponse = await request.put(`/api/assets/${asset.id}/custom-field-values`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      values: {
        [customField.id]: 'Earthwork',
      },
    },
  })
  expect(customValueResponse.ok()).toBeTruthy()
  const customValues = await customValueResponse.json()
  expect(customValues[0]).toMatchObject({
    fieldDefinitionId: customField.id,
    value: 'Earthwork',
  })

  const firstRateResponse = await request.post(`/api/assets/${asset.id}/rental-rates`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      hourlyRate: 150,
      dailyRate: 900,
      monthlyRate: 18_000,
      notes: 'Initial ACA rental sheet rate',
    },
  })
  expect(firstRateResponse.status()).toBe(201)

  const secondRateResponse = await request.post(`/api/assets/${asset.id}/rental-rates`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      hourlyRate: 175,
      dailyRate: 1_000,
      monthlyRate: 20_000,
      notes: 'Updated ACA rental sheet rate',
    },
  })
  expect(secondRateResponse.status()).toBe(201)

  const ratesResponse = await request.get(`/api/assets/${asset.id}/rental-rates`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(ratesResponse.ok()).toBeTruthy()
  const rates = await ratesResponse.json()
  expect(rates).toHaveLength(2)
  expect(rates.map((rate: { hourlyRate: number }) => rate.hourlyRate).sort()).toEqual([150, 175])

  const hoursResponse = await request.post(`/api/assets/${asset.id}/meter-readings`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      readingType: 'HOURS',
      value: 420.5,
      recordedAt: '2026-06-10T12:00:00.000Z',
      notes: 'Morning check',
    },
  })
  expect(hoursResponse.status()).toBe(201)

  const milesResponse = await request.post(`/api/assets/${asset.id}/meter-readings`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      readingType: 'MILES',
      value: 12_345,
      recordedAt: '2026-06-11T12:00:00.000Z',
      notes: 'Transport mileage',
    },
  })
  expect(milesResponse.status()).toBe(201)

  const assignmentResponse = await request.post(`/api/assets/${asset.id}/job-assignments`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      projectId: fixture.projectId,
      assignedAt: '2026-06-14',
      removedAt: '2026-06-16',
      notes: 'Assigned to ACA project',
    },
  })
  expect(assignmentResponse.status()).toBe(201)
  const assignment = await assignmentResponse.json()
  expect(assignment.project.id).toBe(fixture.projectId)
  expect(assignment.assignedAt).toContain('2026-06-14')
  expect(assignment.removedAt).toContain('2026-06-16')

  const activeAssignmentResponse = await request.post(`/api/assets/${asset.id}/job-assignments`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      projectId: fixture.projectId,
      assignedAt: '2026-06-17',
      notes: 'Active ACA assignment',
    },
  })
  expect(activeAssignmentResponse.status()).toBe(201)
  const activeAssignment = await activeAssignmentResponse.json()
  expect(activeAssignment.removedAt).toBeNull()

  const removalResponse = await request.patch(`/api/assets/job-assignments/${activeAssignment.id}`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(removalResponse.ok()).toBeTruthy()
  const removedAssignment = await removalResponse.json()
  expect(removedAssignment.removedAt).toBeTruthy()

  const serviceResponse = await request.post(`/api/assets/${asset.id}/maintenance/records`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      title: 'E2E Oil and hydraulic service',
      description: 'Logged basic fluids and filters',
      performedDate: '2026-06-12',
      serviceType: 'OIL_CHANGE',
      quantity: 12,
      quantityUnit: 'qt',
      meterReadingAtService: 421,
      cost: 325,
      notes: 'Oil, fuel filter, and hydraulic filter checked',
    },
  })
  expect(serviceResponse.status()).toBe(201)
  const service = await serviceResponse.json()
  expect(service).toMatchObject({
    serviceType: 'OIL_CHANGE',
    quantity: 12,
    quantityUnit: 'qt',
    meterReadingAtService: 421,
  })

  const inspectionResponse = await request.post(`/api/assets/${asset.id}/inspections`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      inspectionType: 'DOT',
      inspectionDate: '2026-06-13',
      inspectorName: 'E2E Inspector',
      certificateNumber: 'DOT-E2E-001',
      passed: true,
      expiryDate: '2027-06-13',
      notes: 'DOT inspection passed',
    },
  })
  expect(inspectionResponse.status()).toBe(201)
  const inspection = await inspectionResponse.json()
  expect(inspection).toMatchObject({
    inspectionType: 'DOT',
    inspectorName: 'E2E Inspector',
    certificateNumber: 'DOT-E2E-001',
    passed: true,
  })

  const detailResponse = await request.get(`/api/assets/${asset.id}`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(detailResponse.ok()).toBeTruthy()
  const detail = await detailResponse.json()
  expect(detail.currentAssignee.id).toBe(fixture.user.id)
  expect(detail.purchasedFromVendor.id).toBe(fixture.vendorId)
  expect(detail.statusDefinition.id).toBe(status.id)
  expect(detail.customFieldValues[0]).toMatchObject({
    fieldDefinitionId: customField.id,
    value: 'Earthwork',
  })
  expect(detail.maintenanceRecords[0].title).toBe('E2E Oil and hydraulic service')
  expect(detail.inspections[0].inspectionType).toBe('DOT')
})

test('captures meter readings on issues, bundles issues into work orders, records comments, and exposes QR issue log', async ({ request }) => {
  const token = await loginToken(request)
  const asset = await createAsset(request, token)

  const issueResponse = await request.post(`/api/assets/${asset.id}/issues`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      title: 'E2E hydraulic leak',
      description: 'Hydraulic fluid visible under machine',
      urgency: 'URGENT',
      meterReadingType: 'HOURS',
      meterReadingValue: 430,
    },
  })
  expect(issueResponse.status()).toBe(201)
  const issue = await issueResponse.json()
  expect(issue).toMatchObject({
    title: 'E2E hydraulic leak',
    urgency: 'URGENT',
    status: 'OPEN',
  })
  expect(issue.meterReading).toMatchObject({
    readingType: 'HOURS',
    value: 430,
  })

  const issueCommentResponse = await request.post(`/api/assets/issues/${issue.id}/comments`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      content: 'E2E issue comment for work-order handoff',
    },
  })
  expect(issueCommentResponse.status()).toBe(201)
  const issueComment = await issueCommentResponse.json()
  expect(issueComment.content).toBe('E2E issue comment for work-order handoff')

  const workOrderResponse = await request.post('/api/work-orders', {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      title: 'E2E repair hydraulic leak',
      description: 'Bundle issue into repair order',
      scheduledDate: '2026-06-14',
      estimatedDuration: 4,
      actualDuration: 3.75,
      estimatedCost: 1_250,
      actualCost: 1_175,
      assignedToId: fixture.user.id,
      issueIds: [issue.id],
    },
  })
  expect(workOrderResponse.status()).toBe(201)
  const workOrder = await workOrderResponse.json()
  expect(workOrder).toMatchObject({
    assetId: asset.id,
    title: 'E2E repair hydraulic leak',
    status: 'SCHEDULED',
    estimatedDuration: 4,
    actualDuration: 3.75,
    estimatedCost: 1_250,
    actualCost: 1_175,
  })
  expect(workOrder.assignedTo.id).toBe(fixture.user.id)
  expect(workOrder.issues).toHaveLength(1)
  expect(workOrder.issues[0].issue.id).toBe(issue.id)

  const listedIssuesResponse = await request.get(`/api/assets/${asset.id}/issues?status=IN_PROGRESS`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(listedIssuesResponse.ok()).toBeTruthy()
  const listedIssues = await listedIssuesResponse.json()
  expect(listedIssues.some((listedIssue: { id: string }) => listedIssue.id === issue.id)).toBe(true)

  const workOrderCommentResponse = await request.post(`/api/work-orders/${workOrder.id}/comments`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      content: 'E2E work order schedule confirmed',
    },
  })
  expect(workOrderCommentResponse.status()).toBe(201)
  const workOrderComment = await workOrderCommentResponse.json()
  expect(workOrderComment.content).toBe('E2E work order schedule confirmed')

  const completedResponse = await request.patch(`/api/work-orders/${workOrder.id}`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      status: 'COMPLETED',
      actualDuration: 3.5,
      actualCost: 1_100,
    },
  })
  expect(completedResponse.ok()).toBeTruthy()
  const completed = await completedResponse.json()
  expect(completed).toMatchObject({
    status: 'COMPLETED',
    actualDuration: 3.5,
    actualCost: 1_100,
  })

  const resolvedIssuesResponse = await request.get(`/api/assets/${asset.id}/issues?status=RESOLVED`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(resolvedIssuesResponse.ok()).toBeTruthy()
  const resolvedIssues = await resolvedIssuesResponse.json()
  expect(resolvedIssues.some((resolvedIssue: { id: string }) => resolvedIssue.id === issue.id)).toBe(true)

  const shareResponse = await request.post(`/api/assets/${asset.id}/share`, {
    headers: { Authorization: `Bearer ${token}` },
    data: {},
  })
  expect(shareResponse.status()).toBe(200)
  const share = await shareResponse.json()
  expect(share.shareToken).toBeTruthy()
  expect(share.shareUrl).toContain(`/shared/asset/${share.shareToken}`)

  const publicLogResponse = await request.get(`/api/shared/asset/${share.shareToken}`)
  expect(publicLogResponse.ok()).toBeTruthy()
  const publicLog = await publicLogResponse.json()
  expect(publicLog.asset).toMatchObject({
    id: asset.id,
    name: 'E2E Excavator 310',
    make: 'CAT',
    model: '310',
  })

  const publicIssueResponse = await request.post(`/api/shared/asset/${share.shareToken}`, {
    data: {
      title: 'E2E QR reported tire issue',
      description: 'Submitted from shared issue log',
      reporterName: 'QR Reporter',
      meterReadingType: 'HOURS',
      meterReadingValue: 431,
      urgency: 'HIGH',
    },
  })
  expect(publicIssueResponse.status()).toBe(201)
  await expect(publicIssueResponse.json()).resolves.toEqual({ success: true })

  const refreshedPublicLogResponse = await request.get(`/api/shared/asset/${share.shareToken}`)
  expect(refreshedPublicLogResponse.ok()).toBeTruthy()
  const refreshedPublicLog = await refreshedPublicLogResponse.json()
  expect(refreshedPublicLog.issues.some((publicIssue: { title: string }) => publicIssue.title === 'E2E QR reported tire issue')).toBe(true)
})

test('creates an asset and edits identity, assignment, purchase, status, and custom fields in the UI', async ({ page, request }) => {
  const token = await loginToken(request)

  const statusResponse = await request.post('/api/asset-statuses', {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      name: 'E2E UI Ready',
      baseStatus: 'AVAILABLE',
      color: '#16a34a',
    },
  })
  expect(statusResponse.status()).toBe(201)
  const status = await statusResponse.json()

  const customFieldResponse = await request.post('/api/asset-custom-fields', {
    headers: { Authorization: `Bearer ${token}` },
    data: {
      name: 'E2E UI Fleet Category',
      fieldType: 'SELECT',
      selectOptions: ['Earthwork', 'Concrete'],
    },
  })
  expect(customFieldResponse.status()).toBe(201)

  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/new')

  await page.getByLabel(/Asset Name/).fill('E2E UI Loader 544')
  await page.getByLabel('Status *', { exact: true }).selectOption('IN_USE')
  await page.getByLabel('Status *', { exact: true }).selectOption(`custom:${status.id}`)
  await page.getByLabel(/Asset Type/).selectOption('EQUIPMENT')
  await page.getByLabel(/Serial Number/).fill('E2E-UI-SN-544')
  await page.getByLabel(/Make/).fill('CAT')
  await page.getByLabel(/Model/).fill('544')
  await page.getByLabel(/Year/).fill('2025')
  await page.getByLabel(/VIN/).fill('VIN-E2E-UI-544')
  await page.getByLabel(/License Plate/).fill('UI544')
  await page.getByLabel(/Description/).fill('Created through Playwright asset UI')
  await page.getByRole('button', { name: '+ Add yard', exact: true }).click()
  await page.getByLabel('New yard name').fill('Yard B')
  await page.getByRole('button', { name: 'Save yard', exact: true }).click()
  await expect(page.getByLabel('Location (job or yard)').locator('option:checked')).toHaveText('Yard B')
  await page.getByLabel(/Purchase Cost/).fill('135000')
  await page.getByLabel(/Additional Notes/).fill('Initial UI-created asset notes')
  await page.getByRole('button', { name: 'Create Asset' }).click()

  await page.waitForURL('**/dashboard/assets/**')
  await expect(page.getByRole('heading', { name: 'E2E UI Loader 544' })).toBeVisible()
  await expect(page.getByText('SN: E2E-UI-SN-544')).toBeVisible()
  await expect(page.getByRole('region', { name: 'Asset information', exact: true }).getByText('E2E UI Ready')).toBeVisible()
  await expect(page.getByRole('region', { name: 'Asset information', exact: true }).getByText('$135,000')).toBeVisible()

  const assetUrl = page.url()
  const assetId = assetUrl.split('/').filter(Boolean).pop()
  expect(assetId).toBeTruthy()

  await page.getByRole('button', { name: 'Edit' }).click()
  await page.getByRole('button', { name: 'New Custom Status' }).click()
  let modal = modalByTitle(page, 'New Custom Status')
  await fieldByLabel(modal, 'Status Name').fill('E2E UI Awaiting Parts')
  await fieldByLabel(modal, 'Base Status').selectOption('UNDER_MAINTENANCE')
  await modal.getByRole('button', { name: 'Create Status' }).click()
  await expect(modal).toHaveCount(0)

  await page.getByRole('button', { name: 'Add Custom Field' }).click()
  modal = modalByTitle(page, 'Add Custom Field')
  await fieldByLabel(modal, 'Field Name').fill('E2E UI Service Region')
  await fieldByLabel(modal, 'Field Type').selectOption('SELECT')
  await fieldByLabel(modal, 'Dropdown Options').fill('West\nEast')
  await modal.getByRole('button', { name: 'Create Field' }).click()
  await expect(modal).toHaveCount(0)

  await fieldByLabel(page.locator('body'), 'Name').fill('E2E UI Loader 544 Updated')
  await fieldByLabel(page.locator('body'), 'Assignment (person)').selectOption(fixture.user.id)
  await fieldByLabel(page.locator('body'), 'Status Note').fill('Ready for ACA dispatch')
  await fieldByLabel(page.locator('body'), 'E2E UI Fleet Category').selectOption('Earthwork')
  await fieldByLabel(page.locator('body'), 'E2E UI Service Region').selectOption('West')
  await page.getByRole('button', { name: 'Save Changes' }).click()

  await expect(page.getByRole('heading', { name: 'E2E UI Loader 544 Updated' })).toBeVisible()
  await expect(page.getByRole('region', { name: 'Asset information', exact: true }).getByText('E2E UI Awaiting Parts')).toBeVisible()
  await expect(page.getByText('Ready for ACA dispatch')).toBeVisible()
  await expect(page.getByText(`(${fixture.user.email})`)).toBeVisible()
  await expect(page.getByText('E2E UI Fleet Category')).toBeVisible()
  await expect(page.getByText('Earthwork')).toBeVisible()
  await expect(page.getByText('E2E UI Service Region')).toBeVisible()
  await expect(page.getByText('West')).toBeVisible()

  await page.getByRole('button', { name: 'Purchase' }).click()
  await page.getByRole('button', { name: 'Edit' }).click()
  await fieldByLabel(page.locator('body'), 'Purchased From (Vendor)').selectOption(fixture.vendorId)
  await fieldByLabel(page.locator('body'), 'PO Number').fill('E2E-UI-PO-544')
  await fieldByLabel(page.locator('body'), 'Invoice Number').fill('E2E-UI-INV-544')
  await fieldByLabel(page.locator('body'), 'Financing Type').selectOption('FINANCED')
  await fieldByLabel(page.locator('body'), 'Financed Amount').fill('100000')
  await fieldByLabel(page.locator('body'), 'Lender').fill('E2E UI Equipment Finance')
  await fieldByLabel(page.locator('body'), 'Loan Term (months)').fill('48')
  await fieldByLabel(page.locator('body'), 'Depreciation Method').fill('Straight line')
  await fieldByLabel(page.locator('body'), 'Useful Life (years)').fill('7')
  await fieldByLabel(page.locator('body'), 'Salvage Value').fill('20000')
  await page.getByRole('button', { name: 'Save Changes' }).click()

  await expect(page.getByText('E2E Vendor Company')).toBeVisible()
  await expect(page.getByText('E2E-UI-PO-544')).toBeVisible()
  await expect(page.getByText('E2E-UI-INV-544')).toBeVisible()
  await expect(page.getByText('FINANCED', { exact: true })).toBeVisible()
  await expect(page.getByText('E2E UI Equipment Finance')).toBeVisible()
  await expect(page.getByText('48 months')).toBeVisible()
  await expect(page.getByText('Straight line')).toBeVisible()

  const detailResponse = await request.get(`/api/assets/${assetId}`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(detailResponse.ok()).toBeTruthy()
  const detail = await detailResponse.json()
  expect(detail).toMatchObject({
    name: 'E2E UI Loader 544 Updated',
    make: 'CAT',
    model: '544',
    year: 2025,
    currentAssigneeId: fixture.user.id,
    purchasedFromVendorId: fixture.vendorId,
    poNumber: 'E2E-UI-PO-544',
    invoiceNumber: 'E2E-UI-INV-544',
    financingType: 'FINANCED',
    financedAmount: 100_000,
  })
  expect(detail.customFieldValues.some((value: { value: string }) => value.value === 'Earthwork')).toBe(true)
})

test('drives rental, meter, job assignment, maintenance, DOT, and issue tabs from the UI', async ({ page, request }) => {
  const token = await loginToken(request)
  const asset = await createAsset(request, token)

  await login(page, fixture.user.email, fixture.user.password)
  await page.goto(`/dashboard/assets/${asset.id}`)
  await expect(page.getByRole('heading', { name: 'E2E Excavator 310' })).toBeVisible()

  await page.getByRole('button', { name: 'Rental Pricing' }).click()
  await page.getByRole('button', { name: 'Update Rates' }).click()
  let modal = modalByTitle(page, 'Update Rental Rates')
  await fieldByLabel(modal, 'Hourly Rate').fill('150')
  await fieldByLabel(modal, 'Daily Rate').fill('900')
  await fieldByLabel(modal, 'Monthly Rate').fill('18000')
  await fieldByLabel(modal, 'Notes').fill('Initial UI rental rate')
  await modal.getByRole('button', { name: 'Save Rates' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByText('$150')).toBeVisible()

  await page.getByRole('button', { name: 'Update Rates' }).click()
  modal = modalByTitle(page, 'Update Rental Rates')
  await fieldByLabel(modal, 'Hourly Rate').fill('175')
  await fieldByLabel(modal, 'Daily Rate').fill('1000')
  await fieldByLabel(modal, 'Monthly Rate').fill('20000')
  await fieldByLabel(modal, 'Notes').fill('Updated UI rental rate')
  await modal.getByRole('button', { name: 'Save Rates' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByText('$175')).toBeVisible()
  await page.getByRole('button', { name: /Show history/ }).click()
  await expect(page.getByText('$150')).toBeVisible()

  await page.getByRole('button', { name: 'Meter Reads' }).click()
  await page.getByRole('button', { name: 'Log Reading' }).click()
  modal = modalByTitle(page, 'Log Meter Reading')
  await expect(modal.getByText('Saved readings are kept in dated sequence')).toBeVisible()
  await fieldByLabel(modal, 'Meter Type (Hours or Miles)').selectOption('HOURS')
  await fieldByLabel(modal, 'Hour Meter Reading').fill('420.5')
  await fieldByLabel(modal, 'Notes').fill('UI morning check')
  await modal.getByRole('button', { name: 'Log Reading' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByText('420.5')).toBeVisible()
  await expect(page.getByText('UI morning check')).toBeVisible()

  await page.getByRole('button', { name: 'Locations' }).click()
  await page.getByRole('button', { name: 'Set Location' }).click()
  modal = modalByTitle(page, 'Set Location')
  await modal.getByLabel('Location (job or yard)').selectOption(`project:${fixture.projectId}`)
  await fieldByLabel(modal, 'Arrival Date').fill('2026-06-14')
  await fieldByLabel(modal, 'Departure Date').fill('2026-06-16')
  await fieldByLabel(modal, 'Notes').fill('UI assigned to ACA project')
  await modal.getByRole('button', { name: 'Save Location' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByText('UI assigned to ACA project')).toBeVisible()

  const uiAssignmentsResponse = await request.get(`/api/assets/${asset.id}/job-assignments`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(uiAssignmentsResponse.ok()).toBeTruthy()
  const uiAssignments = await uiAssignmentsResponse.json()
  const uiAssignment = uiAssignments.find((assignment: { notes: string | null }) => assignment.notes === 'UI assigned to ACA project')
  expect(uiAssignment.assignedAt).toContain('2026-06-14')
  expect(uiAssignment.removedAt).toContain('2026-06-16')

  await page.getByRole('button', { name: 'Maintenance & Service' }).click()
  await page.getByRole('button', { name: 'Log Record' }).click()
  modal = modalByTitle(page, 'Log Service / Maintenance Record')
  await fieldByLabel(modal, 'Title').fill('UI oil and hydraulic service')
  await fieldByLabel(modal, 'Service Type').selectOption('OIL_CHANGE')
  await fieldByLabel(modal, 'Quantity').fill('12')
  await fieldByLabel(modal, 'Unit').fill('qt')
  await fieldByLabel(modal, 'Meter Reading at Service').fill('421')
  await fieldByLabel(modal, 'Cost').fill('325')
  await fieldByLabel(modal, 'Notes').fill('Oil, fuel, hydraulic filters checked in UI')
  await modal.getByRole('button', { name: 'Log Record' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByText('UI oil and hydraulic service')).toBeVisible()
  await expect(page.getByText('Oil Change')).toBeVisible()

  await page.getByRole('button', { name: 'Log Inspection' }).click()
  modal = modalByTitle(page, 'Log Inspection')
  await fieldByLabel(modal, 'Type').selectOption('DOT')
  await fieldByLabel(modal, 'Result').selectOption('true')
  await fieldByLabel(modal, 'Inspector Name').fill('UI DOT Inspector')
  await fieldByLabel(modal, 'Certificate Number').fill('DOT-UI-001')
  await fieldByLabel(modal, 'Notes').fill('DOT inspection logged through UI')
  await modal.getByRole('button', { name: 'Log Inspection' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByText('UI DOT Inspector')).toBeVisible()
  await expect(page.getByText('DOT-UI-001')).toBeVisible()
  await expect(page.getByRole('combobox', { name: /Inspection result for/ })).toHaveValue('true')

  await page.getByRole('button', { name: 'Issues' }).click()
  await page.getByRole('button', { name: 'Log Issue' }).click()
  modal = page.getByRole('dialog', { name: 'Log an Issue' })
  await fieldByLabel(modal, 'Title').fill('UI hydraulic leak')
  await fieldByLabel(modal, 'Description').fill('Hydraulic fluid visible under machine')
  await fieldByLabel(modal, 'Urgency').selectOption('URGENT')
  await fieldByLabel(modal, 'Initial Issue Status').selectOption('OPEN')
  await expect(modal.getByText('Every issue captures')).toBeVisible()
  await modal.getByLabel('Issue meter type').selectOption('HOURS')
  await modal.getByPlaceholder('Hour meter').fill('430')
  await expect(modal.getByText('Notification Routing')).toBeVisible()
  const staffSettingsResponse = page.waitForResponse((response) =>
    response.url().includes('/api/asset-issue-notification-settings') &&
    response.request().method() === 'PATCH'
  )
  await modal.getByLabel('Notify staff').click()
  await expect((await staffSettingsResponse).ok()).toBeTruthy()
  const recipientSettingsResponse = page.waitForResponse((response) =>
    response.url().includes('/api/asset-issue-notification-settings') &&
    response.request().method() === 'PATCH'
  )
  await modal.getByLabel(new RegExp(`${fixture.user.email.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}`)).click()
  await expect((await recipientSettingsResponse).ok()).toBeTruthy()
  await modal.getByRole('button', { name: 'Log Issue' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByText('UI hydraulic leak')).toBeVisible()
  await expect(page.getByLabel('Issue urgency', { exact: true })).toHaveValue('URGENT')
  await expect(page.getByRole('cell', { name: '430 hours', exact: true })).toBeVisible()

  await page.getByRole('button', { name: /UI hydraulic leak/ }).click()
  await page.getByPlaceholder('Add a comment...').fill('UI issue comment added')
  const commentResponse = page.waitForResponse((response) =>
    response.url().includes('/api/assets/issues/') &&
    response.url().includes('/comments') &&
    response.request().method() === 'POST'
  )
  await page.getByRole('button', { name: 'Post' }).click()
  await expect((await commentResponse).ok()).toBeTruthy()

  await page.goto('/dashboard/assets/work-orders')
  await page.getByRole('button', { name: 'New Work Order' }).click()
  modal = modalByTitle(page, 'New Work Order')
  await modal.getByLabel('Asset *', { exact: true }).selectOption(asset.id)
  await fieldByLabel(modal, 'Title').fill('UI repair hydraulic leak')
  await fieldByLabel(modal, 'Estimated Duration (hrs)').fill('4')
  await fieldByLabel(modal, 'Actual Duration (hrs)').fill('3.5')
  await fieldByLabel(modal, 'Estimated Cost').fill('1250')
  await fieldByLabel(modal, 'Actual Cost').fill('1100')
  await modal.getByLabel(/UI hydraulic leak/).check()
  await modal.getByRole('button', { name: 'Create Work Order' }).click()
  await expect(modal).toHaveCount(0)
  await expect(page.getByRole('link', { name: 'UI repair hydraulic leak' })).toBeVisible()

  await page.goto(`/dashboard/assets/${asset.id}`)
  await page.getByRole('button', { name: 'QR Code' }).click()
  modal = modalByTitle(page, 'Issue Log QR Code')
  await expect(modal.getByRole('button', { name: 'Print' })).toBeDisabled()
  await expect(modal.getByRole('button', { name: 'Download' })).toBeDisabled()
  const shareResponse = page.waitForResponse((response) =>
    response.url().includes(`/api/assets/${asset.id}/share`) &&
    response.request().method() === 'POST'
  )
  await modal.getByRole('button', { name: 'Generate QR Code' }).click()
  await expect((await shareResponse).ok()).toBeTruthy()
  await expect(modal.getByRole('button', { name: 'Print' })).toBeEnabled()
  await expect(modal.getByRole('button', { name: 'Download' })).toBeEnabled()

  const ratesResponse = await request.get(`/api/assets/${asset.id}/rental-rates`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(ratesResponse.ok()).toBeTruthy()
  const rates = await ratesResponse.json()
  expect(rates).toHaveLength(2)

  const meterResponse = await request.get(`/api/assets/${asset.id}/meter-readings`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(meterResponse.ok()).toBeTruthy()
  const meterReadings = await meterResponse.json()
  expect(meterReadings.some((reading: { value: number }) => reading.value === 420.5)).toBe(true)

  const assignmentsResponse = await request.get(`/api/assets/${asset.id}/job-assignments`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(assignmentsResponse.ok()).toBeTruthy()
  const assignments = await assignmentsResponse.json()
  expect(assignments.some((assignment: { notes: string | null }) => assignment.notes === 'UI assigned to ACA project')).toBe(true)

  const issuesResponse = await request.get(`/api/assets/${asset.id}/issues`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(issuesResponse.ok()).toBeTruthy()
  const issues = await issuesResponse.json()
  expect(issues.some((issue: { title: string; _count?: { comments: number } }) => issue.title === 'UI hydraulic leak' && (issue._count?.comments ?? 0) > 0)).toBe(true)

  const detailResponse = await request.get(`/api/assets/${asset.id}`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  expect(detailResponse.ok()).toBeTruthy()
  const detail = await detailResponse.json()
  expect(detail.maintenanceRecords.some((record: { title: string }) => record.title === 'UI oil and hydraulic service')).toBe(true)
  expect(detail.inspections.some((inspection: { certificateNumber: string | null }) => inspection.certificateNumber === 'DOT-UI-001')).toBe(true)
})

test('creates asset-first work orders with selected issues and an optional date range', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const truck = await createAsset(request, token)
  const other = await request.post('/api/assets', { headers, data: { name: 'Service van', type: 'VEHICLE' } })
  expect(other.status()).toBe(201)
  const van = await other.json()

  for (const [assetId, title, status] of [
    [truck.id, 'Hood latch', 'OPEN'], [truck.id, 'Battery', 'OPEN'],
    [truck.id, 'Old repair', 'CLOSED'], [van.id, 'Tail light', 'OPEN']
  ]) {
    expect((await request.post(`/api/assets/${assetId}/issues`, { headers, data: { title, status } })).status()).toBe(201)
  }
  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/work-orders')
  await page.getByRole('button', { name: 'New Work Order' }).click()
  const dialog = page.getByRole('dialog', { name: 'New Work Order' })
  const save = dialog.getByRole('button', { name: 'Create Work Order' })
  await expect(save).toBeDisabled()
  await dialog.getByLabel('Asset *', { exact: true }).selectOption(truck.id)
  await expect(dialog.getByRole('checkbox')).toHaveCount(2)
  await dialog.getByRole('button', { name: 'Select all' }).click()
  await expect(dialog.getByRole('checkbox', { name: /Battery/ })).toBeChecked()
  await dialog.getByRole('button', { name: 'Clear all' }).click()
  await expect(dialog.getByRole('checkbox', { name: /Battery/ })).not.toBeChecked()
  await dialog.getByRole('checkbox', { name: /Battery/ }).check()
  await dialog.getByLabel('Asset *', { exact: true }).selectOption(van.id)
  await expect(dialog.getByRole('checkbox')).toHaveCount(1)
  await expect(dialog.getByRole('checkbox', { name: /Tail light/ })).not.toBeChecked()
  await dialog.getByLabel('Asset *', { exact: true }).selectOption(truck.id)
  await expect(dialog.getByRole('checkbox', { name: /Battery/ })).not.toBeChecked()
  await dialog.getByRole('checkbox', { name: /Hood latch/ }).check()
  await dialog.getByLabel('Start date').fill('2026-12-07')
  await dialog.getByLabel('End date').fill('2026-12-09')
  await save.click()
  const title = `Work order for ${truck.name}`
  const range = '12/7/2026 – 12/9/2026'
  await expect(page.getByText(range)).toBeVisible()
  await page.getByRole('link', { name: title }).click()
  await expect(page).toHaveURL(/\/work-orders\/[^/]+$/)
  await page.reload()
  await expect(page.getByRole('heading', { name: title })).toBeVisible()
  await expect(page.getByRole('link', { name: truck.name })).toBeVisible()
  await expect(page.getByText(range)).toBeVisible()
  await expect(page.getByRole('button', { name: 'Hood latch', exact: true })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Battery', exact: true })).toHaveCount(0)
})

test('validates work order dates and claims only open issues for the chosen asset', async ({ request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const asset = await createAsset(request, token)
  const other = await createAsset(request, token)
  const create = (data: Record<string, unknown>) => request.post('/api/work-orders', { headers, data })
  const issueIds: string[] = []
  for (const id of [asset.id, other.id]) {
    const response = await request.post(`/api/assets/${id}/issues`, { headers, data: { title: 'Repair' } })
    expect(response.status()).toBe(201)
    issueIds.push((await response.json()).id)
  }
  expect((await create({})).status()).toBe(400)
  expect((await create({ assetId: asset.id, scheduledEndDate: '2026-12-09' })).status()).toBe(400)
  expect((await create({ assetId: asset.id, scheduledDate: '2026-02-31' })).status()).toBe(400)
  expect((await create({ assetId: asset.id, scheduledDate: '2026-12-09', scheduledEndDate: '2026-12-07' })).status()).toBe(400)
  expect((await create({ assetId: asset.id, issueIds })).status()).toBe(409)
  const simultaneous = await Promise.all([1, 2].map(() => create({ assetId: asset.id, issueIds: [issueIds[0]] })))
  expect(simultaneous.map(r => r.status()).sort()).toEqual([201, 409])
  const empty = await create({ assetId: asset.id })
  expect(empty.status()).toBe(201)
  expect(await empty.json()).toMatchObject({
    title: `Work order for ${asset.name}`, description: null, assetId: asset.id,
    scheduledDate: null, scheduledEndDate: null, issues: []
  })
  expect(await (await request.get('/api/work-orders', { headers })).json()).toHaveLength(2)
})

test('moves a formatted draft to a new tab, creates it once, and edits the saved order', async ({ page, request }) => {
  const token = await loginToken(request)
  const asset = await createAsset(request, token)
  const headers = { Authorization: `Bearer ${token}` }
  const issue = await request.post(`/api/assets/${asset.id}/issues`, { headers, data: { title: 'Hood latch' } })
  expect(issue.status()).toBe(201)
  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/work-orders')
  await page.getByRole('button', { name: 'New Work Order' }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Asset *', { exact: true }).selectOption(asset.id)
  await dialog.getByRole('checkbox', { name: /Hood latch/ }).check()
  await dialog.getByLabel('Title (optional)').fill('Hood service')
  const notes = dialog.getByRole('textbox', { name: 'Description (optional)' })
  await notes.click()
  await dialog.getByRole('button', { name: 'Numbered list' }).click()
  await dialog.getByRole('button', { name: 'Bold', exact: true }).click()
  await page.keyboard.type('Inspect the latch')
  await page.keyboard.press('Enter')
  await page.keyboard.type('Check the cable')
  await page.keyboard.press('Tab')
  await page.keyboard.press('Shift+Tab')
  await page.keyboard.press('Tab')
  const popup = page.waitForEvent('popup')
  await dialog.getByRole('button', { name: 'Open in new tab' }).click()
  const tab = await popup
  await expect(dialog).toHaveCount(0)
  await expect(tab.getByLabel('Title (optional)')).toHaveValue('Hood service')
  await tab.reload()
  await expect(tab.getByRole('checkbox', { name: /Hood latch/ })).toBeChecked()
  await expect(tab.getByRole('textbox', { name: 'Description (optional)' }).locator('ol ol strong')).toHaveText('Check the cable')
  await tab.getByRole('button', { name: 'Create Work Order' }).click()
  await expect(tab.getByRole('heading', { name: 'Hood service' })).toBeVisible()
  const region = tab.getByRole('region', { name: 'Description' })
  await expect(region.locator('ol strong').first()).toHaveText('Inspect the latch')
  await expect(region.locator('ol ol strong')).toHaveText('Check the cable')
  const before = await tab.locator('time[datetime]').evaluateAll(nodes => nodes.map(n => n.getAttribute('datetime')))
  await tab.getByRole('button', { name: 'Edit work order' }).click()
  const edit = tab.getByRole('dialog', { name: 'Edit Work Order' })
  await edit.getByLabel('Title (optional)').fill('Hood latch replacement')
  await edit.getByLabel('Start date').fill('2026-12-07')
  await edit.getByLabel('End date').fill('2026-12-09')
  await edit.getByLabel('Assigned To').selectOption(fixture.user.id)
  await edit.getByLabel('Estimated Duration (hrs)').fill('1.25')
  await edit.getByLabel('Actual Duration (hrs)').fill('0')
  await edit.getByLabel('Estimated Cost').fill('34.95')
  await edit.getByLabel('Actual Cost').fill('0')
  await edit.getByRole('button', { name: 'Save changes' }).click()
  await expect(edit).toHaveCount(0)
  await tab.reload()
  await expect(tab.getByRole('heading', { name: 'Hood latch replacement' })).toBeVisible()
  await expect(region.locator('ol ol strong')).toHaveText('Check the cable')
  const after = await tab.locator('time[datetime]').evaluateAll(nodes => nodes.map(n => n.getAttribute('datetime')))
  expect(after[0]).toBe(before[0])
  expect(after[1]! > before[1]!).toBe(true)
  const response = await request.get('/api/work-orders', { headers })
  const orders = await response.json()
  expect(orders).toHaveLength(1)
  expect(orders[0]).toMatchObject({ assetId: asset.id, estimatedCost: 34.95, actualCost: 0,
    estimatedDuration: 1.25, actualDuration: 0, assignedToId: fixture.user.id,
    scheduledDate: '2026-12-07T00:00:00.000Z', scheduledEndDate: '2026-12-09T00:00:00.000Z' })
})

test('edits legacy notes, handles cleared fields, and preserves a newer work order edit', async ({ request, page }) => {
  const token = await loginToken(request)
  const asset = await createAsset(request, token)
  const headers = { Authorization: `Bearer ${token}` }
  const created = await request.post('/api/work-orders', { headers, data: {
    assetId: asset.id, title: 'Legacy service', description: 'Compare <part A>\nInspect seal.', actualCost: 12
  } })
  expect(created.status()).toBe(201)
  const order = await created.json()
  const api = `/api/work-orders/${order.id}`
  await login(page, fixture.user.email, fixture.user.password)
  await page.goto(`/dashboard/assets/work-orders/${order.id}`)
  await expect(page.getByRole('region', { name: 'Description' })).toContainText('Compare <part A>')
  await page.getByRole('button', { name: 'Edit work order' }).click()
  const edit = page.getByRole('dialog')
  const notes = edit.getByRole('textbox', { name: 'Description (optional)' })
  await expect(notes).toContainText('Inspect seal.')
  await notes.fill('Shop instructions')
  await notes.press('ControlOrMeta+a')
  await edit.getByRole('button', { name: 'Italic', exact: true }).click()
  await edit.getByRole('button', { name: 'Underline', exact: true }).click()
  await edit.getByRole('button', { name: 'Bulleted list', exact: true }).click()
  await edit.getByLabel('Actual Cost').fill('')
  await edit.getByLabel('Title (optional)').fill('')
  await edit.getByRole('button', { name: 'Save changes' }).click()
  await expect(edit).toHaveCount(0)
  const region = page.getByRole('region', { name: 'Description' })
  for (const tag of ['ul li', 'em', 'u']) await expect(region.locator(tag).first()).toHaveText('Shop instructions')
  const stale = await request.patch(api, { headers, data: { title: 'Stale title', expectedUpdatedAt: order.updatedAt } })
  expect(stale.status()).toBe(409)
  const updated = await (await request.get(api, { headers })).json()
  expect(updated).toMatchObject({ actualCost: null, description: 'Shop instructions', title: `Work order for ${asset.name}` })
  const plain = await request.patch(api, { headers, data: { description: 'Replacement plain text' } })
  expect(await plain.json()).toMatchObject({ description: 'Replacement plain text', descriptionFormat: null })
})

test('manages repairs, parts and per-issue comments inside the work order', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const truck = await createAsset(request, token)
  const other = await createAsset(request, token)
  async function report(assetId: string, title: string) {
    const response = await request.post(`/api/assets/${assetId}/issues`, { headers, data: { title } })
    expect(response.status()).toBe(201)
    return (await response.json()).id as string
  }
  const hood = await report(truck.id, 'Hood will not close')
  const lamp = await report(truck.id, 'Tail lamp')
  await report(other.id, 'Other vehicle repair')
  const created = await request.post('/api/work-orders', { headers, data: { assetId: truck.id, issueIds: [hood] } })
  expect(created.status()).toBe(201)
  const order = await created.json()
  await login(page, fixture.user.email, fixture.user.password)
  await page.goto(`/dashboard/assets/work-orders/${order.id}`)
  const issues = page.getByRole('region', { name: 'Work order issues' })
  const row = (title: string) => issues.getByRole('listitem').filter({ has: page.getByRole('button', { name: title, exact: true }) })

  await row('Hood will not close').getByRole('button', { name: 'Hood will not close', exact: true }).click()
  await issues.getByLabel('Issue title').fill('Replace hood latch')
  await issues.getByLabel('Issue description').fill('Replace latch and release cable.')
  await issues.getByLabel('Urgency').selectOption('HIGH')
  await issues.getByRole('button', { name: 'Save issue' }).click()
  const latch = row('Replace hood latch')
  await latch.getByText(/Parts needed/).click()
  for (const name of ['Hood latch', 'Release cable']) {
    await latch.getByRole('textbox', { name: 'Part name' }).fill(name)
    await latch.getByRole('button', { name: 'Add part' }).click()
    await expect(latch.getByRole('checkbox', { name })).toBeVisible()
  }
  await latch.getByRole('checkbox', { name: 'Hood latch' }).check()
  await expect(latch.getByText('Parts needed (1/2 ready)')).toBeVisible()
  await latch.getByText('Comments (0)').click()
  await latch.getByRole('textbox', { name: 'Issue comment' }).fill('Cable is on order')
  await latch.getByRole('button', { name: 'Post', exact: true }).click()
  await expect(latch.getByText('Cable is on order')).toBeVisible()
  await latch.getByText(/Parts needed/).click()
  await expect(latch.getByText('Cable is on order')).toBeVisible()

  await issues.getByRole('button', { name: 'Create issue', exact: true }).click()
  await issues.getByLabel('Issue title').fill('Replace battery')
  await issues.getByRole('button', { name: 'Create and add issue' }).click()
  await expect(row('Replace battery')).toBeVisible()
  await issues.getByRole('button', { name: 'Add existing issues' }).click()
  await expect(issues.getByRole('checkbox', { name: /Tail lamp/ })).toBeVisible()
  await expect(issues.getByRole('checkbox', { name: /Other vehicle/ })).toHaveCount(0)
  await issues.getByRole('checkbox', { name: /Tail lamp/ }).check()
  await issues.getByRole('button', { name: 'Add selected' }).click()
  await expect(row('Tail lamp')).toBeVisible()

  await issues.getByRole('button', { name: 'Move Tail lamp up' }).click()
  await expect(issues.getByRole('listitem').nth(1)).toContainText('Tail lamp')
  await page.reload()
  await expect(issues.getByRole('listitem').nth(1)).toContainText('Tail lamp')
  await row('Tail lamp').getByRole('button', { name: 'Tail lamp', exact: true }).click()
  await row('Tail lamp').getByRole('button', { name: 'Remove from work order' }).click()
  await expect(row('Tail lamp')).toHaveCount(0)
  expect((await request.get(`/api/assets/issues/${lamp}`, { headers })).ok()).toBeTruthy()

  await latch.getByRole('button', { name: 'Replace hood latch', exact: true }).click()
  await latch.getByLabel('Issue status').selectOption('CLOSED')
  await latch.getByRole('button', { name: 'Save issue' }).click()
  await expect(issues.getByRole('listitem').first()).toContainText('Replace battery')
  await expect(latch.getByText('Replace hood latch', { exact: true })).toHaveCSS('text-decoration-line', 'line-through')
  await page.reload()
  await expect(issues.getByRole('listitem').last()).toContainText('Replace hood latch')
  const saved = await (await request.get(`/api/assets/issues/${hood}`, { headers })).json()
  expect(saved).toMatchObject({ status: 'CLOSED', urgency: 'HIGH', description: 'Replace latch and release cable.',
    resolvedById: fixture.user.id, parts: [{ name: 'Hood latch', checked: true }, { name: 'Release cable', checked: false }],
    comments: [{ content: 'Cable is on order' }] })
  const battery = row('Replace battery')
  await expect(battery.getByText('Parts needed (0/0 ready)')).toBeVisible()
  await expect(battery.getByText('Comments (0)')).toBeVisible()
  await latch.getByRole('button', { name: 'Replace hood latch', exact: true }).click()
  await latch.getByRole('button', { name: 'Remove from work order' }).click()
  await expect(latch).toHaveCount(0)
  await page.goto(`/dashboard/assets/${truck.id}?tab=issues`)
  await page.getByRole('button', { name: /Replace hood latch/ }).click()
  await page.getByText('Parts needed (1/2 ready)').click()
  await expect(page.getByRole('checkbox', { name: 'Hood latch', exact: true })).toBeChecked()
  await expect(page.getByText('Cable is on order')).toBeVisible()
})

test('reordering detects stale neighbors, and linking or creating an issue is atomic and asset scoped', async ({ request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const truck = await createAsset(request, token)
  const other = await createAsset(request, token)
  const newOrder = await request.post('/api/work-orders', { headers, data: { assetId: truck.id } })
  const order = await newOrder.json()
  const linkUrl = `/api/work-orders/${order.id}/issues`
  const truckIssues = `/api/assets/${truck.id}/issues`
  const foreign = await request.post(`/api/assets/${other.id}/issues`, { headers, data: { title: 'Other issue', workOrderId: order.id } })
  expect(foreign.status()).toBe(400)
  expect(await (await request.get(`/api/assets/${other.id}/issues`, { headers })).json()).toHaveLength(0)
  const issueIds: string[] = []
  for (const title of ['One', 'Two', 'Three']) {
    const response = await request.post(truckIssues, { headers, data: { title } })
    issueIds.push((await response.json()).id)
  }
  const wrongIssue = await request.post(`/api/assets/${other.id}/issues`, { headers, data: { title: 'Other repair' } })
  const wrongId = (await wrongIssue.json()).id
  expect((await request.post(linkUrl, { headers, data: { issueIds: [issueIds[0], wrongId] } })).status()).toBe(400)
  expect((await (await request.get(`/api/assets/issues/${issueIds[0]}`, { headers })).json()).status).toBe('OPEN')
  expect((await request.post(linkUrl, { headers, data: { issueIds } })).status()).toBe(201)
  const move = { issueId: issueIds[1], neighborId: issueIds[0], direction: 'up' }
  const attempts = await Promise.all([1, 2].map(() => request.patch(linkUrl, { headers, data: move })))
  expect(attempts.map(r => r.status()).sort()).toEqual([200, 409])
  const data = { title: 'New finding', workOrderId: order.id, clientIssueId: crypto.randomUUID() }
  const retries = await Promise.all([1, 2].map(() => request.post(truckIssues, { headers, data })))
  expect(retries.map(r => r.status())).toEqual([201, 201])
  const partsUrl = `/api/assets/issues/${issueIds[0]}/parts`
  const part = { name: 'Filter', clientPartId: crypto.randomUUID() }
  for (let attempt = 0; attempt < 2; attempt++) {
    expect((await request.post(partsUrl, { headers, data: part })).status()).toBe(201)
  }
  const partQuery = '?partId=' + part.clientPartId
  expect((await request.patch(`/api/assets/issues/${issueIds[1]}/parts` + partQuery, { headers, data: { checked: true } })).status()).toBe(404)
  const stored = await (await request.get(`/api/assets/issues/${issueIds[0]}`, { headers })).json()
  expect(stored.parts).toHaveLength(1)
  expect(stored.parts[0].checked).toBe(false)
  expect((await request.delete(partsUrl + partQuery, { headers })).ok()).toBeTruthy()
  const detail = await (await request.get(`/api/work-orders/${order.id}`, { headers })).json()
  expect(detail.issues.map((link: { issueId: string }) => link.issueId)).toEqual([issueIds[1], issueIds[0], issueIds[2], data.clientIssueId])
})

test('triages fleet and per-asset issues and bundles a same-asset selection into existing and new orders', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const truck = await createAsset(request, token)
  const van = await (await request.post('/api/assets', { headers, data: { name: 'Service van', type: 'VEHICLE' } })).json()
  for (const [assetId, title, urgency] of [[truck.id, 'Battery', 'HIGH'], [truck.id, 'Brake light', 'LOW'], [van.id, 'Van repair', 'URGENT']]) {
    expect((await request.post(`/api/assets/${assetId}/issues`, { headers, data: { title, urgency } })).status()).toBe(201)
  }
  const share = await (await request.post(`/api/assets/${truck.id}/share`, { headers, data: {} })).json()
  expect((await request.post(`/api/shared/asset/${share.shareToken}`, { data: { title: 'Hood latch', reporterName: 'Sam in field',
    urgency: 'MEDIUM', meterReadingType: 'HOURS', meterReadingValue: 432 } })).status()).toBe(201)
  const target = await (await request.post('/api/work-orders', { headers, data: { assetId: truck.id, title: 'Shop visit' } })).json()
  const otherOrder = await (await request.post('/api/work-orders', { headers, data: { assetId: van.id, title: 'Van service' } })).json()
  const closed = await (await request.post('/api/work-orders', { headers, data: { assetId: truck.id, title: 'Past job' } })).json()
  await request.patch(`/api/work-orders/${closed.id}`, { headers, data: { status: 'COMPLETED' } })
  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/issues')
  const table = page.getByRole('table', { name: 'Equipment issues' })
  const row = (title: string) => table.getByRole('row').filter({ has: page.getByRole('button', { name: title, exact: true }) })
  await table.getByLabel('Select Battery', { exact: true }).check()
  await expect(table.getByLabel('Select Van repair')).toBeDisabled()
  await page.getByRole('button', { name: 'Clear selection' }).click()
  await page.getByLabel('Asset', { exact: true }).selectOption(truck.id)
  await expect(row('Van repair')).toHaveCount(0)
  await page.getByRole('button', { name: 'Sort by Urgency' }).click()
  await expect(table.locator('tbody tr').first()).toContainText('Battery')
  await page.getByText('More filters', { exact: true }).click()
  await page.getByLabel('Reported by', { exact: true }).selectOption('Sam in field')
  await expect(table.locator('tbody tr')).toHaveCount(1)
  await expect(row('Hood latch')).toContainText('432 hours')
  await page.getByLabel('Reported by', { exact: true }).selectOption('')
  const hood = row('Hood latch')
  await hood.getByRole('button', { name: 'Rename issue' }).click()
  await table.getByRole('textbox', { name: 'Issue title' }).fill('Replace latch')
  await table.getByRole('button', { name: 'Save', exact: true }).click()
  const latch = row('Replace latch')
  await latch.getByLabel('Issue urgency').selectOption('URGENT')
  await expect(table.locator('tbody tr').first()).toContainText('Replace latch')
  await row('Brake light').getByLabel('Issue status').selectOption('RESOLVED')
  await expect(row('Brake light')).toHaveCount(0)
  await table.getByLabel('Select page for one asset').check()
  await page.getByRole('button', { name: 'Add to existing work order' }).click()
  const dest = page.getByRole('combobox', { name: 'Destination work order' })
  await dest.selectOption(target.id)
  await expect(dest.locator(`option[value="${otherOrder.id}"]`)).toHaveCount(0)
  await expect(dest.locator(`option[value="${closed.id}"]`)).toHaveCount(0)
  await page.getByRole('button', { name: 'Add selected issues' }).click()
  await expect(page.getByRole('link', { name: 'Shop visit' })).toBeVisible()
  const existing = await (await request.get(`/api/work-orders/${target.id}`, { headers })).json()
  expect(existing.issues.map((link: { issue: { status: string } }) => link.issue.status)).toEqual(['IN_PROGRESS', 'IN_PROGRESS'])

  await page.goto(`/dashboard/assets/${truck.id}?tab=issues`)
  await expect(row('Van repair')).toHaveCount(0)
  await expect(latch.getByLabel('Issue urgency')).toHaveValue('URGENT')
  await expect(row('Brake light').getByLabel('Issue status')).toHaveValue('RESOLVED')
  await row('Brake light').getByLabel('Issue status').selectOption('OPEN')
  await expect(row('Brake light').getByLabel('Issue status')).toHaveValue('OPEN')
  await table.getByLabel('Select Brake light', { exact: true }).check()
  await table.getByLabel('Select Replace latch', { exact: true }).check()
  await page.getByRole('button', { name: 'Create work order', exact: true }).click()
  const draft = page.getByRole('dialog', { name: 'New Work Order' })
  await expect(draft.getByLabel('Asset *', { exact: true })).toHaveValue(truck.id)
  await expect(draft.getByRole('checkbox', { name: /Brake light/ })).toBeChecked()
  await expect(draft.getByRole('checkbox', { name: /Replace latch/ })).toBeChecked()
  await draft.getByLabel('Title (optional)').fill('Follow-up work')
  await draft.getByRole('button', { name: 'Create Work Order' }).click()
  await expect(page.getByRole('heading', { name: 'Follow-up work' })).toBeVisible()
  const bundled = page.getByRole('region', { name: 'Work order issues' })
  await expect(bundled.getByRole('listitem')).toHaveCount(2)
  await expect(bundled.getByRole('button', { name: 'Replace latch', exact: true })).toBeVisible()
  await expect(bundled.getByRole('button', { name: 'Brake light', exact: true })).toBeVisible()
})

test('bulk triage adds only missing links and rejects stale destinations or issue statuses', async ({ request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const asset = await createAsset(request, token)
  const assetId = asset.id
  const reports: string[] = []
  for (const title of ['Latch', 'Cable', 'Battery']) {
    const res = await request.post(`/api/assets/${assetId}/issues`, { headers, data: { title } })
    expect(res.status()).toBe(201)
    reports.push((await res.json()).id as string)
  }
  const target = await (await request.post('/api/work-orders', { headers, data: { assetId, issueIds: [reports[0]] } })).json()
  const orderUrl = `/api/work-orders/${target.id}`
  const add = () => request.post(orderUrl + '/issues', { headers, data: { issueIds: reports, addMissing: true } })
  expect((await add()).ok()).toBeTruthy()
  expect((await add()).ok()).toBeTruthy()
  const links = (await (await request.get(orderUrl, { headers })).json()).issues
  expect(links.map((l: { issueId: string }) => l.issueId)).toEqual(reports)
  await request.patch(orderUrl, { headers, data: { status: 'COMPLETED' } })
  expect((await add()).status()).toBe(409)
  const stale = await request.post('/api/work-orders', { headers, data: { assetId, issueIds: reports,
    reviewedStatuses: Object.fromEntries(reports.map(id => [id, 'IN_PROGRESS'])) } })
  expect(stale.status()).toBe(409)
  const orders = await (await request.get('/api/work-orders', { headers })).json()
  expect(orders).toHaveLength(1)
})

test('filters work orders by equipment ID and status and sorts scheduled and last updated dates', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const truckResponse = await request.post('/api/assets', { headers, data: { equipmentId: 'TRK-12', name: 'Dump truck', type: 'VEHICLE' } })
  expect(truckResponse.status()).toBe(201)
  const truck = await truckResponse.json()
  const other = await createAsset(request, token)

  async function order(assetId: string, title: string, scheduledDate?: string) {
    const response = await request.post('/api/work-orders', { headers, data: { assetId, title, scheduledDate } })
    expect(response.status()).toBe(201)
    return (await response.json()).id as string
  }
  const brakes = await order(truck.id, 'Tire and Brakes', '2027-01-10')
  const pump = await order(truck.id, 'Water pump', '2026-12-20')
  const battery = await order(truck.id, 'Battery')
  await order(truck.id, 'Annual inspection')
  const engine = await order(other.id, 'Engine repair')
  for (const id of [engine, battery, brakes, pump]) {
    expect((await request.patch(`/api/work-orders/${id}`, { headers, data: { status: 'IN_PROGRESS' } })).ok()).toBeTruthy()
  }

  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/work-orders')
  const assetFilter = page.getByLabel('Filter by asset')
  const statusFilter = page.getByLabel('Filter by status')
  await assetFilter.selectOption({ label: 'TRK-12 · Dump truck' })
  await statusFilter.selectOption({ label: 'In progress' })
  const titles = page.getByRole('table').getByRole('link')
  await expect(titles).toHaveCount(3)
  const schedule = page.getByRole('button', { name: 'Sort by Scheduled' })
  await schedule.click()
  await expect(titles).toHaveText(['Water pump', 'Tire and Brakes', 'Battery'])
  await schedule.click()
  await expect(titles).toHaveText(['Tire and Brakes', 'Water pump', 'Battery'])
  const updated = page.getByRole('button', { name: 'Sort by Last updated' })
  await updated.click()
  await expect(titles).toHaveText(['Water pump', 'Tire and Brakes', 'Battery'])
  await updated.click()
  await expect(titles).toHaveText(['Battery', 'Tire and Brakes', 'Water pump'])
  await statusFilter.selectOption({ label: 'Completed' })
  await expect(page.getByText('No work orders match these filters.')).toBeVisible()
  await page.getByRole('button', { name: 'Clear filters' }).click()
  await expect(titles).toHaveCount(5)
  await page.getByRole('link', { name: 'Tire and Brakes', exact: true }).click()
  await expect(page).toHaveURL(new RegExp('/work-orders/' + brakes + '$'))
})

test('uses selected recurring service items on new and existing orders and reuses them next interval', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const truck = await createAsset(request, token)
  const target = await (await request.post('/api/work-orders', { headers, data: { assetId: truck.id, title: 'Shop visit' } })).json()
  await login(page, fixture.user.email, fixture.user.password)
  const tab = `/dashboard/assets/${truck.id}?tab=maintenance`
  await page.goto(tab)
  await page.getByRole('button', { name: 'Add Schedule', exact: true }).click()
  const form = modalByTitle(page, 'Add Maintenance Schedule')
  await fieldByLabel(form, 'Title').fill('Monthly inspection')
  await fieldByLabel(form, 'Type').selectOption('RECURRING')
  await fieldByLabel(form, 'Interval').fill('30')
  await fieldByLabel(form, 'Next Due Date').fill('2026-12-07')
  for (const [i, title] of ['Change oil', 'Inspect brakes', 'Test battery'].entries()) {
    await form.getByRole('button', { name: 'Add service item' }).click()
    await form.getByLabel('Service item ' + (i + 1), { exact: true }).fill(title)
  }
  await form.getByLabel('Instructions for item 1').fill('Replace the filter.')
  await form.getByRole('button', { name: 'Add Schedule', exact: true }).click()
  await expect(form).toHaveCount(0)
  await page.getByLabel('Change oil', { exact: true }).check()
  await page.getByLabel('Destination work order').selectOption('new')
  await page.getByRole('button', { name: 'Create work order', exact: true }).click()
  const orderLink = page.getByRole('link', { name: 'Open work order' })
  await expect(orderLink).toBeVisible()
  const href = (await orderLink.getAttribute('href'))!
  await orderLink.click()
  await expect(page.getByRole('heading', { name: 'Monthly inspection' })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Change oil', exact: true })).toBeVisible()
  await page.goto(tab)
  await expect(page.getByRole('link', { name: 'Change oil · View issue' })).toBeVisible()
  await page.getByLabel('Inspect brakes', { exact: true }).check()
  await page.getByLabel('Destination work order').selectOption(target.id)
  await page.getByRole('button', { name: 'Add selected items' }).click()
  await expect(orderLink).toHaveAttribute('href', '/dashboard/assets/work-orders/' + target.id)
  await expect(page.getByLabel('Test battery', { exact: true })).not.toBeChecked()

  await page.getByRole('button', { name: 'Edit service items' }).click()
  await page.getByLabel('Service item 1', { exact: true }).fill('Change engine oil')
  await page.getByLabel('Instructions for item 1').fill('Replace the filter and inspect the seal.')
  await page.getByRole('button', { name: 'Save service items' }).click()
  await expect(page.getByRole('link', { name: 'Change engine oil · View issue' })).toBeVisible()
  const original = await (await request.get('/api/work-orders/' + href.split('/').pop(), { headers })).json()
  expect(original.issues.map((entry: { issue: { title: string } }) => entry.issue.title)).toEqual(['Change oil'])
  expect(original.issues[0].issue.description).toBe('Replace the filter.')
  const existing = await (await request.get('/api/work-orders/' + target.id, { headers })).json()
  expect(existing.issues.map((entry: { issue: { title: string } }) => entry.issue.title)).toEqual(['Inspect brakes'])

  await page.getByRole('button', { name: 'Mark service performed' }).click()
  await page.getByRole('button', { name: 'Record completion', exact: true }).click()
  await expect(page.getByLabel('Change engine oil', { exact: true })).toBeVisible()
  const maintenance = await (await request.get(`/api/assets/${truck.id}/maintenance`, { headers })).json()
  expect(maintenance.schedules[0].cycle).toBe(2)
  expect(maintenance.schedules[0].tasks.every((t: { issueId: string | null }) => t.issueId === null)).toBe(true)
  expect(maintenance.records).toHaveLength(1)
  const expected = new Date(maintenance.records[0].performedDate)
  expected.setUTCDate(expected.getUTCDate() + 30)
  expect(maintenance.schedules[0].nextDueDate).toBe(expected.toISOString())
  await page.getByLabel('Change engine oil', { exact: true }).check()
  await page.getByLabel('Destination work order').selectOption('new')
  await page.getByRole('button', { name: 'Create work order', exact: true }).click()
  await expect(orderLink).toBeVisible()
  const nextHref = (await orderLink.getAttribute('href'))!
  expect(nextHref).not.toBe(href)
  const nextOrder = await (await request.get('/api/work-orders/' + nextHref.split('/').pop(), { headers })).json()
  expect(nextOrder.issues[0].issue).toMatchObject({ title: 'Change engine oil', description: 'Replace the filter and inspect the seal.' })
  expect(nextOrder.issues[0].issue.id).not.toBe(original.issues[0].issue.id)
})

test('applies a maintenance occurrence atomically and rejects stale selections and wrong destinations', async ({ request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const asset = await createAsset(request, token)
  const other = await createAsset(request, token)
  const base = `/api/assets/${asset.id}/maintenance`
  const created = await request.post(base, { headers, data: { title: 'Service', type: 'ONE_TIME', nextDueDate: '2026-12-10' } })
  expect(created.status()).toBe(201)
  const [schedule] = (await (await request.get(base, { headers })).json()).schedules
  expect(schedule.tasks).toHaveLength(1)
  expect(schedule.tasks[0].title).toBe('Service')
  const url = `/api/maintenance/${schedule.id}/template`
  const input = { version: schedule.updatedAt, cycle: schedule.cycle, taskIds: [schedule.tasks[0].id], workOrderId: null }
  const apply = (extra: object) => request.post(url, { headers, data: { ...input, ...extra } })
  const wrong = await (await request.post('/api/work-orders', { headers, data: { assetId: other.id, title: 'Other asset' } })).json()
  expect((await apply({ workOrderId: wrong.id })).status()).toBe(409)
  const closed = await (await request.post('/api/work-orders', { headers, data: { assetId: asset.id } })).json()
  expect((await request.patch('/api/work-orders/' + closed.id, { headers, data: { status: 'COMPLETED' } })).ok()).toBeTruthy()
  expect((await apply({ workOrderId: closed.id })).status()).toBe(409)
  expect((await apply({ taskIds: ['missing'] })).status()).toBe(409)
  const race = await Promise.all([apply({}), apply({})])
  expect(race.map(r => r.status()).sort()).toEqual([200, 409])
  const issues = await (await request.get(`/api/assets/${asset.id}/issues`, { headers })).json()
  expect(issues).toHaveLength(1)
  expect(await (await request.get('/api/work-orders?assetId=' + asset.id, { headers })).json()).toHaveLength(2)
  const complete = () => request.post(`/api/maintenance/${schedule.id}/complete`, { headers, data: { cycle: schedule.cycle } })
  expect((await complete()).ok()).toBeTruthy()
  expect((await complete()).status()).toBe(409)
  expect((await apply({})).status()).toBe(409)
  expect((await (await request.get(base, { headers })).json()).schedules[0].isActive).toBe(false)
})

test('edits work order status inline across fleet and asset tables and protects newer changes', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const truck = await createAsset(request, token)
  const report = await request.post(`/api/assets/${truck.id}/issues`, { headers, data: { title: 'Inspect brake lines' } })
  expect(report.status()).toBe(201)
  const issue = await report.json()
  const title = 'Tire and Brakes'
  const created = await request.post('/api/work-orders', { headers, data: { assetId: truck.id, title, issueIds: [issue.id] } })
  expect(created.status()).toBe(201)
  const { id } = await created.json()
  const api = '/api/work-orders/' + id

  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/work-orders')
  const filter = page.getByRole('combobox', { name: 'Filter by status', exact: true })
  const status = page.getByRole('combobox', { name: 'Status for ' + title, exact: true })
  await filter.selectOption('SCHEDULED')
  await expect(status).toHaveValue('SCHEDULED')
  await status.selectOption('IN_PROGRESS')
  await expect(status).toHaveCount(0)
  await filter.selectOption('IN_PROGRESS')
  await expect(status).toHaveValue('IN_PROGRESS')
  await page.reload()
  await expect(status).toHaveValue('IN_PROGRESS')

  // Another mechanic changes the order while this table still shows its earlier version.
  expect((await request.patch(api, { headers, data: { status: 'CANCELLED' } })).ok()).toBeTruthy()
  const conflict = page.waitForResponse(res => res.url().endsWith(api) && res.request().method() === 'PATCH')
  await status.selectOption('COMPLETED')
  expect((await conflict).status()).toBe(409)
  await expect(status).toHaveValue('CANCELLED')
  await expect(page.getByText(/This order has changed/)).toBeVisible()

  await page.goto(`/dashboard/assets/${truck.id}?tab=work-orders`)
  await filter.selectOption('CANCELLED')
  await status.selectOption('COMPLETED')
  await expect(status).toHaveCount(0)
  await filter.selectOption('COMPLETED')
  await expect(status).toHaveValue('COMPLETED')
  await page.getByRole('link', { name: title, exact: true }).click()
  await expect(page.getByLabel('Work order status', { exact: true })).toHaveValue('COMPLETED')
  const detail = await (await request.get(api, { headers })).json()
  expect(detail.completedAt).toBeTruthy()
  expect(detail.issues[0].issue.status).toBe('RESOLVED')
})

test('corrects issue report details and moves a saved work order with its draft intact', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const original = await createAsset(request, token)
  const destination = await request.post('/api/assets', { headers, data: { name: 'Service truck', type: 'VEHICLE' } })
  expect(destination.status()).toBe(201)
  const truck = await destination.json()
  const reported = await request.post(`/api/assets/${original.id}/issues`, { headers, data: { title: 'Inspect hood latch' } })
  const issue = await reported.json()
  const created = await request.post('/api/work-orders', { headers, data: { assetId: original.id, title: 'Shop intake', issueIds: [issue.id] } })
  expect(created.status()).toBe(201)
  const order = await created.json()
  const url = '/api/work-orders/' + order.id
  expect((await request.patch(url, { headers, data: { assetId: truck.id } })).status()).toBe(409)

  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/work-orders/' + order.id)
  await page.getByRole('button', { name: issue.title, exact: true }).click()
  await page.getByLabel('Reported by', { exact: true }).selectOption('')
  await page.getByLabel('Guest reporter name').fill('Field crew')
  await page.getByLabel('Reported date').fill('2026-10-21T09:45')
  await page.getByLabel('Meter reading', { exact: true }).fill('0')
  await page.getByLabel('Meter unit').selectOption('MILES')
  await page.getByRole('button', { name: 'Save issue' }).click()
  await expect(page.getByLabel('Reported date')).toHaveCount(0)
  const detail = await (await request.get(url, { headers })).json()
  const corrected = detail.issues[0].issue
  expect(corrected).toMatchObject({ reporterName: 'Field crew', reportedById: null, meterReading: { value: 0, readingType: 'MILES' } })
  const timestamp = await page.evaluate(() => new Date('2026-10-21T09:45').toISOString())
  expect(corrected.createdAt).toBe(timestamp)
  const issueUrl = '/api/assets/issues/' + issue.id
  const amend = await request.patch(issueUrl, { headers, data: { expectedUpdatedAt: corrected.updatedAt,
    reportedById: fixture.user.id, meterReading: { readingType: 'HOURS', value: 15 } } })
  expect(amend.ok()).toBeTruthy()
  expect(await amend.json()).toMatchObject({ reportedById: fixture.user.id, reporterName: null, meterReading: { value: 15 } })
  expect((await request.patch(issueUrl, { headers, data: { expectedUpdatedAt: corrected.updatedAt, meterReading: { readingType: 'HOURS', value: 20 } } })).status()).toBe(409)

  await page.getByRole('button', { name: 'Edit work order' }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Title (optional)').fill('Truck intake')
  await dialog.getByLabel('Asset *', { exact: true }).selectOption(truck.id)
  await expect(dialog.getByRole('button', { name: 'Save changes' })).toBeDisabled()
  await dialog.getByRole('checkbox', { name: /Inspect hood latch/ }).check()
  const popup = page.waitForEvent('popup')
  await dialog.getByRole('button', { name: 'Open in new tab' }).click()
  const tab = await popup
  await expect(tab.getByLabel('Title (optional)')).toHaveValue('Truck intake')
  await tab.reload()
  await expect(tab.getByLabel('Asset *', { exact: true })).toHaveValue(truck.id)
  await expect(tab.getByRole('checkbox', { name: /Inspect hood latch/ })).toBeChecked()
  await tab.getByRole('button', { name: 'Save changes' }).click()
  await expect(tab.getByRole('heading', { name: 'Truck intake' })).toBeVisible()
  const moved = await (await request.get(url, { headers })).json()
  expect(moved).toMatchObject({ asset: { id: truck.id }, issues: [] })
  const preserved = await (await request.get(issueUrl, { headers })).json()
  expect(preserved).toMatchObject({ asset: { id: original.id }, meterReading: { value: 15 }, workOrders: [] })
})

test('searches and sorts fleet tables and saves inline service and inspection edits', async ({ page, request }) => {
  const token = await loginToken(request)
  const headers = { Authorization: `Bearer ${token}` }
  const asset = await createAsset(request, token)
  const base = '/api/assets/' + asset.id
  for (const [title, cost] of [['Filter replacement', 200], ['Filter inspection', 15]] as const) {
    expect((await request.post(base + '/maintenance/records', { headers, data: { title, cost } })).status()).toBe(201)
  }
  expect((await request.post(base + '/inspections', { headers, data: { inspectionDate: '2026-10-21', inspectionType: 'DOT', passed: true, certificateNumber: 'DOT-184' } })).status()).toBe(201)
  expect((await request.post(base + '/requests', { headers, data: { purpose: 'North yard delivery' } })).status()).toBe(201)
  await login(page, fixture.user.email, fixture.user.password)
  await page.goto('/dashboard/assets/' + asset.id + '?tab=maintenance')
  await page.getByRole('button', { name: 'Sort by Cost', exact: true }).click()
  const services = page.getByRole('table').filter({ has: page.getByRole('button', { name: 'Sort by Title / Type' }) })
  await expect(services.getByRole('row').nth(1)).toContainText('Filter inspection')
  await page.getByRole('searchbox', { name: 'Search service history' }).fill('replacement')
  await expect(services.getByRole('row')).toHaveCount(2)
  await services.getByRole('button', { name: 'Edit service title Filter replacement' }).click()
  await services.getByLabel('Service title').fill('Fuel filter replacement')
  await services.getByRole('button', { name: 'Save', exact: true }).click()
  await expect(services.getByRole('button', { name: 'Edit service title Fuel filter replacement' })).toBeVisible()
  await page.getByRole('searchbox', { name: 'Search inspections' }).fill('DOT-184')
  await page.getByRole('combobox', { name: /Inspection result/ }).selectOption('false')
  await expect.poll(async () => (await (await request.get(base + '/inspections', { headers })).json())[0].passed).toBe(false)
  await page.goto('/dashboard/assets/requests')
  await page.getByRole('searchbox', { name: 'Search asset requests' }).fill('north yard')
  await page.getByRole('button', { name: 'Sort by Requester' }).click()
  await expect(page.getByRole('row').filter({ hasText: 'North yard delivery' })).toBeVisible()
  await page.getByRole('searchbox', { name: 'Search asset requests' }).fill('no such purpose')
  await expect(page.getByText('No requests found')).toBeVisible()
})

test('enforces company scope and stale-write checks on fleet corrections', async ({ request }) => {
  const headers = { Authorization: 'Bearer ' + await loginToken(request) }
  const asset = await createAsset(request, headers.Authorization.slice(7))
  const base = '/api/assets/' + asset.id
  const create = async (path: string, data: object) => {
    const response = await request.post(path, { headers, data })
    expect(response.status()).toBe(201)
    return response.json()
  }
  const patch = (path: string, data: object) => request.patch(path, { headers, data })
  const truck = await create('/api/assets', { name: 'Shop truck', type: 'VEHICLE' })
  const issue = await create(base + '/issues', { title: 'Latch loose' })
  const order = await create('/api/work-orders', { assetId: asset.id, issueIds: [issue.id] })
  const orderUrl = '/api/work-orders/' + order.id
  const issueUrl = '/api/assets/issues/' + issue.id
  const outsider = await createContractComplianceFixture()
  try {
    const foreignHeaders = { Authorization: 'Bearer ' + (await (await request.post('/api/auth/login', {
      data: { email: outsider.user.email, password: outsider.user.password }
    })).json()).token }
    const foreignAsset = await (await request.post('/api/assets', { headers: foreignHeaders, data: { name: 'Other company truck', type: 'VEHICLE' } })).json()
    expect((await patch(orderUrl, { assetId: foreignAsset.id, unlinkIds: [issue.id] })).status()).toBe(404)
    expect((await patch(issueUrl, { reportedById: outsider.user.id })).status()).toBe(400)
    expect((await patch(issueUrl, { meterReading: { readingType: 'HOURS', value: -1 } })).status()).toBe(400)
    const reportedAt = '2026-09-01T13:02:00.000Z'
    const amended = await patch(issueUrl, { reportedAt, reportedById: null, reporterName: 'Crew lead', meterReading: { readingType: 'MILES', value: 0 } })
    expect(amended.ok()).toBeTruthy()
    const first = await amended.json()
    expect(first).toMatchObject({ createdAt: reportedAt, reporterName: 'Crew lead', reportedById: null, meterReading: { readingType: 'MILES', value: 0, recordedAt: reportedAt } })
    const second = await patch(issueUrl, { expectedUpdatedAt: first.updatedAt, reportedById: fixture.user.id, meterReading: { readingType: 'HOURS', value: 24 } })
    expect(await second.json()).toMatchObject({ reporterName: null, meterReading: { id: first.meterReading.id, value: 24 } })
    expect((await patch(issueUrl, { expectedUpdatedAt: first.updatedAt, meterReading: { readingType: 'HOURS', value: 25 } })).status()).toBe(409)
    expect((await patch(orderUrl, { assetId: truck.id })).status()).toBe(409)
    const newer = await patch(orderUrl, { title: 'Revised intake' })
    expect(newer.ok()).toBeTruthy()
    expect((await patch(orderUrl, { assetId: truck.id, unlinkIds: [issue.id], expectedUpdatedAt: order.updatedAt })).status()).toBe(409)
    expect((await (await request.get(orderUrl, { headers })).json()).issues).toHaveLength(1)
    expect((await patch(orderUrl, { assetId: truck.id, unlinkIds: [issue.id], expectedUpdatedAt: (await newer.json()).updatedAt })).ok()).toBeTruthy()
    expect(await (await request.get(orderUrl, { headers })).json()).toMatchObject({ asset: { id: truck.id }, issues: [] })
    expect(await (await request.get(issueUrl, { headers })).json()).toMatchObject({ asset: { id: asset.id }, workOrders: [], meterReading: { value: 24 } })

    const record = await create(base + '/maintenance/records', { title: 'Oil service' })
    const serviceEdit = { id: record.id, previous: 'Oil service', title: 'Engine oil service' }
    expect((await patch('/api/assets/' + truck.id + '/maintenance/records', serviceEdit)).status()).toBe(409)
    expect((await patch(base + '/maintenance/records', serviceEdit)).ok()).toBeTruthy()
    expect((await patch(base + '/maintenance/records', serviceEdit)).status()).toBe(409)
    expect((await (await request.get(base + '/maintenance?history=all', { headers })).json()).records[0].title).toBe(serviceEdit.title)
    expect((await patch(base + '/maintenance/records', { id: record.id, previous: null, cost: 0 })).ok()).toBeTruthy()
    expect((await patch(base + '/maintenance/records', { id: record.id, previous: null, cost: 30 })).status()).toBe(409)
    const inspection = await create(base + '/inspections', { inspectionDate: '2026-09-15', passed: true, inspectionType: 'DOT' })
    expect((await patch(base + '/inspections', { id: inspection.id, inspectorName: 'Shop lead', previous: null })).ok()).toBeTruthy()
    const resultEdit = { id: inspection.id, passed: false, previous: true }
    expect((await patch(base + '/inspections', resultEdit)).ok()).toBeTruthy()
    expect((await patch(base + '/inspections', resultEdit)).status()).toBe(409)
    const assetRequest = await create(base + '/requests', { purpose: 'North yard delivery' })
    expect((await (await request.get('/api/asset-requests', { headers })).json()).items.map((r: {id: string}) => r.id)).toContain(assetRequest.id)
    const otherRequest = await create(base + '/requests', { purpose: 'North yard collection' })
    const query = { q: 'NORTH yard', sort: 'Purpose', assetId: asset.id }
    const list = async (direction: string) => (await request.get('/api/asset-requests', { headers, params: { ...query, direction } })).json()
    expect(await list('asc')).toMatchObject({ total: 2, items: [{ id: otherRequest.id }, { id: assetRequest.id }] })
    expect(await list('desc')).toMatchObject({ total: 2, items: [{ id: assetRequest.id }, { id: otherRequest.id }] })
    expect((await (await request.get('/api/asset-requests', { headers: foreignHeaders })).json()).items).toEqual([])
  } finally {
    await deleteFixtureCompany(outsider.companyId)
  }
})
