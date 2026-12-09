#!/usr/bin/env bash
# One version for the whole suite: scripts/bump.sh 1.0.1 sets VERSION, every
# addon folder's TOC and the core's IMF.version. Then add "## 1.0.1" to the
# changelog and push: the Release workflow publishes it.
set -euo pipefail
v="$1"
echo "$v" > VERSION
for toc in ImmersedForever*/ImmersedForever*.toc; do
  sed -i "s/^## Version: .*/## Version: $v/" "$toc"
done
sed -i "s/^IMF.version = \".*\"/IMF.version = \"$v\"/" ImmersedForever/Core.lua
echo "version $v"
