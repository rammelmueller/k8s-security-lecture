<script setup lang="ts">
// Single-node cluster sketch, built up in layers through Stage 0:
// 0 = fresh cluster + developer, 1 = + app pod, 2 = + colleague via NodePort,
// 3 = cluster grows: second node, more apps, second developer (no colleague).
// namespaces = draw dashed namespace boxes around the deployed apps.
// The newest layer is drawn in the accent colour, everything older in ink.
import { computed, onMounted, ref, watch } from 'vue'
import { createSketch } from './rough'

const props = withDefaults(defineProps<{ step?: number; namespaces?: boolean }>(), { step: 0, namespaces: false })

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
// Cropped to the drawing; step 3 grows up (second developer) and right (node 2).
const viewBox = computed(() => props.step >= 3 ? '22 14 578 356' : '0 112 520 260')

function layer(svg: SVGSVGElement, n: number) {
  const g = document.createElementNS(NS, 'g')
  g.setAttribute('class', n > 0 && n === props.step ? 'layer is-new' : 'layer')
  svg.appendChild(g)
  return g
}

function paperCircle(parent: SVGElement, cx: number, cy: number, r: number) {
  const c = document.createElementNS(NS, 'circle')
  for (const [k, v] of Object.entries({ cx, cy, r, class: 'paper' }))
    c.setAttribute(k, String(v))
  parent.appendChild(c)
}

// Head + rounded shoulders, same proportions as the overview map.
function person(sketch: ReturnType<typeof createSketch>, g: SVGElement, x: number, y: number) {
  sketch.circle(g, x, y, 22)
  sketch.path(g, `M ${x - 13} ${y + 50} C ${x - 14} ${y + 18}, ${x + 14} ${y + 18}, ${x + 13} ${y + 50}`)
}

// Same cloud outline as the overview map's "Internet".
function cloud(sketch: ReturnType<typeof createSketch>, g: SVGElement, cx: number, cy: number) {
  sketch.path(g, `M ${cx - 52} ${cy + 18}
     C ${cx - 78} ${cy + 18}, ${cx - 74} ${cy - 8}, ${cx - 50} ${cy - 8}
     C ${cx - 48} ${cy - 30}, ${cx - 14} ${cy - 32}, ${cx - 4} ${cy - 16}
     C ${cx + 8} ${cy - 34}, ${cx + 46} ${cy - 28}, ${cx + 44} ${cy - 6}
     C ${cx + 72} ${cy - 8}, ${cx + 74} ${cy + 18}, ${cx + 50} ${cy + 18} Z`)
}

// Node geometry, matching the overview map: open walls on a ground line.
const NODE_X = 250
const NODE_W = 140
const NODE_Y = 150
const BASE_Y = 360
const APP = { x: NODE_X + NODE_W / 2, y: 250 }

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 41)

  // Layer 0: node, API server, kubelet, registries, developer with cert.
  const base = layer(svg, 0)
  sketch.line(base, NODE_X, NODE_Y, NODE_X, BASE_Y, 'soft')
  sketch.line(base, NODE_X + NODE_W, NODE_Y, NODE_X + NODE_W, BASE_Y, 'soft')
  sketch.line(base, NODE_X + 8, NODE_Y, NODE_X + NODE_W - 8, NODE_Y, 'soft')
  sketch.line(base, NODE_X - 14, BASE_Y, NODE_X + NODE_W + 14, BASE_Y)
  sketch.text(base, NODE_X + NODE_W / 2 + 18, NODE_Y - 6, props.step >= 3 ? 'node 1' : 'node', 'sub', 'middle')

  paperCircle(base, NODE_X + 12, NODE_Y + 10, 31)
  sketch.circle(base, NODE_X + 12, NODE_Y + 10, 62)
  sketch.text(base, NODE_X + 12, NODE_Y + 8, 'API', 'title', 'middle')
  sketch.text(base, NODE_X + 12, NODE_Y + 22, 'server', 'sub', 'middle')

  const kx = APP.x - 37
  const ky = BASE_Y - 32
  sketch.rect(base, kx, ky, 74, 22, 'soft dashed')
  sketch.text(base, kx + 37, ky + 15, 'kubelet', 'sub', 'middle')

  // Registries sit left of the node, level with the kubelet.
  cloud(sketch, base, 105, ky + 11)
  sketch.text(base, 105, ky + 8, 'public', 'sub', 'middle')
  sketch.text(base, 105, ky + 22, 'registries', 'sub', 'middle')
  sketch.arrow(base, kx - 4, ky + 11, 184, ky + 11)
  sketch.text(base, 216, ky + 2, 'pull images', 'sub', 'middle')

  person(sketch, base, 62, 150)
  sketch.text(base, 62, 218, 'developer', 'sub', 'middle')
  sketch.rect(base, 134, 122, 40, 26)
  sketch.text(base, 154, 139, 'cert', 'sub mono', 'middle')
  sketch.path(base, 'M 86 178 C 130 150, 180 148, 226 158')
  sketch.arrow(base, 216, 157, 228, 159)

  // Namespace boxes around the deployed apps; drawn before the pods so the ellipses stay on top.
  if (props.namespaces && props.step >= 3) {
    const ns = document.createElementNS(NS, 'g')
    ns.setAttribute('class', 'namespaces')
    svg.appendChild(ns)

    const box = (cx: number, cy: number, w: number, h: number, label: string, labelY: number) => {
      sketch.rect(ns, cx - w / 2, cy - h / 2, w, h, 'ink dashed soft-fill')
      sketch.text(ns, cx, labelY, label, 'sub mono', 'middle')
    }

    box(APP.x, APP.y, 116, 64, 'ns: reservierung', APP.y - 38)
    box(NODE_X + NODE_W + 50 + NODE_W / 2, 200, 116, 56, 'ns: payment', 200 - 33)
    box(NODE_X + NODE_W + 50 + NODE_W / 2, 266, 116, 56, 'ns: zelte', 266 + 40)
  }

  // Layer 1: the app pod.
  if (props.step >= 1) {
    const app = layer(svg, 1)
    sketch.ellipse(app, APP.x, APP.y, props.namespaces ? 46 : 32, 20)
    sketch.text(app, APP.x, APP.y + 4, props.namespaces ? 'reservierung' : 'app', 'lbl', 'middle')
  }

  // Layer 2: a colleague reaches the app through a node port.
  if (props.step === 2) {
    const peer = layer(svg, 2)
    const px = NODE_X + NODE_W - 7
    sketch.rect(peer, px, APP.y - 8, 14, 16)
    sketch.text(peer, px + 22, APP.y - 14, ':30080', 'sub mono')
    sketch.line(peer, px, APP.y, APP.x + 32, APP.y)
    person(sketch, peer, 474, 236)
    sketch.text(peer, 474, 306, 'colleague', 'sub', 'middle')
    sketch.path(peer, `M 458 270 C 440 262, 420 254, ${px + 16} ${APP.y + 1}`)
    sketch.arrow(peer, px + 26, APP.y + 2, px + 15, APP.y + 1)
  }

  // Layer 3: the cluster grows — a second node with more apps, a second developer.
  if (props.step >= 3) {
    const grow = layer(svg, 3)
    const n2 = NODE_X + NODE_W + 50
    sketch.line(grow, n2, NODE_Y, n2, BASE_Y, 'soft')
    sketch.line(grow, n2 + NODE_W, NODE_Y, n2 + NODE_W, BASE_Y, 'soft')
    sketch.line(grow, n2 + 8, NODE_Y, n2 + NODE_W - 8, NODE_Y, 'soft')
    sketch.line(grow, n2 - 14, BASE_Y, n2 + NODE_W + 14, BASE_Y)
    sketch.text(grow, n2 + NODE_W / 2, NODE_Y - 6, 'node 2', 'sub', 'middle')

    const cx = n2 + NODE_W / 2
    sketch.rect(grow, cx - 37, BASE_Y - 32, 74, 22, 'soft dashed')
    sketch.text(grow, cx, BASE_Y - 17, 'kubelet', 'sub', 'middle')
    for (const [y, name] of [[200, 'payment'], [266, 'zelte']] as const) {
      sketch.ellipse(grow, cx, y, 36, 20)
      sketch.text(grow, cx, y + 4, name, 'lbl', 'middle')
    }

    person(sketch, grow, 150, 40)
    sketch.text(grow, 150, 108, 'developer 2', 'sub', 'middle')
    sketch.rect(grow, 176, 26, 40, 26)
    sketch.text(grow, 196, 43, 'cert', 'sub mono', 'middle')
    sketch.path(grow, `M 170 76 C 214 72, 248 90, ${NODE_X + 10} 124`)
    sketch.arrow(grow, NODE_X + 7, 114, NODE_X + 10, 127)
  }
}

onMounted(draw)
watch(() => props.step, draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg simple-cluster"
    :class="{ 'is-wide': props.step >= 3 }"
    :viewBox="viewBox"
    role="img"
    aria-label="Single-node cluster with API server, kubelet and the people talking to it"
  />
</template>

<style>
/* The column runs down behind the footer; lift the sketch to the visual middle. */
.rough-svg.simple-cluster {
  margin-bottom: 3.5rem;
}

/* The two-node sketch fills its column; keep clear of the text beside it. */
.rough-svg.simple-cluster.is-wide {
  width: calc(100% - 2.5rem);
}

.rough-svg.simple-cluster .layer path {
  fill: none;
  stroke: var(--deck-ink);
  stroke-linecap: round;
}

.rough-svg.simple-cluster .layer text {
  fill: var(--deck-ink);
}

.rough-svg.simple-cluster .layer.is-new path {
  stroke: var(--deck-accent);
}

.rough-svg.simple-cluster .layer.is-new text {
  fill: var(--deck-accent);
}

.rough-svg.simple-cluster .soft path {
  opacity: 0.45;
}

.rough-svg.simple-cluster .dashed path {
  stroke-dasharray: 5 6;
}

.rough-svg.simple-cluster .title {
  font-size: 14px;
  font-weight: 600;
}

.rough-svg.simple-cluster .paper {
  fill: var(--deck-paper);
}
</style>
