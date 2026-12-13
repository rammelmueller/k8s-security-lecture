<script setup lang="ts">
import { onMounted, ref, watch } from 'vue'
import { BOX_H, BOX_W, GAP, STEPS, ZONES, boxLeft } from './attack-chain'
import { createSketch } from './rough'

const props = withDefaults(defineProps<{ blocked?: number[], goal?: boolean }>(), {
  blocked: () => [],
  goal: false,
})

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 200
function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 23)
  const boxW = BOX_W
  const gap = GAP
  const y = 52
  const h = BOX_H
  const left = boxLeft

  ZONES.forEach(([label, from, to]) => {
    const x1 = left(from) + 4
    const x2 = left(to) + boxW - 4
    sketch.line(svg, x1, 30, x2, 30, 'ink-soft')
    sketch.line(svg, x1, 30, x1, 38, 'ink-soft')
    sketch.line(svg, x2, 30, x2, 38, 'ink-soft')
    sketch.text(svg, (x1 + x2) / 2, 20, label, 'zone mono', 'middle')
  })

  STEPS.forEach(([title, sub, why], index) => {
    const x = left(index)
    const blocked = props.blocked.includes(index)
    const isGoal = props.goal && index === STEPS.length - 1
    const cls = blocked || isGoal ? 'ink-danger' : 'ink'
    sketch.rect(svg, x, y, boxW, h, cls)

    const tone = isGoal ? ' danger' : ''
    sketch.text(svg, x + 12, y + 20, String(index + 1).padStart(2, '0'), `step mono${tone}`)
    sketch.text(svg, x + boxW / 2, y + 48, title, `lbl${tone}`, 'middle')
    sketch.text(svg, x + boxW / 2, y + 66, sub, 'sub mono', 'middle')
    sketch.text(svg, x + boxW / 2, y + 86, why, 'why', 'middle')

    if (index < STEPS.length - 1)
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
