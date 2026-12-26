#!/usr/bin/env python3
"""
Placeholder pixel sprites for Remember Us.

These are PROGRAMMER ART. They exist so the game stops being coloured boxes and
starts reading as two people, and so the sprite pipeline is real and tested
before a human artist is ever hired. Real art drops into the same slots.

They follow the canon design in the story bible:
  HIM  — shoulder-length locs, short beard, green cloak with gold clasp,
         dark tunic, brown belt, forearm wraps, sword at his hip.
  HER  — high afro puff, two beaded braids framing the face, gold hoop,
         the SAME green cloak and the SAME gold clasp, bow across her back.

The matching cloaks are load-bearing, not decoration — they dress as a unit.

Run:  python3 tools/make_sprites.py
Out:  art/he_*.png, art/she_*.png   (32x48, transparent, nearest-neighbour)
"""
from PIL import Image
import os

W, H = 32, 48
OUT = os.path.join(os.path.dirname(__file__), "..", "art")

# --- palette ---------------------------------------------------------------
SKIN_H  = (122, 74, 46)     # him
SKIN_S  = (104, 61, 38)     # her
HAIR    = (28, 20, 18)
CLOAK   = (46, 82, 54)      # the shared green
CLOAK_D = (32, 58, 39)
TUNIC   = (38, 40, 46)
LEATHER = (92, 62, 38)
GOLD    = (198, 160, 62)
STEEL   = (176, 182, 192)
WOOD    = (120, 84, 46)
WHITE   = (232, 232, 236)
EYE     = (18, 18, 20)


def px(img, x, y, c):
    if 0 <= x < W and 0 <= y < H:
        img.putpixel((x, y), c + (255,))


def rect(img, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(img, x, y, c)


def base_body(img, skin, leg_offset=0):
    """Shared skeleton: head, torso, cloak, legs. leg_offset animates the walk."""
    # legs
    rect(img, 12, 36, 14, 44 - leg_offset, TUNIC)
    rect(img, 17, 36, 19, 44 + leg_offset, TUNIC)
    rect(img, 12, 45 - leg_offset, 14, 46 - leg_offset, LEATHER)   # boots
    rect(img, 17, 45 + leg_offset, 19, 46 + leg_offset, LEATHER)

    # torso
    rect(img, 11, 22, 20, 36, TUNIC)
    # cloak over the shoulders and down the back
    rect(img, 9, 21, 22, 26, CLOAK)
    rect(img, 9, 26, 11, 38, CLOAK_D)
    rect(img, 20, 26, 22, 38, CLOAK_D)
    px(img, 15, 24, GOLD); px(img, 16, 24, GOLD)      # the clasp
    px(img, 15, 25, GOLD); px(img, 16, 25, GOLD)

    # belt
    rect(img, 11, 33, 20, 35, LEATHER)
    px(img, 15, 34, GOLD); px(img, 16, 34, GOLD)

    # arms + forearm wraps
    rect(img, 8, 26, 10, 33, skin)
    rect(img, 21, 26, 23, 33, skin)
    rect(img, 8, 30, 10, 32, TUNIC)
    rect(img, 21, 30, 23, 32, TUNIC)

    # head + neck
    rect(img, 15, 20, 16, 22, skin)
    rect(img, 11, 9, 20, 20, skin)
    # eyes
    px(img, 13, 14, WHITE); px(img, 14, 14, EYE)
    px(img, 18, 14, WHITE); px(img, 17, 14, EYE)


def him(leg_offset=0, jump=False):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    base_body(img, SKIN_H, leg_offset)
    # locs — shoulder length, falling either side
    rect(img, 10, 6, 21, 12, HAIR)
    rect(img, 9, 8, 11, 22, HAIR)
    rect(img, 20, 8, 22, 22, HAIR)
    for x in (9, 11, 20, 22):
        px(img, x, 23, HAIR); px(img, x, 24, HAIR)
    # short beard
    rect(img, 12, 18, 19, 20, HAIR)
    rect(img, 13, 16, 18, 17, HAIR)
    # sword at the hip
    rect(img, 24, 30, 25, 42, STEEL)
    rect(img, 23, 29, 26, 30, GOLD)
    px(img, 24, 28, GOLD); px(img, 25, 28, GOLD)
    if jump:
        rect(img, 8, 22, 10, 27, SKIN_H)      # arms up
        rect(img, 21, 22, 23, 27, SKIN_H)
    return img


def her(leg_offset=0, jump=False):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    base_body(img, SKIN_S, leg_offset)
    # high afro puff
    rect(img, 11, 2, 20, 9, HAIR)
    rect(img, 10, 4, 21, 8, HAIR)
    px(img, 12, 1, HAIR); px(img, 19, 1, HAIR)
    # two braids framing the face, with beads
    rect(img, 9, 10, 10, 21, HAIR)
    rect(img, 21, 10, 22, 21, HAIR)
    px(img, 9, 22, GOLD); px(img, 10, 22, GOLD)
    px(img, 21, 22, GOLD); px(img, 22, 22, GOLD)
    # hoop earring
    px(img, 20, 16, GOLD); px(img, 20, 17, GOLD)
    # bow across her back
    for i, y in enumerate(range(24, 38)):
        bulge = 0 if i in (0, 13) else (1 if i in (1, 12) else 2)
        px(img, 24 + bulge, y, WOOD)
    px(img, 24, 24, WOOD); px(img, 24, 37, WOOD)
    for y in range(25, 37):
        px(img, 24, y, (198, 198, 190))       # bowstring
    if jump:
        rect(img, 8, 22, 10, 27, SKIN_S)
        rect(img, 21, 22, 23, 27, SKIN_S)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    frames = {
        "idle":  (0, False),
        "walk1": (1, False),
        "walk2": (-1, False),
        "jump":  (2, True),
    }
    for name, (off, jump) in frames.items():
        him(off, jump).save(os.path.join(OUT, f"he_{name}.png"))
        her(off, jump).save(os.path.join(OUT, f"she_{name}.png"))
    print("wrote", len(frames) * 2, "sprites to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
