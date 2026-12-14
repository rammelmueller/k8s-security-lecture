<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { createSketch } from './rough'

const props = withDefaults(defineProps<{
  tone?: 'accent' | 'danger' | 'ok'
  seed?: number
}>(), {
  tone: 'accent',
  seed: 53,
})

const NS = 'http://www.w3.org/2000/svg'
const rootEl = ref<HTMLElement | null>(null)
const svgEl = ref<SVGSVGElement | null>(null)
let observer: ResizeObserver | null = null

function draw() {
  const root = rootEl.value
  const svg = svgEl.value
  if (!root || !svg)
    return

  const width = root.clientWidth
  const height = root.clientHeight
  if (!width || !height)
    return

  svg.setAttribute('viewBox', `0 0 ${width} ${height}`)
  svg.setAttribute('width', String(width))
  svg.setAttribute('height', String(height))
  svg.replaceChildren()

  const x = 5
  const y = 4
  const w = Math.max(0, width - 10)
  const h = Math.max(0, height - 8)

  const bg = document.createElementNS(NS, 'rect')
  for (const [k, v] of Object.entries({ x, y, width: w, height: h, class: `tint-${props.tone}` }))
    bg.setAttribute(k, String(v))
  svg.appendChild(bg)

  const stroke = props.tone === 'danger' ? 'ink-danger' : props.tone === 'ok' ? 'ink-ok' : 'ink'
  const sketch = createSketch(svg, props.seed)
  sketch.rect(svg, x, y, w, h, stroke)
}

onMounted(() => {
  draw()
  if (rootEl.value) {
    observer = new ResizeObserver(draw)
    observer.observe(rootEl.value)
  }
})

onBeforeUnmount(() => observer?.disconnect())
watch(() => [props.tone, props.seed], draw)
</script>

<template>
  <div ref="rootEl" class="rough-callout" :class="`tone-${tone}`">
    <svg ref="svgEl" class="rough-svg rough-callout__border" aria-hidden="true" />
    <div class="rough-callout__body">
      <slot />
    </div>
  </div>
</template>

<style>
.rough-callout .tint-accent {
  fill: color-mix(in srgb, var(--deck-accent) 8%, transparent);
}

.rough-callout .tint-danger {
  fill: color-mix(in srgb, var(--deck-danger) 9%, transparent);
}

.rough-callout .tint-ok {
  fill: color-mix(in srgb, var(--deck-ok) 9%, transparent);
}
</style>
