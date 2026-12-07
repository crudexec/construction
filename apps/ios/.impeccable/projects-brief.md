# Projects — Operate
Extend BuildFlo's established native SwiftUI world. Field staff and administrators use this app on phones and iPads in changing site and office light, so use system appearance, semantic foregrounds, Dynamic Type and native navigation. Keep the existing blue tint, SF Symbols, list row spacing and text hierarchy.

The first viewport is a searchable project directory: project name, location, status, completed task count and due date. A Projects tab sits alongside Assets and Vendors. The signature interaction is the adaptive list/detail split: a project opens its overview, then Tasks or Milestones without losing directory context. Motion is the native navigation/sheet transition, with no custom entrance animation.

Core workflows: find/filter projects; create/edit project details, dates, budget and status; see team, client, task counts and recent activity; create/edit/assign tasks, mark complete/reopen, delete with confirmation, comment/reply; create/edit milestones and update status. Milestone checklists are readable. Detailed financial administration, documents, team administration, checklist editing and advanced scheduling stay on the existing project web page.

Use the existing company-scoped bearer APIs. The project directory API returns an array, so search/status filtering is local. Task edits preserve category, assignment and completion metadata. The deployed task PATCH endpoint cannot clear an existing due date; the native editor supports adding/changing it and does not offer removal for an already-dated task. Project/milestone dates can be cleared. Date-only presentation must not shift across time zones. Demo mode is explicitly labeled and never contacts a server. No production test mutations.

Code-led extension of a user-pinned direction, no comp or new visual-world selection. Native platform; no HTML/CSS detector.
