<script setup lang="ts">
// OIDC login for kubectl as a sketched sequence diagram:
// you + kubectl, the identity provider and the API server; the ID token's
// path is drawn in the accent colour.
import { onMounted, ref } from 'vue'
import { createSketch } from './rough'

const svgEl = ref<SVGSVGElement | null>(null)
const NS = 'http://www.w3.org/2000/svg'
const W = 520
const H = 292

const X = { you: 78, idp: 266, api: 446 }
const HEAD_Y = 4
const HEAD_H = 40
const LIFE_END = 286

function group(svg: SVGSVGElement, cls: string) {
  const g = document.createElementNS(NS, 'g')
  g.setAttribute('class', cls)
  svg.appendChild(g)
  return g
}

function draw() {
  const svg = svgEl.value
  if (!svg)
    return

  svg.replaceChildren()
  const sketch = createSketch(svg, 57)
  const ink = group(svg, 'layer')
  const tok = group(svg, 'layer tok')

  // Step badge: small circle with the step number, left of the label.
  const badge = (g: SVGElement, x: number, y: number, n: number) => {
    sketch.circle(g, x, y - 4, 15)
    sketch.text(g, x, y, String(n), 'num', 'middle')
  }

  // Actors and lifelines.
  const heads: [keyof typeof X, string, string][] = [
    ['you', 'you + kubectl', 'kubelogin plugin'],
    ['idp', 'Identity provider', 'Keycloak, Entra ID, …'],
    ['api', 'API server', 'trusts the issuer'],
  ]
  for (const [key, title, sub] of heads) {
    const x = X[key]
    sketch.rect(ink, x - 66, HEAD_Y, 132, HEAD_H)
    sketch.text(ink, x, HEAD_Y + 18, title, 'title', 'middle')
    sketch.text(ink, x, HEAD_Y + 32, sub, 'sub', 'middle')
    sketch.line(ink, x, HEAD_Y + HEAD_H + 2, x, LIFE_END, 'soft dashed')
  }

  // 1: log in at the IdP.
  let y = 80
  badge(ink, X.you + 16, y - 8, 1)
  sketch.text(ink, X.you + 28, y - 8, 'log in: password + MFA', 'lbl')
  sketch.arrow(ink, X.you + 4, y, X.idp - 4, y)

  // 2: the IdP hands back a signed ID token.
  y = 118
  badge(tok, X.you + 16, y - 8, 2)
  sketch.text(tok, X.you + 28, y - 8, 'ID token (+ refresh token)', 'lbl')
  sketch.arrow(tok, X.idp - 4, y, X.you + 4, y)

  // 3: kubectl sends it with every request.
  y = 156
  badge(tok, X.you + 16, y - 8, 3)
  sketch.text(tok, X.you + 28, y - 8, 'Authorization: Bearer <ID token>', 'lbl mono-sm')
  sketch.arrow(tok, X.you + 4, y, X.api - 4, y)

  // Keys come from the issuer once, not per request.
  y = 186
  sketch.arrow(ink, X.idp + 4, y, X.api - 4, y, 'soft dashed')
  sketch.text(ink, (X.idp + X.api) / 2, y - 6, 'signing keys, cached', 'sub', 'middle')

  // 4: the API server checks the token and maps claims to user + groups.
  y = 200
  const paper = document.createElementNS(NS, 'rect')
  for (const [k, v] of Object.entries({ x: X.api - 62, y, width: 124, height: 50, class: 'paper' }))
    paper.setAttribute(k, String(v))
  ink.appendChild(paper)
  sketch.rect(ink, X.api - 62, y, 124, 50)
  badge(ink, X.api - 46, y + 18, 4)
  sketch.text(ink, X.api - 34, y + 18, 'verify signature', 'lbl')
  sketch.text(ink, X.api, y + 34, 'iss · aud · exp', 'sub mono', 'middle')
  sketch.text(ink, X.api, y + 46, 'claims → user + groups', 'sub', 'middle')

  // 5: RBAC decides, the response goes back.
  y = 276
  badge(ink, X.you + 16, y - 8, 5)
  sketch.text(ink, X.you + 28, y - 8, 'RBAC on the groups → response', 'lbl')
  sketch.arrow(ink, X.api - 4, y, X.you + 4, y)
}

onMounted(draw)
</script>

<template>
  <svg
    ref="svgEl"
    class="rough-svg oidc-flow"
    :viewBox="`0 0 ${W} ${H}`"
    role="img"
    aria-label="OIDC login: kubectl gets an ID token from the identity provider and sends it to the API server"
  />
</template>

<style>
.rough-svg.oidc-flow .layer path {
  fill: none;
  stroke: var(--deck-ink);
  stroke-linecap: round;
}

.rough-svg.oidc-flow .layer text {
  fill: var(--deck-ink);
  /* Paper halo so labels stay readable where they cross a lifeline. */
  paint-order: stroke;
  stroke: var(--deck-paper);
  stroke-width: 4px;
  stroke-linejoin: round;
}

.rough-svg.oidc-flow .paper {
  fill: var(--deck-paper);
}

.rough-svg.oidc-flow .layer.tok path {
  stroke: var(--deck-accent);
}

.rough-svg.oidc-flow .layer.tok text {
  fill: var(--deck-accent);
}

.rough-svg.oidc-flow .soft path {
  opacity: 0.45;
}

.rough-svg.oidc-flow .dashed path {
  stroke-dasharray: 5 6;
}

.rough-svg.oidc-flow .title {
  font-size: 12.5px;
  font-weight: 600;
}

.rough-svg.oidc-flow .lbl {
  font-size: 11px;
  font-weight: 500;
}

.rough-svg.oidc-flow .mono-sm {
  font-family: var(--deck-font-mono);
  font-size: 10px;
}

.rough-svg.oidc-flow .num {
  font-size: 9px;
  font-weight: 600;
}
</style>
