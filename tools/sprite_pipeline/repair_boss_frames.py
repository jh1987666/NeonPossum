"""Repair boss jumbo frames: canvas headroom + body-interior alpha floor.

Per John 2026-09-04 test notes: fire art is cropped at the canvas edges
(Warden/Synapsis arms, Apex cannons) and baked-in beam glow punched
transparent holes through bodies (Rat Queen chest, Commissioner torso).

The floor uses MORPHOLOGICAL CLOSING, not flood fill: rembg fire frames are
riddled with speckled semi-transparency (the purple beam haze), so the
background flood leaks into the body and "enclosed" means nothing. Closing
with a ~13px kernel bridges that speckle to recover the true silhouette;
everything inside the closed body that isn't already opaque gets floored,
and the 1px edge ring is kept soft so we don't grow a hard outline.

Two ops, applied to every jumbo_*.png in the boss folder (all clips get the
SAME final canvas so the draw anchor never jumps):
  1. PAD   — add headroom so clipped art has room (uniform across all frames).
  2. FLOOR — opaque-fill the body interior as described above.

Frames are regenerable from John's sources and were backed up to
_backup_pre_bossfix_2026-09-04/ first, so they are overwritten in place.

Run:
  python repair_boss_frames.py --boss "Apex" --pad-l 0.10 --pad-r 0.10
  python repair_boss_frames.py --boss "Sentinel Prime" --floor-only
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

GAME = Path(r"F:\J Hayes\AI\NeonPossum")
ALPHA_T = 32          # below this alpha a pixel counts as "background/empty"
KERNEL = 13           # closing kernel (px) — bridges rembg beam speckle
FLOOR_T = 230         # interior pixels below this alpha are floored opaque.
                      # 230 keeps the near-solid beam core (230-255) translucent;
                      # 255 would plate over it and read as a cardboard cutout.


def body_mask(a: np.ndarray) -> np.ndarray:
    """True body silhouette: largest alpha component, closed, holes filled."""
    m = a > ALPHA_T
    lab, n = ndimage.label(m)
    if n > 1:
        sizes = ndimage.sum(m, lab, range(1, n + 1))
        m = lab == (1 + int(np.argmax(sizes)))
    m = ndimage.binary_closing(m, structure=np.ones((KERNEL, KERNEL)))
    m = ndimage.binary_fill_holes(m)
    return m


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--boss", required=True)
    ap.add_argument("--pad-l", type=float, default=0.0, help="extra left canvas, fraction of width")
    ap.add_argument("--pad-r", type=float, default=0.0)
    ap.add_argument("--pad-t", type=float, default=0.0)
    ap.add_argument("--pad-b", type=float, default=0.0)
    ap.add_argument("--floor-only", action="store_true", help="skip padding, only fix holes")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    folder = GAME / "assets" / "sprites" / "Enemies" / args.boss
    frames = sorted(folder.glob("jumbo_*.png"))
    if not frames:
        raise SystemExit(f"no jumbo_*.png in {folder}")

    sizes = {Image.open(f).size for f in frames}
    assert len(sizes) == 1, f"mixed canvas sizes in {args.boss}: {sizes}"
    w, h = sizes.pop()
    pl, pr = int(round(w * args.pad_l)), int(round(w * args.pad_r))
    pt, pb = int(round(h * args.pad_t)), int(round(h * args.pad_b))
    if args.floor_only:
        pl = pr = pt = pb = 0
    nw, nh = w + pl + pr, h + pt + pb
    print(f"{args.boss}: {len(frames)} frames {w}x{h} -> {nw}x{nh} (pad l{pl} r{pr} t{pt} b{pb})")

    for f in frames:
        im = Image.open(f).convert("RGBA")
        arr = np.array(im)
        a = arr[..., 3]

        # 1. FLOOR the body interior (before padding — pad adds real background)
        body = body_mask(a)
        edge = body & ~ndimage.binary_erosion(body)          # 1px rim stays soft
        fill = body & ~edge & (a < FLOOR_T)
        n_fill = int(fill.sum())
        arr[..., 3] = np.where(fill, 255, arr[..., 3])

        # 2. PAD canvas
        if (pl or pr or pt or pb):
            out = np.zeros((nh, nw, 4), dtype=np.uint8)
            out[pt:pt+h, pl:pl+w] = arr
            arr = out

        if not args.dry_run:
            Image.fromarray(arr, "RGBA").save(f)
        print(f"  {f.name}: interior_floored={n_fill}")


if __name__ == "__main__":
    main()
