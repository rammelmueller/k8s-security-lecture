<script setup lang="ts">
// Attack chain that, when `morphed`, slides its boxes onto a sketch of the
// cluster map: the specific incident becomes the general attack surface.
import { onMounted, ref } from 'vue'
import { BOX_H, BOX_W, STEPS, ZONES, boxLeft } from './attack-chain'
import { createSketch } from './rough'

defineProps<{ morphed?: boolean }>()

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
const W = 960
const H = 467
const ROW_Y = 180
const SCALE = 0.75
// Map position (box centre) per step, in the flow of the attack:
// Internet → worker A → its VM's metadata → back into worker A → API server
// on the control plane → a pod on worker B.
const TARGETS: [number, number][] = [
  [200, 130], // SSRF → pod on worker node A
  [200, 405], // Metadata API → cloud metadata service of that VM
  [335, 255], // Node credentials → worker node A's kubelet identity
  [535, 150], // List pods → API server
  [535, 260], // Read Secret → API server
  [787, 150], // exec → root → any pod, here on worker node B
]

function group(parent: SVGElement, cls: string) {
  const g = document.createElementNS(NS, 'g')
  g.setAttribute('class', cls)
  parent.appendChild(g)
  return g
}

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 23)

  // Map backdrop, drawn first so boxes sit on top.
  const map = group(svg, 'map-only')
  sketch.rect(map, 120, 20, 795, 320, 'ink-soft dashed')
  sketch.text(map, 132, 38, 'CLUSTER', 'zone')
  sketch.rect(map, 135, 52, 265, 273, 'ink-soft')
  sketch.text(map, 145, 70, 'worker node A (VM)', 'sub')
  sketch.rect(map, 420, 52, 230, 273, 'ink-soft')
  sketch.text(map, 430, 70, 'control-plane node', 'sub')
  sketch.rect(map, 440, 80, 190, 235, 'ink-soft dashed')
  sketch.text(map, 452, 96, 'API SERVER', 'zone')
  sketch.rect(map, 670, 52, 230, 273, 'ink-soft')
  sketch.text(map, 680, 70, 'worker node B (VM)', 'sub')
  sketch.rect(map, 120, 352, 795, 105, 'ink-soft dashed')
  sketch.text(map, 903, 370, 'CLOUD PROVIDER', 'zone', 'end')
  sketch.text(map, 262, 402, 'metadata service', 'sub')
  sketch.text(map, 262, 418, 'answers each VM', 'sub')
  sketch.path(map, 'M26,148 C8,148 10,122 30,124 C32,106 60,104 68,118 C80,108 102,118 96,134 C110,136 108,152 92,150 Z', 'ink-soft')
  sketch.text(map, 58, 140, 'Internet', 'sub', 'middle')

  // Who accessed what, from where: the attack path between the boxes.
  const lines = group(svg, 'map-lines')
  sketch.arrow(lines, 104, 130, 143, 130, 'ink-danger')
  sketch.arrow(lines, 200, 172, 200, 362, 'ink-danger')
  sketch.text(lines, 206, 200, 'HTTP, no header', 'sub danger')
  sketch.arrow(lines, 242, 364, 320, 298, 'ink-danger')
  sketch.text(lines, 282, 320, 'kube-env', 'sub danger', 'end')
  sketch.arrow(lines, 390, 248, 480, 176, 'ink-danger')
  sketch.text(lines, 414, 206, 'as node A', 'sub danger', 'end')
  sketch.arrow(lines, 535, 192, 535, 218, 'ink-danger')
  sketch.arrow(lines, 590, 250, 756, 192, 'ink-danger')
  sketch.text(lines, 676, 240, 'exec with', 'sub danger')
  sketch.text(lines, 676, 254, 'stolen token', 'sub danger')

  // Row-only scaffolding: zone brackets and arrows between boxes.
  const row = group(svg, 'row-only')
  ZONES.forEach(([label, from, to]) => {
    const x1 = boxLeft(from) + 4
    const x2 = boxLeft(to) + BOX_W - 4
    const y = ROW_Y - 22
    sketch.line(row, x1, y, x2, y, 'ink-zone')
    sketch.line(row, x1, y, x1, y + 8, 'ink-zone')
    sketch.line(row, x2, y, x2, y + 8, 'ink-zone')
    sketch.text(row, (x1 + x2) / 2, y - 10, label, 'zone mono', 'middle')
  })
  STEPS.slice(0, -1).forEach((_, i) => {
    const x = boxLeft(i) + BOX_W
    sketch.arrow(row, x + 2, ROW_Y + BOX_H / 2, x + 14, ROW_Y + BOX_H / 2)
  })

  // Boxes: each in its own group so CSS can move it.
  STEPS.forEach(([title, sub, why], index) => {
    const x = boxLeft(index)
    const y = ROW_Y
    const isGoal = index === STEPS.length - 1
    const [tx, ty] = TARGETS[index]
    const dx = tx - (x + BOX_W / 2)
    const dy = ty - (y + BOX_H / 2)

    const g = group(svg, 'mstep')
    g.setAttribute('style', `--to: translate(${dx}px, ${dy}px) scale(${SCALE}); transition-delay: ${index * 70}ms`)

    const paper = document.createElementNS(NS, 'rect')
    for (const [k, v] of Object.entries({ x, y, width: BOX_W, height: BOX_H, class: 'paper' }))
      paper.setAttribute(k, String(v))
    g.appendChild(paper)

    sketch.rect(g, x, y, BOX_W, BOX_H, isGoal ? 'ink-danger' : 'ink')
    const tone = isGoal ? ' danger' : ''
    sketch.text(g, x + 12, y + 20, String(index + 1).padStart(2, '0'), `step mono${tone}`)
    sketch.text(g, x + BOX_W / 2, y + 48, title, `lbl${tone}`, 'middle')
    sketch.text(g, x + BOX_W / 2, y + 66, sub, 'sub mono', 'middle')
    sketch.text(g, x + BOX_W / 2, y + 86, why, 'why', 'middle')
  })
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg chain-morph"
    :class="{ 'is-morphed': morphed }"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Attack chain from SSRF to root, mapped onto the cluster"
  />
</template>

<style>
.chain-morph .mstep {
  transform-box: fill-box;
  transform-origin: center;
  transition: transform 900ms cubic-bezier(0.6, 0, 0.2, 1);
}

.chain-morph.is-morphed .mstep {
  transform: var(--to);
}

.chain-morph .paper {
  fill: var(--deck-paper);
}

.chain-morph .row-only {
  transition: opacity 300ms ease;
}

.chain-morph.is-morphed .row-only {
  opacity: 0;
}

.chain-morph .map-only {
  opacity: 0;
  transition: opacity 500ms ease;
}

.chain-morph.is-morphed .map-only {
  opacity: 1;
  transition-delay: 400ms;
}

.chain-morph .map-lines {
  opacity: 0;
  transition: opacity 400ms ease;
}

.chain-morph.is-morphed .map-lines {
  opacity: 1;
  transition-delay: 1200ms;
}

/* Map backdrop stays quiet: grey ink, so the boxes carry the colour. */
.chain-morph .map-only path {
  stroke: var(--deck-muted);
  opacity: 0.6;
}

.chain-morph .map-only text {
  fill: var(--deck-muted);
}
</style>
