"""Extract jumbotron flipbook clips from a boss VIDEO (e.g. Gemini renders).

Videos beat sheets for frame consistency — same character by construction.
Crop to ONE character (Gemini twin-shots are common), pick explicit frame
indices per clip, bake ping-pong into the list for looping clips
(idle/telegraph/strike loop in boss.gd; fire is one-shot — forward only).

Run with the ComfyUI venv python (has cv2):
  python slice_boss_video.py <video.mp4> --boss "Transit Warden" ^
      --crop 260,0,680,720 ^
      --clip idle:0,20,40,60,40,20 ^
      --clip telegraph:80,95,110,130,110,95 ^
      --clip fire:195,210,225,238

Output: assets/sprites/Enemies/<boss>/jumbo_01.png..        (idle)
        assets/sprites/Enemies/<boss>/jumbo_<clip>_01.png.. (others)
boss.gd scans numbered frames from 01 and stops at the first gap.
"""
import argparse
from pathlib import Path
import cv2

GAME = Path(r"F:\J Hayes\AI\NeonPossum")
VALID = {"idle", "telegraph", "fire", "strike"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("video")
    ap.add_argument("--boss", required=True, help='folder name under Enemies/')
    ap.add_argument("--crop", default=None, help="x0,y0,x1,y1 (default: full frame)")
    ap.add_argument("--clip", action="append", required=True,
                    help="name:i,i,i,...  (repeatable; bake ping-pong into the list)")
    args = ap.parse_args()

    out_dir = GAME / "assets" / "sprites" / "Enemies" / args.boss
    if not out_dir.is_dir():
        raise SystemExit(f"boss folder not found: {out_dir}")

    crop = [int(x) for x in args.crop.split(",")] if args.crop else None
    v = cv2.VideoCapture(args.video)
    total = int(v.get(cv2.CAP_PROP_FRAME_COUNT))

    for spec in args.clip:
        name, _, lst = spec.partition(":")
        name = name.strip().lower()
        if name not in VALID:
            raise SystemExit(f"unknown clip '{name}'; valid: {sorted(VALID)}")
        prefix = "jumbo_" if name == "idle" else f"jumbo_{name}_"
        for n, idx in enumerate([int(i) for i in lst.split(",")], start=1):
            if idx >= total:
                raise SystemExit(f"frame {idx} out of range (video has {total})")
            v.set(cv2.CAP_PROP_POS_FRAMES, idx)
            ok, fr = v.read()
            if not ok:
                raise SystemExit(f"failed to read frame {idx}")
            if crop:
                fr = fr[crop[1]:crop[3], crop[0]:crop[2]]
            dest = out_dir / f"{prefix}{n:02d}.png"
            cv2.imwrite(str(dest), fr)
            print(f"{name} f{idx} -> {dest.name}  ({fr.shape[1]}x{fr.shape[0]})")


if __name__ == "__main__":
    main()
