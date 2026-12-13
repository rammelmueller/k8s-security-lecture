<script setup lang="ts">
import { onMounted, ref, watch } from 'vue'
import { BOX_H, BOX_W, GAP, STEPS, ZONES, boxLeft } from './attack-chain'
import { createSketch } from './rough'

// status: optional line(s) under a step, e.g. why it is blocked or what is
// still possible. Use "\n" for a second line.
// fixes: what would cover an open step, revealed when showFixes is true.
// Steps listed in wontFix get a muted note instead (not a cluster fix).
const props = withDefaults(defineProps<{
  blocked?: number[]
  goal?: boolean
  status?: Record<number, string>
  fixes?: Record<number, string>
  wontFix?: number[]
  showFixes?: boolean
}>(), {
  blocked: () => [],
  goal: false,
  status: () => ({}),
  fixes: () => ({}),
  wontFix: () => [],
  showFixes: false,
})

const NS = 'http://www.w3.org/2000/svg'

function plainRect(parent: SVGElement, x: number, y: number, w: number, h: number, cls: string) {
  const r = document.createElementNS(NS, 'rect')
  for (const [k, v] of Object.entries({ x, y, width: w, height: h, class: cls }))
    r.setAttribute(k, String(v))
  parent.appendChild(r)
}

function group(parent: SVGElement, cls: string) {
  const g = document.createElementNS(NS, 'g')
  g.setAttribute('class', cls)
  parent.appendChild(g)
  return g
}

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 240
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
  // Fix layer: tint behind the boxes, frame and text on top; fades in on click.
  const fixBg = group(svg, 'fix')

  ZONES.forEach(([label, from, to]) => {
    const x1 = left(from) + 4
    const x2 = left(to) + boxW - 4
    sketch.line(svg, x1, 30, x2, 30, 'ink-zone')
    sketch.line(svg, x1, 30, x1, 38, 'ink-zone')
    sketch.line(svg, x2, 30, x2, 38, 'ink-zone')
    sketch.text(svg, (x1 + x2) / 2, 20, label, 'zone mono', 'middle')
  })

  STEPS.forEach(([title, sub, why], index) => {
    const x = left(index)
    const blocked = props.blocked.includes(index)
    const isGoal = props.goal && index === STEPS.length - 1
    const cls = blocked ? 'ink-ok' : isGoal ? 'ink-danger' : 'ink'
    if (blocked)
      plainRect(svg, x + 2, y + 2, boxW - 4, h - 4, 'ok-bg')
    const fix = props.fixes[index]
    const wont = props.wontFix.includes(index)
    if (fix && !wont)
      plainRect(fixBg, x + 2, y + 2, boxW - 4, h - 4, 'ok-bg')
    sketch.rect(svg, x, y, boxW, h, cls)

    const tone = blocked ? ' ok' : isGoal ? ' danger' : ''
    sketch.text(svg, x + 12, y + 20, String(index + 1).padStart(2, '0'), `step mono${tone}`)
    sketch.text(svg, x + boxW / 2, y + 48, title, `lbl${tone}`, 'middle')
    sketch.text(svg, x + boxW / 2, y + 66, sub, `sub mono${blocked ? ' ok' : ''}`, 'middle')
    sketch.text(svg, x + boxW / 2, y + 86, why, 'why', 'middle')

    if (index < STEPS.length - 1)
      sketch.arrow(svg, x + boxW + 2, y + h / 2, x + boxW + gap - 2, y + h / 2)

    // Blocked steps are covered (green); open steps say what still works.
    const lines = (props.status[index] ?? (blocked ? 'blocked' : '')).split('\n')
    lines.forEach((line, i) => {
      if (line)
        sketch.text(svg, x + boxW / 2, y + h + 20 + i * 14, line, blocked ? 'sub ok' : 'sub', 'middle')
    })
  })

  // Fix lines go last so they sit on top.
  const fixFg = group(svg, 'fix')
  STEPS.forEach((_, index) => {
    const fix = props.fixes[index]
    if (!fix)
      return
    const x = left(index)
    const wont = props.wontFix.includes(index)
    fix.split('\n').forEach((line, i) => {
      sketch.text(fixFg, x + boxW / 2, y + h + 56 + i * 14, i === 0 ? `→ ${line}` : line, wont ? 'sub muted' : 'sub ok', 'middle')
    })
  })
}

onMounted(draw)
watch(() => [props.blocked, props.goal, props.status, props.fixes, props.wontFix], draw, { deep: true })
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg attack-chain"
    :class="{ 'show-fixes': showFixes }"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Attack chain from SSRF to root"
  />
</template>

<style>
.rough-svg.attack-chain .fix {
  opacity: 0;
  transition: opacity 0.5s ease;
}

.rough-svg.attack-chain.show-fixes .fix {
  opacity: 1;
}

.rough-svg.attack-chain .muted {
  fill: var(--deck-muted);
  opacity: 1;
}
</style>
