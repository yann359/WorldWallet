"""Check the shared Xcode version and build before creating a release candidate."""
import argparse
from pathlib import Path
import re
import subprocess


VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
PROJECT = "WorldWallet.xcodeproj/project.pbxproj"


def settings(text):
    versions = set(re.findall(r"\bMARKETING_VERSION = ([^;]+);", text))
    builds = set(re.findall(r"\bCURRENT_PROJECT_VERSION = ([^;]+);", text))
    if len(versions) != 1 or len(builds) != 1:
        raise ValueError("All app and test targets must share a version and build")
    version, = versions
    build, = builds
    if not re.fullmatch(VERSION, version) or not re.fullmatch(r"[1-9][0-9]*", build):
        raise ValueError("Expected a semantic app version and a positive integer build")
    return version, int(build)


def git(*args):
    return subprocess.check_output(["git", *args], encoding="utf-8").strip()


def full_tag(tag):
    if not re.fullmatch(f"v{VERSION}", tag):
        raise ValueError("Invalid version tag")
    ref = f"refs/tags/{tag}"
    if git("cat-file", "-t", ref) != "tag":
        raise ValueError("An annotated version tag is required")
    return git("for-each-ref", "--format=%(contents:subject)", ref).endswith("[full-release]")


def check(tag):
    version, build = settings(Path(PROJECT).read_text(encoding="utf-8"))
    settings_view = Path("WorldWallet/Features/Settings/SettingsHome.swift").read_text(encoding="utf-8")
    if f'?? "{version}"' not in settings_view:
        raise ValueError("The Settings version fallback must match Xcode")
    if tag:
        if tag != f"v{version}" or git("rev-parse", f"{tag}^{{commit}}") != git("rev-parse", "HEAD"):
            raise ValueError("The release tag must match the Xcode version and checked-out commit")
        git("merge-base", "--is-ancestor", "HEAD", "origin/main")
        for other in git("tag", "--list", "v*").splitlines():
            if other == tag or not re.fullmatch(f"v{VERSION}", other):
                continue
            if tuple(map(int, other[1:].split("."))) >= tuple(map(int, version.split("."))):
                raise ValueError(f"Release version must be greater than {other}")
            _, previous_build = settings(git("show", f"{other}:{PROJECT}"))
            if build <= previous_build:
                raise ValueError(f"Build number must be greater than the build for {other}")

        documents = ["README.md", "README.zh-CN.md", "PROJECT_STATUS.md", "CHANGELOG.md", "LICENSE"]
        if full_tag(tag):
            documents.append(f"docs/marketing/{tag}/README.md")
        for document in documents:
            path = Path(document)
            if not path.is_file():
                raise ValueError(f"Missing release document: {document}")
            if document != "LICENSE" and tag not in path.read_text(encoding="utf-8"):
                raise ValueError(f"Missing {tag} in {document}")
    return version, build


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", default="")
    args = parser.parse_args()
    try:
        version, build = check(args.tag)
    except (ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error))
    print(f"version={version}")
    print(f"build={build}")
