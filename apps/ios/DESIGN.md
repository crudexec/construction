---
name: BuildFlo for iOS
description: Native asset and vendor work for iPhone and iPad.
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

Equipment identifiers, readable names and status words carry the asset hierarchy. Vendor rows lead with the company name, followed by contact, trade and activity. Grouped surfaces, restrained metadata and focused sheets keep both directories familiar on iPhone and iPad. The system described here belongs only to apps/ios; the web design system remains separate.

**Key Characteristics:**
- Native Assets and Vendors tabs, grouped lists and focused forms.
- System text styles, semantic colors and SF Symbols.
- Equipment identifier above the asset name; company name leads vendor rows.
- Adaptive iPhone hierarchy and iPad list/detail split.

This is an implementation record derived from `BuildFlo/BuildFloApp.swift`, `BuildFlo/Views`, `BuildFlo/Models` and `scripts/generate_icon.swift`, with product constraints from `PRODUCT.md`, `.impeccable/assets-brief.md` and `.impeccable/vendors-brief.md`. The Vendors extension preserves the established visual system and adds no tokens or visual identity. Verification scope and completed evidence belong in `VERIFICATION.md`; this implementation record does not establish a completed functional or visual review.

## Colors

Blue identifies interaction; adaptive neutral text and surfaces do most of the work. The frontmatter records only the fixed colors actually authored in the icon generator. Native semantic colors are intentionally recorded by API name below rather than flattened into a light-mode hex approximation.

### Primary

- **BuildFlo interaction blue:** `.tint(.blue)` at the app root. Asset and vendor symbols use `.foregroundStyle(.tint)`; system controls inherit the tint.
- **App-icon blue:** `colors.app-icon-blue` is the original cube icon’s background, not a replacement for native tint.

### Neutral

- **Primary content:** `.primary` for readable status words and attachment filenames; ordinary native text uses the default foreground.
- **Secondary information:** `.secondary` for identifiers, locations, dates, detail values and supporting instructions.
- **Grouped canvas:** `Color(uiColor: .systemGroupedBackground)` explicitly surrounds the centered sign-in form. `Form` and inset-grouped `List` provide their own adaptive surfaces and separators.
- **Icon linework:** `colors.app-icon-mark` appears only in the original app-icon drawing.

### Semantic status

`StatusLabel` uses `.green` for AVAILABLE, APPROVED, RESOLVED and RETURNED; `.blue` for IN_USE and IN_PROGRESS; `.orange` for UNDER_MAINTENANCE and PENDING; `.red` for LOST_DAMAGED, OPEN and URGENT; `.secondary` for other statuses. AVAILABLE uses `checkmark.circle.fill`; all other statuses use `circle.fill`. The displayed title may come from a company-defined status name. Vendor activity uses a native caption label with `checkmark.circle` for Active and `pause.circle` for Inactive, without a custom status color. Error notices use `.red` alongside a warning symbol and explanatory text. Destructive buttons use the native `.destructive` role.

**The Readable Status Rule.** Status words stay in `.primary`; only the status icon receives its semantic color. The words carry meaning independently of color.

## Typography

San Francisco carries the interface. SwiftUI owns text sizes, leading and Dynamic Type scaling; no fixed font-size scale or line-height override is authored. Frontmatter weights describe explicit variants, not replacements for system text styles.

- **Display:** `.largeTitle.bold()` for the sign-in wordmark. The top-level Assets and Vendors navigation titles use system large-title behavior.
- **Title:** `.title2.bold()` for asset, vendor and issue detail titles; the two-line sign-in statement “Your team. Ready for the next job.” uses `.title2.weight(.semibold)`. The supporting line “Find assets, manage vendors and keep your team moving.” uses default text with `.secondary` foreground.
- **Headline:** `.headline` for asset names, vendor company names, contact names, issues and activity headings.
- **Body:** default system text for form fields, detail labels, notes and comments.
- **Subheadline:** `.subheadline` for location/detail context and notices; `.subheadline.weight(.semibold)` for asset and vendor counts.
- **Footnote:** `.footnote` for attachment and request guidance.
- **Caption:** `.caption` for metadata; `.caption.weight(.semibold)` for list identifiers and `.caption.weight(.medium)` for status.
- **Detail identifier:** `.subheadline.monospaced().weight(.medium)` keeps equipment IDs legible and selectable.

Asset names and vendor company names use vertical expansion with `fixedSize(horizontal: false, vertical: true)`. Location in the asset row and attachment filenames have two-line limits. Long notes use multiline native fields; the vendor comment composer uses `TextEditor`. These are actual layout constraints, not a claim that every content size has been verified.

## Layout

`WorkspaceView` uses a shared native `TabView` for Assets (`shippingbox`) and Vendors (`building.2`). Each tab owns its browser navigation and selection. Each browser uses a `.balanced` `NavigationSplitView`. On an iPhone’s compact width, native navigation presents the selected directory and pushes into detail. On a sufficiently wide iPad, the sidebar and detail remain together; system adaptation controls collapse rather than a custom pixel breakpoint. The requested sidebar widths are minimum 310 pt, ideal 390 pt and maximum 480 pt. The detail column contains a `NavigationStack`.

Both browsers use `.insetGrouped`, a large directory title and search in `.navigationBarDrawer(displayMode: .always)`. Search, Account, Filters and Add occupy native navigation affordances. Other detail and task screens use inline titles. Sign-in content is centered with a maximum width of 650 pt, leaving the surrounding grouped background visible on larger screens.

Asset and vendor rows place their decorative symbol in a 32 pt column, with a 14 pt gap to the text stack and 4 pt top padding. Their text stack and vertical padding use the row spacing token. Error notices use the notice spacing token. Detail headers use the detail spacing token and 10 pt vertical padding. The sign-in introduction uses the introductory spacing token and 20 pt vertical padding. Attachment rows also use 12 pt column spacing and a local 5 pt metadata gap. Native list insets, section spacing and control geometry stay system-owned.

Sign-in, retry and load-more buttons explicitly request a minimum height of 44 pt. Toolbar controls, form fields and other system controls retain native hit areas. Safe areas and keyboard behavior remain native; no custom safe-area bypass is used.

## Elevation & Depth

There are no authored shadow tokens, blur recipes, custom materials or elevation tiers. Native grouped surfaces and separators organize content. System navigation, sheets, menus, alerts and Quick Look supply their own depth and transitions. There are no authored motion durations or custom animation curves to export; platform presentation behavior remains authoritative.

## Shapes

Forms, lists, fields and sheets use platform-owned corners and borders. No reusable custom radius scale is implemented. Status is an inline symbol-and-text label rather than a colored pill. The asset icon is a white outlined cube drawn with rounded line joins and caps; the operating system supplies the app-icon mask.

## Components

### Asset row and detail header

The stable sequence is identifier, name, status and location. A tinted SF Symbol describes the asset type: `truck.box`, `wrench.and.screwdriver`, `desktopcomputer` or the fallback `shippingbox`. The list symbol is decorative and hidden from accessibility. Detail places a larger symbol opposite the status, followed by a selectable monospaced identifier and title. `DetailLine` uses native `LabeledContent`, secondary trailing values, selectable text and an em dash for absent values.

### Vendor row and detail

Vendor rows use the existing asset-row geometry with a decorative tinted `building.2` symbol. Company name is the headline, contact name is secondary subheadline, and trade (or vendor type when no trade is set) is secondary caption. Active/Inactive remains an explicit caption label with its own SF Symbol. Search is labeled “Company, contact or trade”; the focused filter sheet offers Activity, Type and Trade pickers plus Reset filters, Cancel and Apply.

Vendor detail uses a native sectioned `List` and inline title. Its header places activity above the selectable company title, then trade/type and optional location. Contact information uses shared `DetailLine` and wrapping phone, email and website `Link` labels. Team links lead to Contacts and Comments; services, business information, scope, notes, projects and reviews use ordinary native rows and headings. Contract start/end values display as localized calendar dates, preserving the stored day across device time zones. A labeled web link exposes additional vendor tools outside demo mode. Removal uses a destructive button, explanatory footer and confirmation dialog that distinguish deactivation of linked vendors from deletion.

### Vendor contacts and comments

Contacts are sectioned native list content: headline name, secondary position, caption labels for Primary contact and Billing contact, contact links, notes, Edit contact and confirmed Remove contact. The contact sheet uses fields and native primary/billing toggles with Cancel and Save.

Comments use headline authors, selectable body text, secondary caption dates, and explicit lock/pin labels for private or pinned entries. Replies sit beneath the parent with a local 12 pt indent. New comments and replies open a `Form` sheet with a native `TextEditor` in the Message section, a local minimum editor height of 140 pt, and focus on appearance. Replies include a secondary parent preview limited to four lines. Admins see the privacy toggle; Cancel and Post stay in the native toolbar. Empty content disables Post, busy state reads “Posting…”, and saving prevents dismissal. These local measurements describe the implemented composer; they introduce no reusable spacing or sizing tokens.

### Buttons and navigation

Actions are native `Button`, `NavigationLink`, toolbar controls and `Menu`, without a custom button skin. Apply and vendor Save explicitly use semibold text; other confirmation controls retain native toolbar styling. Busy or invalid actions disable; saving labels report progress. Destructive actions require native confirmation dialogs. Toolbar icon buttons have explicit labels such as Account, Filters and Add asset. Active filters switch to the filled filter SF Symbol.

### Inputs and focused sheets

Sign-in, asset and vendor editing, contact editing, filtering and issue/request/reading tasks use `Form` and native fields, toggles, pickers and date pickers. Task sheets contain their own `NavigationStack` with Cancel and a contextual Apply, Save, Submit or Post action. Editor and action-form dismissal is disabled during saving. Email and password use their native keyboard/content types; equipment IDs disable autocorrection, and meter readings use the decimal keyboard. Validation and loading failures appear in the form via `ErrorNotice`; saved state dismisses the sheet.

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
- Do retain the identifier-first asset hierarchy, company-first vendor hierarchy and descriptive accessibility labels.
- Do use system forms, pickers, sheets and confirmation dialogs for their existing jobs.
- Do preserve system light/dark appearance and let native navigation govern adaptive layout.

### Don't:
- Don’t replace semantic system colors with the app-icon RGB value.
- Don’t communicate asset status through color alone.
- Don’t introduce fixed text sizes, bespoke navigation bars or custom card shadows into these native patterns.
- Don’t treat HTML documentation previews as simulator evidence or native layout specifications.
