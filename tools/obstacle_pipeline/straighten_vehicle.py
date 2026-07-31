"""Straighten a vehicle cutout so it reads upright on the flat road.

Problem this solves (bus, 2026-07-03): AI renders bake in lens convergence
and a few degrees of yaw/tilt. On our axis-aligned sprite road that reads as
"the bus is leaning". A flat transform can't remove yaw (you'll still see a
sliver of one flank) but it CAN make the silhouette edges vertical, which is
what the eye checks at gameplay speed.

Method (measured, not eyeballed):
  1. Per row of the alpha channel, find left/right silhouette edges.
  2. Robust-fit a line to each edge over the body rows (trims outliers like
     mirrors / antennas via 2-pass residual rejection).
  3. Build the quad those lines span and perspective-warp it to a rectangle.
  4. Crop to the exact alpha bbox (pad floats the sprite off the road —
     LESSON from 2026-07-03, see CLAUDE.md).

Usage:
  python straighten_vehicle.py <in.png> <out.png> [--body-top 0.15] [--body-bot 0.97]

body-top/body-bot: fraction of sprite height used for edge fitting; default
skips the roof taper and uses the boxy body. Writes a side-by-side debug
image next to <out.png> as <out>_debug.png.
"""
import sys
import argparse
import numpy as np
from PIL import Image

ALPHA_T = 32  # alpha threshold for "solid" pixel


def edge_points(alpha: np.ndarray, top: int, bot: int):
    """Per-row leftmost/rightmost solid x between rows [top, bot)."""
    ys, ls, rs = [], [], []
    for y in range(top, bot):
        xs = np.nonzero(alpha[y] > ALPHA_T)[0]
        if xs.size < 8:
            continue
        ys.append(y)
        ls.append(xs[0])
        rs.append(xs[-1])
    return np.array(ys, float), np.array(ls, float), np.array(rs, float)


def robust_line(y: np.ndarray, x: np.ndarray, passes: int = 2):
    """Fit x = a*y + b, rejecting outliers (mirrors, greebles) each pass."""
    keep = np.ones_like(y, bool)
    a = b = 0.0
    for _ in range(passes + 1):
        a, b = np.polyfit(y[keep], x[keep], 1)
        res = np.abs(x - (a * y + b))
        cut = max(3.0, 2.0 * np.median(res[keep]))
        keep = res < cut
    return a, b


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--body-top", type=float, default=0.15)
    ap.add_argument("--body-bot", type=float, default=0.97)
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGBA")
    a = np.asarray(im)[:, :, 3]
    h, w = a.shape

    ys, ls, rs = edge_points(a, int(h * args.body_top), int(h * args.body_bot))
    if ys.size < 20:
        sys.exit("not enough silhouette rows to fit — check alpha")

    la, lb = robust_line(ys, ls)
    ra, rb = robust_line(ys, rs)
    y0, y1 = float(ys[0]), float(ys[-1])
    print(f"edge slopes  left {la:+.4f}  right {ra:+.4f}  "
          f"(px of x-drift per px of y; 0 = already vertical)")

    # Source quad: where the fitted edges are at body top/bottom.
    src_q = [(la * y0 + lb, y0), (ra * y0 + rb, y0),
             (ra * y1 + rb, y1), (la * y1 + lb, y1)]
    # Dest rectangle: keep the BOTTOM edge (road contact) where it is,
    # move the top corners to sit directly above the bottom ones.
    dst_q = [(la * y1 + lb, y0), (ra * y1 + rb, y0),
             (ra * y1 + rb, y1), (la * y1 + lb, y1)]

    # PIL wants coeffs mapping DEST -> SRC.
    A = []
    for (dx, dy), (sx, sy) in zip(dst_q, src_q):
        A.append([dx, dy, 1, 0, 0, 0, -sx * dx, -sx * dy])
        A.append([0, 0, 0, dx, dy, 1, -sy * dx, -sy * dy])
    B = np.array(src_q, float).flatten()
    coeffs = np.linalg.solve(np.array(A, float), B)

    out = im.transform(im.size, Image.PERSPECTIVE, tuple(coeffs),
                       Image.BICUBIC, fillcolor=(0, 0, 0, 0))

    # Exact alpha crop — no floating pad.
    oa = np.asarray(out)[:, :, 3]
    rows = np.nonzero(oa.max(axis=1) > ALPHA_T)[0]
    cols = np.nonzero(oa.max(axis=0) > ALPHA_T)[0]
    out = out.crop((cols[0], rows[0], cols[-1] + 1, rows[-1] + 1))
    out.save(args.dst)
    print(f"saved {args.dst}  {out.size[0]}x{out.size[1]} (was {w}x{h})")

    dbg = Image.new("RGBA", (im.width + out.width + 8, max(im.height, out.height)),
                    (24, 24, 32, 255))
    dbg.paste(im, (0, 0), im)
    dbg.paste(out, (im.width + 8, 0), out)
    dbg_path = args.dst.rsplit(".", 1)[0] + "_debug.png"
    dbg.save(dbg_path)
    print(f"debug side-by-side: {dbg_path}")


if __name__ == "__main__":
    main()
