'use client'

import { useRef, useState, type ReactNode } from 'react'
import Link from 'next/link'
import { Mail } from 'lucide-react'
import styles from '@/app/landing.module.css'

type Copy = 'office' | 'vendor' | 'client'

const copies: { id: Copy; paper: string; reader: string }[] = [
  { id: 'office', paper: 'White', reader: 'office' },
  { id: 'vendor', paper: 'Canary', reader: 'vendor' },
  { id: 'client', paper: 'Pink', reader: 'client' },
]

// Each cell lists the copies it is blocked out on.
type Cell = { text: string; hiddenOn?: Copy[] }

type LineItem = {
  doc: Cell
  vendor: Cell
  work: Cell
  status: Cell & { needsYou?: boolean }
  amount: Cell
}

const notCoastal: Copy[] = ['vendor']

const lineItems: LineItem[] = [
  {
    doc: { text: 'Contract', hiddenOn: notCoastal },
    vendor: { text: 'Brightline Electric', hiddenOn: notCoastal },
    work: { text: 'Electrical rough-in and trim', hiddenOn: notCoastal },
    status: { text: 'Signed', hiddenOn: notCoastal },
    amount: { text: '$18,400.00', hiddenOn: ['vendor', 'client'] },
  },
  {
    doc: { text: 'PO 1042' },
    vendor: { text: 'Coastal Building Supply' },
    work: { text: 'Drywall, mud, and corner bead' },
    status: { text: 'Waiting on delivery date' },
    amount: { text: '$6,215.80', hiddenOn: ['client'] },
  },
  {
    doc: { text: 'Change order 3', hiddenOn: notCoastal },
    vendor: { text: 'Harbor Plumbing', hiddenOn: notCoastal },
    work: { text: 'Relocate primary bath vanity', hiddenOn: notCoastal },
    status: { text: 'Needs your signature', needsYou: true, hiddenOn: notCoastal },
    amount: { text: '$1,140.00', hiddenOn: notCoastal },
  },
  {
    doc: { text: 'Lien release', hiddenOn: notCoastal },
    vendor: { text: 'Ruiz Framing', hiddenOn: notCoastal },
    work: { text: 'Conditional, progress payment 2', hiddenOn: notCoastal },
    status: { text: 'Received', hiddenOn: notCoastal },
    amount: { text: '$9,600.00', hiddenOn: ['vendor', 'client'] },
  },
]

function Field({ cell, copy, className }: { cell: Cell; copy: Copy; className?: string }) {
  if (cell.hiddenOn?.includes(copy)) {
    return (
      <span className={styles.blockout} aria-label="Not on this copy">
        <span aria-hidden="true">{cell.text}</span>
      </span>
    )
  }
  return <span className={className}>{cell.text}</span>
}

export function PurchaseOrder({ header }: { header: ReactNode }) {
  const [copy, setCopy] = useState<Copy>('office')
  const sheetRef = useRef<HTMLElement>(null)
  const current = copies.find((c) => c.id === copy)!

  function pickCopy(next: Copy) {
    setCopy(next)
    const sheet = sheetRef.current
    if (!sheet || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
    // One sheet shuffle: the new copy slides up from where it sat in the book.
    sheet.animate(
      [
        { transform: 'translate(0.75rem, 0.6rem)', opacity: 0.55 },
        { transform: 'translate(0, 0)', opacity: 1 },
      ],
      { duration: 240, easing: 'cubic-bezier(0.16, 1, 0.3, 1)' },
    )
  }

  return (
    <div className={styles.book} data-copy={copy}>
      {copies
        .filter((c) => c.id !== copy)
        .reverse()
        .map((c, i) => (
          <div key={c.id} className={styles.sheetBehind} data-paper={c.id} data-depth={2 - i} aria-hidden="true" />
        ))}

      <section ref={sheetRef} className={styles.sheet} aria-labelledby="hero-heading">
        {header}
        <div className={styles.formMeta}>
          <dl className={styles.fieldRow}>
            <div>
              <dt>Job</dt>
              <dd className={styles.entry}>2210 Maple St. remodel</dd>
            </div>
            <div>
              <dt>Client</dt>
              <dd>
                <Field cell={{ text: 'Dana Whitfield', hiddenOn: ['vendor'] }} copy={copy} className={styles.entry} />
              </dd>
            </div>
            <div>
              <dt>Est. margin</dt>
              <dd>
                <Field cell={{ text: '18.5%', hiddenOn: ['vendor', 'client'] }} copy={copy} className={styles.entry} />
              </dd>
            </div>
            <div>
              <dt>Purchase order</dt>
              <dd className={styles.serial}>No. 001042</dd>
            </div>
          </dl>
        </div>

        <div className={styles.description}>
          <span className={styles.fieldLabel}>Description of work</span>
          <h1 id="hero-heading" className={styles.entry}>
            Know what every sub on every job is waiting on.
          </h1>
          <p className={`${styles.entry} ${styles.notes}`}>
            BuildFlo is a construction CRM for contractors who run jobs through subs and
            suppliers. Contracts, purchase orders, change orders, and lien releases stay filed
            on the job, and each sub and client sees only their own copy.
          </p>
        </div>

        <div className={styles.actions}>
          <a href="mailto:info@buildfloapp.com?subject=BuildFlo%20for%20our%20jobs" className={styles.primaryButton}>
            <Mail aria-hidden="true" />
            Email us
          </a>
          <Link href="/register" className={styles.secondaryButton}>Start free trial</Link>
        </div>

        <fieldset className={styles.copyPicker}>
          <legend>Show the</legend>
          {copies.map((c) => (
            <label key={c.id} data-paper={c.id}>
              <input
                type="radio"
                name="copy"
                value={c.id}
                checked={copy === c.id}
                onChange={() => pickCopy(c.id)}
              />
              <span>
                <strong>{c.paper}</strong> {c.reader}<span className={styles.copyWord}> copy</span>
              </span>
            </label>
          ))}
        </fieldset>

        <table className={styles.lineItems}>
          <caption className={styles.srOnly}>
            Example paper trail for one job, as shown on the {current.reader} copy
          </caption>
          <thead>
            <tr>
              <th scope="col">Document</th>
              <th scope="col">Vendor</th>
              <th scope="col">Work</th>
              <th scope="col">Status</th>
              <th scope="col" className={styles.amountCol}>Amount</th>
            </tr>
          </thead>
          <tbody>
            {lineItems.map((item) => (
              <tr key={item.doc.text}>
                <th scope="row" data-label="Document">
                  <Field cell={item.doc} copy={copy} className={styles.entry} />
                </th>
                <td data-label="Vendor">
                  <Field cell={item.vendor} copy={copy} className={styles.entry} />
                </td>
                <td data-label="Work">
                  <Field cell={item.work} copy={copy} className={styles.entry} />
                </td>
                <td data-label="Status">
                  <Field
                    cell={item.status}
                    copy={copy}
                    className={item.status.needsYou ? styles.needsYou : styles.entry}
                  />
                </td>
                <td data-label="Amount" className={styles.amountCol}>
                  <Field cell={item.amount} copy={copy} className={styles.entry} />
                </td>
              </tr>
            ))}
          </tbody>
        </table>

        <p className={styles.finePrint}>
          Sample form. The job, names, and amounts are made up to show how BuildFlo works.
        </p>
      </section>
    </div>
  )
}
