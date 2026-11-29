"""Bind a release's built IPA and media to the checked-out source commit."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import zipfile

from check_version import check
from verify_ipa import verify


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def create(dist):
    version, build = check("")
    tag = f"v{version}"
    ipa = dist / f"WorldWallet-{tag}.ipa"
    checksum = ipa.with_suffix(".ipa.sha256")
    verify(ipa, version, build)
    if checksum.read_text(encoding="ascii").split() != [digest(ipa), ipa.name]:
        raise ValueError("IPA SHA-256 does not match the checksum file")

    assets = sorted(Path("docs/screenshots").glob("*/*/*.png"))
    if len(assets) != 52:
        raise ValueError(f"Expected 52 screenshots, found {len(assets)}")
    for name in ("quick.mp4", "full.mp4", "cover.png", "preview.gif"):
        asset = Path("docs/previews") / name
        if not asset.is_file() or not asset.stat().st_size:
            raise ValueError(f"Missing {asset}")
        assets.append(asset)
    # Screens in the checkout may be older than this capture. The release archive uses
    # freshly generated screenshots, plus the approved branding and copy from this commit.
    assets.extend(path for path in Path("docs/branding").glob("*") if path.is_file())
    assets.append(Path("docs/attribution.md"))
    assets.extend(path for path in Path(f"docs/marketing/{tag}").glob("*") if path.is_file())
    archive = dist / f"WorldWallet-{tag}-showcase.zip"
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=4) as stream:
        for path in assets:
            stream.write(path, path.as_posix())
    previews = [Path("docs/previews/quick.mp4"), Path("docs/previews/full.mp4")]
    for path in previews:
        (dist / f"WorldWallet-{tag}-{path.name}").write_bytes(path.read_bytes())

    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], encoding="ascii").strip()
    notes = Path("CHANGELOG.md").read_text(encoding="utf-8")
    match = re.search(rf"^## \[?{re.escape(tag)}\]?[^\n]*\n(.*?)(?=\n## |\Z)", notes, re.M | re.S)
    if not match or not match.group(1).strip():
        raise ValueError(f"Missing changelog entry for {tag}")
    (dist / "release-notes.md").write_text(
        f"{match.group(1).strip()}\n\n"
        "The iPhone IPA requires re-signing with valid Apple signing credentials. "
        "Simulator captures use fictional demo data and sample rates.\n\n"
        f"Source commit: `{commit}`\n",
        encoding="utf-8",
    )
    names = [ipa, checksum, archive, *(dist / f"WorldWallet-{tag}-{path.name}" for path in previews)]
    manifest = {
        "version": version, "build": build, "commit": commit,
        "assets": {file.name: {"size": file.stat().st_size, "sha256": digest(file)} for file in names},
    }
    (dist / "release-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def validate(dist, version, commit):
    manifest = json.loads((dist / "release-manifest.json").read_text(encoding="utf-8"))
    if (manifest["version"], manifest["commit"]) != (version, commit):
        raise ValueError("Release version or source commit does not match")
    ipa = f"WorldWallet-v{version}.ipa"
    prefix = f"WorldWallet-v{version}"
    expected = {ipa, f"{ipa}.sha256", f"{prefix}-showcase.zip", f"{prefix}-quick.mp4", f"{prefix}-full.mp4"}
    if set(manifest["assets"]) != expected:
        raise ValueError("Unexpected release assets")
    for name, info in manifest["assets"].items():
        path = dist / name
        if path.stat().st_size != info["size"] or digest(path) != info["sha256"]:
            raise ValueError(f"Release asset checksum or size failed: {name}")
    file = dist / ipa
    verify(file, version, int(manifest["build"]))
    if file.with_suffix(".ipa.sha256").read_text(encoding="ascii").split() != [digest(file), ipa]:
        raise ValueError("Published IPA and SHA-256 file do not match")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", type=Path)
    parser.add_argument("--verify", nargs=2, metavar=("VERSION", "COMMIT"))
    args = parser.parse_args()
    if args.verify:
        validate(args.directory, *args.verify)
    else:
        create(args.directory)
