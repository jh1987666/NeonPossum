# Neon Possum — Character Sprite Pipeline

Per-character sprite sheets for the endless runner. Each character needs 8 PNGs placed in
`assets/sprites/<FolderName>/` (named exactly as listed). Godot's `_load_textures(char_id)`
tries that folder first, falls back to `final/` (ZEE / shared possum sprites).

## Target files per character

| File | Use |
|---|---|
| `run_01.png` | Run cycle frame 1 |
| `run_02.png` | Run cycle frame 2 |
| `run_03.png` | Run cycle frame 3 |
| `run_04.png` | Run cycle frame 4 |
| `jump.png` | Airborne / leap pose |
| `slide.png` | Slide / duck under obstacle |
| `death_face.png` | Hit — face-forward stagger |
| `death_butt.png` | Knocked into dumpster — bum in air |

Optional: `ball.png` (power-up ball form) — falls back to `final/ball.png` if missing.

## Size / format
- Canvas: **512×768 px** (portrait, ~2:3). Godot auto-scales to match the possum cutout size.
- Format: **PNG with transparency** (cutout style, no background).
- Existing `final/` frames are 813×1240 — ComfyUI can match that if you want lossless 1:1 swap.

## Generation order
ZEE → Lumen → Zoe → Vibe Echo → Pixel → Jinx → Sable → Cira → Nova → Rix → Kane →
(enemies / bosses in a separate pass)

## Folder mapping (already wired in player.gd + char_select_layer.gd)

All under `assets/sprites/Good Guys/<Name>/`

| Char ID | Folder | Portrait status |
|---|---|---|
| zee | `Good Guys/Zee/` | 32 refs ✓ |
| zoe | `Good Guys/Zoe/` | `download (85).jpeg` ✓ |
| lumen | `Good Guys/Lumen/` | `1782277317139.png` ✓ |
| nova | `Good Guys/Nova/` | `download (92).jpeg` ✓ |
| rix | `Good Guys/Rix/` | `download (88).jpeg` ✓ |
| kane | `Good Guys/Kane/` | `download (87).jpeg` ✓ |
| echo | `Good Guys/Echo/` | `download (27).jpeg` ✓ |
| vibe | `Good Guys/Vibe/` | `download (84).jpeg` ✓ |
| pixel | `Good Guys/Pixel/` | `download (100).jpeg` ✓ |
| jinx | `Good Guys/Jinx/` | `download (33).jpeg` ✓ |
| sable | `Good Guys/Sable/` | `download (99).jpeg` ✓ |
| cira | `Good Guys/Cira/` | `download.jpeg` ✓ |

## ComfyUI workflow — recommended approach

### Step 1 — Pick a reference image
Use the portrait from the character's folder as the IP-Adapter reference.
LUMEN: use `Lumen/1782277317139.png` (avoid the "nudity" file — it's flagged, don't open it).

### Step 2 — Pose control via ControlNet OpenPose
Source pose images: use the existing `final/` frames as skeleton references.
- Extract OpenPose skeletons from the possum run frames.
- Feed those skeletons + character reference into IPAdapterUnifiedLoader → KSampler.

### Step 3 — Prompt template
```
masterpiece, best quality, cyberpunk anime character, full body, transparent background,
[CHARACTER DESCRIPTION], running pose, dynamic motion, neon city background removed,
cutout style, flat cel shading
Negative: background, shadow, multiple characters, extra limbs, blurry, jpeg artifacts
```

### Step 4 — Background removal
Run output through ComfyUI's `RemBG` node or use the standalone Remove Background tool to
get clean alpha cutouts.

### Step 5 — Rename & drop in folder
Rename outputs to `run_01.png` … `run_04.png`, `jump.png`, `slide.png`, `death_face.png`,
`death_butt.png` and drop into the character's folder. Godot picks them up on next run start.

## ZEE — first priority
ZEE has 32 reference images in `Good Guys/Zee/`. Generate her 8 sprite frames first.
Finished frames go in `Good Guys/Zee/` — Godot picks them up automatically.
`final/` stays as the shared fallback until her frames exist.

## Recommended ComfyUI workflow file
`F:\J Hayes\AI\ComfyUI\workflows\pulid_workflow- working.json` (PuLID for consistent face)
or `character_test.json` (IPAdapterUnifiedLoader, PLUS preset, high strength).
Checkpoint: JuggernautXL (already swapped in pulid_workflow).
