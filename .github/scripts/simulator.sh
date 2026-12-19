#!/usr/bin/env bash
set -euo pipefail

# Use the supported runner Xcode. Xcode patches can move with the image.
xcodebuild -version
xcodebuild -showsdks
if [[ "${WW_IOS_MAJOR:-}" == 27 ]]; then
  export WW_IOS_VERSION="$(xcrun --sdk iphonesimulator --show-sdk-version)"
fi
device="$(xcrun simctl list devices available -j | python3 .github/scripts/choose_simulator.py)"
destination="platform=iOS Simulator,id=$device"
derived="$RUNNER_TEMP/ww-simulator"
media="$RUNNER_TEMP/ww-media"

mode="${1:-ci}"
if [[ "$mode" == ci && "${WW_UPGRADE_CHECK:-}" == true ]]; then
  bash .github/scripts/upgrade_smoke.sh "$device"
fi

xcrun simctl boot "$device" 2>&1 | tee "$RUNNER_TEMP/ww-boot.log"

build() {
  xcodebuild -project WorldWallet.xcodeproj -scheme WorldWallet -configuration Debug \
    -destination "$destination" -derivedDataPath "$derived" -parallel-testing-enabled NO \
    "$@"
}

run_test() {
  local name="$1"
  shift
  TEST_RUNNER_WORLD_WALLET_SHOWCASE=1 build -resultBundlePath "$RUNNER_TEMP/$name.xcresult" "$@" test-without-building \
    | tee "$RUNNER_TEMP/ww-$name.log"
}

build build-for-testing | tee "$RUNNER_TEMP/ww-build-for-testing.log"
xcrun simctl bootstatus "$device" -b 2>&1 | tee -a "$RUNNER_TEMP/ww-boot.log"
xcrun simctl status_bar "$device" override --time '9:41' --dataNetwork wifi --wifiMode active \
  --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
if [[ "${WW_IOS_MAJOR:-}" == 27 ]]; then
  if xcrun simctl get_app_container "$device" com.apple.shortcuts app; then
    echo 'System Shortcuts app is installed on this simulator.'
  else
    echo 'System Shortcuts app is absent from this simulator.'
  fi
fi
if [[ "$mode" == ci || "$mode" == light || "$mode" == release ]]; then
  run_test ci -skip-testing:WorldWalletUITests/WalletShowcaseTests
  xcrun xcresulttool export attachments --path "$RUNNER_TEMP/ci.xcresult" --output-path "$RUNNER_TEMP/ww-statement-check"
  python3 .github/scripts/check_statement.py "$RUNNER_TEMP/ww-statement-check"
  # Preserve only named backup test screenshots for lightweight visual review.
  python3 - "$RUNNER_TEMP/ww-statement-check" <<'PY'
import json, shutil, sys
from pathlib import Path
root = Path(sys.argv[1])
for test in json.loads((root / 'manifest.json').read_text()):
    for item in test['attachments']:
        for name in ('ww-backup-settings', 'ww-backup-home', 'ww-backup-emergency'):
            if name in item['suggestedHumanReadableName']:
                shutil.copyfile(root / Path(item['exportedFileName']).name, root.parent / (name + '.png'))
PY
fi

if [[ "$mode" == light && -n "${WW_SCREENS:-}" ]]; then
  xcrun simctl ui "$device" appearance light
  TEST_RUNNER_WW_SCREENS="$WW_SCREENS" run_test selected "-only-testing:WorldWalletUITests/WalletShowcaseTests/testSelectedScreens"
  target="$RUNNER_TEMP/screens-selected"
  xcrun xcresulttool export attachments --path "$RUNNER_TEMP/selected.xcresult" --output-path "$target"
  python3 .github/scripts/collect_screenshots.py "$target" "$media/screenshots" --screens "$WW_SCREENS"
fi

if [[ "$mode" == screenshots || "$mode" == all || "$mode" == release ]]; then
  mkdir -p "$media/screenshots"
  for variant in EnglishLight EnglishDark ChineseLight ChineseDark; do
    appearance=light
    [[ "$variant" != *Dark ]] || appearance=dark
    xcrun simctl ui "$device" appearance "$appearance"
    passed=true
    run_test "screens-$variant" "-only-testing:WorldWalletUITests/WalletShowcaseTests/test$variant" || passed=false
    target="$RUNNER_TEMP/screens-$variant"
    xcrun xcresulttool export attachments --path "$RUNNER_TEMP/screens-$variant.xcresult" --output-path "$target"
    if [[ "$passed" == true ]]; then
      python3 .github/scripts/collect_screenshots.py "$target" "$media/screenshots"
    else
      python3 .github/scripts/collect_screenshots.py "$target" "$media/screenshots" --partial
      exit 1
    fi
  done
fi

if [[ "$mode" == video || "$mode" == all || "$mode" == release ]]; then
  command -v ffmpeg
  mkdir -p "$media/previews"
  xcrun simctl ui "$device" appearance light
  for length in Quick Full; do
    # XCTest and simctl signal each other via the simulator test runner's temporary folder.
    # This keeps the OS home screen and test runner startup out of the recording.
    runner_id=app.worldwallet.personal.uitests.xctrunner
    runner_dir="$(xcrun simctl get_app_container "$device" "$runner_id" data 2>/dev/null || true)"
    if [[ -n "$runner_dir" ]]; then
      rm -f "$runner_dir"/tmp/ww-{ready,recording,done,stopped}
    fi
    run_test "movie-$length" "-only-testing:WorldWalletUITests/WalletShowcaseTests/test${length}Preview" &
    test_pid=$!
    movie_pid=
    cleanup() {
      if [[ -n "$movie_pid" ]]; then kill -INT "$movie_pid" 2>/dev/null || true; fi
      kill "$test_pid" 2>/dev/null || true
    }
    trap cleanup EXIT
    for ((attempt = 0; attempt < 90; attempt++)); do
      runner_dir="$(xcrun simctl get_app_container "$device" "$runner_id" data 2>/dev/null || true)"
      if [[ -n "$runner_dir" && -f "$runner_dir/tmp/ww-ready" ]]; then break; fi
      kill -0 "$test_pid" 2>/dev/null || break
      sleep 1
    done
    [[ -n "$runner_dir" && -f "$runner_dir/tmp/ww-ready" ]] || { echo "::error::Test runner never signaled readiness"; exit 1; }
    raw="$RUNNER_TEMP/ww-$length.mp4"
    xcrun simctl io "$device" recordVideo --codec=h264 --mask=black "$raw" >"$RUNNER_TEMP/ww-record-$length.log" 2>&1 &
    movie_pid=$!
    sleep 1
    kill -0 "$movie_pid"
    touch "$runner_dir/tmp/ww-recording"
    for ((attempt = 0; attempt < 360; attempt++)); do
      if [[ -f "$runner_dir/tmp/ww-done" ]] || ! kill -0 "$test_pid" 2>/dev/null; then break; fi
      sleep 1
    done
    kill -INT "$movie_pid"
    wait "$movie_pid" || [[ -s "$raw" ]]
    movie_pid=
    touch "$runner_dir/tmp/ww-stopped"
    wait "$test_pid"
    trap - EXIT
    [[ -f "$runner_dir/tmp/ww-done" && -s "$raw" ]]
    output="$(printf '%s' "$length" | tr '[:upper:]' '[:lower:]')"
    ffmpeg -v error -nostdin -y -i "$raw" -an -vf 'scale=1080:-2:flags=lanczos' \
      -c:v libx264 -preset fast -crf 19 -pix_fmt yuv420p -movflags +faststart "$media/previews/$output.mp4"
    if [[ "$length" == Quick ]]; then
      ffmpeg -v error -nostdin -y -i "$media/previews/quick.mp4" -frames:v 1 "$media/previews/cover.png"
      ffmpeg -v error -nostdin -y -ss 3 -i "$media/previews/quick.mp4" -t 20 \
        -vf 'fps=10,scale=290:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer' \
        -loop 0 "$media/previews/preview.gif"
    fi
  done
fi
