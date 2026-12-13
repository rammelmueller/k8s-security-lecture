<script setup lang="ts">
// A privileged pod on its way through the API server: authentication and
// authorization pass, Pod Security Admission (validating admission) rejects
// it before anything reaches etcd.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 360
const H = 392

const BOX = { x: 70, w: 220, h: 34 }
// [title, detail, state]
const steps: [string, string, 'pass' | 'skip' | 'reject'][] = [
  ['Authentication', 'who are you?', 'pass'],
  ['Authorization', 'may you create pods?', 'pass'],
  ['Mutating admission', 'may change the object', 'skip'],
  ['Validating admission', 'Pod Security Admission', 'reject'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 53)

  // The request.
  sketch.rect(svg, 70, 4, 220, 46)
  sketch.text(svg, 180, 24, 'kubectl apply -f pod.yaml', 'lbl mono', 'middle')
  sketch.text(svg, 180, 40, 'privileged: true', 'sub mono danger', 'middle')
  sketch.arrow(svg, 180, 52, 180, 82)

  // The API server and its checkpoints.
  sketch.rect(svg, 40, 86, 280, 214, 'ink-soft dashed')
  sketch.text(svg, 50, 102, 'API SERVER', 'zone')

  steps.forEach(([title, detail, state], i) => {
    const y = 112 + i * 46
    const cls = state === 'reject' ? 'ink-danger danger-fill' : state === 'skip' ? 'ink-soft' : 'ink'
    sketch.rect(svg, BOX.x, y, BOX.w, BOX.h, cls)
    sketch.text(svg, BOX.x + 12, y + 15, title, state === 'reject' ? 'lbl danger' : 'lbl')
    sketch.text(svg, BOX.x + 12, y + 28, detail, state === 'reject' ? 'sub danger' : 'sub')
    if (state === 'pass')
      sketch.text(svg, BOX.x + BOX.w - 12, y + 22, '✓', 'title ok', 'end')
    if (state === 'reject')
      sketch.text(svg, BOX.x + BOX.w - 12, y + 22, '✗', 'title danger', 'end')
    if (i < steps.length - 1)
      sketch.arrow(svg, 180, y + BOX.h + 1, 180, y + 45, 'ink-soft')
  })

  // Rejected before it is stored.
  sketch.arrow(svg, 180, 284, 180, 330, 'ink-danger')
  sketch.text(svg, 180, 350, '403: violates PodSecurity "restricted"', 'sub mono danger', 'middle')
  sketch.text(svg, 180, 370, 'never stored in etcd, never scheduled', 'sub', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg admission-flow"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="A privileged pod passes authentication and authorization but is rejected by Pod Security Admission before it reaches etcd"
  />
</template>
