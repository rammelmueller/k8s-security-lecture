<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 900
const H = 350

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 83)

  // The compromised pod: everything starts here.
  sketch.text(svg, 65, 28, 'namespace: reservierung', 'title')
  sketch.rect(svg, 50, 40, 320, 190, 'ink-soft dashed')
  sketch.ellipse(svg, 150, 128, 62, 32)
  sketch.text(svg, 150, 122, 'reservierung', 'lbl', 'middle')
  sketch.text(svg, 150, 138, '>_ shell', 'sub mono danger', 'middle')

  sketch.text(svg, 545, 28, 'namespace: payment', 'title')
  sketch.rect(svg, 530, 40, 320, 190, 'ink-soft dashed')
  sketch.ellipse(svg, 680, 128, 62, 32)
  sketch.text(svg, 680, 122, 'payment', 'lbl', 'middle')
  sketch.text(svg, 680, 138, 'pod', 'sub', 'middle')

  // Sideways: to payment, denied.
  sketch.arrow(svg, 214, 125, 616, 125, 'ink-danger dashed')
  sketch.line(svg, 405, 108, 425, 142, 'ink-danger')
  sketch.line(svg, 425, 108, 405, 142, 'ink-danger')
  sketch.text(svg, 415, 100, 'sideways: denied', 'sub danger', 'middle')

  // DNS stays allowed.
  sketch.rect(svg, 60, 270, 180, 42)
  sketch.text(svg, 150, 296, 'DNS: UDP/TCP 53', 'lbl', 'middle')
  sketch.arrow(svg, 128, 160, 140, 266, 'ink-soft')
  sketch.text(svg, 104, 250, 'allowed', 'sub', 'end')

  // Out: cloud metadata, denied by egress policy.
  sketch.rect(svg, 330, 270, 200, 42)
  sketch.text(svg, 430, 296, '169.254.169.254', 'lbl', 'middle')
  sketch.arrow(svg, 190, 156, 410, 266, 'ink-danger')
  sketch.line(svg, 290, 196, 310, 220, 'ink-danger')
  sketch.line(svg, 310, 196, 290, 220, 'ink-danger')
  sketch.text(svg, 318, 200, 'out: denied', 'sub danger', 'start')

  sketch.text(svg, 450, 340, 'default-deny: once selected, only explicitly allowed traffic passes', 'sub', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Network policy default deny diagram"
  />
</template>
