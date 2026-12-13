<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 900
const H = 204
const layers = [
  ['Linux namespaces', 'pid · net · mnt · user'],
  ['cgroups', 'how much it uses'],
  ['Capabilities', 'which root powers'],
  ['seccomp', 'which syscalls'],
  ['AppArmor / SELinux', 'which files, ports'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 59)

  sketch.rect(svg, 20, 8, 860, 40, 'ink soft-fill')
  sketch.text(svg, 450, 33, 'container process: >_ attacker shell in reservierung', 'lbl', 'middle')

  const gap = 12
  const bw = (860 - gap * (layers.length - 1)) / layers.length
  layers.forEach(([title, sub], index) => {
    const x = 20 + index * (bw + gap)
    sketch.rect(svg, x, 66, bw, 58, 'ink')
    sketch.text(svg, x + bw / 2, 91, title, 'lbl', 'middle')
    sketch.text(svg, x + bw / 2, 111, sub, 'sub', 'middle')
  })

  sketch.rect(svg, 20, 142, 860, 52, 'ink-danger danger-fill')
  sketch.text(svg, 450, 165, 'one shared Linux kernel for every pod on the node', 'lbl danger', 'middle')
  sketch.text(svg, 450, 184, 'a kernel bug crosses all layers above', 'sub danger', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Container isolation layers on a shared kernel"
  />
</template>
