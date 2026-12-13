<script setup lang="ts">
// Role/ClusterRole × RoleBinding/ClusterRoleBinding as a 2×2 grid of
// near-square cells. Role + ClusterRoleBinding is greyed out: a
// ClusterRoleBinding can only reference a ClusterRole. The step badges match
// the demo on the same slide.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 440
const H = 380

const GRID = { x: 128, y: 44, cell: 140, gap: 14 }
// [row, col, effect, detail, demo step, greyed out]
const cells: [number, number, string, string, number, boolean][] = [
  [0, 0, 'one namespace', 'role defined there', 0, false],
  [0, 1, 'one namespace', 'reusable role', 1, false],
  [1, 0, 'not allowed', 'needs a ClusterRole', 0, true],
  [1, 1, 'every namespace', '+ cluster-scoped', 2, false],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 67)
  const step = GRID.cell + GRID.gap

  sketch.text(svg, GRID.x + GRID.cell / 2, 28, 'Role', 'title', 'middle')
  sketch.text(svg, GRID.x + step + GRID.cell / 2, 28, 'ClusterRole', 'title', 'middle')
  sketch.text(svg, GRID.x - 12, GRID.y + GRID.cell / 2 + 4, 'RoleBinding', 'title', 'end')
  sketch.text(svg, GRID.x - 12, GRID.y + step + GRID.cell / 2 - 4, 'ClusterRole-', 'title', 'end')
  sketch.text(svg, GRID.x - 12, GRID.y + step + GRID.cell / 2 + 12, 'Binding', 'title', 'end')

  for (const [row, col, effect, detail, demo, off] of cells) {
    const x = GRID.x + col * step
    const y = GRID.y + row * step
    const cx = x + GRID.cell / 2
    const cy = y + GRID.cell / 2
    sketch.rect(svg, x, y, GRID.cell, GRID.cell, off ? 'ink-zone dashed' : 'ink')
    sketch.text(svg, cx, cy, effect, off ? 'lbl off' : 'lbl', 'middle')
    sketch.text(svg, cx, cy + 18, detail, off ? 'sub off' : 'sub', 'middle')
    if (demo) {
      sketch.circle(svg, x + 18, y + 18, 18)
      sketch.text(svg, x + 18, y + 22, String(demo), 'num', 'middle')
    }
  }

  sketch.text(svg, W / 2 + 40, 360, 'Allow-only and additive: there are no deny rules.', 'sub', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg rbac-matrix"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="RBAC Role, ClusterRole, RoleBinding and ClusterRoleBinding matrix"
  />
</template>

<style>
.rough-svg.rbac-matrix .off {
  fill: var(--deck-muted);
  opacity: 1;
}

.rough-svg.rbac-matrix .num {
  font-size: 10.5px;
  font-weight: 600;
}
</style>
