# Lecture deck — agent guide

This deck is a Slidev presentation. Content lives in `slides.md`; the visual
system is the neversink theme plus a small, swap-friendly token block in
`styles.css`.

## Dev environment

- Assume the dev server is already running at <http://localhost:3040>. Do not
  start it. Only if it is unreachable: `pnpm dev` (port is fixed to 3040).
- Use `pnpm` only — never `npm` (it creates a broken mixed `node_modules`).
- Run `pnpm install` once after cloning.
- The workspace root provides Node 24, corepack and poppler-utils via
  `shell.nix`/`.envrc`; `direnv allow` once at the workspace root is enough.
  Chromium comes from the system PATH (override with `$CHROMIUM`).

## Visual feedback loop

`./export-slides.sh` renders PNGs to `_tmp/` (gitignored). Use it whenever
something visible changed (layout, CSS, slide content); overflows and
misalignment are invisible in Markdown. Pure presenter-note edits need no
export.

| Command | Effect |
|---|---|
| `./export-slides.sh` | all slides → `_tmp/slides/` |
| `./export-slides.sh 5` / `5-8` / `5,7,12-14` | only those slides |
| `./export-slides.sh -c 5` | one PNG per click step |
| `./export-slides.sh -o before` | label the run → `_tmp/before/` |
| `pnpm export` | PDF export → `<deck-name>.pdf` |

For quick live checks, use the Playwright MCP against the running dev server at
`:3040`. Playwright's bundled Chromium does not run on NixOS, so the export
scripts use the system Chromium (`$CHROMIUM` overrides it). The `FloatingVue`
console errors during export are known upstream noise and are filtered out.

**Sandbox fallback:** `slidev export` starts a local server, so a sandbox that
forbids TCP `listen` fails with `EACCES`/`ERR_SYSTEM_ERROR`. In that case build
a static copy and screenshot it with the system browser:

```bash
pnpm exec slidev build --base ./ --router-mode hash -o _tmp/dist-file
chromium --headless=new --no-sandbox --disable-dev-shm-usage \
  --allow-file-access-from-files --disable-web-security \
  --user-data-dir="${TMPDIR:-/tmp}/chromium-profile" \
  --window-size=1280,720 --virtual-time-budget=15000 \
  --screenshot=_tmp/slide.png \
  "file://$PWD/_tmp/dist-file/index.html#/1"
```

Replace `#/1` with `#/2`, `#/3`, … for other slides (click states are not
available this way). Run `pnpm export` outside the sandbox for the real PDF.

## Theme and style tokens

- Theme: `neversink-rammelmueller` (fork of
  [slidev-theme-neversink](https://github.com/gureckis/slidev-theme-neversink)),
  pinned in `package.json` and selected by `theme:` in `slides.md`.
- **To switch the look:** change `theme:` in `slides.md`, update the theme
  dependency in `package.json`, run `pnpm install`, then edit or replace the
  token block at the top of `styles.css`. Retuning colors/fonts runs entirely
  through that block; swapping to a non-neversink theme additionally requires
  reworking slides that use neversink layouts/components.
- **Hacking on the theme locally:** point `theme:` at the fork checkout instead
  of the package, e.g. from a top-level deck
  `theme: ../slidev-theme-neversink/`, then restart the dev server. Switch back
  to `neversink-rammelmueller` before committing.
- Keep slide markup free of raw hex colors and per-slide font overrides.
- Never use a universal `*` selector for font size/weight in `styles.css`: it
  overrides inherited values and breaks nested rules. Put base values on
  `.slidev-layout` and write specific rules as `.slidev-layout .foo`.

## Design conventions

- Preferred layouts: `cover`, `default`, `two-cols-title`, `two-cols`,
  `image-right`, `section`, `quote`, `full`.
- Typography: Roboto / Roboto Mono / Roboto Condensed (configured in
  `slides.md` frontmatter).
- Highlights: `==marked text==` (neversink marker); `::note::` for the visible
  footer slot; `<StickyNote>` for handwritten asides; `<mdi-… />` for icons.
- Slide titles are always `h1`. Use `#` (or raw `<h1>` when a smaller size is
  needed) and keep `##`/`####` for content sub-structure only.
- Keep new slides consistent with the deck's established patterns instead of
  introducing a second color or typography system.
- Available for later diagrams: `roughjs` (hand-drawn SVG sketches). Do not add
  Excalidraw or other addons unless asked.

## Presenter notes

Presenter notes (`<!-- … -->`) belong to the speaker. Never edit, rewrite,
reformat or delete existing notes. New slides get no notes (or an empty block)
unless explicitly asked; suggestions go into the chat, not the notes.
