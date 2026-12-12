"""
Replace Zee's run/jump sprites with the AI-generated candidates.
Selected: cand_03 (stride), cand_04 (foot-kick), cand_05 (airborne), cand_07 (alt stride)
Run with: F:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe assemble_zee_ai.py
"""
import sys
sys.path.insert(0, str(__import__("pathlib").Path(__file__).parent))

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
COMFY_OUT = Path(r"F:\J Hayes\AI\outputs\comfy\images")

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
    # alpha_matting=False — solid backgrounds, cleaner result without matting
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

def squash_slide(face_sprite: Image.Image) -> Image.Image:
    sq_h = int(CANVAS_H * 0.60)
    sq = face_sprite.resize((CANVAS_W, sq_h), Image.LANCZOS)
    slide = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    slide.alpha_composite(sq, (0, CANVAS_H - sq_h))
    return slide

def process_image(path: Path, flip: bool = False) -> Image.Image:
    print(f"  Processing {path.name}...", flush=True)
    img = Image.open(path)
    clean = cutout(img)
    clean, mask = keep_largest(clean)
    sprite = place(clean, mask)
    if flip:
        sprite = sprite.transpose(Image.FLIP_LEFT_RIGHT)
    return sprite

def save_sprite(sprite: Image.Image, game_dir: Path, name: str, res_prefix: str) -> None:
    png = game_dir / f"{name}.png"
    sprite.save(png)
    write_import(png, res_prefix)
    print(f"  -> saved {png.name}", flush=True)

def main():
    out = GAME_ROOT / "Zee"
    res_prefix = "res://assets/sprites/Good Guys/Zee"

    # run_01: stride right leg forward (cand_03)
    run1 = process_image(COMFY_OUT / "zee_cand_03_00001_.png")
    # run_02: foot kicked up behind, flipped (cand_04)
    run2 = process_image(COMFY_OUT / "zee_cand_04_00001_.png", flip=True)
    # run_03: alt stride (cand_07)
    run3 = process_image(COMFY_OUT / "zee_cand_07_00001_.png")
    # run_04: airborne/float flipped (cand_05)
    run4 = process_image(COMFY_OUT / "zee_cand_05_00001_.png", flip=True)

    save_sprite(run1, out, "run_01", res_prefix)
    save_sprite(run2, out, "run_02", res_prefix)
    save_sprite(run3, out, "run_03", res_prefix)
    save_sprite(run4, out, "run_04", res_prefix)

    # jump: airborne frame unflipped (cand_05)
    jump = process_image(COMFY_OUT / "zee_cand_05_00001_.png")
    save_sprite(jump, out, "jump", res_prefix)

    # slide: squash run_01 down 60%
    save_sprite(squash_slide(run1), out, "slide", res_prefix)

    print("\nAll Zee sprites replaced. Open Godot to reimport.")

if __name__ == "__main__":
    main()
