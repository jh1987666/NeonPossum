# STUDIO LOOK PLAYBOOK — Neon Possum v1.0
**Written by Fable 5 on 2026-07-01, before the July 7 Fable cutoff.**
This is the dead-on how-to for taking the game to launch-ready v1.0 at studio visual
quality. It is written so that John + any Claude model (Sonnet/Opus) can execute every
step without Fable. If a future session conflicts with this doc, THIS DOC WINS unless
John says otherwise.

---

## 0. THE QUALITY BAR (look at these before doing ANY art work)
- **Environment target:** frames in
  `assets/sprites/Good Guys/Zee/Do not delete do not move originals/_extracted_frames/gemini_generated_video_786161b4/`
  — rain-wet asphalt, grimy signed facades, neon signboards, haze, debris. That's the bar.
- **Character fidelity target:** `assets/sprites/Good Guys/Zee/Do not delete do not move originals/download (91).jpeg`
  — Pixar-grade render quality. Zee's DESIGN stays as the current in-game pigtail set
  (John's Gemini rebuild); (91) sets the *render quality*, not the hairstyle.
- If generated art doesn't stand next to these references, it does not ship. Period.

## 1. GROUND RULES (non-negotiable)
1. **No-slop gate:** ONE asset approved by John before batching its category
   (one facade set → then more zones; one character → then the roster). See
   memory `feedback-no-slop-sprites`. This now applies to environments too.
2. **Budget rule:** any AI-generation attempt gets a hard budget of **2 sessions**.
   Not converging? Keep the current asset, log it in CLAUDE.md, move on. John's words:
   "I don't want us to chase our tail and eat every single token."
3. **Never move/delete** anything under a folder named any variation of
   "do not delete / do not move". Copy only. John lost his sprite sheets once already.
4. **Verify with compile-check, not screenshots.**
   `"F:\J Hayes\Desktop\Godot_v4.7-stable_win64.exe" --headless --editor --quit`
   then grep stderr for `SCRIPT ERROR|Parse Error|Compile Error|Failed to load script`.
   Screenshot at most ONE frame per genuine visual milestone:
   `NP_AUTO=run <godot> --write-movie out.png --fixed-fps 12 --quit-after 40` (540×960).
5. **Gameplay code is frozen** for the visual pass. perspective.gd math, player states,
   spawner fairness logic: do not refactor. Everything in this playbook is additive
   with procedural fallbacks — if an art file is missing, the game must look exactly
   like it did before and never error.
6. **No launch-date pressure.** Google Play account intentionally NOT created yet
   (John's call, 2026-07-01). Ship phase is last and can wait indefinitely.

## 2. THE ENVIRONMENT SYSTEM (how the studio look actually works)
> **AMENDED 2026-07-02 (John's call): side buildings are now REAL 3D boxes**
> (`scripts/env_3d.gd`, SubViewport between floor and gameplay) — the billboard
> walls below remain as the no-art fallback. Facade PNG contract is UNCHANGED:
> the same `assets/env/zone<N>/facade_XX.png` files texture the 3D boxes.
> See CLAUDE.md "3D ENVIRONMENT PIVOT" for calibration numbers + learnings.
The game is pseudo-3D: `perspective_floor.gd` draws the world, and side buildings are
already **recycling billboards** — spawned near the horizon, scaled up through
`perspective.gd` projection as they rush the camera. The studio upgrade = replace the
vector-drawn content with real painted textures, layer by layer:

| Layer | Was (procedural) | Becomes | File |
|---|---|---|---|
| Sky + distant skyline | gradient bands + rect silhouettes | painted plate, slow horizontal parallax w/ wrap | `assets/env/zone<N>/sky.png` |
| Side buildings | rects + windows drawn in code | photo-real facade textures on the SAME billboards | `assets/env/zone<N>/facade_XX.png` |
| Road | polygon + flecks (already decent) | KEEP for now; perspective-texture shader is a later polish (spec in §6) | — |
| Weather | none | full-screen rain shader (postfx layer) | `assets/shaders/rain_overlay.gdshader` |
| Reflections | procedural smears (KEEP — they animate and work under textures) | — | — |

**Code integration (implemented 2026-07-01 by Fable):**
- `perspective_floor.gd` → `_load_env_art(zone)` scans `res://assets/env/zone<N>/`,
  caches `sky` + `facade_*` textures. Called from `_ready()` and `set_zone()`.
- `_draw()` uses the sky plate when present (two copies, wrapping, scrolled by
  `far_phase`), else the old procedural sky/skyline.
- `_draw_building()` routes to `_draw_textured_facade()` when the zone has facades,
  else the old per-zone procedural drawers. Facade choice is deterministic per
  building (`b.tex_pick % facades.size()`), fade/tint preserved, Neon Possum logo
  sign still overlays occasionally (brand easter egg).
- Rain: `main._build_postfx()` adds a ColorRect with `rain_overlay.gdshader` above the
  vignette. Uniform `intensity` 0 = off. Zone-tunable later via `set_rain()`.

**Drop-in contract: art lands in the folder with the right name → it appears in game.
No code edits needed per asset. Missing art → procedural fallback. This is the whole
trick — Sonnet sessions only ever have to produce PNG files.**

## 3. ASSET SPEC
All PNGs. Godot auto-imports on next editor/headless run (a `.png.import` appears; fine).
- **sky.png** — 1080×620. Content: sky, haze, DISTANT city (vanishing-point view is fine,
  it sits behind everything). Must wrap horizontally — the extraction script cross-fades
  the edges automatically. Keep the bottom ~80px dark/hazy so the horizon seam hides.
- **facade_XX.png** (`facade_01.png`…) — flat FRONT elevation of one building face,
  portrait aspect between 1:1.4 and 1:2, ~540–700px wide (≥700px tall). Street level at
  bottom edge, roofline at top edge, NO sky/ground in the image, opaque (no alpha needed;
  alpha respected if present). Wet, grimy, neon-signed, lit windows. 4–8 per zone is
  plenty (they recycle).
- **Do not** put candidates directly in `assets/env/zoneN/`. Stage them in
  `assets/env/zoneN/_candidates/`, John picks winners, winners get renamed to
  `facade_XX.png`. (The loader ignores `_candidates/`.)

## 4. ENVIRONMENT ART PIPELINE (the recipe)
### Source A — harvest the Gemini videos (free, no GPU)
`tools/env_pipeline/extract_env_layers.py` (system Python, PIL only):
- `--sky <frame> --horizon <y>`: crops the sky plate above the horizon line, resizes to
  1080×620, cross-fades edges for seamless wrap → `_candidates/sky_from_<frame>.png`.
- `--facade <frame> x0,y0 x1,y1 x2,y2 x3,y3`: perspective-unwarps a facade quad
  (corners: top-left, top-right, bottom-right, bottom-left in the frame) →
  `_candidates/facade_from_<frame>.png`. Expect these to be soft (720p source) — they
  are LAYOUT PROOFS; final facades come from Source B.
- `--contact`: writes a numbered contact sheet of all frames so you can pick frames
  without reading each image into context (token saver!).

### Source B — ComfyUI generation (the real facades)
Server: `F:\J Hayes\AI\ComfyUI`, port **8199** (John opens it; launcher on his desktop).
Checkpoint: **JuggernautXL**. API tooling to copy from: `tools/sprite_pipeline/gen_char.py`
(it already does the full ComfyUI-API round trip — reuse its pattern, don't rewrite).
- Resolution 832×1216, then downscale to spec. Batch 4, pick best, iterate prompt not seed.
- **Prompt template (zone 1):**
  `flat front elevation view of a gritty cyberpunk storefront facade at night, rain-wet,
  glowing neon signboard with unreadable glyphs, air conditioners, cables, grimy concrete
  and metal, lit and dark windows, teal and magenta neon accents, photoreal render,
  straight-on orthographic view, full building face filling frame`
- **Negative:** `perspective, angled view, street, road, sky, people, vehicles, fisheye,
  three-quarter view, cartoon, painting, frame, border, watermark`
- Optional: img2img from a Source-A unwarp at denoise 0.55–0.7 to inherit the video's
  exact palette. This is the strongest style-lock and the RECOMMENDED path.
- Zone variants: swap material words + neon color per PRD §4 zone themes and
  `ZONE_PALETTES` hues (zone2 amber/concrete tunnel piers, zone3 green mossy brick +
  pipes, zone4 blue glass curtain-wall, zone5 rooftop parapets/antennas — zone5 may stay
  procedural, it's open sky and already reads well).

### Zone rollout order
Zone 1 approved by John FIRST (sky + facades + rain on device). Then 2→3→4→5 using the
proven prompts. Per zone after art drops: compile-check, one `NP_AUTO=run` capture,
John eyeballs on phone.

## 5. CHARACTERS
Full recipe already exists: **`tools/sprite_pipeline/CHARACTER_MAKING.md`** — read that,
don't re-derive. Additions from the 2026-07-01 decisions:
- Zee stays as-is unless a ComfyUI attempt (2-session budget, download-(91) fidelity,
  pigtails purple/teal) clearly beats her. Compare side-by-side in one image; John judges.
- Roster is gated on John producing one Gemini sheet per character (same layout as Zee's
  back-view sheets 5754/7847). Per sheet: slice with the assemble pattern
  (`assemble_zee_from_originals.py` is the reference implementation), give every char
  jump_01/jump_02 (player.gd already falls back to single jump.png if absent).
- Boss portraits: drop `portrait.png` in `Enemies/<Boss Folder>/` — auto-wired already.

## 6. PERSPECTIVE ROAD TEXTURE — IMPLEMENTED 2026-07-01 (Fable)
Built as `perspective_floor._draw_road_texture_plate()`: a piecewise-affine strip of
`ROAD_BANDS=26` textured quads from horizon to past the camera, UVs driven by the same
`perspective.gd` math as obstacles, V tied to accumulated world distance (`_road_dist`)
so road features approach at exactly obstacle speed. Chosen over a shader on purpose —
no mobile shader-compile risk, and it draws inside `_draw()` UNDER the procedural
flecks/reflections/grid, which keep animating on top.
**Art contract:** drop a square seamless tile at `assets/env/zone<N>/road.png`
(1024×1024; `gen_env.py` makes SDXL output tileable automatically via offset+crossfade).
Missing file → old procedural road, zero errors. Tunables: `ROAD_TILE_WLEN` (420 world
units per repeat — smaller = busier surface), band fog colors in the same function.
`tools/env_pipeline/gen_env.py` generates facades + road per zone (JuggernautXL v9 +
Glowing Neon Cyberpunk XL LoRA, port 8199) and builds a review contact sheet.

## 7. AUDIO (recipe-grade, Sonnet-safe)
- **Zone music (5 tracks + menu):** `F:\AI\audio_suite` (auto_song.cmd → MusicGen).
  Briefs are PRD §13 verbatim (zone1 synthwave Kavinsky-lite, zone2 industrial techno,
  zone3 lo-fi drips, zone4 clean sinister corporate, zone5 aggressive synth). 60–90s
  loopable, convert via `tools/convert_audio_to_ogg.py`, wire in `sfx.gd` (pattern:
  existing music entry). Crossfade on zone change is a small sfx.gd addition — do it
  when the tracks exist, not before.
- **Zee voice lines:** John's **ElevenLabs free account** (~10k chars/month — the whole
  launch set is <1k chars, trivially fits). Lines: PRD §13 "Character Voice Lines" list,
  verbatim. Pick one voice with John, generate ALL lines in one sitting for consistency,
  mp3 → ogg via the converter, play via `Sfx.play()` hooks at: run start, big combo
  (≥5), boss intro card, death, revive, powerup grab. Keep them RARE (cooldown ≥20s,
  random skip 50%) — PRD says occasional, not constant.
- **SFX gaps:** spring "boing", hoverbike hum (CLAUDE.md sound pass note). ElevenLabs
  SFX generator or freesound.org CC0.

## 8. SHIP PHASE (deferred until John says go — no date pressure)
1. Jetpack: verify vs PRD §7 (state exists; confirm gate spawns + trail visual).
2. Godot Android export preset (arm64-v8a, API 26+), test APK on S24 Ultra.
3. Google Play dev account ($25) — NOT created yet, on purpose. When created:
   personal accounts must run a **closed test: 12 testers, 14 continuous days** before
   production. Plan 3–4 weeks of calendar for Google no matter what.
4. Google Play Games leaderboards + IAP gem packs (PRD §9 tiers) — needs the account.
5. Store listing: screenshots from NP_AUTO captures, feature graphic from ComfyUI,
   the game needs its REAL TITLE (Neon Possum is the studio, not the game — John decides).

## 9. PHASE CHECKLIST (definition of done)
- [ ] **P0 Zone 1 showcase:** sky.png + ≥4 facades approved, rain on, one device build John calls "studio". *(engine code: DONE 2026-07-01; art: pending ComfyUI session)*
- [ ] **P1 World:** zones 2–5 env art, boss portraits, obstacle art check against new bar.
- [ ] **P2 Cast:** all 12 + Dr. Hoodie with real sprites + 2-frame jumps.
- [ ] **P3 Sound:** 5 zone tracks + menu, Zee voice set, SFX gaps.
- [ ] **P4 Ship:** §8 complete, listed, closed test done.

## 10. SESSION PROTOCOL FOR NON-FABLE MODELS
Read `CLAUDE.md` first (it points here). Keep sessions short and single-purpose
(one zone, one character, one audio batch). Update CLAUDE.md "NEXT UP" before ending.
Don't redesign this plan — execute it. If something in here turns out to be wrong in
practice, write WHAT and WHY in CLAUDE.md and pick the nearest working alternative.
