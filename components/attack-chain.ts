// Shared data for AttackChain and AttackChainMorph.

// [title, mono detail, why]
export const STEPS: [string, string, string][] = [
  ['SSRF', 'app fetches URL', 'internal URLs too'],
  ['Metadata API', '169.254.169.254', 'no header needed'],
  ['Node credentials', 'kube-env', 'kubelet cert + key'],
  ['List pods', 'API call', 'acting as the node'],
  ['Read Secret', 'token', 'more rights'],
  ['exec → root', 'in container', 'on any pod'],
]

// [label, first step, last step]
export const ZONES: [string, number, number][] = [
  ['APP', 0, 0],
  ['CLOUD METADATA', 1, 2],
  ['KUBERNETES API', 3, 4],
  ['CONTAINER', 5, 5],
]

// Row geometry (viewBox width 960).
export const BOX_W = 140
export const BOX_H = 104
export const GAP = 16
export const X0 = 20
export const boxLeft = (i: number) => X0 + i * (BOX_W + GAP)
