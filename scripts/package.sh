#!/usr/bin/env bash
# Packages Immersed Forever for a GitHub release: one zip holding every addon
# folder (the core, ImmersedForever, and each component, ImmersedForever_*),
# plus the BigWigs packager's release.json naming the game flavor, the way
# Lightforge (and instawow / WowUp) install from GitHub. One version for the
# whole suite, in VERSION; the release is tagged v<version>.
#
#   scripts/package.sh            -> dist/ImmersedForever-<version>.zip
set -euo pipefail
version="$(tr -d ' \r\n' < VERSION)"
folders=(ImmersedForever ImmersedForever_*/)
folders=("${folders[@]%/}")
for f in "${folders[@]}"; do
  toc="$f/$f.toc"
  [ -f "$toc" ] || { echo "$toc missing"; exit 1; }
  v=$(sed -n 's/^## Version: *//p' "$toc" | tr -d '\r')
  [ "$v" = "$version" ] || { echo "$toc says $v, VERSION says $version (scripts/bump.sh $version)"; exit 1; }
done
interface=$(sed -n 's/^## Interface: *//p' ImmersedForever/ImmersedForever.toc | tr -d '\r' | tr ',' '\n' | tr -d ' ' | sort -n | tail -1)
rm -rf dist && mkdir -p dist/stage
for f in "${folders[@]}"; do cp -r "$f" dist/stage/; cp LICENSE "dist/stage/$f/LICENSE"; done
zip_name="ImmersedForever-$version.zip"
(cd dist/stage && zip -qr "../$zip_name" "${folders[@]}" -x '*.DS_Store')
rm -rf dist/stage
cat > dist/release.json <<JSON
{
  "releases": [
    {
      "name": "ImmersedForever",
      "version": "$version",
      "filename": "$zip_name",
      "nolib": false,
      "metadata": [
        { "flavor": "forever", "interface": $interface },
        { "flavor": "classic", "interface": $interface }
      ]
    }
  ]
}
JSON
# the release notes: this version's section of the changelog
awk -v head="## $version" '
  $0 == head { on = 1; next }
  on && /^## / { exit }
  on { print }' CHANGELOG.md > dist/notes.md
[ -s dist/notes.md ] || echo "Immersed Forever $version" > dist/notes.md
echo "packaged dist/$zip_name (${folders[*]}; interface $interface)"
