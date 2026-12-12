"""Slice a boss jumbotron sprite sheet into flipbook frames for boss.gd.

JOHN'S SHEET SPEC (what to ask Gemini for):
  - ONE boss per sheet, arranged in an even grid (e.g. 2 rows x 3 cols)
  - SAME camera, same character scale, same position in every cell
  - FRONT / bust view (it plays on the jumbotron broadcast screen)
  - plain white or plain solid background, no cell borders
  - suggested clips: idle 4-6 frames (breathing/menace), telegraph 2-3
    (wind-up), fire 2-3 (attack blast) — idle first, others optional

Run with the ComfyUI venv python (has rembg):
  "F:\\J Hayes\\AI\\ComfyUI\\venv\\Scripts\\python.exe" slice_boss_sheet.py ^
      <sheet.(png|jpg)> --boss "Sentinel Prime" --rows 2 --cols 3
      [--clip idle|telegraph|fire|strike]   (default idle)
      [--no-rembg]                          (sheet already has alpha)

Output: assets/sprites/Enemies/<boss>/jumbo_01.png..  (idle)
        or jumbo_<clip>_01.png..           (other clips)
boss.gd scans numbered frames from 01 and stops at the first gap.

Cells are cut on a FIXED grid and then trimmed by the UNION bbox of all
cells (every frame cropped identically) — per-cell recrops make the anchor
jitter frame to frame; the fixed grid is the same trick as the cart pusher.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image

GAME = Path(r"F:\J Hayes\AI\NeonPossum")
ALPHA_T = 32


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("--boss", required=True, help='folder name under Enemies/, e.g. "Sentinel Prime"')
    ap.add_argument("--rows", type=int, required=True)
    ap.add_argument("--cols", type=int, required=True)
    ap.add_argument("--clip", default="idle", choices=["idle", "telegraph", "fire", "strike"])
    ap.add_argument("--no-rembg", action="store_true")
    args = ap.parse_args()

    out_dir = GAME / "assets" / "sprites" / "Enemies" / args.boss
    if not out_dir.is_dir():
        raise SystemExit(f"boss folder not found: {out_dir}")

    im = Image.open(args.sheet).convert("RGBA")
    if not args.no_rembg:
        from rembg import remove, new_session
        # birefnet-general does NOT load in this venv (onnxruntime error) —
        # isnet-general-use is the working model. See CLAUDE.md.
        im = remove(im, session=new_session("isnet-general-use"))

    cw = im.width // args.cols
    ch = im.height // args.rows
    cells = []
    for r in range(args.rows):
        for c in range(args.cols):
            cells.append(im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)))

    # Union bbox across all cells -> identical trim, stable anchor.
    x0, y0, x1, y1 = cw, ch, 0, 0
    kept = []
    for cell in cells:
        a = np.asarray(cell)[:, :, 3]
        rows = np.nonzero(a.max(axis=1) > ALPHA_T)[0]
        cols = np.nonzero(a.max(axis=0) > ALPHA_T)[0]
        if rows.size < 4 or cols.size < 4:
            continue  # empty grid slot (sheet not full) — skip
        kept.append(cell)
        x0, y0 = min(x0, cols[0]), min(y0, rows[0])
        x1, y1 = max(x1, cols[-1] + 1), max(y1, rows[-1] + 1)
    if not kept:
        raise SystemExit("no non-empty cells found — wrong rows/cols? bad rembg?")

    prefix = "jumbo_" if args.clip == "idle" else f"jumbo_{args.clip}_"
    for i, cell in enumerate(kept, 1):
        cell.crop((x0, y0, x1, y1)).save(out_dir / f"{prefix}{i:02d}.png")
    print(f"{len(kept)} frames -> {out_dir}\\{prefix}01..{len(kept):02d}.png "
          f"({x1 - x0}x{y1 - y0} each)")
    print("Reimport before capture: Godot --headless --editor --quit")


if __name__ == "__main__":
    main()
