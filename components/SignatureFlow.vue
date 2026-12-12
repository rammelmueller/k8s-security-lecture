<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 240
const steps = [
  ['CI / OIDC', 'workflow identity'],
  ['Fulcio', 'short-lived cert'],
  ['Rekor', 'public log'],
  ['Signature', 'in registry'],
  ['Admission', 'verify identity'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 101)
  const boxW = 170
  const gap = 15
  const y = 80
  const h = 70

  steps.forEach(([title, sub], index) => {
    const x = 25 + index * (boxW + gap)
    sketch.rect(svg, x, y, boxW, h, index === steps.length - 1 ? 'ink soft-fill' : 'ink')
    sketch.text(svg, x + boxW / 2, y + 30, title, 'title', 'middle')
    sketch.text(svg, x + boxW / 2, y + 48, sub, 'sub', 'middle')
    if (index < steps.length - 1)
      sketch.arrow(svg, x + boxW + 2, y + h / 2, x + boxW + gap - 2, y + h / 2)
  })

  sketch.text(svg, 480, 205, 'verification checks issuer + subject, not a key', 'sub', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Keyless signing and verification flow"
  />
</template>
