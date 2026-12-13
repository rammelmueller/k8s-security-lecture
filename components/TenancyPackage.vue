<script setup lang="ts">
// Namespace per team, each with the same standard package; the platform team
// owns everything cluster-scoped. All of it still runs on shared nodes.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 520
const H = 344

const TEAMS = ['reservierung', 'payment', 'zelte']
const PACKAGE = ['RoleBinding: edit', 'Quota + LimitRange', 'PSA: restricted', 'default-deny']
const CLUSTER = ['ClusterRoles', 'CRDs', 'nodes', 'namespaces']

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 61)

  // Cluster-scoped objects, owned by the platform team.
  sketch.rect(svg, 10, 8, 500, 66, 'ink-zone dashed')
  sketch.text(svg, 22, 24, 'CLUSTER-SCOPED · PLATFORM TEAM', 'zone')
  const cw = (480 - 3 * 10) / 4
  CLUSTER.forEach((name, index) => {
    const x = 20 + index * (cw + 10)
    sketch.rect(svg, x, 34, cw, 30, 'ink-soft')
    sketch.text(svg, x + cw / 2, 54, name, 'lbl', 'middle')
  })

  // One namespace per team, each with the same package.
  TEAMS.forEach((team, index) => {
    const x = 10 + index * 172
    sketch.rect(svg, x, 90, 156, 178, 'ink')
    sketch.text(svg, x + 78, 110, team, 'title', 'middle')
    sketch.text(svg, x + 78, 125, `team-${team}`, 'sub mono', 'middle')
    PACKAGE.forEach((item, row) => {
      const y = 136 + row * 32
      sketch.rect(svg, x + 10, y, 136, 26, 'ink-soft')
      sketch.text(svg, x + 78, y + 17, item, 'sub', 'middle')
    })
  })

  // Shared nodes underneath, reachable by anyone who may create pods.
  sketch.rect(svg, 10, 296, 500, 40, 'ink-soft')
  sketch.text(svg, 260, 321, 'shared nodes · shared kernel', 'lbl', 'middle')
  sketch.arrow(svg, 88, 270, 88, 294, 'ink-danger')
  sketch.text(svg, 100, 287, 'create pods → node', 'sub danger')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Three team namespaces with the same standard package, cluster-scoped objects owned by the platform team, shared nodes underneath"
  />
</template>
