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
// Horizontal offset that centres the map sketch in the viewBox.
const OX = 64

// Map position (box centre) per step, matching the overview map areas.
const TARGETS: [number, number][] = [
  [470, 150], // SSRF → app pod behind the ingress
  [75, 255], // Metadata API → host / OS
  [700, 248], // Node credentials → kubelet
  [250, 130], // List pods → API server
  [260, 358], // Read Secret → cluster-wide secrets
  [700, 140], // exec → root → runtime pod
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
  map.setAttribute('transform', `translate(${OX} 0)`)
  sketch.rect(map, 150, 30, 660, 380, 'ink-soft dashed')
  for (const [x, label] of [[170, 'control-plane node'], [380, 'worker node'], [610, 'worker node']] as [number, string][]) {
    sketch.rect(map, x, 62, 180, 238, 'ink-soft')
    sketch.text(map, x + 90, 54, label, 'sub', 'middle')
  }
  sketch.text(map, 322, 362, 'cluster-wide: secrets', 'sub')
  sketch.text(map, 75, 316, 'Host / OS', 'lbl', 'middle')
  sketch.text(map, 75, 332, 'node + cloud metadata', 'sub', 'middle')
  sketch.path(map, 'M436,458 C418,458 420,432 440,434 C442,416 470,414 478,428 C490,418 512,428 506,444 C520,446 518,462 502,460 Z', 'ink-soft')
  sketch.text(map, 470, 448, 'Internet', 'sub', 'middle')
  sketch.line(map, 470, 420, 470, 190, 'ink-soft')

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
    const [tx0, ty] = TARGETS[index]
    const tx = tx0 + OX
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

/* Map backdrop stays quiet: grey ink, so the boxes carry the colour. */
.chain-morph .map-only path {
  stroke: var(--deck-muted);
  opacity: 0.6;
}

.chain-morph .map-only text {
  fill: var(--deck-muted);
}
</style>
