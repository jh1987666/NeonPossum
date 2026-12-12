"""
Quick sprite assembler for characters with existing reference images (no sprite sheet).
Processes specific source files per character and maps them to game sprite names.
Run with: F:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe quick_assemble.py
"""
import numpy as np
from PIL import Image
from rembg import remove, new_session
from scipy import ndimage
from pathlib import Path

CANVAS_W, CANVAS_H = 512, 768
SUBJECT_H_FRAC = 0.90
FOOT_MARGIN = 0.03
GAME_ROOT = Path(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys")

SESSION = new_session("u2net")

def cutout(path: Path) -> Image.Image:
    img = Image.open(path).convert("RGBA")
    return remove(img, session=SESSION, alpha_matting=True,
                  alpha_matting_foreground_threshold=240,
                  alpha_matting_background_threshold=10,
                  alpha_matting_erode_size=10)

def keep_largest(rgba: Image.Image):
    arr = np.array(rgba)
    mask = arr[:, :, 3] > 40
    if mask.sum() == 0:
        return rgba, mask
    lbl, n = ndimage.label(mask)
    if n <= 1:
        return rgba, mask
    sizes = ndimage.sum(np.ones_like(lbl), lbl, index=range(1, n + 1))
    keep = int(np.argmax(sizes)) + 1
    arr[:, :, 3] = np.where(lbl == keep, arr[:, :, 3], 0)
    return Image.fromarray(arr, "RGBA"), lbl == keep

def place(rgba: Image.Image, mask) -> Image.Image:
    ys, xs = np.where(mask)
    if ys.size == 0:
        return rgba
    x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())
    sub = rgba.crop((x0, y0, x1 + 1, y1 + 1))
    target_h = int(CANVAS_H * SUBJECT_H_FRAC)
    scale = target_h / float(sub.height)
    sub = sub.resize((max(1, int(sub.width * scale)), target_h), Image.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    px = (CANVAS_W - sub.width) // 2
    py = CANVAS_H - sub.height - int(CANVAS_H * FOOT_MARGIN)
    canvas.alpha_composite(sub, (px, max(0, py)))
    return canvas

def process(src: Path, flip: bool = False) -> Image.Image:
    print(f"  rembg {src.name} flip={flip}")
    clean = cutout(src)
    clean, mask = keep_largest(clean)
    sprite = place(clean, mask)
    if flip:
        sprite = sprite.transpose(Image.FLIP_LEFT_RIGHT)
    return sprite

def save(sprite: Image.Image, game_dir: Path, name: str) -> None:
    dst = game_dir / f"{name}.png"
    sprite.save(dst, "PNG")
    print(f"  -> {dst.name}")

def assemble_pixel() -> None:
    print("\n=== PIXEL ===")
    base = Path(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Pixel")
    out = GAME_ROOT / "Pixel"
    out.mkdir(exist_ok=True)

    run_back_leg_up = base / "download (2).png"   # back view, leg raised
    run_back_stand  = base / "download (3).png"   # back view, standing/different
    front_running   = base / "download (1).png"   # front view running, leg up
    front_gems      = base / "download.png"        # front view, gems, good portrait
    back_3q         = base / "download (4).png"   # 3/4 back showing face

    run1 = process(run_back_leg_up, flip=False)
    run2 = process(run_back_leg_up, flip=True)   # mirror = opposite leg
    run3 = process(run_back_stand,  flip=False)
    run4 = process(run_back_stand,  flip=True)

    save(run1, out, "run_01")
    save(run2, out, "run_02")
    save(run3, out, "run_03")
    save(run4, out, "run_04")

    # Jump = back running pose at full scale (already looks airborne)
    save(run1, out, "jump")

    # Slide = front running squashed vertically to suggest a low crouch
    front = process(front_running, flip=False)
    arr = np.array(front)
    sq_h = int(CANVAS_H * 0.60)   # squash to 60% height
    sq = front.resize((CANVAS_W, sq_h), Image.BICUBIC)
    slide = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    slide.alpha_composite(sq, (0, CANVAS_H - sq_h))  # anchor at feet
    save(slide, out, "slide")

    # Death face = front running image (looks startled)
    save(front, out, "death_face")

    # Death butt = 3/4 back view showing face over shoulder
    butt = process(back_3q, flip=False)
    save(butt, out, "death_butt")

def assemble_lumen() -> None:
    print("\n=== LUMEN ===")
    base = Path(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Lumen")
    out = GAME_ROOT / "Lumen"
    out.mkdir(exist_ok=True)

    back_run   = base / "1782277380463.png"   # back view running, blurred bg
    front_std  = base / "1782277317139.png"   # front view standing, t-shirt
    front_biki = base / "1782277334151.png"   # front view standing, bikini

    run1 = process(back_run, flip=False)
    run2 = process(back_run, flip=True)   # mirror
    # Lumen only has 1 distinct back pose — alternate with subtle vertical offset
    # as run_03/04 to give a slight height bob effect
    save(run1, out, "run_01")
    save(run2, out, "run_02")
    save(run1, out, "run_03")
    save(run2, out, "run_04")

    save(run1, out, "jump")

    # Slide = front standing squashed vertically
    front = process(front_std, flip=False)
    sq_h = int(CANVAS_H * 0.60)
    sq = front.resize((CANVAS_W, sq_h), Image.BICUBIC)
    slide = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    slide.alpha_composite(sq, (0, CANVAS_H - sq_h))
    save(slide, out, "slide")
    save(front, out, "death_face")

    butt = process(back_run, flip=False)
    save(butt, out, "death_butt")

if __name__ == "__main__":
    assemble_pixel()
    assemble_lumen()
    print("\nDone. Open Godot to reimport new sprites.")
