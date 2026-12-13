<script setup lang="ts">
// Changes reach production only through Git: a pull request, a review, and a
// controller inside the cluster that pulls. Humans keep read-only access.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 520
const H = 312

const NAMESPACES = ['reservierung', 'payment', 'zelte']

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 67)

  // Outside the cluster: developer → pull request → Git.
  sketch.rect(svg, 10, 14, 120, 48)
  sketch.text(svg, 70, 36, 'developer', 'lbl', 'middle')
  sketch.text(svg, 70, 52, 'jane', 'sub mono', 'middle')

  sketch.rect(svg, 176, 14, 158, 48)
  sketch.text(svg, 255, 36, 'pull request', 'lbl', 'middle')
  sketch.text(svg, 255, 52, 'four-eyes review', 'sub', 'middle')

  sketch.rect(svg, 380, 14, 130, 48, 'ink soft-fill')
  sketch.text(svg, 445, 36, 'Git', 'lbl', 'middle')
  sketch.text(svg, 445, 52, 'desired state', 'sub', 'middle')

  sketch.arrow(svg, 132, 38, 172, 38)
  sketch.arrow(svg, 336, 38, 376, 38)

  // The cluster with the GitOps controller.
  sketch.rect(svg, 10, 104, 500, 200, 'ink-zone dashed')
  sketch.text(svg, 498, 122, 'CLUSTER', 'zone', 'end')

  sketch.rect(svg, 290, 132, 210, 68, 'ink-danger')
  sketch.text(svg, 395, 152, 'Argo CD / Flux', 'lbl', 'middle')
  sketch.text(svg, 395, 170, 'pulls, applies, resets drift', 'sub', 'middle')
  sketch.text(svg, 395, 188, 'often cluster-admin: protect it', 'sub danger', 'middle')

  sketch.arrow(svg, 445, 64, 430, 128)
  sketch.text(svg, 444, 88, 'pull', 'sub')

  NAMESPACES.forEach((name, index) => {
    const x = 30 + index * 160
    sketch.rect(svg, x, 250, 140, 36)
    sketch.text(svg, x + 70, 273, name, 'lbl', 'middle')
    sketch.arrow(svg, 395, 202, x + 70 + (index - 1) * 10, 246)
  })

  // Humans: read-only in production.
  sketch.arrow(svg, 56, 64, 56, 246, 'ink-soft dashed')
  sketch.text(svg, 64, 160, 'kubectl:', 'sub')
  sketch.text(svg, 64, 174, 'read-only', 'sub')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Developer opens a pull request, Git holds the desired state, Argo CD or Flux in the cluster pulls and applies to the namespaces; humans are read-only"
  />
</template>
