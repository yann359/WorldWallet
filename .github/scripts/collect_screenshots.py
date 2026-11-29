"""Export named XCUITest PNG attachments, preserving the simulator's original dimensions."""
import json
from pathlib import Path
import re
import shutil
import struct
import sys


def collect(source, destination):
    manifest = json.loads((source / "manifest.json").read_text(encoding="utf-8"))
    screenshots = {}
    for test in manifest:
        for attachment in test["attachments"]:
            readable = attachment["suggestedHumanReadableName"]
            match = re.search(r"ww-(en-US|zh-CN)-(light|dark)-(\d{2}-[a-z-]+?)(?=_[^/]*\.png$|\.png$)", readable, re.I)
            if match:
                language, appearance, filename = match.groups()
                image = source / Path(attachment["exportedFileName"]).name
                with image.open("rb") as handle:
                    header = handle.read(24)
                if not header.startswith(b"\x89PNG\r\n\x1a\n"):
                    raise ValueError(f"Invalid PNG: {readable}")
                width, height = struct.unpack(">II", header[16:24])
                if not 1000 <= width < height or filename in screenshots:
                    raise ValueError(f"Invalid dimensions or duplicate name: {readable}")
                screenshots[filename] = image
    if len(screenshots) != 13:
        raise ValueError(f"Expected 13 screenshots, got {sorted(screenshots)}")
    output = destination / language / appearance
    output.mkdir(parents=True, exist_ok=True)
    for filename, image in sorted(screenshots.items()):
        shutil.copyfile(image, output / f"{filename}.png")


if __name__ == "__main__":
    collect(*(Path(path) for path in sys.argv[1:]))
