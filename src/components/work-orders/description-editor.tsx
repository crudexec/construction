'use client'

import { createElement, useLayoutEffect, useRef } from 'react'
import { Bold, Italic, Underline, List, ListOrdered, IndentIncrease, IndentDecrease } from 'lucide-react'
import { isFormatTag, type DescriptionDocument, type DescriptionNode } from '@/lib/work-orders/description'

const textStyle = 'whitespace-pre-wrap break-words text-base leading-7 text-gray-900 [&_ul]:list-disc [&_ol]:list-decimal [&_ol]:pl-7 [&_ul]:pl-7 [&_blockquote]:pl-7'

function renderNode(node: DescriptionNode, key: number): React.ReactNode {
  return typeof node === 'string' ? node : createElement(node.tag, { key }, ...node.children.map(renderNode))
}

export function WorkOrderDescription({ value }: { value: DescriptionDocument }) {
  return <div className={textStyle}>{value.map(renderNode)}</div>
}

function makeNode(node: DescriptionNode): Node {
  if (typeof node === 'string') return document.createTextNode(node)
  const element = document.createElement(node.tag)
  element.append(...node.children.map(makeNode))
  return element
}

function readNode(node: Node): DescriptionDocument {
  if (node.nodeType === Node.TEXT_NODE) return [node.textContent ?? '']
  if (!(node instanceof HTMLElement)) return []
  let children = Array.from(node.childNodes).flatMap(readNode)
  const tag = node.tagName.toLowerCase()
  // WebKit and Chromium sometimes express keyboard formatting as inline CSS.
  if (node.style.fontStyle === 'italic') children = [{ tag: 'em', children }]
  if (node.style.fontWeight === 'bold' || Number(node.style.fontWeight) >= 600) children = [{ tag: 'strong', children }]
  if (node.style.textDecorationLine.includes('underline')) children = [{ tag: 'u', children }]
  const canonical = tag === 'b' ? 'strong' : tag === 'i' ? 'em' : tag
  return isFormatTag(canonical) ? [{ tag: canonical, children }] : children
}

const commands = [
  { label: 'Bold', command: 'bold', Icon: Bold },
  { label: 'Italic', command: 'italic', Icon: Italic },
  { label: 'Underline', command: 'underline', Icon: Underline },
  { label: 'Bulleted list', command: 'insertUnorderedList', Icon: List },
  { label: 'Numbered list', command: 'insertOrderedList', Icon: ListOrdered },
  { label: 'Indent', command: 'indent', Icon: IndentIncrease },
  { label: 'Outdent', command: 'outdent', Icon: IndentDecrease }
]

export function DescriptionEditor({ initial, onChange, disabled }: {
  initial: DescriptionDocument
  disabled: boolean
  onChange: (value: DescriptionDocument) => void
}) {
  const editor = useRef<HTMLDivElement>(null)
  const initialValue = useRef(initial)
  useLayoutEffect(() => {
    editor.current?.replaceChildren(...initialValue.current.map(makeNode))
  }, [])

  function publish() {
    if (editor.current) onChange(Array.from(editor.current.childNodes).flatMap(readNode))
  }
  function format(command: string) {
    editor.current?.focus()
    document.execCommand(command)
    publish()
  }
  return <div className="rounded-md border border-gray-300 bg-white focus-within:border-primary-600">
    <div role="group" aria-label="Description formatting" className="flex flex-wrap gap-1 border-b border-gray-200 px-2 py-1">
      {commands.map(({ label, command, Icon }) => <button key={command} type="button" title={label} aria-label={label}
        className="rounded p-2 text-gray-700 hover:bg-gray-100 focus-visible:ring-2 focus-visible:ring-primary-600"
        onMouseDown={event => event.preventDefault()} onClick={() => format(command)}><Icon size={17} /></button>)}
    </div>
    <div ref={editor} role="textbox" aria-labelledby="order-description-label" aria-multiline="true"
      contentEditable={!disabled} suppressContentEditableWarning className={`${textStyle} min-h-32 px-3 py-2 outline-none`}
      onInput={publish}
      onPaste={event => {
        event.preventDefault()
        document.execCommand('insertText', false, event.clipboardData.getData('text/plain'))
      }}
      onDrop={event => event.preventDefault()}
      onKeyDown={event => {
        if (event.key === 'Escape') {
          event.preventDefault()
          event.stopPropagation()
          editor.current?.blur()
          return
        }
        if (event.key !== 'Tab' || event.ctrlKey || event.altKey || event.metaKey) return
        event.preventDefault()
        format(event.shiftKey ? 'outdent' : 'indent')
      }} />
  </div>
}
