"""Convert a boss folder's jumbo_*.png frames to alpha cutouts for STAND mode.

Runs rembg (isnet-general-use — birefnet does not load in this venv) on every
jumbo frame in the boss folder, then trims all frames by the UNION alpha bbox
across ALL clips so the anchor never jumps between idle/telegraph/fire/strike.
Bottom edge = exact alpha bottom (feet), per the vehicle-cutout lesson: pad
below the feet makes a standing sprite float.

Frames are MY generated files (from slice_boss_rows/slice_boss_video) and are
regenerable from John's sources, so they are overwritten in place.

Run with the ComfyUI venv python:
  python cutout_boss_frames.py --boss "Apex"
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image

GAME = Path(r"D:\J Hayes\AI\NeonPossum")
ALPHA_T = 32


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--boss", required=True, help='folder name under Enemies/')
    ap.add_argument("--trim-y-only", action="store_true",
                    help="keep full frame width (use when beams extend to one "
                         "side — an x-trim would off-center the body)")
    args = ap.parse_args()

    folder = GAME / "assets" / "sprites" / "Enemies" / args.boss
    frames = sorted(folder.glob("jumbo_*.png"))
    if not frames:
        raise SystemExit(f"no jumbo_*.png frames in {folder}")

    from rembg import remove, new_session
    session = new_session("isnet-general-use")

    cut = {}
    for f in frames:
        im = Image.open(f).convert("RGBA")
        cut[f] = remove(im, session=session)
        print(f"rembg {f.name}")

    # Union bbox across every clip -> one shared crop, stable anchor.
    x0 = y0 = 10 ** 9
    x1 = y1 = -1
    for im in cut.values():
        a = np.array(im.getchannel("A"))
        ys, xs = np.where(a > ALPHA_T)
        if xs.size == 0:
            raise SystemExit("a frame came back fully transparent — check rembg output")
        x0, y0 = min(x0, xs.min()), min(y0, ys.min())
        x1, y1 = max(x1, xs.max()), max(y1, ys.max())

    if args.trim_y_only:
        x0, x1 = 0, next(iter(cut.values())).width - 1
    for f, im in cut.items():
        im.crop((x0, y0, x1 + 1, y1 + 1)).save(f)
    print(f"union crop ({x0},{y0})-({x1},{y1}) applied to {len(cut)} frames "
          f"-> {x1 - x0 + 1}x{y1 - y0 + 1}")


if __name__ == "__main__":
    main()
