"""Make overlay/elements/<KEY>_gold.webp: the element icon with its white frame (the 1-pixel ring
inside the black edge of the 16x16 sprite, shown 4x) recoloured gold. The overlays use it for a
hit with a weakness reaction (elements.js: key ending in "*"). Same size as the plain icon.

  python tools/make_gold_elements.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
GOLD = (255, 200, 40, 255)
S = 4                                  # scale of the sprites


def main():
    for f in sorted((ROOT / "overlay/elements").glob("???.webp")):
        im = Image.open(f).convert("RGBA")
        n = im.width // S              # 16
        px = im.load()
        changed = 0
        for y in range(im.height):
            for x in range(im.width):
                ox, oy = x // S, y // S
                ring = 1 <= ox <= n - 2 and 1 <= oy <= n - 2 and (ox in (1, n - 2) or oy in (1, n - 2))
                r, g, b, a = px[x, y]
                if ring and a == 255 and min(r, g, b) >= 0xC0:
                    px[x, y] = GOLD
                    changed += 1
        out = f.with_name(f.stem + "_gold.webp")
        im.save(out, lossless=True)
        print(out.name, changed // (S * S), "pixels")


if __name__ == "__main__":
    main()
