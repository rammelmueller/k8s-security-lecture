<script setup lang="ts">
// Three questions that set the security budget. Each column steps down from
// "little to do" to "a lot to do"; the last box is the demanding end.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
const W = 900
const H = 270

const COLUMNS: [question: string, stops: string[]][] = [
  ['Where do you run?', ['Managed cloud', 'Self-managed in the cloud', 'On-prem, bare metal']],
  ['Who is on the cluster?', ['One developer', 'Several teams', 'External tenants']],
  ['What is at stake?', ['A demo', 'Customer data', 'Regulation, money, uptime']],
]

const COL_W = 230
const COL_GAP = 60
const BOX_H = 52
const BOX_STEP = 72
const BOX_Y0 = 46

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 97)

  COLUMNS.forEach(([question, stops], col) => {
    const x = (W - 3 * COL_W - 2 * COL_GAP) / 2 + col * (COL_W + COL_GAP)
    sketch.text(svg, x, 24, question, 'question')

    stops.forEach((label, index) => {
      const y = BOX_Y0 + index * BOX_STEP
      const cls = ['ink-soft', 'ink', 'ink-danger'][index]
      // Plain tint behind the rough outline (rough strokes cannot be filled).
      const bg = document.createElementNS(NS, 'rect')
      for (const [k, v] of Object.entries({ x, y, width: COL_W, height: BOX_H, class: `tint-${index}` }))
        bg.setAttribute(k, String(v))
      svg.appendChild(bg)
      sketch.rect(svg, x, y, COL_W, BOX_H, cls)
      sketch.text(svg, x + COL_W / 2, y + 31, label, index === 2 ? 'lbl danger' : 'lbl', 'middle')
      if (index < stops.length - 1)
        sketch.arrow(svg, x + COL_W / 2, y + BOX_H + 2, x + COL_W / 2, y + BOX_STEP - 2, 'ink-soft')
    })
  })
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg context-scales"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Three questions: where you run, who is on the cluster, what is at stake; each from little to a lot to do"
  />
</template>

<style>
.rough-svg.context-scales .tint-0 {
  fill: color-mix(in srgb, var(--deck-accent) 5%, transparent);
}

.rough-svg.context-scales .tint-1 {
  fill: color-mix(in srgb, var(--deck-accent) 11%, transparent);
}

.rough-svg.context-scales .tint-2 {
  fill: color-mix(in srgb, var(--deck-danger) 10%, transparent);
}

.rough-svg.context-scales .question {
  fill: var(--deck-ink);
  font-size: 17px;
  font-weight: 600;
}
</style>
