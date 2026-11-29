#!/usr/bin/env bash
set -euo pipefail

# Use the supported runner Xcode. Xcode patches can move with the image.
xcodebuild -version
xcodebuild -showsdks
device="$(xcrun simctl list devices available -j | python3 .github/scripts/choose_simulator.py)"
destination="platform=iOS Simulator,id=$device"
derived="$RUNNER_TEMP/ww-simulator"

xcrun simctl boot "$device" 2>&1 | tee "$RUNNER_TEMP/ww-boot.log"
xcrun simctl bootstatus "$device" -b 2>&1 | tee -a "$RUNNER_TEMP/ww-boot.log"
xcrun simctl status_bar "$device" override --time '9:41' --dataNetwork wifi --wifiMode active \
  --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100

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
mode="${1:-ci}"
if [[ "$mode" == ci || "$mode" == release ]]; then
  run_test ci -skip-testing:WorldWalletUITests/WalletShowcaseTests
fi

if [[ "$mode" == screenshots || "$mode" == all || "$mode" == release || "$mode" == screens-* ]]; then
  mkdir -p docs/screenshots
  variants=(EnglishLight EnglishDark ChineseLight ChineseDark)
  if [[ "$mode" == screens-* ]]; then variants=("${mode#screens-}"); fi
  for variant in "${variants[@]}"; do
    appearance=light
    [[ "$variant" != *Dark ]] || appearance=dark
    xcrun simctl ui "$device" appearance "$appearance"
    passed=true
    run_test "screens-$variant" "-only-testing:WorldWalletUITests/WalletShowcaseTests/test$variant" || passed=false
    target="$RUNNER_TEMP/screens-$variant"
    xcrun xcresulttool export attachments --path "$RUNNER_TEMP/screens-$variant.xcresult" --output-path "$target"
    if [[ "$passed" == true ]]; then
      python3 .github/scripts/collect_screenshots.py "$target" docs/screenshots
    else
      python3 .github/scripts/collect_screenshots.py "$target" docs/screenshots --partial
      exit 1
    fi
  done
fi

if [[ "$mode" == video || "$mode" == all || "$mode" == release ]]; then
  command -v ffmpeg
  mkdir -p docs/previews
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
    for ((attempt = 0; attempt < 240; attempt++)); do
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
      -c:v libx264 -preset fast -crf 19 -pix_fmt yuv420p -movflags +faststart "docs/previews/$output.mp4"
    if [[ "$length" == Quick ]]; then
      ffmpeg -v error -nostdin -y -i docs/previews/quick.mp4 -frames:v 1 docs/previews/cover.png
      ffmpeg -v error -nostdin -y -i docs/previews/quick.mp4 -t 10 \
        -vf 'fps=10,scale=290:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer' \
        -loop 0 docs/previews/preview.gif
    fi
  done
fi
