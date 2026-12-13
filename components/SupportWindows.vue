<script setup lang="ts">
// Kubernetes release cadence: a new minor about every four months, each with
// about fourteen months of patches. Skip upgrades and you fall off the end.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 440
const H = 212

const X0 = 52
const PX = 15 // pixels per month
const TODAY = 15
const MINORS = ['N', 'N+1', 'N+2', 'N+3']

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 83)

  MINORS.forEach((name, index) => {
    const start = index * 4
    const end = start + 14
    const y = 14 + index * 34
    const expired = end < TODAY
    sketch.text(svg, X0 - 10, y + 16, name, expired ? 'lbl mono danger' : 'lbl mono', 'end')
    sketch.rect(svg, X0 + start * PX, y, (end - start) * PX, 22, expired ? 'ink-danger dashed' : 'ink')
    if (expired)
      sketch.text(svg, X0 + start * PX + 8, y + 15, 'no more patches', 'sub danger')
  })

  // Time axis.
  const axisY = 158
  sketch.line(svg, X0, axisY, X0 + 25 * PX, axisY, 'ink-soft')
  ;[0, 6, 12, 18, 24].forEach((month) => {
    sketch.line(svg, X0 + month * PX, axisY - 4, X0 + month * PX, axisY + 4, 'ink-soft')
    sketch.text(svg, X0 + month * PX, axisY + 18, String(month), 'sub', 'middle')
  })

  sketch.line(svg, X0 + TODAY * PX, 6, X0 + TODAY * PX, axisY, 'ink-danger dashed')
  sketch.text(svg, X0 + TODAY * PX + 6, axisY - 6, 'today', 'sub danger')

  sketch.text(svg, W / 2, 204, 'months · new minor ~every 4 months · each patched ~14 months', 'sub', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Kubernetes minor releases every four months, each supported for about fourteen months; an old minor runs out of patches"
  />
</template>
