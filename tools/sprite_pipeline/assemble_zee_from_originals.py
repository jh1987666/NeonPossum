"""
Replace Zee's run cycle + add a real 2-frame animated jump, sourced from the
high-res original Gemini renders John already made (found in
'assets/sprites/Good Guys/Zee/Do not delete do not move originals/').
These are far higher quality than the prior ComfyUI cand/run2 batch and are
already consistent (same outfit, hair, no horns) — no new generation needed.

Originals are only ever opened for read (Image.open) — never moved/deleted.

Run with: D:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe assemble_zee_from_originals.py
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
GAME_ROOT = Path(r"D:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Zee")
ORIGINALS = GAME_ROOT / "Do not delete do not move originals"
SESSION = new_session("u2net")

RUN_SELECTED = [
    ("Gemini_Generated_Image_27ls1427ls1427ls.png", "run_01"),
    ("Gemini_Generated_Image_4ijtjv4ijtjv4ijt.png",  "run_02"),
    ("Gemini_Generated_Image_9of3w49of3w49of3.png",  "run_03"),
    # r3tlu5 was a turned 3/4 motion-blur shot, not pure back-view — its rembg
    # cutout grabbed her face-turned-over-shoulder + a stray smoke streak.
    # Mirror run_01 instead (clean back-view, free alternating-leg frame).
]
JUMP_SELECTED = [
    ("Gemini_Generated_Image_2jljca2jljca2jlj.png", "jump_01"),  # tucked, rising
    ("Gemini_Generated_Image_hq8a28hq8a28hq8a.png", "jump_02"),  # extended, falling
]

def uid():
    alpha = "abcdefghijklmnopqrstuvwxyz0123456789"
    n = secrets.randbits(64)
    s = ""
    while n:
        s = alpha[n % 36] + s
        n //= 36
    return "uid://" + s.ljust(12, "a")[:12]

IMPORT_TMPL = """[remap]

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
    rel = png_path.name
    src = f"{res_prefix}/{rel}"
    md5 = hashlib.md5(src.encode()).hexdigest()
    ctex = f"res://.godot/imported/{rel}-{md5}.ctex"
    Path(str(png_path) + ".import").write_text(
        IMPORT_TMPL.format(uid=uid(), ctex=ctex, src=src), encoding="utf-8")

def process_image(path: Path) -> Image.Image:
    print(f"  rembg {path.name}...", flush=True)
    img = Image.open(path).convert("RGBA")
    clean = remove(img, session=SESSION)
    arr = np.array(clean)
    # Kill faint whisper-fringe (translucent leftover background haze around
    # hair) before connected-components, so it doesn't get kept as part of
    # the largest blob.
    arr[:, :, 3] = np.where(arr[:, :, 3] < 30, 0, arr[:, :, 3])
    mask = arr[:, :, 3] > 40
    if mask.sum() == 0:
        return clean
    lbl, n = ndimage.label(mask)
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lbl), lbl, range(1, n + 1))
        keep = int(np.argmax(sizes)) + 1
        arr[:, :, 3] = np.where(lbl == keep, arr[:, :, 3], 0)
        mask = lbl == keep
    clean = Image.fromarray(arr, "RGBA")
    ys, xs = np.where(mask)
    x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())
    sub = clean.crop((x0, y0, x1 + 1, y1 + 1))
    target_h = int(CANVAS_H * SUBJECT_H_FRAC)
    scale = target_h / float(sub.height)
    sub = sub.resize((max(1, int(sub.width * scale)), target_h), Image.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    px = (CANVAS_W - sub.width) // 2
    py = CANVAS_H - sub.height - int(CANVAS_H * FOOT_MARGIN)
    canvas.alpha_composite(sub, (px, max(0, py)))
    return canvas

if __name__ == "__main__":
    res_prefix = "res://assets/sprites/Good Guys/Zee"

    run01_sprite = None
    for src_name, out_name in RUN_SELECTED:
        sprite = process_image(ORIGINALS / src_name)
        if out_name == "run_01":
            run01_sprite = sprite
        out_path = GAME_ROOT / f"{out_name}.png"
        sprite.save(out_path)
        write_import(out_path, res_prefix)
        print(f"  -> {out_name}.png", flush=True)

    # run_04 = mirrored run_01 (free alternating-leg frame, same render = zero
    # consistency risk, per CHARACTER_MAKING.md's mirroring trick).
    run04 = run01_sprite.transpose(Image.FLIP_LEFT_RIGHT)
    out_path = GAME_ROOT / "run_04.png"
    run04.save(out_path)
    write_import(out_path, res_prefix)
    print("  -> run_04.png (mirrored run_01)", flush=True)

    jump_imgs = []
    for src_name, out_name in JUMP_SELECTED:
        sprite = process_image(ORIGINALS / src_name)
        out_path = GAME_ROOT / f"{out_name}.png"
        sprite.save(out_path)
        write_import(out_path, res_prefix)
        jump_imgs.append(sprite)
        print(f"  -> {out_name}.png", flush=True)

    # Single-frame fallback (FALLBACK_SPRITES / older code paths) = jump_01
    jump_imgs[0].save(GAME_ROOT / "jump.png")
    write_import(GAME_ROOT / "jump.png", res_prefix)
    print("  -> jump.png (fallback, = jump_01)", flush=True)

    print("\nDone. slide.png / death_face.png / death_butt.png untouched as requested.")
    print("Open Godot to reimport, then wire player.gd for jump_01/jump_02 frames.")
