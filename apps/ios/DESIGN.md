---
name: BuildFlo for iOS
description: Native asset, project and vendor work for iPhone and iPad.
colors:
  app-icon-blue: "rgb(14.5% 38.8% 92.2%)"
  app-icon-mark: "#ffffff"
typography:
  display:
    fontFamily: "San Francisco"
    fontWeight: 700
  title:
    fontFamily: "San Francisco"
    fontWeight: 700
  headline:
    fontFamily: "San Francisco"
    fontWeight: 600
  body:
    fontFamily: "San Francisco"
  subheadline:
    fontFamily: "San Francisco"
  footnote:
    fontFamily: "San Francisco"
  caption:
    fontFamily: "San Francisco"
  status:
    fontFamily: "San Francisco"
    fontWeight: 500
  identifier:
    fontFamily: "San Francisco"
    fontWeight: 600
  detail-identifier:
    fontFamily: "San Francisco Mono"
    fontWeight: 500
spacing:
  row-stack: "6pt"
  notice-stack: "8pt"
  detail-stack: "10pt"
  introductory-stack: "12pt"
  row-columns: "14pt"
components:
  asset-row:
    padding: "6pt 0pt"
  asset-symbol-column:
    width: "32pt"
  asset-title:
    typography: "{typography.headline}"
  status-label:
    typography: "{typography.status}"
  detail-identifier:
    typography: "{typography.detail-identifier}"
  app-icon:
    backgroundColor: "{colors.app-icon-blue}"
---

# Design System: BuildFlo for iOS

## Overview

**Creative North Star: "Modern native asset work"**

BuildFlo for iOS follows the user-pinned direction “modern design, native ui.” Native SwiftUI supplies the structure and interaction; BuildFlo’s blue identity appears through the system blue tint and an original blue asset-cube app icon. This is a code-led extension of the existing identity, with no concept seed or approved visual comp.

Equipment identifiers, readable names and status words carry the asset hierarchy. Vendor rows lead with the company name, followed by contact, trade and activity. Project rows lead with the project name, then location, status, task completion and due date. The project timeline keeps work names and calendar dates readable beside planned spans and distinct due-date markers. Grouped surfaces, restrained metadata and focused sheets keep the directories familiar on iPhone and iPad. The system described here belongs only to apps/ios; the web design system remains separate.

**Key Characteristics:**
- Native Assets, Projects and Vendors tabs, grouped lists and focused forms.
- System text styles, semantic colors and SF Symbols.
- Equipment identifier above the asset name; project and company names lead their directory rows.
- Adaptive iPhone hierarchy and iPad list/detail split.

This is an implementation record derived from `BuildFlo/BuildFloApp.swift`, `BuildFlo/Views`, `BuildFlo/Models` and `scripts/generate_icon.swift`, with product constraints from `PRODUCT.md`, `.impeccable/assets-brief.md`, `.impeccable/projects-brief.md`, `.impeccable/vendors-brief.md` and `.impeccable/gantt-brief.md`. The Projects, Vendors and Gantt extensions preserve the established visual system and add no tokens or visual identity. Verification scope and completed evidence belong in `VERIFICATION.md`; this implementation record does not establish a completed functional or visual review.

## Colors

Blue identifies interaction; adaptive neutral text and surfaces do most of the work. The frontmatter records only the fixed colors actually authored in the icon generator. Native semantic colors are intentionally recorded by API name below rather than flattened into a light-mode hex approximation.

### Primary

- **BuildFlo interaction blue:** `.tint(.blue)` at the app root. Asset, project and vendor symbols use `.foregroundStyle(.tint)`; system controls inherit the tint.
- **App-icon blue:** `colors.app-icon-blue` is the original cube icon’s background, not a replacement for native tint.

### Neutral

- **Primary content:** `.primary` for readable status words and attachment filenames; ordinary native text uses the default foreground.
- **Secondary information:** `.secondary` for identifiers, locations, dates, detail values and supporting instructions.
- **Grouped canvas:** `Color(uiColor: .systemGroupedBackground)` explicitly surrounds the centered sign-in form. `Form` and inset-grouped `List` provide their own adaptive surfaces and separators.
- **Icon linework:** `colors.app-icon-mark` appears only in the original app-icon drawing.

### Semantic status

`StatusLabel` uses `.green` for AVAILABLE, APPROVED, RESOLVED, RETURNED, COMPLETED and ACTIVE; `.blue` for IN_USE and IN_PROGRESS; `.orange` for UNDER_MAINTENANCE and PENDING; `.red` for LOST_DAMAGED, OPEN, URGENT and OVERDUE; `.secondary` for other statuses. AVAILABLE uses `checkmark.circle.fill`; all other statuses use `circle.fill`. The displayed title may come from a company-defined status name. Vendor activity uses a native caption label with `checkmark.circle` for Active and `pause.circle` for Inactive, without a custom status color. Error notices use `.red` alongside a warning symbol and explanatory text. Destructive buttons use the native `.destructive` role.

The Gantt chart uses system `.blue` for ordinary spans and markers, `.green` for completed entries, and `.red` for critical schedule activities or overdue entries; completed state takes precedence. Planned bars have a faint tint fill, a solid progress overlay and a visible tinted outline. Today is an orange dashed line. Kind, status and dates also appear as text, and the detail sheet explicitly labels critical activity. These are local chart encodings, not new palette tokens.

**The Readable Status Rule.** Status words stay in `.primary`; only the status icon receives its semantic color. The words carry meaning independently of color.

## Typography

San Francisco carries the interface. SwiftUI owns text sizes, leading and Dynamic Type scaling; no fixed font-size scale or line-height override is authored. Frontmatter weights describe explicit variants, not replacements for system text styles.

- **Display:** `.largeTitle.bold()` for the sign-in wordmark. The top-level Assets, Projects and Vendors navigation titles use system large-title behavior.
- **Title:** `.title2.bold()` for asset, project, vendor and issue detail titles; the two-line sign-in statement “Your team. Ready for the next job.” uses `.title2.weight(.semibold)`. The supporting line “Manage assets, projects and vendors wherever work takes you.” uses default text with `.secondary` foreground.
- **Headline:** `.headline` for asset names, project and task names, milestone titles, vendor company names, contact names, issues and activity headings.
- **Body:** default system text for form fields, detail labels, notes and comments.
- **Subheadline:** `.subheadline` for location/detail context and notices; `.subheadline.weight(.semibold)` for directory counts and task-comment authors.
- **Footnote:** `.footnote` for attachment and request guidance.
- **Caption:** `.caption` for metadata; `.caption.weight(.semibold)` for list identifiers and `.caption.weight(.medium)` for status.
- **Detail identifier:** `.subheadline.monospaced().weight(.medium)` keeps equipment IDs legible and selectable.

Asset, project and task names and vendor company names use vertical expansion with `fixedSize(horizontal: false, vertical: true)`. Location in the asset row and attachment filenames have two-line limits. Long notes use multiline native fields; vendor and task comment composers use `TextEditor`. The Gantt chart uses semibold subheadline work names with a two-line limit and caption2 status/date metadata at standard text sizes. At accessibility sizes it switches to full-width, vertically expanding headline names with caption status and full date summaries. These are actual layout constraints, not a claim that every content size has been verified.

## Layout

`WorkspaceView` uses a shared native `TabView` for Assets (`shippingbox`), Projects (`building.2.crop.circle`) and Vendors (`building.2`). Each tab owns its browser navigation and selection. Each browser uses a `.balanced` `NavigationSplitView`. On an iPhone’s compact width, native navigation presents the selected directory and pushes into detail. On a sufficiently wide iPad, the sidebar and detail remain together; system adaptation controls collapse rather than a custom pixel breakpoint. The requested sidebar widths are minimum 310 pt, ideal 390 pt and maximum 480 pt. The detail column contains a `NavigationStack`.

All three browsers use `.insetGrouped`, a large directory title and search in `.navigationBarDrawer(displayMode: .always)`. Search, Account, Filters and Add occupy native navigation affordances. Other detail and task screens use inline titles. Sign-in content is centered with a maximum width of 650 pt, leaving the surrounding grouped background visible on larger screens.

Asset, project and vendor rows place their decorative symbol in a 32 pt column, with a 14 pt gap to the text stack and 4 pt top padding. Their text stack and vertical padding use the row spacing token. Error notices use the notice spacing token. Asset and vendor detail headers use the detail spacing token and 10 pt vertical padding. The project overview header uses the same stack spacing with local 6 pt vertical padding. The sign-in introduction uses the introductory spacing token and 20 pt vertical padding. Attachment rows also use 12 pt column spacing and a local 5 pt metadata gap. Native list insets, section spacing and control geometry stay system-owned.

Sign-in, retry, load-more and task-comment Reply buttons explicitly request a minimum height of 44 pt. Toolbar controls, form fields and other system controls retain native hit areas. Safe areas and keyboard behavior remain native; no custom safe-area bypass is used.

The Gantt screen uses one vertical scroll container for aligned work labels and chart rows. At standard text sizes, the label column stays fixed while the date plot scrolls horizontally; its width is 146 pt in compact size class and 220 pt in regular size class. Rows use a body-relative scaled 88 pt base height and a 44 pt date-header height. At accessibility text sizes, each item becomes a full-width text button above its own compact plot of the selected period. Native scale and period controls remain above the scrolling content. These are local timeline dimensions, not reusable layout tokens.

## Elevation & Depth

There are no authored shadow tokens, blur recipes, custom materials or elevation tiers. Native grouped surfaces and separators organize content. System navigation, sheets, menus, alerts and Quick Look supply their own depth and transitions. There are no authored motion durations or custom animation curves to export; platform presentation behavior remains authoritative.

## Shapes

Forms, lists, fields and sheets use platform-owned corners and borders. No reusable custom radius scale is implemented. The Gantt chart locally uses 5 pt rounded bar corners, circular task-due markers and diamond milestone markers; these distinguish schedule content without changing the shape system. Status is an inline symbol-and-text label rather than a colored pill. The asset icon is a white outlined cube drawn with rounded line joins and caps; the operating system supplies the app-icon mask.

## Components

### Asset row and detail header

The stable sequence is identifier, name, status and location. A tinted SF Symbol describes the asset type: `truck.box`, `wrench.and.screwdriver`, `desktopcomputer` or the fallback `shippingbox`. The list symbol is decorative and hidden from accessibility. Detail places a larger symbol opposite the status, followed by a selectable monospaced identifier and title. `DetailLine` uses native `LabeledContent`, secondary trailing values, selectable text and an em dash for absent values.

### Project directory and overview

Project rows reuse the directory geometry with a decorative tinted `building.2` symbol. The headline project name expands vertically, followed by secondary subheadline location, shared `StatusLabel`, caption task completion when tasks exist and a caption calendar due-date label. Search is labeled “Project, client or location.” A native toolbar menu contains the Status picker; the filled filter symbol and a visible “Showing … projects” caption indicate an active filter. Search and status filtering operate on the loaded directory, with a reset action in the empty state.

Overview is an inset-grouped `List` with an inline title. The header leads with the project title, then status and optional description. Tasks and Milestones are native navigation links; the Tasks link displays completed/total counts. Overdue work uses explicit wording and a warning symbol alongside red. Project details, team, client, budget and recent activity remain ordinary native sections. Calendar dates use the shared date-only formatter. Outside demo mode, a labeled web link exposes the broader project workspace.

### Project tasks, milestones and comments

Task rows use the existing row stack and vertical spacing: headline title, shared status label, optional secondary assignee and caption calendar date. An overdue date adds the word “Overdue” as well as red. The Tasks screen uses a native Show picker, search and Add task toolbar action. Task detail keeps Mark complete/Reopen task, Edit and Add comment explicit; Delete task opens a destructive confirmation describing the effect on comments.

Task comments use semibold subheadline authors, selectable body text and secondary caption dates. Replies have a local 16 pt leading indent. The focused `TextEditor` sheet has a local 140 pt minimum height; reply context is secondary text limited to three lines. Cancel and Post remain native toolbar actions, with empty submissions disabled, “Posting…” while busy and dismissal disabled during saving. These local dimensions do not introduce reusable tokens.

Each milestone occupies a native list section. Its edit button groups headline title, shared status, caption calendar target date and secondary description, with an accessibility hint identifying the edit action. Checklist entries remain read-only subheadline labels with checkmark/circle symbols and an explicit accessibility status value.

Project, task and milestone editors use focused native forms, vertically expanding description fields, pickers and calendar date controls. Optional dates combine a Set-date toggle with a date picker. An existing task due date can be changed but has no removal toggle, matching the current server capability; project and milestone dates remain removable. The project form shows schedule/budget validation as red footnote text. Assignment failures offer retry and retain the existing assignee/milestone choices. Save is disabled for missing required names or while busy; all editors prevent dismissal during saving.

### Project Gantt chart

The project timeline is a native detail screen with an inline “Gantt chart” title. A segmented Weeks/Months/Year picker changes the bounded date scale: respectively 42, 126 and 366 days, with day widths of 28, 12 and 5 pt and tick intervals of 7, 14 and 60 days. Previous/Next moves by one selected period; Today and First scheduled date place the requested day three days into the window. Bounded tick rendering keeps long project histories from becoming an unlimited day-by-day view tree. An options menu offers Open items only and First scheduled date; the filled filter icon signals the active open-only filter.

Work labels show name, kind, status and dates beside the aligned plot. Project bars use project start/end dates; imported schedule bars use planned start/finish dates. Task due dates are circles, and milestone target dates are diamonds. A task has no inferred duration. Dates are treated as Gregorian calendar days with inclusive finish days, so a one-day span occupies one day. Missing, invalid or reversed ranges remain in a separate Unscheduled list. Dated items outside the selected period retain their labels with no in-window mark.

Planned spans are outlined, with solid fill showing reported schedule progress clamped to 0–100%. The fill is calculated over the original full duration before clipping to the visible window, so changing period does not rebase progress. For project bars, completed status fills the span; other statuses do not imply a completion percentage. The text legend explains bars, progress, circle/diamond markers, critical color and the dashed today line. The detail sheet exposes the reported percentage and critical-activity label.

At standard text sizes, plain work-label buttons use semantic foregrounds and provide an accessibility label containing the full name, kind, status and date summary. At accessibility text sizes, full-width text replaces the frozen narrow column and a compact plot sits below each item. Decorative plot elements are hidden from accessibility; the text button remains the route to details. Tapping a label, bar or marker opens a native sheet with Done and the existing task, project-date or milestone workflows. Imported activities expose schedule details and a linked task when available.

Loading uses a named ProgressView. A failed imported schedule is reported separately with retry while available project/task/milestone rows remain usable. Empty dated content uses ContentUnavailableView, and demo data has an explicit sample-data caption. Pull to refresh and native sheets preserve the established interaction grammar. These source-derived behaviors do not establish completed functional or visual verification.

### Vendor row and detail

Vendor rows use the existing asset-row geometry with a decorative tinted `building.2` symbol. Company name is the headline, contact name is secondary subheadline, and trade (or vendor type when no trade is set) is secondary caption. Active/Inactive remains an explicit caption label with its own SF Symbol. Search is labeled “Company, contact or trade”; the focused filter sheet offers Activity, Type and Trade pickers plus Reset filters, Cancel and Apply.

Vendor detail uses a native sectioned `List` and inline title. Its header places activity above the selectable company title, then trade/type and optional location. Contact information uses shared `DetailLine` and wrapping phone, email and website `Link` labels. Team links lead to Contacts and Comments; services, business information, scope, notes, projects and reviews use ordinary native rows and headings. Contract start/end values display as localized calendar dates, preserving the stored day across device time zones. A labeled web link exposes additional vendor tools outside demo mode. Removal uses a destructive button, explanatory footer and confirmation dialog that distinguish deactivation of linked vendors from deletion.

### Vendor contacts and comments

Contacts are sectioned native list content: headline name, secondary position, caption labels for Primary contact and Billing contact, contact links, notes, Edit contact and confirmed Remove contact. The contact sheet uses fields and native primary/billing toggles with Cancel and Save.

Comments use headline authors, selectable body text, secondary caption dates, and explicit lock/pin labels for private or pinned entries. Replies sit beneath the parent with a local 12 pt indent. New comments and replies open a `Form` sheet with a native `TextEditor` in the Message section, a local minimum editor height of 140 pt, and focus on appearance. Replies include a secondary parent preview limited to four lines. Admins see the privacy toggle; Cancel and Post stay in the native toolbar. Empty content disables Post, busy state reads “Posting…”, and saving prevents dismissal. These local measurements describe the implemented composer; they introduce no reusable spacing or sizing tokens.

### Buttons and navigation

Actions are native `Button`, `NavigationLink`, toolbar controls and `Menu`, without a custom button skin. Apply and vendor/project/task/milestone Save explicitly use semibold text; other confirmation controls retain native toolbar styling. Busy or invalid actions disable; saving labels report progress. Destructive actions require native confirmation dialogs. Toolbar icon buttons have explicit labels such as Account, Filters and Add asset. Active filters switch to the filled filter SF Symbol.

### Inputs and focused sheets

Sign-in, asset, project and vendor editing, task and milestone editing, contact editing, filtering and issue/request/reading tasks use `Form` and native fields, toggles, pickers and date pickers. Task sheets contain their own `NavigationStack` with Cancel and a contextual Apply, Save, Submit or Post action. Editor and action-form dismissal is disabled during saving. Email and password use their native keyboard/content types; equipment IDs disable autocorrection, and meter readings use the decimal keyboard. Validation and loading failures appear in the form via `ErrorNotice`; saved state dismisses the sheet.

### Loading, empty and error states

`ProgressView` names the work underway. `ContentUnavailableView` pairs concise explanatory text with an SF Symbol and, where applicable, a recovery action. `ErrorNotice` wraps text vertically and offers a native Try again button when retry is available. Demo indicators are explicit text paired with `testtube.2`.

### Photos and documents

The attachment screen uses system `PhotosPicker`, `fileImporter` and Quick Look. Rows use the native `photo` or `doc.text` symbol and text metadata. Swipe deletion opens confirmation. iPad supports file dropping. Upload state, size guidance and failed-file retry remain visible text; user-selected photos and documents are content, not bundled design assets.

### Asset provenance

All bundled PNGs come from the original geometric cube drawn by `scripts/generate_icon.swift`; there is no external stock image or generated-image dependency. The drawing uses the frontmatter icon colors and a 42-unit stroke on its 1024-unit canvas, scaled to each export. The catalog asset is `BuildFlo/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png` (1024 × 1024). Bundled simulator fallbacks are `BuildFloIcon60@2x.png` (120 × 120), `BuildFloIcon60@3x.png` (180 × 180), `BuildFloIcon76@2x.png` (152 × 152) and `BuildFloIcon83.5@2x.png` (167 × 167). Device and Release builds retain the catalog; the Debug simulator workaround uses the fallbacks, as documented in `README.md`.

Interface icons come from Apple’s SF Symbols through `Image(systemName:)` and `Label`; no external icon font or web icon package is shipped. The sidecar contains self-contained HTML previews only to make its panel usable. These are illustrative semantic translations, not native screenshots or a CSS implementation contract.

## Do's and Don'ts

### Do:
- Do use SwiftUI text styles so Dynamic Type remains active.
- Do keep status words in .primary and apply semantic status color to the icon.
- Do retain the identifier-first asset hierarchy, name-first project hierarchy, company-first vendor hierarchy and descriptive accessibility labels.
- Do use system forms, pickers, sheets and confirmation dialogs for their existing jobs.
- Do preserve system light/dark appearance and let native navigation govern adaptive layout.

### Don't:
- Don’t replace semantic system colors with the app-icon RGB value.
- Don’t communicate asset status through color alone.
- Don’t introduce fixed text sizes, bespoke navigation bars or custom card shadows into these native patterns.
- Don’t treat HTML documentation previews as simulator evidence or native layout specifications.
