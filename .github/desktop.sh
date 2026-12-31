#!/usr/bin/env bash
# Build the checked-out project in a private working directory on a Linux CI runner.
set -euo pipefail

version=$(sed -n 's/^config\/version="\([0-9.]*\)"$/\1/p' project.godot)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
# Only publish packages for the exact tagged revision, even on a manual rerun.
tag="v$version"
repo="${GITHUB_REPOSITORY:?}"
test "$(gh api "repos/$repo/commits/$tag" --jq .sha)" = "${GITHUB_SHA:?}"
out=$(mktemp -d "${RUNNER_TEMP:?}/blindspot.XXXXXX")
mkdir -p "$out"/{Windows,Linux}
engine=4.8-stable
editor="Godot_v${engine}_linux.x86_64"
templates="Godot_v${engine}_export_templates.tpz"
release="https://github.com/godotengine/godot-builds/releases/download/$engine"
fetch() {
  curl --fail --location --retry 4 --silent --show-error --output "$2" "$1"
}

# GitHub publishes SHA-256 digests for every release asset. Match by exact filename.
metadata="$out/assets.json"
gh api "repos/godotengine/godot-builds/releases/tags/$engine" > "$metadata" ||
  fetch "https://api.github.com/repos/godotengine/godot-builds/releases/tags/$engine" "$metadata"
# Never pass the publishing token to the editor or game.
token="$GH_TOKEN"
unset GH_TOKEN GITHUB_TOKEN
for asset in "$editor.zip" "$templates"; do
  digest=$(jq -er --arg file "$asset" '.assets[] | select(.name==$file) | .digest | select(startswith("sha256:"))' "$metadata")
  fetch "$release/$asset" "$out/$asset"
  echo "${digest#sha256:}  $out/$asset" | sha256sum --check
done
unzip -qo "$out/$editor.zip" -d "$out"
chmod +x "$out/$editor"
godot="$out/$editor"
export XDG_DATA_HOME="$out/data"
target="$XDG_DATA_HOME/godot/export_templates/${engine/-/.}"
mkdir -p "$target"
unzip -qo "$out/$templates" -d "$out"
mv "$out"/templates/* "$target/"
# Include the upstream engine and third-party notices with both distributions.
for notice in LICENSE COPYRIGHT; do
  fetch "https://raw.githubusercontent.com/godotengine/godot/$engine/$notice.txt" "$out/Godot-$notice.txt"
done

"$godot" --headless --import
"$godot" --headless --export-release "Windows Desktop" "$out/Windows/BlindSpot.exe"
"$godot" --headless --export-release Linux "$out/Linux/BlindSpot.x86_64"
cd "$out"
test -s Windows/BlindSpot.exe
chmod +x Linux/BlindSpot.x86_64
# Start outside the source tree, with no editor or source project on the search path.
(cd Linux && timeout 60 ./BlindSpot.x86_64 --headless --quit-after 5) 2>&1 | tee smoke.log
if grep -E 'SCRIPT ERROR:|ERROR:' smoke.log; then exit 1; fi
for platform in Windows Linux; do
  test -s "$platform/BlindSpot.pck"
  cp Godot-*.txt "$platform/"
  archive="BlindSpot-$version-$platform-x86_64.zip"
  (cd "$platform" && zip -qr "../$archive" .)
  unzip -tq "$archive"
done
sha256sum BlindSpot-*.zip > SHA256SUMS.txt
GH_TOKEN="$token" gh release upload "$tag" BlindSpot-*.zip SHA256SUMS.txt --repo "$repo" --clobber
