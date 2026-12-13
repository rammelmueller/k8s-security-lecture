<script setup lang="ts">
// A tag is a movable pointer, a digest is the content itself.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 520
const H = 280

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 71)

  // Tag: mutable.
  sketch.text(svg, 10, 18, 'TAG: MUTABLE', 'zone')
  sketch.rect(svg, 10, 46, 186, 52)
  sketch.text(svg, 103, 68, 'Deployment', 'lbl', 'middle')
  sketch.text(svg, 103, 86, 'reservierung:1.4', 'sub mono', 'middle')

  sketch.rect(svg, 222, 54, 70, 36, 'ink soft-fill')
  sketch.text(svg, 257, 77, ':1.4', 'lbl mono', 'middle')
  sketch.arrow(svg, 198, 72, 218, 72)

  sketch.rect(svg, 350, 28, 160, 44, 'ink-soft')
  sketch.text(svg, 430, 47, 'sha256:3f1a…', 'lbl mono', 'middle')
  sketch.text(svg, 430, 63, 'built by CI on Monday', 'sub', 'middle')

  sketch.rect(svg, 350, 92, 160, 44, 'ink-danger')
  sketch.text(svg, 430, 111, 'sha256:9c2e…', 'lbl mono danger', 'middle')
  sketch.text(svg, 430, 127, 'pushed Friday, same tag', 'sub danger', 'middle')

  sketch.arrow(svg, 294, 66, 346, 50, 'ink-soft dashed')
  sketch.text(svg, 318, 46, 'was', 'sub', 'middle')
  sketch.arrow(svg, 294, 80, 346, 112, 'ink-danger')
  sketch.text(svg, 312, 116, 'now', 'sub danger', 'middle')

  sketch.line(svg, 10, 162, 510, 162, 'ink-zone dashed')

  // Digest: immutable.
  sketch.text(svg, 10, 188, 'DIGEST: IMMUTABLE', 'zone')
  sketch.rect(svg, 10, 210, 186, 52)
  sketch.text(svg, 103, 232, 'Deployment', 'lbl', 'middle')
  sketch.text(svg, 103, 250, 'reservierung@sha256:3f1a…', 'sub mono', 'middle')

  sketch.rect(svg, 350, 214, 160, 44, 'ink-ok')
  sketch.text(svg, 430, 233, 'sha256:3f1a…', 'lbl mono ok', 'middle')
  sketch.text(svg, 430, 249, 'always this content', 'sub ok', 'middle')

  sketch.arrow(svg, 198, 236, 346, 236, 'ink-ok')
  sketch.text(svg, 272, 228, 'pinned', 'sub ok', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="A tag can be moved to a different image; a digest always refers to the same content"
  />
</template>
