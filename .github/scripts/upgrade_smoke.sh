#!/usr/bin/env bash
# Optional only on a fresh, disposable GitHub-hosted simulator. No device / user-container input.
set -euo pipefail
[[ "$GITHUB_ACTIONS" == true && "$RUNNER_ENVIRONMENT" == github-hosted && "$RUNNER_OS" == macOS ]]
# Keep the synthetic failure out of the regular UI and unit test simulator.
read -r type runtime < <(xcrun simctl list devices available -j | python3 -c '
import json, sys
for runtime, devices in json.load(sys.stdin)["devices"].items():
    for device in devices:
        if device["udid"] == sys.argv[1]:
            print(device["deviceTypeIdentifier"], runtime)' "$1")
device="$(xcrun simctl create WW-Upgrade "$type" "$runtime")"
bundle=app.worldwallet.personal
[[ "$device" =~ ^[A-Fa-f0-9-]{36}$ ]]
if xcrun simctl get_app_container "$device" "$bundle" data >/dev/null 2>&1; then
  echo "Upgrade check requires a fresh simulator."
  exit 1
fi
xcrun simctl boot "$device"
trap 'xcrun simctl shutdown "$device" || true' EXIT
xcrun simctl bootstatus "$device" -b
root="$(mktemp -d "$RUNNER_TEMP/ww-upgrade.XXXXXX")"
old=576c5beb1ae67d3672cd7c0403b5bc3eceb9e65f
[[ "$(git rev-parse 'v0.6.2^{commit}')" == "$old" ]]
# Append a test to each XCTest target in temporary checkouts. Neither app is patched.
for revision in "$old" HEAD; do
  mkdir "$root/$revision"
  git archive "$revision" WorldWallet WorldWallet.xcodeproj | tar -xf - -C "$root/$revision"
  cat .github/scripts/UpgradeFixture.swift >> "$root/$revision/WorldWallet/Tests/Persistence/LedgerStoreTests.swift"
done
cat .github/scripts/ReviewFixture.swift >> "$root/HEAD/WorldWallet/Tests/Persistence/LedgerStoreTests.swift"

run_fixture() {
  local revision="$1" method="$2" action="${3:-test}"
  local variant="$revision"
  local flags=()
  if [[ "$method" == testIsolatedReview ]]; then
    variant=rescue
    flags+=("SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG WW_RESCUE")
  fi
  xcodebuild -project "$root/$revision/WorldWallet.xcodeproj" -scheme WorldWallet -configuration Debug \
    -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$root/build-$variant" ${flags[@]+"${flags[@]}"} \
    -parallel-testing-enabled NO -only-testing:"WorldWalletTests/UpgradeFixture/$method" "$action" \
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
run_fixture HEAD testIsolatedReview
data="$(xcrun simctl get_app_container "$device" "$bundle" data)"
for suffix in '' -wal -shm; do
  cmp "$data/Library/Application Support/default.store$suffix" "$root/frozen/default.store$suffix"
done
echo "Recovery-only launch verified: source database, WAL and SHM byte-identical."
run_fixture HEAD testInitialBackup
run_fixture HEAD testRead test-without-building
echo "Verified in-place upgrade from v0.6.2 and recovered balances and links."

# XCTest has returned. Stop any remaining host before copying its entire store.
copy_stopped() {
  local data
  xcrun simctl terminate "$device" "$bundle" 2>/dev/null || true
  data="$(xcrun simctl get_app_container "$device" "$bundle" data)"
  ditto "$data/Library/Application Support" "$root/$1"
  diff -qr "$data/Library/Application Support" "$root/$1"
  ditto "$root/$1" "$root/$1-check"
}
copy_stopped before
# Prove the synthetic host did not catch up between seeding and shutdown.
before="$root/before-check/default.store"
[[ "$(sqlite3 -readonly "$before" 'SELECT COUNT(*) FROM ZTRANSACTION;')" == 4 ]]
[[ "$(sqlite3 -readonly "$before" 'SELECT COUNT(*) FROM ZINVESTMENTOCCURRENCE;')" == 1 ]]
[[ "$(sqlite3 -readonly "$before" "SELECT COUNT(*) FROM ZINVESTMENTPLAN WHERE ZENABLED=1 AND ZCURSOR < strftime('%s','now')-978307200;")" == 1 ]]
echo "Pre-review snapshot verified: four entries, one occurrence and an overdue enabled plan."
run_fixture HEAD testReview test-without-building
copy_stopped after
python3 - "$root" <<'PY'
import sqlite3, sys
from pathlib import Path
from contextlib import closing

tables = """ZWALLET ZTRANSACTION ZTRANSACTIONCATEGORY ZAPPSETTINGS ZEXCHANGERATE
ZEXCHANGERATESNAPSHOT ZINVESTMENTPLAN ZINVESTMENTOCCURRENCE ZTRANSFERRECEIPT
ZSTOREDFEERULE ZCALCULATIONRECORD ZWALLETCLASSIFICATION ZENTRYPROVENANCE""".split()

def snapshot(phase):
    url = Path(sys.argv[1], phase + "-check", "default.store").as_uri()
    with closing(sqlite3.connect(url + "?mode=ro", uri=True)) as db:
        db.execute("PRAGMA query_only=ON")
        if db.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
            raise SystemExit("SQLite integrity failed")
        if not db.execute("SELECT 1 FROM ZINVESTMENTPLAN WHERE ZENABLED=1").fetchone():
            raise SystemExit("No active plan in test fixture")
        rows = {t: db.execute("SELECT * FROM " + t + " ORDER BY Z_PK").fetchall() for t in tables}
        if not all(rows[t] for t in tables if t not in ("ZCALCULATIONRECORD", "ZWALLETCLASSIFICATION")):
            raise SystemExit("Incomplete test fixture")
        return rows

if snapshot("before") != snapshot("after"):
    raise SystemExit("Persistent rows changed during review")
print("Review verified: all 13 model tables identical after blocked access and foreground retry.")
PY
