# Release workflow · 正式发布

## Prepare and check

1. Review public history, current sources/resources, applicable licenses, logs and retained artifacts. Review both README translations against the actual app.
2. Select the next semantic version. Update every Xcode `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` together, increasing the latter. Keep the Settings fallback aligned if it is still present. Update both READMEs, CHANGELOG, PROJECT_STATUS, ROADMAP when affected, and `docs/marketing/vX.Y.Z/README.md`. Test data stays in memory.
3. Use Actions → **iOS showcase** to create media. Review the four locale/appearance combinations and both videos. Update curated README media and artwork where affected. Keep large video files in release assets. Source screenshots and videos in the published archive are regenerated at the tagged SHA.
4. Use Actions → **World Wallet release → Run workflow** on the candidate branch. A branch rehearsal runs version, security and link checks, packages and verifies the IPA, runs the simulator tests and captures the media. It uploads `release-candidate` for review.
5. Merge the verified candidate to `main`. Create an annotated version tag on that commit and push only the new tag. The release workflow requires it to match Xcode and belong to `main`.

```sh
git switch main
git pull --ff-only
git tag -a vX.Y.Z -m "World Wallet vX.Y.Z"
git push origin vX.Y.Z
```

## Assess the run

- **iOS CI** compiles the app and runs core, SwiftData and first-launch UI tests for main and PRs. **iOS IPA** manually builds an unsigned phone package and hash. **iOS showcase** runs screenshot or video modes independently. The release run combines these phases without building the simulator app twice in that run.
- The release holds all uploads in a draft until the assets and hashes verify. The published release has the device IPA, checksum, quick/full MP4s, full showcase archive and a source/asset manifest. The workflow re-downloads and verifies public assets before marking the release as latest. Inspect them before announcing a release.
- Timeouts and concurrency limit stalled or duplicate work. No Swift packages currently need a dependency cache. Artifact and test logs have finite retention. Releases preserve downloads and large media long term.

## Recovery

| Failure | Action |
| --- | --- |
| Runner or toolchain | Check runner availability and installed iOS runtimes. Find the exact Xcode and SDK version in the job log. Retry once for transient boot/runner errors. |
| Compile, tests or media | Download the diagnostic log and xcresult, fix the source or selector and rehearse. For a failed tagged commit that needs changes, prepare a new semantic version. |
| IPA or version | Inspect the archive validation or Xcode settings. Check build number, referenced app bundle and tag. |
| Releases or download | Confirm permissions and uploaded assets. Rerun the failed publish job on the original build artifacts. The script validates existing public assets and detects conflicting draft files. Inspect a conflicted draft in GitHub before any manual remediation. |
| Quota or timeout | Retain the successful artifacts, confirm the failed phase and resume after quota recovers or a bounded configuration fix. |

Record evidence and unresolved checks in PROJECT_STATUS. Leave the previous public release available throughout. Update external announcement drafts after verified publication and get explicit approval before posting them elsewhere.
