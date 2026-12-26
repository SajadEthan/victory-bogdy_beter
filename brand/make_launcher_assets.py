#!/usr/bin/env python3
"""Draws the cyberpunk-rdna2 launcher and F10 Bogdy Menu theme artwork.

Usage: python brand/make_launcher_assets.py [<launcher folder>]

Writes:
  <launcher>/assets/logo.png        wide emblem + CYBERPUNK-RDNA2 wordmark
  <launcher>/assets/icon.ico        multi-size application/theme icon
  <launcher>/assets/banner.jpg      neon city header banner
  <launcher>/assets/select.png      neon glass selected-row plate
  <launcher>/assets/background.jpg  dark neon city backdrop
  <launcher>/theme/cyberpunk-rdna2/{logo.png,banner.jpg,select.png,background.jpg}

Requires Pillow and numpy (installed in the Windows build workflow). The
artwork follows the supplied Cyberpunk-Rdna 2 mark: neon V frame, sunset disc,
palm silhouettes, skyline and the Orbitron wordmark.
"""
import math
import random
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from make_assets import (
    CYAN,
    FONT,
    HOT,
    PALE,
    PINK,
    VIOLET,
    draw_emblem,
    draw_wordmark,
    vertical_gradient,
)


def logo_wide() -> Image.Image:
    source = draw_emblem((900, 560))
    emblem = source.crop(source.getbbox())
    word = draw_wordmark(118)
    gap = 28
    pad = 18
    width = pad * 2 + emblem.width + gap + word.width
    height = max(emblem.height, word.height) + pad * 2
    out = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    ey = (height - emblem.height) // 2
    wy = (height - word.height) // 2
    out.alpha_composite(emblem, (pad, ey))
    out.alpha_composite(word, (pad + emblem.width + gap, wy))
    # Keep the wide header asset at a practical size.
    max_h = 240
    if height > max_h:
        scale = max_h / height
        out = out.resize((max(1, round(width * scale)), max_h), Image.Resampling.LANCZOS)
    return out


def icon_image(size: int = 256) -> Image.Image:
    source = draw_emblem((900, 560))
    emblem = source.crop(source.getbbox())
    side = size
    scale = min((side - 16) / emblem.width, (side - 16) / emblem.height)
    mark = emblem.resize((max(1, round(emblem.width * scale)), max(1, round(emblem.height * scale))), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    # Dark neon ground behind the emblem for taskbar/icon readability.
    plate = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    pd = ImageDraw.Draw(plate)
    pd.rounded_rectangle([6, 6, side - 6, side - 6], radius=side // 6, fill=(10, 5, 20, 245), outline=PINK + (230,), width=max(2, side // 28))
    out = Image.alpha_composite(out, plate)
    out.alpha_composite(mark, ((side - mark.width) // 2, (side - mark.height) // 2))
    return out


def draw_skyline(draw: ImageDraw.ImageDraw, width: int, height: int, base_y: int, seed: int) -> None:
    rng = random.Random(seed)
    x = -10
    while x < width + 10:
        bw = rng.uniform(width * 0.018, width * 0.06)
        bh = rng.uniform(height * 0.10, height * 0.46)
        top = base_y - bh
        draw.rectangle([x, top, x + bw, height], fill=(6, 4, 14, 255))
        if rng.random() < 0.4:
            draw.rectangle([x + bw * 0.3, top - height * 0.03, x + bw * 0.7, top], fill=(6, 4, 14, 255))
        cols = max(1, int(bw / (width * 0.007)))
        rows = max(1, int(bh / (height * 0.035)))
        for cx in range(cols):
            for cy in range(rows):
                if rng.random() < 0.14:
                    wx = x + width * 0.002 + cx * (width * 0.006)
                    wy = top + height * 0.012 + cy * (height * 0.028)
                    colour = rng.choice([(255, 92, 214, 220), (92, 232, 255, 220), (255, 214, 102, 200)])
                    draw.rectangle([wx, wy, wx + width * 0.0022, wy + height * 0.008], fill=colour)
        x += bw + rng.uniform(width * 0.002, width * 0.009)


def draw_palm(draw: ImageDraw.ImageDraw, px: float, py: float, scale: float, flip: int) -> None:
    trunk = (7, 5, 17, 255)
    top_x = px + 22 * scale * flip
    top_y = py - 210 * scale
    for i in range(12):
        t = i / 11.0
        tx = px + (top_x - px) * t + 12 * scale * math.sin(t * 2.2) * flip
        ty = py + (top_y - py) * t
        r = (7 - 3 * t) * scale
        draw.ellipse([tx - r, ty - r, tx + r, ty + r], fill=trunk)
    for angle in (-155, -130, -105, -80, -55, -30, 155, 125):
        a = math.radians(angle)
        ex = top_x + math.cos(a) * 120 * scale * flip
        ey = top_y + math.sin(a) * 72 * scale + 16 * scale
        draw.line([(top_x, top_y), (ex, ey)], fill=trunk, width=max(2, int(6 * scale)))
        draw.ellipse([ex - 18 * scale, ey - 8 * scale, ex + 18 * scale, ey + 8 * scale], fill=trunk)


def banner_image() -> Image.Image:
    w, h = 1920, 480
    scene = Image.fromarray(
        vertical_gradient(w, h, [
            (0.00, (8, 4, 18)),
            (0.35, (30, 10, 62)),
            (0.64, (118, 20, 108)),
            (0.78, (255, 96, 126)),
            (0.88, (62, 16, 74)),
            (1.00, (7, 4, 16)),
        ]),
        "RGB",
    ).convert("RGBA")
    draw = ImageDraw.Draw(scene, "RGBA")
    # Neon sun disc with radial glow.
    cx, cy, r = 960, 335, 128
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for i in range(10, 0, -1):
        rr = r + i * 22
        alpha = int(18 * (11 - i) / 10)
        gd.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(255, 170, 120, alpha))
    glow = glow.filter(ImageFilter.GaussianBlur(18))
    scene = Image.alpha_composite(scene, glow)
    draw = ImageDraw.Draw(scene, "RGBA")
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 190, 120, 235))
    # Horizon grid.
    for i in range(8):
        y = 372 + i * 14
        draw.line([(0, y), (w, y)], fill=(255, 46, 166, max(16, 80 - i * 8)), width=1)
    for i in range(-12, 13):
        x0 = cx + i * 40
        x1 = cx + i * 185
        draw.line([(x0, 372), (x1, h)], fill=(92, 232, 255, 26), width=1)
    draw_skyline(draw, w, h, 384, seed=9331)
    draw_palm(draw, 222, 455, 1.05, 1)
    draw_palm(draw, 1700, 455, 1.05, -1)
    # Subtle scanlines.
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    for y in range(0, h, 4):
        od.line([(0, y), (w, y)], fill=(0, 0, 0, 16))
    return Image.alpha_composite(scene, overlay).convert("RGB")


def background_image() -> Image.Image:
    w, h = 1920, 1080
    scene = Image.fromarray(
        vertical_gradient(w, h, [
            (0.00, (5, 3, 12)),
            (0.42, (18, 7, 38)),
            (0.68, (54, 12, 86)),
            (0.82, (128, 22, 104)),
            (0.90, (38, 10, 52)),
            (1.00, (5, 3, 12)),
        ]),
        "RGB",
    ).convert("RGBA")
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([760, 470, 1160, 870], fill=(255, 120, 150, 55))
    glow = glow.filter(ImageFilter.GaussianBlur(120))
    scene = Image.alpha_composite(scene, glow)
    draw = ImageDraw.Draw(scene, "RGBA")
    draw_skyline(draw, w, h, 900, seed=4411)
    # Neon road stripes leading into the city.
    for i in range(-8, 9):
        x = 960 + i * 55
        draw.line([(x, 900), (960 + i * 190, 1080)], fill=(92, 232, 255, 24), width=2)
    for i in range(6):
        y = 900 + i * 34
        draw.line([(0, y), (w, y)], fill=(255, 46, 166, 42 - i * 5), width=1)
    dark = Image.new("RGBA", (w, h), (4, 2, 10, 120))
    return Image.alpha_composite(scene, dark).convert("RGB")


def select_plate() -> Image.Image:
    w, h = 960, 104
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.rounded_rectangle([8, 10, w - 8, h - 10], radius=18, fill=(255, 46, 166, 95), outline=(92, 232, 255, 160), width=6)
    glow = glow.filter(ImageFilter.GaussianBlur(10))
    out = Image.alpha_composite(out, glow)
    plate = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pd = ImageDraw.Draw(plate)
    pd.rounded_rectangle([10, 12, w - 10, h - 12], radius=16, fill=(32, 10, 56, 175), outline=(255, 92, 214, 235), width=2)
    # Left accent chevron.
    pd.polygon([(26, h // 2), (44, 26), (58, 26), (40, h // 2), (58, h - 26), (44, h - 26)], fill=(92, 232, 255, 235))
    pd.line([(70, 24), (w - 24, 24)], fill=(255, 46, 166, 110), width=1)
    pd.line([(70, h - 24), (w - 24, h - 24)], fill=(92, 232, 255, 80), width=1)
    return Image.alpha_composite(out, plate)


def main() -> None:
    launcher = Path(sys.argv[1] if len(sys.argv) > 1 else "launcher")
    assets = launcher / "assets"
    theme = launcher / "theme" / "cyberpunk-rdna2"
    assets.mkdir(parents=True, exist_ok=True)
    theme.mkdir(parents=True, exist_ok=True)

    logo = logo_wide()
    logo.save(assets / "logo.png", optimize=True)
    icon = icon_image(256)
    icon.save(assets / "icon.ico", format="ICO", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    icon.save(assets / "icon.png", optimize=True)
    banner = banner_image()
    banner.save(assets / "banner.jpg", quality=90, optimize=True)
    background = background_image()
    background.save(assets / "background.jpg", quality=88, optimize=True)
    select = select_plate()
    select.save(assets / "select.png", optimize=True)

    logo.save(theme / "logo.png", optimize=True)
    banner.save(theme / "banner.jpg", quality=90, optimize=True)
    background.save(theme / "background.jpg", quality=88, optimize=True)
    select.save(theme / "select.png", optimize=True)
    print("launcher assets", assets, "theme images", theme)


if __name__ == "__main__":
    main()
