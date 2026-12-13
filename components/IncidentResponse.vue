<script setup lang="ts">
// After the alert: contain, preserve, rotate, recover.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 420
const H = 340

const STEPS: [title: string, what: string][] = [
  ['1 · Contain', 'deny-all NetworkPolicy on the pod, cordon the node'],
  ['2 · Preserve', 'keep pod and node disk for forensics, do not delete'],
  ['3 · Rotate', 'ServiceAccount token and every Secret it could read'],
  ['4 · Recover', 'redeploy from a known-good image, close the hole'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 79)

  STEPS.forEach(([title, what], index) => {
    const y = 8 + index * 84
    sketch.rect(svg, 10, y, 400, 58, index === 0 ? 'ink-danger' : 'ink')
    sketch.text(svg, 28, y + 24, title, index === 0 ? 'title danger' : 'title')
    sketch.text(svg, 28, y + 44, what, 'sub')
    if (index < STEPS.length - 1)
      sketch.arrow(svg, 210, y + 60, 210, y + 82)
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
    aria-label="Incident response: contain, preserve, rotate, recover"
  />
</template>
