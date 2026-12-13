<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 430
const H = 420
const BOX_X = 70
const BOX_W = 250
const BOX_H = 30
const STEP = 41
const TOP = 14

const steps = [
  ['Client', 'kubectl, pod, controller'],
  ['TLS', 'encrypted channel'],
  ['Authentication', 'who are you?'],
  ['Authorization', 'may you do this?'],
  ['Mutating admission', 'may change it'],
  ['Validating admission', 'is this OK?'],
  ['etcd', 'stored as data'],
  ['Controllers / scheduler', 'react to state'],
  ['Kubelet / runtime', 'make it real'],
]
// [label, first step, last step]
const zones: [string, number, number][] = [
  ['TRANSPORT', 0, 1],
  ['CHECKPOINTS', 2, 5],
  ['STATE', 6, 6],
  ['ACTION', 7, 8],
]
const checkpoint = (i: number) => i >= 2 && i <= 5
// Steps only writes reach; reads are answered after authorization.
const isWrite = (i: number) => i >= 4
const boxTop = (i: number) => TOP + i * STEP

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 31)

  zones.forEach(([label, from, to]) => {
    const y1 = boxTop(from) + 3
    const y2 = boxTop(to) + BOX_H - 3
    const x = 48
    sketch.line(svg, x, y1, x, y2, 'ink-soft')
    sketch.line(svg, x, y1, x + 8, y1, 'ink-soft')
    sketch.line(svg, x, y2, x + 8, y2, 'ink-soft')
    sketch.text(svg, 0, 0, label, 'zone mono', 'middle')
    const t = svg.lastChild as SVGTextElement
    t.setAttribute('transform', `translate(36 ${(y1 + y2) / 2}) rotate(-90)`)
  })

  steps.forEach(([title, sub], index) => {
    const y = boxTop(index)
    const write = isWrite(index)
    const ink = write ? 'ink-write' : checkpoint(index) ? 'ink' : 'ink-soft'
    const tone = write ? ' write' : ''
    sketch.rect(svg, BOX_X, y, BOX_W, BOX_H, ink)
    sketch.text(svg, BOX_X + 10, y + 19, String(index + 1).padStart(2, '0'), `step mono${tone}`)
    sketch.text(svg, BOX_X + 34, y + 19, title, `lbl${tone}`)
    sketch.text(svg, BOX_X + BOX_W - 10, y + 19, sub, `sub${tone}`, 'end')
    if (index < steps.length - 1) {
      const arrowInk = isWrite(index + 1) ? 'ink-write' : 'ink'
      sketch.arrow(svg, BOX_X + BOX_W / 2, y + BOX_H + 1, BOX_X + BOX_W / 2, y + STEP - 1, arrowInk)
    }
  })

  // Reads leave the pipeline after authorization.
  const y = boxTop(3) + BOX_H / 2
  sketch.arrow(svg, BOX_X + BOX_W + 2, y, BOX_X + BOX_W + 34, y)
  sketch.text(svg, BOX_X + BOX_W + 40, y - 3, 'reads', 'lbl')
  sketch.text(svg, BOX_X + BOX_W + 40, y + 12, 'answered here', 'sub')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Life of a Kubernetes API request"
  />
</template>
