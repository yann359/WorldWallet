#!/usr/bin/env bash
set -euo pipefail

manifest=release-manifest.json
repo="repos/$GH_REPO"
commit="$(git rev-parse HEAD)"
python3 .github/scripts/check_version.py --tag "$TAG"
python3 .github/scripts/release_manifest.py dist --verify "$VERSION" "$commit" --mode "$RELEASE_MODE"
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT

read_assets() {
  gh api "$repo/releases/tags/$TAG" --jq '.assets[].name'
}

if ! release="$(gh release view "$TAG" --json databaseId,isDraft,body 2>"$workdir/view.err")"; then
  # A pre-existing release can never be modified if its state could not be read.
  if ! grep -qi 'release not found' "$workdir/view.err"; then
    cat "$workdir/view.err" >&2
    exit 1
  fi
  gh release create "$TAG" --verify-tag --draft --title "World Wallet $TAG" --notes-file dist/release-notes.md
  release="$(gh release view "$TAG" --json databaseId,isDraft,body)"
fi

release_id="$(jq -r '.databaseId' <<<"$release")"
expected_body_line="$(printf 'Source commit: `%s`' "$commit")"
jq -er '.body' <<<"$release" | grep -Fqx "$expected_body_line"
if [[ "$(jq -r '.isDraft' <<<"$release")" == true ]]; then
  while IFS= read -r name; do
    listed="$(gh api --paginate "$repo/releases/$release_id/assets?per_page=100" --jq '.[] | select(.state == "uploaded") | .name')"
    if grep -Fqx "$name" <<<"$listed"; then
      gh release download "$TAG" --pattern "$name" --dir "$workdir"
      cmp -s "$workdir/$name" "dist/$name" || { echo "::error::Existing draft asset differs: $name"; exit 1; }
    else
      gh release upload "$TAG" "dist/$name"
      gh release download "$TAG" --pattern "$name" --dir "$workdir"
    fi
  done < <(jq -r '.assets | keys[]' "dist/$manifest"; echo "$manifest")
  python3 .github/scripts/release_manifest.py "$workdir" --verify "$VERSION" "$commit" --mode "$RELEASE_MODE"
  gh release edit "$TAG" --draft=false --latest=false
fi

# Verify the public links and existing bytes on both a first release and a retry.
mkdir "$workdir/public"
base="https://github.com/$GH_REPO/releases/download/$TAG"
read_assets | sort >"$workdir/list"
{ jq -r '.assets | keys[]' "dist/$manifest"; echo "$manifest"; } | sort | diff - "$workdir/list"
while IFS= read -r name; do
  curl --silent --show-error --fail --location --retry 3 --retry-all-errors --max-time 120 \
    "$base/$name" -o "$workdir/public/$name"
done <"$workdir/list"
python3 .github/scripts/release_manifest.py "$workdir/public" --verify "$VERSION" "$commit" --mode "$RELEASE_MODE"
gh release edit "$TAG" --latest
[[ "$(gh api "$repo/releases/latest" --jq '.tag_name')" == "$TAG" ]]
{
  echo "World Wallet $TAG from $commit"
  echo
  echo "- [Release](https://github.com/$GH_REPO/releases/tag/$TAG)"
  echo "- [IPA]($base/WorldWallet-$TAG.ipa)"
  echo "- [SHA-256]($base/WorldWallet-$TAG.ipa.sha256)"
} >> "$GITHUB_STEP_SUMMARY"
