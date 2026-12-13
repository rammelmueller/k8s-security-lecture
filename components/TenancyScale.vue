<script setup lang="ts">
// From soft to hard multi-tenancy: what tenants still share at each step.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 900
const H = 150

const STOPS: [title: string, shares: string][] = [
  ['Namespaces', 'shared API server and kernel'],
  ['vCluster', 'own API server, shared nodes'],
  ['Sandbox RuntimeClass', 'gVisor, Kata: own kernel'],
  ['Dedicated nodes', 'node pool per tenant'],
  ['Cluster per tenant', 'nothing shared but the cloud'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 89)

  sketch.text(svg, 30, 24, 'soft: colleagues', 'title')
  sketch.text(svg, 870, 24, 'hard: hostile tenants', 'title danger', 'end')
  sketch.arrow(svg, 30, 60, 870, 60, 'ink-soft')

  STOPS.forEach(([title, shares], index) => {
    const x = 110 + index * 170
    sketch.circle(svg, x, 60, 16, index === 0 ? 'ink soft-fill' : 'ink')
    sketch.text(svg, x, 96, title, 'lbl', 'middle')
    sketch.text(svg, x, 114, shares, 'sub', 'middle')
  })

  sketch.text(svg, 110, 138, 'Stage 3', 'sub', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Tenancy scale from namespaces through vCluster, sandboxed runtimes and dedicated nodes to a cluster per tenant"
  />
</template>
