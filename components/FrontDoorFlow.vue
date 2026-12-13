<script setup lang="ts">
// The front door, set up: the customer's HTTPS ends at the ingress
// controller. With `automated`, the certificate Secret and cert-manager fade
// in. From the controller to the pods it is plain HTTP by default; with
// `encrypted`, that hop turns green (mesh mTLS or Cilium).
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

defineProps<{ automated?: boolean, encrypted?: boolean }>()

const svgEl = ref<SVGSVGElement | null>(null)
const W = 520
const H = 292

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 29)

  // Customer outside the cluster.
  sketch.circle(svg, 40, 128, 22)
  sketch.path(svg, 'M 27 178 C 26 146, 54 146, 53 178')
  sketch.text(svg, 40, 196, 'customer', 'sub', 'middle')

  // Cluster boundary.
  sketch.rect(svg, 150, 8, 362, 278, 'ink-soft dashed')
  sketch.text(svg, 162, 278, 'CLUSTER', 'zone')

  // HTTPS up to the ingress controller.
  sketch.text(svg, 108, 140, 'HTTPS', 'lbl ok', 'middle')
  sketch.arrow(svg, 72, 152, 186, 152, 'ink-ok')
  sketch.text(svg, 108, 172, 'wiesnly.de', 'sub mono ok', 'middle')

  // The ingress controller terminates TLS.
  sketch.rect(svg, 190, 118, 124, 66)
  sketch.text(svg, 252, 140, 'Ingress', 'title', 'middle')
  sketch.text(svg, 252, 156, 'controller', 'sub', 'middle')
  sketch.text(svg, 252, 172, 'terminates TLS', 'sub ok', 'middle')

  // Certificate: Secret, kept fresh by cert-manager (shown on the click).
  const auto = document.createElementNS('http://www.w3.org/2000/svg', 'g')
  auto.setAttribute('class', 'auto')
  svg.appendChild(auto)
  sketch.rect(auto, 190, 30, 124, 46)
  sketch.text(auto, 252, 50, 'Secret', 'lbl', 'middle')
  sketch.text(auto, 252, 66, 'wiesnly-tls', 'sub mono', 'middle')
  sketch.arrow(auto, 252, 78, 252, 114, 'ink-soft dashed')

  sketch.rect(auto, 368, 30, 132, 46)
  sketch.text(auto, 434, 50, 'cert-manager', 'lbl', 'middle')
  sketch.text(auto, 434, 66, 'issues + renews', 'sub', 'middle')
  sketch.arrow(auto, 366, 53, 318, 53)

  // Plain HTTP from the controller to the pods.
  sketch.ellipse(svg, 440, 138, 58, 22)
  sketch.text(svg, 440, 142, 'reservierung', 'lbl', 'middle')
  sketch.ellipse(svg, 440, 226, 58, 22)
  sketch.text(svg, 440, 230, 'payment', 'lbl', 'middle')
  // Same hop twice: plain by default, encrypted (mesh or CNI) on the click.
  for (const [cls, ink, label, detail, textCls] of [
    ['plain', 'ink-write', 'plain HTTP', 'inside the cluster', 'write'],
    ['enc', 'ink-ok', 'encrypted', 'mesh mTLS or Cilium', 'ok'],
  ]) {
    const g = document.createElementNS('http://www.w3.org/2000/svg', 'g')
    g.setAttribute('class', cls)
    svg.appendChild(g)
    sketch.arrow(g, 318, 142, 378, 138, ink)
    sketch.arrow(g, 318, 172, 384, 218, ink)
    sketch.text(g, 252, 214, label, `lbl ${textCls}`, 'middle')
    sketch.text(g, 252, 230, detail, `sub ${textCls}`, 'middle')
  }
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg front-door-flow"
    :class="{ 'is-automated': automated, 'is-encrypted': encrypted }"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="HTTPS from the customer ends at the ingress controller; cert-manager renews its certificate; plain HTTP to the pods"
  />
</template>

<style>
.rough-svg.front-door-flow .auto {
  opacity: 0;
  transition: opacity 0.4s ease;
}

.rough-svg.front-door-flow.is-automated .auto {
  opacity: 1;
}

.rough-svg.front-door-flow .plain,
.rough-svg.front-door-flow .enc {
  transition: opacity 0.4s ease;
}

.rough-svg.front-door-flow .enc,
.rough-svg.front-door-flow.is-encrypted .plain {
  opacity: 0;
}

.rough-svg.front-door-flow.is-encrypted .enc {
  opacity: 1;
}
</style>
