# Sprite Pipeline — automated character sprite generation

Drives the **standalone ComfyUI** (port 8199) via its HTTP API to generate per-character
run/jump/slide/death sprites, then auto-assembles clean transparent game sprites.

## Prerequisites
- Standalone ComfyUI running: `D:\J Hayes\Desktop\ComfyUI.lnk` (listens on `127.0.0.1:8199`,
  outputs to `D:\J Hayes\AI\outputs\comfy\images`).
- System Python (`C:\Program Files\Python314\python.exe`) for queueing (stdlib only).
- ComfyUI venv Python (`D:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe`) for assembly
  (has rembg + onnxruntime + PIL + scipy already installed).

## The recipe (tuned 2026-06-27)
- Checkpoint: `TOON\samaritan3dCartoon_samaritan3dCartoonV3 SD1.safetensors` (matches the
  3D-render goblin style of the reference art).
- Identity lock: **IPAdapterUnifiedLoader → PLUS (high strength)** + **IPAdapterAdvanced**
  weight **0.55**, weight_type **linear**, **end_at 0.6** (releases late so the prompt's
  white background wins → clean cutouts while identity holds). 512×768, dpmpp_2m/karras, 30 steps.
- Heavy negative kills background, stray props (mech/weapon/candle/creature), and NSFW so the
  bikini reference art comes out clothed (Play Store safe).

## Steps

### 1. Upload reference images (once per session — ComfyUI input is volatile)
```
python upload_refs.py        # uploads one ref per character as ref_<Folder>_<file>
```
Edit the `REFS` dict to choose which file is each character's identity reference.

### 2. Queue generation
```
python queue_roster.py       # queues all 12 chars, 4 seeds x 8 poses = 32 each
# or one character:
python gen_char.py "<identity prompt>" ZEE "<ref filename>" 5 3000
```
Generation runs on the Arc B580 (~14s/image). Monitor: `GET http://127.0.0.1:8199/queue`.

### 3. Auto-assemble game sprites (after enough variants render)
```
# use the COMFY VENV python:
"D:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe" make_sprites.py [CHAR ...]
```
For each char+pose: rembg every variant → keep largest connected component (drops detached
stray blobs) → score for clean full-body single subject → pick best → normalize onto a
512×768 canvas, feet-anchored, consistent height (stable animation) → save transparent PNG to
`assets/sprites/Good Guys/<Char>/<pose>.png`. The game's `player._load_textures(char_id)`
picks them up automatically. Pre-rembg picks are mirrored to
`outputs\comfy\sprite_review\<CHAR>\` for sanity.

## Known limitations
- Component cleanup can't separate objects the character is **touching** (standing on / holding).
  Fix = more clean variants to pick from (raise seeds), or hand-pick.
- `death_face` poses score low (hard pose) — may need a better prompt or hand-pick.
- Re-run `make_sprites.py` after the full batch finishes for best picks (larger variant pool).

## Per-pose files the game expects
`run_01..04`, `jump`, `slide`, `death_face`, `death_butt` (+ optional `ball`). Missing files
fall back to `assets/sprites/final/` (shared possum).
