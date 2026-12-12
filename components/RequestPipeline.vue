<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 340
const H = 382
const steps = [
  ['Client', ''],
  ['TLS', ''],
  ['Authentication', 'who are you?'],
  ['Authorization', 'may you do this?'],
  ['Mutating admission', 'may change it'],
  ['Validating admission', 'is this OK?'],
  ['etcd', 'everything is data'],
  ['Scheduler / controllers', 'react to state'],
  ['Kubelet / runtime', 'make it real'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 31)
  const x = 45
  const boxW = 275
  const boxH = 30

  steps.forEach(([title, sub], index) => {
    const y = 12 + index * 40
    const checkpoint = index >= 2 && index <= 5
    sketch.rect(
      svg,
      x,
      y,
      boxW,
      boxH,
      checkpoint ? 'ink soft-fill' : 'ink',
    )
    sketch.text(svg, x + 12, y + 20, title, 'lbl')
    if (sub)
      sketch.text(svg, x + boxW - 10, y + 20, sub, 'sub', 'end')
    if (index < steps.length - 1)
      sketch.arrow(svg, x + boxW / 2, y + boxH + 1, x + boxW / 2, y + 39)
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
    aria-label="Life of a Kubernetes API request"
  />
</template>
