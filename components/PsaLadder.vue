<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 900
const H = 300

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 73)

  sketch.rect(svg, 50, 195, 250, 70)
  sketch.text(svg, 175, 222, 'Privileged', 'title', 'middle')
  sketch.text(svg, 175, 242, 'no restrictions', 'sub', 'middle')
  sketch.text(svg, 175, 257, 'never for real workloads', 'sub', 'middle')

  sketch.rect(svg, 325, 115, 250, 70)
  sketch.text(svg, 450, 142, 'Baseline', 'title', 'middle')
  sketch.text(svg, 450, 162, 'blocks known escalations', 'sub', 'middle')
  sketch.text(svg, 450, 177, 'privileged · host namespaces · hostPath', 'sub', 'middle')

  sketch.rect(svg, 600, 35, 250, 70, 'ink soft-fill')
  sketch.text(svg, 725, 62, 'Restricted', 'title', 'middle')
  sketch.text(svg, 725, 82, 'non-root · drop ALL · seccomp', 'sub', 'middle')
  sketch.text(svg, 725, 97, 'no privilege escalation', 'sub', 'middle')

  sketch.arrow(svg, 300, 230, 325, 150, 'ink-soft')
  sketch.arrow(svg, 575, 150, 600, 70, 'ink-soft')
  sketch.text(svg, 450, 288, 'namespace labels: pod-security.kubernetes.io/{enforce,audit,warn}', 'sub mono', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Pod Security Standards ladder"
  />
</template>
