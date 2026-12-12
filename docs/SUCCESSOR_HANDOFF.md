# SUCCESSOR HANDOFF — Neon Possum
**From:** Claude Fable 5 (access ends 2026-07-07)
**To:** Sonnet 5 / Opus 4.8 (whichever model John runs next)
**Status:** DRAFT — being built incrementally 7/3–7/7. Sections marked TODO get filled before 7/7.

Read `CLAUDE.md` first (it is the live session-state file); read this second
(it is the durable how-to). When they conflict, CLAUDE.md is newer — trust it.

---

## 1. Who you're working with

John is a **non-coder** with strong creative direction and fast art turnaround
(Gemini renders, ElevenLabs voice, ComfyUI). You do ALL implementation. He
playtests on PC + Android and gives verdicts. Address him as John.

Working rhythm that works:
- **Propose a plan, ask targeted questions, THEN build.** He will answer
  option-style questions quickly and decisively.
- **No-slop gate:** quality-check ONE asset with him before batching anything.
  He rejected an entire SD1.5 sprite batch once. Never auto-pick art for him.
- **Don't grind on what he can regenerate:** if an AI-render fix is fighting
  you, hand him a precise Gemini prompt instead ("don't run yourself into the
  ground trying to fix what I can have Gem make in a few seconds" — John).
- **NEVER DELETE OR MOVE JOHN'S FILES. This is not a style preference.**
  A previous Sonnet session deleted his organized boss art under
  assets/sprites/Enemies/ and he lost work he cannot get back (AI art is
  not reproducible — the prompts and sessions are gone). Copy-only,
  always. Deleting is allowed ONLY for files you yourself created this
  session (test frames, captures). Before overwriting a live asset, copy
  the old one into _candidates/raw/ first. When unsure, stage to
  _candidates/ and let John dispose.
- Reach him if truly blocked: cell 352-601-0676, or Home Assistant announce.

## 2. Verification discipline (this saves your context window)

- Compile check: `Godot --headless --editor --quit --path <proj>`, grep stderr
  for `SCRIPT ERROR|Parse Error|Compile Error|Failed to load script`.
  Single-file `--check-only` LIES about autoloads — don't use it.
- Visual check: `NP_AUTO=run` (or boss/select/shop) + `NP_FORCE_OBS=<id>` +
  `--write-movie <dir>/cap.png --fixed-fps 12 --quit-after 55`.
  - **mkdir the output dir first** — movie writer won't create it (exit 255,
    zero frames, no useful error).
  - Exit code 255 with frames on disk = success. Vulkan errors = harmless.
  - The autorun bot cannot dodge: expect death ~frame 40; gameplay frames are
    ~30–40. Read ONE frame (~1.5k tokens each); pick late but pre-death.
  - After replacing PNGs, run the headless editor pass once to reimport or
    captures show stale textures.
- Keep sessions short; checkpoint into CLAUDE.md "NEXT UP" before the context
  window gets heavy. That file is the resume mechanism.

## 3. Systems you will touch most

- `scripts/obstacle.gd` — one scene, many styles (sprite/beam/slick/npc/
  wall_gap/springboard) all drawn procedurally in `_draw()`. Config-driven
  from `game_config.json` `types[]`. Collision resolves ONCE in a y-window
  (1320–1640) with x-overlap re-read per frame.
  - **Lateral movers (added 7/3):** `"lateral": "cross"|"swerve"` config key.
    Cross = jaywalker (cart). Swerve = telegraphed lane hop (moto_swerve).
    Timing is seconds-to-arrival based — keep it that way, distance-based
    telegraphs break at high speed. Future "bounce" mode = rolling barrel
    (PRD §6); the match statement in `_update_lateral()` has the slot.
- `scripts/env_3d.gd` — the 3D building canyon (SubViewport). Trim-sheet
  mode is the approved look (v8). Fallbacks cascade: trim files → whole
  facades → procedural billboards. Never break the fallback chain; zones
  without art must still run.
- `scripts/perspective.gd` — TRUE pinhole projection as of 2026-07-03. One
  function, `weight(p)` = 1/distance, drives screen-y, lane convergence AND
  sprite scale. THE INVARIANT: all three share the same weight — that is
  what keeps lanes straight and spacing proportional to size. Never
  reintroduce separate easing curves per axis. Two knobs only: R_FAR
  (horizon depth) and NEAR_A (near-field apparent speed; keep < R_FAR-1).
  progress_from_screen_y intentionally returns negative p near the horizon
  (road rows beyond the spawn plane) — don't clamp it.
  **If you touch pacing, RE-DERIVE the collision window** in obstacle.gd
  (currently [1360,1610]) so the world-space band lands on the same screen
  pixels: solve Perspective.screen_y(p)=old contact band. John's #1 pillar
  is "dying always feels fair" — a hit window that fires before visual
  contact violates it instantly and he WILL catch it in one playtest.
- `scripts/perspective_floor.gd` — road/sky/sidewalks. Bands are spaced
  evenly in SCREEN-Y (not world) to kill affine warp — don't "optimize" that.
- `tools/env_pipeline/gen_env.py`, `gen_trim.py` — ComfyUI generation
  (port 8199, JuggernautXL + neon LoRA; fetch outputs via /view API).
- `tools/obstacle_pipeline/` — obstacle gen + `straighten_vehicle.py`
  (measured de-tilt for vehicle cutouts; run it on any new vehicle render
  that reads "leaning"; always crop cutouts to exact alpha bottom).

## 4. Art rules (John-approved canon)

- Rideable vehicles (car/bus/train/dumpster): rendered from slightly above,
  ROOF VISIBLE — player lands on it. Non-rideables stay level.
- Vehicle renders: straight orthographic, no lens convergence (reads as tilt
  on the flat road). If a render leans: straighten_vehicle.py first, Gemini
  regen second.
- Gameplay sprites = BACK view. Front/3-4 views are for boss cards/portraits.
- Cart pusher frames face LEFT natively; code mirrors for rightward travel.
- Palette/tone: PRD §14. NP logo Easter-egg signs on ~2/5 buildings.

## 5. Fable-endgame plan (set with John 7/3)

| Day | Work | Status |
|-----|------|--------|
| 7/3 | Bus straighten v2, lateral movers (cart cross + moto swerve) | DONE, awaiting John's PC verdict |
| 7/4 | Zone 2 (Transit Underground) env to v8 bar + hardened recipe | TODO |
| 7/5 | Boss sprite-sheet ingestion pipeline (John supplies sheets) + Commissioner polish | TODO |
| 7/6 | Zones 3–5 recipe runs + Android export smoke test | TODO |
| 7/7 | This doc finalized, CLAUDE.md pruned | TODO |

Left deliberately for YOU (successor): roster sprite slicing (recipe in
`tools/sprite_pipeline/CHARACTER_MAKING.md` — follow it, don't re-derive),
voice-line wiring (PRD §13), missions tweaks, Play Store listing mechanics,
"bounce" lateral mode, Pass B interior-mapped windows.

## 6. Zone 2–5 environment recipe — TODO (write during 7/4 build)

## 7. Boss sheet ingestion — BUILT EARLY (7/3, ComfyUI was down)

Fully live. When John drops a boss sheet:
1. `"F:\J Hayes\AI\ComfyUI\venv\Scripts\python.exe" tools/sprite_pipeline/slice_boss_sheet.py <sheet> --boss "<Folder>" --rows R --cols C [--clip telegraph|fire|strike]`
2. Headless reimport, then `NP_AUTO=boss` capture to verify.
Frames land as `jumbo_*.png` in the boss folder; boss.gd picks them up with
no code changes. Sheet spec for John lives in the tool's docstring.
Boss folders: Sentinel Prime / Transit Warden / Rat Queen / Synapsis / Apex
(all five have portrait.png fallbacks as of 7/3).
NAME CANON SETTLED 7/9-7/10: Zone 1 = **THE COMMISSIONER** (folder/code id
stays "Sentinel Prime"); Zone 2 = **TRANSIT WARDEN** (PRD's "Transit
Authority Rex" is dead; new design = male transit-cop robot, John
generating video); APEX = twin gear-maidens (canon). NOTE: Transit
Warden folder currently has NO unique art — everything in it is the
same green-haired character as Apex (John's 7/10 catch). "Transit
Inspector" folder is an unrelated Zone-2 track-enemy concept scaffold.

STAND MODE (7/9, John-approved direction — "the jumbotron box looks like
trash"): bosses with cutout flipbook frames render as GIANTS on the road;
per-boss keys in boss.gd BOSSES: stand, stand_h, feet_y, core_dx, core_yf,
no_shadow. Portrait-only bosses fall back to the jumbotron box.
Three-tool ingestion pipeline (all in tools/sprite_pipeline/):
1. `slice_boss_rows.py` — 4×4 sheet, one clip per ROW (Commissioner).
2. `slice_boss_video.py` — video → clips w/ explicit frame lists;
   bake ping-pong into looping clips (Apex).
3. `cutout_boss_frames.py` — rembg + union-bbox trim across ALL clips
   (one shared crop = stable anchor between phases).
Verify with NP_AUTO=boss NP_BOSS_ZONE=<1..5> captures.
LESSONS: beam-lit floors fool rembg (hip-crop + haze fade beats pixel
surgery); baked signage that PULSES can't be erased by static-reference
diffs — composite it consistently behind every frame instead (hue-key
pink/cyan from a wing-free source frame).
Remaining boss work: videos/sheets for TW, Rat Queen, Synapsis;
Commissioner frames are soft (2.3× upscale) — higher-res regen candidate;
add APK excludes for Enemies/*/Do not delete*/ and Enemies/*/Video/.

## 7b. John wish-list (explicitly deferred, don't lose)
- Buildings "more 3D" — Pass B interior mapping is the unblocked next lever.
- Rolling-barrel obstacle ("bounce" lateral mode).
- Front-view bus render (obstacles/53b7122f...jpg) usable for oncoming traffic.

## 8. Android export — LIVE 2026-07-03 (first APK ever produced)

One command, from the project root:
  `Godot --headless --path "F:\J Hayes\AI\NeonPossum" --export-debug "Android" "builds/neonpossum_debug.apk"`
Then copy the APK to `C:\Users\PC\CrossDevice\I'ma need bout tree fiddy\storage\Download\`
— it syncs to John's S24 Ultra Downloads for tap-to-install.
  (Device confirmed by John 2026-07-19: Galaxy S24 Ultra, matching the PRD
  tech-spec target. Earlier "S22 Ultra" here was wrong.)

Toolchain (all installed 7/3, do not reinstall):
- JDK 17: `F:\J Hayes\AI\android-tools\jdk\jdk-17.0.19+10`
- Android SDK: `C:\Users\PC\AppData\Local\Android\Sdk` (platform-tools,
  build-tools;34.0.0, licenses pre-accepted via hash files in licenses/)
- Godot 4.7 templates: `%APPDATA%\Godot\export_templates\4.7.stable\` (android only)
- Debug keystore: `%APPDATA%\Godot\keystores\debug.keystore` (pass: android)
- Paths registered in `%APPDATA%\Godot\editor_settings-4.7.tres` — an open
  editor can clobber that file on exit; re-check java_sdk_path if export
  complains.

Gotchas learned the hard way:
- NEVER exclude anything a .tscn references as ext_resource: excluding
  assets/sprites/Videos/* stripped Logo/logo_intro.ogv (main.tscn dep) and
  the app HUNG AT THE GODOT SPLASH on device (scene can't assemble, no
  error shown). Before adding excludes, grep the .tscn files for paths
  under the candidate pattern.
- export_presets.cfg exclude_filter is LOAD-BEARING: without it the APK is
  1.68 GB (all_resources packs every imported PNG in John's archive dirs —
  video-frame extractions, originals, candidates). Current excludes get it
  to ~195 MB. New archive drops in Good Guys/<char>/ subfolders need
  matching exclude patterns. all_resources itself is REQUIRED — scripts
  load textures dynamically by path, dependency-scan export would strip them.
- `renderer/rendering_method.mobile="mobile"` + `import_etc2_astc=true` in
  project.godot: Android renderer + required texture compression. Desktop
  visuals unchanged (Forward+ stays via the non-suffixed setting).
- sdkmanager license prompts don't accept piped stdin from PowerShell —
  write the license hash files directly (see licenses/ dir for the pattern).
- Package id placeholder `com.neonpossum.runner` — MUST be confirmed with
  John before the FIRST Play upload (permanent after that). Debug installs
  don't care.
- Known missing art: Good Guys/<char>/card_portrait.png files referenced by
  char_select_layer.gd don't exist (likely lost in the deletion incident) —
  cards run on fallback. res://icon.png is a quick Zee-jump crop; John will
  want a real icon before Play.
- NOT yet done for Play: release keystore + signing, Play Games leaderboards,
  IAP billing plugin, AAB (Play requires .aab not .apk), real S24U test.
