import Link from 'next/link'
import { Sofia_Sans, Sofia_Sans_Condensed } from 'next/font/google'
import { Mail } from 'lucide-react'
import { PurchaseOrder } from '@/components/landing/purchase-order'
import styles from './landing.module.css'

const sofia = Sofia_Sans({ subsets: ['latin'], variable: '--font-entry', display: 'swap' })
const sofiaCondensed = Sofia_Sans_Condensed({ subsets: ['latin'], variable: '--font-form', display: 'swap' })

const steps = [
  {
    title: 'Log the lead',
    body: 'Contact, site address, scope notes, budget, and the next follow-up date go into one pipeline instead of a notebook.',
  },
  {
    title: 'Set up the job',
    body: 'When the bid is accepted, turn it into a project with tasks, milestones, files, and an owner for each piece of work.',
  },
  {
    title: 'Coordinate your subs',
    body: 'Assign subs and suppliers to tasks, attach their contracts, and collect their updates in the vendor portal.',
  },
  {
    title: 'Pay and close out',
    body: 'Approve task payments, track purchase orders, and keep lien releases and closeout documents on the job.',
  },
]

const trail = [
  {
    doc: 'Contracts',
    inBuildFlo: 'Attached to the vendor and the job, with milestones the sub can see.',
    instead: 'A PDF in someone’s inbox',
  },
  {
    doc: 'Purchase orders',
    inBuildFlo: 'Issued to a supplier, priced line by line, and tracked until delivery.',
    instead: 'A carbon book in the truck',
  },
  {
    doc: 'Change orders',
    inBuildFlo: 'Revised, noted, and signed off, with a history of every version.',
    instead: 'A text that says “ok go ahead”',
  },
  {
    doc: 'Lien releases',
    inBuildFlo: 'Generated from templates and filed against the payment they cover.',
    instead: 'A folder you hope is complete',
  },
  {
    doc: 'Progress reports',
    inBuildFlo: 'Written from the job’s tasks, files, and updates, ready to send the client.',
    instead: 'An evening of copying photos into email',
  },
]

const onVendorCopy = [
  'The tasks assigned to them, with due dates',
  'Their contracts and milestones',
  'A place to post updates on their work',
  'Payment status on their own work',
]

const blockedFromVendors = [
  'Job budgets and margins',
  'Other vendors’ pricing and ratings',
  'Internal notes and comments',
  'Your clients and sales pipeline',
]

const onClientCopy = [
  'Where the job stands, task by task',
  'Shared files and site photos',
  'Who is on the team',
]

export default function HomePage() {
  const header = (
    <header className={styles.companyBlock}>
      <Link href="/" className={styles.brand}>
        BuildFlo
        <span>Construction CRM for contractors and their subs</span>
      </Link>
      <nav className={styles.navLinks} aria-label="Primary navigation">
        <Link href="#how-it-works">How it works</Link>
        <Link href="#vendor-copy">For your subs</Link>
        <Link href="#client-copy">For your clients</Link>
        <Link href="/login" className={styles.signIn}>Sign in</Link>
      </nav>
    </header>
  )

  return (
    <main className={`${styles.page} ${sofia.variable} ${sofiaCondensed.variable}`}>
      <div className={styles.hero}>
        <PurchaseOrder header={header} />
      </div>

      <section id="how-it-works" className={`${styles.section} ${styles.white}`}>
        <p className={styles.sheetNo}>
          <span className={styles.serial}>No. 001043</span>
        </p>
        <h2>From the first call to the last lien release.</h2>
        <p className={styles.lede}>
          Every job moves through the same four stages. BuildFlo keeps the record from each
          one, so nobody has to remember where a file is.
        </p>
        <ol className={styles.stubs}>
          {steps.map((step, i) => (
            <li key={step.title}>
              <span className={styles.serial} aria-hidden="true">{i + 1}</span>
              <h3>{step.title}</h3>
              <p>{step.body}</p>
            </li>
          ))}
        </ol>
      </section>

      <section className={`${styles.section} ${styles.white} ${styles.perforated}`}>
        <p className={styles.sheetNo}>
          <span className={styles.serial}>No. 001044</span>
        </p>
        <h2>Every document, filed on the job.</h2>
        <p className={styles.lede}>
          The paper trail a job leaves behind, and where each piece lives today.
        </p>
        <table className={styles.ledger}>
          <thead>
            <tr>
              <th scope="col">Document</th>
              <th scope="col">In BuildFlo</th>
              <th scope="col">Instead of</th>
            </tr>
          </thead>
          <tbody>
            {trail.map((row) => (
              <tr key={row.doc}>
                <th scope="row">{row.doc}</th>
                <td className={styles.entry}>{row.inBuildFlo}</td>
                <td className={styles.instead}>{row.instead}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </section>

      <section id="vendor-copy" className={`${styles.section} ${styles.canary}`}>
        <p className={styles.sheetNo}>
          <span className={styles.serial}>No. 001045</span>
        </p>
        <h2>Your subs get the canary copy.</h2>
        <p className={styles.lede}>
          Invite subcontractors and suppliers to their own login. They see the work you gave
          them and nothing else, so you stop chasing status by phone.
        </p>
        <div className={styles.copyColumns}>
          <div>
            <h3>On their copy</h3>
            <ul className={styles.ruled}>
              {onVendorCopy.map((item) => (
                <li key={item} className={styles.entry}>{item}</li>
              ))}
            </ul>
          </div>
          <div>
            <h3>Blocked out</h3>
            <ul className={styles.ruled}>
              {blockedFromVendors.map((item) => (
                <li key={item}>
                  <span className={styles.blockSwatch} aria-hidden="true" />
                  {item}
                </li>
              ))}
            </ul>
          </div>
        </div>
        <p className={styles.aside}>
          Invited to a job by a contractor? <Link href="/vendor/login">Sign in to the vendor portal</Link>
        </p>
      </section>

      <section id="client-copy" className={`${styles.section} ${styles.pink}`}>
        <p className={styles.sheetNo}>
          <span className={styles.serial}>No. 001046</span>
        </p>
        <h2>Your clients get the pink copy.</h2>
        <p className={styles.lede}>
          Send the homeowner or property owner a private link to their project. No account to
          set up, and fewer calls asking how the job is going.
        </p>
        <ul className={`${styles.ruled} ${styles.clientList}`}>
          {onClientCopy.map((item) => (
            <li key={item} className={styles.entry}>{item}</li>
          ))}
        </ul>
      </section>

      <section className={`${styles.section} ${styles.white} ${styles.close}`}>
        <h2>Questions about how this would work for your jobs?</h2>
        <p className={styles.lede}>
          Tell us how many jobs and subs you run, and what you track today. We’ll reply with
          how BuildFlo would fit.
        </p>
        <a href="mailto:info@buildfloapp.com?subject=BuildFlo%20for%20our%20jobs" className={styles.emailLine}>
          <Mail aria-hidden="true" />
          <span className={styles.entry}>info@buildfloapp.com</span>
        </a>
        <p className={styles.aside}>
          Rather try it yourself? <Link href="/register">Start a free trial</Link>
        </p>
      </section>

      <footer className={styles.footer}>
        <p>
          <strong>BuildFlo</strong> Form BF-1
        </p>
        <p className={styles.routing}>
          <span data-paper="office">White: office</span>
          <span data-paper="vendor">Canary: vendor</span>
          <span data-paper="client">Pink: client</span>
        </p>
        <nav aria-label="Footer navigation">
          <Link href="/login">Sign in</Link>
          <Link href="/vendor/login">Vendor sign in</Link>
          <a href="mailto:info@buildfloapp.com">info@buildfloapp.com</a>
        </nav>
        <small>© 2026 BuildFlo</small>
      </footer>
    </main>
  )
}
