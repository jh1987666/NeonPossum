"""Replace only run_02.png with zee_run2_10 (foot kicked up, consistent style)."""
import numpy as np
from PIL import Image
from rembg import remove, new_session
from scipy import ndimage
from pathlib import Path
import hashlib, secrets

CANVAS_W, CANVAS_H = 512, 768
SESSION = new_session("u2net")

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

src = Path(r"D:\J Hayes\AI\outputs\comfy\images\zee_run2_10_00001_.png")
out = Path(r"D:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys\Zee\run_02.png")
res_prefix = "res://assets/sprites/Good Guys/Zee"

print(f"rembg {src.name}...", flush=True)
img = Image.open(src).convert("RGBA")
clean = remove(img, session=SESSION)
arr = np.array(clean)
mask = arr[:, :, 3] > 40
lbl, n = ndimage.label(mask)
if n > 1:
    sizes = ndimage.sum(np.ones_like(lbl), lbl, range(1, n + 1))
    keep = int(np.argmax(sizes)) + 1
    arr[:, :, 3] = np.where(lbl == keep, arr[:, :, 3], 0)
    mask = lbl == keep
clean = Image.fromarray(arr, "RGBA")
ys, xs = np.where(mask)
x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())
sub = clean.crop((x0, y0, x1+1, y1+1))
target_h = int(CANVAS_H * 0.90)
scale = target_h / float(sub.height)
sub = sub.resize((max(1, int(sub.width * scale)), target_h), Image.LANCZOS)
canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
px = (CANVAS_W - sub.width) // 2
py = CANVAS_H - sub.height - int(CANVAS_H * 0.03)
canvas.alpha_composite(sub, (px, max(0, py)))
canvas.save(out)

rel = out.name
src_res = f"{res_prefix}/{rel}"
md5 = hashlib.md5(src_res.encode()).hexdigest()
ctex = f"res://.godot/imported/{rel}-{md5}.ctex"
Path(str(out) + ".import").write_text(
    IMPORT_TMPL.format(uid=uid(), ctex=ctex, src=src_res), encoding="utf-8")

print(f"-> run_02.png saved")
