<script setup lang="ts">
import { onMounted, ref, watch } from 'vue'
import { createSketch } from './rough'

const props = withDefaults(defineProps<{ blocked?: number[], goal?: boolean }>(), {
  blocked: () => [],
  goal: false,
})

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 200
const steps = [
  ['SSRF', 'app fetches URL', 'internal URLs too'],
  ['Metadata API', '169.254.169.254', 'no header needed'],
  ['Node credentials', 'kube-env', 'kubelet cert + key'],
  ['List pods', 'API call', 'acting as the node'],
  ['Read Secret', 'token', 'more rights'],
  ['exec → root', 'in container', 'on any pod'],
]
// [label, first step, last step]
const zones: [string, number, number][] = [
  ['APP', 0, 0],
  ['CLOUD METADATA', 1, 2],
  ['KUBERNETES API', 3, 4],
  ['CONTAINER', 5, 5],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 23)
  const boxW = 140
  const gap = 16
  const x0 = 20
  const y = 52
  const h = 104
  const left = (i: number) => x0 + i * (boxW + gap)

  zones.forEach(([label, from, to]) => {
    const x1 = left(from) + 4
    const x2 = left(to) + boxW - 4
    sketch.line(svg, x1, 30, x2, 30, 'ink-soft')
    sketch.line(svg, x1, 30, x1, 38, 'ink-soft')
    sketch.line(svg, x2, 30, x2, 38, 'ink-soft')
    sketch.text(svg, (x1 + x2) / 2, 20, label, 'zone mono', 'middle')
  })

  steps.forEach(([title, sub, why], index) => {
    const x = left(index)
    const blocked = props.blocked.includes(index)
    const isGoal = props.goal && index === steps.length - 1
    const cls = blocked || isGoal ? 'ink-danger' : 'ink'
    sketch.rect(svg, x, y, boxW, h, cls)

    const tone = isGoal ? ' danger' : ''
    sketch.text(svg, x + 12, y + 20, String(index + 1).padStart(2, '0'), `step mono${tone}`)
    sketch.text(svg, x + boxW / 2, y + 48, title, `lbl${tone}`, 'middle')
    sketch.text(svg, x + boxW / 2, y + 66, sub, 'sub mono', 'middle')
    sketch.text(svg, x + boxW / 2, y + 86, why, 'why', 'middle')

    if (index < steps.length - 1)
      sketch.arrow(svg, x + boxW + 2, y + h / 2, x + boxW + gap - 2, y + h / 2)

    if (blocked)
      sketch.text(svg, x + boxW / 2, y + h + 22, 'blocked', 'sub danger', 'middle')
  })
}

onMounted(draw)
watch(() => [props.blocked, props.goal], draw, { deep: true })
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
