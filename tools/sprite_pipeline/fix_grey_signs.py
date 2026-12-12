"""Fix the two grey-box signs John flagged (2026-09-04): box_pawn + brand_np_gem.

History in this file's git:
  v1 naive luma-key     — destroyed the sign (face shares the wall's luma).
  v2 border-grey key    — perfect for box_pawn; np_gem kept fog blobs.
  v3 +distance fade     — pawn perfect, np_gem fog survived (it's saturated).
  v4 +fog chroma key    — pawn kanji got holes (interior greys are legit);
                          np_gem lost its possum (semi-transparent = fog-keyed).

v5 = PER-SIGN recipes (they're different art, one key can't serve both):
  box_pawn:     border-connected grey key ONLY (v3). Kanji interior greys are
                enclosed in gold (never border-connected) so they survive.
  brand_np_gem: keep pixels that are SATURATED (the neon + its colored glow)
                or DARK (silhouette); key everything else (the grey wall and
                the grey fog). The semi-transparent possum reads as fog under
                this key — accepted loss, the text carries the sign.

Originals are in signs/_backup_pre_signfix_2026-09-04/ — overwritten in place.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

D = Path(r"F:\J Hayes\AI\NeonPossum\assets\env\signs")


def fix_box_pawn():
    p = D / "sign_box_pawn.png"
    arr = np.array(Image.open(p).convert("RGBA"))
    rgb = arr[..., :3].astype(int)
    a = arr[..., 3].astype(float) / 255.0
    mx = rgb.max(2); mn = rgb.min(2)
    sat = mx - mn
    grey = (sat < 30) & (mx > 110)
    lab, _ = ndimage.label(grey)
    border = set(np.unique(np.concatenate([lab[0, :], lab[-1, :], lab[:, 0], lab[:, -1]]))) - {0}
    wall = np.isin(lab, list(border))
    wall_key = ndimage.binary_erosion(wall, iterations=1)
    dist = ndimage.distance_transform_edt(~wall_key)
    fade = np.clip(dist / 10.0, 0.0, 1.0) ** 1.5
    a = a * fade
    a = ndimage.gaussian_filter(a, sigma=0.6)
    out = arr.copy()
    out[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(p)
    print(f"box_pawn: border-grey key, {int(wall_key.sum())} px removed")


def fix_np_gem():
    p = D / "sign_brand_np_gem.png"
    arr = np.array(Image.open(p).convert("RGBA"))
    rgb = arr[..., :3].astype(int)
    src_a = arr[..., 3].astype(float) / 255.0
    mx = rgb.max(2).astype(float); mn = rgb.min(2).astype(float)
    sat = mx - mn

    # Keep saturated neon and dark metal silhouette; kill mid-bright low-sat
    # studio wall. DO NOT gaussian-blur this alpha: blur spreads opacity onto
    # the grey wall RGB and recreates the exact fog blob John saw.
    sat_a = np.clip((sat - 35.0) / 45.0, 0.0, 1.0)
    dark_a = np.clip((95.0 - mx) / 45.0, 0.0, 1.0)
    a = src_a * np.maximum(sat_a, dark_a)
    a[a < 0.04] = 0.0

    out = arr.copy()
    out[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    # avoid accidental colored fringes from pixels that are now fully transparent
    out[out[..., 3] == 0, :3] = 0
    Image.fromarray(out, "RGBA").save(p)
    print(f"brand_np_gem: chroma/dark key, opaque-ish {int((a > 0.5).sum())} px")


if __name__ == "__main__":
    fix_box_pawn()
    fix_np_gem()
