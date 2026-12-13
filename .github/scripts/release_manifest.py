"""Bind a release's built IPA and media to the checked-out source commit."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import zipfile

from check_version import check
from collect_screenshots import SCREENS
from verify_ipa import verify


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def package_media(dist, media, tag):
    assets = sorted((media / "screenshots").glob("*/*/*.png"))
    expected = {f"{language}/{appearance}/{screen}.png" for language in ("en-US", "zh-CN")
                for appearance in ("light", "dark") for screen in SCREENS}
    actual = {asset.relative_to(media / "screenshots").as_posix() for asset in assets}
    if actual != expected:
        raise ValueError(f"Missing or unexpected screenshots: {sorted(actual ^ expected)}")
    for name in ("quick.mp4", "full.mp4", "cover.png", "preview.gif"):
        asset = media / "previews" / name
        if not asset.is_file() or not asset.stat().st_size:
            raise ValueError(f"Missing {asset}")
        assets.append(asset)
    # Only accept captures and artwork produced by the current run.
    for name in ("banner", "logo", "social-preview", "features", "light-dark", "wallets",
                 "exchange", "ledger", "social-cover"):
        asset = media / "branding" / f"{name}.png"
        if not asset.is_file() or not asset.stat().st_size:
            raise ValueError(f"Missing {asset}")
        assets.append(asset)
    documents = [Path("docs/attribution.md"), Path("docs/branding/README.md")]
    documents.extend(path for path in Path(f"docs/marketing/{tag}").glob("*") if path.is_file())
    archive = dist / f"WorldWallet-{tag}-showcase.zip"
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=4) as stream:
        for path in assets:
            stream.write(path, (Path("docs") / path.relative_to(media)).as_posix())
        for path in documents:
            stream.write(path, path.as_posix())
    previews = [media / "previews/quick.mp4", media / "previews/full.mp4"]
    for path in previews:
        (dist / f"WorldWallet-{tag}-{path.name}").write_bytes(path.read_bytes())

    return [archive, *(dist / f"WorldWallet-{tag}-{file.name}" for file in previews)]


def create(dist, media, mode="light"):
    version, build = check("")
    tag = f"v{version}"
    ipa = dist / f"WorldWallet-{tag}.ipa"
    checksum = ipa.with_suffix(".ipa.sha256")
    verify(ipa, version, build)
    if checksum.read_text(encoding="ascii").split() != [digest(ipa), ipa.name]:
        raise ValueError("IPA SHA-256 does not match the checksum file")

    files = [ipa, checksum]
    if mode == "release":
        files.extend(package_media(dist, media, tag))
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], encoding="ascii").strip()
    notes = Path("CHANGELOG.md").read_text(encoding="utf-8")
    match = re.search(rf"^## \[?{re.escape(tag)}\]?[^\n]*\n(.*?)(?=\n## |\Z)", notes, re.M | re.S)
    if not match or not match.group(1).strip():
        raise ValueError(f"Missing changelog entry for {tag}")
    (dist / "release-notes.md").write_text(
        f"{match.group(1).strip()}\n\n"
        "The iPhone IPA requires re-signing with valid Apple signing credentials. "
        f"[Simulator previews](https://github.com/yann359/WorldWallet/tree/{tag}/docs/previews) "
        "use fictional demo data and sample rates.\n\n"
        f"Source commit: `{commit}`\n",
        encoding="utf-8",
    )
    manifest = {
        "version": version, "build": build, "commit": commit, "mode": mode,
        "assets": {file.name: {"size": file.stat().st_size, "sha256": digest(file)} for file in files},
    }
    (dist / "release-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def validate(dist, version, commit, mode="light"):
    manifest = json.loads((dist / "release-manifest.json").read_text(encoding="utf-8"))
    if (manifest["version"], manifest["commit"]) != (version, commit):
        raise ValueError("Release version or source commit does not match")
    ipa = f"WorldWallet-v{version}.ipa"
    prefix = f"WorldWallet-v{version}"
    if manifest.get("mode", "release") != mode or mode not in {"light", "release"}:
        raise ValueError("Release mode mismatch")
    expected = {ipa, f"{ipa}.sha256"}
    if mode == "release":
        expected.update({f"{prefix}-showcase.zip", f"{prefix}-quick.mp4", f"{prefix}-full.mp4"})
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
    parser.add_argument("--media", type=Path, default=Path("docs"))
    parser.add_argument("--mode", choices=["light", "release"], default="light")
    args = parser.parse_args()
    if args.verify:
        validate(args.directory, *args.verify, mode=args.mode)
    else:
        create(args.directory, args.media, args.mode)
