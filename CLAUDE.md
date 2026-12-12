# Neon Possum — Project Notes (for Claude)

Cyberpunk endless runner, Godot 4.7, Android, ad-free. Inspired by Subway Surfers + Minion Rush.
**"Neon Possum" is the STUDIO / parent company** (ties to the neon look), not the game's final name — multiple games will ship under it. This game needs its own title eventually.
**ComfyUI asset pipeline**: user has existing workflows + ControlNet + a CivitAI account. Plan to consolidate all workflows into `F:\J Hayes\AI\ComfyUI\workflows`. This is the sprite-sheet animation pipeline for per-character run frames. Do this when starting the animation pass (don't scatter his files mid-coding).
Owner: John (non-coder, creative direction + playtesting). Claude does all implementation.
Wife: **Zoe** — the in-game character ZOE (Character 8, always in a hoodie) is named after her.

**if any folder is named do not delete or do not do not move or any logical variation. you may copy those files but you may not move or otherwise dispose of them. 

## Session protocol — keep context lean (READ FIRST)
The recurring pain is filling the context window mid-session. No tool fixes window size — the fix is cheap resumes + frugal context. Rules for future-me:
- **This file IS the handoff.** A fresh session reads it and is up to speed. Prefer short focused sessions over marathons; restarting is cheap *because* of this file.
- **Verify with COMPILE-CHECK (text, ~free), not screenshots.** Capture at most ONE frame, only at a genuine visual milestone, and read a single frame — each image ≈1.5k tokens.
- **Targeted reads** (offset/limit or Grep). Never re-read a file you just edited — Edit already confirmed the change.
- **Filter bash output hard** — grep the result, don't dump full logs/greps into context.
- **Checkpoint before the wall:** when context feels heavy, update "NEXT UP" below + Known gaps, tell John to start a fresh session, and stop. Don't push to the limit.
- **Keep THIS file tight** — it loads every session, so it costs tokens every session. Prune as much as you add.
- **Commit to git at session end** (John 7/18). John also keeps a personal copy of the project elsewhere — that copy is HIS, never touch it.
- **History lives in docs/SESSION_HISTORY.md** — read CLAUDE.md alone to start; open history only for a specific past recipe/root-cause (see INDEX).

## CURRENT STATE — 2026-09-04 (boss alpha/crop repair + grey-sign cleanup)
ALL CHANGES UNSTAGED (John commits). Compile 0 errors. New APK:
**builds/neonpossum_v9t_bossfix_signfix.apk (260,249,269 bytes)** — debug-signed,
verified with apksigner. Android export command is DEBUG, not release:
`Godot --headless --export-debug "Android" "builds/<name>.apk"`. Release export
fails unless the release keystore is configured; debug is what prior phone-test
APKs used. Toolchain paths: SDK `C:/Users/PC/AppData/Local/Android/Sdk`, JDK
`F:/J Hayes/AI/android-tools/jdk/jdk-17.0.19+10`.

### SHIPPED THIS SESSION
- BOSS SPRITE REPAIR for all 5 bosses: backed up every `jumbo_*.png` to
  `_backup_pre_bossfix_2026-09-04/`, then repaired alpha/crop with
  `tools/sprite_pipeline/repair_boss_frames.py`.
  - Fix class: rembg/keying had made fire frames semi-transparent / holey, and
    tight alpha crops cut off arms/cannons. New script floors body-interior alpha
    using morphological closing (keeps soft edge ring) and pads canvases per boss
    while preserving stable anchor.
  - Rat Queen capture verified: body solid, beam still reads as energy, laser
    originates from her hand/body.
  - Apex capture verified: twins no longer go invisible; bodies/wings visible.
    Still a future Gemini re-shoot candidate because the source composition is
    messy, but playable now.
  - Commissioner/Sentinel: upscaled with 4x-UltraSharp via ComfyUI venv
    (`tools/sprite_pipeline/upscale_sentinel.py`) after repair; in-game capture
    now sharp/solid.
  - Warden/Synapsis received side padding so extended arms have breathing room.
- SIGN CLEANUP: backed up active signs to `assets/env/signs/_backup_pre_signfix_2026-09-04/`.
  Fixed two active grey-box offenders found by scan: `sign_box_pawn.png` and
  `sign_brand_np_gem.png` using `tools/sprite_pipeline/fix_grey_signs.py`.
  Pawn sign: grey wall + Gemini star removed. NP gem sign: grey/fog background
  removed enough for street use; possum mascot is faint but text is clean/readable.
  Zone-1 capture verified no obvious grey rectangles around signs.
- Export gotcha learned: don't use `--export-release` for phone-test APKs; it
  failed on missing release keystore and produced a non-verifying partial file.
  Correct build is `--export-debug`. `adb devices` showed no connected device, so
  direct push was not available from this session; use John's normal right-click
  / Send-to-phone path from `builds/` (not CrossDevice pipe).

### STILL OPEN / JOHN PHONE VERDICT
- Phone-test all 5 boss fights with boss picker: verify no cropped hands/arms,
  no transparent torso holes, and laser timing/origin feels attached to the pose.
- Apex should still be re-shot in Gemini later for best quality (hybrid plan),
  then wire in the new art.
- Oil slick still deferred by John; punch-target art upgrade and electric-gate
  full-art keying still open from prior handoff.

## PRIOR STATE — 2026-07-30 LATE (punch-list session 2: 8 items shipped)
Continuation of the 7/30 session below on John's second account. ALL CHANGES
UNSTAGED (John commits). Compile 0 errors throughout.

### SHIPPED (capture-verified unless noted)
- "?" GATE VERIFIED (item 5 done): renders as a bobbing gold "?" with the
  powerup label above it. NEW DEBUG HOOK `NP_GATE_SOON=1` = first gate spawns
  ~immediately (the handoff's requested spawn-a-gate-now hook).
- ZONE JUMP (John's ask): menu now has a Z1-Z5 button row (below MISSIONS) —
  one tap starts a run AT that zone. Jump runs are TEST RUNS: no milestones/
  achievements/run-recording (jumped distance would cheat John's real save).
  Retry keeps the zone; normal START clears it (_pending_zone in main.gd).
  Also NEW: `NP_AUTO=menu` captures the menu headlessly.
- APK: **builds/neonpossum_v9r_leanzones.apk (268,725,369 bytes) — newest,
  install this**; = v9q + the round-2 fixes below. (v9q_punchlist,
  268,721,273 bytes, is the previous one.)
  ⚠ **DO NOT USE THE CROSSDEVICE FOLDER FOR APKs — IT IS DEAD.** 7/27 a
  455MB APK landed at 154MB; 7/30 this 257MB one landed at **3MB**. Copying
  to the pipe LOOKS fine PC-side (full size on disk) and still truncates in
  flight. New protocol: export to builds/, tell John the path + exact size,
  JOHN sends it (right-click → Send to phone, or his Google Drive). Stale
  APKs still sitting in the pipe folder: v9o_signpass2, v9o_slim, v9p_
  zonejump, v9q_punchlist — John's call whether to clear them.
- BOSS LASERS (item 11 done, ALL 5 verified): ROOT CAUSE was Z-ORDER, not
  offsets — beams/flares drew in boss.gd `_draw()` which renders BELOW the
  child boss_sprite, so the first ~200px of beam + the whole muzzle flare
  hid BEHIND the body art and the beam surfaced at her hip = "fires from
  thin air". Fix: `_fx` overlay child (added after boss_sprite) now draws
  telegraph rails, core glow, beams, salvo orbs, counter-bolt ABOVE the art
  (same child-above-parent rule as the 7/20 jetpack fix). Offsets ALSO
  recalibrated from the fire art (contact-sheet + grid recipe): Sentinel
  .13/.39, Warden .44/.33 (was aiming at fist EDGE), RatQ .35/.30, Synapsis
  .10/.27 + NEW `core_cxf_fire` 0.15 (her fire art sits RIGHT of canvas
  center — symmetric ±dx alone can't reach it), Apex .25/.22 cxf -0.05
  (twins hold cannons inboard). NEW HOOK `NP_DEBUG_CORE=1` prints origin
  geometry during FIRE.
- OIL SLICK (item 10 done): near-black iridescent puddle, oil-rainbow rim
  rings, pink/cyan/violet sign-reflection smears; pink leading-edge bar +
  cool wet rim keep the slide telegraph. Green circle gone.
- BOSS PUNCH ORB (item 12 done): salvo projectile = spinning neon GEAR
  (dark cog, pink-lit teeth, glowing core ring, white hub — the bosses'
  gear-core motif); chest orbit orbs match. ⚠ In-game salvo never triggered
  in headless captures (bot doesn't dodge → no cycles) — geometry verified
  via mock render; John eyeballs on phone.
- ELECTRIC GATES (item 6 done, procedural pass): animated dancing arcs
  (pink+cyan), 0.9s white snap-flash, endpoint spark bursts layered over
  the static cable band. JOHN'S SHEETS FOUND for a future full-art pass:
  obstacles/74da6aa2*.jpg (lightning-curtain gate) + ece5307a*.jpg (labeled
  ACTIVE IDLE/SLIDE UNDER/JUMP OVER) — both bake a FAKE CHECKERBOARD bg,
  need a real keying job, logged not attempted.
- PUNT LAUNCH (item 9 done): shared `_punt_state()` in obstacle.gd — punched
  targets rocket up-and-away with spin + impact squash + 6-ray spark burst
  (replaces tip-over-and-fade). Applied to goblin NPCs (sprite + capsule
  fallback) AND the cart. NEW HOOK `NP_FORCE_LANE=<0|1|2>` pins spawn lane
  (bot never changes lanes — only way to capture contact visuals).
- SPRINGBOARD BY HOLES (item 8 done): wall_gap's safe-lane spring was the
  last neon-coil holdout — now uses the real springboard.png ramp art
  (same loader as the standalone obstacle). Chevron telegraph kept.
- APK DIET HARDENED: exclude_filter gained assets/env/Gates/*,
  assets/env/*/_backup_*/*, assets/sprites/*/_backup_*/*, buggy video/*,
  obstacles/*.mp4, cap_*.png/wav + sheet/zoom/fire_check patterns. Root
  cause of a 373MB → 255MB diet: Gates video (91MB), 7/30 backups, John's
  buggy drop (50MB), stray capture frames/wavs Godot had imported.
  cap_bus.wav (0-byte capture stray) deleted. ⚠ LESSON: movie-writer
  captures in project root get IMPORTED by the next editor scan and can
  leak into the APK — delete BOTH png and wav after every capture run.

- BUGGY SHIPPED (item 4 done, capture-verified): 6-frame walk cycle cut
  from John's obstacles/"buggy video" frames (1,5,9,13,17,21 — stride ≈24
  frames; analyze's period-4 was the known repeated-number noise, eyeball
  the contact sheet), rembg via cut_run_frames.py, night-graded (0.62 gain,
  cool shift, saturated bags protected at 0.75), installed OVER
  cart_pusher_01..06 (originals in obstacles/_backup_pre_buggy_2026-07-30/).
  Zero code changes — the cart anim pool picked them up.

### ROUND 2 (John's v9q phone verdict — all shipped, compile 0 errors)
- ARCADE LEAN was "leaning back". ROOT CAUSE: the art + slice order were
  CORRECT (John's sheet literally reads "REAR VIEW LEANING SEQUENCE, FROM
  STANDING TO PARALLEL") — but PARALLEL IS TOO FAR. By cells 9-10 the
  cabinet is flat enough that the camera sees its TOP face instead of the
  back panel, which reads as fallen-over. And the lean completes in <1s
  (600 speed / 55 BALL_FRAME_DIST ≈ 11fps), so that flat pose is on screen
  for ~90% of the 4s ball. FIX: new `player.PLOW_HOLD_FRAME = 8` clamps the
  hold to a hard forward pitch that still shows the rear panel + cables.
  ⚠ ONE KNOB — nudge 6-10 to taste. If John still reads it as backward the
  real fix is new art (he has Gemini): ask for a lean that keeps the BACK
  PANEL square to camera the whole way.
- ZONE JUMP REBUILT: v1's "Z1..Z5" chip row at the menu bottom was
  undiscoverable — John asked for the feature again after it shipped.
  LESSON: a dev shortcut he can't find doesn't exist. Now a wide
  "▼ ZONE JUMP" button (below MISSIONS) opens a named picker panel
  ("1 · NEON CITY" … ) styled like the boss picker but with a dark backing
  panel so it's legible over the hero art. Boss/zone pickers close each
  other and both reset closed in _show_menu. NEW HOOK: `NP_AUTO=menu
  NP_PICKER=zone|boss` opens a picker for headless capture.
- GATE PLACEMENT (John: "don't end up directly under or behind something").
  ROOT CAUSE: gates and obstacles BOTH spawn at y=-100 and ride the same
  world speed, so a gate that randomly picked an occupied lane stayed
  behind that obstacle the entire way down. Fixed BOTH directions:
  `gate_spawner._pick_clear_lane()` scores lanes by nearest-obstacle depth
  (2-lane occluders weighted +1.0 = never share) and
  `obstacle_spawner._avoid_live_gate()` shifts a new obstacle's lane block
  off a gate already in flight (gameplay wins if no alternative exists).
- "?" SPIN slowed 14 → 9 fps (gate.gd). John approved the electrified gates.
- ZONE 3 NAME: game_config.json still said "Sewer Network"; renamed to
  STEEL CANYON to match PRD + CLAUDE.md canon (sewers are a future zone).
- BOSS FIGHT button is DEV-ONLY and gets removed before any public push
  (John 7/30) — same for ZONE JUMP.

### STILL OPEN
- (9b) Punch-target ART upgrade ("3D or better") — punt anim shipped, the
  target art itself untouched.
- Electric-gate FULL ART pass from John's two sheets (keying job).
- John's phone verdicts: zones 2-5, "?" gate, gear, slick, springboard,
  laser origins, zone-jump row.

## PRIOR STATE — 2026-07-30 (zones 2-5 detail pass + punch-list start)
John's brief: zone 1 got the 7/27 Sign Pass treatment, "the rest look like
throw up, straight out of 1984" — bring zones 2-5 to the same bar. Plus a
13-item punch list (below). Session ended on usage; John moved to his other
account. ALL CHANGES UNSTAGED, compile-check 0 errors, capture-verified
except where noted.

### ROOT CAUSE of the zone gap (important — don't re-derive)
The 7/27 Sign Pass's six levers live in `env_3d.gd` and are GLOBAL: perp
signs, streetlights, catenary cables, props, haze/desat shader all already
fired in every zone. What zones 2-5 were missing is the PER-ZONE half —
trim sheets + road texture. Zone 4 had NO trim sheets at all (whole-facade
mode = the flat "1984" walls); zone 2's were the 7/2 Pass-C originals that
zone 1 already retired; zone 2's road.png was an all-yellow cobble tile that
tinted the entire frame ("the level where everything is yellow").

### SHIPPED THIS SESSION
- TRIM SHEETS regenerated + installed for zones 2, 3, 4, 5 via
  `gen_trim.py --zone N` (recipe unchanged). ZONE 4 + 5 PROMPTS ARE NEW —
  added to gen_trim.py ZONES dict (4 = corporate curtain wall / glass tower,
  5 = rooftop mechanical penthouse). Old sheets backed up FIRST this time
  (rule held): `zone{2,3}/_backup_pre_trim_swap_2026-07-30/`. Zone 3's old
  street_03 left in rotation; zone 5 street trims are v3 (see gotcha).
- ROADS: zone 2 regenerated (old yellow tile backed up to
  `zone2/_backup_pre_road_swap_2026-07-30/`) and zone 4 created from scratch
  (it had none). Both brightness-matched to zone 1's mean-86 reference
  (z2 → 84.5, z4 → 77.4 — corporate floor kept glossier/darker on purpose).
- PROMPT GOTCHAS LOGGED IN THE SCRIPTS (same failure class as zone 3's lava
  road and zone 5's purple brick): the neon LoRA hijacks the palette when
  the prompt names neon colors. Zone 5 street v1 = AC units on a solid PINK
  daylight background, all 4 seeds. v2 fixed the palette but gave angled
  pipe beds because "rooftop mechanical wall" is a weak architectural
  concept. v3 works: call it a BUILDING WALL ("mechanical penthouse") with
  kit mounted ON it, exactly like zone 1/3's storefront language.
- PUNCH LIST items done (John's numbering):
  (1) ARCADE KID LEAN — the plow restyle was wired 7/27 but
      `_update_sprite` forced `target_h = VIS_H_BALL` on his full-body lean
      art, so he SHRANK instead of leaning. Plow chars now render at
      VIS_H_STAND; the lean art itself does the lowering.
  (2) MOTORCYCLE — `weight` 2→0 on `moto` + `moto_swerve` in
      game_config.json (spawner skips zero-weight). Per John: bring it back
      when he shoots an orbit video (rear+side) for the real 3D box recipe.
      Nothing deleted — flip the weights back to restore.
  (3) JETPACK OFF-CENTER — `jetpack_ride.png` had ~170px of empty alpha on
      the LEFT (the pack sat in the right half of its own canvas), so
      centering it on the player put it off her shoulder. Re-cropped to the
      true alpha bbox (346×256 → 174×218); backup in
      `assets/sprites/rides/_backup_pre_center_2026-07-30/`. Draw code
      untouched — it was always centering correctly on a bad canvas.
  (7) HOLE SHADING — `_draw_wall_gap` was a flat murk polygon. Now draws a
      real pit: 5 tapered bands of lit far inner wall falling into murk,
      2 striation lines, a black floor pool, and a hard shadow tucked under
      the near lip. Zone-keyed colors (PIT_MURK/PIT_RIM) unchanged.
- (5) "?" GATES — ⚠ CODE COMPLETE, VISUALLY UNVERIFIED. 12 frames cut from
  John's `assets/env/Gates/Video` → `assets/sprites/gates/q_01..12.png`
  (sat+value key off the flat grey bg, scipy blob filter drops the
  watermark star, alpha gamma 1.6 kills the halo, union-bbox anchored,
  symmetric x-crop keeps it on its rotation axis, capped 480px).
  `gate.gd._draw()` now early-returns a bobbing ping-ponged "?" with a
  radial gold halo; the old neon portal survives as the fallback if the
  frames are missing. IDENTICAL for every powerup per John (mystery-box
  read); powerup TEXT LABELS STAY for now — he wants them retired later,
  across everything, as one job.
  ⚠ NEXT SESSION: capture-verify this first. NP_FORCE_GATE only ACTIVATES
  the powerup, it does NOT spawn visible gate art, and the NP_AUTO bot dies
  around frame 55-60 before a gate spawns naturally — so a normal capture
  won't catch one. Add a debug spawn-a-gate-now hook, or temporarily raise
  gate frequency in gate_spawner.gd for the capture.

### STILL OPEN from John's 7/30 punch list (nothing started)
  (4) Homeless-man-with-buggy obstacle reads like a black-and-white
      newspaper flipbook — replace (John has the art plan).
  (6) Electrified slide-under gates still unanimated; sprite sheets exist.
  (8) Springs next to the holes need swapping for the solution John already
      gave (springboard ref from 7/20, still unbuilt).
  (9) Punch targets need to be 3D/better AND need a better death animation
      than tip-over-and-rotate. The animation is a design conversation, not
      just art.
  (10) Slick is still a green circle with green lines. DECIDED with John:
      oil slick with neon reflection (dark iridescent puddle mirroring the
      pink/cyan signs). The `_draw_puddle_streaks` code from Sign Pass is
      the head start.
  (11) Boss lasers STILL spawn off-body. The 7/20 fix added
      `core_dx_fire`/`core_yf_fire` per boss measured against the fire
      pose — evidently still wrong or not applying. Re-measure against
      actual capture frames, don't trust the stored numbers.
  (12) Boss punch-target is still a plain yellow orb — needs a real visual.
  (13) = the zone work above (2 and 3 done this session; John should judge
      4 and 5 on the phone).

## PRIOR STATE — 2026-07-27 (shadow overhaul + Apex unwinnable fix)
- ★ SIGN PASS 2 — 7/27 late-2 (John on pass 1: "signs still blurry,
  1996→2002"; target = inspo frame_0001 "2008"). BLUR ROOT CAUSE: sign
  crops were 134-704px cut from soft 720p video frames, stretched over
  150-460 world units = 3-4× upscale of soft art (the viewport fix exposed
  it). SHIPPED:
  (a) 3 brand signs upscaled (4x-UltraSharp via spandrel in the ComfyUI
      venv, CPU) → 1176-1400px, luma-key alpha re-derived (ramp 60→150);
      originals in signs/_backup_pre_upscale_2026-07-27/.
  (b) ★ NEW SIGN PIPELINE (John 7/27: "unfuck them all like that"): John
      shoots sign renders in GEMINI PRO → Claude crops sign+bracket
      (exclude floor glow + watermark star), luma-keys (same 60→150 ramp),
      caps height ≤1200px, saves sign_<name>.png, ADDS to SIGN_PERP_NAMES.
      FULL BATCH WIRED same night (John shot all 9 prompts in ~25 min):
      perp pool = ban_kanji_soap, ban_ramen, ban_izakaya, box_denki1/2,
      box_pawn, box_noodle, box_lounge; flush adds brand_np_gem +
      brand_possum_gem. All 6 old blurry generics RETIRED from
      SIGN_PERP_NAMES (files left on disk). Batch recipe
      (scratch cut_sign_batch.py): largest bright connected blob (luma>110,
      51px dilate) auto-crops and auto-drops the watermark star; TWO
      stragglers needed hands: light-grey studio wall defeats the luma key
      → DIFFERENCE MATTE vs sampled wall color (ramen); sign shot inside a
      street scene needs a manual crop box (denki1). John's raw jpgs live
      in signs/ (copy-only rule; add raws to APK-diet exclusions). ⚠
      ban_kanji_soap katakana reads "Soapland" (a brothel type) — John
      informed, his call. TELL JOHN for future shoots: dark/black
      backgrounds, no street scenes behind the sign.
  (c) LEVER 6 SHIPPED (procedural, zero gen): curb streetlights = crossed-
      ribbon poles at world |x|=405 (setback cancelled, 0.85/building,
      children of buildings so they recycle) + drooping arm + additive
      billboard glow head (GradientTexture2D radial, 70% warm/30% cool,
      deliberately NO fog — lights punch through haze like the inspo);
      catenary cable spans (2-3 sagging near-black ribbons y 760-1060,
      wall-to-wall, own _cables[] recycle in _process); NEW
      assets/shaders/env_flat.gdshader = unshaded vertex-color + the
      building fog ramp (poles/cables grey out with distance). Yellow
      painted edge lines just inside both curbs (perspective_floor.gd,
      road-paint yellow, alpha 0.50 — inspo's palette breaker).
  Compile 0 errors, capture-verified. SOAPLAND SIGN = CANON (John 7/27:
  "keep it, not a game for children" — and Google Play is now a MAYBE,
  the game is for himself first; don't design around Play policy).
  APK IN PHONE DOWNLOADS: neonpossum_v9o_signpass2.apk (delete v9n) —
  ⚠ 455MB vs v9n's 238: new art drops since 7/20 leaked past the export
  excludes (env zone2/3 full-res, new char folders, Good Guys/*/Video/*
  frames not excluded) — diet chip spawned; signs/*.jpg + Gemini raws +
  zone1/signs _backup_* WERE added to exclude_filter this session.
  REMAINING vs inspo: walls still lavender vs the reference's charcoal
  (knobs: shader desat 0.25, wall tint 0.62-0.84) — awaiting John's
  phone verdict; graffiti-shutter storefront trims still deferred.
- SHADOWS ("circles under busses/dumpsters/everything look shit" — John):
  root cause was TWO stacked sins: (a) the universal contact shadow was a
  hard-edged draw_circle ellipse at 1.7× obstacle width; (b) it draws in
  the 2D gameplay canvas which sits ABOVE the env_3d viewport, so on
  mesh3d vehicles the "shadow" painted ON TOP of the box (visible through
  the bus). FIX: obstacle.shadow_tex() = shared procedural radial
  GradientTexture2D blob (no import needed). 2D obstacles + gates use it
  footprint-sized (hw*1.05) w/ alpha synced to spawn fade (shadows used to
  arrive at the horizon before their body); mesh3d vehicles get NO 2D
  shadow — env_3d._blob_shadow() adds a flat ground quad inside the 3D
  scene per vehicle (depth-occluded by its own body = physically can't
  see it through the vehicle; exempt from the occluder dither loop).
  Duplicate 2nd ellipse under rideable sprites removed. Verified: compile
  0 errors + NP_FORCE_OBS=bus capture (clean, no discs).
- APEX BOSS UNWINNABLE (John: "hits all 3 lanes at once which kills you"):
  _pick_lanes zone-5 branch INTENTIONALLY returned all 3 lanes when
  enraged (hp≤half) — but lasers are lane-dodge-only (_resolve_laser) and
  enraged lasers burn 2 hearts = guaranteed unavoidable hit. Now capped
  at 2 lanes ALWAYS; same latent trap hardened in Synapsis's rotation
  (had [0,1,2] entry saved only by n never exceeding 2). RULE (PRD §11):
  every volley must leave a safe lane; difficulty = telegraph brevity,
  not lane denial. Apex animation polish = separate later item (John).
  FUTURE (John 7/27, Sonnet job): 3-lane volleys are ALLOWED if a
  survival route exists (e.g. a jumpable/slideable laser height, or a
  telegraphed gap window) — design it once for Apex, then roll the
  pattern to ALL 5 bosses under lead-session direction. Cap-at-2 is the
  stopgap until then.
- CAPTURE GOTCHA: pass NP_AUTO/NP_FORCE_OBS via bash env-prefix syntax
  (NP_AUTO=run ... godot); a PowerShell $env: attempt this session
  silently failed to reach Godot. All changes unstaged (John commits).
- BUILDINGS PS1-LOOK ("pixelated and blocky… it's 2026") — ROOT CAUSE
  FOUND + fixed 7/27: env_3d SubViewport rendered at 540×960
  (stretch_shrink=2) — the ONLY half-res element on screen (2D renders
  native under canvas_items stretch), upscaled ~3× on the S24U with zero
  AA. FIXED: stretch_shrink=1 + msaa_3d=4X (scene is unshaded quads =
  cheap; capture verified visibly sharper even downsampled). Facade art
  itself is fine (832×1216, mipmapped, aniso filtering in shader).
  ZONE 1 TRIM REFRESH INSTALLED 7/27 (John's picks: street A+D, upper
  A+C from a fresh gen_trim.py --zone 1 batch; CKPT path fixed to
  SDXL\GENERIC\ — same 7/17-reorg fix gen_env.py had). CORRECTION: zone
  1 already HAD trim sheets (7/2 Pass C originals — "PS1" verdict was
  partly ON them); new winners overwrote trim_street_01/02 +
  trim_upper_01/02. ⚠ INCIDENT: overwrite happened BEFORE backing up
  (rule slip — a truncated ls hid the existing files). RECOVERED all 4
  originals at full res from .godot/imported ctex cache (lossless
  imports embed a WebP — scratch ctex_extract.py recipe, reusable) →
  assets/env/zone1/_backup_pre_trim_swap_2026-07-27/ along with copies
  of the surviving 03s. OLD 03 SHEETS STILL IN ROTATION (mixed with new
  01/02) — John judging from capture; rotate out (backup first!) if he
  calls the old look. Zones 4+5 trim gen = Sonnet agents, same recipe,
  verify NP_AUTO=run NP_ZONE=<n>.
- INSPO DROP (John 7/27, unmined): F:\J Hayes\AI\NeonPossum\inspo\ —
  subfolders Glass, hoverbike, jetpack (ride-visual refs → backlog 13),
  Motorcycle n buggy, npc, skies, Traffic light n turnstyle, city alone
  (+2 loose imgs). NEXT SESSION: mine these for the hoverbike/jetpack
  polish pass and remaining obstacle art.
- ★ SIGN PASS — ALL 5 LEVERS SHIPPED 7/27 late (capture-verified vs
  frame_0001 side-by-side; awaiting John's phone verdict):
  (1) SIGNS: 9 faces cropped from inspo city-alone frames 0001+0060 →
      assets/env/signs/ (LUMA-KEY beat rembg for tube neon: alpha from
      brightness, ramp 60→150). env_3d: _make_perp_sign = hanging quad
      spanning FROM wall face outward (zero standoff = no 7/16 float
      read), shuffle-bag texture pick (uniform random clustered — six
      orange banners in a row), 1-3/building; flush _make_sign now
      pulls brand_possum/script/possumbox + NP logo pool.
  (2) PALETTE: glow_strength upper 0.40 / street 0.70 / facade 0.55,
      wall tint 0.62-0.84 (was 0.80-1.0).
  (3) PROPS: _make_prop cross-quad billboards at wall base ≤40u proud;
      hydrant crop + cone/trashcan REFERENCING obstacle art read-only.
      (rembg DESTROYED small low-contrast props: cone/AC/trashbags
      failed; hydrant survived. Reuse existing cut art instead.)
  (4) WET ROAD: zone1 road.png brightened mean 59→87 (backup at
      _backup_pre_trim_swap_2026-07-27/road_pre_brighten*, inspo road
      mean=101 target); _draw_crosswalks zebra every 2600u;
      _draw_puddle_streaks 14 pink/cyan smears; plate modulate floor
      0.35→0.50; synthwave dim 0.35→0.18, curb rays 0.55→0.38 (lane
      dashes + jump line untouched — gameplay).
  (5) HAZE: env_building.gdshader base desat 0.25 + f*0.55 (neon mask
      protected ×0.7) — walls grey out with distance AND lose the
      all-lavender near read.
  TUNING KNOBS if John wants more/less: desat base 0.25, glow trio,
  road.png gamma, dim 0.18, sign density (depth/420, 75% roll).
  NEXT ART GAP vs inspo: street-level trims (inspo has graffiti
  shutters + warm-lit storefronts; ours are magenta neon storefronts) =
  future trim gen, John's call. Possible lever 6: overhead catenary
  cables + streetlight dots.
- NEW CAST DROP (7/22-27): ~35 new character folders in Good Guys/, 1-2
  imgs each, PLAYABLE eventually but NOT a priority (John 7/27) — only
  Arcade Token Kid + Gemma have videos. GEMMA WIRED IN 7/27 (quality-gate
  char, full pipeline): video was pre-framed in Gemma/Video/, cut_run_
  frames.py analyze suggested a bogus period-4 (noise) — real stride =
  the SECONDARY lag dip (~25f); cut frames 86-108 → run_01..08 + copied
  card_portrait.jpg (copy-only, folder has a do-not-move marker), added
  to player.CHAR_SPRITE_FOLDERS + char_select ROSTER (15th card, no
  mechanical perk = balanced; text "Prototype: perfectly balanced").
  Capture-verified in-game. Arcade Token Kid = next video char, same
  recipe. LESSON: never trust analyze's primary lag if the suggestion
  repeats frame numbers — check the secondary dip.
  ARCADE TOKEN KID WIRED IN 7/27 (id "arcade", card "TOKEN KID", 16th):
  rusty arcade-cabinet bot on TANK TREADS. v1 shipped front-view (his
  first video had no back shot) → John re-shot SAME NIGHT: new rear-view
  video frames + 2 rear-view LEAN sprite sheets in his folder. Run
  frames re-cut from rear video (f100-121; old fronts auto-backed-up in
  _pre_cut_backup). BALL RESTYLE per John ("leans forward and runs
  through things"): player.ROLL_STYLE={"arcade":"plow"} + his 10-cell
  lean sheet (bdbec26f…, the rust-brown one matching the video; the
  other sheet 9805ea7a is an unused alt look) sliced → ball_01..10.png
  — in BALL/SLIDE the anim PROGRESSES standing→parallel and HOLDS
  (clamped, no cycle; _ball_rot resets on ball/slide entry so he
  re-leans each time). Ball-frame loader cap raised 8→12. Mechanics
  untouched. Capture-verified: full-parallel plow, rear view. SHEET
  RECIPE (reusable): scratch slice_grid PIL crop (fractional cells,
  skip title/number gutters) → cut_run_frames.py cut on the cells =
  rembg + union-bbox anchoring for free. CHAR SELECT now auto-shrinks card height when
  rows > 5 (_card_h; 16 cards = 6 rows fit above RUN, verified). Perk
  texts must stay SHORT — long ones clip at shrunken card height.
  GEMMA FOLLOW-UPS (John 7/27): ball now chrome silver (BALL_COLORS
  entry; capture-verified). JUMP FALLBACK REWRITTEN: final/jump.png is
  a bad photo-Zee render John banned from ALL use — chars without their
  own jump.png now jump with their own mid-stride run frame (shared
  photo only if a char has zero run art). Slide fallback (final/
  slide.png) left as-is — not flagged; same treatment available if it
  bugs him.

## PRIOR STATE — 2026-07-20 (fable wall recovery + 3 bugfixes)
- APK in phone Downloads: **neonpossum_v9n_fixes.apk** — INSTALL THIS
  (delete v9m and older). Fable hit its usage wall mid-session 7/20 (was
  cutting the Gemini rear-view hoverbike into the ride sprite); verified NO
  damage on resume — player.gd hoverbike scale/pos edit was small and clean,
  compile-checked 0 errors, no Godot process left hung. Repo still has a
  large pile of uncommitted/untracked changes accumulated across sessions
  (asset reorg, art drops) — not new damage, just needs a commit soon.
  Then fixed 3 of John's 7/20 punch-list items (agents, code-only, no new
  art): (1) DUMPSTER BLACK BOX — env_3d.gd `_veh_box()` was stacking a
  redundant top-down roof quad on top of art that already bakes in the
  closed lid; set `"top": ""` for dumpster (same convention as cone).
  (2) BUS SEE-THROUGH — occluder-fade in env_3d.gd let dither opacity hit
  0% (fully invisible) at close camera range instead of the intended ~45%
  floor, and armed slightly early (p>0.84 vs documented 0.86); fixed both
  (`distance_fade_min_distance` → -3000.0 caps discard ~45%, threshold →
  0.86). (3) BOSS LASERS FROM THIN AIR (all 5, not just Apex) — same bug
  class as the 7/16 Apex fix: `core_dx`/`core_yf` in boss.gd was calibrated
  against each boss's IDLE pose, but Phase.FIRE swaps to a different
  `jumbo_fire_NN` sprite (different silhouette) — beam spawned next to the
  new pose, not on it. Added `core_dx_fire`/`core_yf_fire` overrides (used
  only during Phase.FIRE) measured against each boss's real fire art:
  Sentinel Prime 0.16/0.31, Transit Warden 0.84/0.34, Rat Queen 0.35/0.28,
  Synapsis 0.20/0.30 (Apex untouched, already fire-calibrated). All 3
  fixes: compile-check clean, verified via capture frames, unstaged (John
  commits). STRAY FILE noted: `cap_bus.wav`(+.import) sits in project ROOT,
  unreferenced by any script/scene — harmless leftover capture artifact,
  caused one non-fatal "can't open sample" export warning; left alone
  pending John's call (not under his organized asset trees, so likely fine
  to delete, but didn't touch it).
  STILL OPEN from John's 7/20 punch list (deferred, needs separate session):
  Zee's jump animation shows wrong hair + a stop-motion glitch on landing
  (different img-gen source got mixed in — likely wrong-frame-picked bug,
  not necessarily new art, needs investigation); hoverbike still needs a
  visual polish pass (John: "still looks like ass") — fable's scale/pos
  tweak (170px width, y-offset 36) is in but unverified visually; hole
  obstacle → replace with a springboard (real high-jump elastic board ref,
  9 springs, 60x120cm) — ART DEFERRED TO WEDNESDAY (John, weekly usage
  limit at 76%), prompt given in chat 7/20, John will source via Gemini/
  perchance and hand off images next session.
- PRE-7/20 STATE (still true): REAL RIDE VISUALS from John's 7/20 Gemini sheets:
  hoverbike under Zee + jetpack ON her back (key lesson: worn/ridden gear
  must render on a Sprite2D child ABOVE player_sprite — the _draw layer
  is BEHIND children, first attempt hid the pack; flames/pad-glow stay in
  _draw so they trail behind her). NP_FORCE_GATE=<id> + NP_AUTO=run now
  auto-fires that powerup 2s in (deterministic ride captures). Also:
  npc_08 trash panda + npc_09 courier bot in the punch pool; zone4
  corporate-skyline + zone5 purple-storm sky.png installed. PENDING:
  John's perchance batch (6 prompts × 32 imgs) still rendering — likely
  outfit/NPC/variant fodder next session; Zee seated-on-bike pose art
  would upgrade the hoverbike read (she stands atop it, v1 accepted). From John's 7/20 Gemini drops (inspo/Motorcycle
  n buggy, Traffic light n turnstyle, Glass — mp4+frames each): moto re-
  shot rear+side + thin mesh3d box; CART re-shot (junk cart w/ pink
  underglow; old art in _backup_pre_artpass); NEW obstacles turnstile
  (z2 jump), signal_light (z2 slide — hanging-light composition: light
  head top of a tall mostly-transparent canvas + cable, feet-anchored so
  it visually hangs), glass_wall (z4 jump, translucent geometric alpha —
  rembg would eat glass). rembg u2net via uv NEEDS numba>=0.59 pin.
  NEXT SESSION (John): hoverbike + jetpack RIDE visuals ("not shit" —
  his words); economy value-cut decision; perchance.org/ai-text-to-image
  -generator in Chrome = unlimited free gens (his original char source),
  Gemini in Chrome OK to use but $20/mo = limited. v9j's ghost STILL made glass boxes (John 7/20
  screenshot: dumpster) — ROOT CAUSE: ANY GeometryInstance3D.transparency
  blend kills per-face depth sorting on a box = every face shows through.
  FIX: DISTANCE_FADE_PIXEL_DITHER baked into TALL vehicles' materials
  (bus/train only; fade band 2400→800 cam-distance; ridden bus disables
  it, restores on hop-off); low vehicles NEVER fade. transparency now =
  spawn emergence only. ALSO in v9k: John's zone 4/5 picks installed
  (zone4 facade_01-05, zone5 facade_01-06 + concrete road, verified
  zone-4 capture = blue-glass canyon), death screen LIFETIME+HIGH SCORE
  line (save_data.total_distance new), economy recalibrated 56◈/1000ft
  (docs/ECONOMY_NOTES header — gem VALUES may need a ~3x cut, John's
  call). Awaiting John's Gemini orbit vids: moto/cart/turnstile/
  signal_light/glass_wall (prompts given in chat 7/20). John 7/20 (Godot editor screenshots): "still boxes on
  top of the car/dumpster… busses look transparent." THREE fixes:
  (1) the v9i "lit rim" outlines READ AS wireframe glass boxes — rims
  de-glowed (LESSON: roofs = plain lit metal, mid tones, NO outlines);
  (2) car was a full-height slab → _veh_box() UV-cropped segments: low
  body + raised cabin, same textures (any spec can add "body_h"+"cabin");
  (3) "transparent" bus = flank too dark to see at night (+55%) AND real
  occlusion of Zee → standard occluder-fade: vehicles ghost to ~45% past
  p=0.86 (never earlier — dodge reads stay solid), ridden vehicle exempt.
  Camera NOT raised (2D/3D calibration is load-bearing; ghost is the
  genre-correct fix per occluder-fader pattern). = v9g (all-3D obstacles + MUSIC/SFX sliders, backlog #4
  DONE) + APK DIET: 274→238MB by excluding unreferenced source drops
  (root _candidates/ 12MB, Good Guys download*/Gemini_Generated* raws,
  obstacles download*). The 4 chars whose card portraits WERE raw
  "download (N).jpeg" (NOVA/RIX/KANE/ECHO) now use COPIES at
  <Char>/card_portrait.jpeg — originals untouched. Verified: 14-card
  select capture clean. Remaining fat = legit art (28MB run frames,
  38MB env trims/facades, boss stills) → needs import-compression pass
  (quality call = John) or Play Asset Delivery for the Play AAB (~200MB
  base cap).
  v9e fixed the "shadow then they appear" pop-in (env_3d camera far was
  6000, spawn depth is ~12005 — meshes were frustum-culled; far now 13500,
  which also un-clipped the back half of the 3D building street). John
  approved v9e look → "every obstacle should be 3d!" → v9f converts car/
  car_oncoming, dumpster, cone, trashcan, barrier to mesh3d boxes (bus
  recipe). Car+dumpster sides/tops are AUTHORED PIL textures (no flank
  exists in the Gemini vids — car is dead-on rear in every frame);
  cone/trashcan reuse rear art as sides (symmetric); barrier skips side
  faces ("" in VEH_SPECS = face skipped). NEW-TEXTURE GOTCHA: run
  headless --editor --quit to IMPORT fresh PNGs before a movie capture,
  else the quad renders WHITE (no albedo).
  STILL 2D: cart (pusher anim), moto/moto_swerve (too thin for a box —
  needs crossed-quad or real side art), train (zone 2, needs side/top).
  New since v9c: **3D BUSES** (real geometry via env_3d vehicle proxies —
  Opus built the box rig in an UNLOGGED 7/19 session, this session added
  real side/top textures from John's Gemini frames + horizon fade-in so
  they emerge instead of popping), HEART REGEN (2,500 ft no-hit → +1 ♥,
  config player.heart_regen_ft, anchor resets on shield hits too), UNPAUSE
  3-2-1 countdown, HAPTICS (hit/near-miss/meter-full + menu toggle),
  char-select debug banner removed. Full recipe: SESSION_HISTORY 7/19.
- AWAITING JOHN (v9d): 3D bus verdict (esp. flank close-up + far emergence),
  regen difficulty, countdown feel, haptic strengths — PLUS still-open v9c
  items: gem pickup feel, cart feel, meter fill rate, LOCAL BESTS list.
- Music: DONE — his 3 Suno tracks cycle in-game; generate nothing.
- Zone 3 canon: STEEL CANYON (sewers shelved = future zone). Zones 4-5 env
  art not started (recipe: zone-2 entry in SESSION_HISTORY + playbook).
- Headless captures on PC claim milestones into the PC-side save (phone save
  separate); delete user://neonpossum_save.json on PC for clean-slate tests.
- 3D vehicle next steps: convert car/moto/train to mesh3d (needs side/top
  art per type — same Gemini-frame warp recipe, SESSION_HISTORY 7/19);
  bus_02 purple colorway has no 3D variant yet (VEH_SPECS is single-look).

## OBSTACLE ART PASS — 2026-07-19 (root cause + recipe)
John: obstacles "look bad, angles, the way they seem to lane drift". Root
cause was NOT the projection (perspective.gd is correct — converge_x and
screen_y share weight(), lanes are straight rays). It was the ART: the old
bus/car were rendered from an ELEVATED camera, so you saw the roof while the
road showed a near-eye-level view. Eye reads the contradiction as drift.
Recipe (sources: `assets/sprites/obstacles/obstacle divs/`, John's 3 Gemini
videos frame-extracted to Images/Images 2/Images 3, 240 frames each):
- Pick frames where the camera is dead-on. Score by silhouette symmetry;
  Images 3 f0205-0235 is the vehicle window.
- rembg birefnet-general, alpha hard-floored at 40 (kills the soft halo so
  the sprite's bottom edge IS the ground contact). Cut the baked shadow —
  obstacle.gd:427 already draws one per obstacle.
- CROP TO THE REAR FACE, drop the receding flank. A flank is only correct in
  one lane; in the other two its angle disagrees with travel = drift.
- DO NOT MIRROR to force symmetry — it garbles the NEON POSSUM billboard.
- NIGHT GRADE (~0.62 gain, slight cool shift, protect saturated neon). The
  renders are lit on a white cyc; ungraded they look pasted onto the street.
- RETUNE height when the aspect changes: scale = height/texture_height, so
  drawn height ALWAYS equals config height. Cutting the roof off drops
  texture_height and inflates width. Car 230→173 for this reason.
- Originals copied (never moved) to obstacles/_backup_pre_artpass_2026-07-19.
- obstacle.gd now loads sprite VARIANTS: `<id>.png` + optional `<id>_02..05`,
  one picked per spawn. bus_02 = purple bus. Free for any future obstacle.

## AUTONOMOUS PUSH 2 — 2026-07-19 late night (John AFK, "push it")
- v9i_rooffix.apk in phone Downloads (black-box roofs fixed — car/dumpster/
  trashcan tops were near-black; now lit w/ rims. LESSON in APK line above.)
- SLICK restyled (dark oil body + neon reflection streaks + zone-tinted rim;
  telegraphs kept). Beams already use John's textured art — no change.
- ZONE 4+5 ENV CANDIDATES generated (gen_env.py; fixed ckpt path after
  7/17 model reorg → SDXL\GENERIC\). 2 seed batches each → ~8 facades/zone
  in assets/env/zoneN/_candidates/ + gen_review_sheet.png. **JOHN PICKS
  WINNERS** then rename to facade_XX.png per playbook. NOTE: zone-5 road
  batch-1 came out purple BRICK (wrong for rooftop) — batch-2 retried.
- ECONOMY SIM (backlog 10 prereq): tools/economy_sim.py + docs/
  ECONOMY_NOTES_2026-07-19.md (inflow tables, roster price bands; needs
  John's 30-sec calibration: report distance+gems from one death screen).
- Shopaholic now counts revive spends (PRD §12 gap).
- JOHN GEMINI QUEUE (art only he can shoot): moto orbit video (for 3D moto
  flank), cart, turnstile + signal_light (zone 2), glass_wall (zone 4).

## BACKLOG — John-approved 2026-07-18 (build in any order)
1-3, 5. DONE 7/19 (heart regen / haptics / unpause countdown / banner).
4. SETTINGS PANEL: music/SFX volume sliders (haptics + sound TOGGLES now on
   menu; sliders still unbuilt).
6. OBSTACLE ART: 3D-vehicle conversion is now the quality bar (bus done).
   REMAINING: car/moto/train → mesh3d w/ per-type side/top art; slick +
   beams procedural restyle; cart/trashcan/barrier still old style.
7. APK SIZE: Play caps the base bundle ~200MB → Godot Play Asset Delivery +
   texture diet. One-time export task, not a redesign.
   DEFERRED (John 7/19): older-device support (S22-era) is a POST-Play-upload
   job, not now. Dev target stays his S24 Ultra. Don't pre-optimize for it.
8. RELEASE KEYSTORE — GENERATED 2026-07-19: F:\J Hayes\AI\
   NeonPossum_RELEASE_KEYS\ (keystore + README w/ password; alias
   neonpossum, RSA 2048, 10000-day). Deliberately OUTSIDE the repo.
   ⚠ JOHN MUST BACK THE FOLDER UP (cloud + USB) before first Play upload;
   regenerating is fine until then, impossible after.
9. CLOUD SAVE (Play Games) before real players invest hours — save is one
   local JSON today.
10. SHOP OVERHAUL (John, later): outfits + hoverboards + bikes as recolor
    variants (tint like the per-char ball); unlock-economy remap to the real
    14-card roster; economy sim pass FIRST (milestones + meter raised gem
    inflow 7/18).
11. ADS (launch, minimal): single placement = rewarded revive (watch ad OR
    spend gems). Nothing else.
12. NAME: John picks later — use a neutral package id (com.neonpossum.runner)
    so the display title stays changeable forever.
13. SONNET ART QUEUE: jetpack + hoverbike RIDE sprites (procedural blocks
    today — John's top visual gripe), Echo re-shoot ingestion when his vids
    land, zone-2+ obstacle art.

## INDEX — where to find what
- **docs/SESSION_HISTORY.md** — every dated session entry 6/28→7/18, newest
  first: root causes, recipes, gotchas (bus straightening, pinhole projection
  rewrite, boss pipelines, zone-2/3 env gen, voice system, export bugs, all
  playtest fixes). Grep it by topic; don't read it whole.
- **docs/GIT_ASSET_SYNC.md** — runbook: reconcile git with the 7/2→7/18
  asset reorgs (pending job, any session). HARD RULE inside: never git clean.
- **docs/SUCCESSOR_HANDOFF.md** — toolchain + Android export recipe (§8).
- **docs/STUDIO_LOOK_PLAYBOOK.md** — env-art master plan; WINS over ad-hoc.
- **docs/AUDIT_2026-07-10.md** — PRD-vs-reality audit + John's rulings.
- **docs/AI_PIPELINE_2026-07-10.md** — local gen stack (LTX, ACE-Step, Bark).
- **tools/sprite_pipeline/CHARACTER_MAKING.md** — character sprite how-to.
- **tools/character_pipeline/PROGRESS.md** — 395-char description pipeline.
- **Character prompts..txt** (root, exact double-dot name) — Gemini prompts.
- **NEON_POSSUM_PRD.md** — design bible (the TARGET); CLAUDE.md = reality;
  where they clash, the newest dated entry wins.

## Run / verify
- Godot exe: `F:\J Hayes\Desktop\Godot_v4.7-stable_win64.exe`
- Compile-check ALL scripts (loads autoloads): `Godot --headless --editor --quit` then grep stderr for `SCRIPT ERROR|Parse Error|Compile Error|Failed to load script`. Single-file `--check-only` gives FALSE "Sfx/SaveData/Missions not found" (autoloads not loaded in isolation) — don't trust it.
- Screenshot headlessly: env hook in `scripts/main.gd` `_debug_autostart` — `NP_AUTO=run|boss|select` boots straight into that screen. `NP_FORCE_OBS=<id>` (obstacle_spawner._pick_type) forces every spawn to one obstacle type for art checks — e.g. `NP_FORCE_OBS=bus` to see buses. Capture: `NP_AUTO=boss Godot --write-movie out.png --fixed-fps 12 --quit-after 40` writes a numbered PNG sequence (540×960). Vulkan errors are harmless (falls back). Clean up frames after.

## Architecture
- `main.gd` (Node2D, PROCESS_MODE_ALWAYS) orchestrates. Gameplay children are set PAUSABLE in `_ready` so tree-pause actually stops them.
- Pseudo-3D: flat world-Y coords → screen via `scripts/perspective.gd` (`progress`, `screen_y`, `depth_scale`, `converge_x`). Player sits at fixed screen pos; world scrolls toward camera.
- `perspective_floor.gd` draws sky, sun, parallax skyline (2 layers), zone-styled side buildings, road + scrolling flecks/panels, grid, lane dashes. Zone palettes lerp over ~2s.
- `obstacle.gd` / `obstacle_spawner.gd`: spawner spaces obstacles by **arrival time at the player** (not fixed distance) so fast oncoming + slow parked don't stack undodgeably. Obstacle styles: sprite, beam, slick, npc(punch), wall_gap(hole/evade). `rideable` vehicles (car/bus/train) → land on roof via `player.mount_roof`. `self_speed` = oncoming closing speed.
- `player.gd`: states IDLE/RUN/JUMP/SLIDE/BALL/JETPACK/HOVERBIKE/DEAD. `ground_override` raises "ground" to a vehicle roof while riding. `_apply_run_feel` adds stride bob + lane lean + jump squash. Tunables from `game_config.json`. `apply_perk(char_id)` sets per-char modifiers each run: ZOE passive magnet, LUMEN duration mult, NOVA/KANE start-shield, VIBE lane speed, PIXEL jump height. Main-side perks (RIX, ECHO, JINX, SABLE, CIRA) applied in `main._apply_char_perk()`.
- `boss.gd`: Minion-Rush-style boss on a jumbotron at track top. Phase machine (TELEGRAPH→FIRE→STRIKE|SALVO→COOLDOWN). Chest-core lasers fire into telegraphed lanes (dodge by lane). Odd fire cycles → single STRIKE (npc punch); even cycles (or below half HP) → SALVO (2-3 simultaneous npc punch targets, "PUNCH BACK!" HUD prompt, spinning orb visual on chest). Each salvo hit does 1 damage. HP: 6/8/8/10/10 by zone. TODO: real animated sprite sheet / rig instead of one still; male/non-cyborg boss types (new session).
- Juice: dust puffs on jump/land (`player._spawn_puff`), full-screen radial vignette (`main._build_postfx`), death hit-stop (`main._hitstop` via Engine.time_scale), gem-count ping. Leap combo (Zombie-Tsunami style) in `main.on_obstacle_cleared` — jump obstacles in sequence for escalating points + "LEAP ×N!" popups.
- `char_select_layer.gd`: 12-card portrait grid (built in code). `DEV_UNLOCK_ALL`-style: all open for owner, paywalls later. Cards use `assets/sprites/Character N/` portraits.
- `shop_layer.gd`: gem-sink upgrade shop (built in code). Buys powerup duration levels (magnet/ball/speed/jetpack), persisted in `save_data.upgrades`, applied via `save_data.upgrade_mult` read in `player.activate_powerup` (+20%/level, max 5). Menu has SHOP + BOSS FIGHT buttons side-by-side. NP_AUTO=shop to capture.
- Autoloads: `Sfx`, `SaveData`, `Missions`. Config: `game_config.json`. Design bible: `NEON_POSSUM_PRD.md`.

## Tuning notes (fairness)
- Obstacle spacing is by ARRIVAL TIME at the player (`obstacle_spawner._arrival_time`), not fixed distance. `MIN_ARRIVAL_GAP` 0.95 + `ARRIVAL_PAD` 0.15 absorbs the speed-ramp compression. self_speeds were lowered (car_oncoming 210, moto 260, train 200, bus_oncoming 150) so oncoming traffic reads clearly and doesn't overtake/bunch. If runs feel cramped again, raise MIN_ARRIVAL_GAP first.
- Air-slide: pressing slide mid-jump dives + slides on landing (`player._slide_queued`).
- Magnet range scales with its shop upgrade (`player` magnet case ×mult, base 720) → leveled magnet pulls across all lanes.
- Beams/slicks now draw a ground shadow + posts/stripe (beam) and a crisp rim + leading-edge (slick) for depth/timing readability.

## Known gaps / TODO
- Per-character in-game models: all chars still share possum run cutouts — biggest art gap, needs ComfyUI.
- Roster names beyond ZEE/ZOE/LUMEN are placeholders (NOVA/RIX/KANE/ECHO/VIBE/PIXEL/JINX/SABLE/CIRA); backstories come later for launch videos.
- Roadmap: leaderboards (Google Play), achievements, IAP gem packs, voice lines, sprite-sheet animation + per-character models. (Shop = DONE.)
- "Way down the line" (user): rename characters + backstories, redo main screen to feature the main girl, change missions, blend intro-video black into loading black (kill the video box seam).
