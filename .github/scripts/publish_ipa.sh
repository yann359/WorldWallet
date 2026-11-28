#!/usr/bin/env bash
set -euo pipefail

ipa="WorldWallet-v$VERSION.ipa"
if ! gh release view "$TAG" >/dev/null 2>&1; then
  gh release create "$TAG" --verify-tag --title "$TAG" \
    --notes 'Unsigned iPhone build. Sign it before installation.' \
    "dist/$ipa" "dist/$ipa.sha256"
fi

check="$(mktemp -d)"
gh release download "$TAG" --pattern "$ipa" --pattern "$ipa.sha256" --dir "$check"
(cd "$check" && sha256sum -c "$ipa.sha256")
python3 .github/scripts/verify_ipa.py "$check/$ipa" "$VERSION"
echo "https://github.com/$GH_REPO/releases/download/$TAG/$ipa" >> "$GITHUB_STEP_SUMMARY"
