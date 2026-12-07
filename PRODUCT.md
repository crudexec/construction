# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

- **Primary buyer:** owner-led or operations-led construction companies with roughly 5–50 employees: general contractors, specialty/trade contractors, and remodelers who run several active jobs at once through a real network of subcontractors and suppliers. They have outgrown spreadsheets, group texts, and shared drives but don't want heavyweight enterprise construction software.
- **Inside the company:** owners, operations managers, project managers, estimators, and office/admin staff. Their job is to keep leads, jobs, vendors, documents, purchase orders, and payments moving, and to know what is late, missing, unpaid, or stuck without chasing people.
- **Vendors and subcontractors:** external users invited into a vendor portal. They see their assigned tasks, contracts, milestones, ratings, and payment status on their own work.
- **Clients and property owners:** receive a secure, tokenized project view with status, files, and photos.

## Product Purpose

BuildFlo is a construction CRM and operations platform. It gives a contracting business one place for the work that happens after a lead comes in: setting up the job, coordinating subs and suppliers, keeping documents and purchase orders attached to the job, and tracking payments through closeout. It succeeds when owners and their office staff stop running the business from spreadsheets, text threads, and memory, and can see who owns what and what is still waiting.

## Positioning

Category: construction CRM. **Lead with vendor and subcontractor coordination (confirmed).** Contractors can see which sub or supplier owns each piece of work and what it is waiting on, and vendors get their own portal while budgets and internal notes stay private. Lead tracking and the broader CRM are included, but they come second. Generic CRMs and project tools don't model subs, contracts, POs, task payments, or job documents. Enterprise platforms are too heavy and too expensive for this size of company. Do not lead with "all-in-one" alone.

## Operating Context

- The workflow a job follows: lead → bid → project setup → vendor/sub execution → purchase orders and payments → documents and closeout.
- What BuildFlo replaces: spreadsheets, paper folders, email attachments, texts/WhatsApp groups with subs, shared drives, and an office admin acting as the system of record.
- Construction documents in scope: contracts, purchase orders, change orders, lien releases, progress reports, and generated document templates.

## Capabilities and Constraints

- **Confirmed in the codebase:** lead pipeline, projects and tasks (budgets, dependencies, files, comments, escalations, task payments), a vendor database (service tags, contacts, ratings, contracts, milestones, preferred pricing), a vendor portal (`/vendor/*`: dashboard, tasks, contracts, milestones, ratings, settings), purchase orders, procurement, inventory, asset tracking, document generation, notifications, a client project view (`/client/project`), shared task/asset links, and onboarding.
- Task budget fields are internal only. Vendors must not see internal budgets.
- Next.js app. The public landing page is `src/app/page.tsx`, public company signup is disabled (`/register` shows invitation guidance), sign-in is `/login`, and vendor sign-in is `/vendor/login`.
- **Undecided:** pricing and plan tiers. The draft figures ($49 Starter / $149 Professional / Enterprise custom) are not confirmed and must not appear publicly.

## Brand Commitments

- **Name: BuildFlo (confirmed).** The codebase still uses "BuildFlow" in places. Treat those as legacy spellings to correct, never as an alternative name.
- Voice: direct, practical, construction-aware, plain language. Use concrete workflows over broad SaaS language.
- Words to use: contractors, jobs, subs, subcontractors, vendors, suppliers, purchase orders, change orders, lien releases, contracts, payments, closeout, follow-ups, handoffs.
- Words to avoid: "all-in-one" as the only claim, "AI-powered", "SOC 2", "bank-level security", and generic productivity claims.
- Public contact email: **info@buildfloapp.com** (confirmed).

## Evidence on Hand

- **None of the following exist, and none may be fabricated:** customer names, logos, testimonials, customer counts, ROI or time-saved percentages, uptime figures, compliance certifications, or press. Earlier copy that used these ("500+ companies", "40% less admin", "Michael Rodriguez, Rodriguez Construction", "SOC 2", "99.9% uptime") was placeholder material.
- No demo account and no demo booking link exist. Don't link to a "demo" that is really the login page.
- Real material that is available: the product itself and its actual workflows. Example jobs, vendors, and statuses may be shown when they are clearly presented as product illustrations.
- Positioning research is in `.agents/product-marketing.md`.

## Product Principles

1. **Show who owns what.** Every surface should make it obvious which person, sub, or supplier is responsible and what they are waiting on.
2. **Earn trust honestly.** Claim only what the product does today. Absence of proof is stated or omitted, never filled with placeholders.
3. **Speak the trade.** Use the vocabulary contractors already use for jobs, subs, POs, and paperwork, not software jargon.
4. **Keep the office's numbers private.** Anything shared with vendors or clients exposes their work and nothing about budgets, margins, or other vendors.
5. **Stay lighter than enterprise.** A small contractor should be able to set up a real job without a rollout project.
