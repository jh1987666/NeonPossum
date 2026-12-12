"""Zone music generation via ACE-Step 3.5B in local ComfyUI (port 8199).

Free/local music lane per docs/AI_PIPELINE_2026-07-10.md. PRD §13 defines the
sound per zone; pass those words as --tags.

Run with system Python (stdlib only):
  python ace_zone_music.py --tags "synthwave, mid-tempo, ..." [--seconds 90]
      [--seed 7] [--out <copy.mp3>]
"""
import argparse
import json
import shutil
import time
import urllib.request
from pathlib import Path

API = "http://127.0.0.1:8199"
COMFY_OUT = Path(r"F:\J Hayes\AI\outputs\comfy\images")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tags", required=True)
    ap.add_argument("--seconds", type=float, default=90.0)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--steps", type=int, default=50)
    ap.add_argument("--out", default=None)
    args = ap.parse_args()

    g = {
        "1": {"class_type": "CheckpointLoaderSimple",
              "inputs": {"ckpt_name": "Audio\\ace_step_v1_3.5b.safetensors"}},
        "2": {"class_type": "TextEncodeAceStepAudio",
              "inputs": {"clip": ["1", 1], "tags": args.tags, "lyrics": "[inst]",
                         "lyrics_strength": 1.0}},
        "3": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["2", 0]}},
        "4": {"class_type": "EmptyAceStepLatentAudio",
              "inputs": {"seconds": args.seconds, "batch_size": 1}},
        "5": {"class_type": "KSampler",
              "inputs": {"model": ["1", 0], "seed": args.seed, "steps": args.steps,
                         "cfg": 5.0, "sampler_name": "euler", "scheduler": "simple",
                         "positive": ["2", 0], "negative": ["3", 0],
                         "latent_image": ["4", 0], "denoise": 1.0}},
        "6": {"class_type": "VAEDecodeAudio", "inputs": {"samples": ["5", 0], "vae": ["1", 2]}},
        "7": {"class_type": "SaveAudioMP3",
              "inputs": {"audio": ["6", 0], "filename_prefix": "audio/zone_music",
                         "quality": "320k"}},
    }
    req = urllib.request.Request(API + "/prompt", json.dumps({"prompt": g}).encode(),
                                 {"Content-Type": "application/json"})
    pid = json.loads(urllib.request.urlopen(req, timeout=30).read())["prompt_id"]
    print("queued", pid)
    t0 = time.time()
    while True:
        time.sleep(15)
        hist = json.loads(urllib.request.urlopen(f"{API}/history/{pid}", timeout=30).read())
        if pid in hist:
            info = hist[pid]
            if info.get("status", {}).get("status_str") == "error":
                msgs = [m for m in info["status"].get("messages", []) if m[0] == "execution_error"]
                raise SystemExit(f"FAILED: {json.dumps(msgs)[:800]}")
            outs = info.get("outputs", {})
            if outs:
                files = [o for node in outs.values() for o in node.get("audio", [])]
                print(f"done in {time.time()-t0:.0f}s:", [f["filename"] for f in files])
                if args.out and files:
                    src = COMFY_OUT / files[0].get("subfolder", "") / files[0]["filename"]
                    shutil.copy(src, args.out)
                    print("copied ->", args.out)
                return
        print(f"...{time.time()-t0:.0f}s")


if __name__ == "__main__":
    main()
