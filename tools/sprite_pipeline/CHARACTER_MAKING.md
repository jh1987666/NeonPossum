# Neon Possum — Character Making (master reference)

Standalone so Claude reads THIS instead of re-deriving every session. Covers: the cloning
problem + real fix, the working pipeline, the view convention, and ready-to-paste Gemini prompts.

---

## 0. TL;DR strategy (read first)
- **Gemini sprite sheets are the primary pipeline and they WORK.** One render → consistent character
  → slice into frames. This already solves character consistency. The game can ship on this alone.
- **ComfyUI/IPAdapter does NOT truly clone** (see §1). Don't rely on it for identity. It's an
  approximation. This will NOT kill the plan because Gemini sheets cover consistency.
- **If/when ComfyUI cloning is actually wanted** (for infinite poses on demand), the real answer is a
  **per-character LoRA trained on the cutouts** — easiest via CivitAI's cloud trainer (§2).

---

## 1. Why ComfyUI "cloning" isn't working (the honest diagnosis)
IPAdapter (what we used) encodes a reference image into an *embedding* that's injected through the
model's cross-attention. It transfers **likeness/vibe/palette**, NOT exact identity. It is
"strongly inspired by," never a true clone. Inherent tradeoff:
- High weight (~0.8+) → pulls the reference's background/pose/composition too, and over-bakes.
- Low weight (~0.5) → background frees up but identity drifts (the slop we saw).
There is no weight that gives *exact* character identity, because **the model was never trained on
the character.** PuLID / InstantID / IPAdapter-FaceID are better but **face-centric** — for tiny
full-body chibi goblins the face is a few pixels, so they barely help.

### The real fix = train the character into the model (LoRA)
A **LoRA** (Low-Rank Adaptation) trains a small set of new weights on a dataset of the character
(~15–30 images, varied angles/poses, captioned). The model then actually *knows* the character →
real cloning, any pose, any scene. John now has cutouts of every character = the dataset.

### DATA REALITY (staged 2026-06-28 via `stage_lora.py` → `tools/lora_datasets/<Name>/`)
Cutout counts per character: **ZEE 31 (ready), Dr Hoodie 13 (borderline), everyone else 1–5 (too
few).** A solo LoRA wants ~15–30 images, so only ZEE can train a solid solo LoRA today. Two good plays:
- **(A) Species LoRA (best for the data we have):** all chars are the SAME chibi-goblin species. Train
  ONE "neon goblin" LoRA on ALL cutouts combined (~60+ imgs) to teach the chibi geometry/proportions/
  style, then differentiate individuals by prompt (hair colour, outfit) + optional IPAdapter. Fixes the
  "proportions drift" problem with existing data.
- **(B) ZEE solo LoRA now** (she's the star, 31 imgs ready); build the rest as more art accumulates.
- Either way, **for shipping use the Gemini sheet route** — it needs only a few refs, not 15–30.
Re-run `stage_lora.py` after adding cutouts to refresh datasets + counts.

### How to train it (ranked by effort on THIS machine)
1. **CivitAI on-site LoRA trainer (RECOMMENDED).** John has a CivitAI account. Upload 15–30 cutouts
   per character, pick SDXL base, auto-caption, train in the cloud, download the `.safetensors`,
   drop in `D:\J Hayes\AI\ComfyUI\models\loras\`, use with `LoraLoader` in any workflow. Sidesteps
   the Intel-Arc training problem entirely. Costs "Buzz" (cheap/free tier exists).
   - **Workflow once trained (Gemini-validated):** base = illustration-focused SDXL (Illustrious-XL or
     a good anime/toon mix, not necessarily juggernaut) + `LoraLoader` at weight 0.8–1.0 with the
     trigger word + **ControlNet OpenPose/Depth** (feed a stick-figure pose) to force the action pose
     without the character collapsing. Keep prompt rigid: define background + action, let the LoRA do
     the character. NOTE: no OpenPose CN model installed yet — would need to download one for SDXL.
2. **Cloud alternatives:** tensor.art, fal.ai, or Replicate LoRA trainers (same idea, paid credits).
3. **Local training on the Arc B580 (HARD).** kohya_ss / OneTrainer support Intel XPU via IPEX but
   it's finicky and slow; only worth it if cloud is off the table. Not recommended right now.

**What to feed Gemini to web-search a current solution:** "best way to train an SDXL character LoRA
in 2026 from a set of reference cutouts, for use in ComfyUI; compare CivitAI vs fal.ai vs local
kohya_ss; is Intel Arc B580 (XPU/IPEX) viable for LoRA training." Also: "IPAdapter vs LoRA vs
InstantID for exact character identity full-body."

---

## 2. ComfyUI setup facts (this machine)
- Standalone ComfyUI: launcher `D:\J Hayes\Desktop\ComfyUI.lnk`, serves `http://127.0.0.1:8199`,
  output dir `D:\J Hayes\AI\outputs\comfy\images`. GPU: Intel Arc B580 (XPU), ~14s/SDXL image.
- Drive via HTTP API (no GUI clicking): `POST /prompt` (API-format graph), `GET /queue`,
  `POST /queue {"clear":true}`, `POST /upload/image`. Queue with system Python 3.14 (stdlib only).
- Post-processing python = the ComfyUI venv `D:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe`
  (has rembg, onnxruntime, PIL, scipy).
- Models present: SDXL `GENERIC\juggernautXL_v9.safetensors` (best base), many SD1.5. ControlNet:
  depth + canny + anytest (SDXL) — **no OpenPose model**, so pose comes from prompt, not CN.
- John's own working recipe (from a PNG's embedded metadata): juggernautXL_v9 + IPAdapterUnifiedLoader
  PLUS + IPAdapter weight 0.7 standard, 832x1216, cfg 5.5, dpmpp_2m_sde, karras, 30 steps.

---

## 3. The working pipeline: Gemini sheet → game sprites
Scripts in `tools/sprite_pipeline/` (copies live in the session scratchpad too):
1. **John makes a sprite sheet in Gemini** (one image, all poses, flat background). See §5 prompts.
2. **`slice_sheet.py <sheet.png> <out_dir>`** — chroma-keys the flat bg (NOT rembg — rembg merges all
   figures into one blob), connected-components → numbered cells, drops wide/short blobs (text labels),
   writes `cell_NN.png` + a labeled `_montage.png` to pick from.
3. **Pick cells** from the montage → map cell# → game frame.
4. **assemble (see `assemble_zee_back.py` as the template)** — per chosen cell: keep largest connected
   component (kills stray speckles), trim, place at consistent scale, **feet-anchored on a shared
   canvas** (zero size-pop). Save to `assets/sprites/Good Guys/<Name>/<pose>.png`.
5. Godot `player._load_textures(char_id)` auto-loads them; missing frames fall back to `final/`.

### Critical gotchas learned
- **Scale differs between sheets.** A sheet rendered smaller (e.g. the 7847 action sheet was ~0.6x
  the 5754 run sheet) makes poses come out tiny. Rescale one sheet's cells by
  `(refSheet_standing_height / thisSheet_standing_height)` before placing. (For ZEE: ~1.89x.)
- **Back-view is ~symmetric → mirror to double frames.** A 2-frame back-view run becomes a clean
  4-frame alternating-leg cycle by horizontal-flipping each frame. Free frames, no generation.
- **Keep all run frames from ONE sheet** at native scale so they're internally consistent.
- Do NOT batch-generate-and-autopick low quality (the 2026-06-27 SD1.5 disaster). Quality-gate.

### Game frames each character needs
`run_01..04`, `jump`, `slide`, `death_face`, `death_butt` (+ optional `ball` for roll powerup).
Missing → falls back to shared possum in `assets/sprites/final/`.

---

## 4. View convention (decided)
- **Gameplay = BACK VIEW** (character runs INTO the track, Subway-Surfers style): run, jump, slide,
  death, hoverbike, roll/ball.
- **FRONT / SIDE = boss-fight intro cards only** (cinematic moment), not the run sprites.
- The "screen-hit" splat poses (face squished on glass / backed into glass) are **full-screen death
  EFFECT art**, not character sprites — wire as a brief fullscreen overlay on death later.

---

## 5. Gemini prompts (sheets + the tricky screen-hit gags)

### 5a. Standard back-view action sheet (per character)
```
A single 2D sprite-sheet reference for a mobile endless-runner game character, on a flat solid
teal background, organized in a clean grid with small text labels above each row. Character:
[CHARACTER DESC — e.g. cute chibi goblin girl, green skin, large pointed ears, pink-purple
pigtails, ripped denim, crop top, combat boots]. Consistent character, same proportions in every
cell, full body head-to-toe, 3D Pixar-style render. Rows: (1) BACK-VIEW RUN CYCLE 4 frames
alternating legs; (2) BACK-VIEW JUMP and LAND; (3) BACK-VIEW SLIDE and recovery; (4) FRONT-VIEW
turnaround idle. Even spacing, no overlapping figures.
```

### 5b. "Face pressed on screen" gag (avoid the filter)
Frame it as classic cartoon physical comedy, never anatomy. Paste:
```
Cartoon slapstick gag, Looney-Tunes / Tom-and-Jerry style: the character has comically run face-first
into an invisible glass pane (the camera), face squished flat against the glass, cheeks smooshed,
crossed eyes, tongue out, exaggerated funny expression. Fully clothed, family-friendly, goofy
collision gag for a kids mobile game. Front view, face filling the frame, flat teal background.
```

### 5c. "Backed into screen" gag (the one that gets refused — reframe completely)
Do NOT use the word butt/rear/booty. Frame as a character *backing up* into glass, comedic:
```
Cartoon slapstick gag, Looney-Tunes style: the character comically stumbles BACKWARD and bumps into
an invisible glass pane (the camera), back and shoulders pressed against the glass, arms flailing,
surprised cartoon expression looking over the shoulder, exaggerated squash-and-stretch. Fully
clothed in [outfit], family-friendly goofy collision gag for a kids mobile game. Flat teal background.
```
If Gemini still balks, swap "bumps into glass" → "leans back against a window", keep "fully clothed,
family-friendly, kids mobile game" — those keywords steer it away from the NSFW classifier. The key
is: it's a COLLISION/SQUASH comedy beat, the character is clothed, and it's for a kids' game.

---

## 5d. Roll powerup = PILL BUG form (the "goblin balls" fix, 2026-06-xx)
The roll/ball powerup is now an **armored pill-bug (roly-poly) shell**, not a goblin curled into a
ball (which looked anatomically wrong = "goblin balls"). Every character's new sheet includes it:
Closed Ball Front/Side/Back/Top + Unfurling + Front/Back/Side-Tuck-to-Roll transitions. Maps to the
game's `ball.png` / BALL state. Use the closed-ball-side frame for the rolling sprite.

## 5e. Themed outfits
John's new sheets include per-character outfit variants: **Beach** (tropical), **City** (urban tech),
**Adventure** (explorer), plus the default cyberpunk look. Future: outfits could be unlockable skins.
For now slice the default/back-view set for gameplay; keep the others as skin source.

## 5f. Enemies (named + folders renamed 2026-06-28)
The 3 enemy sprite-sheet folders were mapped to existing bosses (5 total: SENTINEL PRIME, TRANSIT
WARDEN, THE RAT QUEEN, SYNAPSIS, APEX — Rat Queen & Apex still need sheets). All three are female
cyber-android villains:
- `Enemies\Sentinel Prime` (was Enemy 1) — chrome/purple security android, "Unit #X4", hacks + summons bots
- `Enemies\Transit Warden` (was enemy 2) — green-haired hover-bike enforcer, agile/kick combat
- `Enemies\Synapsis` (was Enemy 3) — magenta neural-energy synth caster, heavy FX
Sheets are full animated sets (run/jump/combat/defeat) — slice like the good-guy sheets once bg removed.

## 6. Roster + naming
12 playable (ZEE/ZOE/LUMEN named; NOVA/RIX/KANE/ECHO/VIBE/PIXEL/JINX/SABLE/CIRA placeholders) +
DR. HOODIE (#13, healer). All one goblin-girl species; differentiate by hair/eyes/outfit. Folders:
`assets/sprites/Good Guys/<Name>/`. ZEE done (back-view). Rest await sheets. See the memory files
`neon-possum-sprite-pipeline`, `feedback-no-slop-sprites`, `neon-possum-roster`.
```
