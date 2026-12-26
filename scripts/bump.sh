#!/usr/bin/env bash
# One version for the whole suite: scripts/bump.sh 1.0.1 sets VERSION, every
# addon folder's TOC and the core's IMF.version, and gathers the files in
# notes/ (one per change; notes/README.md) under 1.0.1 in the changelog and
# on the What's new page (ImmersedForever/WhatsNew.lua). Read both over, then
# push: the Release workflow publishes it. Needs Lua, as the tests do.
set -euo pipefail
v="$1"
lua="$(command -v lua5.1 || command -v lua || true)"
[ -n "$lua" ] || { echo "Lua is missing: sudo apt-get install lua5.1"; exit 1; }
# (first: a notes file that doesn't read right stops it here, nothing changed)
"$lua" scripts/notes.lua "$v"
echo "$v" > VERSION
for toc in ImmersedForever*/ImmersedForever*.toc; do
  sed -i "s/^## Version: .*/## Version: $v/" "$toc"
done
sed -i "s/^IMF.version = \".*\"/IMF.version = \"$v\"/" ImmersedForever/Core.lua
echo "version $v"
