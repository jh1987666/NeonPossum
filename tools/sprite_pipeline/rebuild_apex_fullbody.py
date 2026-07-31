"""Rebuild Apex twin frames FULL BODY from the Gemini video, background fully
removed (2026-07-10, John: full bodies, no backgrounds, no sign).

Pipeline per frame: crop -> rembg -> erase sign zone (protected by the
near-sign-free idle frames) -> color-keyed floor cleanup in the leg band ->
connected-component filter (kills orphaned sign/floor scraps; bodies+wings
are one big component) -> alpha floor -> shared union trim.

Run with the ComfyUI venv python:
  python rebuild_apex_fullbody.py
"""
import cv2
import numpy as np
from PIL import Image
from pathlib import Path

GAME = Path(r"D:\J Hayes\AI\NeonPossum")
DIR = GAME / "assets/sprites/Enemies/Apex"
VID = str(DIR / "Video/gemini_generated_video_0647ef62.mp4")
CROP = (170, 0, 1150, 720)
SIGN_BAND = 290          # sign lives above this row
FLOOR_BAND = 480         # floor cleanup below this row
MIN_COMP = 8000          # keep components at least this big

FRAMES = {
    "jumbo_%02d": [0, 20, 40, 60, 40, 20],
    "jumbo_telegraph_%02d": [80, 95, 110, 130, 110, 95],
    "jumbo_strike_%02d": [145, 160, 175, 188, 175, 160],
    "jumbo_fire_%02d": [195, 210, 225, 238],
}


def grab(v, i):
    v.set(cv2.CAP_PROP_POS_FRAMES, i)
    ok, fr = v.read()
    fr = fr[CROP[1]:CROP[3], CROP[0]:CROP[2]]
    return cv2.cvtColor(fr, cv2.COLOR_BGR2RGB)


def main():
    from rembg import remove, new_session
    session = new_session("isnet-general-use")
    v = cv2.VideoCapture(VID)

    # rembg every unique frame once
    uniq = sorted({i for lst in FRAMES.values() for i in lst})
    cut = {}
    orig = {}
    for i in uniq:
        orig[i] = grab(v, i)
        cut[i] = np.array(remove(Image.fromarray(orig[i]), session=session))
        print("rembg frame", i)

    # sign zone: bright/saturated in the top band across the idle refs
    geos = []
    for i in (0, 20, 40, 60):
        fr = orig[i].astype(np.float32)
        geos.append((fr.mean(-1) > 50) | ((fr.max(-1) - fr.min(-1)) > 35))
    sign_geo = cv2.dilate(np.any(geos, 0).astype(np.uint8), np.ones((9, 9), np.uint8)).astype(bool)
    sign_geo[SIGN_BAND:, :] = False
    # protect twins using the nearly sign-free idle frames (NOT frame 0)
    prot = np.zeros_like(sign_geo)
    for i in (20, 40, 60):
        prot |= cut[i][..., 3] > 16
    prot = cv2.dilate(prot.astype(np.uint8), np.ones((7, 7), np.uint8)).astype(bool)
    sign_erase = sign_geo & ~prot

    # body zone: within ~60px of the idle silhouette. Legs shift little between
    # poses, so this protects beam-glow-tinted leg armor the color rules missed.
    body_zone = np.zeros(cut[uniq[0]][..., 3].shape, bool)
    for i in (20, 40, 60):
        body_zone |= cut[i][..., 3] > 16
    body_zone = cv2.dilate(body_zone.astype(np.uint8), np.ones((61, 61), np.uint8)).astype(bool)

    for i in uniq:
        a = cut[i][..., 3]
        a[sign_erase] = 0
        # floor cleanup in the leg band: outside the body zone only beams
        # survive; inside it, drop pixels that are clearly unlit gray floor.
        hsv = cv2.cvtColor(orig[i], cv2.COLOR_RGB2HSV)
        S, V = hsv[..., 1].astype(int), hsv[..., 2].astype(int)
        beam = (S > 85) & (V > 175)
        floorish = (V > 75) & (V < 175) & (S < 60)
        band = np.zeros(a.shape, bool)
        band[FLOOR_BAND:, :] = True
        erase = (band & ~body_zone & ~beam) | (band & body_zone & floorish & ~beam)
        a[erase] = 0
        # component filter: orphaned scraps die, bodies+wings survive
        n, lab, stats, _ = cv2.connectedComponentsWithStats((a > 32).astype(np.uint8))
        for c in range(1, n):
            if stats[c, cv2.CC_STAT_AREA] < MIN_COMP:
                a[lab == c] = 0
        # alpha floor: kill low-alpha background haze
        af = a.astype(np.float32)
        cut[i][..., 3] = np.clip((af - 40) * 255.0 / 215.0, 0, 255).astype(np.uint8)

    # shared union trim -> stable anchor across every clip
    x0 = y0 = 10 ** 9
    x1 = y1 = -1
    for i in uniq:
        ys, xs = np.where(cut[i][..., 3] > 32)
        x0, y0 = min(x0, xs.min()), min(y0, ys.min())
        x1, y1 = max(x1, xs.max()), max(y1, ys.max())
    for prefix, lst in FRAMES.items():
        for n_, i in enumerate(lst, start=1):
            out = DIR / (prefix % n_ + ".png")
            Image.fromarray(cut[i][y0:y1 + 1, x0:x1 + 1]).save(out)
    print(f"union trim ({x0},{y0})-({x1},{y1}) -> {x1-x0+1}x{y1-y0+1}, frames written")


if __name__ == "__main__":
    main()
