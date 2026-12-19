# Release workflow · 正式发布

## 默认轻量发布 · Default light release

1. Review the diff, public history, privacy, licenses and artifacts. Update PROJECT_STATUS and the changelog. Keep both READMEs, installation instructions and feature descriptions accurate. Update affected roadmap items. Bump all Xcode versions, the build number and the Settings fallback together.
2. Run **World Wallet release** on the candidate branch. Leave **full_release** off. This runs the existing history, version and link checks, full simulator CI, export checks, device build and IPA verification. Branch runs never publish. Inspect the release-candidate manifest, results and any targeted screenshots. Prefer automated summaries and only open diagnostics for failures.
3. **screens** defaults to **auto**. Changed view files relative to the latest reachable release select relevant Chinese light-mode screenshots. The version fallback alone triggers none. For shared layouts, strings or a narrower check, specify IDs such as <code>07,08</code> on the branch. See [screen IDs](../.github/scripts/collect_screenshots.py) and [mapping](../.github/scripts/release_plan.py). Use **iOS showcase → light** for an independent check. No selected screens means no gallery run. Screenshots are verification artifacts. Reuse unchanged media in the repository, recording the previous source in PROJECT_STATUS.
4. Merge the verified changes to main, create an annotated tag and push only the new tag. The tag must match the Xcode version and belong to main. Tags use automatic screenshot selection. A normal release publishes the unsigned IPA, SHA-256 and source manifest with release notes linking to existing previews. Verify the public download and compare prior asset digests without downloading old installers.

<pre>
git switch main
git pull --ff-only
git tag -a vX.Y.Z -m "World Wallet vX.Y.Z"
git push origin vX.Y.Z
</pre>

### Optional storage regression check

For a persistence change, run **iOS CI** with **upgrade** enabled on a fresh GitHub-hosted simulator. The fixture builds v0.6.2 and the candidate from source, writes a synthetic ledger, interrupts the old app, compares the stopped store and its WAL and SHM with an isolated snapshot, checks a second copy, restores the initial automatic backup into an isolated store and verifies the in-place update. Never supply a personal store. This check does not validate a third-party signature or a physical device.

The upgrade test also builds a separate read-only variant, checks the original store, WAL and SHM byte for byte after launch, then installs the normal candidate. A second failure fixture compares all model rows before and after blocked scheduled and shortcut writes.

### Read-only device diagnostic

Use **iOS IPA → Run workflow → rescue** only on a branch for controlled validation. The artifact and IPA use the **-read-only** suffix. It reads a temporary on-device copy, blocks ordinary writes and has no release path. Never publish this artifact, substitute it for a release candidate, or install it on a personal ledger to test a signing identity. Tags and calls from the release workflow keep the standard configuration.

## 仅限用户明确要求 · Explicit full release

Only on explicit request, prepare the marketing drafts under docs/marketing/vX.Y.Z, run the branch rehearsal with **full_release** enabled and review both recordings, branding and four gallery variants. Append the literal suffix **[full-release]** to the annotated tag subject when creating the new tag. The tag message controls tag runs, even on retries. Do not retag a public release. Full releases require the complete media archive and both videos in addition to the light assets. Manual **iOS showcase** gallery and video modes are also reserved for explicit requests.

## Safety checks

Both modes verify the exact asset set, version, build, commit and SHA-256 before publishing. The workflow compares draft downloads, then verifies public downloads before marking a release latest. The ordinary main and PR CI remains independent. Keep previous releases intact and do not post external announcements without approval.

## Recovery

| Failure | Action |
| --- | --- |
| Runner or toolchain | Check runner availability and installed iOS runtimes. Find the exact Xcode and SDK version in the job log. Retry once for transient boot/runner errors. |
| Compile, tests or media | Download the diagnostic log and xcresult, fix the source or selector and rehearse. For a failed tagged commit that needs changes, prepare a new semantic version. |
| IPA or version | Inspect the archive validation or Xcode settings. Check build number, referenced app bundle and tag. |
| Releases or download | Confirm permissions and uploaded assets. Rerun the failed publish job on the original build artifacts. The script validates existing public assets and detects conflicting draft files. Inspect a conflicted draft in GitHub before any manual remediation. |
| Quota or timeout | Retain the successful artifacts, confirm the failed phase and resume after quota recovers or a bounded configuration fix. |

Record evidence and unresolved checks in PROJECT_STATUS. Leave the previous public release available throughout. Update external announcement drafts after verified publication and get explicit approval before posting them elsewhere.
