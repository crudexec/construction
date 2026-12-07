# BuildFlo for iPhone and iPad

A native SwiftUI app for assets, projects and vendors using BuildFlo's existing company-scoped API. iOS/iPadOS 17 or later, Xcode 15.2 or later. No third-party runtime packages. Work order descriptions use a local WebKit editor for the shared rich-text format.

## Open and run

1. Open `apps/ios/BuildFlo.xcodeproj` in Xcode.
2. Choose the **BuildFlo** scheme and an iPhone or iPad simulator, then press **Run**.
3. Sign in with an existing BuildFlo account, or choose **Explore demo** in a Debug build.

The API defaults to `https://buildfloapp.com`. Signing in uses the real service: actions after sign-in update your company's records. Demo mode uses labeled in-memory sample records, never makes network requests, and resets when you leave/relaunch. Demo access is excluded from Release builds.

For a physical device, choose your Apple development team under Signing & Capabilities and select the device. A distributable IPA/TestFlight release still requires your Apple signing team, provisioning, and App Store setup; none are embedded here.

## Included

- Sign-in, Keychain-backed sessions, sign-out and expired-session recovery.
- Server-side asset search, paging (25 rows), sorting, multi-status filters, company types and categories; retired assets hidden by default.
- Native iPhone navigation and iPad split view; system dark mode, Dynamic Type, SF Symbols, and standard controls.
- Asset details: location, assignment, identity, purchase, notes and latest service records.
- Basic asset create/edit, company-defined types and statuses, and confirmed deletion for admins.
- Asset issues: list, report with required hours/miles, read/add comments and update status using existing server permissions/routing.
- Asset requests: fleet and per-asset search, sorting, status filters and admin actions.
- Meter reading history and new readings.
- Projects: searchable directory, overview and editing, tasks and assignments, comments/replies, and milestones (details below).
- Photos and documents: system photo/file pickers, multiple uploads, 10 MB/file, up to 10 files per selection, failed-file retry, iPad file dropping, Quick Look preview, and confirmed deletion. Photos selected from the library are encoded as JPEG. Preview files are held temporarily and removed when leaving the attachment screen.

## Fleet

Open **Fleet → Asset review** to compare equipment hours, purchase price and license plates. Tap a heading to sort, use Columns to change visibility and width, or select rows and tap Edit to apply a bulk change. Column settings are saved per account on the device.

**Fleet → Issues** supports asset, reporter, status, urgency, reported-date and meter filters. Select issues from one asset to create a work order or add them to an active order. Status and urgency can be changed in the table.

**Fleet → Work orders** and **Asset details → Work orders** open the same repair workflow. Choose the asset first, select open issues, add optional notes and schedule dates, and save. Open an existing order to edit its details or expand an issue to edit it, manage parts and comments, move it, or remove its link. Mechanics can create and attach new issues while the order is underway. Issue and order files also appear under the asset’s Photos & documents.

In **Fleet → Asset requests**, search by asset, requester, purpose or project. Admins can approve, reject or record a return. **Asset details → Service history** and **Inspections** support search, sorting and edits to individual fields. Imported service records show their source author and linked order.

In an existing work order, tap **Edit** to change its asset. Review the listed links before moving the order. Choose **Open in editor tab** to switch between the order and other areas of the app with your edits in place. Choose **Save draft and close** to keep the edit on the device, then reopen **Edit** on that order to resume. Expanding an issue also lets you correct the reporter, reported date and hours or miles.

Open **Asset details → Maintenance schedules** to create a recurring or one-time schedule, edit independent service items, and send selected items to a new or existing order. Record service completion to advance the recurring cycle.

The fleet screens use the work order, issue checklist, asset bulk edit, attachment aggregation and maintenance template APIs from the corresponding web/backend changes. Run both versions together for local verification. For example, use the Debug launch arguments `--api-url http://127.0.0.1:3101` when the local fleet backend runs on port 3101.

## Vendors

The Vendors tab includes directory search and activity/type/trade filters; vendor profiles; create/edit/remove; contact create/edit/remove with primary/billing flags; and comments, replies and admin-only visibility. Profiles also show existing service tags, project assignments and reviews. The API decides whether removal deletes a vendor or makes a linked vendor inactive; the app reports that result. Basic edits preserve contract dates and service tags.

The existing vendor directory API returns an array, so vendor search/filtering happens locally after loading. Asset pagination remains server-side. Contracts, procurement, vendor files, review authoring, service-tag administration and portal management open through the vendor web page rather than being duplicated in this release.

## Scope of this first release

Advanced financial/custom-field editing, asset assignment to projects/people, imports, QR scanning, Assist, feedback and platform administration remain in the web app. This app does not offer offline writes, push notifications or background sync. Server checks remain authoritative; UI affordances do not replace authorization.

## Architecture

- `Models/Models.swift`: Codable API contracts; optional detail relations also support lightweight list responses.
- `Networking/APIClient.swift`: URLSession, bearer authentication, server errors, paginated queries, same-origin attachment preview, multipart uploads. Tokens never go in URLs.
- `Networking/Session.swift`: Keychain storage with WhenUnlockedThisDeviceOnly protection; company/session reset.
- `Networking/DemoTransport.swift`: Debug-only, isolated in-memory sample API.
- `Views/AssetBrowser.swift`: cancellable/debounced queries and native filtering.
- Detail/activity/editor/attachment views: focused forms and async loading/error states.

The native app lives under `apps/ios`. Apply the matching backend schema and server changes when rolling out fleet features.

## Verification

Run unit and demo UI tests:

```sh
xcodebuild -project apps/ios/BuildFlo.xcodeproj -scheme BuildFlo \
  -destination 'platform=iOS Simulator,name=iPhone 15' \
  -parallel-testing-enabled NO test
```

The API integration test is skipped in a normal run. `scripts/api-smoke.cjs` creates a disposable local company/user, runs `testLocalAPIRoundTrip` in the iOS simulator against localhost:3012, and cleans up. Both database and API are restricted to loopback. It must be pointed at a disposable local database that the local Next.js server also uses. The existing migration history isn't a full empty-database baseline: initialize a fresh test DB from `prisma/schema.prisma` using `prisma db push` **only on that disposable local database**, not on a deployed server.

```sh
# First start the web app on port 3012 against the disposable database.
ASSET_SETTINGS_TEST_DATABASE_URL=postgresql://postgres@127.0.0.1:55439/buildflo_ai_test \
BUILDFLO_SIMULATOR_ID=<your-booted-simulator-UDID> \
node apps/ios/scripts/api-smoke.cjs
```

The integration fixture credentials are synthetic and created/deleted by the script; they are not application credentials. Do not run the seeder against production. Network tests cover bearer headers, pagination, expired sessions, validation messages, file-origin protection, multipart upload/size limits and demo isolation. Use a dedicated simulator when another project is running UI automation; competing apps can steal focus. UI tests exercise asset reporting, requests and filter/create flows, plus vendor creation, contacts and comments. The local API integration also checks vendor CRUD, contract-date preservation, contacts/comments and a credential-free validation request to the production sign-in endpoint.

Debug launch arguments (Edit Scheme → Run → Arguments):

- `--demo`: enter the isolated sample workspace.
- `--demo --demo-vendors`: open the Vendors tab with sample records.
- `--demo --demo-vendors --demo-vendor-detail`: open the sample electrical vendor.
- `--demo --demo-detail`: open the sample excavator, useful for iPad previews.
- `--api-url http://127.0.0.1:3012`: use the local server from a simulator. Only loopback HTTP or HTTPS is accepted; Release ignores this argument.

## Toolchain note

This Intel development Mac has Xcode 15.2 and iOS 17.2 simulators. Its Apple asset-catalog simulator helper fails signature validation. Debug simulator builds therefore exclude the icon catalog and use bundled PNG fallback icons. Device and Release builds retain the regular 1024px icon catalog. No Apple tools or system security settings were modified. The icon is an original geometric asset-cube mark generated by `scripts/generate_icon.swift`; SF Symbols are supplied by iOS.

The Xcode project is committed: no generator is needed to open it. Optional regeneration uses `scripts/generate_project.rb` with Ruby `xcodeproj` 1.24.0 and CFPropertyList 3.0.6. The project uses native SDK UI; adopting newer iOS-specific visual APIs requires a newer Xcode SDK rather than recreating them with custom controls.

## Continuing with another agent

Start with this README, PRODUCT.md, DESIGN.md and `.impeccable/assets-brief.md`. Preserve company isolation and the existing API contracts. Add an endpoint only after checking its current implementation in `src/app/api`. Keep pagination on the server. Keep demo behavior behind DEBUG and never add production credentials. Changes are on `feature/native-ios-assets`; push/merge only when requested.

Apple references: [NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview), [native search](https://developer.apple.com/documentation/swiftui/adding-a-search-interface-to-your-app), [PhotosPicker](https://developer.apple.com/documentation/photosui/photospicker).

## Production sign-in and device installation

The deployed API is **buildfloapp.com** (no “w”). The original native build mistakenly used buildflowapp.com, which returned a Vercel 404. The corrected origin also selects its own Keychain account, so credentials/tokens are not migrated between hosts. Sign-in displays the destination host; JSON server errors are preserved, and a non-JSON 404 names the unavailable host. No customer credentials are used in tests.

On this development Mac, the asset-catalog helper also failed during the physical-device build. For a local development install only, pass `EXCLUDED_SOURCE_FILE_NAMES=Assets.xcassets ASSETCATALOG_COMPILER_APPICON_NAME=` to xcodebuild to use the existing PNG icons. Pass your `DEVELOPMENT_TEAM` and `-allowProvisioningUpdates` for signing. The source project's normal device/Release configuration still uses the catalog. Installation with `xcrun devicectl device install app` requires the connected iPad to be unlocked.


## Project Management

The Projects tab uses the existing company-scoped `/api/project` endpoints (singular). It includes a searchable directory with status filters, project creation/editing, client/location/schedule/budget fields, overview task counts, team and recent activity. Each project opens native Tasks and Milestones screens.

Tasks support creation, editing, assignment to active company users, milestone assignment, priority/due dates, completion/reopening, confirmed deletion, and comments/replies. Milestones support creation, editing and status/target-date changes; existing checklist items are readable. Budget totals are readable and the project budget can be edited. Detailed budget administration, documents, project team administration, checklist editing and advanced scheduling open on the project's web page.

The current project API returns the full directory; search and status filtering are local, not server pagination. Task edits preserve `categoryId`, `assigneeId`, `milestoneId` and unchanged `completedAt` because the deployed PATCH API otherwise clears omitted fields. That API cannot clear an existing task due date, so native editing permits adding/changing dates but does not offer removal for an existing date. Project and milestone dates can be cleared normally. No backend or migration changes are required for this module.

`Project.swift` defines the DTOs and drafts. `ProjectBrowser`, `ProjectEditors` and `ProjectWorkViews` contain the native screens. `DemoProjects` is DEBUG-only and network-free. Launch with `--demo --demo-projects` for the project directory or add `--demo-project-detail` for the Riverside overview. See `.impeccable/projects-brief.md` for the scope and design contract.

## Project Gantt chart

Open a project → **Gantt chart**. The native view combines project dates, imported schedule activities, task due dates and milestone targets. Planned schedule spans appear as bars with reported progress; tasks are due-date circles because the Task model has no planned start date. Milestones are diamonds. No durations are inferred from task creation timestamps. Missing or invalid date ranges remain in Unscheduled and can be opened for editing through the existing screens.

Weeks/Months/Year scales use bounded 42/126/366-day windows. Swipe dates horizontally while work names remain fixed, move between periods, or jump to Today/First scheduled date. Open-only filtering hides completed/cancelled items. Tapping work opens details, task navigation or the existing project/milestone editor. At accessibility text sizes, full-width work labels and compact plots replace the narrow table. Imported schedules are read from `/api/project/:id/schedule`; schedule import/editing and dependencies remain on the web. A schedule failure leaves a visible retry notice while tasks and milestones remain available.

`ProjectTimeline.swift` contains the UTC Gregorian calendar-day math and schedule DTOs; `ProjectGanttView.swift` contains the UI. Debug preview: `--demo --demo-projects --demo-project-detail --demo-gantt`. No new runtime dependency, backend change or migration is required.
