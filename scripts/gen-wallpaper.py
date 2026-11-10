#!/usr/bin/env python3
"""Generate the hyprdroid wallpaper: dark abstract aurora ribbons (Catppuccin Mocha).

Usage: gen-wallpaper.py [WIDTH HEIGHT] [OUTPUT]   (default 3840x1600, ultrawide)
Needs: python3-numpy python3-pil
"""
import sys
import numpy as np
from PIL import Image, ImageFilter

args = sys.argv[1:]
W, H = (int(args[0]), int(args[1])) if len(args) >= 2 else (3840, 1600)
OUT = args[2] if len(args) >= 3 else (args[0] if len(args) == 1 else "wallpaper.png")

rng = np.random.default_rng(7)
hexc = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
CRUST, BASE = hexc("0b0b12"), hexc("1a1a28")
MAUVE, BLUE, PINK, TEAL, SAPPHIRE, PEACH = map(
    hexc, ("cba6f7", "89b4fa", "f5c2e7", "94e2d5", "74c7ec", "fab387"))

# Work at half resolution for the soft layers, upscale at the end.
w, h = W // 2, H // 2
y, x = np.mgrid[0:h, 0:w].astype(np.float32)
u, v = x / w, y / h

# Background: diagonal dark gradient with a vignette.
t = np.clip(0.55 * u + 0.75 * (1 - v), 0, 1)[..., None]
img = CRUST * (1 - t) + BASE * t

def glow(cx, cy, rx, ry, color, strength):
    d = ((u - cx) / rx) ** 2 + ((v - cy) / ry) ** 2
    return np.exp(-d)[..., None] * color * strength

img += glow(0.18, 0.95, 0.45, 0.50, MAUVE, 0.20)
img += glow(0.85, 0.10, 0.50, 0.45, BLUE, 0.16)
img += glow(0.62, 0.78, 0.30, 0.28, PINK, 0.08)

# Ribbons: stacked sine curves; each is a thin bright crest with a long
# translucent body fading downwards, like folded silk / aurora.
ribbons = [
    (0.70, 0.085, 0.9, 0.3, MAUVE,    0.30),
    (0.63, 0.110, 1.3, 1.9, BLUE,     0.26),
    (0.56, 0.070, 1.7, 3.4, SAPPHIRE, 0.20),
    (0.78, 0.060, 2.1, 5.0, PINK,     0.22),
    (0.48, 0.095, 0.7, 4.2, TEAL,     0.13),
    (0.86, 0.050, 2.6, 0.8, PEACH,    0.10),
]
for base_y, amp, freq, phase, color, strength in ribbons:
    curve = (base_y
             + amp * np.sin(2 * np.pi * (freq * u + phase / 6.283))
             + 0.35 * amp * np.sin(2 * np.pi * (2.3 * freq * u) + phase * 1.7)
             - 0.22 * (u - 0.5))
    d = v - curve                         # >0 below the crest
    body = np.where(d > 0, np.exp(-d / 0.16), 0.0)
    crest = np.exp(-(d / 0.0035) ** 2)
    edge = np.where(d > 0, np.exp(-np.maximum(d, 0) / 0.012), np.exp(np.minimum(d, 0) / 0.004))
    shade = 0.55 + 0.45 * np.sin(2 * np.pi * (freq * 1.5 * u) + phase)  # folds
    a = strength * (0.55 * body * shade + 0.5 * edge + 0.9 * crest)
    img = img * (1 - 0.35 * a[..., None]) + color * a[..., None]

# Vignette + tone mapping keep it dark enough for a desktop.
vig = 1 - 0.55 * ((u - 0.5) ** 2 * 1.2 + (v - 0.5) ** 2 * 1.6)
img = np.clip(img * vig[..., None], 0, None)
img = img / (1 + 0.35 * img)

im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
im = im.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6))

# Fine grain hides banding in the gradients.
arr = np.asarray(im).astype(np.float32)
arr += rng.normal(0, 1.6, (H, W, 1)).astype(np.float32)
Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(OUT, optimize=True)
print(f"wrote {OUT} ({W}x{H})")
