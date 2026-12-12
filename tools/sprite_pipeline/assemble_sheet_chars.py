"""
Assemble game sprites for ECHO and VIBE from their labeled sprite sheets.
Run with: F:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe assemble_sheet_chars.py
"""
import numpy as np
from PIL import Image
from rembg import remove, new_session
from scipy import ndimage
from pathlib import Path
import hashlib, secrets

CANVAS_W, CANVAS_H = 512, 768
SUBJECT_H_FRAC = 0.90
FOOT_MARGIN = 0.03
GAME_ROOT = Path(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys")

SESSION = new_session("u2net")

# ── helpers ──────────────────────────────────────────────────────────────────

def uid():
    alpha = "abcdefghijklmnopqrstuvwxyz0123456789"
    n = secrets.randbits(64)
    s = ""
    while n:
        s = alpha[n % 36] + s
        n //= 36
    return "uid://" + s.ljust(12, "a")[:12]

IMPORT_TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"
uid="{uid}"
path="{ctex}"
metadata={{
"vram_texture": false
}}

[deps]

source_file="{src}"
dest_files=["{ctex}"]

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""

def write_import(png_path: Path, res_prefix: str) -> None:
    import_path = Path(str(png_path) + ".import")
    if import_path.exists():
        return
    rel = png_path.name
    src = f"{res_prefix}/{rel}"
    md5 = hashlib.md5(src.encode()).hexdigest()
    ctex = f"res://.godot/imported/{rel}-{md5}.ctex"
    u = uid()
    import_path.write_text(
        IMPORT_TEMPLATE.format(uid=u, ctex=ctex, src=src), encoding="utf-8"
    )

def cutout(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    return remove(rgba, session=SESSION, alpha_matting=True,
                  alpha_matting_foreground_threshold=240,
                  alpha_matting_background_threshold=10,
                  alpha_matting_erode_size=10)

def keep_largest(rgba: Image.Image):
    arr = np.array(rgba)
    mask = arr[:, :, 3] > 40
    if mask.sum() == 0:
        return rgba, mask
    lbl, n = ndimage.label(mask)
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lbl), lbl, index=range(1, n + 1))
        keep = int(np.argmax(sizes)) + 1
        arr[:, :, 3] = np.where(lbl == keep, arr[:, :, 3], 0)
        mask = lbl == keep
    return Image.fromarray(arr, "RGBA"), mask

def place(rgba: Image.Image, mask) -> Image.Image:
    ys, xs = np.where(mask)
    if ys.size == 0:
        return rgba
    x0, y0 = int(xs.min()), int(ys.min())
    x1, y1 = int(xs.max()), int(ys.max())
    sub = rgba.crop((x0, y0, x1 + 1, y1 + 1))
    target_h = int(CANVAS_H * SUBJECT_H_FRAC)
    scale = target_h / float(sub.height)
    sub = sub.resize((max(1, int(sub.width * scale)), target_h), Image.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    px = (CANVAS_W - sub.width) // 2
    py = CANVAS_H - sub.height - int(CANVAS_H * FOOT_MARGIN)
    canvas.alpha_composite(sub, (px, max(0, py)))
    return canvas

def process_cell(cell: Image.Image, flip: bool = False) -> Image.Image:
    clean = cutout(cell)
    clean, mask = keep_largest(clean)
    sprite = place(clean, mask)
    if flip:
        sprite = sprite.transpose(Image.FLIP_LEFT_RIGHT)
    return sprite

def save_sprite(sprite: Image.Image, game_dir: Path, name: str,
                res_prefix: str) -> None:
    dst = game_dir / f"{name}.png"
    sprite.save(dst, "PNG")
    write_import(dst, res_prefix)
    print(f"  -> {name}.png")

def crop(img: Image.Image, x0, y0, x1, y1) -> Image.Image:
    return img.crop((x0, y0, x1, y1))


# ── ECHO ─────────────────────────────────────────────────────────────────────
# Sheet: 683x1024, transparent-checkered bg (baked as grey/white squares)
# Layout (estimated from visual inspection):
#   top header ~55px
#   JUNGLE ADVENTURE header ~30px
#   Row 1 (6 cells wide): y ≈ 85..260   → Jungle Run(x3), Slide, Jump, Hover
#   PILL BUG header ~30px: y ≈ 260..290
#   Row 2 (5 cells): y ≈ 290..440       → Attack Prep(x2), Ball(x2), Land
#   CYBERPUNK header ~30px: y ≈ 440..470
#   Row 3 (6 cells): y ≈ 470..640       → Cyber Run(x3), Slide, Jump, Hover
#   POWER-UPS header ~30px
#   Row 4 (5 cells): y ≈ 670..830       → Magnet,GemX,SizeUp,SizeDn,Shield
# Cell width: 683/6 ≈ 113px

def assemble_echo() -> None:
    print("\n=== ECHO ===")
    src1 = Path(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Echo\16fe4e6d-6896-4893-8c46-71fefe3b8136.jpg")
    img = Image.open(src1)
    W, H = img.size  # 683x1024
    cw = W // 6       # ~113px per cell

    out = GAME_ROOT / "Echo"
    out.mkdir(exist_ok=True)
    res_prefix = "res://assets/sprites/Good Guys/Echo"

    # Row 1 Jungle runs: cells at y=85..260
    # Empirically verified cell layout (pixel-preview calibrated):
    #   Cell 0 = BACK view run (purple pigtails, back to camera) ← use this
    #   Cell 1 = Front 3/4 view, Cell 2 = Side view
    run_y0, run_y1 = 85, 265
    run_back = crop(img, 0,    run_y0, cw,   run_y1)   # cell 0 = back view run
    run_alt  = crop(img, cw*2, run_y0, cw*3, run_y1)   # cell 2 = side view alt

    # Cells 3 (Jungle Slide = tree branch scene) and 4 (Jungle Jump = vine tangle)
    # have complex environment art that defeats rembg — skip them.
    # Death face: cell 1 = front 3/4 (face partially visible)
    face_cell  = crop(img, cw,   run_y0, cw*2, run_y1)

    # Process
    run1 = process_cell(run_back)
    run2 = process_cell(run_back, flip=True)
    run3 = process_cell(run_alt)
    run4 = process_cell(run_alt,  flip=True)
    face = process_cell(face_cell)

    # Slide: squash front-view to 60% height (same fallback as Pixel/Lumen)
    sq_h = int(CANVAS_H * 0.60)
    sq = face.resize((CANVAS_W, sq_h), Image.LANCZOS)
    slide = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    slide.alpha_composite(sq, (0, CANVAS_H - sq_h))

    save_sprite(run1,  out, "run_01",    res_prefix)
    save_sprite(run2,  out, "run_02",    res_prefix)
    save_sprite(run3,  out, "run_03",    res_prefix)
    save_sprite(run4,  out, "run_04",    res_prefix)
    save_sprite(run1,  out, "jump",      res_prefix)   # reuse back-view run
    save_sprite(slide, out, "slide",     res_prefix)
    save_sprite(face,  out, "death_face",res_prefix)
    save_sprite(run1,  out, "death_butt",res_prefix)


# ── VIBE ─────────────────────────────────────────────────────────────────────
# Sheet: 683x1024, sandy beach background
# "COMPLETE CHARACTER ACTION SPRITE SHEET - ALL VIEWS"
# Header + col labels: ~75px top
# 4 columns (Front/Back/Left/Right): each ~683/4 = 170px wide
# 8 rows: (1024-75)/8 ≈ 118px each
# Rows: Jump | Slide | Hover Bike | Power Up 1 | Power Up 2 (Speed Boost=RUN) |
#        Pill Bug Tuck | Pill Bug Full Ball | Roll Attack

def assemble_vibe() -> None:
    print("\n=== VIBE ===")
    src = Path(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Vibe\a64431d3-e101-482b-9f52-07aae39453ad.jpg")
    img = Image.open(src)

    # Pixel-mapped column x-bounds (empirically verified via brightness scan):
    #   Sandy beach gaps at x=132-233, 296-399, 468-570, 639-682
    #   Character zones: Front=80-233, Back=233-399, Left=399-570, Right=570-639
    BACK_X0,  BACK_X1  = 233, 399
    FRONT_X0, FRONT_X1 = 80,  233
    LEFT_X0,  LEFT_X1  = 399, 570

    # Pixel-mapped row y-bounds (empirically verified via 100px vertical scan):
    #   Jump back view:        y=45..150
    #   Slide (crouch) back:   y=155..290
    #   Speed Boost/run back:  y=685..815  (strong dynamic run, back to camera)
    #   Front view power-up:   y=490..620  (face visible, for death_face)
    def cell(x0, x1, y0, y1):
        return img.crop((x0, y0, x1, y1))

    out = GAME_ROOT / "Vibe"
    out.mkdir(exist_ok=True)
    res_prefix = "res://assets/sprites/Good Guys/Vibe"

    run_cell   = cell(BACK_X0, BACK_X1, 685, 815)   # speed boost back view run
    run_alt    = cell(LEFT_X0, LEFT_X1, 685, 815)   # left side run (variation)
    jump_cell  = cell(BACK_X0, BACK_X1,  45, 150)   # back view jump
    slide_cell = cell(BACK_X0, BACK_X1, 155, 290)   # back view slide/crouch
    face_cell  = cell(FRONT_X0, FRONT_X1, 490, 620) # front view (death_face)
    butt_cell  = cell(BACK_X0, BACK_X1,  45, 150)   # back view (death_butt)

    run1 = process_cell(run_cell)
    run2 = process_cell(run_cell, flip=True)
    run3 = process_cell(run_alt)
    run4 = process_cell(run_alt,  flip=True)

    save_sprite(run1, out, "run_01", res_prefix)
    save_sprite(run2, out, "run_02", res_prefix)
    save_sprite(run3, out, "run_03", res_prefix)
    save_sprite(run4, out, "run_04", res_prefix)
    save_sprite(process_cell(jump_cell),  out, "jump",       res_prefix)
    save_sprite(process_cell(slide_cell), out, "slide",      res_prefix)
    save_sprite(process_cell(face_cell),  out, "death_face", res_prefix)
    save_sprite(process_cell(butt_cell),  out, "death_butt", res_prefix)


if __name__ == "__main__":
    assemble_echo()
    assemble_vibe()
    print("\nDone — open Godot to reimport.")
