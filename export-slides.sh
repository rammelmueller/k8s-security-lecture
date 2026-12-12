#!/usr/bin/env bash
#
# Render slides to PNG so layout can be checked visually (overflows, alignment,
# click steps). Output goes to ./_tmp/<name>/ — gitignored, keep as many
# labelled runs side by side as you like to compare before/after.
#
#   ./export-slides.sh                 all slides            -> _tmp/slides/
#   ./export-slides.sh 5               only slide 5
#   ./export-slides.sh 5-8             slides 5 through 8
#   ./export-slides.sh 5,7,12-14       list and ranges
#   ./export-slides.sh -c 5            one PNG per click step
#   ./export-slides.sh -o before       label the run -> _tmp/before/
#
# Playwright's bundled Chromium cannot start on NixOS (it is linked against FHS
# paths that do not exist; `playwright install-deps` does not help). We point
# Slidev at the system browser instead. Override with $CHROMIUM if needed.

set -euo pipefail
cd "$(dirname "$0")"

# Some sandboxes (e.g. nono) block getifaddrs, which makes
# os.networkInterfaces() throw inside Slidev's port probe. Pinning HOST to
# loopback keeps the export server local and avoids that call.
export HOST="${HOST:-127.0.0.1}"

name=slides
with_clicks=

while getopts ":co:h" opt; do
  case "$opt" in
    c) with_clicks=1 ;;
    o) name=$OPTARG ;;
    h) sed -n '3,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "usage: $0 [-c] [-o NAME] [RANGE]   (-h for help)" >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))

chromium=${CHROMIUM:-$(command -v chromium 2>/dev/null || true)}
if [ -z "$chromium" ] || [ ! -x "$chromium" ]; then
  echo "error: no usable chromium found. Install one or set \$CHROMIUM." >&2
  exit 1
fi

out="_tmp/$name"
args=(--format png --executable-path "$chromium" --output "$out")
[ -n "$with_clicks" ] && args+=(--with-clicks)
[ $# -gt 0 ] && args+=(--range "$1")

rm -rf "$out"

# The FloatingVue/twoslash console errors are known upstream noise on every
# export; drop them so real failures stay visible.
if ! pnpm exec slidev export "${args[@]}" 2>&1 \
     | grep -vE 'FloatingVue|twoslash|floating-vue|runtime-core|@slidev/client|client\.mjs|main\.ts|^ +at ' ; then
  echo "export failed" >&2
  exit 1
fi

echo
echo "→ $out"
ls -1 "$out"
