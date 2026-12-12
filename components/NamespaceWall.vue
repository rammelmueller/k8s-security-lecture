<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 300

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 47)

  sketch.text(svg, 45, 28, 'Kubernetes namespace', 'title')
  sketch.rect(svg, 30, 44, 390, 228, 'ink-soft dashed')
  sketch.rect(svg, 58, 72, 334, 154)
  ;['pods', 'services', 'secrets', 'ConfigMaps'].forEach((item, index) => {
    const col = index % 2
    const row = Math.floor(index / 2)
    sketch.rect(svg, 78 + col * 158, 92 + row * 58, 140, 42)
    sketch.text(svg, 148 + col * 158, 118 + row * 58, item, 'lbl', 'middle')
  })
  sketch.text(svg, 58, 252, 'name scope + a place to attach policy', 'sub')

  sketch.text(svg, 555, 28, 'Linux namespace', 'title')
  sketch.rect(svg, 540, 44, 390, 228, 'ink-soft dashed')
  sketch.rect(svg, 568, 72, 334, 154, 'ink soft-fill')
  sketch.text(svg, 735, 92, 'shared kernel', 'title', 'middle')
  ;['pid', 'net', 'mnt', 'user'].forEach((item, index) => {
    const col = index % 2
    const row = Math.floor(index / 2)
    sketch.rect(svg, 588 + col * 158, 112 + row * 54, 140, 38)
    sketch.text(svg, 658 + col * 158, 136 + row * 54, item, 'lbl', 'middle')
  })
  sketch.text(svg, 568, 252, 'what a process can see and use', 'sub')

  sketch.text(svg, 480, 168, '≠', 'big', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Kubernetes namespace versus Linux namespace"
  />
</template>
