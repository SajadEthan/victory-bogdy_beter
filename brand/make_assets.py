#!/usr/bin/env python3
"""Draws the cyberpunk-rdna2 branding sprites for the engine overlay.

Usage: python brand/make_assets.py <crates/bogdy-gpu/assets>

Requires Pillow and numpy. The emblem is a neon V with a sunset city and palms,
matching the supplied Cyberpunk-Rdna 2 mark. The wordmark uses Orbitron
(SIL Open Font License 1.1, see brand/OFL-Orbitron.txt).
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
FONT = ROOT / "Orbitron-Bold.ttf"
WORD = "CYBERPUNK-RDNA2"

PINK = (255, 46, 166)
HOT = (255, 92, 214)
CYAN = (92, 232, 255)
VIOLET = (170, 96, 255)
PALE = (247, 242, 255)


def font(size: int) -> ImageFont.FreeTypeFont:
    face = ImageFont.truetype(str(FONT), size)
    try:
        face.set_variation_by_axes([800])
    except Exception:
        pass
    return face


def vertical_gradient(width: int, height: int, stops):
    """stops: [(position 0..1, (r, g, b)), ...]"""
    y = np.linspace(0.0, 1.0, height, dtype=np.float32)
    pos = np.array([p for p, _ in stops], dtype=np.float32)
    cols = np.array([c for _, c in stops], dtype=np.float32)
    rgb = np.stack([np.interp(y, pos, cols[:, i]) for i in range(3)], axis=1)
    return np.broadcast_to(rgb[:, None, :], (height, width, 3)).astype(np.uint8)


def draw_emblem(size=(1914, 1190)) -> Image.Image:
    width, height = size
    sx, sy = width / 1914.0, height / 1190.0

    def pt(x, y):
        return (x * sx, y * sy)

    # Neon V band: two arms meeting at the bottom. The scene is clipped to it.
    v_outer = [pt(150, 120), pt(680, 120), pt(957, 760), pt(1234, 120), pt(1764, 120), pt(957, 1160)]
    mask = Image.new("L", (width, height), 0)
    ImageDraw.Draw(mask).polygon(v_outer, fill=255)

    scene = Image.fromarray(vertical_gradient(width, height, [
        (0.00, (18, 8, 38)),
        (0.38, (64, 13, 96)),
        (0.62, (190, 28, 122)),
        (0.78, (255, 112, 76)),
        (1.00, (10, 7, 21)),
    ]), "RGB").convert("RGBA")

    # Sunset disc and glow behind the city.
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    cx, cy = 957.0 * sx, 760.0 * sy
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    rr = 196.0 * sy
    disc = np.clip((rr - r) / (18.0 * sy), 0.0, 1.0)
    halo = np.exp(-np.maximum(r - rr, 0.0) / (95.0 * sy)) * 0.35
    arr = np.asarray(scene).astype(np.float32)
    sun = np.array([255, 198, 112], dtype=np.float32)
    arr[..., :3] = arr[..., :3] * (1.0 - disc[..., None]) + sun * disc[..., None]
    arr[..., :3] = np.clip(arr[..., :3] + sun * halo[..., None], 0, 255)
    scene = Image.fromarray(arr.astype(np.uint8), "RGBA")

    city = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    d = ImageDraw.Draw(city)
    rng = random.Random(4411)
    # Skyline silhouette across the lower part of the V.
    x = 250 * sx
    while x < 1660 * sx:
        bw = rng.uniform(28, 78) * sx
        bh = rng.uniform(92, 330) * sy
        top = 1035 * sy - bh
        d.rectangle([x, top, x + bw, 1125 * sy], fill=(8, 6, 19, 255))
        if rng.random() < 0.5:
            d.rectangle([x + bw * 0.35, top - 18 * sy, x + bw * 0.65, top], fill=(8, 6, 19, 255))
        # Lit windows, kept sparse and dim so they read as neon, not noise.
        cols = max(1, int(bw / (13 * sx)))
        rows = max(1, int(bh / (17 * sy)))
        for cxw in range(cols):
            for cyw in range(rows):
                if rng.random() < 0.16:
                    wx = x + 5 * sx + cxw * 13 * sx
                    wy = top + 8 * sy + cyw * 17 * sy
                    colour = rng.choice([(255, 86, 190, 230), (92, 232, 255, 230), (255, 214, 102, 220)])
                    d.rectangle([wx, wy, wx + 4 * sx, wy + 6 * sy], fill=colour)
        x += bw + rng.uniform(3, 12) * sx

    # Two palm silhouettes in front of the skyline.
    def palm(px, py, lean, flip):
        trunk = (7, 5, 17, 255)
        for i in range(12):
            t = i / 11.0
            tx = px + lean * t + 16 * sx * math.sin(t * 2.2) * flip
            ty = py - 330 * sy * t
            d.ellipse([tx - (10 - 5 * t) * sx, ty - 12 * sy, tx + (10 - 5 * t) * sx, ty + 12 * sy], fill=trunk)
        crown = (px + lean + 12 * sx, py - 330 * sy)
        for angle in (-150, -125, -100, -75, -50, -25, 150, 120):
            a = math.radians(angle)
            ex = crown[0] + math.cos(a) * 125 * sx * flip
            ey = crown[1] + math.sin(a) * 88 * sy + 30 * sy
            d.line([crown, (ex, ey)], fill=trunk, width=max(3, int(9 * sx)))
            d.ellipse([ex - 25 * sx, ey - 12 * sy, ex + 25 * sx, ey + 12 * sy], fill=trunk)

    palm(475 * sx, 1110 * sy, -22 * sx, 1)
    palm(1435 * sx, 1110 * sy, 24 * sx, -1)
    scene = Image.alpha_composite(scene, city)

    # Clip the scene into the V, then lay the neon frame and its glow on top.
    out = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    out.paste(scene, (0, 0), mask)

    glow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.line(v_outer + [v_outer[0]], fill=VIOLET + (220,), width=max(8, int(30 * sx)), joint="curve")
    glow = glow.filter(ImageFilter.GaussianBlur(radius=22 * sx))
    out = Image.alpha_composite(out, glow)

    frame = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    fd = ImageDraw.Draw(frame)
    fd.line(v_outer + [v_outer[0]], fill=PINK + (255,), width=max(8, int(15 * sx)), joint="curve")
    fd.line([pt(690, 150), pt(957, 724), pt(1224, 150)], fill=CYAN + (235,), width=max(4, int(5 * sx)), joint="curve")
    out = Image.alpha_composite(out, frame)

    # A small neon underline under the V.
    bar = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bar)
    bd.rounded_rectangle([pt(710, 1120), pt(1204, 1134)], radius=7 * sx, fill=HOT + (230,))
    bar = Image.alpha_composite(bar.filter(ImageFilter.GaussianBlur(radius=7 * sx)), bar)
    out = Image.alpha_composite(out, bar)
    return out


def draw_wordmark(height: int, width: int | None = None, exact=None) -> Image.Image:
    """Text cut from neon. exact=(w, h) fits into a fixed canvas without stretching."""
    base_size = max(48, int(height * 0.86))
    face = font(base_size)
    probe = Image.new("L", (8, 8))
    bbox = ImageDraw.Draw(probe).textbbox((0, 0), WORD, font=face)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    pad = max(8, int(height * 0.16))
    mask = Image.new("L", (tw + pad * 2, th + pad * 2), 0)
    ImageDraw.Draw(mask).text((pad - bbox[0], pad - bbox[1]), WORD, 255, font=face)
    mask = mask.crop(mask.getbbox())
    padded = Image.new("L", (mask.width + 4, mask.height + 4), 0)
    padded.paste(mask, (2, 2))
    mask = padded

    if exact is not None:
        ew, eh = exact
        scale = min((ew - 16) / mask.width, (eh - 12) / mask.height)
        rw, rh = max(1, round(mask.width * scale)), max(1, round(mask.height * scale))
        mask = mask.resize((rw, rh), Image.Resampling.LANCZOS)
        canvas = Image.new("L", (ew, eh), 0)
        canvas.paste(mask, ((ew - rw) // 2, (eh - rh) // 2))
        mask = canvas
    else:
        rw = round(mask.width * height / mask.height)
        if width is not None and rw > width:
            height = round(height * width / rw)
            rw = width
        mask = mask.resize((rw, height), Image.Resampling.LANCZOS)

    w, h = mask.size
    # Diagonal neon gradient with a pale highlight band.
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    t = np.clip((xx / max(1, w - 1)) * 0.72 + (yy / max(1, h - 1)) * 0.28, 0.0, 1.0)
    c0 = np.array(CYAN, dtype=np.float32)
    c1 = np.array(PALE, dtype=np.float32)
    c2 = np.array(PINK, dtype=np.float32)
    c3 = np.array(VIOLET, dtype=np.float32)
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    rgb[t < 0.25] = c0
    rgb = np.where((t >= 0.25)[..., None], c1, rgb)
    # Piecewise interpolation with a bright cyan-white edge into hot pink/violet.
    out = np.zeros_like(rgb)
    for i in range(3):
        out[..., i] = np.interp(t, [0.0, 0.30, 0.55, 0.80, 1.0], [c0[i], c1[i], c2[i], c3[i], c2[i]])
    alpha = np.asarray(mask, dtype=np.float32)
    rgba = np.dstack([np.clip(out, 0, 255), alpha]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def main():
    assets = Path(sys.argv[1])
    assets.mkdir(parents=True, exist_ok=True)

    emblem = draw_emblem((1914, 1190))
    emblem.save(assets / "splash-emblem.png", optimize=True)

    splash_word = draw_wordmark(140, width=1820)
    splash_word.save(assets / "splash-wordmark.png", optimize=True)

    overlay_word = draw_wordmark(80, exact=(800, 80))
    (assets / "bogdy-vi-wordmark.rgba").write_bytes(overlay_word.tobytes())

    mark = emblem.copy()
    box = mark.getbbox()
    mark = mark.crop(box)
    side = 128
    scale = min((side - 10) / mark.width, (side - 10) / mark.height)
    mark = mark.resize((max(1, round(mark.width * scale)), max(1, round(mark.height * scale))), Image.Resampling.LANCZOS)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.alpha_composite(mark, ((side - mark.width) // 2, (side - mark.height) // 2))
    (assets / "bogdy-vi-logo-128.rgba").write_bytes(square.tobytes())

    icon = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    big = emblem.crop(emblem.getbbox())
    scale = min(232 / big.width, 232 / big.height)
    big = big.resize((round(big.width * scale), round(big.height * scale)), Image.Resampling.LANCZOS)
    icon.alpha_composite(big, ((256 - big.width) // 2, (256 - big.height) // 2))
    icon.save(assets / "bogdy-vi.ico", format="ICO", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("emblem", emblem.size, "splash wordmark", splash_word.size, "overlay wordmark", overlay_word.size, "icon", icon.size)


if __name__ == "__main__":
    main()
