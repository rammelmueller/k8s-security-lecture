<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 220
const steps = [
  ['Stage 0', 'Hello cluster', 'everything is trusted'],
  ['Stage 1', 'Going live', 'the world is hostile'],
  ['Stage 2', 'Assume breach', 'our workloads fall'],
  ['Stage 3', 'More teams', 'people make mistakes'],
  ['Stage 4', 'Trust images', 'CI can be malicious'],
  ['Stage 5', 'Prove & detect', 'prevention fails'],
  ['Outlook', 'Hostile tenants', 'tenants are attackers'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 97)
  const start = 65
  const step = 138

  sketch.arrow(svg, start - 20, 110, start + step * 6 + 20, 110, 'ink-soft')

  steps.forEach(([stage, title, sub], index) => {
    const x = start + index * step
    sketch.circle(svg, x, 110, 18, index === steps.length - 1 ? 'ink-soft dashed' : 'ink')
    sketch.text(svg, x, 52, stage, 'sub', 'middle')
    sketch.text(svg, x, 72, title, 'lbl', 'middle')
    sketch.text(svg, x, 155, sub, 'sub', 'middle')
  })
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Lieferfix security maturity timeline"
  />
</template>
