<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 520
const H = 304

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 41)

  sketch.rect(svg, 8, 8, 504, 288, 'ink')
  sketch.text(svg, 26, 36, 'client certificate', 'title')
  sketch.text(svg, 494, 36, 'X.509', 'zone', 'end')

  sketch.text(svg, 26, 74, 'Issuer', 'sub')
  sketch.text(svg, 112, 74, 'kubernetes-ca', 'lbl mono')
  sketch.text(svg, 494, 74, '✓ signed by cluster CA', 'sub ok', 'end')

  sketch.text(svg, 26, 102, 'Validity', 'sub')
  sketch.text(svg, 112, 102, '2026-01-01 → 2027-01-01', 'lbl mono')
  sketch.text(svg, 494, 102, 'one year', 'sub', 'end')

  sketch.line(svg, 26, 118, 494, 118, 'ink-zone dashed')

  sketch.text(svg, 26, 144, 'Subject', 'sub')
  sketch.text(svg, 40, 174, 'CN = kubernetes-admin', 'lbl mono')
  sketch.arrow(svg, 214, 170, 346, 170)
  sketch.text(svg, 360, 174, 'username', 'lbl')

  sketch.text(svg, 40, 204, 'O  = kubeadm:cluster-admins', 'lbl mono')
  sketch.arrow(svg, 276, 200, 346, 200)
  sketch.text(svg, 360, 204, 'groups → RBAC', 'lbl')

  sketch.line(svg, 26, 222, 494, 222, 'ink-zone dashed')

  sketch.text(svg, 26, 250, 'Public key', 'sub')
  sketch.text(svg, 112, 250, 'ECDSA P-256', 'lbl mono')
  sketch.text(svg, 494, 250, 'private key stays in kubeconfig', 'sub', 'end')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg certificate-anatomy"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="A client certificate with issuer, validity, subject and public key. The subject CN is the username and O is the groups for RBAC."
  />
</template>
