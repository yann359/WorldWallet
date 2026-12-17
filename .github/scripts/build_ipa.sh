#!/usr/bin/env bash
set -euo pipefail

python3 .github/scripts/check_version.py --tag "${EXPECTED_TAG:-}"
xcodebuild -version
xcodebuild -showsdks
extra=()
suffix=""
if [[ "${WW_RESCUE:-false}" == true ]]; then
  [[ -z "${EXPECTED_TAG:-}" && "$GITHUB_REF_TYPE" == branch ]]
  extra+=("SWIFT_ACTIVE_COMPILATION_CONDITIONS=WW_RESCUE")
  suffix="-read-only"
fi
xcodebuild -project WorldWallet.xcodeproj -scheme WorldWallet \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$RUNNER_TEMP/ww-device" \
  ${extra[@]+"${extra[@]}"} CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build \
  | tee "$RUNNER_TEMP/ww-device.log"

app="$RUNNER_TEMP/ww-device/Build/Products/Release-iphoneos/WorldWallet.app"
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Info.plist")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ -n "${EXPECTED_TAG:-}" && "$EXPECTED_TAG" != "v$version" ]]; then
  echo "::error::Git tag $EXPECTED_TAG does not match the built app version v$version"
  exit 1
fi

stage="$RUNNER_TEMP/ww-ipa"
mkdir -p "$stage/Payload" dist
staged="$stage/Payload/WorldWallet.app"
ditto "$app" "$staged"
if codesign -d "$staged" 2>/dev/null; then
  codesign --remove-signature "$staged"
fi
ipa="WorldWallet-v$version$suffix.ipa"
ditto -c -k --norsrc --keepParent "$stage/Payload" "dist/$ipa"
python3 .github/scripts/verify_ipa.py "dist/$ipa" "$version"
(cd dist && shasum -a 256 "$ipa" > "$ipa.sha256")
echo "version=$version" >> "$GITHUB_OUTPUT"
