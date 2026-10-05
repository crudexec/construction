---
version: 1
slug: "src-app-page-tsx"
primary_target: "src/app/page.tsx"
related_targets: ["src/app/landing.module.css"]
---

# Surface brief: public landing page

Scope: `src/app/page.tsx` + `src/app/landing.module.css`. Visitor mode: **Persuade**.

Audience: owner/ops lead at a 5–50 person contractor who runs jobs through subs and suppliers. Job: decide whether BuildFlo is worth a conversation. Primary action: **Email us** (info@buildfloapp.com); secondary: Start free trial (/register). Proof: the paper trail of one example job (PO, change order, lien release, contract), labeled as an example. No customers, stats, demo, or pricing exist; none may appear. Must not feel corporate.

## Direction contract

THESIS: The page is a numbered carbonless purchase-order book. Who sees what is told by which copy you hold: white office copy, canary vendor copy, pink client copy. It refuses the category's headline-left, app-screenshot-right SaaS hero and the blue-on-white feature grid.

OWN-WORLD: Cool NCR white #F9F9F6, canary #F3DF6C, pink #F1BCC8 own whole regions as paper. Pre-printed form ink is near-black #1C1D1F in Sofia Sans Condensed, with ruled fields and mixed-case field labels. Filled-in entries are carbon blue #2B3A8C in Sofia Sans with a faint carbon bleed. The sequential form number is in numbering-machine red #C42A22, and red is otherwise reserved for "needs you". Fields hidden from a copy show the printed cross-hatch blockout. There are perforation edges, no rounded cards and no shadows except the offset copies.

STORY: The visitor sees one real-looking PO form for an example job, with its paper trail filled in. They flip to the vendor and client copies and watch budgets black out. They believe BuildFlo keeps every sub's paperwork on the job and shows each party only their copy. Then they email.

FIRST VIEWPORT: A full-width form sheet with the canary and pink copies offset behind it. The top band holds the printed company block (BuildFlo plus nav) on the left and red No. 001042 on the right. The Description field holds the headline at about 4.5rem in carbon blue. Below it are four line items (doc, vendor, work, status, amount). The bottom strip has the copy tabs "White: office / Canary: vendor / Pink: client" and the primary "Email us" plus "Start free trial", both visible at 1440×900.

FORM: Carbonless Triplicate, my rank 1 grounded candidate, taken as the IMPECCABLE'S PICK card; seed key ebac2c69. Signature interaction: the copy tabs swap which sheet is on top, and fields not on that copy turn to blockout. Motion grammar: one sheet shuffle (≈240ms translate) per swap, instant under reduced motion.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
