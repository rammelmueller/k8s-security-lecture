<script setup lang="ts">
// NetworkPolicy, step by step. 0: flat network. 1: default-deny in payment.
// 2: allow reservierung → payment. 3: egress from reservierung: DNS + payment.
import { onMounted, ref, watch } from 'vue'
import { createSketch } from './rough'

const props = defineProps<{ step?: number }>()

const svgEl = ref<SVGSVGElement | null>(null)
const W = 460
const H = 344

type State = 'open' | 'ok' | 'deny'

// Paths: [x1, y1, x2, y2, mark x, mark y]
const PATHS = {
  dns: [100, 118, 96, 58, 112, 92],
  out: [158, 130, 290, 56, 226, 82],
  sideways: [164, 158, 304, 192, 236, 166],
  zelte: [164, 292, 304, 214, 236, 266],
} as const

// State of each path per step.
const STATES: Record<keyof typeof PATHS, State[]> = {
  dns: ['open', 'open', 'open', 'ok'],
  out: ['open', 'open', 'open', 'deny'],
  sideways: ['open', 'deny', 'ok', 'ok'],
  zelte: ['open', 'deny', 'deny', 'deny'],
}

const INK: Record<State, string> = { open: 'ink-soft', ok: 'ink-ok', deny: 'ink-danger dashed' }
const MARK: Record<State, [string, string]> = { open: ['', ''], ok: ['✓', 'title ok'], deny: ['✗', 'title danger'] }

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  // Same number of rough calls in every step, so the sketch stays stable.
  const sketch = createSketch(svg, 107)
  const step = Math.max(0, Math.min(3, props.step ?? 0))

  // Destinations outside the namespaces.
  sketch.rect(svg, 20, 10, 160, 44, 'ink-soft')
  sketch.text(svg, 100, 30, 'kube-dns', 'lbl', 'middle')
  sketch.text(svg, 100, 46, 'kube-system', 'sub', 'middle')

  sketch.rect(svg, 290, 10, 160, 44, 'ink-soft')
  sketch.text(svg, 370, 30, 'internet', 'lbl', 'middle')
  sketch.text(svg, 370, 46, '169.254.169.254', 'sub mono', 'middle')

  // Pods, one per namespace.
  sketch.ellipse(svg, 100, 150, 68, 30, 'ink-danger')
  sketch.text(svg, 100, 148, 'reservierung', 'lbl', 'middle')
  sketch.text(svg, 100, 163, '>_ shell', 'sub mono danger', 'middle')

  sketch.ellipse(svg, 100, 300, 68, 30)
  sketch.text(svg, 100, 305, 'zelte', 'lbl', 'middle')

  sketch.ellipse(svg, 370, 204, 66, 30, step >= 1 ? 'ink' : 'ink-soft')
  sketch.text(svg, 370, 202, 'payment', 'lbl', 'middle')
  sketch.text(svg, 370, 218, step >= 1 ? 'default-deny' : 'no policy', 'sub', 'middle')

  for (const [name, [x1, y1, x2, y2, mx, my]] of Object.entries(PATHS)) {
    const state = STATES[name as keyof typeof PATHS][step]
    sketch.arrow(svg, x1, y1, x2, y2, INK[state])
    const [mark, cls] = MARK[state]
    sketch.text(svg, mx, my, mark, cls, 'middle')
  }
}

onMounted(draw)
watch(() => props.step, draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="NetworkPolicy steps: default-deny in payment, allow reservierung to payment, restrict reservierung egress to DNS and payment"
  />
</template>
