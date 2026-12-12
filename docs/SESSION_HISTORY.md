# Neon Possum — Session History (moved out of CLAUDE.md 2026-07-18)

Read CLAUDE.md FIRST — its rules (copy-only, do-not-delete, session protocol)
apply here too. This is the full dated battle log, newest first. GREP it for
the topic you need (bus, projection, boss, zone, voice, export, playtest);
do not read it end-to-end — that defeats the reason it was split out.

- **2026-07-19 (Fable) autonomous push 2 ("push it", John AFK): ROOF FIX +
  SLICK + ZONE 4/5 CANDIDATES + ECONOMY. APK = v9i_rooffix.** (1) John's
  "black boxes over dumpster and car" = near-black authored TOP textures
  (same failure as bus roof v1 — roofs face the high camera constantly;
  author them LIT). Rebuilt car/dumpster/trashcan tops + sides ×1.9.
  (2) SLICK: dark oil body + smeared neon reflection streaks + zone-tinted
  rim; leading-edge/rim telegraphs kept. Beams untouched (John's textured
  art already live). (3) ZONE 4+5 env candidates via gen_env.py — FIXED
  ckpt path (7/17 reorg → SDXL\GENERIC\; script threw HTTP 400). 2 seed
  batches/zone (~9-10 candidates + review sheets in zoneN/_candidates/).
  Zone-5 road purple-BRICK failure both seeds → prompt v2 (plain concrete
  + brick negatives, NEG_ROAD_EXTRA[5]) → road_00003 = proper grey
  rooftop concrete. Candidates NOT in git (John picks winners first).
  (4) tools/economy_sim.py + docs/ECONOMY_NOTES (backlog 10 prereq).
  (5) Shopaholic counts revives. (6) third_rail/sewer_pipe/laser_grid
  already existed in config — PRD zone obstacles needing NEW art are
  listed in CLAUDE.md JOHN GEMINI QUEUE.
- **2026-07-19 (Fable) autonomous block (John AFK): DIET + TRAIN + KEYSTORE.
  APK = neonpossum_v9h_diet.apk.** (1) APK DIET 274→238MB: root
  _candidates/ (12MB voice auditions/pipeline tests) was never excluded —
  only assets/sprites/*/_candidates was; + Good Guys download*/
  Gemini_Generated* raw drops, obstacles download*. GOTCHA: 4 card
  portraits (NOVA 92/RIX 88/KANE 87/ECHO 27) referenced "download (N)
  .jpeg" DIRECTLY — copied to <Char>/card_portrait.jpeg + repointed
  char_select before excluding, verified 14-card capture. Remaining fat is
  legit art: 28MB run frames + 38MB trims/facades → import-compression
  pass (John quality call) or Play Asset Delivery. (2) TRAIN mesh3d spec
  (380x620x1400 on bus textures = same stretch as its 2D draw). Capture
  blocked: NP_ZONE=2 jump fires the first-cross BOSS and autorun can't
  finish the fight — trains never spawned on camera; rig identical to
  proven bus, John verifies in-game. (3) RELEASE KEYSTORE generated →
  F:\J Hayes\AI\NeonPossum_RELEASE_KEYS\ (outside repo, README has the
  password) — John must back it up; regenerate freely until first Play
  upload. keytool lives in Godot's JDK (editor_settings java_sdk_path).
- **2026-07-19 (Fable) latest: ALL SOLID OBSTACLES 3D. APK = neonpossum_
  v9f_all3d.apk.** John approved v9e ("looks a lot better. every obstacle
  should be 3d!"). VEH_SPECS grew car (270x173x500), dumpster
  (392x200x300), cone (80x140x80), trashcan (123x150x120), barrier
  (396x150x50); widths = rear-art aspect × config height so footprint
  matches the old 2D draw. _veh_face skips "" texture paths (cone: no
  roof; barrier: no thin ends). config mesh3d on car/car_oncoming/
  dumpster/cone/trashcan/barrier. Textures: car+dumpster side/top AUTHORED
  in PIL (Images 3 never shows the car's flank — dead-on rear all 240
  frames; dumpster angle too shallow to warp) — palette matched to rear
  art, tail-light bar / underglow / ribbing / pink lid edge; cone+trashcan
  reuse rear art as sides (rotationally symmetric — offset faces read as
  depth, verified in capture); trashcan_top/barrier_top small authored.
  GOTCHA: fresh PNGs must be IMPORTED (headless --editor --quit) before a
  --write-movie run or the quad is WHITE (movie runs don't import; verified
  the hard way — Zee riding a glowing white car roof). Verified per-type
  captures: car, dumpster, cone + riding works on 3D roofs. Convention
  reminder: side texture LEFT = vehicle rear; top texture TOP = front.
  Still 2D: cart, moto/moto_swerve, train (see CLAUDE.md).
- **2026-07-19 (Fable) late: FAR-CLIP ROOT CAUSE. APK = neonpossum_v9e_
  horizon.apk (supersedes v9d).** John on v9d: buses "spawning way too
  close… you see a shadow then they appear." Root cause: env_3d _cam.far
  was 6000 but the spawn plane maps to z≈-12005 (w=1/R_FAR) — the 2D
  obstacle (and its contact shadow) existed from spawn while the 3D MESH
  was frustum-culled until z=-6000 ≈ 1/3 down the road, so the fade band
  (p .04-.20) finished before the mesh ever rendered. far=13500 now. Bonus:
  buildings fill NEAR_Z→FAR_Z=-12000 by design, so the old far plane had
  been silently clipping the back HALF of the 3D street since 7/02 — the
  deep canyon look in v9e is new. LESSON: when a mesh "pops in" at a fixed
  depth while its shadow/2D twin behaves, check the camera far plane before
  blaming spawn logic.
  neonpossum_v9d_bus3d.apk — INSTALL THIS (supersedes v9c; copied to phone
  Downloads).** John on v9c buses: "look like shit… they just appear."
  (1) CONTEXT: an unlogged Opus session earlier 7/19 (~20:00, hit the wall
  before checkpointing) built env_3d 3D VEHICLE PROXIES — 5-face textured
  box (rear/front/sides/roof QuadMeshes, unshaded, alpha-scissor) keyed to
  the 2D obstacle via vehicle_add/move/remove; obstacle.gd hands visuals
  over when config has "mesh3d" (bus + bus_oncoming); collision/riding/
  spacing all still 2D. Left placeholder 4KB bus_side/bus_top textures.
  (2) THIS session: real bus_side.png from John's Gemini video (obstacle
  divs/Images 3/frame_0001 = closest view; PIL QUAD perspective-warp of the
  flank → 1100x470, wing-mirror patched, night-graded 0.62/cool/neon-
  protect). bus_top.png authored (ribbing, AC pods w/ amber lights, BRIGHT
  cyan rim trim — the rim is what sells the far silhouette; first attempt
  near-black read as a monolith). (3) POP-IN FIX: 3D meshes never had the
  2D haze fade (obstacle.gd _apply_perspective) — added transparency fade
  in vehicle_move p 0.04→0.20, and mesh3d obstacles' 2D modulate now uses
  the same longer band so the contact shadow can't arrive before the body.
  (4) POLISH BATCH (backlog 1-5): heart regen (player.regain_heart via own
  heart_regained signal — NOT hp_changed, whose handler is the damage-juice
  branch; anchor _regen_anchor_ft resets on hit/shield-break/heal;
  config player.heart_regen_ft=2500); unpause 3-2-1 countdown (tree stays
  paused, main is ALWAYS so label+timer tick; Restart bypasses via
  _instant_unpause); haptics _buzz() hit60/shield60/near-miss18/meter35 +
  save_data.haptics_on + menu HAPTICS toggle under SoundButton (scene node
  added in main.tscn); char-select DEBUG banner removed (_dbg label gone,
  _dbg_log now no-ops on null). Settings panel w/ volume SLIDERS deferred.
  Verified: compile-check clean ×2, NP_FORCE_OBS=bus captures (emergence
  fade + roof rim + flank confirmed in-game).
  neonpossum_v9c_progress.apk — INSTALL THIS ONE (supersedes v9/v9b,
  contains everything from parts 7-7c; delete older v9s on phone).**
  (1) DISTANCE MILESTONES (PRD §10): game_config "milestones" table
  (500ft→25◈ … 100k→500◈, gem-only — zone/char unlocks have their own
  systems), lifetime-claimed in save_data.milestones_claimed,
  first-cross pays via add_gems + teal _toast() + powerup sting.
  _next_ms_idx cached per run. (2) ACHIEVEMENTS (PRD §12): all 10 wired
  (first_run/speed_demon/bowl_o_rama/untouchable ≥1000ft w/ run_hits==0
  /combo_king x10/boss_slayer 5 lifetime bosses/globe_trotter z5/
  shopaholic 1000◈ spent (shop only, revives not counted yet)/dedicated
  7-day streak/legendary 100k). save_data: achievements dict +
  lifetime_punches/lifetime_powerups/gems_spent/bosses_beaten counters.
  In-run unlocks = gold 🏆 toast; menu-time = silent, menu BestLabel now
  ends "🏆 N/10". Play Games sync later. NOTE: run_hits counted in
  _on_hp_changed damage branch + _on_shield_changed(false).
  NOTE 2: headless captures on PC will claim early milestones into the
  PC-side save — phone save unaffected; delete user://neonpossum_save
  .json on PC if a clean-slate capture is ever needed.
- **2026-07-18 part 7b: ZONE-3 PALETTE + LOCAL LEADERBOARD (header restored during 7/18 split).**
  (1) perspective_floor ZONE_PALETTES[2] + ZONE_NEON[3] retuned
  sewer-green → teal/pink Steel Canyon (matches locked env art; old
  values in git). Verified NP_ZONE=3 capture — grid teal, curbs pink,
  no green anywhere. (2) LOCAL DEVICE LEADERBOARD (PRD §12, offline):
  save_data.best_runs = top-5 {score,dist,char,day}, record_run grew
  char_id param, best_rank(score) helper. Death screen "— LOCAL BESTS —"
  label (lazy-built, y1380-1760, below RetryButton) + "▶ this run ranks
  #N" prospective line (shown pre-finalize, so revives can still move
  it). Google Play Games global/friends boards = still future (needs
  Play account).
- **2026-07-18 part 7: PLAYTEST-3 FIXES + SMASH METER (header restored during 7/18 split).**
  (1) GEM PICKUP DELAY (John 7/17): TWO causes — world-distance contact
  fires visibly late vs the perspective-projected gem, AND ogg decode
  startup lags every play() on Android. gem.gd collects with a
  speed-scaled LEAD (~90ms, y-axis only; x stays 80 so neighbor lanes
  don't vacuum), magnet pull now maxf(1500, spd*1.8) (was flat 1500 =
  laggy at late-run speeds), gate.gd same lead (0.06s). All 5 short SFX
  converted ogg→wav (ffmpeg; oggs left on disk), Sfx.play(name, pitch)
  + gem pitch chain (+6%/gem within 0.9s, cap 8 — PRD §13 finally
  implemented). LESSON: short SFX = WAV always, ogg = music only.
  (2) CART = SMASH-ONLY (John's call 7/17): bare contact HURTS
  (take_hit path), jump clears w/ leap credit, ball/jetpack/hoverbike/
  speed smashes for 150. config "smash_only": true on cart +
  player.can_smash() / is_powerup_active(id) helpers.
  (3) SMASH METER (John: "points should count toward something"):
  punches/near-misses/leaps charge a bar under the ♥♥ HUD (rates in
  game_config "smash_meter"); full = random INACTIVE powerup auto-fires
  via on_gate_activated (slow excluded) + "SMASH BONUS: X!" flash.
  Verified: compile-check clean + NP_AUTO=run capture (bar renders,
  autorun collected gems through the new window).
  (4) CANON LOCKED: zone 3 = STEEL CANYON (PRD §4 updated; sewers =
  future zone). MUSIC IS DONE — the 3 SUNO mp4s ARE run_track_01-03,
  already cycling; generate nothing.
  SONNET ART QUEUE (no Fable needed): jetpack + hoverbike RIDE sprites
  (procedural "blocks" today — John's top visual gripe; use sprite
  pipeline, back view, rider = selected char is HARD so a generic
  silhouette rig is fine), Echo re-shoot ingestion when his Gemini vids
  land, zone-2+ obstacle art. AWAITING JOHN: v9 phone test — gem pickup
  timing, cart feel, meter fill rate (all tunable: gem.gd lead 0.09,
  smash_meter config, can_smash set).
- **2026-07-16 ~night (Fable) part 6: SABLE+PIXEL+CIRA REAL SPRITES +
  BOTH QUEUED FIXES DONE. APK = neonpossum_v8_3chars.apk (274MB)
  synced.** (1) 3 chars cut from John's 7/16 evening vid drops (240-frame
  vid/ dumps are HIS extractions — read-only): all three = 8-frame
  stride at src frames 100-107, jump_01/02 + slide each, occ 0.17-0.18
  clean, RUN_STRIDE_MULT 0.5 added. Cards → card_portrait.png (char_select
  tex paths updated from old jpegs): Sable ← her Gemini still; PIXEL ←
  the non-"Copy" Gemini PNG — FILENAMES LIE, the two PNGs are a
  FRONT/BACK PAIR (back view = gameplay ref, don't card it); Cira ← vid
  frame_0230 (her video ENDS with a front-facing turn, 217-239 — mine
  card frames from there if she gets re-shot). Back-view identity
  solved: dress (Sable) / cargo shorts (Pixel) / bikini (Cira — canon
  like Jinx/Vibe). ECHO still possum-alike: John's Gemini caps at 3
  vids/day, his redo trickles in later. (2) BOSS LASERS: Apex core_dx
  0.27 = the EMPTY GAP between the twins (the "thin air" bug) → 0.62
  per-twin chest; TW yf→0.45 (fists), Syn →0.23/0.21 (hands at chest,
  was hip), RQ →0.30/0.31, Commissioner dx→0.24. Muzzle glow now
  boss-scaled (9% of drawn width, clamp 20-64) + pulsing FIRE flare +
  growing TELEGRAPH charge; telegraph rails now start AT the cores (was
  center-origin = Apex gap). Verified NP_BOSS_ZONE=5 capture. (3) ZONE 3
  ROAD "melting" fixed: prompt v3 = SMOOTH dark wet asphalt + fine grain,
  NEG_ROAD_EXTRA[3] crack/lava/vein negatives, and NO neon LoRA on the
  z3 road (LoRA kept forcing glow-cracks; "subtle cracks" wording alone
  did NOT calm it). gen_env.py grew --road-only. Old tile at
  _candidates/road_v1_melting_backup.png. Verified NP_ZONE=3 capture.
  AWAITING JOHN: v8 phone test (3 chars, laser origins, z3 road) + still
  owed from v7: cart-behavior confirm, buildings aniso verdict. Zone-3
  trim_upper moiré = next lever (img2img unwarp from his still).
- **2026-07-16 ~14:15 (Fable) part 5: PLAYTEST-2 FIXES. APK =
  neonpossum_v7_feedback.apk (277MB) synced.**
  (1) CADENCE: RUN_STRIDE_MULT 0.5 for all six video chars (8 frames =
  ONE stride; 1.0 = 880px/stride = skating. John's "too fast" 1st read
  → actually too SLOW; siren's 1.75 removed). (2) ALIGNMENT ROOT CAUSE:
  rembg leaves edge residue → getbbox() = full frame → char off-center
  in canvas → shield/powerups offset. cut_run_frames.content_bbox() =
  alpha-threshold + largest-span bbox + occ-ratio CHECK warnings; ALL
  6 chars re-cut (runs+jumps+slides), verified shield centered on
  siren capture. NEVER use raw getbbox() on rembg output again.
  (3) BUILDINGS: env_building+env_sign shaders → filter_linear_mipmap_
  anisotropic + project anisotropic_filtering_level=4 (16x) — the
  "1990s pixelated" glancing-angle fix. NP signs now FLUSH wall
  billboards (env_3d._make_sign rewritten; perpendicular marquees
  read floating per John). REMAINING: zone3 trim_upper moiré — next
  lever = img2img/unwarp from John's "zone 3" still (playbook Source-A
  style-lock). (4) VOICE: load_voice(selected_char) at run start (was
  hardwired zee at boot = Zee's voice on everyone; no pack folder =
  silent). death/revive/boss_win now chance 1.0 + force=true (preempt
  cooldown+current line — "timed not event-triggered" fix); flavor
  0.04→0.02. (5) HP SYSTEM: player hp/max_hp (config
  player.max_hp, default 2), take_hit(cause, dmg) — shield absorbs
  first, then hearts w/ 1.3s i-frames + relief/shake/hitstop; ♥♥ HUD
  top-left; revive refills; boss lasers dmg 2 when boss ≤half HP else
  1. (6) CART = PUNCH TARGET (game_config action punch, score 150;
  knocked tumble+fade in _draw_cart_anim) — NOTE: cart no longer
  kills; John said "destroy the guy pushing the buggy", confirm this
  reading. (7) Jinx canon = BIKINI not thong (roster+docs); her v3
  thong frames stay in-game until a bikini source exists (v2 bikini
  set is watermarked; try realustria v30 in ComfyUI per John).
  AWAITING JOHN: v7 test, cart-behavior confirm, buildings verdict
  after aniso.
- **2026-07-16 ~09:50 (Fable) part 4: 3 MORE CHARS + ZONE 3 + PROMPT
  REWORK. APK = neonpossum_v6b_zone3.apk 272MB (v6 without b = 486MB
  bloat draft, deleted; if John sees plain v6 on phone, delete it).**
  (1) ZOE + DR HOODIE + VIBE ingested from John's vids (run_01-08 +
  jump_01/02 + slide + card_portrait each; CHARS tex → card_portrait.png;
  Zoe hoodie canon intact; Vibe = bikini canon like Jinx). (2) ZONE 3
  REDEFINED BY JOHN'S DROP (assets/env/"zone 3" w/ SPACE = his raw drop,
  now export-excluded): NOT sewers — rainy steel canyon w/ NEON POSSUM
  bridge sign. His still → zone3/sky.png (horizon-pin y=730 src→620).
  ZONE_STYLE[3]/ROAD_PROMPT[3]/trim ZONES[3] rewritten teal+pink steel
  (PRD §4 sewer theme SUPERSEDED pending John's confirm — palette in
  perspective_floor still green, may need retune). Generated + installed
  facade_01/road/trims. docs/milestone_zone3_v1.png. gen_trim.py had a
  DUPLICATE ZONES[2] (my 7/16am add; file already had one lower —
  cleaned; the original won at runtime so zone2 output unaffected).
  (3) PROMPT REWORK (John's spec): chars WITH ref images now get
  'Animate the character in the image... pg-13... this is for a video
  game' (name + short tag only, image carries the look); no-image chars
  keep description prompts; both include jump + slide-OR-ball-roll
  choreography (good guys only); all 395 docs regenerated. (4) env
  export excludes added (zone 3 drop was 150MB of ctex in the apk).
  AWAITING JOHN: v6b phone test (3 new chars + zones 2-3), zone-3
  sewer-theme retcon confirm + palette, zones 4-5 go-ahead.
- **2026-07-16 ~06:00 (Fable): JOHN'S PLAYTEST FIXES — ALL SIX LANDED,
  APK neonpossum_v5_fixes.apk synced (supersedes v4/v3).**
  (1) Siren run 1.75x slower via player.gd RUN_STRIDE_MULT dict (8 cut
  frames = ONE stride vs Zee's 14-frame cadence — apply to any future
  8-frame video char). (2) Pillbug roll UNIVERSAL: ball_01-08 existed
  only in Zee/ — copied to final/ + loader fallback; slide/ball states
  already used ball frames + _ball_color tint; siren = silver. (3) Zee
  splat gated selected_char=="zee" in _play_screenhit. (4) Select
  highlight was drawing UNDER the cover-cropped portrait child — now a
  SelBorder overlay Panel (border-only stylebox; NO stylebox shadow on
  transparent panels — renders as a translucent slab over the art) +
  unselected cards dimmed 0.62. (5) Cards: Zee front-face (from
  originals/Screenshot_20260624_004011, copy-read only), Dr Hoodie
  card_portrait.png (from 1782614934844), Lumen/Siren recropped —
  LESSON: cards cover-crop the vertical MIDDLE of tall sources; always
  pre-crop card_portrait.png head-anchored to ~312:286. (6) Jinx canon
  = the two-piece (John explicit) — roster + doc updated w/ "Gemini
  refuses, use ComfyUI" note. AWAITING: John's jump videos for Lumen +
  Siren (he's making them), zone-2 palette verdict, Grease-Monkey pick.
- **OVERNIGHT 2026-07-16 part 2: ZONE 2 ENV ART LIVE (John's "comfy is
  open" go-ahead).** gen_env --zone 2 + gen_trim --zone 2 (ZONES[2] table
  ADDED to gen_trim.py) on port 8199 → installed assets/env/zone2/:
  facade_01-02 (only the 2 flat renders; a+c leaked perspective — tunnel
  prompts pull perspective HARD, expect it for zones 3-5), road.png
  (yellow-H concrete, reads as platform), trim_street_01-03 (bottom-7%
  crop per zone-1 recipe), trim_upper_01-03, sky.png = the perspective-
  leaked facade_c tunnel-depth shot repurposed as backdrop (horizon-pin:
  scale to 1080 wide, crop so vanishing point lands y=620, 1080x1000).
  Mipmap sed done. GEN_ENV COLLECTION BUG FIXED: on-disk output glob found
  nothing — now collects via /history + /view API (gen_trim pattern).
  NP_ZONE=<n> env hook added (jumps distance to zone threshold, combines
  w/ NP_AUTO=run NP_CHAR=x). Verified: docs/milestone_zone2_v1.png —
  tunnel mouth at vanishing point, trim piers, platform floor. NIT: reads
  purple-moody not amber-sodium (palette lerp/wall tint = the tune knob).
  APK neonpossum_v4_zone2.apk (288MB) synced to phone 01:51 — supersedes
  v3_siren. AWAITING JOHN: zone 2 verdict (then zones 3-5 same recipe),
  amber-vs-purple palette call.
- **OVERNIGHT 2026-07-16 (Fable): SIREN PLAYABLE + ALL 395 DESCRIPTIONS
  ENRICHED.** (1) Alley-Cat Siren = 14th select card, id "siren",
  start-shield perk (player.gd nova/kane branch), folder wired. (2) John's
  vid drops cut to sprites: Lumen + Jinx + Siren each got run_01-08,
  jump/slide, card_portrait via NEW tools/sprite_pipeline/cut_run_frames.py
  (analyze = stride autocorrelation, cut = rembg+union-trim; pick frames
  from a PIL contact-sheet montage — that's the fast way to eyeball 200+
  frames). Jinx: v3 frames ONLY (v1 = forest side-view, v2 = watermarked
  "aiimagetovideo.pro" — never use). Replaced old flagged art backed up in
  each char's _pre_cut_backup/. Lumen/Jinx card tex paths updated to new
  card_portrait.png. (3) NP_CHAR=<id> env + NP_AUTO=run = headless capture
  as any runner. (4) export_presets.cfg excludes added: */vid/*, Good
  Guys/*.mp4, both Working/ trees, Enemies protect+Video dirs (John's frame
  dumps were .import'ed — without this the APK balloons). APK
  neonpossum_v3_siren.apk 267MB synced to phone 01:23. (5) Descriptions:
  290 thin entries rewritten (roster rollback =
  tools/character_pipeline/final_roster.backup_20260716.json), all 395 docs
  regenerated, 0 thin, 0 ability-text leakage. AWAITING JOHN: phone test
  (SIREN card/run/jump/slide + Lumen/Jinx new frames); Jinx frames = bikini
  look he approved by "add jinx" but her doc prompts streetwear — his call
  which is canon; Motor-Pool Grease-Monkey human-vs-chimp contradiction
  still needs his pick.
- **CHARACTER DESCRIPTION PIPELINE — Phase 1 DONE 2026-07-13.** Every
  character in characters.txt + Character prompts..txt (395 total: 145
  bosses, 175 faction good guys, 22 premium good guys, 28 concept-backlog,
  13 playables, 12 second-string) now has its own folder under
  `Good Guys/` or `Enemies/` (existing folders reused where they matched,
  310 new ones under `.../Working/<Name>/`), a per-character
  `Do not delete do not move originals/` subfolder (loose images COPIED in,
  never moved), and a `<Name>_description.txt` with a ready-to-paste Gemini
  prompt (wardrobe-safety clause baked in per John's "tight shorts, nothing
  dirty" rule). Read `tools/character_pipeline/PROGRESS.md` FIRST for full
  resume state — known gaps: 6 thin descriptions need enrichment, the
  wardrobe image SCAN (which existing images actually need the outfit swap)
  was never done, faction good-guys (175 of them) have thin one-line
  descriptions by nature of the source material. Pipeline is re-runnable
  (`tools/character_pipeline/*.py`) if characters.txt changes again.
- **JOHN WISH (2026-07-03, "figure out later"): buildings MORE 3D.** v8
  approved but he wants deeper dimensionality eventually. Unblocked lever:
  Pass B interior-mapped windows (MIT Godot shaders exist; trim mode makes
  the window grid known). Others: more relief depth in _relief_box, roof
  props, per-floor parallax. Do AFTER zones/bosses — polish, not blocker.
- **ANDROID AUDIO SILENCE ROOT-CAUSED — 2026-07-11 ~10:30pm (Fable):**
  in EXPORTED builds DirAccess.get_files() returns "<file>.import"/
  ".remap" STUBS, so sfx.gd's ends_with(".ogg"/".mp3") scans found
  NOTHING on device → music fell back to legacy loop, voices likely
  MUTE on phone all along (editor runs masked it). Fix: sfx.gd
  _res_files() trims stubs + ResourceLoader.exists + sort — used by both
  music playlist and load_voice. LESSON FOR ALL DIR-SCAN CODE: never
  trust raw get_files() extensions in exports. Synced as
  neonpossum_music_fix.apk (NEW filename — CrossDevice overwrite-in-
  place sync GHOSTS: same-name overwrites showed "not found" on phone;
  always ship new filenames).
- **SUNO MUSIC PLAYLIST + EASTER EGGS — 2026-07-11 (Fable):** John's 3
  Suno tracks (were .mp4 at assets/audio/SUNO/) extracted via winget
  ffmpeg → assets/audio/music/run_track_01..03.ogg. sfx.gd now cycles
  every ogg/mp3 in audio/music/ (random start, advance on finish;
  fallback to legacy music.ogg if folder empty — old loop made John
  "wanna rip out my ears"). Drop more tracks in audio/music/ = they
  join the cycle, zero code. MENU EASTER EGGS wired: idle 45s on menu →
  easter pool (Kid Rock rap / Froggy Fresh speech), ~4min refractory.
  The mua takes (02_40_33+02_40_47) BENCHED to unused_ (kissy take
  didn't land per John). APK synced.
- **VOICE LOGIC v2 — 2026-07-11 (John's gameplay notes: "there needs to
  be logic behind when they're used, not just randomly").** Re-sorted
  into 16 pools incl GATE-SPECIFIC powerup pools: powerup_magnet
  ("Magnet! Nice!" ONLY on magnet), powerup_speed (Dale/fast lane/zoom),
  powerup_hoverbike ("Hell yeah brother" = biker mockery), powerup
  generic (candy/Borat/Drop-em-out/Yes). NEW boss_win pool (Pow right in
  the kisser + King Kong) fires on _on_boss_defeated 0.8. "as if" →
  near_miss; "sleep when I'm dead" → death; shop line stays shop-only
  (John wants it deeper in the shop rehaul later). main.gd picks
  "powerup_"+gate_type pool if it exists (Sfx.has_voice_pool). Flavor
  chance 0.06→0.04. OPEN: John to identify which take is the accidental
  "mwah" kiss (flavor_ files from 02_40_33 / 02_40_47 — see manifest);
  easter clips still unwired (menu-idle idea). John's ref decoder for
  every line lives in his 7/11 message + _manifest.txt. APK synced.
  NOTE: John says Fable ends 7/12 + ~66% weekly usage used — keep docs
  successor-ready.
- **ZEE SPEAKS — 2026-07-11 early am (Fable). John hand-generated ~69
  Aerisita takes in the ElevenLabs app** (library voices are app-only on
  his tier; API 402s on them — stock voices only via API; Laura reserved
  for a future roster girl). Whisper-transcribed (faster-whisper now in
  F:\AI\_envs\audio), sorted COPY-ONLY by NEW tools/audio/
  sort_zee_takes.py into assets/audio/voice/zee/<cat>_NN.mp3 — 12 pools:
  start/combo/boss/boss_taunt/death/revive/powerup/gem/near_miss/shop/
  flavor/easter (see _manifest.txt; gems incl "tree fiddy", easter incl
  the infinity-knives speech + Zee rap — NOT yet wired, menu-idle idea).
  sfx.gd: load_voice(char)/play_voice(cat,chance) — 7s global cooldown,
  no self-talk-over, no repeats (PRD §13 "occasional"). Hooks: run start
  0.8, combo≥2 0.35, flavor on single punch 0.06, boss intro 0.9, boss
  hit taunt 0.5, death 0.85, revive 1.0, powerup 0.4, gem 0.03,
  near-miss 0.35, shop 0.7. JOHN'S 2AM TIDYING ALSO REMOVED Zee's
  slide.png + death_butt.png (not in vault — she falls back to possum
  for those two; orphaned .imports deleted). Voice APK synced ~overnight
  (neonpossum_v2_bosses.apk filename). eleven_lines.py works for STOCK
  voices; key at F:\AI\_keys\elevenlabs.key (in chat log — rotate before
  ship).
- **VOICE LANE → ELEVENLABS (John offered his account ~7:15pm, superseded by John doing it in-app):** NEW
  tools/audio/eleven_lines.py — reads key from ELEVENLABS_API_KEY env or
  F:\AI\_keys\elevenlabs.key (John places it himself, Claude never sees
  it; NO KEY ON MACHINE YET — waiting on John). --list-voices to pick
  Zee's voice with him, --zee-pack generates all 14 PRD §13 lines to
  _candidates/voice_zee/. Bark+RVC demoted to free fallback; hubert
  download question now LOW priority.
- **VOICE LANE BLOCKED ON ONE DOWNLOAD (superseded, kept for record) — 2026-07-10 ~7pm:** Bark TTS
  works (zee_bark_raw.wav staged); RVC conversion fails — hubert_base.pt
  MISSING from the entire machine (RVC never had its content encoder;
  WebUI conversion would fail identically). Needs ~181MB download from
  huggingface.co/lj1995/VoiceConversionWebUI → assets/hubert/ in the
  RVC root. AWAITING JOHN'S OK to download. Also: rvc_cli.py needs
  PYTHONPATH=<RVC root> (chdir alone doesn't fix imports).
- **PIPELINE PHASE A RESULTS — 2026-07-10 evening (Fable):** LTX-Video
  2B img2vid WORKS on the Arc XPU — 49 frames/768x512 in ~18min via NEW
  tools/sprite_pipeline/ltx_img2vid.py (ComfyUI API; ckpt enum needs
  BACKSLASH "LTX Video\\ltx..."; identity held perfectly across frames;
  LESSON: match aspect to source — landscape crops portrait chars,
  default now 512x768). ACE-Step music WORKS — 90s zone-1 synthwave in
  ~18min via NEW tools/audio/ace_zone_music.py. Both awaiting John's
  eyes/ears in _candidates/pipeline_tests/ (ltx_ratqueen_test.webp,
  zone1_synthwave_candidate.mp3). Bark+RVC Zee voice test
  (FemaleV48k_e550 +3 semitones) running. ALSO: jetpack was ~95% done
  already (PRD box stale) — added flying gem auto-hoover
  (player.gd is_magnet_active/effective_magnet_range), PRD §16 updated.
  John moved RQ TEST_BASICs into her originals vault (nothing lost).
- **AI PIPELINE REDESIGNED — 2026-07-10 ~5pm, John's ask (Gemini CLI dead
  despite $20 sub; Grok rejected as over-filtered).** Full plan:
  docs/AI_PIPELINE_2026-07-10.md. Headline: LOCAL LTX-Video (2B+13B fp8
  ALREADY in ComfyUI checkpoints!) = free volume video; Gemini WEB quota
  = hero assets only; ComfyUI inpainting = unfiltered photo edits;
  ACE-Step 3.5B + Stable Audio (local) = music/SFX; Bark+RVC = voice
  lines; Hermes Desktop (installed, unconfigured) + Ollama = grunt text;
  Higgsfield MCP available in-session (generate_image/video, free daily
  credits). Phase A tasks before 7/12: LTX XPU smoke test (RISK: nodes
  unproven on Arc; 2B fallback ~6GB), ACE-Step zone-1 music candidate,
  Bark+RVC Zee voice line test. Shop/outfits: deferred w/ design locked
  (outfit subfolders + loader fallback; audit 1.2 block). Mystery box
  deferred to shop rehaul.
- **JOHN'S AUDIT RULINGS — 2026-07-10 ~4pm (see rulings block atop
  docs/AUDIT_2026-07-10.md):** ads YES but post-completion + light/opt-in
  (PRD vision amended); Teen locked; reskin/umbrella strategy ALIVE
  (master plan still his aim); roster target 100+ runners; boss bible =
  characters.txt (60+ designs, holiday bosses, matches boss.gd phases;
  good-guys section EMPTY); Bluehost up; Play dev account deliberately
  later; Gemini quota exhausted today. STILL OPEN: mystery-box
  loot-box call, perk reassignment blessing (Tank→Kane, Magnet→Zoe,
  Overclock→Pixel), PC-menu-boots verification, VIBE sheet decision,
  mid-range thermal test device.
- **PROMPT PACK + FULL DOC AUDIT — 2026-07-10 ~3:30pm (Fable), John's
  marching orders before stepping away for a few days of Gemini art.**
  (1) "Character prompts..txt" (project root, EXACT filename w/ double
  dot): 4 reusable templates [A]canon/[B]runner/[C]punch-target/
  [D]blocker + all 13 playables w/ ref paths + second-string + concept
  backlog + boss status + 10 launch enemies w/ full img+video prompts.
  Ingestion automated when art lands. (2) docs/AUDIT_2026-07-10.md:
  PRD vs master_plan_v2 vs reality. FIVE DECISIONS FOR JOHN: ads
  (MP=AdMob vs PRD="no ads ever" — rec PRD), mystery box vs no-lootbox
  rule (rec odds disclosure), rating/presentation (MP bikini+jiggle vs
  actual chibi streetwear — rec Teen w/o suggestive themes), roster
  (PRD Rex/Pip/Vex don't exist — rec reassign perks to Kane/Zoe/Pixel),
  title+package id before first Play upload. Part 2 = mechanical doc
  fixes awaiting "apply it". Part 3 = honest v1.0 gap list (13 items).
  MP's AI-toolchain section confirmed dead by John (Gemini CLI
  "neutered"). Fable ends 7/12 — audit is also the successor's map.
- **ALL FIVE BOSSES ANIMATED — 2026-07-10 ~2:45pm (Fable). John's 3
  Gemini videos ingested** (he's out of generations now): Transit
  Warden = male navy/yellow transit-cop robot (grounded 11ft, fist
  lasers, dx .54 yf .38, video that_works_now_animate_that.mp4);
  Rat Queen = purple machine-empress (grounded 12ft, palm-fire,
  dx .25 yf .33, rim changed green→PURPLE to match her lightning);
  Synapsis = blue hologram (HOVERS, palm-fire, dx .29 yf .42).
  All idle/telegraph/strike/fire clips; sliced with slice_boss_video
  + cutout_boss_frames NEW --trim-y-only flag (side-firing beams would
  off-center an x-trim). "Transit Inspector" folder = unrelated track-
  enemy concept scaffold (John's non-goof). PRD Zone-2 boss renamed
  Transit Authority Rex → TRANSIT WARDEN (canon, John 7/10). TW/RQ/Syn
  stand_still.png files now unused (flipbook wins) — leave, harmless.
  Milestones: milestone_warden_robot / ratqueen / synapsis_hover.png.
  APK synced ~2:45pm. Unused new John drops: RQ 6727e4cc jpg, Syn
  watermarked jpg, TW Gemini_Generated_Image (stills, may be portrait
  upgrades later).
- **FULL-BODY BOSSES + LASER DIAL-IN — 2026-07-10 ~2pm (Fable). John:
  full bodies only (no knee-up crops), backgrounds/sign fully removed,
  all bosses need movement, lasers must come FROM the body (chest =
  Commissioner+Apex only; TW = arms/hands; RQ/Syn = anywhere ON body).**
  Apex rebuilt FULL BODY grounded via NEW
  tools/sprite_pipeline/rebuild_apex_fullbody.py (rembg + sign-zone
  erase w/ clean-idle protection + leg-band color key w/ 61px body-zone
  protection [beam-glow tints leg armor — plain color rules amputate
  legs] + component filter kills orphaned sign scraps + union trim).
  Apex now stand grounded 11ft, cores yf 0.27. TW cores → hands
  (0.72/0.55); RQ 0.20/0.29; Syn 0.23/0.27. Still-image bosses get
  amplified procedural motion (breathe 0.045, sway 15, slow lean ±2°)
  until John's Gemini videos land — PROMPTS GIVEN to John for TW,
  Synapsis, Rat Queen (+optional Commissioner/Apex upgrades): recipe =
  "family-friendly game boss, fully armored robot, FULL BODY head to
  toe incl feet, plain dark studio bg, static camera, no text/logos,
  10s idle→charge→fire" — dodges Gemini's filter. When videos land:
  slice_boss_video.py + cutout_boss_frames.py, done. APK w/ everything
  synced to phone ~2pm (neonpossum_v2_bosses.apk). John still owed:
  PC menu verify after missions fix, VIBE decision, boss look verdicts.
- **THE REAL PC STALL: missions.gd CRASH — FIXED 2026-07-10 ~1:45pm
  (Fable).** John's "stalls at the page" was NOT (only) the cache: the
  "Damage a boss" mission template has no %d, and text_for did
  `verb % amount` unconditionally → SCRIPT ERROR mid _show_menu →
  menu never built → stall right after the logo. It surfaced now
  because boss_hit missions only roll once you fight bosses (John's
  new habit). Fix: format only when "%d" in verb. LESSON: NP_AUTO
  captures bypass the intro→menu path — test a NORMAL boot too.
  Menu verified rendering w/ "Damage a boss 0/1". APK rebuilt with fix,
  overwrote neonpossum_v2_bosses.apk on phone 1:47pm.
- **BOSSES IN THE WORLD + PICKER + CACHE REBUILD — 2026-07-10 ~1:30pm
  (Fable). John: "no more boxes ANYWHERE; goblin ~4ft, bosses ~10ft,
  standing on the road or hovering."** boss.gd rework: per-boss config
  height_ft/p/hover; drawn size = 280(player vis) × height_ft/4 ×
  Perspective.depth_scale(p); ground = Perspective.screen_y(p) — same
  projection as obstacles = bosses read as physically present.
  Grounded = contact shadow; hover = rim repulsor glow. Bosses without
  flipbooks stand via Enemies/<folder>/stand_still.png (rembg'd
  portraits; made for TW thigh-up→hover, Rat Queen from
  TEST_BASIC_00011 (dark machine-queen, NO portrait.png exists for
  her), Synapsis left-figure→grounded). ALL FIVE bosses live; captures:
  docs/milestone_boss_grounded_z1.png, milestone_boss_hover_z5.png.
  MENU BOSS PICKER: BOSS FIGHT button toggles a 5-button picker
  (main.gd _boss_picker) — John can test any boss. NP_BOSS_ZONE still
  drives headless. PC STALL ROOT-CAUSED: John had TWO editors + my
  headless jobs → corrupted .godot cache (game launched to empty world)
  + second instance stuck at Project Manager. Fixed: killed all, wiped
  .godot, clean reimport (0 errors). RULE: announce before running
  headless jobs; John must run ONE editor. Phone "still a box" was a
  stale install — new APK verified to CONTAIN boss art (76 jumbo + 6
  still entries, checked inside the zip), synced as
  neonpossum_v2_bosses.apk 1:30pm (old filename was file-locked by
  CrossDevice). John: delete old app, install v2.
- **JOHN'S OWN CODE/ART DISCOVERED + REPAIRED — 2026-07-09 ~11:30pm (Fable).**
  During 7/4–7/7 John (with Gemini) added a 27-frame Zee run cycle
  (Zee/run001..027.png, 1332×750 uniform canvas, real cutouts — GOOD) and
  edited player.gd himself: custom_frames pick list + fixed-750 feet
  anchor. Kept his work, fixed the fallout: (1) loader now tries his
  run%03d naming THEN run_%02d (Vibe/possum style) — before, every
  non-Zee char loaded ZERO run frames → INVISIBLE player ("it no work");
  (2) _anchor_feet scales by tex height per set (fixed 750 drew the
  1240-tall possum 65% oversized). Every char set has a uniform canvas
  (Zee 750 / Vibe 768 / possum 1240) so per-tex scale is jitter-free.
  RULE: John edits code sometimes now — diff player.gd before assuming
  its state. Vibe ALSO has run_01..04/jump/slide/death frames installed
  (his 7/4-7/7 work) — she may be fully playable; sheet 1783110380895.png
  is additional material. APK w/ fixes synced to phone 11:36pm.
  MYSTERY: John's PC "no work" symptom unconfirmed — headless runs fine
  post-fix; suspect invisible-player OR editor vs my headless job
  contention. He's retesting.
- **STAND MODE (NO MORE JUMBOTRON BOX) — 2026-07-09 late (Fable). John:
  "box looks like trash, make them standing on the road, much taller."**
  boss.gd stand mode (per-boss config: stand/stand_h/feet_y/core_dx/
  core_yf/no_shadow): giant cutout on the road, feet-anchored scaling,
  cores at body fractions, HP bar moves to screen top, CRT box skipped.
  COMMISSIONER = full-body standing (feet+contact shadow, y=660, h=560;
  frames soft from 2.3x upscale of 256px cells — regen candidate).
  APEX = TWIN gear-maidens from John's Gemini video (Enemies/Apex/Video/,
  green hair — John: "made Apex into twins so go with it"): NEW
  tools/sprite_pipeline/slice_boss_video.py (crop + explicit frame lists,
  ping-pong baked for looping clips) + cutout_boss_frames.py (rembg +
  UNION-bbox trim across ALL clips). Twins are HIP-CROPPED w/ haze fade
  rising from beyond the horizon (feet_y 612, h 520) — full-body failed:
  beam-lit warehouse floor fooled rembg, leg-protection masks kept
  amputating phase-pose calves (4 rounds). NEON POSSUM sign from the video
  is COMPOSITED consistently behind all 22 frames (hue-keyed pink/cyan;
  removal kept failing because the sign PULSES). If John hates the floating
  sign: he regens video sans sign, re-run the 3-command pipeline.
  Portrait-only bosses (TW/Rat Queen/Synapsis) still use the box —
  fallback intact. NP_BOSS_ZONE=<1..5> env now picks the boss for
  NP_AUTO=boss captures (menu button unchanged). Milestones:
  docs/milestone_apex_twins.png, milestone_commissioner_flipbook.png (old
  box look). APK 242MB (was 195 — John's 7/9 drops packed by
  all_resources; add excludes for Enemies/*/Do not delete*/ + Video/)
  exported + synced to phone 7/9 11:25pm. AWAITING JOHN PHONE VERDICT:
  twins in motion, Commissioner softness, boss fight feel. VIBE run-cycle
  sheet (Good Guys/Vibe/1783110380895.png, rear-view 4x4-ish w/ 2 non-rear
  cells) dropped 7/9 — NOT yet sliced, next up after verdict.
- **BOSS 1 FLIPBOOK INGESTED — 2026-07-09 (Fable, access now ends 7/12).
  Zone 1 boss canon name = THE COMMISSIONER (John 7/9; folder stays
  "Sentinel Prime", PRD §5B updated to gynoid "Gear-Maiden" design).**
  John's 4×4 studio sheet 1783110270435.png sliced via NEW
  tools/sprite_pipeline/slice_boss_rows.py (one clip per ROW:
  idle,telegraph,fire,strike; --map skip to drop a row; NO rembg — dark
  studio bg stays, jumbotron is a broadcast screen so it's a feature).
  boss.gd FIX: base_scale now refits on flipbook texture swap (was derived
  once from 1024px portrait → 256px frames would've drawn quarter-size).
  Verified: docs/milestone_commissioner_flipbook.png (strike clip firing).
  AWAITING JOHN: idle/telegraph/fire look in motion on PC, then same
  treatment for other 4 bosses when he drops their sheets. Unused Sentinel
  drops: 095771 (alt fire, big beams), 159512 (REAR-VIEW RUN CYCLE — future
  on-track chase), 914901 (labeled master sheet, skip). Originals subfolder
  created by John 7/9 — DO NOT TOUCH.
- **BOSS FLIPBOOK PIPELINE — LIVE 2026-07-03 (Fable):** boss.gd plays Enemies/<Folder>/jumbo_01..NN.png as ~6fps
  jumbotron loop; optional jumbo_telegraph_/jumbo_fire_/jumbo_strike_
  clips override per phase (fire = one-shot, clocked from phase start).
  Fallback: phase clip → idle loop → portrait.png → def.tex → procedural.
  Slicer: tools/sprite_pipeline/slice_boss_sheet.py (ComfyUI venv python;
  fixed-grid cells + UNION-bbox trim = stable anchor, like the cart).
  Sheet spec for John is in the tool docstring (grid, same scale/camera
  per cell, FRONT/bust view, plain bg). VERIFIED with synthetic tinted
  frames (deleted after). **PORTRAIT BUG FIXED same pass: the 5 root-level
  Enemies/*.png defaults had been MOVED into boss folders by the scaffold
  reorg — boss.gd's tex loads silently nulled (jumbotron was EMPTY).
  All 5 bosses now have <Folder>/portrait.png (Rat Queen + Apex folders
  created; sources live in Transit Warden/, copied not moved). UNSORTED
  JOHN DROPS spotted: 2 jpgs in Sentinel Prime/, 2 file_0000*.png in
  Synapsis/ — possibly new boss art, ask John before using.**
- **STUDIO LOOK → v1.0 (2026-07-01, Fable): read `docs/STUDIO_LOOK_PLAYBOOK.md` FIRST — it is
  the master plan (env pipeline, characters, audio, ship) and it WINS over ad-hoc ideas.**
  Engine hooks DONE + compile-checked: env art auto-loads from `assets/env/zone<N>/`
  (`sky.png` 1080×620 static plate + `facade_XX.png` on the side-building billboards,
  procedural fallback when absent), rain shader postfx (`assets/shaders/rain_overlay.gdshader`),
  road grid/curb overlays auto-dim when env art present. **Zone 1 art GENERATED + INSTALLED
  (2026-07-01 night):** 4 facades + neutral road tile via `tools/env_pipeline/gen_env.py`
  (JuggernautXL v9 + "Glowing Neon Cyberpunk XL" LoRA 0.65, port 8199; outputs fetched via
  `/view` API — filesystem output dir is nonstandard, don't glob for it). Road texture =
  perspective quad strip in `_draw_road_texture_plate()` (playbook §6, IMPLEMENTED).
  See `docs/milestone_zone1_generated.png`. **GOTCHA: after replacing PNGs run
  `--headless --editor --quit` once to reimport, or captures show stale textures.**
  John's screenhit_face/butt.png are IN and the death overlay fires (`docs/milestone_screenhit.png`).
  **CANYON REWORK (same night, after John's feedback "billboards at wrong angle / road
  rolls under"):** buildings are now WALL SEGMENTS along the street (`_draw_wall_segment`,
  6 slices, native-aspect u-tiling w/ random offset), canyon OPENS OUTWARD toward horizon
  (`_wall_end` open lerp 240→0 — keeps facades readable at grazing angle), road converge
  UNCLAMPED past player plane (roll-under fixed), env textures get mipmaps (sed the
  .import files — new drops need the same treatment!), sky plate = 1080×1000 with video
  horizon PINNED to logical y=620 (scale 620/300 crop math in git log), ground triangle
  skipped when plate exists. NP logo signs on 2/5 walls. `docs/milestone_zone1_canyon.png`.
  **VOLUMETRIC PASS (2026-07-01 late, John's 5-point list w/ Gemini):** sidewalks bridge
  road→wall bases (`_draw_sidewalks`, reuses road.png darkened, scrolls in sync);
  buildings get camera-facing FRONT faces at their near end (L-corner volume, in
  `_draw_wall_segment`); road extends to p=1.5 (off-screen bottom, "melting" fixed);
  road.png regenerated as WET ASPHALT (dry-crack tile replaced); rideable vehicles'
  black roof slabs → soft contact shadow (`_draw_sprite_obj`); obstacles fade in through
  horizon haze (`_apply_perspective` modulate) — the "parked distant cars" were ALSO
  baked in the sky plate, now blurred out (PIL haze band y530-660). **GAP BUG FIXED:**
  wall_gap "evade" was one-shot — airborne at first check ⇒ landing IN the hole was
  survivable; now re-checks every frame while airborne over a doomed lane (obstacle.gd).
  Gameplay ref video: assets/sprites/Videos/Gameplay/20260701_212441.mp4 (extracted
  frames folder deleted per John — it was 4.9k files and slowed editor startup enough
  to shift NP_AUTO capture timing; frame 40+ needed for gameplay shots now).
  `docs/milestone_zone1_v3.png`.
  **ROAD DEPTH FIX — DONE 2026-07-02 (Fable):** flat-road cause confirmed (affine UV
  warp in huge near-camera bands). Fixed via checkpoint plan (b) ENHANCED, not (a):
  the shader-on-ColorRect plan was unbuildable as specced — the 1080×1000 sky plate
  deliberately paints BELOW the horizon and expects the road to cover its center;
  everything the floor draws is ONE canvas item, so an external rect can't sit
  between plate and flecks without refactoring overlays into a child node (playbook
  rule 5 forbids). Playbook §10 followed: nearest working alternative = bands spaced
  EVENLY IN SCREEN-Y (`Perspective.progress_from_screen_y`, new additive helper),
  ROAD_BANDS 26→48 (~28px/row → sub-pixel affine error, mobile-safe, zero arch risk).
  Road + sidewalks both converted. Verified: `docs/milestone_zone1_v4_roadfix.png`
  (markings now scale continuously vs v3). DEPTH CUES same pass: horizon haze band
  (`_draw_horizon_haze`, fogs far road+walls toward palette haze color, gated on env
  art), AO contact-shadow gradient at wall bases (in `_draw_sidewalks`), building
  front-face cull 1.02→1.30 (was exposing hollow blocks near screen bottom), thin
  dark rooftop cap on walls. Haze strength (0.42) + AO (0.34) may need John's eye.
  **BALL SHRINK — FIXED 2026-07-02:** ball_01.png content was <half the size of
  frames 02-08 in its 400×400 canvas; normalized with PIL to siblings' geometry.
  8-frame cycle = 440px travel ≈ one slide, which is why the bad frame synced with
  slide end. NOTE: assets/shaders/ball_roll.gdshader is ORPHANED (never loaded) —
  ball renders from ball_01..08.png. VERIFIED by John on PC 2026-07-02 — roll looks right.
  **3D ENVIRONMENT PIVOT — BUILT 2026-07-02 (Fable, John-approved).** John's verdict
  on v4: buildings still "a carousel, not buildings" — billboards can't hit the bar.
  NEW: `scripts/env_3d.gd` (SubViewportContainer between PerspectiveFloor and Player
  in main._ready) renders REAL textured boxes in a transparent SubViewport —
  true GPU perspective, varied heights/depths/gaps, `assets/shaders/env_building.gdshader`
  (unshaded + in-shader distance fog, mobile-safe). Camera calibrated to 2D anchors:
  fov 55, pitch -10.44°, cam_h 865, player plane z=-1715 → horizon y=620, wall base
  (±450, player plane) → (±990, ~1500). KEY LEARNINGS: (1) true perspective compresses
  FAR harder than the fake pow curves — street needs 12k units + fog 2600→9500 to fill
  to the horizon plate; (2) the 2D road bows WIDER than true 3D mid-distance → street
  splays outward with distance (SPLAY_PER_UNIT 0.0135, updated per frame, matches v3's
  canyon-open look); (3) facades must tile VERTICALLY on tall boxes (v_span=round(h/1000)).
  Fallback intact: no facades → has_art=false, layer hides, floor billboards return
  (`suppress_buildings` flag in perspective_floor.gd; main._sync_env3d drives both +
  fog color from palette). Verified `docs/milestone_zone1_v5_env3d.png` — HUGE jump.
  **NEXT SESSION — START HERE:**
  1. JOHN'S VERDICT on v5 (PC run). Expected polish list if he approves the direction:
     fog tone vs plate (tune haze lerp in main._sync_env3d), the road/building seam
     mid-distance (dark gap band — consider widening sidewalks or a 3D ground slab),
     NP logo signs on 3D buildings (2/5 brand rule, TODO in env_3d.gd), maybe roof
     props/AC units (Kenney CC0 or Higgsfield generate_3d from our facades).
     ROLLBACK if John hates it: set suppress_buildings=false + _env3d.visible=false.
  2. THEN v4 items still pending John's eye: haze band strength 0.42, wall-base AO 0.34
     (both now mostly superseded by 3D layer but still drawn on the road).
  Gap fix VERIFIED on device 2026-07-02 (late jump into hole dies correctly).
  STILL owed: NP logo signs in motion, char-select debug banner still shows
  "DEBUG: tap a card" (remove after John confirms cards tappable — see
  [[neon-possum-char-select-bug]]).
  **v5 VERDICT (2026-07-02, John): right direction, KEEP — but buildings read as
  "flat images on boxes": visible box tops, flat unlit facades. Aesthetic ref:
  inspo/neon-vertical-ascent-stockcake.jpg (emissive glow + protruding signs +
  interleaved haze are the three levers).**
  **v6+v7 BOX/RELIEF FIX — BUILT 2026-07-02 (Fable),
  `docs/milestone_zone1_v7_relief.png`, AWAITING JOHN'S PC VERDICT.**
  John asked "why still flat / should we go Unreal?" — answer given + accepted:
  it's an ASSET construction problem (modular-kit/trim-sheet technique), engine
  switch fixes nothing. v6: height floor 700→1450 (cam y=865, shorter boxes
  exposed bare roofs; 15% mid-rises 950–1300 keep skyline variety); shader neon
  mask (bright+saturated texels) gets emissive boost + per-building flicker —
  phase rides in vcol.ALPHA (materials shared per texture) — and masked pixels
  RESIST fog 55% (mobile-safe bloom stand-in); per-building tint variance; NP
  logo marquees (env_sign.gdshader, alpha-scissor, half-fog); 5 drifting haze
  quads (GradientTexture2D blob, no asset, 30% world speed); CHASM FIX:
  sidewalk outer edge ×3.2 when suppress_buildings (3D bases splay on a
  different curve; overshoot hides under opaque boxes). v7 RELIEF (Pass A):
  `_relief_box()` in env_3d.gd — pilasters, floor ledges, awnings, parapet
  lips, AC greebles, balconies, mid-rise antennas, all same-material (1 draw
  call/bldg, ~300 tris); fake lighting via vertex colors (sides 0.55, caps
  0.36). GOTCHAS: sign protrusion ≤280 (450-off-center wall base — longer
  crosses the road); sign y band ABSOLUTE 280–950 (2nd-story), %-of-tower
  floated signs at skyline; right-side sign UVs swap u ends or text mirrors.
  Tunables for John: glow_strength 0.9, fog-resist 0.55, haze alpha 0.13,
  sidewalk wide 3.2, sign chance 0.4.
  **PASS C TRIM SHEETS — LIVE 2026-07-02 (Fable),
  `docs/milestone_zone1_v8_trimsheets.png`, AWAITING JOHN'S PC VERDICT.**
  tools/env_pipeline/gen_trim.py generates trim_street (X-tileable storefront
  strip, crop bottom 7% pavement on install) + trim_upper (XY-tileable window
  grid) per zone → zone1/trim_street_01-03.png + trim_upper_01-03.png
  INSTALLED. env_3d trim mode: tower body wears upper tile at constant density
  (TRIM_WLEN=340 u/repeat), street band child quad 0..STREET_H=420 (3u proud).
  Absent trim files → whole-facade mode (fallback intact). PROMPT LEARNING:
  "orthographic architectural elevation photograph, wall fills entire frame" +
  neg "corner, alley, pavement, floor, depth of field" — round 1 without these
  baked street scenes/perspective in. KNOWN NIT: upper-tile repetition visible
  on long flat walls (raise TRIM_WLEN for bigger windows, or more tiles).
  **BUS SWAPPED 2026-07-02: John's Gemini NEON POSSUM-branded bus (from
  "download (1).png", rembg isnet cutout) is now bus.png; old bus backed up at
  obstacles/_candidates/raw/bus_pre_np_brand.png. New sprite is narrower
  (444×617 vs 628×700) — check 2-lane coverage on PC. birefnet-general
  DOES NOT LOAD in the ComfyUI venv (onnxruntime external-tensor error) — use
  isnet-general-use. txt2img REFUSES flat rear elevations of vehicles (2
  rounds) — img2img from a straight-on init is the pose lock, but dark-bg
  init murks the result; John's Gemini renders beat both. Obstacle pipeline:
  tools/obstacle_pipeline/gen_obstacle.py (txt2img + --init img2img modes,
  /view API fetch). GPU OOM (UR_RESULT_ERROR_OUT_OF_RESOURCES) hit when game
  + Chrome + ComfyUI share the Arc — restart ComfyUI (John's known ritual) and
  close the game window while generating.
  **RIDEABLE ART RULE (John, 2026-07-02): rideable vehicle sprites (car, bus,
  train) MUST be rendered from slightly above so the ROOF is visible — the
  player lands and runs on it. Train still procedural. Non-rideables can stay
  level.**
  **JOHN'S OVERNIGHT DROP — INSTALLED 2026-07-03 ~1am (Fable, John asleep).
  All compile-checked; John's source files untouched (copy only); old sprites
  in obstacles/_candidates/raw/*_pre_20260703.png:**
  - car.png ← CYBERRUNNER Gemini render (roof visible ✓ rideable rule)
  - trashcan.png ← weathered metal can ("eh idk.jpg")
  - cone.png ← circuit-board cyber cone (isometric-ish angle — may read
    rotated in-lane, John judges on PC)
  - CART ANIMATED: obstacles/cart_pusher_01..06.png (bottom row of John's
    12-frame sheet, fixed-grid slice for stable anchor) + obstacle.gd
    `_draw_cart_anim` (~8fps, hh×1.5, hitbox unchanged) replaces cart sprite
    + procedural pusher when frames exist; procedural fallback intact.
  - BEAM GATES WIRED (~2am): obstacles/beam_left/right/mid.png sliced from
    John's "download (3).png" (real alpha, top variant; auto box-detect via
    column alpha density) + obstacle.gd `_beam_parts()` texture mode in
    `_draw_beam` — endpoint boxes + tiled cable band, glow underlay + slide
    posts kept, full procedural fallback. `docs/milestone_beam_gates.png`.
    Box height 64*s — bump if John wants more presence. "download (4).png"
    (pylon-style gates, black bg) still unused — alt look if John prefers.
  - STAGED, NOT installed: dumpster crate (_candidates/gen_dumpster_crate.png,
    corner angle concern); two street scenes → zone1/_candidates/
    john_sky_scene_{a,b}.jpg (possible new sky plate — needs the 1080×1000
    horizon-pin crop math, do NOT blind-install).
  - BUS ANGLE FIXED (~1:30am, John's report "weird angle / hanging off"):
    baked lens convergence + roof recede + transparent bottom pad. PIL fix in
    place (exact bottom crop, 5% keystone, roof top-35% squashed ×0.75) —
    `docs/milestone_bus_straightened.png`, v1 cutout kept at _candidates/raw/
    bus_np_brand_v1.png. Edge-lane wide vehicles still touch the curb line —
    cosmetic, John judges. LESSON for all vehicle art: crop cutouts to EXACT
    alpha bottom (pad floats them), and prefer straight orthographic renders —
    lens convergence reads as tilt on the flat road.
  - MORNING CHECKLIST for John's PC run: v8 trim-sheet look in motion; new
    bus (straightened) / car / trashcan / cone in-lane; cart animation (spawn
    a cart); wall-tile repetition verdict; char-select cards STILL owed a tap
    test. John offered: Gemini logged in on Chrome for regens; his cell
    352-601-0676 + Home Assistant for reaching him if truly blocked.**
  **2026-07-03 MORNING (Fable): v8 APPROVED by John. Fable-endgame plan locked
  (access ends 7/7): 7/3 fixes below, 7/4 Zone 2 env to v8 bar + recipe,
  7/5 boss sheet ingestion (John makes boss sprite sheets), 7/6 Zones 3-5 +
  Android export smoke test, 7/7 handoff polish. docs/SUCCESSOR_HANDOFF.md
  is being built incrementally — successor reads THAT first.**
  **BUS STRAIGHTEN v2 + LATERAL MOVERS — DONE 2026-07-03 (Fable):**
  - bus.png re-straightened with a MEASURED edge-fit perspective warp (last
    night's eyeballed 5% keystone wasn't enough — left edge splayed 0.021
    px/px from baked yaw). Tool: tools/obstacle_pipeline/straighten_vehicle.py
    (reusable on any leaning vehicle cutout; prints slopes, writes _debug.png
    side-by-side; backup at _candidates/raw/bus_pre_straighten_20260703.png).
    Verified in-lane: verticals upright. Yaw flank sliver remains (flat
    transform can't un-turn 3D) — if John still dislikes it, Gemini regen:
    "straight-on orthographic rear view, camera at roof-edge height".
  - CART NOW CROSSES THE ROAD (John's ask "should be moving slowly across,
    not walking in place"): generic lateral-mover system in obstacle.gd,
    config key `lateral`: "cross" (jaywalks sidewalk→sidewalk, lateral_speed
    180, cart self_speed 140→0, frames H-mirror to face travel — John's art
    faces LEFT natively) | "swerve" (NEW moto_swerve type = PRD §6 swerving
    moto: blinking amber chevron telegraph 0.6s then one smoothstep lane hop,
    timing keyed to SECONDS-TO-ARRIVAL (SWERVE_LEAD 1.6) not distance, so
    it stays fair across the speed ramp). Collision + near-miss follow
    position.x automatically (they re-read it every frame — no changes).
    Verified: crossing moves + kills + mirrors (scratch captures, autorun bot
    can't dodge movers — expected). Tunables: lateral_speed per type,
    SWERVE_LEAD/TELEGRAPH/HOP consts. KNOWN NITS: crossing carts can pass
    behind an occluding bus (spawner occluder-lanes doesn't track movers —
    rare, cosmetic); PRD rolling barrel = future "bounce" mode, slot exists.
  - GOTCHA: Godot --write-movie will NOT create missing output dirs (fails
    exit 255, zero frames). mkdir first. Exit 255 with frames written = fine.
  **BUS "V-SHAPE" ROOT CAUSE FIXED — 2026-07-03 midday (Fable, John's report
  "busses at an angle to one another making a V"):** multi-lane SPRITES were
  spawning one CLONE PER LANE (spawner's per-lane loop predates real art) —
  every 2-lane bus was literally two level buses; their baked roof-perspective
  lines made the V. Now ALL multi-lane obstacles spawn as ONE wide instance
  (train inherits the fix). Same pass: (1) STAGGERED CONVOY per John's spec —
  35% chance a 2nd wide vehicle rides the complementary lane block 420–680
  world-px behind, same self_speed so the stagger never closes; occluder
  guard widens to all 3 lanes + last_arrival_t +0.55 for the pair.
  (2) occluder_lanes now recorded from the ACTUAL spawned block (used to
  re-roll its own random lanes in _try_spawn — pre-existing mismatch bug).
  (3) multi-lane sprites width-stretch to cover ≥95% of the collision span
  (scale_x in _draw_sprite_obj) so hitbox edges aren't invisible walls.
  Verified: docs check via scratch capture — single bus, 2-lane coverage, flat.
  **BUS REGEN INSTALLED same day:** John's Gemini round 3 delivered; winner =
  28b8f9ec...jpg (true orthographic rear elevation, symmetric, thin roof
  edge). rembg isnet cutout via ComfyUI venv python, exact-alpha crop →
  bus.png (436x494; prior straightened v2 kept at _candidates/raw/
  bus_straightened_v2_20260703.png). Verified in-game: upright + a convoy
  frame matching John's stagger spec. LESSON for straighten_vehicle.py
  output: SYMMETRIC ± edge slopes = the vehicle's own taper (do NOT warp);
  ASYMMETRIC = baked lean (warp). The 4 unused Gemini jpgs stay in
  obstacles/ (John's files, copy-only); candidate 7e97eaf5 = 2nd-best rear,
  20c36b2c/627839bb = roofy (rejected look), 53b7122f = FRONT view — usable
  for a future oncoming-traffic variant.
  **TRUE PINHOLE PROJECTION — THE BIG ONE, 2026-07-03 afternoon (Fable).
  John's videos (assets/sprites/Videos/Gameplay/20260703_1039*.mp4) showed:
  obstacles sliding left/right while approaching, bunching near the player,
  road flaring late. ROOT CAUSE: perspective.gd used THREE different pow
  easings (Y_POW 1.5 / S_POW 1.6 / X_POW 1.2) for approach, scale and lane
  fan — mutually inconsistent, so size grew on a different law than spacing
  and lanes were bowed. REWRITE: single projective weight() = 1/distance
  (normalized to 1 at player plane, R_FAR=7.0 ≈ 12000/1715 from env_3d
  calib); screen_y, converge_x, depth_scale ALL share it → lanes are
  straight rays, scale==spacing law (the Subway-Surfers property).
  Also: converge_x no longer clamps at p=1 (fan used to FREEZE past the
  player); progress_from_screen_y now returns p<0 for rows near the horizon
  (meaningful: road rows beyond spawn — do NOT clamp it); weight() clamps
  min distance so p>1.17 extrapolation lands below screen instead of
  flipping above the horizon. perspective_floor's 3 inline pow(p, X_POW)
  sites → Perspective.weight(p). env_3d SPLAY_PER_UNIT 0.0135→0.0 (it
  existed to chase the old 2D bow; road is straight now — if a chasm
  reappears tune sidewalk overshoot instead). Obstacles now SPAWN ~y746
  at scale 1/7 (below horizon line, in the haze band) instead of ON the
  horizon — correct 3D behavior, fade-in covers it. Verified: straight
  road edges, gate approach consistent, no chasm. AWAITING JOHN PLAYTEST —
  approach FEEL changed (hyperbolic growth: far things linger, near things
  grow fast).
  **PACING RETUNE same day (John playtest: "hit window off / road moving
  way fast at start / hitbox too big"):** strict-linear d(p) made the near
  field rush ~4x old and pushed the world-space hit window [1320,1640]
  visually ~355px up-screen (early hits = "hitbox too big"). Fix: d(p) is
  now QUADRATIC in (1-p) — slope NEAR_A=1.8 at the player plane (~1.2x old
  near speed), steepening to R_FAR=7 at spawn (deep horizon kept). Lane
  straightness unaffected (only requires x/y/scale to SHARE weight(), true
  for any d(p)). progress_from_screen_y inverts the quadratic (linear
  branch past the plane — parabola would double back, keep the p>1 guard).
  Collision window recalibrated [1320,1640]→[1360,1610] = same SCREEN
  contact band as the old curves. Ride window [1340,1700] + near-miss
  [1420,1560] re-derived: land within ~30px of old visuals, left alone.
  TUNABLES: NEAR_A (near-field speed, keep < R_FAR-1), R_FAR (horizon
  depth). If pacing changes again, RE-DERIVE the collision window via
  Perspective.screen_y — never eyeball it. AWAITING JOHN PLAYTEST.**
  **BUS v4 ROOF GRAFT same day (John: "need to see the top slightly at the
  angle the camera is at — you'd see that"):** flat-rear Gemini cut had ~no
  roof; the too-high variant (20c36b2c) had a great greebled roof. GRAFT:
  top 40% of the roofy render squashed to 16% of body height, width-matched,
  seam on the natural roof lip → bus.png (436×565). Backups in _candidates/
  raw/ (bus_flat_rear_20260703.png = pre-graft). Recipe works for any
  "need slight top view" vehicle: flat rear render + high render, splice at
  the lip. Remaining sideways-slide illusion on cars should now be GONE
  (projection fix) — John re-judges; if car still reads angled it's the
  car.png art itself (same regen/graft treatment).
  **PASS B (interior-mapping windows, MIT shaders exist for Godot) deferred —
  now unblocked in trim mode (upper tile = known window grid) but do it only
  after John approves v8 direction.**
  **PHASE 2 QUEUED — obstacle art at the new bar (John: "busses, trashcans,
  obstacles in general"):** all 8 zone-1 sprites exist in assets/sprites/
  obstacles/ (bus car moto trashcan dumpster cart cone barrier) — pure drop-in
  regeneration, obstacle.gd loads by id. NO-SLOP GATE: bus FIRST, John approves,
  then batch. Needs ComfyUI port 8199 open (JuggernautXL + neon LoRA, reuse
  tools/env_pipeline/gen_env.py API pattern; rear-view prompt in PRD §17).
  Zone 2+ obstacle ids have NO art (procedural fallback) — later.
  Voice lines: John may drop ElevenLabs mp3s in assets/audio/voice/zee/ (PRD §13 list).
  2. Zones 2–5 via `gen_env.py --zone N` + per-zone sky plates (need look-dev stills per
     zone — Gemini video or ComfyUI wide shot, crop with horizon-pin math above).
  3. Batch-2 LoRA tests one at a time: "JJ's Building style Cyberpunk", "PE Neon Sign".
  4. Boss portraits; then character roster per playbook §5.
  5. Voice lines: John generating via ElevenLabs into assets/audio/voice/zee/ (list in
     PRD §13) — convert to ogg + wire Sfx hooks when files appear.
- **SPRITES (status 2026-06-28):** Full how-to in `tools/sprite_pipeline/CHARACTER_MAKING.md`
  (cloning problem + LoRA fix, pipeline, view convention, Gemini prompts) — READ THAT, don't re-derive.
  Char art lives in `assets/sprites/Good Guys/<Name>/`.
  `player._load_textures(char_id)` (CHAR_SPRITE_FOLDERS) + `char_select_layer.gd` wired to those
  folders; missing frames fall back to `final/` (possum). Main menu rebuilt
  (`main._build_menu_hero`) — ZEE cutout over the city scroll.
  - The 2026-06-27 SD1.5 batch was SLOP — John rejected it, all of it removed from the char folders.
    Do NOT batch-gen low-quality and auto-pick. See [[feedback-no-slop-sprites]].
  - **WINNING method:** John makes one SPRITE SHEET per char (JuggernautXL); I slice it. Tools +
    full recipe in [[neon-possum-sprite-pipeline]] (slice_sheet.py chroma-key + assemble_zee.py).
  - **FOLDER SCAFFOLD (2026-06-28):** built a folder per master-list char from `ENEMIES_AND_CHARACTERS.md`
    — 30 new Good Guys + 30 new Enemies, each with a `_concept.txt` art brief. Drop Gemini sheets in. The
    12 goblin-girls are now ON the master list as "The Neon Crew (Core Roster)" with their real perks.
    Dupe resolved: hero Wire-Stripper→Lodestone (gem magnet), hero Glitched Hologram→Wraith (phasing);
    enemy versions keep clean names. ZOE + DR. HOODIE are both John's wife (Dr Hoodie = her DO path).
    5 cyborg bosses still separate from the 30-enemy list (zones 1-5).
    The 10 formerly-unnamed goblin-girls are named + moved into the lineup as Neon Crew: BYTE, WREN,
    ASH, ZARA, LUNA, RAVEN, ONYX, IRIS, VEGA, EMBER (placeholder names/perks). Empty `9 9 9 Unnamed`
    folder can be deleted (sandbox blocked auto-removal).
  - **VIEW CONVENTION:** gameplay = BACK VIEW (runs into track). Front/side = boss-intro cards only.
  - **DONE:** ZEE has good BACK-VIEW sprites in-game (run/jump/slide/death) from sheets 5754+7847
    via `assemble_zee_back.py`. Run cycle = 2 frames + H-mirrors. ONLY ZEE done; rest fall back to possum.
  - **2026-06-30: ZEE run+jump REDONE from originals (not video frames).** Old run_01-04 were
    blurry low-res ComfyUI cand/run2 outputs (the "keeps failing" batch) and jump.png didn't match
    style (had horns, rest of roster doesn't). Found the real source material in
    `assets/sprites/Good Guys/Zee/Do not delete do not move originals/` — 9 high-res (1684×2528)
    single-pose Gemini renders, fully consistent (twin pink/purple pigtails, green skin, torn
    crop-top, ripped jeans, no horns), matching death_face/death_butt's existing style. Used
    `tools/sprite_pipeline/assemble_zee_from_originals.py` to rembg-cutout 3 clean back-view run
    poses → run_01-03, mirrored run_01 → run_04 (4th source img was a turned 3/4 motion-blur shot,
    cutout grabbed a stray smoke streak — mirroring was cleaner than using it). slide.png /
    death_face.png / death_butt.png left untouched per John (slide = ball-roll, don't touch).
  - **Jump is now actually animated** (was previously ALWAYS one static texture + fake squash/
    stretch). Added `tex_jump_frames` array to `player.gd` (same pattern as `tex_ball_frames`,
    loads `jump_01.png`..`jump_04.png`, falls back to single `jump.png` if absent so other chars
    are unaffected). `_update_sprite()` now picks frame by `jump_velocity` sign: rising → jump_01
    (tucked launch), falling → jump_02 (extended/landing). ZEE has both; rest of roster falls back
    to the old single-frame behavior until they get jump_01/02 art too.
  - Originals folder also has 30 unused Zee videos/images (boss-fight test renders, an Oct-2025
    Grok batch, a grayscale realistic-style Gemini video) — not used today, available for later.
  - **NEXT:** rest of roster needs back-view sheets from John (same layout), then run through the
    same assemble pattern. Also worth giving everyone 2-frame jumps once they have base sprites.
    Slapstick screen-hit splats = future fullscreen death overlay, not sprites.
  - Dr. Hoodie (#13, healer: regen shield + extra revive w/ i-frames) is code-wired but has no
    sprites yet → falls back to possum until her sheet is done.
  - Then enemies: same treatment (they have no names yet).
- Difficulty: 2026-06-28 tightened to curb ~19k endless runs — root cause was the speed WAVE decaying back to start_speed every cycle (easy valleys). Fix in `main.gd` ramp: wave floor now ESCALATES with distance (`start_speed + distance*0.08`, cap max_speed-60). Config: max_speed 1050→1150, speed_increment 15→18, spawn_interval_min 0.85→0.78. NEEDS PLAYTEST to confirm feel; back these off if too brutal.
- Comedic death overlay (`main._play_screenhit`): full-screen face-plant/butt-hit splat on death. DORMANT until art dropped at `res://assets/sprites/ui/screenhit_face.png` + `screenhit_butt.png` (else straight to death screen). Slice these from the defeat-state sheets.
- Boss art: per-zone jumbotron portrait auto-overrides from `Enemies/<Boss Folder>/portrait.png` if present (else default). Drop a sliced portrait in Sentinel Prime/Transit Warden/Synapsis/Rat Queen/Apex folders to use.
- Sound pass: spring launch needs a "boing" SFX; hoverbike could have engine hum. Currently reuses jump/powerup.
- Death screen StatLabel Y offset (620) may need eyeballing in-game against ReviveButton.
- Mission mini-bar (MissionMini0/1/2) is at Y=1820 — test on device, may need nudge up.

**ANDROID EXPORT LIVE — 2026-07-03 (Fable). FIRST APK EVER: 195MB debug,
synced to John's phone via CrossDevice. Full toolchain + recipe + gotchas in
docs/SUCCESSOR_HANDOFF.md §8 (exclude_filter is load-bearing: without it the
APK is 1.68GB of archive art). project.godot: mobile renderer override +
etc2_astc ON (desktop unchanged). icon.png = quick Zee crop, replace before
Play. card_portrait.png files for char select are MISSING (deletion victim?)
— cards on fallback, John regenerating art anyway.
DEVICE BUGS FIXED 2026-07-03 evening: (1) splash hang = exclude_filter had
stripped main.tscn's ext_resource logo_intro.ogv — Videos/ now excluded
per-subfolder, Logo/ kept (grep .tscn deps before excluding!); (2) swipe
jumped 2 lanes = touch ALSO emits an emulated mouse event → player.gd
mouse branch now guards event.device != DEVICE_ID_EMULATION (same pattern
is harmless in main/_unhandled_input + char_select — idempotent taps).
AWAITING PHONE RETEST: middle lane, swipe feel, perf, audio.**


## Completed known-gaps (pruned from CLAUDE.md 2026-07-18)
- Comedic dumpster death: DONE. Grounded collision → "dumpster" cause → legs-up procedural draw, "BONK. 🗑️" death screen.
- Occlusion guard: DONE. `OCCLUDER_EXTRA=1.3s` + lane-based tracking in `obstacle_spawner.gd` — hazards blocked in occluder lanes until clear.
- Springboard: DONE. Standalone `springboard` obstacle + safe lane of wall_gap auto-launches player via `spring_launch()`. "spring" cleared signal → leap combo + missions.
- Hover bike: DONE. `State.HOVERBIKE`, orange Oppressor MkII procedural draw, 200px off ground, 7s gate, clears all ground hazards.
- Boss salvo orbs: DONE. `salvo_projectile=true` on obs → spinning yellow energy orb in `_draw_npc()` instead of goblin.
- Character perks: DONE. All 12 wired mechanically. See player.apply_perk() + main._apply_char_perk().
- Missions: DONE. 7 new templates (spring, hoverbike, near_miss, boss_hit ×2). All events report to Missions autoload.
- Audio: DONE. All 6 files converted to .ogg (music 738KB→107KB), sfx.gd updated.
- NPC variety: DONE. npc_small (fast/blue/120pts), npc_big (orange/200pts, zone 2+), npc_gold (rare/400pts, zone 3+).
- Roof gems: DONE. `main.spawn_roof_gems()` called from `player.mount_roof()` — 5 teal gems staggered ahead on the roof.
- Mission mini-bar: DONE. MissionMini0/1/2 labels in HUD, updated in `_update_mission_minibars()` each frame.
- ZOE magnet ring: DONE. Soft purple `draw_arc` in `player._draw()` when `perk_passive_magnet == true`.
- Boss intro card: DONE. 1.2s title card (zone name + boss name + "INCOMING") via `_boss_intro_card()`, fades before lasers start.
- Boss unique patterns: DONE. Each zone boss has a distinct `_pick_lanes()` strategy (SENTINEL=sweep sides, TRANSIT=pincer, RAT QUEEN=center on odd, SYNAPSIS=rotating triples, APEX=enraged all-3).
- Seeded combos: DONE. 12% chance after a springboard → queues elec_high or wall_gap as a follow-up (~0.9s after spring's arrival), 18s cooldown between combos.
- RIX revive: DONE. Uses `revive_cap` local var (4 for RIX, 3 otherwise) instead of `revives_used = -1` hack.
