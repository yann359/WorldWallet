"""Export named XCUITest PNG attachments, preserving the simulator's original dimensions."""
import argparse
import json
from pathlib import Path
import re
import shutil
import struct


SCREENS = (
    "01-first-launch", "02-wallet-home", "03-add-wallet", "04-wallet-details", "05-edit-wallet",
    "06-asset-mix", "07-exchange", "08-currency-picker", "09-cash-flow", "10-entry-details",
    "11-expense", "12-income", "13-settings", "14-calculator", "15-fee-rule", "16-recurring-plan", "17-quick-entry",
    "18-dashboard", "19-statement",
)


def screen_ids(value):
    if not value:
        return []
    ids = set(value.split(","))
    if not ids <= {screen[:2] for screen in SCREENS}:
        raise ValueError("Expected comma-separated screen numbers 01 through 19")
    return sorted(ids)


def collect(source, destination, partial=False, selected=""):
    ids = screen_ids(selected)
    expected = {name for name in SCREENS if not ids or name[:2] in ids}
    manifest = json.loads((source / "manifest.json").read_text(encoding="utf-8"))
    screenshots = {}
    variants = set()
    for test in manifest:
        for attachment in test["attachments"]:
            readable = attachment["suggestedHumanReadableName"]
            match = re.search(r"ww-(en-US|zh-CN)-(light|dark)-(\d{2}-[a-z-]+?)(?=_|\.png$|$)", readable, re.I)
            if match:
                language, appearance, filename = match.groups()
                variants.add((language, appearance))
                image = source / Path(attachment["exportedFileName"]).name
                with image.open("rb") as handle:
                    header = handle.read(24)
                if not header.startswith(b"\x89PNG\r\n\x1a\n"):
                    raise ValueError(f"Invalid PNG: {readable}")
                width, height = struct.unpack(">II", header[16:24])
                if not 1000 <= width < height or filename in screenshots:
                    raise ValueError(f"Invalid dimensions or duplicate name: {readable}")
                screenshots[filename] = image
    if len(variants) > 1:
        raise ValueError(f"Mixed locales or appearances in one capture run: {variants}")
    if ids and variants != {("zh-CN", "light")}:
        raise ValueError("Missing or unexpected targeted capture variant")
    if not partial and set(screenshots) != expected:
        raise ValueError(f"Unexpected screenshot set: {sorted(screenshots)}")
    if not screenshots:
        return
    output = destination / language / appearance
    output.mkdir(parents=True, exist_ok=True)
    for filename, image in sorted(screenshots.items()):
        shutil.copyfile(image, output / f"{filename}.png")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--partial", action="store_true")
    parser.add_argument("--screens", default="")
    options = parser.parse_args()
    collect(options.source, options.destination, options.partial, options.screens)
