<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 220
const steps = [
  ['Hello cluster', 'it works'],
  ['Going live', 'the world is hostile'],
  ['Assume breach', 'our workloads fall'],
  ['More teams', 'people make mistakes'],
  ['Trust images', 'CI can be malicious'],
  ['Prove & detect', 'prevention fails'],
  ['hostile tenants', 'outlook'],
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

  steps.forEach(([title, sub], index) => {
    const x = start + index * step
    sketch.circle(svg, x, 110, 18, index === steps.length - 1 ? 'ink-soft dashed' : 'ink')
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
