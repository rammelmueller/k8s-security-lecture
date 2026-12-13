<script setup lang="ts">
// How RBAC assembles a user's permissions: jane's request reaches the API
// server, which matches her user + groups against the cached bindings. Each
// binding points to a role; her rights are the union of all bound roles.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const W = 380
const H = 344

// Bindings (who + where) on the left, roles (what) on the right.
const COL = { bind: 6, role: 220 }
const BOX = { bind: 184, role: 154, h: 58 }
const ROWS: [number, string, string, string, string, string][] = [
  [198, 'RoleBinding', 'ns: reservierung', 'group: team-reservierung', 'Role pod-editor', 'pods: create, get, list'],
]

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 41)

  // jane and her identity, as handed over by authentication.
  sketch.circle(svg, 34, 26, 22)
  sketch.path(svg, 'M 21 76 C 20 44, 48 44, 47 76')
  sketch.text(svg, 64, 44, 'jane', 'title')

  // What authentication handed over: the whoami output as a code panel.
  const panel = document.createElementNS('http://www.w3.org/2000/svg', 'rect')
  for (const [k, v] of Object.entries({ x: 6, y: 90, width: 296, height: 58, rx: 3, class: 'panel' }))
    panel.setAttribute(k, String(v))
  svg.appendChild(panel)
  sketch.text(svg, 16, 107, '$ kubectl auth whoami', 'who muted')
  sketch.text(svg, 16, 123, 'Username  jane@wiesnly.de', 'who')
  sketch.text(svg, 16, 139, 'Groups    [team-reservierung system:authenticated]', 'who')

  // The request and the API server.
  sketch.text(svg, 236, 36, 'create pods', 'lbl mono', 'middle')
  sketch.arrow(svg, 190, 46, 284, 46)
  sketch.text(svg, 236, 62, '-n reservierung', 'sub mono', 'middle')
  sketch.circle(svg, 326, 46, 78)
  sketch.text(svg, 326, 44, 'API', 'title', 'middle')
  sketch.text(svg, 326, 58, 'server', 'sub', 'middle')

  // Bindings and roles, watched and cached by the API server.
  sketch.text(svg, COL.bind, 184, 'BINDINGS: WHO + WHERE', 'zone')
  sketch.text(svg, COL.role, 184, 'ROLES: WHAT', 'zone')
  sketch.arrow(svg, 352, 192, 336, 90, 'ink-soft dashed')

  for (const [y, kind, scope, subject, role, rules] of ROWS) {
    sketch.rect(svg, COL.bind, y, BOX.bind, BOX.h)
    sketch.text(svg, COL.bind + 10, y + 18, kind, 'lbl')
    sketch.text(svg, COL.bind + 10, y + 33, scope, 'sub')
    sketch.text(svg, COL.bind + 10, y + 48, subject, 'sub mono')
    sketch.arrow(svg, COL.bind + BOX.bind + 2, y + BOX.h / 2, COL.role - 4, y + BOX.h / 2)
    sketch.rect(svg, COL.role, y, BOX.role, BOX.h)
    sketch.text(svg, COL.role + 10, y + 22, role, 'lbl')
    sketch.text(svg, COL.role + 10, y + 40, rules, 'sub mono')
  }

  // Result: the union of all bound roles decides.
  sketch.text(svg, W / 2, 290, 'jane\'s rights = union of all bound roles', 'lbl', 'middle')
  sketch.text(svg, W / 2, 314, '✓ create pods -n reservierung → allowed', 'sub mono ok', 'middle')
  sketch.text(svg, W / 2, 332, '✗ get secrets -n payment → 403', 'sub mono danger', 'middle')
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg rbac-flow"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="RBAC: the API server matches jane's groups against bindings; her rights are the union of the bound roles"
  />
</template>

<style>
/* Mono is wider than the body font: keep labels inside their boxes. */
.rough-svg.rbac-flow .sub.mono {
  font-size: 9.5px;
}

.rough-svg.rbac-flow .panel {
  fill: var(--deck-panel);
}

.rough-svg.rbac-flow .who {
  font-family: var(--deck-font-mono);
  font-size: 9.5px;
  white-space: pre;
  fill: var(--deck-ink);
}

.rough-svg.rbac-flow .who.muted {
  fill: var(--deck-muted);
}
</style>
