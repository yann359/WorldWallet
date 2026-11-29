"""Check README local references, translation navigation parity and public links."""
from pathlib import Path
import re
from urllib.error import HTTPError, URLError
from urllib.parse import unquote, urlparse
from urllib.request import Request, urlopen
import argparse
from concurrent.futures import ThreadPoolExecutor
import time


LINK = re.compile(r"""\]\(([^\s)]+)\)|\b(?:src|href)="([^"]+)" """.strip())
ROOT = Path.cwd()


def links(file):
    return {a or b for a, b in LINK.findall(file.read_text(encoding="utf-8"))}


def request(link):
    for attempt in range(3):
        try:
            req = Request(link, headers={"User-Agent": "WorldWallet-release-check/1.0"})
            with urlopen(req, timeout=18) as response:
                if response.status != 200:
                    raise ValueError(f"HTTP {response.status}: {link}")
                if urlparse(link).hostname == "img.shields.io":
                    content = response.read(65_536).lower()
                    if b"<svg" not in content or any(
                        item in content for item in (b"inaccessible", b"invalid", b"repo not found", b"no releases",
                                                     b"resource not found", b"unable to select")
                    ):
                        raise ValueError(f"Badge lacks live data: {link}")
                return
        except (HTTPError, URLError, TimeoutError) as error:
            if attempt == 2:
                raise ValueError(f"{link}: {error}") from error
            time.sleep(2 ** attempt)


def normalize(link):
    return link.replace("docs/screenshots/en-US/", "docs/screenshots/locale/").replace(
        "docs/screenshots/zh-CN/", "docs/screenshots/locale/"
    )


def main(network):
    en, zh = (links(Path(name)) for name in ("README.md", "README.zh-CN.md"))
    switches = {"README.md", "README.zh-CN.md"}
    if {normalize(link) for link in en - switches} != {normalize(link) for link in zh - switches}:
        raise ValueError("README link sets differ between the two languages")
    public = set()
    for link in en | zh:
        parsed = urlparse(link)
        if parsed.scheme == "https":
            public.add(link)
        elif parsed.scheme or parsed.netloc or not (ROOT / unquote(parsed.path)).exists():
            raise ValueError(f"Missing or unsupported README destination: {link}")
    if network:
        with ThreadPoolExecutor(max_workers=6) as executor:
            list(executor.map(request, sorted(public)))
    print(f"Checked {len(en | zh)} README links and image references")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--network", action="store_true")
    main(parser.parse_args().network)
