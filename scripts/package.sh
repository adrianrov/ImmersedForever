#!/usr/bin/env bash
# Packages one component for a GitHub release, the way Lightforge (and
# instawow / WowUp) install from GitHub: a zip whose top level is the addon
# folder, plus the BigWigs packager's release.json naming the game flavor.
#
#   scripts/package.sh Core 0.9.0     -> dist/ImmersedForever-0.9.0.zip
#   scripts/package.sh Lens 0.9.0     -> dist/ImmersedForever_Lens-0.9.0.zip
#
# The tag a release is made from is <Component>/<version> (Core/0.9.0), so
# Lightforge can follow each component on its own: adrianrov/ImmersedForever@Lens
set -euo pipefail
component="$1"; version="$2"
if [ "$component" = "Core" ]; then folder="ImmersedForever"; else folder="ImmersedForever_${component}"; fi
toc="$folder/$folder.toc"
[ -f "$toc" ] || { echo "no component '$component' ($toc missing)"; exit 1; }
tocversion=$(sed -n 's/^## Version: *//p' "$toc" | tr -d '\r')
[ "$tocversion" = "$version" ] || { echo "$toc says $tocversion, the tag says $version"; exit 1; }
interface=$(sed -n 's/^## Interface: *//p' "$toc" | tr -d '\r' | tr ',' '\n' | tr -d ' ' | sort -n | tail -1)

rm -rf dist && mkdir -p dist/stage
cp -r "$folder" dist/stage/
zip_name="$folder-$version.zip"
(cd dist/stage && zip -qr "../$zip_name" "$folder" -x '*.DS_Store')
rm -rf dist/stage
cat > dist/release.json <<JSON
{
  "releases": [
    {
      "name": "$folder",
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
awk -v head="## $component $version" '
  $0 == head { on = 1; next }
  on && /^## / { exit }
  on { print }' CHANGELOG.md > dist/notes.md
[ -s dist/notes.md ] || echo "$component $version" > dist/notes.md
echo "packaged dist/$zip_name (interface $interface)"
