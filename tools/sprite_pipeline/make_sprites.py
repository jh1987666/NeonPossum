"""Auto-assemble game sprites from generated variants.
For each character+pose: rembg every seed variant, score for a clean full-body
single subject, pick the best, trim+pad, save transparent PNG into the game folder.
Run with the ComfyUI venv python (has rembg/PIL/numpy/onnxruntime)."""
import os, sys, glob
import numpy as np
from PIL import Image
from rembg import remove, new_session
from scipy import ndimage

CANVAS_W, CANVAS_H = 512, 768
SUBJECT_H_FRAC = 0.90   # subject height as fraction of canvas (consistent size)
FOOT_MARGIN    = 0.03   # gap below feet

OUT_ROOT  = r"D:\J Hayes\AI\outputs\comfy\images"
GAME_ROOT = r"D:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys"
REVIEW    = r"D:\J Hayes\AI\outputs\comfy\sprite_review"  # picked-but-pre-rembg copies for sanity

# output folder (UPPER) -> game folder (Title)
NAME_MAP = {
    "ZEE":"Zee","LUMEN":"Lumen","ZOE":"Zoe","VIBE":"Vibe","ECHO":"Echo","PIXEL":"Pixel",
    "JINX":"Jinx","SABLE":"Sable","CIRA":"Cira","NOVA":"Nova","RIX":"Rix","KANE":"Kane",
}
POSES = ["run_01","run_02","run_03","run_04","jump","slide","death_face","death_butt"]

SESSION = new_session("u2net")

def cutout(path):
    img = Image.open(path).convert("RGBA")
    out = remove(img, session=SESSION, alpha_matting=True,
                 alpha_matting_foreground_threshold=240,
                 alpha_matting_background_threshold=10,
                 alpha_matting_erode_size=10)
    return out

def keep_largest_component(rgba):
    """Zero out alpha for everything except the largest connected blob —
    removes detached stray objects/creatures rembg left behind."""
    arr = np.array(rgba)
    mask = arr[:, :, 3] > 40
    if mask.sum() == 0:
        return rgba, mask
    lbl, n = ndimage.label(mask)
    if n <= 1:
        return rgba, mask
    sizes = ndimage.sum(np.ones_like(lbl), lbl, index=range(1, n + 1))
    keep = (np.argmax(sizes) + 1)
    clean = (lbl == keep)
    # also drop tiny specks attached via thin bridges: erode/dilate-free, keep main blob
    arr[:, :, 3] = np.where(clean, arr[:, :, 3], 0)
    return Image.fromarray(arr, "RGBA"), clean

def score(rgba, mask):
    H, W = mask.shape
    if mask.sum() < 500:
        return -1, None
    ys, xs = np.where(mask)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    bh, bw = (y1 - y0 + 1), (x1 - x0 + 1)
    solidity = mask.sum() / float(bh * bw)
    vext = bh / float(H)
    top_margin = y0 / float(H)
    bot_margin = (H - 1 - y1) / float(H)
    s = solidity * min(vext, 0.9)
    if top_margin < 0.01: s *= 0.4
    if bot_margin < 0.005: s *= 0.7
    if bw / float(W) > 0.95: s *= 0.5
    return s, (x0, y0, x1, y1)

def place_on_canvas(rgba, bbox):
    """Crop to subject, scale to a consistent height, center horizontally,
    anchor feet near the bottom of a fixed canvas → stable animation."""
    x0, y0, x1, y1 = bbox
    sub = rgba.crop((x0, y0, x1 + 1, y1 + 1))
    target_h = int(CANVAS_H * SUBJECT_H_FRAC)
    scale = target_h / float(sub.height)
    new_w = max(1, int(sub.width * scale))
    sub = sub.resize((new_w, target_h), Image.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    px = (CANVAS_W - sub.width) // 2
    py = CANVAS_H - sub.height - int(CANVAS_H * FOOT_MARGIN)
    canvas.alpha_composite(sub, (px, max(0, py)))
    return canvas

def process_char(out_name, only_poses=None):
    src = os.path.join(OUT_ROOT, out_name)
    if not os.path.isdir(src):
        print("skip (no output):", out_name); return
    game_dir = os.path.join(GAME_ROOT, NAME_MAP[out_name])
    os.makedirs(game_dir, exist_ok=True)
    os.makedirs(os.path.join(REVIEW, out_name), exist_ok=True)
    for pose in (only_poses or POSES):
        variants = sorted(glob.glob(os.path.join(src, "%s_*.png" % pose)))
        if not variants:
            print("  no variants for %s/%s" % (out_name, pose)); continue
        best = (-1, None, None, None)  # score, clean_rgba, bbox, path
        for v in variants:
            try:
                rgba = cutout(v)
                clean, mask = keep_largest_component(rgba)
            except Exception as e:
                print("  rembg fail", v, e); continue
            sc, bbox = score(clean, mask)
            if sc > best[0]:
                best = (sc, clean, bbox, v)
        if best[1] is None:
            print("  no usable %s/%s" % (out_name, pose)); continue
        sprite = place_on_canvas(best[1], best[2])
        dst = os.path.join(game_dir, "%s.png" % pose)
        sprite.save(dst)
        # also save the chosen pre-rembg source for review
        Image.open(best[3]).convert("RGBA").save(
            os.path.join(REVIEW, out_name, "%s_PICK.png" % pose))
        print("  %-12s <- %-22s score=%.3f" % (pose+".png", os.path.basename(best[3]), best[0]))

if __name__ == "__main__":
    chars = sys.argv[1:] if len(sys.argv) > 1 else list(NAME_MAP.keys())
    for c in chars:
        print("== %s ==" % c)
        process_char(c.upper())
    print("DONE")
