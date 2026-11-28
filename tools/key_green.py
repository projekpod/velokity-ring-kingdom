"""Turn green-screen (#00FF00) AI renders into transparent game sprites.

Usage:
  python3 tools/key_green.py <in_dir> <out_dir> [--shared] [--size 720] [--screen magenta]

--screen magenta keys #FF00FF instead, for objects that are green themselves
(plants, hedges). Those objects must not contain pink, purple or magenta.

Every image in <in_dir> (jpg/jfif/png/webp) becomes <out_dir>/<stem>.png.
--shared crops every image with ONE common box (union of all subjects),
so poses/expressions of the same character can be swapped in-game without
the body jumping. Without it each image is trimmed on its own (props).

Steps: alpha from green excess (G - max(R, B)), un-mix the background at
soft edges, despill (G <= max(R, B) and G <= R + 12, which removes the teal
JPEG fringe; nothing on the king is meant to be greener than that), choke
the matte ~1 px, drop specks but keep detached parts such as a flying
crown, crop, resize (LANCZOS). Stdlib + numpy + scipy + Pillow.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

LO, HI = 40.0, 140.0  # green excess: <=LO opaque, >=HI transparent
MARGIN = 24           # px around the subject box, source scale
EXTS = {".jpg", ".jpeg", ".jfif", ".png", ".webp"}


def key(path, screen="green"):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    if screen == "magenta":
        return _key_magenta(rgb)
    h, w, _ = rgb.shape
    border = np.concatenate([rgb[:8].reshape(-1, 3), rgb[-8:].reshape(-1, 3),
                             rgb[:, :8].reshape(-1, 3), rgb[:, -8:].reshape(-1, 3)])
    bg = np.median(border, axis=0)
    excess = rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])
    alpha = np.clip((HI - excess) / (HI - LO), 0.0, 1.0)
    a3 = alpha[..., None]
    fg = np.where(a3 > 0.02, (rgb - (1 - a3) * bg) / np.maximum(a3, 0.02), rgb)
    fg = np.clip(fg, 0, 255)
    fg[..., 1] = np.minimum(fg[..., 1], np.maximum(fg[..., 0], fg[..., 2]) + 6)
    fg[..., 1] = np.minimum(fg[..., 1], fg[..., 0] + 12)
    alpha = np.minimum(alpha, ndimage.minimum_filter(alpha, size=3))
    solid = alpha > 0.5
    lab, n = ndimage.label(solid)
    if n:
        sizes = ndimage.sum(solid, lab, range(1, n + 1))
        big = [i + 1 for i, s in enumerate(sizes) if s >= 0.0005 * h * w]
        alpha = alpha * ndimage.binary_dilation(np.isin(lab, big), iterations=6)
    alpha[alpha < 0.03] = 0
    return Image.fromarray(np.dstack([fg, alpha * 255]).astype(np.uint8), "RGBA")


def _key_magenta(rgb):
    h, w, _ = rgb.shape
    border = np.concatenate([rgb[:8].reshape(-1, 3), rgb[-8:].reshape(-1, 3),
                             rgb[:, :8].reshape(-1, 3), rgb[:, -8:].reshape(-1, 3)])
    bg = np.median(border, axis=0)
    excess = np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]
    alpha = np.clip((HI - excess) / (HI - LO), 0.0, 1.0)
    a3 = alpha[..., None]
    fg = np.where(a3 > 0.02, (rgb - (1 - a3) * bg) / np.maximum(a3, 0.02), rgb)
    fg = np.clip(fg, 0, 255)
    spill = np.maximum(np.minimum(fg[..., 0], fg[..., 2]) - fg[..., 1] - 12, 0)
    fg[..., 0] -= spill
    fg[..., 2] -= spill
    alpha = np.minimum(alpha, ndimage.minimum_filter(alpha, size=3))
    solid = alpha > 0.5
    lab, n = ndimage.label(solid)
    if n:
        sizes = ndimage.sum(solid, lab, range(1, n + 1))
        big = [i + 1 for i, s in enumerate(sizes) if s >= 0.0005 * h * w]
        alpha = alpha * ndimage.binary_dilation(np.isin(lab, big), iterations=6)
    alpha[alpha < 0.03] = 0
    return Image.fromarray(np.dstack([fg, alpha * 255]).astype(np.uint8), "RGBA")


def box(img, pad):
    x0, y0, x1, y1 = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return (max(0, x0 - pad), max(0, y0 - pad), min(img.width, x1 + pad), min(img.height, y1 + pad))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("in_dir", type=Path)
    ap.add_argument("out_dir", type=Path)
    ap.add_argument("--shared", action="store_true")
    ap.add_argument("--size", type=int, default=720, help="longest side of output")
    ap.add_argument("--screen", choices=("green", "magenta"), default="green")
    args = ap.parse_args()
    files = sorted(p for p in args.in_dir.iterdir() if p.suffix.lower() in EXTS)
    if not files:
        raise SystemExit(f"no images in {args.in_dir}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    keyed = {p.stem: key(p, args.screen) for p in files}
    if args.shared:
        bs = [box(i, MARGIN) for i in keyed.values()]
        common = (min(b[0] for b in bs), min(b[1] for b in bs),
                  max(b[2] for b in bs), max(b[3] for b in bs))
    for stem, img in keyed.items():
        img = img.crop(common if args.shared else box(img, MARGIN))
        s = args.size / max(img.size)
        img = img.resize((round(img.width * s), round(img.height * s)), Image.LANCZOS)
        img.save(args.out_dir / f"{stem}.png", optimize=True)
        print(f"{stem}.png {img.size[0]}x{img.size[1]}")


if __name__ == "__main__":
    main()
