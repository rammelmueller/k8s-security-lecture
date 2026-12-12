<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 900
const H = 330
const layers = [
  ['Pod / container', 'the workload', 'ink soft-fill'],
  ['Linux namespaces', 'pid · net · mnt · user', 'ink'],
  ['cgroups', 'CPU / memory limits', 'ink'],
  ['capabilities', 'drop ALL', 'ink'],
  ['seccomp', 'allowed syscalls', 'ink'],
  ['AppArmor / SELinux', 'mandatory access control', 'ink'],
  ['shared Linux kernel', 'kernel exploit = container escape', 'ink danger-fill'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 59)

  layers.forEach(([title, sub, cls], index) => {
    const y = 8 + index * 42
    sketch.rect(svg, 80, y, 740, 30, cls)
    sketch.text(svg, 100, y + 20, title, 'lbl')
    sketch.text(svg, 800, y + 20, sub, 'sub', 'end')
  })

  sketch.text(svg, 450, 320, 'root in the container = UID 0 on the node', 'sub danger', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Container isolation layers"
  />
</template>
