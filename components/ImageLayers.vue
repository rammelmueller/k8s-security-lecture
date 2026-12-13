<script setup lang="ts">
// What an attacker finds after a shell: a full distro image ships tools,
// distroless and scratch ship little more than the app.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 520
const H = 316

type Layer = [label: string, danger?: boolean]

const STACKS: { title: string, sub: string, layers: Layer[] }[] = [
  {
    title: 'distro base',
    sub: 'a toolbox for the attacker',
    layers: [['app'], ['language runtime'], ['shell + coreutils', true], ['package manager', true], ['distro libraries']],
  },
  {
    title: 'distroless',
    sub: 'no shell, no package manager',
    layers: [['app'], ['language runtime'], ['libc + CA certs']],
  },
  {
    title: 'scratch',
    sub: 'nothing but the app',
    layers: [['static binary']],
  },
]

const BASE = 258
const LAYER_H = 34
const STEP = 39

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 73)

  STACKS.forEach((stack, col) => {
    const x = 14 + col * 170
    const n = stack.layers.length
    stack.layers.forEach(([label, danger], index) => {
      const y = BASE - (n - index) * STEP
      sketch.rect(svg, x, y, 152, LAYER_H, danger ? 'ink-danger' : 'ink')
      sketch.text(svg, x + 76, y + 22, label, danger ? 'lbl danger' : 'lbl', 'middle')
    })
    sketch.text(svg, x + 76, BASE + 22, stack.title, 'title', 'middle')
    sketch.text(svg, x + 76, BASE + 40, stack.sub, 'sub', 'middle')
  })
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Image layers: a distro base ships a shell and package manager, distroless only app, runtime and libc, scratch only a static binary"
  />
</template>
