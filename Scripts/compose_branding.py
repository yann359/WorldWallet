"""Compose World Wallet artwork from the existing icon and real simulator captures."""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"
ICON = ROOT / "WorldWallet/Resources/Assets.xcassets/AppIcon.appiconset/Meridian.png"
INK = (11, 46, 43)
MINT = (194, 235, 195)
PAPER = (245, 245, 238)
JADE = (13, 98, 80)
FONT_DIRECTORIES = (Path("C:/Windows/Fonts"), Path("/System/Library/Fonts/Supplemental"))


def text_font(size, serif=False):
    names = ("georgia.ttf", "Georgia.ttf") if serif else ("segoeui.ttf", "Arial.ttf")
    path = next(directory / name for directory in FONT_DIRECTORIES for name in names if (directory / name).is_file())
    return ImageFont.truetype(str(path), size)


def field(width, height):
    image = Image.new("RGB", (width, height), INK)
    draw = ImageDraw.Draw(image)
    for y in range(height):
        fraction = y / height
        draw.line((0, y, width, y), fill=tuple(round(value + step * fraction)
                                              for value, step in zip(INK, (9, 30, 21))))
    return image


def mark(image, location, size):
    icon = Image.open(ICON).convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    mask = Image.new("L", (size, size))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=round(size * 0.23), fill=255)
    image.paste(icon, location, mask)


def orbits(draw, center, scale):
    cx, cy = center
    for index in range(4):
        rx = scale + 30 * index
        ry = round(scale * 0.58) + 18 * index
        draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), outline=(46, 102, 88), width=1)


def write(image, output, name):
    image.save(output / f"{name}.png", optimize=True)


def identity(output):
    Image.open(ICON).convert("RGB").save(output / "logo.png", optimize=True)
    for name, height in (("banner", 432), ("social-preview", 640)):
        image = field(1280, height)
        draw = ImageDraw.Draw(image)
        mid = height // 2
        orbits(draw, (995, mid), 222)
        mark(image, (884, mid - 111), 222)
        draw.text((80, mid - 60), "World Wallet", font=text_font(90, serif=True), fill=PAPER, anchor="lm")
        draw.text((87, mid + 29), "Your money. Your currencies. One wallet.",
                  font=text_font(27), fill=MINT, anchor="lm")
        draw.line((88, mid + 80, 518, mid + 80), fill=(81, 131, 111), width=1)
        draw.text((88, mid + 104), "A multi-currency ledger for iPhone",
                  font=text_font(19), fill=PAPER, anchor="lm")
        write(image, output, name)


def place_screen(canvas, file, x, y, height):
    screen = Image.open(file).convert("RGB")
    width = round(screen.width * height / screen.height)
    frame = Image.new("RGB", (width + 12, height + 12), (24, 40, 39))
    frame.paste(screen.resize((width, height), Image.Resampling.LANCZOS), (6, 6))
    mask = Image.new("L", frame.size)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, frame.width - 1, frame.height - 1), radius=19, fill=255)
    canvas.paste(frame, (x, y), mask)


def story(output, name, title, detail, captures, dark=False):
    image = field(1280, 640) if dark else Image.new("RGB", (1280, 640), PAPER)
    draw = ImageDraw.Draw(image)
    foreground, accent = (PAPER, MINT) if dark else (INK, JADE)
    left = 64
    mark(image, (left, 72), 58)
    draw.text((137, 101), "World Wallet", font=text_font(23), fill=accent, anchor="lm")
    draw.multiline_text((left, 194), title, font=text_font(58, serif=True), fill=foreground, spacing=4)
    draw.multiline_text((left + 3, 367), detail, font=text_font(22), fill=accent, spacing=7)
    draw.text((left + 3, 573), "iPhone simulator · fictional demo data",
              font=text_font(17), fill=accent, anchor="lm")
    x, step, height = (569, 213, 440) if len(captures) == 3 else (636, 278, 518)
    for index, screenshot in enumerate(captures):
        place_screen(image, output.parent / "screenshots/en-US" / screenshot,
                     x + index * step, (640 - height) // 2 - 14 + index * 12, height)
    write(image, output, name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--identity-only", action="store_true")
    parser.add_argument("--docs", type=Path, default=DOCS)
    args = parser.parse_args()
    output = args.docs / "branding"
    output.mkdir(parents=True, exist_ok=True)
    identity(output)
    if not args.identity_only:
        home = "light/02-wallet-home.png"
        story(output, "features", "Your money,\nin view.", "Wallets, exchange and a personal ledger.",
              [home, "light/07-exchange.png", "light/09-cash-flow.png"], dark=True)
        story(output, "light-dark", "Day and night", "A distinct appearance for each mode.",
              [home, "dark/02-wallet-home.png"])
        story(output, "wallets", "A wallet for\neach currency", "Track balances and see your asset mix.",
              [home, "light/06-asset-mix.png"])
        story(output, "exchange", "Currency\nconversion", "Compare amounts using daily reference rates.",
              ["light/07-exchange.png", "light/08-currency-picker.png"], dark=True)
        story(output, "ledger", "Plan and\nrecord", "Schedule contributions.\nCalculate an entry before saving.",
              ["light/16-recurring-plan.png", "light/14-calculator.png"])
        story(output, "social-cover", "World Wallet\nfor iPhone", "Your money. Your currencies. One wallet.",
              [home, "dark/07-exchange.png"], dark=True)


if __name__ == "__main__":
    main()
