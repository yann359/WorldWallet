#!/usr/bin/env bash
# Optional only on a fresh, disposable GitHub-hosted simulator. No device / user-container input.
set -euo pipefail
[[ "$GITHUB_ACTIONS" == true && "$RUNNER_ENVIRONMENT" == github-hosted && "$RUNNER_OS" == macOS ]]
device="$1"
bundle=app.worldwallet.personal
[[ "$device" =~ ^[A-Fa-f0-9-]{36}$ ]]
if xcrun simctl get_app_container "$device" "$bundle" data >/dev/null 2>&1; then
  echo "Upgrade check requires a fresh simulator."
  exit 1
fi
root="$(mktemp -d "$RUNNER_TEMP/ww-upgrade.XXXXXX")"
old=49a2b3589af50724fe31ae15385f6a3378d0c5da
[[ "$(git rev-parse 'v0.6.1^{commit}')" == "$old" ]]
# Append a test to each XCTest target in temporary checkouts. Neither app is patched.
for revision in "$old" HEAD; do
  mkdir "$root/$revision"
  git archive "$revision" WorldWallet WorldWallet.xcodeproj | tar -xf - -C "$root/$revision"
  cat .github/scripts/UpgradeFixture.swift >> "$root/$revision/WorldWallet/Tests/Persistence/LedgerStoreTests.swift"
done

run_fixture() {
  local revision="$1" method="$2"
  xcodebuild -project "$root/$revision/WorldWallet.xcodeproj" -scheme WorldWallet -configuration Debug \
    -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$root/build-$revision" \
    -parallel-testing-enabled NO -only-testing:"WorldWalletTests/UpgradeFixture/$method" test \
    | tee "$RUNNER_TEMP/ww-$method.log"
  grep -q 'Executed 1 test, with 0 failures' "$RUNNER_TEMP/ww-$method.log"
}
run_fixture "$old" testWrite
# Reopen on the historical version, then interrupt only its simulator process.
pid="$(xcrun simctl launch --terminate-running-process "$device" "$bundle" | awk -F': ' 'END{print $2}')"
[[ "$pid" =~ ^[0-9]+$ ]]
data="$(xcrun simctl get_app_container "$device" "$bundle" data)"
support="$data/Library/Application Support"
for i in {1..30}; do
  [[ -f "$support/default.store-shm" && -f "$support/default.store-wal" ]] && break
  sleep 0.5
done
sleep 2
[[ "$(ps -p "$pid" -o command=)" == *WorldWallet.app/WorldWallet* ]]
kill -KILL "$pid"
for i in {1..30}; do
  if ! kill -0 "$pid" 2>/dev/null; then break; fi
  sleep 0.2
done
if kill -0 "$pid" 2>/dev/null; then exit 1; fi
# With the only writer stopped, preserve the whole directory and verify all three files.
ditto "$support" "$root/frozen"
for suffix in '' -wal -shm; do
  cmp "$support/default.store$suffix" "$root/frozen/default.store$suffix"
done
ditto "$root/frozen" "$root/check"
[[ "$(sqlite3 "$root/check/default.store" 'PRAGMA integrity_check;')" == ok ]]
echo "Historical simulator snapshot verified including WAL and SHM."
run_fixture HEAD testRead
echo "Verified in-place upgrade from v0.6.1 and recovered balances and links."
