<script setup lang="ts">
import rough from 'roughjs/bundled/rough.esm.js'
import { onMounted, ref, watch } from 'vue'

const props = withDefaults(defineProps<{ active?: string[] }>(), {
  active: () => [],
})

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
const W = 960
const H = 420

// Highlightable areas. `frame` (the node outlines) is structure and never dims.
const AREAS = [
  'cross',
  'access',
  'tenancy',
  'control',
  'admission',
  'network',
  'runtime',
  'host',
  'metadata',
  'supply',
]

// Three nodes: control-plane node + two workers.
const NODE_Y = 150
const NODE_H = 172
const NODE_W = 140
const NODES = [180, 370, 560]
const BASE_Y = NODE_Y + NODE_H

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const rc = rough.svg(svg)
  const groups = new Map<string, SVGGElement>()
  let seed = 11

  const addGroup = (name: string, cls: string) => {
    const g = document.createElementNS(NS, 'g')
    g.setAttribute('class', cls)
    svg.appendChild(g)
    groups.set(name, g)
  }

  addGroup('frame', 'area frame')
  for (const area of AREAS) {
    const state = props.active.length
      ? (props.active.includes(area) ? 'is-active' : 'is-dim')
      : ''
    addGroup(area, `area ${state}`.trim())
  }

  const group = (area: string) => groups.get(area)!
  const opts = (extra: Record<string, unknown> = {}) => ({
    roughness: 1.15,
    bowing: 1.5,
    strokeWidth: 1.6,
    seed: seed++,
    ...extra,
  })

  const shape = (area: string, node: SVGElement, cls = 'ink') => {
    node.setAttribute('class', cls)
    group(area).appendChild(node)
  }

  const rect = (area: string, x: number, y: number, w: number, h: number, cls = 'ink') =>
    shape(area, rc.rectangle(x, y, w, h, opts()) as unknown as SVGElement, cls)

  const line = (area: string, x1: number, y1: number, x2: number, y2: number, cls = 'ink') =>
    shape(area, rc.line(x1, y1, x2, y2, opts()) as unknown as SVGElement, cls)

  const circle = (area: string, x: number, y: number, d: number, cls = 'ink') =>
    shape(area, rc.circle(x, y, d, opts()) as unknown as SVGElement, cls)

  const ellipse = (area: string, x: number, y: number, rx: number, ry: number, cls = 'ink') =>
    shape(area, rc.ellipse(x, y, rx * 2, ry * 2, opts()) as unknown as SVGElement, cls)

  // Plain filled disc that hides frame lines behind a shape.
  const paper = (area: string, x: number, y: number, r: number) => {
    const node = document.createElementNS(NS, 'circle')
    node.setAttribute('cx', String(x))
    node.setAttribute('cy', String(y))
    node.setAttribute('r', String(r))
    node.setAttribute('class', 'paper')
    group(area).appendChild(node)
  }

  const path = (area: string, d: string, cls = 'ink') =>
    shape(area, rc.path(d, opts()) as unknown as SVGElement, cls)

  const arc = (
    area: string,
    x: number,
    y: number,
    w: number,
    h: number,
    start: number,
    stop: number,
    cls = 'ink',
  ) => shape(area, rc.arc(x, y, w, h, start, stop, false, opts()) as unknown as SVGElement, cls)

  const text = (
    area: string,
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
    group(area).appendChild(node)
  }

  const arrow = (
    area: string,
    x1: number,
    y1: number,
    x2: number,
    y2: number,
    cls = 'ink',
  ) => {
    line(area, x1, y1, x2, y2, cls)
    const angle = Math.atan2(y2 - y1, x2 - x1)
    const length = 10
    const spread = Math.PI / 6
    for (const side of [-1, 1]) {
      line(
        area,
        x2,
        y2,
        x2 - length * Math.cos(angle + side * spread),
        y2 - length * Math.sin(angle + side * spread),
        cls,
      )
    }
  }

  // Head + rounded shoulders, as in the hand sketch.
  const person = (area: string, x: number, y: number) => {
    circle(area, x, y, 22)
    path(area, `M ${x - 13} ${y + 50} C ${x - 14} ${y + 18}, ${x + 14} ${y + 18}, ${x + 13} ${y + 50}`)
  }

  // ── Frame: the three nodes ─────────────────────────────────────────────
  NODES.forEach((x) => {
    line('frame', x, NODE_Y, x, BASE_Y, 'ink-soft')
    line('frame', x + NODE_W, NODE_Y, x + NODE_W, BASE_Y, 'ink-soft')
    line('frame', x + 8, NODE_Y, x + NODE_W - 8, NODE_Y, 'ink-soft')
  })
  text('frame', 272, 144, 'control-plane node', 'sub', 'middle')
  text('frame', NODES[1] + NODE_W / 2, 144, 'worker node', 'sub', 'middle')
  text('frame', NODES[2] + NODE_W / 2, 144, 'worker node', 'sub', 'middle')

  // ── Cross-cutting: everything cluster-wide ──────────────────────────────
  rect('cross', 150, 122, 580, 238, 'ink-soft dashed')
  text('cross', 492, 352, 'cluster-wide: secrets · audit logs · encryption', 'sub')

  // ── Host / OS: the ground the nodes stand on ────────────────────────────
  NODES.forEach((x) => line('host', x - 14, BASE_Y, x + NODE_W + 14, BASE_Y))
  path('host', `M 112 368 C 150 362, 205 350, 226 ${BASE_Y + 3}`)
  text('host', 30, 384, 'Host / OS', 'title')
  text('host', 30, 400, 'kernel · node hardening', 'sub')

  // ── Control plane (left node) ───────────────────────────────────────────
  rect('control', 198, 210, 110, 102, 'ink-soft dashed')
  text('control', 253, 240, 'scheduler', 'sub', 'middle')
  text('control', 253, 260, 'controllers', 'sub', 'middle')
  text('control', 253, 280, 'etcd', 'sub', 'middle')
  paper('control', 192, 160, 31)
  circle('control', 192, 160, 62)
  text('control', 192, 158, 'API', 'title', 'middle')
  text('control', 192, 172, 'server', 'sub', 'middle')
  text('control', 30, 158, 'Control plane', 'title')
  text('control', 30, 174, 'the brain: all state,', 'sub')
  text('control', 30, 189, 'every request', 'sub')

  // ── Admission: hangs directly off the API server ────────────────────────
  rect('admission', 214, 180, 82, 22)
  text('admission', 255, 195, 'admission', 'lbl', 'middle')

  // ── Access management + multi-tenancy (the people) ──────────────────────
  path('access', 'M 206 130 C 228 92, 262 62, 300 44')
  person('access', 335, 18)
  text('access', 335, 92, 'Access management', 'title', 'middle')
  text('access', 335, 108, 'humans + workloads · RBAC', 'sub', 'middle')

  ;[432, 470, 508, 546].forEach(x => person('tenancy', x, 18))
  text('tenancy', 489, 92, '+ Multi-tenancy', 'title', 'middle')
  text('tenancy', 489, 108, 'teams · namespaces · quotas', 'sub', 'middle')

  // ── Networking (middle node → right node, ingress to the outside) ───────
  const pod2 = { x: 420, y: 268 }
  const pod3 = { x: 618, y: 192 }
  ellipse('network', pod2.x, pod2.y, 22, 15)
  text('network', pod2.x, pod2.y + 4, 'pod', 'sub', 'middle')
  line('network', pod2.x + 20, pod2.y - 7, pod3.x - 30, pod3.y + 9)
  text('network', 380, 176, 'Networking', 'title')
  text('network', 380, 192, 'CNI · NetworkPolicy', 'sub')
  ellipse('network', 432, BASE_Y - 8, 22, 9)
  text('network', 414, 340, 'Ingress / HTTPRoute', 'sub', 'end')
  path('network', `M 422 ${pod2.y + 15} C 426 290, 430 300, 432 ${BASE_Y - 16}`, 'ink-soft')
  path('network', `M 442 ${BASE_Y} C 452 336, 462 350, 470 366`)

  // ── Runtime / pod security (right node) ─────────────────────────────────
  ellipse('runtime', pod3.x, pod3.y, 32, 20)
  text('runtime', pod3.x, pod3.y + 4, 'pod', 'sub', 'middle')
  line('runtime', pod3.x + 32, pod3.y, 736, pod3.y)
  text('runtime', 744, 188, 'Runtime', 'title')
  text('runtime', 744, 204, '+ pod security', 'lbl')
  text('runtime', 744, 220, 'securityContext · PSA · seccomp', 'sub')
  rect('runtime', 590, 290, 74, 22, 'ink-soft dashed')
  text('runtime', 627, 305, 'kubelet', 'sub', 'middle')

  // ── Cloud: internet + cloud provider (metadata API) ─────────────────────
  const cx = 480
  const cy = 390
  path(
    'metadata',
    `M ${cx - 52} ${cy + 18}
     C ${cx - 78} ${cy + 18}, ${cx - 74} ${cy - 8}, ${cx - 50} ${cy - 8}
     C ${cx - 48} ${cy - 30}, ${cx - 14} ${cy - 32}, ${cx - 4} ${cy - 16}
     C ${cx + 8} ${cy - 34}, ${cx + 46} ${cy - 28}, ${cx + 44} ${cy - 6}
     C ${cx + 72} ${cy - 8}, ${cx + 74} ${cy + 18}, ${cx + 50} ${cy + 18} Z`,
  )
  text('metadata', cx, cy + 6, 'Cloud / internet', 'lbl', 'middle')
  text('metadata', cx + 84, cy - 2, 'metadata API', 'sub')
  text('metadata', cx + 84, cy + 13, '169.254.169.254', 'sub mono danger')

  // ── Registry + supply chain (the bucket) ────────────────────────────────
  const rx = 872
  const top = 310
  const bottom = 390
  ellipse('supply', rx, top, 78, 11)
  line('supply', rx - 78, top, rx - 74, bottom)
  line('supply', rx + 78, top, rx + 74, bottom)
  arc('supply', rx, bottom, 148, 20, 0, Math.PI)
  text('supply', rx, 346, 'Registry', 'title', 'middle')
  text('supply', rx, 362, '+ supply chain', 'lbl', 'middle')
  text('supply', rx, 379, 'signing · scanning · SBOM', 'sub', 'middle')
  arrow('supply', 712, 246, 788, 298)
  arrow('supply', 668, 302, 786, 338)
}

onMounted(draw)
watch(() => props.active, draw, { deep: true })
</script>

<template>
  <svg
    ref="svgEl"
    class="k8s-overview"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Sketch map of the Kubernetes security surface"
  />
</template>

<style>
.k8s-overview {
  display: block;
  width: 100%;
  height: auto;
  overflow: visible;
}

.k8s-overview text {
  fill: var(--deck-accent);
  font-family: var(--deck-font-body);
}

.k8s-overview .title {
  font-size: 14px;
  font-weight: 600;
}

.k8s-overview .lbl {
  font-size: 12px;
  font-weight: 500;
}

.k8s-overview .sub {
  font-size: 10.5px;
  font-weight: 300;
  opacity: 0.82;
}

.k8s-overview .paper {
  fill: var(--deck-paper);
  stroke: none;
}

.k8s-overview .mono {
  font-family: var(--deck-font-mono);
}

.k8s-overview .danger {
  fill: var(--deck-danger);
  opacity: 1;
}

.k8s-overview .ink path {
  fill: none;
  stroke: var(--deck-accent);
  stroke-linecap: round;
}

.k8s-overview .ink-soft path {
  fill: none;
  stroke: var(--deck-accent);
  stroke-linecap: round;
  opacity: 0.55;
}

.k8s-overview .ink-danger path {
  fill: none;
  stroke: var(--deck-danger);
  stroke-linecap: round;
}

.k8s-overview .dashed path {
  stroke-dasharray: 5 6;
}

.k8s-overview .area {
  transition: opacity 0.2s ease;
}

.k8s-overview .area.is-dim {
  opacity: 0.18;
}
</style>
