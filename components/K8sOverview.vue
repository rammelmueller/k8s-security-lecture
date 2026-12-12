<script setup lang="ts">
import rough from 'roughjs/bundled/rough.esm.js'
import { onMounted, ref, watch } from 'vue'

const props = withDefaults(defineProps<{ active?: string[] }>(), {
  active: () => [],
})

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
const W = 960
const H = 400
const AREAS = [
  'cross',
  'access',
  'tenancy',
  'control',
  'admission',
  'network',
  'runtime',
  'host',
  'metadata',
  'supply',
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const rc = rough.svg(svg)
  const groups = new Map<string, SVGGElement>()
  let seed = 11

  for (const area of AREAS) {
    const g = document.createElementNS(NS, 'g')
    const state = props.active.length
      ? (props.active.includes(area) ? 'is-active' : 'is-dim')
      : ''
    g.setAttribute('class', `area ${state}`.trim())
    svg.appendChild(g)
    groups.set(area, g)
  }

  const group = (area: string) => groups.get(area)!
  const opts = (extra: Record<string, unknown> = {}) => ({
    roughness: 1.15,
    bowing: 1.5,
    strokeWidth: 1.6,
    seed: seed++,
    ...extra,
  })

  const shape = (area: string, node: SVGElement, cls = 'ink') => {
    node.setAttribute('class', cls)
    group(area).appendChild(node)
  }

  const rect = (area: string, x: number, y: number, w: number, h: number, cls = 'ink') =>
    shape(area, rc.rectangle(x, y, w, h, opts()) as unknown as SVGElement, cls)

  const line = (area: string, x1: number, y1: number, x2: number, y2: number, cls = 'ink') =>
    shape(area, rc.line(x1, y1, x2, y2, opts()) as unknown as SVGElement, cls)

  const circle = (area: string, x: number, y: number, d: number, cls = 'ink') =>
    shape(area, rc.circle(x, y, d, opts()) as unknown as SVGElement, cls)

  const ellipse = (area: string, x: number, y: number, rx: number, ry: number, cls = 'ink') =>
    shape(area, rc.ellipse(x, y, rx * 2, ry * 2, opts()) as unknown as SVGElement, cls)

  const text = (
    area: string,
    x: number,
    y: number,
    value: string,
    cls = 'lbl',
    anchor = 'start',
  ) => {
    const node = document.createElementNS(NS, 'text')
    node.setAttribute('x', String(x))
    node.setAttribute('y', String(y))
    node.setAttribute('class', cls)
    if (anchor !== 'start')
      node.setAttribute('text-anchor', anchor)
    node.textContent = value
    group(area).appendChild(node)
  }

  const arrow = (
    area: string,
    x1: number,
    y1: number,
    x2: number,
    y2: number,
    cls = 'ink',
  ) => {
    line(area, x1, y1, x2, y2, cls)
    const angle = Math.atan2(y2 - y1, x2 - x1)
    const length = 9
    const spread = Math.PI / 6
    line(
      area,
      x2,
      y2,
      x2 - length * Math.cos(angle - spread),
      y2 - length * Math.sin(angle - spread),
      cls,
    )
    line(
      area,
      x2,
      y2,
      x2 - length * Math.cos(angle + spread),
      y2 - length * Math.sin(angle + spread),
      cls,
    )
  }

  const person = (area: string, x: number, y: number) => {
    circle(area, x, y, 9)
    line(area, x, y + 4, x, y + 18)
    line(area, x - 8, y + 10, x + 8, y + 10)
    line(area, x, y + 18, x - 5, y + 26)
    line(area, x, y + 18, x + 5, y + 26)
  }

  rect('cross', 18, 4, 924, 28, 'ink-soft dashed')
  text(
    'cross',
    34,
    23,
    'Cross-cutting: secret management · audit logging · encryption (at rest / in transit) · high availability',
    'sub',
  )
  text('cross', 928, 23, 'out of scope: HA · encryption in use', 'sub danger', 'end')

  rect('access', 282, 42, 228, 84)
  person('access', 305, 56)
  person('access', 331, 56)
  person('access', 357, 56)
  text('access', 380, 64, 'Access management', 'title')
  text('access', 380, 81, 'RBAC · certs · SA · OIDC', 'sub')
  text('access', 380, 96, 'humans + workloads', 'sub')
  arrow('access', 282, 118, 146, 174)

  rect('tenancy', 540, 42, 196, 84)
  text('tenancy', 556, 64, 'Multi-tenancy', 'title')
  text('tenancy', 556, 82, 'namespaces as the unit', 'sub')
  text('tenancy', 556, 97, 'RBAC · quotas · PSA labels', 'sub')

  rect('control', 34, 140, 208, 170, 'ink-soft dashed')
  text('control', 44, 158, 'Control plane', 'title')
  rect('control', 90, 174, 112, 52)
  text('control', 146, 195, 'API server', 'title', 'middle')
  text('control', 146, 211, 'all writes go here', 'sub', 'middle')
  text('control', 146, 250, 'scheduler · controllers', 'sub', 'middle')
  rect('control', 52, 255, 78, 36)
  ellipse('control', 91, 255, 39, 7)
  ellipse('control', 91, 291, 39, 7)
  text('control', 91, 277, 'etcd', 'sub', 'middle')
  arrow('control', 146, 226, 101, 254)

  rect('admission', 262, 158, 112, 58)
  text('admission', 318, 178, 'Admission', 'title', 'middle')
  text('admission', 318, 194, 'PSA · Kyverno', 'sub', 'middle')
  text('admission', 318, 208, 'is this OK?', 'sub', 'middle')
  arrow('admission', 202, 190, 262, 190)

  rect('network', 455, 145, 180, 150)
  text('network', 465, 163, 'Networking', 'title')
  circle('network', 495, 200, 26)
  circle('network', 590, 200, 26)
  text('network', 495, 204, 'pod', 'sub', 'middle')
  text('network', 590, 204, 'pod', 'sub', 'middle')
  line('network', 508, 200, 577, 200, 'ink-soft')
  line('network', 542, 187, 542, 213, 'ink-soft dashed')
  text('network', 542, 226, 'NetPol', 'sub', 'middle')
  text('network', 465, 244, 'CNI · who talks to whom', 'sub')
  text('network', 465, 261, 'Ingress / HTTPRoute · TLS', 'sub')
  text('network', 465, 278, 'hostPort bypasses it', 'sub')
  arrow('network', 520, 295, 470, 330, 'ink-danger')
  text('network', 532, 315, 'SSRF', 'sub danger')

  rect('runtime', 675, 128, 268, 192)
  text('runtime', 685, 147, 'Runtime / pod security', 'title')
  rect('runtime', 695, 165, 86, 56)
  text('runtime', 738, 197, 'pod', 'sub', 'middle')
  text('runtime', 792, 180, 'kubelet', 'title')
  text('runtime', 792, 196, 'containerd', 'sub')
  text('runtime', 685, 250, 'Linux namespaces · cgroups', 'sub')
  text('runtime', 685, 267, 'least privilege · seccomp', 'sub')
  text('runtime', 685, 284, 'AppArmor · securityContext', 'sub')
  text('runtime', 685, 301, 'read-only FS · no :latest', 'sub')

  rect('host', 34, 330, 208, 58)
  text('host', 44, 348, 'Host / OS', 'title')
  text('host', 44, 365, 'boot · TPM · kernel', 'sub')
  text('host', 44, 380, 'deep dive out of scope', 'sub')

  rect('metadata', 342, 330, 188, 58)
  text('metadata', 354, 348, 'Cloud metadata API', 'title')
  text('metadata', 354, 365, '169.254.169.254', 'sub mono')
  text('metadata', 354, 380, 'hands out node credentials', 'sub danger')

  rect('supply', 680, 330, 262, 58)
  text('supply', 690, 348, 'Supply chain / registry', 'title')
  text('supply', 690, 365, 'scanning · distroless · cosign', 'sub')
  text('supply', 690, 380, 'signed artifacts only', 'sub')
  arrow('supply', 811, 330, 811, 322)
}

onMounted(draw)
watch(() => props.active, draw, { deep: true })
</script>

<template>
  <svg
    ref="svgEl"
    class="k8s-overview"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="Sketch map of the Kubernetes security surface"
  />
</template>

<style>
.k8s-overview {
  display: block;
  width: 100%;
  height: auto;
  overflow: visible;
}

.k8s-overview text {
  fill: var(--deck-accent);
  font-family: var(--deck-font-body);
}

.k8s-overview .title {
  font-size: 13px;
  font-weight: 600;
}

.k8s-overview .lbl {
  font-size: 12px;
  font-weight: 500;
}

.k8s-overview .sub {
  font-size: 10.5px;
  font-weight: 300;
  opacity: 0.82;
}

.k8s-overview .mono {
  font-family: var(--deck-font-mono);
}

.k8s-overview .danger {
  fill: var(--deck-danger);
  opacity: 1;
}

.k8s-overview .ink path {
  fill: none;
  stroke: var(--deck-accent);
  stroke-linecap: round;
}

.k8s-overview .ink-soft path {
  fill: none;
  stroke: var(--deck-accent);
  stroke-linecap: round;
  opacity: 0.55;
}

.k8s-overview .ink-danger path {
  fill: none;
  stroke: var(--deck-danger);
  stroke-linecap: round;
}

.k8s-overview .dashed path {
  stroke-dasharray: 5 6;
}

.k8s-overview .area {
  transition: opacity 0.2s ease;
}

.k8s-overview .area.is-dim {
  opacity: 0.18;
}
</style>
