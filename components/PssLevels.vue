<script setup lang="ts">
// The three Pod Security Standards levels as sketched boxes: from no
// restrictions (red) to the target level (green).
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
const W = 600
const H = 112

const LEVELS: [title: string, lines: string[], tone: string][] = [
  ['Privileged', ['no restrictions'], 'danger'],
  ['Baseline', ['no privileged, host', 'namespaces or hostPath'], 'warn'],
  ['Restricted', ['also non-root,', 'drop ALL, seccomp'], 'ok'],
]

const BOX_W = 186
const GAP = 21
const BOX_H = 100

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 101)

  LEVELS.forEach(([title, lines, tone], index) => {
    const x = (W - 3 * BOX_W - 2 * GAP) / 2 + index * (BOX_W + GAP)
    const y = 6

    // Plain tint behind the rough outline (rough strokes cannot be filled).
    const bg = document.createElementNS(NS, 'rect')
    for (const [k, v] of Object.entries({ x, y, width: BOX_W, height: BOX_H, class: `tint-${tone}` }))
      bg.setAttribute(k, String(v))
    svg.appendChild(bg)

    sketch.rect(svg, x, y, BOX_W, BOX_H, `ink-${tone}`)
    sketch.text(svg, x + BOX_W / 2, y + 34, title, `level ${tone}`, 'middle')
    lines.forEach((line, row) => {
      sketch.text(svg, x + BOX_W / 2, y + 60 + row * 18, line, 'desc', 'middle')
    })
  })
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg pss-sketch"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Pod Security Standards: Privileged, Baseline, Restricted"
  />
</template>

<style>
.rough-svg.pss-sketch .level {
  font-size: 17px;
  font-weight: 600;
}

.rough-svg.pss-sketch .desc {
  fill: var(--deck-ink);
  font-size: 13px;
}

.rough-svg.pss-sketch .warn {
  fill: var(--deck-warn);
}

.rough-svg.pss-sketch .ink-warn path {
  fill: none;
  stroke: var(--deck-warn);
  stroke-linecap: round;
}

.rough-svg.pss-sketch .tint-danger {
  fill: color-mix(in srgb, var(--deck-danger) 9%, transparent);
}

.rough-svg.pss-sketch .tint-warn {
  fill: color-mix(in srgb, var(--deck-warn) 11%, transparent);
}

.rough-svg.pss-sketch .tint-ok {
  fill: color-mix(in srgb, var(--deck-ok) 9%, transparent);
}
</style>
