"""Cut a character run-cycle from a Gemini-video frame dump into game run frames.

Run with: F:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe cut_run_frames.py <mode> ...

Modes:
  analyze <frames_dir> [prefix]
      Find the run-cycle period via pixel autocorrelation and report the
      cleanest single-stride window. Prints suggested frame numbers.
  cut <frames_dir> <out_dir> <frame_nums_csv> [--prefix frame_] [--pad %04d]
      rembg-cutout the listed frames (isnet-general-use), trim to the UNION
      bbox across all frames (stable anchor, same trick as the cart/bosses),
      paste onto a shared canvas, save as run_01..run_NN.png in out_dir.
      NEVER overwrites without backing up: existing run_NN.png files are
      copied to <out_dir>/_pre_cut_backup/ first.

Frames are only READ from frames_dir (John's extractions are never touched).
"""
import sys, os, shutil
from pathlib import Path

def load_frames(frames_dir, prefix, nums, pad):
    from PIL import Image
    out = []
    for n in nums:
        p = Path(frames_dir) / (prefix + (pad % n) + ".png")
        if not p.exists():
            sys.exit(f"missing frame: {p}")
        out.append((n, Image.open(p).convert("RGBA")))
    return out

def analyze(frames_dir, lo="0", hi="999999", prefix="frame_", pad="%04d"):
    import numpy as np
    from PIL import Image
    d = Path(frames_dir)
    lo, hi = int(lo), int(hi)
    files = sorted(f for f in d.glob(prefix + "*.png")
                   if f.stem[len(prefix):].isdigit() and lo <= int(f.stem[len(prefix):]) <= hi)
    if not files:
        sys.exit("no frames found")
    thumbs = []
    for f in files:
        im = Image.open(f).convert("L").resize((96, 96))
        thumbs.append(np.asarray(im, dtype=np.float32))
    n = len(thumbs)
    # autocorrelation over lags: mean |diff| between frame i and i+k
    best = None
    scores = []
    for k in range(4, min(40, n // 2)):
        s = float(np.mean([np.abs(thumbs[i] - thumbs[i + k]).mean()
                           for i in range(0, n - k, max(1, (n - k) // 30))]))
        scores.append((k, s))
        if best is None or s < best[1]:
            best = (k, s)
    period = best[0]
    print(f"frames: {n} ({files[0].name} .. {files[-1].name})")
    print("lag scores (lower = more periodic):",
          " ".join(f"{k}:{s:.1f}" for k, s in scores))
    print(f"BEST PERIOD ~= {period} frames")
    # steadiest window: pick start i (middle third of video preferred) where
    # consecutive-frame motion is closest to the median (avoids intro/outro poses)
    mid0, mid1 = n // 4, max(n // 4 + period + 2, 3 * n // 4)
    motion = [float(np.abs(thumbs[i] - thumbs[i + 1]).mean()) for i in range(n - 1)]
    med = sorted(motion)[len(motion) // 2]
    best_start, best_dev = None, None
    for i in range(mid0, min(mid1, n - period - 1)):
        dev = sum(abs(motion[j] - med) for j in range(i, i + period))
        if best_dev is None or dev < best_dev:
            best_start, best_dev = i, dev
    first_num = int(files[0].stem[len(prefix):])
    start = first_num + best_start
    step = max(1, round(period / 8))
    nums = [start + round(j * period / 8) for j in range(8)]
    print(f"suggested 8-frame stride (start frame {start}, period {period}):")
    print(",".join(str(x) for x in nums))

def content_bbox(cut):
    """Residue-proof bbox: rembg leaves faint junk at frame edges which
    inflates getbbox() to the whole frame (the 7/16 power-up misalignment
    bug). Threshold alpha hard, then take the LARGEST contiguous span of
    meaningful columns/rows — stray corner specks can't stretch it."""
    import numpy as np
    a = np.asarray(cut)[:, :, 3].astype(np.float32)
    a[a < 48] = 0.0
    def main_span(sums):
        thr = sums.max() * 0.02
        on = sums > thr
        best, cur, s, bs = (0, 0), 0, 0, 0
        for i, v in enumerate(on):
            if v:
                if cur == 0: s = i
                cur += 1
                if cur > best[1] - best[0]:
                    best = (s, i + 1)
            else:
                cur = 0
        return best
    l, r = main_span(a.sum(axis=0))
    t, b = main_span(a.sum(axis=1))
    return (l, t, r, b)

def cut(frames_dir, out_dir, nums_csv, prefix="frame_", pad="%04d"):
    from rembg import remove, new_session
    from PIL import Image
    nums = [int(x) for x in nums_csv.split(",")]
    frames = load_frames(frames_dir, prefix, nums, pad)
    session = new_session("isnet-general-use")
    cuts = []
    for n, im in frames:
        print(f"  rembg frame {n}...", flush=True)
        cuts.append(remove(im, session=session))
    # union bbox across all cutouts -> stable anchor
    boxes = [content_bbox(c) for c in cuts]
    fw, fh = cuts[0].size
    for i, b in enumerate(boxes):
        occ = (b[2]-b[0])*(b[3]-b[1])/float(fw*fh)
        flag = "  <-- CHECK: near-full-frame bbox" if occ > 0.85 else ""
        print(f"  frame {nums[i]}: bbox {b} occ {occ:.2f}{flag}")
    l = min(b[0] for b in boxes); t = min(b[1] for b in boxes)
    r = max(b[2] for b in boxes); btm = max(b[3] for b in boxes)
    print(f"union bbox: {(l, t, r, btm)}  size {(r - l, btm - t)}")
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    bak = out / "_pre_cut_backup"
    for i in range(1, len(cuts) + 1):
        existing = out / f"run_{i:02d}.png"
        if existing.exists():
            bak.mkdir(exist_ok=True)
            shutil.copy2(existing, bak / existing.name)
            print(f"  backed up {existing.name}")
    for i, c in enumerate(cuts, 1):
        c.crop((l, t, r, btm)).save(out / f"run_{i:02d}.png")
    print(f"wrote {len(cuts)} frames -> {out}\\run_01..run_{len(cuts):02d}.png")

if __name__ == "__main__":
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    mode = args.pop(0)
    kw = {}
    pos = []
    while args:
        a = args.pop(0)
        if a == "--prefix":
            kw["prefix"] = args.pop(0)
        elif a == "--pad":
            kw["pad"] = args.pop(0)
        else:
            pos.append(a)
    if mode == "analyze":
        analyze(*pos, **kw)
    elif mode == "cut":
        cut(*pos, **kw)
    else:
        sys.exit(__doc__)
