<script setup lang="ts">
import { onMounted, ref, watch } from 'vue'
import { createSketch } from './rough'

const props = withDefaults(defineProps<{ blocked?: number[] }>(), {
  blocked: () => [],
})

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 140
const steps = [
  ['SSRF', 'app fetches URL'],
  ['Metadata API', '169.254.169.254'],
  ['Node credentials', 'kube-env'],
  ['List pods', 'API call'],
  ['Read Secret', 'token'],
  ['exec → root', 'in container'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 23)
  const boxW = 140
  const gap = 16
  const y = 34
  const h = 72

  steps.forEach(([title, sub], index) => {
    const x = 20 + index * (boxW + gap)
    const blocked = props.blocked.includes(index)
    sketch.rect(svg, x, y, boxW, h, blocked ? 'ink-danger' : 'ink')

    sketch.text(svg, x + boxW / 2, y + 30, title, 'lbl', 'middle')
    sketch.text(svg, x + boxW / 2, y + 48, sub, 'sub mono', 'middle')

    if (index < steps.length - 1)
      sketch.arrow(svg, x + boxW + 2, y + h / 2, x + boxW + gap - 2, y + h / 2)

    if (blocked)
      sketch.text(svg, x + boxW / 2, y + h + 20, 'blocked', 'sub danger', 'middle')
  })
}

onMounted(draw)
watch(() => props.blocked, draw, { deep: true })
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Attack chain from SSRF to root"
  />
</template>
