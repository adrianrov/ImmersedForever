#!/usr/bin/env bash
# One version for the whole suite: scripts/bump.sh 1.0.1 sets VERSION, every
# addon folder's TOC and the core's IMF.version, and turns "Unreleased" into
# 1.0.1 in the changelog and on the What's new page (ImmersedForever/
# WhatsNew.lua). Check the changelog's heading, then push: the Release
# workflow publishes it.
set -euo pipefail
v="$1"
echo "$v" > VERSION
for toc in ImmersedForever*/ImmersedForever*.toc; do
  sed -i "s/^## Version: .*/## Version: $v/" "$toc"
done
sed -i "s/^IMF.version = \".*\"/IMF.version = \"$v\"/" ImmersedForever/Core.lua
# what was "Unreleased" is this version now: the What's new page and the changelog
sed -i "s/version = \"Unreleased\"/version = \"$v\"/" ImmersedForever/WhatsNew.lua
sed -i "s/^## Unreleased$/## $v/" CHANGELOG.md
echo "version $v"
