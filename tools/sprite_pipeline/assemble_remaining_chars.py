"""
Assemble game sprites for Kane, Zoe, Sable, and Rix.
All sheets are 683x1024. Row bounds are pixel-mapped via brightness scan.
Run with: F:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe assemble_remaining_chars.py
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

# ── helpers (same as other assemblers) ───────────────────────────────────────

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

def cutout(img: Image.Image, alpha_matting: bool = True) -> Image.Image:
    rgba = img.convert("RGBA")
    if alpha_matting:
        return remove(rgba, session=SESSION, alpha_matting=True,
                      alpha_matting_foreground_threshold=240,
                      alpha_matting_background_threshold=10,
                      alpha_matting_erode_size=10)
    return remove(rgba, session=SESSION)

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

def process_cell(cell: Image.Image, flip: bool = False,
                 alpha_matting: bool = True) -> Image.Image:
    clean = cutout(cell, alpha_matting=alpha_matting)
    clean, mask = keep_largest(clean)
    sprite = place(clean, mask)
    if flip:
        sprite = sprite.transpose(Image.FLIP_LEFT_RIGHT)
    return sprite

def squash_slide(face_sprite: Image.Image) -> Image.Image:
    sq_h = int(CANVAS_H * 0.60)
    sq = face_sprite.resize((CANVAS_W, sq_h), Image.LANCZOS)
    slide = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    slide.alpha_composite(sq, (0, CANVAS_H - sq_h))
    return slide

def save_sprite(sprite: Image.Image, game_dir: Path, name: str,
                res_prefix: str) -> None:
    dst = game_dir / f"{name}.png"
    sprite.save(dst, "PNG")
    write_import(dst, res_prefix)
    print(f"  -> {name}.png")

def crop(img, x0, y0, x1, y1):
    return img.crop((x0, y0, x1, y1))


# ── KANE ─────────────────────────────────────────────────────────────────────
# Sheet: f19efed3-2ba2-42c9-9f32-42826021fed4.jpg
# Layout (pixel-mapped):
#   Reference poses: y=24..199 (3 character views, grey bg)
#   RUN (Back View) label: y=199..251
#   Back run cells: y=251..318, 8 cols at cw=85px
#   RUN (Side View) label+cells: y=318..439
#   RUN (Front View) label+cells: y=439..559
#   JUMP (Back View) label+cells: y=559..667
#   SLIDE (Back View) label+cells: y=667..766

def assemble_kane() -> None:
    print("\n=== KANE ===")
    img = Image.open(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Kane\f19efed3-2ba2-42c9-9f32-42826021fed4.jpg")
    out = GAME_ROOT / "Kane"
    out.mkdir(exist_ok=True)
    res_prefix = "res://assets/sprites/Good Guys/Kane"

    cw = 683 // 8  # 85px per run cell

    # Back run row: y=251..318
    # Kane's hair is wide — extend each cell 12px beyond cw to avoid clipping
    back_run_A = crop(img, 0,          251, cw + 12, 318)  # cell 0 slightly wider
    back_run_B = crop(img, cw*2 - 6,   251, cw*3 + 6, 318)  # cell 2 centered

    # Front run: y=468..559 (RUN Front View section)
    front_cell = crop(img, 0, 468, cw*2, 559)

    # Jump (Back View): y=576..667
    jump_back = crop(img, 0, 576, cw*3, 667)

    # Slide (Back View): y=697..766
    slide_back = crop(img, 0, 697, cw*3, 766)

    run1 = process_cell(back_run_A)
    run2 = process_cell(back_run_A, flip=True)
    run3 = process_cell(back_run_B)
    run4 = process_cell(back_run_B, flip=True)
    face = process_cell(front_cell)

    save_sprite(run1,                  out, "run_01",     res_prefix)
    save_sprite(run2,                  out, "run_02",     res_prefix)
    save_sprite(run3,                  out, "run_03",     res_prefix)
    save_sprite(run4,                  out, "run_04",     res_prefix)
    save_sprite(process_cell(jump_back),  out, "jump",    res_prefix)
    save_sprite(process_cell(slide_back), out, "slide",   res_prefix)
    save_sprite(face,                  out, "death_face", res_prefix)
    save_sprite(run1,                  out, "death_butt", res_prefix)


# ── ZOE ──────────────────────────────────────────────────────────────────────
# Sheet: e3e0da31-043e-48d7-bd26-81d8d7233cab.jpg
# Dark background, row labels on left side
# Layout (pixel-mapped):
#   RUN (REAR VIEW): y=30..177, label x=0..100, 5 cells at x=100+i*116
#   JUMP (REAR VIEW): y=248..383, same x layout
#   STUMBLE (REAR VIEW): y=429..512 (use as slide fallback)
#   RUN (LEFT PROFILE): y=512..621, same layout — face partially visible (death_face)
# No front/slide → squash technique for slide

def assemble_zoe() -> None:
    print("\n=== ZOE ===")
    img = Image.open(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Zoe\e3e0da31-043e-48d7-bd26-81d8d7233cab.jpg")
    out = GAME_ROOT / "Zoe"
    out.mkdir(exist_ok=True)
    res_prefix = "res://assets/sprites/Good Guys/Zoe"

    LBL = 100
    zcw = (683 - LBL) // 5  # ~116px per cell

    def zcell(col, y0, y1):
        x0 = LBL + col * zcw
        return img.crop((x0, y0, x0 + zcw, y1))

    # Back run cells
    run_A = zcell(0, 30, 177)   # cell 0 = one stride
    run_B = zcell(2, 30, 177)   # cell 2 = different stride

    # Jump rear view
    jump_back = zcell(0, 248, 383)

    # Left profile run (partially shows face) → death_face
    left_profile = zcell(0, 512, 621)

    run1 = process_cell(run_A)
    run2 = process_cell(run_A, flip=True)
    run3 = process_cell(run_B)
    run4 = process_cell(run_B, flip=True)
    face = process_cell(left_profile)

    save_sprite(run1,                out, "run_01",     res_prefix)
    save_sprite(run2,                out, "run_02",     res_prefix)
    save_sprite(run3,                out, "run_03",     res_prefix)
    save_sprite(run4,                out, "run_04",     res_prefix)
    save_sprite(process_cell(jump_back), out, "jump",   res_prefix)
    save_sprite(squash_slide(face),  out, "slide",      res_prefix)
    save_sprite(face,                out, "death_face", res_prefix)
    save_sprite(run1,                out, "death_butt", res_prefix)


# ── SABLE + RIX (same sheet template) ────────────────────────────────────────
# Sheet format: "BEACH ADVENTURE GOBLIN 3-Lane Runner"
# Both 683x1024, beige/sandy background
# Layout (pixel-mapped from Sable brightness scan):
#   Title: y=0..42
#   Back run label: y=42..58
#   Back run cells: y=58..190, 8 cols at cw=85px
#   Front run: y=190..333
#   Side run: y=333..480
#   Jump label: y=480..526
#   Jump cells: y=526..583, 4 cols at cw=170px (cell 0=back)
#   Slide label+sandy bg: y=583..625
#   Slide cells: y=625..700, 3 cols at cw=227px (cell 0=back)
#   Hover bike: y=700..803

def assemble_sable_rix(name: str, src_path: str,
                        use_alpha_matting: bool = True,
                        run_y0: int = 35, run_y1: int = 200) -> None:
    print(f"\n=== {name.upper()} ===")
    img = Image.open(src_path)
    out = GAME_ROOT / name
    out.mkdir(exist_ok=True)
    res_prefix = f"res://assets/sprites/Good Guys/{name}"

    cw_run  = 683 // 8   # 85px — 8-cell run rows
    cw_jump = 683 // 4   # 170px — 4-cell jump row
    cw_slide = 683 // 3  # 227px — 3-cell slide row

    # Back run: configurable y range (Rix needs y=90..188 to exclude label area)
    back_A = crop(img, 0,        run_y0, cw_run,    run_y1)
    back_B = crop(img, cw_run*2, run_y0, cw_run*3,  run_y1)

    # Front run: y=232..333 (after label at 190..232), cell 0
    front_cell = crop(img, 0, 232, cw_run*2, 333)

    # Jump: y=500..600 (verified: heads at y=480, full bodies at y=540..600)
    jump_back = crop(img, 0, 500, cw_jump, 600)

    am = use_alpha_matting
    run1 = process_cell(back_A,    alpha_matting=am)
    run2 = process_cell(back_A,    flip=True, alpha_matting=am)
    run3 = process_cell(back_B,    alpha_matting=am)
    run4 = process_cell(back_B,    flip=True, alpha_matting=am)
    face = process_cell(front_cell, alpha_matting=am)

    save_sprite(run1,                            out, "run_01",     res_prefix)
    save_sprite(run2,                            out, "run_02",     res_prefix)
    save_sprite(run3,                            out, "run_03",     res_prefix)
    save_sprite(run4,                            out, "run_04",     res_prefix)
    save_sprite(process_cell(jump_back, alpha_matting=am), out, "jump", res_prefix)
    save_sprite(squash_slide(run1),              out, "slide",      res_prefix)
    save_sprite(face,                            out, "death_face", res_prefix)
    save_sprite(run1,                            out, "death_butt", res_prefix)


# ── JINX ─────────────────────────────────────────────────────────────────────
# Sheet: 51f93b39-c6e9-48a9-8bec-9f3b56f71565.jpg
# Layout: 683x1024, black background
#   Row 1: Beach Idle  (5 cells, cw=136px): y=0..280   — cell 0=front, cell 4=back
#   Row 2: Beach Run   (4 cells, cw=170px): y=280..480 — cell 3=back (x=560..683)
#   Row 3: Casual Idle (5 cells, cw=136px): y=480..720
#   Row 4: Casual Run  (4 cells, cw=170px): y=720..1024 — cell 3=back (x=560..683)
# Black BG: alpha_matting=False (no sandy confusion; matting not needed)

def assemble_jinx() -> None:
    print("\n=== JINX ===")
    img = Image.open(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Jinx\51f93b39-c6e9-48a9-8bec-9f3b56f71565.jpg")
    out = GAME_ROOT / "Jinx"
    out.mkdir(exist_ok=True)
    res_prefix = "res://assets/sprites/Good Guys/Jinx"

    beach_run  = crop(img, 555,  280, 683,  480)   # beach outfit,  back view run
    casual_run = crop(img, 555,  720, 683, 1024)   # casual hoodie, back view run
    front_cell = crop(img,   0,    0, 136,  280)   # beach idle cell 0, front view

    run1 = process_cell(beach_run,  alpha_matting=False)
    run2 = process_cell(beach_run,  flip=True, alpha_matting=False)
    run3 = process_cell(casual_run, alpha_matting=False)
    run4 = process_cell(casual_run, flip=True, alpha_matting=False)
    face = process_cell(front_cell, alpha_matting=False)

    save_sprite(run1,               out, "run_01",     res_prefix)
    save_sprite(run2,               out, "run_02",     res_prefix)
    save_sprite(run3,               out, "run_03",     res_prefix)
    save_sprite(run4,               out, "run_04",     res_prefix)
    save_sprite(run1,               out, "jump",       res_prefix)
    save_sprite(squash_slide(run1), out, "slide",      res_prefix)
    save_sprite(face,               out, "death_face", res_prefix)
    save_sprite(run1,               out, "death_butt", res_prefix)


# ── CIRA ─────────────────────────────────────────────────────────────────────
# Sheet: 3afb618c-0d37-4b19-9891-9be0cc1fcd7c.jpg
# Layout: 683x1024, split left (beach)/right (city) panels at x=341
#   Lane grid row 1: y=30..165 — 3 chars/panel, each 113px wide, BACK VIEW
#     Left panel beach:  center col x=113..226
#     Right panel city:  center col x=454..567
#   Front view section:  y=285..490 (left panel, 2×2 grid of front-facing chars)
#   Action: Jump:        y=510..640 (5 side-profile frames, each ~68px wide)
# Sandy + city BG: alpha_matting=False (colorful hair / muted backgrounds)

def assemble_cira() -> None:
    print("\n=== CIRA ===")
    img = Image.open(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Cira\3afb618c-0d37-4b19-9891-9be0cc1fcd7c.jpg")
    out = GAME_ROOT / "Cira"
    out.mkdir(exist_ok=True)
    res_prefix = "res://assets/sprites/Good Guys/Cira"

    # Beach lane grid has true back-view; city panel is front-facing — use beach for all runs
    beach_back_A = crop(img, 113,  30, 226, 165)   # center col, back view
    beach_back_B = crop(img, 226,  30, 341, 165)   # right col (left-lane position), back view
    jump_frame   = crop(img, 130, 510, 200, 640)   # jump action frame 2 (mid-air)
    front_cell   = crop(img,   5, 295, 175, 460)   # front art view, top-left char

    run1 = process_cell(beach_back_A, alpha_matting=False)
    run2 = process_cell(beach_back_A, flip=True, alpha_matting=False)
    run3 = process_cell(beach_back_B, alpha_matting=False)
    run4 = process_cell(beach_back_B, flip=True, alpha_matting=False)
    face = process_cell(front_cell,  alpha_matting=False)

    save_sprite(run1,               out, "run_01",     res_prefix)
    save_sprite(run2,               out, "run_02",     res_prefix)
    save_sprite(run3,               out, "run_03",     res_prefix)
    save_sprite(run4,               out, "run_04",     res_prefix)
    save_sprite(process_cell(jump_frame, alpha_matting=False), out, "jump", res_prefix)
    save_sprite(squash_slide(run1), out, "slide",      res_prefix)
    save_sprite(face,               out, "death_face", res_prefix)
    save_sprite(run1,               out, "death_butt", res_prefix)


if __name__ == "__main__":
    assemble_kane()
    assemble_zoe()
    assemble_sable_rix("Sable",
        r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Sable\36ef8339-cd40-4bcd-9eb8-344860f34925.jpg",
        use_alpha_matting=True)
    assemble_sable_rix("Rix",
        r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Rix\7c2a9819-e6e2-497b-971b-643858242c13.jpg",
        use_alpha_matting=False,   # multicolored hair confuses alpha matting
        run_y0=90, run_y1=188)     # skip label row; sprite cells start at y=90
    assemble_jinx()
    assemble_cira()
    print("\nDone — open Godot to reimport.")
