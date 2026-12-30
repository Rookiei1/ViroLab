#!/usr/bin/env python3
"""Generates an opaque 1024x1024 bio-microscopy 3D-inspired AppIcon.png for ViroLab."""
import math
import struct
import zlib
from pathlib import Path

SIZE = 1024

def generate_with_pillow(out_path: Path) -> bool:
    try:
        from PIL import Image, ImageDraw, ImageFilter
    except ImportError:
        return False

    img = Image.new("RGB", (SIZE, SIZE), (6, 11, 20))
    px = img.load()
    cx = cy = SIZE / 2.0

    # Deep radial microscopy backdrop
    for y in range(SIZE):
        dy = (y - cy) / SIZE
        for x in range(SIZE):
            dx = (x - cx) / SIZE
            dist = math.hypot(dx, dy)
            glow = max(0.0, 1.0 - dist * 1.55) ** 2.1
            r = int(min(255, 7 + glow * 16))
            g = int(min(255, 14 + glow * 64))
            b = int(min(255, 28 + glow * 92))
            px[x, y] = (r, g, b)

    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    # Subtle microscope reticle rings
    for rad, alpha in [(420, 32), (340, 48), (255, 36)]:
        draw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), outline=(38, 216, 240, alpha), width=4)

    # 12 radial glycoprotein spikes (alternating cyan HA-style and coral S-style)
    spike_count = 12
    base_r = 218
    for i in range(spike_count):
        angle = (i * 2 * math.pi / spike_count) - math.pi / 2
        is_coral = (i % 3 == 0)
        color = (255, 77, 109, 255) if is_coral else (38, 216, 240, 255)
        tip_color = (255, 143, 163, 255) if is_coral else (114, 239, 221, 255)

        x0 = cx + math.cos(angle) * (base_r - 12)
        y0 = cy + math.sin(angle) * (base_r - 12)
        tip_dist = 338 if is_coral else 322
        x1 = cx + math.cos(angle) * tip_dist
        y1 = cy + math.sin(angle) * tip_dist

        draw.line((x0, y0, x1, y1), fill=color, width=26)

        # Trimeric crown head lobes
        perp = angle + math.pi / 2
        for offset in (-26, 0, 26):
            lx = x1 + math.cos(perp) * offset + math.cos(angle) * (10 if offset == 0 else -4)
            ly = y1 + math.sin(perp) * offset + math.sin(angle) * (10 if offset == 0 else -4)
            lr = 28 if offset == 0 else 22
            draw.ellipse((lx - lr, ly - lr, lx + lr, ly + lr), fill=color)
            draw.ellipse((lx - lr * 0.45, ly - lr * 0.45, lx + lr * 0.45, ly + lr * 0.45), fill=tip_color)

    # Outer lipid bilayer sphere with rim highlight
    draw.ellipse((cx - base_r, cy - base_r, cx + base_r, cy + base_r), fill=(15, 42, 74, 255), outline=(38, 216, 240, 235), width=16)
    inner_r = 180
    draw.ellipse((cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r), fill=(11, 28, 52, 255), outline=(114, 239, 221, 120), width=6)

    # Glowing coiled RNA/DNA helix inside center
    pts_a = []
    pts_b = []
    for k in range(60):
        t = k / 59.0
        y = cy - 115 + t * 230
        wave = math.sin(t * math.pi * 3.0) * 68
        pts_a.append((cx + wave, y))
        pts_b.append((cx - wave, y))
        if k % 5 == 0:
            draw.line((cx + wave, y, cx - wave, y), fill=(255, 209, 102, 160), width=7)

    draw.line(pts_a, fill=(114, 239, 221, 255), width=18, joint="curve")
    draw.line(pts_b, fill=(255, 209, 102, 255), width=18, joint="curve")

    # Soft bloom copy
    glow_layer = overlay.filter(ImageFilter.GaussianBlur(radius=14))
    combined = Image.alpha_composite(img.convert("RGBA"), glow_layer)
    combined = Image.alpha_composite(combined, overlay).convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    combined.save(out_path, format="PNG")
    print(f"Generated 1024x1024 AppIcon with Pillow -> {out_path}")
    return True

def main():
    out_path = Path(__file__).resolve().parent.parent / "ViroLab" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    if not generate_with_pillow(out_path):
        raise SystemExit("Pillow is required to render the icon. Please install Pillow or run in an environment with Pillow.")

if __name__ == "__main__":
    main()
