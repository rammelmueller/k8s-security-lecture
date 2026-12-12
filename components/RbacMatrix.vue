<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 900
const H = 340
const cells = [
  ['Role + RoleBinding', 'namespace-local rights', 'ink soft-fill'],
  ['ClusterRole + RoleBinding', 'cluster role, one namespace', 'ink'],
  ['Role + ClusterRoleBinding', 'not bindable', 'ink danger-fill'],
  ['ClusterRole + ClusterRoleBinding', 'cluster-wide rights', 'ink'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 67)

  sketch.text(svg, 370, 28, 'Role', 'title', 'middle')
  sketch.text(svg, 700, 28, 'ClusterRole', 'title', 'middle')
  sketch.text(svg, 205, 110, 'RoleBinding', 'title', 'end')
  sketch.text(svg, 205, 210, 'ClusterRoleBinding', 'title', 'end')

  cells.forEach(([combination, effect, cls], index) => {
    const col = index % 2
    const row = Math.floor(index / 2)
    const x = 235 + col * 330
    const y = 62 + row * 100
    sketch.rect(svg, x, y, 300, 72, cls)
    sketch.text(svg, x + 150, y + 32, combination, 'lbl', 'middle')
    sketch.text(svg, x + 150, y + 54, effect, 'sub', 'middle')
  })

  sketch.text(svg, 450, 300, 'Allow-only and additive: there are no deny rules.', 'sub', 'middle')
  sketch.text(svg, 450, 320, 'A ClusterRole plus a RoleBinding grants rights in that namespace only.', 'sub', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="RBAC Role, ClusterRole, RoleBinding and ClusterRoleBinding matrix"
  />
</template>
