"""Check public repository content for common credential and private-data indicators.

The audit reports locations and categories only. It is a heuristic, not a secret scanner service.
"""
import argparse
import hashlib
import io
from pathlib import Path, PurePosixPath
import re
import subprocess
import zipfile


RULES = {
    "GitHub credential": rb"\b(?:gh[pousr]_[a-zA-Z0-9]{30,}|github_pat_[a-zA-Z0-9_]{40,})\b",
    "cloud API credential": rb"\b(?:AKIA[A-Z0-9]{16}|AIza[a-zA-Z0-9_-]{35}|sk-(?:proj-)?[a-zA-Z0-9_-]{32,})\b",
    "private key": rb"-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----",
    "literal secret assignment": rb"""(?im)\b(?:api[_-]?key|client[_-]?secret|password|access[_-]?token|apple[_-]?id[_-]?password)\s*[:=]\s*["'][a-zA-Z0-9_+/=-]{12,}["']""",
    "JWT": rb"\beyJ[a-zA-Z0-9_-]{10,}\.eyJ[a-zA-Z0-9_-]{10,}\.[a-zA-Z0-9_-]{16,}\b",
}
RULES = {name: re.compile(pattern) for name, pattern in RULES.items()}
PRIVATE_SUFFIXES = {
    ".p12", ".pfx", ".p8", ".pem", ".key", ".cer", ".mobileprovision", ".provisionprofile",
    ".sqlite", ".sqlite3", ".db", ".store", ".xcuserstate", ".keystore", ".worldwallet", ".wwlocal",
}
FINDINGS = set()


def scan(name, data, depth=0):
    path = PurePosixPath(name.replace("\\", "/"))
    if (path.suffix.lower() in PRIVATE_SUFFIXES or path.name in {".env", ".netrc", ".git-credentials"}
            or (path.name.startswith(".env.") and path.name != ".env.example")
            or "xcuserdata" in path.parts
            or re.search(r"\.(?:db|store|sqlite3?)-(?:shm|wal)$", path.name)):
        FINDINGS.add(("private file", name))
    if data.startswith(b"SQLite format 3\x00"):
        FINDINGS.add(("SQLite database", name))
    for rule, pattern in RULES.items():
        if pattern.search(data):
            FINDINGS.add((rule, name))
    if depth < 4 and data.startswith(b"PK\x03\x04"):
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            for member in archive.infolist():
                if not member.is_dir():
                    scan(f"{name}!/{member.filename}", archive.read(member), depth + 1)


def git(*args):
    return subprocess.check_output(["git", *args])


def scan_repository(history):
    revisions = git("rev-list", "--all", "HEAD").splitlines() if history else [b"HEAD"]
    seen = set()
    for revision in revisions:
        for entry in git("ls-tree", "-rz", revision.decode()).split(b"\0"):
            if not entry:
                continue
            metadata, name = entry.split(b"\t", 1)
            _, kind, blob = metadata.split()
            if kind == b"blob" and (blob, name) not in seen:
                seen.add((blob, name))
                scan(name.decode("utf-8", "replace"), git("cat-file", "blob", blob.decode()))
    print(f"Checked {len(revisions)} revisions and {len(seen)} unique path/blob pairs")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--history", action="store_true")
    parser.add_argument("--external", type=Path)
    args = parser.parse_args()
    scan_repository(args.history)
    if args.external:
        for path in sorted(args.external.iterdir()):
            if path.is_file():
                data = path.read_bytes()
                scan(path.name, data)
                print(f"{path.name}: {len(data)} bytes, SHA-256 {hashlib.sha256(data).hexdigest()}")
    for category, name in sorted(FINDINGS):
        print(f"{category}: {name}")
    if FINDINGS:
        raise SystemExit(f"Review {len(FINDINGS)} finding(s) before publishing")
    print("No indicators matched the configured checks")


if __name__ == "__main__":
    main()
