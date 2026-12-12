import rough from 'roughjs/bundled/rough.esm.js'

const NS = 'http://www.w3.org/2000/svg'

export function createSketch(svg: SVGSVGElement, seed = 11) {
  const rc = rough.svg(svg)
  let currentSeed = seed

  const opts = (extra: Record<string, unknown> = {}) => ({
    roughness: 1.15,
    bowing: 1.5,
    strokeWidth: 1.6,
    seed: currentSeed++,
    ...extra,
  })

  const add = (parent: SVGElement, node: SVGElement, cls: string) => {
    node.setAttribute('class', cls)
    parent.appendChild(node)
  }

  const rect = (
    parent: SVGElement,
    x: number,
    y: number,
    w: number,
    h: number,
    cls = 'ink',
    extra: Record<string, unknown> = {},
  ) => add(parent, rc.rectangle(x, y, w, h, opts(extra)) as unknown as SVGElement, cls)

  const line = (
    parent: SVGElement,
    x1: number,
    y1: number,
    x2: number,
    y2: number,
    cls = 'ink',
  ) => add(parent, rc.line(x1, y1, x2, y2, opts()) as unknown as SVGElement, cls)

  const circle = (
    parent: SVGElement,
    x: number,
    y: number,
    d: number,
    cls = 'ink',
  ) => add(parent, rc.circle(x, y, d, opts()) as unknown as SVGElement, cls)

  const ellipse = (
    parent: SVGElement,
    x: number,
    y: number,
    rx: number,
    ry: number,
    cls = 'ink',
  ) => add(parent, rc.ellipse(x, y, rx * 2, ry * 2, opts()) as unknown as SVGElement, cls)

  const path = (
    parent: SVGElement,
    d: string,
    cls = 'ink',
    extra: Record<string, unknown> = {},
  ) => add(parent, rc.path(d, opts(extra)) as unknown as SVGElement, cls)

  const text = (
    parent: SVGElement,
    x: number,
    y: number,
    value: string,
    cls = 'lbl',
    anchor = 'start',
  ) => {
    const node = document.createElementNS(NS, 'text')
    node.setAttribute('x', String(x))
    node.setAttribute('y', String(y))
    node.setAttribute('class', cls)
    if (anchor !== 'start')
      node.setAttribute('text-anchor', anchor)
    node.textContent = value
    parent.appendChild(node)
  }

  const arrow = (
    parent: SVGElement,
    x1: number,
    y1: number,
    x2: number,
    y2: number,
    cls = 'ink',
  ) => {
    line(parent, x1, y1, x2, y2, cls)
    const angle = Math.atan2(y2 - y1, x2 - x1)
    const length = 9
    const spread = Math.PI / 6
    line(
      parent,
      x2,
      y2,
      x2 - length * Math.cos(angle - spread),
      y2 - length * Math.sin(angle - spread),
      cls,
    )
    line(
      parent,
      x2,
      y2,
      x2 - length * Math.cos(angle + spread),
      y2 - length * Math.sin(angle + spread),
      cls,
    )
  }

  return { rect, line, circle, ellipse, path, text, arrow }
}
