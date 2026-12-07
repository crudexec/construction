---
name: BuildFlo
description: Construction CRM for contractors and their subs, printed as a numbered carbonless purchase-order book.
colors:
  paper-white: "#f9f9f6"
  paper-canary: "#f3df6c"
  paper-pink: "#f1bcc8"
  ink: "#1c1d1f"
  ink-soft: "rgb(28 29 31 / 0.76)"
  rule: "rgb(28 29 31 / 0.24)"
  rule-strong: "rgb(28 29 31 / 0.85)"
  carbon: "#2b3a8c"
  carbon-deep: "#1f2a6b"
  serial: "#c42a22"
typography:
  display:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Inter, system-ui, sans-serif"
    fontSize: "clamp(2.35rem, 4.4vw + 0.35rem, 4.25rem)"
    fontWeight: 600
    lineHeight: 1.05
    letterSpacing: "-0.02em"
  headline:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Inter, system-ui, sans-serif"
    fontSize: "clamp(2rem, 3vw + 0.6rem, 3.25rem)"
    fontWeight: 600
    lineHeight: 1.05
    letterSpacing: "-0.02em"
  title:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Inter, system-ui, sans-serif"
    fontSize: "1.3125rem"
    fontWeight: 600
    lineHeight: 1.15
    letterSpacing: "-0.015em"
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Inter, system-ui, sans-serif"
    fontSize: "1rem"
    fontWeight: 400
    lineHeight: 1.5
  lede:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Inter, system-ui, sans-serif"
    fontSize: "clamp(1.0625rem, 0.4vw + 0.95rem, 1.25rem)"
    fontWeight: 400
    lineHeight: 1.55
  label:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Inter, system-ui, sans-serif"
    fontSize: "0.75rem"
    fontWeight: 500
    lineHeight: 1.2
  serial:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Inter, system-ui, sans-serif"
    fontSize: "1.375rem"
    fontWeight: 600
    lineHeight: 1.15
    letterSpacing: "0.04em"
    fontFeature: "tnum"
rounded:
  hairline: "1px"
  sheet: "2px"
spacing:
  gutter: "clamp(1rem, 4vw, 3rem)"
  field: "0.6rem 0.9rem 0.7rem"
  stub: "1.5rem 1.5rem 1.75rem"
  section: "clamp(3.5rem, 8vw, 7rem)"
  measure: "62ch"
components:
  button-primary:
    backgroundColor: "{colors.carbon}"
    textColor: "{colors.paper-white}"
    typography: "{typography.title}"
    rounded: "{rounded.sheet}"
    padding: "0.75rem 1.4rem"
    height: "3rem"
  button-primary-hover:
    backgroundColor: "{colors.carbon-deep}"
    textColor: "{colors.paper-white}"
  button-secondary:
    backgroundColor: "transparent"
    textColor: "{colors.ink}"
    typography: "{typography.title}"
    rounded: "{rounded.sheet}"
    padding: "0.75rem 1.4rem"
    height: "3rem"
  button-secondary-hover:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.paper-white}"
  copy-tab-office:
    backgroundColor: "{colors.paper-white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.sheet}"
    padding: "0.45rem 0.8rem"
    height: "2.5rem"
  copy-tab-vendor:
    backgroundColor: "{colors.paper-canary}"
    textColor: "{colors.ink}"
    rounded: "{rounded.sheet}"
    padding: "0.45rem 0.8rem"
    height: "2.5rem"
  copy-tab-client:
    backgroundColor: "{colors.paper-pink}"
    textColor: "{colors.ink}"
    rounded: "{rounded.sheet}"
    padding: "0.45rem 0.8rem"
    height: "2.5rem"
  form-sheet:
    backgroundColor: "{colors.paper-white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.sheet}"
    padding: "clamp(1rem, 2.5vw, 2rem) clamp(1rem, 3vw, 2.5rem)"
  routing-footer:
    backgroundColor: "{colors.carbon}"
    textColor: "{colors.paper-white}"
    padding: "1.5rem clamp(1rem, 4vw, 3rem)"
---

# Design System: BuildFlo

## Overview

**Creative North Star: "Carbonless Triplicate"**

BuildFlo's public world is a numbered NCR purchase-order book. Every region of the page is a sheet of paper: white office copy, canary vendor copy, pink client copy. Pre-printed form furniture (company block, ruled fields, field labels, column heads, section heads) is near-black ink; anything "filled in" (the job, the headline, line-item entries, list items) is carbon blue with a faint impression bleed. Both are set in SF Pro (Inter off Apple platforms). A numbering-machine red stamps each sheet's serial and marks the one thing that needs the contractor. Fields a copy does not carry print as a cross-hatched blockout, which is how the system says who sees what.

Density is a working form, not a brochure: ruled rows, tabular numerals, labels above values, hairline column dividers, perforated dashes between tear-off parts. The hero sits on a carbon-blue desk with the other two copies offset behind the top sheet; every later section is another full-width sheet of the same book, carrying the next serial on its top rule. Motion is a single sheet shuffle when the copy changes, and nothing else.

**Scope.** This system governs the public marketing surface only (`src/app/page.tsx`, `src/app/landing.module.css`, `src/components/landing/purchase-order.tsx`). Its tokens are scoped custom properties on the landing page root, not `:root`. The logged-in app and vendor portal still use the Tailwind slate/amber styling in `src/app/globals.css`; that is a separate, unreconciled system and is not described here. The root `tokens.css` (hallmark `--hm-*` tokens) is still imported by `globals.css` but no component references its variables; treat it as legacy, not as part of either system.

**Key Characteristics:**
- Three paper colors own whole regions; the copy you hold tells who sees what.
- Printed ink (near-black) versus filled-in entries (carbon blue with bleed), one SF-style family.
- Numbering red is reserved for serials and "needs you".
- Cross-hatch blockout replaces any value a copy does not carry.
- Ruled, tabular, square-cornered; perforations are dashed rules.
- Depth comes only from offset paper sheets, never from drop shadows.

## Colors

Three carbonless papers, one printing ink, one carbon, one numbering red.

### Primary
- **Carbon Blue** (`carbon`): every filled-in entry (headline, job fields, line items, ruled list entries, the email address), the primary button, the hero desk, the footer band, step numerals in tear-off stubs, and the focus ring.
- **Deep Carbon** (`carbon-deep`): primary button hover only.

### Secondary
- **Numbering Red** (`serial`): the form serial ("No. 001042" and each section's sheet number) and status text that needs the contractor's action ("Needs your signature"). The email line's underline turns red on hover. Nowhere else.

### Neutral
- **NCR White** (`paper-white`): the office copy; default page paper and text on carbon.
- **Canary** (`paper-canary`): the vendor copy; whole vendor sections, the vendor copy tab, text selection, and the footer focus ring.
- **Pink** (`paper-pink`): the client copy; whole client sections and the client copy tab.
- **Form Ink** (`ink`): pre-printed type, strong headings, the checked copy-tab border, secondary-button hover fill.
- **Faded Ink** (`ink-soft`): field labels, column heads, ledes, fine print, "instead of" entries.
- **Hairline Rule** (`rule`) and **Printed Rule** (`rule-strong`): row dividers and dashed perforations use the hairline; company-block underline, column-head rules, sheet-number rules, and outlined buttons use the printed rule.

### Named Rules
**The Copy Color Rule.** Canary and pink are paper, not accents. They fill a whole sheet, section, tab, or routing swatch, and always mean the vendor copy and the client copy respectively. Never use them for badges, highlights, or decoration.

**The Two Inks Rule.** Printed form furniture is ink; anything a person filled in is carbon. If a line could be typed into a form, it is carbon; if it would be printed on the blank form, it is ink.

**The Numbering Red Rule.** Red marks the serial and "needs you". On white paper it is `#c42a22` (5.38:1). On canary and pink paper (the `.canary` and `.pink` sections and the vendor and client copies of the hero) `--serial` deepens to `#9c1f19` (5.94:1 on canary, 4.87:1 on pink), so red text at any size stays at or above 4.5:1. Never use `#c42a22` directly on coloured paper.

## Typography

**Typeface:** SF Pro through the system stack (`-apple-system, BlinkMacSystemFont, 'SF Pro Text'`), so Mac, iPhone and iPad render Apple's own face. Every other platform gets Inter, self-hosted via next/font as `--font-inter` with `preload: false`, so Apple devices never download it. SF Pro is not licensed for web serving and is never self-hosted.

**Character:** One family, Apple-style: contrast comes from weight, size and tight display tracking, not from a second face. The Two Inks Rule is carried by colour and weight: printed form furniture is ink at regular or medium weight, filled-in entries are carbon blue at medium or semibold with the impression bleed.

### Hierarchy
- **Display** (600, fluid to 4.25rem, 1.05, -0.02em): the hero headline, set as a carbon entry in the Description of work field. One per page.
- **Headline** (600, fluid to 3.25rem, 1.05, -0.02em): printed section heads on each sheet, in ink.
- **Title** (600, 1.3125rem, 1.15, -0.015em): sub-heads such as stub titles and copy-column heads. Ledger row heads step up fluidly to 1.625rem. Buttons are 500 at 1.0625rem, -0.01em.
- **Body** (400, 1rem, 1.5): running copy. Ledes and the hero notes step up fluidly to 1.25rem at 1.55 and cap at 62ch. The page sets antialiased font smoothing.
- **Label** (500, 0.75rem, 1.2, mixed case): field labels, table column heads, fine print, in faded ink. Never uppercase.
- **Serial** (600, 0.04em tracking, tabular numerals): form numbers at 1.375rem in the hero and 1.125rem on section sheets; stub numerals at 2.25rem in carbon.
- **Tracking:** display sizes use -0.02em. SF Pro Display is already tight, so don't go tighter; Inter tolerates it, SF collides past it.

### Named Rules
**The Mixed-Case Label Rule.** Field labels are printed the way a form prints them: small, mixed case, faded ink, above the value. No tracked-out uppercase labels.

**The Tabular Rule.** Any column of numbers or serials uses tabular numerals and right-aligns amounts.

## Layout

Content runs to a maximum 80rem sheet width with a fluid gutter (`spacing.gutter`). Sections are full-bleed paper with inline padding of `max(gutter, (100% - 80rem) / 2)` and fluid block padding (`spacing.section`).

Each sheet uses a two-column field grid (1.55fr / 1fr): the heading takes the wide field and the lede sits beside it, bottom-aligned, the way the hero's Description field pairs the headline with its notes. Every section opens with its serial right-aligned on a printed rule above the heading. Inside sheets, structure comes from ruled rows and fields: a four-up meta field row with hairline dividers, a five-column line-item table, a four-up row of tear-off stubs divided by dashed perforations, a three-column ledger, and two ruled copy columns.

Responsive: at 64rem the field grid collapses to one column, the meta row and stubs go two-up, and the footer stacks. At 48rem the nav keeps only Sign in, the offset sheets tighten, line items and ledger rows become labelled stacks with the column heads visually hidden, the copy tabs become a three-up grid above the line items, and stubs go single-column with dashed perforations between them.

## Elevation & Depth

The system is flat. There are no box shadows anywhere. Depth exists only as paper: the two copies not on top sit behind the top sheet as solid offset rectangles (0.7rem / 0.55rem and 1.4rem / 1.1rem, halved on mobile), in their own paper colors, ordered by the book. The carbon impression on filled-in entries is a text effect, not elevation (see sidecar).

### Named Rules
**The Offset Copy Rule.** If something needs to read as in front of something else, put another sheet of paper behind it. Never add a blurred or offset drop shadow.

## Shapes

Square paper. Sheets, buttons, and copy tabs have a barely-there 2px corner (`rounded.sheet`), blockouts and routing swatches 1px (`rounded.hairline`). Lines carry the structure: 2px printed rules under the company block, 1.5px rules under column heads and sheet numbers, 1px hairlines between rows and fields, and 2px dashed perforations between tear-off parts and between consecutive white sheets. The cross-hatch blockout (two 45-degree repeating 1px lines at 62% ink on a 4px pitch) is the system's one pattern.

## Components

### Buttons
Printed, square, and weighty.
- **Shape:** near-square corners (2px), minimum height 3rem, 500 label at 1.0625rem.
- **Primary:** carbon fill and border with white text; an inline 1.15rem stroke icon may lead the label. Hover deepens to Deep Carbon.
- **Secondary:** transparent with a 1.5px printed-rule outline and ink text; hover fills with ink and turns the text white.
- **Focus:** 2px carbon outline at 3px offset (canary on the carbon footer). Transitions are 180ms color only, no lift.
- **Nav Sign in:** the secondary treatment at nav size.

### Copy Tabs (signature interaction)
A radio group styled as three paper swatches: white office, canary vendor, pink client, each tab filled with its own paper. Rest is a 1px hairline border; hover darkens to the printed rule; the checked tab takes a 2px ink border. Choosing a tab puts that copy's sheet on top, re-stacks the other two behind it, and turns every field that copy does not carry into blockout. The swap plays one sheet shuffle: the sheet slides up from its stacked offset and fades from 55% opacity over 240ms on the ease-out curve, and is instant under reduced motion.

### Form Sheet
The hero container: a full-width paper sheet with a printed company block (wordmark, tagline, nav), a ruled field row (Job, Client, Est. margin, Purchase order serial), a Description of work field, line items, the action and copy-tab strip, and a dashed fine-print strip that labels the example as sample data.

### Blockout
Inline cross-hatch at the width of the hidden value, labelled "Not on this copy" for assistive tech. Used for values a copy does not carry and, as a fixed 3.5rem by 1rem swatch, to list what a copy blocks out.

### Ruled Lists and Ledger
Lists are ruled rows (min 3.25rem, 1px hairline) at 1.125rem; included items are carbon entries and blocked items lead with a blockout swatch. The ledger shows one document per row: a semibold title cell, a carbon "in BuildFlo" entry, and a struck-through faded-ink "instead of" cell.

### Navigation
Medium (500) at 0.9375rem in ink, underline on hover, inside the company block. The footer is a carbon routing band: wordmark and form number, a routing line with paper swatches (White: office / Canary: vendor / Pink: client), links, and copyright in white at 75%.

### Email Line
The closing action is the address itself, set large as a carbon entry with a 2px carbon underline that turns numbering red on hover.

## Do's and Don'ts

### Do:
- **Do** fill whole regions with a paper color and let the paper say whose copy it is (white office, canary vendor, pink client).
- **Do** set anything filled in as a carbon entry with the impression bleed, and anything pre-printed as ink, both in the SF Pro / Inter stack.
- **Do** give each new sheet the next serial, right-aligned on a printed rule above its heading.
- **Do** show hidden values as cross-hatch blockout at the value's width, never as an empty cell or a lock icon.
- **Do** separate tear-off parts with 2px dashed perforations and rows with 1px hairlines.
- **Do** let `--serial` resolve from its paper; never set `#c42a22` directly on canary or pink.

### Don't:
- **Don't** use canary or pink as accent fills on chips, badges, or highlights.
- **Don't** use numbering red for anything but serials and "needs you"; errors and emphasis do not borrow it.
- **Don't** add box shadows, blurs, or card lift; depth is an offset sheet of paper or nothing.
- **Don't** round corners beyond 2px or build rounded cards.
- **Don't** set labels in tracked uppercase; form labels are mixed case.
- **Don't** pull Tailwind slate/amber values or legacy `--hm-*` tokens into this world; they belong to other systems.
