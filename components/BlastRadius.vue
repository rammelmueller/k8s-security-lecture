<script setup lang="ts">
// "Assume breach": an attacker has a shell in the reservierung pod. From
// there, three directions: up to the node, sideways to other pods, out to
// the API server and the cloud metadata endpoint.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 520
const H = 340

const POD = { x: 200, y: 172 }

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 43)

  // Up: the node underneath every pod.
  sketch.rect(svg, 40, 14, 440, 46, 'ink-soft')
  sketch.text(svg, 260, 34, 'node', 'lbl', 'middle')
  sketch.text(svg, 260, 50, 'shared kernel · host filesystem · kubelet', 'sub', 'middle')

  // The compromised pod.
  sketch.ellipse(svg, POD.x, POD.y, 80, 32, 'ink-danger')
  sketch.text(svg, POD.x, POD.y - 2, 'reservierung', 'lbl', 'middle')
  sketch.text(svg, POD.x, POD.y + 14, '>_ attacker shell', 'sub mono danger', 'middle')

  // Sideways: another workload.
  sketch.ellipse(svg, 418, POD.y, 52, 24)
  sketch.text(svg, 418, POD.y + 4, 'payment', 'lbl', 'middle')

  // Out: the API server and the cloud metadata endpoint.
  sketch.circle(svg, 96, 298, 62)
  sketch.text(svg, 96, 296, 'API', 'title', 'middle')
  sketch.text(svg, 96, 310, 'server', 'sub', 'middle')
  sketch.rect(svg, 248, 278, 172, 42)
  sketch.text(svg, 334, 296, '169.254.169.254', 'lbl mono', 'middle')
  sketch.text(svg, 334, 312, 'cloud metadata', 'sub', 'middle')

  // The three directions.
  sketch.arrow(svg, POD.x, POD.y - 34, POD.x, 64, 'ink-danger')
  sketch.text(svg, POD.x + 10, 104, 'up', 'title danger')

  sketch.arrow(svg, POD.x + 82, POD.y, 362, POD.y, 'ink-danger')
  sketch.text(svg, 322, POD.y - 10, 'sideways', 'title danger', 'middle')

  sketch.arrow(svg, POD.x - 40, POD.y + 28, 120, 266, 'ink-danger')
  sketch.arrow(svg, POD.x + 30, POD.y + 28, 300, 274, 'ink-danger')
  sketch.text(svg, POD.x, 246, 'out', 'title danger', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg blast-radius"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="From a shell in the reservierung pod: up to the node, sideways to payment, out to the API server and cloud metadata"
  />
</template>
