"""Stage per-character LoRA training datasets from the cutouts in each Good Guys folder.
A 'cutout' = PNG with a real alpha channel that has both opaque and transparent pixels.
Skips game-frame sprites, non-PNG refs, and anything flagged. Copies (never moves)."""
import os, shutil
import numpy as np
from PIL import Image

GG  = r"D:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys"
OUT = r"D:\J Hayes\AI\NeonPossum\tools\lora_datasets"
GAME_FRAMES = {"run_01","run_02","run_03","run_04","jump","slide","death_face","death_butt","ball"}

def is_cutout(path):
    try:
        im = Image.open(path)
        if im.mode not in ("RGBA", "LA", "P"):
            return False
        im = im.convert("RGBA")
        a = np.array(im)[:, :, 3]
        # real cutout: has transparent area AND solid subject
        return (a < 16).mean() > 0.05 and (a > 240).mean() > 0.05
    except Exception:
        return False

chars = [d for d in os.listdir(GG) if os.path.isdir(os.path.join(GG, d)) and not d.startswith("9 9 9")]
report = []
for c in sorted(chars):
    src = os.path.join(GG, c)
    dst = os.path.join(OUT, c)
    n = 0
    for f in os.listdir(src):
        if not f.lower().endswith(".png"):
            continue
        stem = os.path.splitext(f)[0]
        if stem in GAME_FRAMES:
            continue
        if "nudity" in f.lower() or "do not" in f.lower():
            continue
        p = os.path.join(src, f)
        if is_cutout(p):
            os.makedirs(dst, exist_ok=True)
            shutil.copy2(p, os.path.join(dst, f))
            n += 1
    report.append((c, n))

print("%-30s cutouts  status" % "CHARACTER")
for c, n in report:
    status = "OK" if n >= 15 else ("low" if n >= 8 else "NEED MORE")
    print("%-30s %4d     %s" % (c, n, status))
print("\nstaged to:", OUT)
