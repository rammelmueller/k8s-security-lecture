# Kubernetes Security

Lecture deck for the Kubernetes Security lecture. Built with [Slidev](https://sli.dev)
and the neversink theme (`slidev-theme-neversink-rammelmueller`), scaffolded from
`_template/slidev-lecture/`.

## Usage

Run inside the presentations workspace so the root `shell.nix`/`.envrc` provide
Node 24, pnpm (via corepack) and poppler-utils. Chromium comes from the system
PATH; override with `$CHROMIUM`.

```bash
pnpm install
pnpm dev            # dev server at http://localhost:3040
pnpm build          # static build -> dist/
pnpm export         # PDF -> lecture-k8s-security.pdf
./export-slides.sh  # PNG visual check -> _tmp/
```

## Layout

- `slides.md` — slide content (currently just the cover)
- `styles.css` — design token block + minimal deck rules
- `AGENTS.md` — dev loop, visual checks and design rules for agent work
- `export-slides.sh` — PNG feedback loop (see `AGENTS.md` for ranges/clicks)

## Style

The visual identity lives in the `:root` block at the top of `styles.css` and is
mapped onto the neversink theme variables. Retune colors/fonts there; to swap
themes, change `theme:` in `slides.md` and the theme dependency in
`package.json`, then `pnpm install`.
