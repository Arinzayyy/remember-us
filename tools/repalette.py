"""Re-grade the artist's flat PNG and prove it at gameplay scale.

The 2D art is the leverage point: Meshy inherits whatever the flat colours are,
so fixing values HERE is cheaper than fixing a mesh later.
"""
from PIL import Image, ImageDraw, ImageFilter, ImageChops, ImageFont
import numpy as np, math
from scipy import ndimage

SRC = '/root/.claude/uploads/70089b84-e6ce-512f-ac1a-d4dd02741dd4/229feb7a-image.png'


def lum(c):
    c = np.asarray(c, float) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return float(0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2])


# ---------------------------------------------------------------- cut out ---
def load_cut():
    a = np.asarray(Image.open(SRC).convert('RGB'))
    white = (a >= 246).all(2)
    lab, n = ndimage.label(white)
    border = set(lab[0].tolist()) | set(lab[-1].tolist()) | \
             set(lab[:, 0].tolist()) | set(lab[:, -1].tolist())
    border.discard(0)
    bg = np.isin(lab, list(border))
    return a.copy(), ~bg


# ------------------------------------------------------------ eye rebuild ---
EYES = [(1329, 450, 1396, 518), (1430, 450, 1497, 517)]

def fix_eyes(img):
    """Big blank sclera reads as two headlights at any distance. Give the eye
    a real iris and pupil so the FACE is what the player tracks, not the whites."""
    d = ImageDraw.Draw(img)
    for (x0, y0, x1, y1) in EYES:
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        r = (x1 - x0) / 2
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(238, 230, 220))
        ir = r * 0.70
        d.ellipse([cx - ir, cy - ir * 0.98, cx + ir, cy + ir * 1.02], fill=(104, 60, 32))
        pr = r * 0.34
        d.ellipse([cx - pr, cy - pr, cx + pr, cy + pr], fill=(22, 16, 12))
        hr = r * 0.17
        d.ellipse([cx - ir * 0.45 - hr, cy - ir * 0.42 - hr,
                   cx - ir * 0.45 + hr, cy - ir * 0.42 + hr], fill=(255, 252, 246))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(12, 10, 9), width=5)
    return img


# ------------------------------------------------------------- re-palette ---
SRC_PAL = {
    'cloak_lit':  (40, 72, 49),
    'cloak_mid':  (32, 57, 39),
    'cloak_dark': (29, 44, 33),
    'tunic':      (59, 55, 55),
    'leather_a':  (78, 51, 34),
    'leather_b':  (66, 46, 34),
    'leather_c':  (59, 43, 32),
    'leather_d':  (52, 36, 27),
    'leather_e':  (62, 40, 27),
    'darkbrown':  (47, 32, 24),
    'darkgrey':   (39, 35, 32),
    'leggings':   (26, 26, 26),
    'skin':       (159, 92, 47),
    'skin_shade': (126, 73, 37),
    'clasp':      (175, 118, 39),
}

# A = cloak becomes the LIGHT shape. B = untouched. C = middle.
OPT_A = {
    'cloak_lit':  (150, 165, 118),
    'cloak_mid':  (117, 133, 92),
    'cloak_dark': (84, 98, 66),
    'tunic':      (86, 76, 66),
    'leather_a':  (124, 84, 54),
    'leather_b':  (108, 74, 50),
    'leather_c':  (96, 66, 45),
    'leather_d':  (82, 56, 39),
    'leather_e':  (92, 61, 40),
    'darkbrown':  (66, 46, 34),
    'darkgrey':   (58, 52, 46),
    'leggings':   (44, 42, 40),
}
OPT_C = {
    'cloak_lit':  (108, 126, 86),
    'cloak_mid':  (84, 100, 68),
    'cloak_dark': (60, 74, 50),
    'tunic':      (72, 64, 56),
    'leather_a':  (108, 73, 47),
    'leather_b':  (94, 65, 44),
    'leather_c':  (84, 58, 40),
    'leather_d':  (72, 50, 35),
    'leather_e':  (80, 54, 36),
    'darkbrown':  (58, 41, 30),
    'darkgrey':   (50, 45, 40),
    'leggings':   (36, 34, 33),
}


def repalette(rgb, mapping, tol=10):
    out = rgb.copy().astype(np.int16)
    for name, s in SRC_PAL.items():
        if name not in mapping:
            continue
        t = mapping[name]
        m = (np.abs(out - np.array(s)).sum(2) <= tol)
        out[m] = t
    return np.clip(out, 0, 255).astype(np.uint8)
