<script setup lang="ts">
// Single-node cluster sketch, built up in layers through Stage 0:
// 0 = fresh cluster + developer, 1 = + app pod, 2 = + colleague via NodePort.
// The newest layer is drawn in the accent colour, everything older in ink.
import { onMounted, ref, watch } from 'vue'
import { createSketch } from './rough'

const props = withDefaults(defineProps<{ step?: number }>(), { step: 0 })

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
const W = 520
const H = 400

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

function person(sketch: ReturnType<typeof createSketch>, g: SVGElement, x: number, y: number) {
  sketch.circle(g, x, y, 34)
  sketch.path(g, `M${x - 22},${y + 78} C${x - 22},${y + 22} ${x + 22},${y + 22} ${x + 22},${y + 78}`)
}

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 41)

  // Layer 0: node, API server, kubelet, registries, developer with cert.
  const base = layer(svg, 0)
  sketch.rect(base, 230, 150, 120, 220)
  paperCircle(base, 236, 150, 32)
  sketch.circle(base, 236, 150, 64)
  sketch.text(base, 236, 155, 'API', 'lbl', 'middle')
  sketch.rect(base, 250, 196, 86, 22, 'dashed')
  sketch.text(base, 293, 211, 'kubelet', 'sub', 'middle')
  sketch.path(base, 'M402,92 C392,70 420,52 440,64 C452,42 492,44 498,70 C520,72 522,102 500,108 C504,128 470,134 458,120 C440,136 404,128 410,108 C392,106 390,94 402,92 Z')
  sketch.text(base, 456, 86, 'public', 'sub', 'middle')
  sketch.text(base, 456, 101, 'registries', 'sub', 'middle')
  sketch.arrow(base, 338, 204, 404, 126)
  sketch.text(base, 382, 190, 'pull images', 'sub')
  person(sketch, base, 62, 190)
  sketch.text(base, 62, 290, 'developer', 'sub', 'middle')
  sketch.rect(base, 108, 148, 40, 28)
  sketch.text(base, 128, 166, 'cert', 'sub mono', 'middle')
  sketch.path(base, 'M92,236 C130,200 160,170 200,156')
  sketch.arrow(base, 190, 160, 202, 155)

  // Layer 1: the app pod.
  if (props.step >= 1) {
    const app = layer(svg, 1)
    sketch.ellipse(app, 290, 300, 36, 20)
    sketch.text(app, 290, 305, 'app', 'lbl', 'middle')
  }

  // Layer 2: a colleague reaches the app through a node port.
  if (props.step >= 2) {
    const peer = layer(svg, 2)
    sketch.rect(peer, 343, 292, 14, 16)
    sketch.text(peer, 368, 286, ':30080', 'sub mono')
    sketch.line(peer, 343, 300, 328, 300)
    person(sketch, peer, 456, 268)
    sketch.text(peer, 456, 368, 'colleague', 'sub', 'middle')
    sketch.path(peer, 'M430,330 C410,320 380,306 360,302')
    sketch.arrow(peer, 372, 304, 359, 301)
  }
}

onMounted(draw)
watch(() => props.step, draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg simple-cluster"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Single-node cluster with API server, kubelet and the people talking to it"
  />
</template>

<style>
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

.rough-svg.simple-cluster .dashed path {
  stroke-dasharray: 4 5;
}

.rough-svg.simple-cluster .paper {
  fill: var(--deck-paper);
}
</style>
