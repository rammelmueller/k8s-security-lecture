<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 900
const H = 340

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 83)

  sketch.text(svg, 65, 28, 'namespace: shop', 'title')
  sketch.rect(svg, 50, 40, 320, 190, 'ink-soft dashed')
  sketch.circle(svg, 150, 125, 54)
  sketch.text(svg, 150, 122, 'shop', 'lbl', 'middle')
  sketch.text(svg, 150, 138, 'pod', 'sub', 'middle')

  sketch.text(svg, 545, 28, 'namespace: payment', 'title')
  sketch.rect(svg, 530, 40, 320, 190, 'ink-soft dashed')
  sketch.circle(svg, 680, 125, 54)
  sketch.text(svg, 680, 122, 'payment', 'lbl', 'middle')
  sketch.text(svg, 680, 138, 'pod', 'sub', 'middle')

  sketch.arrow(svg, 650, 125, 180, 125, 'ink-danger dashed')
  sketch.line(svg, 405, 108, 425, 142, 'ink-danger')
  sketch.line(svg, 425, 108, 405, 142, 'ink-danger')
  sketch.text(svg, 415, 100, 'denied', 'sub danger', 'middle')

  sketch.rect(svg, 300, 255, 200, 42)
  sketch.text(svg, 400, 281, 'DNS: UDP/TCP 53', 'lbl', 'middle')
  sketch.arrow(svg, 165, 152, 360, 255, 'ink-soft')
  sketch.text(svg, 250, 210, 'allowed', 'sub', 'middle')

  sketch.rect(svg, 620, 255, 220, 42)
  sketch.text(svg, 730, 281, '169.254.169.254', 'lbl', 'middle')
  sketch.arrow(svg, 695, 152, 735, 255, 'ink-danger')
  sketch.line(svg, 700, 170, 720, 192, 'ink-danger')
  sketch.line(svg, 720, 170, 700, 192, 'ink-danger')

  sketch.text(svg, 450, 326, 'default-deny: once selected, only explicitly allowed traffic passes', 'sub', 'middle')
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
