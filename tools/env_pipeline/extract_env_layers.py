"""Harvest environment layers from the Gemini look-dev videos.

See docs/STUDIO_LOOK_PLAYBOOK.md #4 (Source A). PIL only — system Python is fine.

Commands (run from anywhere; paths default to the Zee video frames):

  # Contact sheet of every frame (pick frames without burning tokens on each):
  python extract_env_layers.py --contact

  # Grid overlay of one frame (read THIS image to eyeball facade corners):
  python extract_env_layers.py --grid 40

  # Sky/horizon plate: centered crop above the horizon line, sized so the
  # horizon lands exactly at the plate bottom (1080x620, static in-game):
  python extract_env_layers.py --sky 40 --horizon 300

  # Facade unwarp: corners TL TR BR BL as x,y in frame pixels:
  python extract_env_layers.py --facade 40 190,40 330,95 330,470 190,560

Outputs land in assets/env/zone1/_candidates/ — John promotes winners by
renaming to sky.png / facade_XX.png one level up. 720p-source facades are
LAYOUT PROOFS; final facades come from ComfyUI (playbook Source B).
"""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw

GAME = Path(r"F:\J Hayes\AI\NeonPossum")
FRAMES = GAME / "assets" / "sprites" / "Good Guys" / "Zee" / \
    "Do not delete do not move originals" / "_extracted_frames" / \
    "gemini_generated_video_786161b4"
OUT = GAME / "assets" / "env" / "zone1" / "_candidates"

PLATE_W, PLATE_H = 1080, 620          # matches Perspective.HORIZON_Y
FACADE_W, FACADE_H = 560, 800         # playbook asset spec aspect


def frame_path(n: int) -> Path:
    return FRAMES / f"frame_{n:04d}.png"


def contact_sheet() -> None:
    frames = sorted(FRAMES.glob("frame_*.png"))
    cols, thumb = 8, 160
    rows = (len(frames) + cols - 1) // cols
    th = thumb * 9 // 16
    sheet = Image.new("RGB", (cols * thumb, rows * (th + 14)), (10, 10, 14))
    d = ImageDraw.Draw(sheet)
    for i, f in enumerate(frames):
        im = Image.open(f).convert("RGB").resize((thumb, th))
        x, y = (i % cols) * thumb, (i // cols) * (th + 14)
        sheet.paste(im, (x, y))
        d.text((x + 4, y + th), f.stem.split("_")[1], fill=(255, 220, 60))
    out = OUT / "contact_sheet.png"
    sheet.save(out)
    print(f"wrote {out} ({len(frames)} frames)")


def grid(n: int) -> None:
    im = Image.open(frame_path(n)).convert("RGB")
    d = ImageDraw.Draw(im)
    for x in range(0, im.width, 100):
        d.line([(x, 0), (x, im.height)], fill=(255, 80, 80), width=1)
        d.text((x + 2, 2), str(x), fill=(255, 220, 60))
    for y in range(0, im.height, 100):
        d.line([(0, y), (im.width, y)], fill=(255, 80, 80), width=1)
        d.text((2, y + 2), str(y), fill=(255, 220, 60))
    out = OUT / f"grid_{n:04d}.png"
    im.save(out)
    print(f"wrote {out}")


def sky(n: int, horizon: int) -> None:
    im = Image.open(frame_path(n)).convert("RGB")
    # Zoomed center crop: width chosen so horizon maps exactly to plate bottom.
    crop_w = int(round(horizon * PLATE_W / PLATE_H))
    x0 = max(0, (im.width - crop_w) // 2)
    plate = im.crop((x0, 0, x0 + crop_w, horizon)).resize(
        (PLATE_W, PLATE_H), Image.LANCZOS)
    out = OUT / f"sky_f{n:04d}.png"
    plate.save(out)
    print(f"wrote {out} (crop {crop_w}x{horizon} @x={x0})")


def facade(n: int, corners: list[tuple[float, float]]) -> None:
    im = Image.open(frame_path(n)).convert("RGB")
    tl, tr, br, bl = corners
    # PIL QUAD order: TL, BL, BR, TR (upper-left, lower-left, lower-right, upper-right)
    data = (*tl, *bl, *br, *tr)
    warped = im.transform((FACADE_W, FACADE_H), Image.QUAD, data, Image.BICUBIC)
    out = OUT / f"facade_f{n:04d}_{int(tl[0])}x{int(tl[1])}.png"
    warped.save(out)
    print(f"wrote {out}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--contact", action="store_true")
    ap.add_argument("--grid", type=int, metavar="FRAME")
    ap.add_argument("--sky", type=int, metavar="FRAME")
    ap.add_argument("--horizon", type=int, default=300)
    ap.add_argument("--facade", nargs=5, metavar=("FRAME", "TL", "TR", "BR", "BL"))
    args = ap.parse_args()

    OUT.mkdir(parents=True, exist_ok=True)
    if args.contact:
        contact_sheet()
    if args.grid is not None:
        grid(args.grid)
    if args.sky is not None:
        sky(args.sky, args.horizon)
    if args.facade:
        n = int(args.facade[0])
        pts = [tuple(map(float, p.split(","))) for p in args.facade[1:]]
        facade(n, pts)


if __name__ == "__main__":
    main()
