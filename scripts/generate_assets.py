#!/usr/bin/env python3
"""Generates LingoBar macOS .icns app icon and README hero banner."""
import os
import subprocess
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
ASSETS.mkdir(exist_ok=True)


def load_font(size, bold=False):
    for p in [
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
    ]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def draw_icon(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    pad = int(size * 0.08)
    r = int(size * 0.22)
    for y in range(pad, size - pad):
        t = (y - pad) / max(1, (size - 2 * pad))
        c = (int(6 + 10 * t), int(38 + 44 * t), int(46 + 48 * t), 255)
        d.line([(pad, y), (size - pad, y)], fill=c)

    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle([pad, pad, size - pad, size - pad], radius=r, fill=255)
    img.putalpha(mask)

    d = ImageDraw.Draw(img)
    d.rounded_rectangle(
        [pad + 2, pad + 2, size - pad - 2, size - pad - 2],
        radius=max(1, r - 2),
        outline=(45, 212, 191, 110),
        width=max(2, size // 128),
    )

    # Stylized overlapping translation cards
    w1 = int(size * 0.42)
    h1 = int(size * 0.34)
    x1, y1 = int(size * 0.19), int(size * 0.22)
    d.rounded_rectangle([x1, y1, x1 + w1, y1 + h1], radius=max(4, size // 16), fill=(45, 212, 191, 240))
    x2, y2 = int(size * 0.39), int(size * 0.44)
    d.rounded_rectangle([x2, y2, x2 + w1, y2 + h1], radius=max(4, size // 16), fill=(248, 250, 252, 245))

    if size >= 64:
        f = load_font(int(size * 0.18), bold=True)
        d.text((x1 + int(size * 0.09), y1 + int(size * 0.06)), "TR", fill=(6, 38, 46, 255), font=f)
        d.text((x2 + int(size * 0.08), y2 + int(size * 0.06)), "EN", fill=(15, 118, 110, 255), font=f)
    return img


def build_icns():
    iconset = ASSETS / "LingoBar.iconset"
    iconset.mkdir(exist_ok=True)
    for sz in [16, 32, 64, 128, 256, 512]:
        draw_icon(sz).save(iconset / f"icon_{sz}x{sz}.png")
        draw_icon(sz * 2).save(iconset / f"icon_{sz}x{sz}@2x.png")
    subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(ASSETS / "LingoBar.icns")], check=True)
    subprocess.run(["rm", "-rf", str(iconset)], check=True)


def build_hero():
    W, H = 1280, 640
    img = Image.new("RGB", (W, H), (8, 22, 28))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=(int(8 + 8 * t), int(22 + 16 * t), int(28 + 20 * t)))

    f_title = load_font(62, bold=True)
    f_sub = load_font(24)
    f_pill = load_font(18, bold=True)
    f_card = load_font(20, bold=True)
    f_small = load_font(16)

    icon = draw_icon(96)
    img.paste(icon, (80, 120), icon)
    d.text((196, 128), "LingoBar", fill=(248, 250, 252), font=f_title)
    d.text((84, 240), "Ultra-lightweight native macOS menu bar translator.", fill=(148, 163, 184), font=f_sub)
    d.text((84, 276), "Auto TR ↔ EN · Zero-Key Quick Mode · Local LLM Tone Polish", fill=(45, 212, 191), font=f_sub)

    pills = ["Native Swift", "Zero-Key Ready", "Local LLM Support", "0.0% Idle CPU", "TR / EN"]
    px = 84
    for p in pills:
        tw = int(d.textlength(p, font=f_pill))
        d.rounded_rectangle([px, 345, px + tw + 28, 385], radius=18, fill=(14, 42, 48), outline=(45, 212, 191), width=1)
        d.text((px + 14, 355), p, fill=(204, 251, 241), font=f_pill)
        px += tw + 40

    cx, cy, cw, ch = 815, 75, 390, 490
    d.rounded_rectangle([cx, cy, cx + cw, cy + ch], radius=22, fill=(15, 32, 38), outline=(45, 110, 110), width=2)
    d.text((cx + 24, cy + 20), "LingoBar   TR → EN", fill=(241, 245, 249), font=f_card)

    d.rounded_rectangle([cx + 22, cy + 72, cx + cw - 22, cy + 210], radius=14, fill=(22, 46, 54))
    d.text((cx + 36, cy + 88), "Source Text", fill=(148, 163, 184), font=f_small)
    d.text((cx + 36, cy + 120), "Yeni sürümü bu akşam canlıya", fill=(241, 245, 249), font=f_small)
    d.text((cx + 36, cy + 146), "alıyoruz, testler tamamen geçti.", fill=(241, 245, 249), font=f_small)

    d.rounded_rectangle([cx + 22, cy + 228, cx + cw - 22, cy + 266], radius=10, fill=(13, 148, 136))
    d.text((cx + 130, cy + 238), "Translate (⌘↩)", fill=(255, 255, 255), font=f_small)

    d.rounded_rectangle([cx + 22, cy + 286, cx + cw - 22, cy + 462], radius=14, fill=(22, 46, 54))
    d.text((cx + 36, cy + 302), "Translation", fill=(45, 212, 191), font=f_small)
    d.text((cx + 36, cy + 334), "We are deploying the new release", fill=(248, 250, 252), font=f_small)
    d.text((cx + 36, cy + 360), "tonight; all tests have passed.", fill=(248, 250, 252), font=f_small)

    img.save(ASSETS / "hero.png")


if __name__ == "__main__":
    build_icns()
    build_hero()
    print("Generated LingoBar.icns and hero.png")
