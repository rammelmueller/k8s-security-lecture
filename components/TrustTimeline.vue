<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 960
const H = 262
// [badge, title, tagline, topics covered in that stage]
const steps: [string, string, string, string[]][] = [
  ['Stage 0', 'Hello cluster', 'everything is trusted', ['API server, kubeconfig', 'ServiceAccounts', 'Namespaces', 'Secrets']],
  ['Stage 1', 'Going live', 'the world is hostile', ['OIDC', 'RBAC', 'Ingress, Gateway API']],
  ['Stage 2', 'Assume breach', 'our workloads fall', ['securityContext', 'Pod Security Standards', 'NetworkPolicy']],
  ['Stage 3', 'More teams', 'people make mistakes', ['Tenancy by namespace', 'Policy as code', 'Quotas, GitOps']],
  ['Stage 4', 'Trust images', 'CI can be malicious', ['Tags vs. digests', 'Image signing', 'Minimal images']],
  ['Stage 5', 'Prove and detect', 'prevention fails', ['Audit logging', 'Runtime detection', 'Encryption at rest']],
  ['Outlook', 'Hostile tenants', 'tenants are attackers', ['RuntimeClass sandboxes', 'vCluster', 'SPIFFE identities']],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 97)
  const start = W / 2 - 3 * 138
  const step = 138

  sketch.arrow(svg, start - 20, 110, start + step * 6 + 20, 110, 'ink-soft')

  steps.forEach(([stage, title, sub, topics], index) => {
    const x = start + index * step
    const outlook = index === steps.length - 1
    sketch.circle(svg, x, 110, 18, outlook ? 'ink-soft dashed' : 'ink')
    // Stage badge, same look as .stage-tag in the slide titles.
    const group = document.createElementNS('http://www.w3.org/2000/svg', 'g')
    group.setAttribute('transform', `rotate(-2 ${x} 46)`)
    group.setAttribute('class', outlook ? 'tag outlook' : `tag s${index}`)
    // Torn tape ends: same outline as the clip-path on .stage-tag.
    const tag = document.createElementNS('http://www.w3.org/2000/svg', 'polygon')
    const tape = [[0, 3], [100, 0], [99.2, 18], [100, 37], [99, 58], [99.8, 79], [99.2, 100],
      [0.6, 97], [0, 81], [1, 62], [0.2, 41], [1, 20]]
    tag.setAttribute('points', tape.map(([px, py]) => `${x - 34 + px * 0.68},${34 + py * 0.23}`).join(' '))
    tag.setAttribute('class', 'tag-box')
    group.appendChild(tag)
    sketch.text(group, x, 50, stage, 'tag-text', 'middle')
    svg.appendChild(group)
    sketch.text(svg, x, 78, title, 'lbl', 'middle')
    sketch.text(svg, x, 155, sub, 'sub', 'middle')
    topics.forEach((topic, row) => sketch.text(svg, x, 190 + row * 18, topic, 'topic', 'middle'))
  })
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg trust-timeline"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Wiesnly security maturity timeline"
  />
</template>

<style>
.rough-svg.trust-timeline .tag-box {
  fill: color-mix(in srgb, var(--stage-color, var(--deck-accent)) 26%, var(--deck-paper));
}

.rough-svg.trust-timeline .tag.outlook .tag-box {
  fill: none;
  stroke: var(--deck-accent);
  stroke-dasharray: 3 3;
}

.rough-svg.trust-timeline .tag-text {
  font-family: var(--deck-font-mono);
  font-size: 11px;
  font-weight: 500;
  fill: color-mix(in srgb, var(--stage-color, var(--deck-accent)) 70%, var(--deck-ink));
}

.rough-svg.trust-timeline .topic {
  font-family: var(--deck-font-body);
  font-size: 11.5px;
  fill: var(--deck-muted);
}

.rough-svg.trust-timeline .tag.outlook .tag-text {
  fill: var(--deck-accent);
}
</style>
