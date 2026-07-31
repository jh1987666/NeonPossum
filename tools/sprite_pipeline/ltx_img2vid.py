"""LTX-Video image-to-video via the local ComfyUI API (port 8199).

The free/unlimited/unfiltered VOLUME video generator per
docs/AI_PIPELINE_2026-07-10.md — Gemini web quota stays reserved for hero
assets. Uses the native ComfyUI LTXV nodes (no custom nodes needed) with the
2B checkpoint (12GB-safe on the Arc B580).

Run with system Python (stdlib only):
  python ltx_img2vid.py <input_image> "<motion prompt>" [--frames 49]
      [--wh 768x512] [--seed 7] [--out <copy_result_here.webp>]

Output lands in ComfyUI's output dir as ltx_i2v_*.webp; --out copies it.
"""
import argparse
import json
import shutil
import time
import urllib.request
import uuid
from pathlib import Path

API = "http://127.0.0.1:8199"
COMFY_OUT = Path(r"D:\J Hayes\AI\outputs\comfy\images")
NEG = "blurry, distorted, morphing, warping, extra limbs, text, watermark, logo"


def post(path, payload):
    req = urllib.request.Request(API + path, json.dumps(payload).encode(),
                                 {"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=30).read())


def upload(img_path):
    boundary = uuid.uuid4().hex
    name = Path(img_path).name
    body = (f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; "
            f"filename=\"{name}\"\r\nContent-Type: application/octet-stream\r\n\r\n"
            ).encode() + Path(img_path).read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    req = urllib.request.Request(API + "/upload/image", body,
                                 {"Content-Type": f"multipart/form-data; boundary={boundary}"})
    return json.loads(urllib.request.urlopen(req, timeout=120).read())["name"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image")
    ap.add_argument("prompt")
    ap.add_argument("--frames", type=int, default=49, help="8n+1 (49, 97...)")
    ap.add_argument("--wh", default="512x768",
                    help="match the SOURCE aspect — characters are portrait; "
                         "landscape crops them to a torso (learned 7/10)")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--steps", type=int, default=22)
    ap.add_argument("--out", default=None)
    args = ap.parse_args()
    w, h = (int(x) for x in args.wh.split("x"))

    img_name = upload(args.image)
    g = {
        "1": {"class_type": "CheckpointLoaderSimple",
              "inputs": {"ckpt_name": "LTX Video\\ltx-video-2b-v0.9.safetensors"}},
        "2": {"class_type": "CLIPLoader",
              "inputs": {"clip_name": "t5xxl_fp8_e4m3fn.safetensors", "type": "ltxv",
                         "device": "default"}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": args.prompt}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": NEG}},
        "5": {"class_type": "LoadImage", "inputs": {"image": img_name}},
        "6": {"class_type": "LTXVImgToVideo",
              "inputs": {"positive": ["3", 0], "negative": ["4", 0], "vae": ["1", 2],
                         "image": ["5", 0], "width": w, "height": h,
                         "length": args.frames, "batch_size": 1, "strength": 1.0}},
        "7": {"class_type": "LTXVConditioning",
              "inputs": {"positive": ["6", 0], "negative": ["6", 1], "frame_rate": 24.0}},
        "8": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "9": {"class_type": "LTXVScheduler",
              "inputs": {"steps": args.steps, "max_shift": 2.05, "base_shift": 0.95,
                         "stretch": True, "terminal": 0.1, "latent": ["6", 2]}},
        "10": {"class_type": "RandomNoise", "inputs": {"noise_seed": args.seed}},
        "11": {"class_type": "CFGGuider",
               "inputs": {"model": ["1", 0], "positive": ["7", 0], "negative": ["7", 1],
                          "cfg": 3.0}},
        "12": {"class_type": "SamplerCustomAdvanced",
               "inputs": {"noise": ["10", 0], "guider": ["11", 0], "sampler": ["8", 0],
                          "sigmas": ["9", 0], "latent_image": ["6", 2]}},
        "13": {"class_type": "VAEDecode", "inputs": {"samples": ["12", 0], "vae": ["1", 2]}},
        "14": {"class_type": "SaveAnimatedWEBP",
               "inputs": {"images": ["13", 0], "filename_prefix": "ltx_i2v", "fps": 24.0,
                          "lossless": False, "quality": 85, "method": "default"}},
    }
    pid = post("/prompt", {"prompt": g})["prompt_id"]
    print("queued", pid)
    t0 = time.time()
    while True:
        time.sleep(10)
        hist = json.loads(urllib.request.urlopen(f"{API}/history/{pid}", timeout=30).read())
        if pid in hist:
            info = hist[pid]
            status = info.get("status", {})
            if status.get("status_str") == "error":
                msgs = [m for m in status.get("messages", []) if m[0] == "execution_error"]
                raise SystemExit(f"FAILED: {json.dumps(msgs)[:800]}")
            outs = info.get("outputs", {})
            if outs:
                files = [o for node in outs.values() for o in node.get("images", [])]
                print(f"done in {time.time()-t0:.0f}s:", [f["filename"] for f in files])
                if args.out and files:
                    src = COMFY_OUT / files[0].get("subfolder", "") / files[0]["filename"]
                    shutil.copy(src, args.out)
                    print("copied ->", args.out)
                return
        print(f"...{time.time()-t0:.0f}s")


if __name__ == "__main__":
    main()
