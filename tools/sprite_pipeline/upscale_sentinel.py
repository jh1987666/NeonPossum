"""4x-UltraSharp upscale for Sentinel Prime jumbo frames (100x275 -> 400x1100).

Uses the ComfyUI venv's spandrel + the 7/27 sign-upscale recipe (CPU).
Overwrites in place — originals are in _backup_pre_bossfix_2026-09-04/.

Run with the ComfyUI venv python:
  F:\\J Hayes\\AI\\ComfyUI\\venv\\Scripts\\python.exe upscale_sentinel.py
"""
from pathlib import Path
import numpy as np
from PIL import Image
import torch
from spandrel import ModelLoader

FOLDER = Path(r"F:\J Hayes\AI\NeonPossum\assets\sprites\Enemies\Sentinel Prime")
MODEL = Path(r"F:\J Hayes\AI\ComfyUI\models\upscale_models\4x-UltraSharp.pth")


def main():
    model = ModelLoader().load_from_file(str(MODEL))
    model.eval()
    frames = sorted(FOLDER.glob("jumbo_*.png"))
    print(f"upscaling {len(frames)} frames x4")
    for f in frames:
        im = Image.open(f).convert("RGBA")
        # split RGB + A so the sharpener never bleeds color into transparent px
        rgb = im.convert("RGB")
        alpha = im.getchannel("A").resize((im.width * 4, im.height * 4), Image.LANCZOS)
        t = torch.from_numpy(np.array(rgb)).float().permute(2, 0, 1).unsqueeze(0) / 255.0
        with torch.no_grad():
            up = model(t)
        up_rgb = Image.fromarray(
            (up.squeeze(0).permute(1, 2, 0).clamp(0, 1).numpy() * 255).astype(np.uint8))
        out = up_rgb.convert("RGBA")
        out.putalpha(alpha)
        out.save(f)
        print(f"  {f.name}: {im.size} -> {out.size}")


if __name__ == "__main__":
    main()
