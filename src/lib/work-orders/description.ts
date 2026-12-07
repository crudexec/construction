// The stored document contains text and formatting only. Legacy descriptions
// stay plain text, including any angle brackets in imported service notes.
export const formatTags = ['p', 'div', 'br', 'strong', 'em', 'u', 'ul', 'ol', 'li', 'blockquote'] as const
export type FormatTag = typeof formatTags[number]
export type DescriptionNode = string | { tag: FormatTag; children: DescriptionNode[] }
export type DescriptionDocument = DescriptionNode[]

export function isFormatTag(tag: unknown): tag is FormatTag {
  return formatTags.some(allowed => allowed === tag)
}

export function isDescriptionDocument(value: unknown, depth = 0): value is DescriptionDocument {
  return depth < 64 && Array.isArray(value) && value.every(node =>
    typeof node === 'string' || (
      node && typeof node === 'object' && Object.keys(node).length === 2 &&
      isFormatTag(node.tag) && isDescriptionDocument(node.children, depth + 1) &&
      (node.tag !== 'br' || node.children.length === 0)
    )
  )
}

export function descriptionText(nodes: DescriptionDocument): string {
  return nodes.map(node => {
    if (typeof node === 'string') return node
    if (node.tag === 'br') return '\n'
    const text = descriptionText(node.children)
    return ['div', 'p', 'li', 'blockquote', 'ol', 'ul'].includes(node.tag) ? '\n' + text + '\n' : text
  }).join('')
}
