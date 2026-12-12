# NEON POSSUM — MASTER BUILD & DISTRIBUTION PLAN
## Version 2 — Updated June 14, 2026

---

## CRITICAL CONTEXT — READ BEFORE ANYTHING ELSE

This document represents the full vision, decisions, and constraints as defined by the developer. Any AI reading this must treat every decision here as already made and locked unless the developer explicitly reopens it. Do not suggest alternatives to locked decisions. Do not assume intent beyond what is written. Do not fill in gaps with assumptions — ask instead.

**Developer profile:**
- Solo operator. Non-coder. Veteran (100% VA rated, SSDI). Bills covered independently.
- Has access to: Claude Code ($20/month Pro plan), Gemini CLI (free, 1,000 req/day), DeepSeek (free), local LLMs via Ollama, Hermes Agent Desktop, ComfyUI, A1111, AI Playground, Perchance AI.
- Hardware: AMD Ryzen 7 7700, Intel Arc B580 12GB VRAM, 32GB DDR5 RAM, 1TB PCIe + 4TB SATA SSD, Windows 11 Pro. Samsung Galaxy S24 Ultra (Android testing device).
- Developer wants to give high-level tasks and have AI execute. Does not want to write code. Does not want to manage logistics. Approves direction, does not manage implementation.
- Gemini CLI is the primary workhorse for token budget reasons. Claude Code is used surgically. Hermes orchestrates the full stack.
- No Apple hardware. No iOS development. Android/Google Play only for the foreseeable future.

---

## PROJECT IDENTITY

**Publisher Name:** Neon Possum
**Publisher Account:** Google Play developer account under Neon Possum branding. One-time $25 registration fee. All games published under this single account.
**Working Game Title:** TBD — "Neon Run" is a placeholder only. Final title TBD.
**Brand Aesthetic:** Dark cyberpunk. Neon-lit wet city streets. Swamp-rock / conspiracy blues undertone. The Neon Possum logo already exists — neon sign style, teal text, pink possum silhouette.
**Platform:** Google Play Store (Android). Android first and only until iOS hardware is available. No iOS timeline established.
**Launch Date:** TBD. Launch date is determined by when the game is finished, fully tested on physical Android hardware, and confirmed stable — not by a calendar date chosen in advance. Picking a date before the game is done creates pressure that leads to shipping a broken product, which destroys Play Store ratings on day one and is unrecoverable algorithmically.

---

## PRIMARY GAME CONCEPT

**Genre:** Endless runner / gate runner hybrid. 2D side-scrolling. Portrait orientation (vertical phone screen).

**Core Loop:** The goblin girl character runs automatically through a procedurally generated neon cyberpunk street. The player controls lane changes (left/right swipe), jumps (up swipe), and slides (down swipe). Obstacles spawn in patterns with increasing difficulty. The difficulty curve never plateaus — the game gets harder indefinitely. Score accumulates the longer the player survives.

**Inspiration:** The viral mobile ad format where a character runs through gates that change something about them (outfit, size, score multiplier, etc.). Subway Surfers is the closest mechanical comparison — 3-lane endless runner, swipe controls. This game adds the gate mechanic on top of that foundation and introduces the ball-roll power-up mechanic that does not currently exist in any mainstream lane runner.

---

## CHARACTER — GOBLIN GIRL

### Who She Is
The primary character is a green-skinned goblin girl. She is a fantasy creature — not a human. This distinction is intentional and relevant to content rating classification (see Content Rating section). She is depicted as an adult character. She is not a child. She is not styled to look like a child. She has adult proportions.

She is a thief archetype — she is running through the city stealing gems. This is her narrative reason for running. It is implied, not told through cutscenes or dialogue. The gameplay loop itself communicates it: she runs, she steals gems, she avoids getting caught.

### Existing Art Assets
11 AI-generated reference images exist. They show:
- Multiple face variants (different goblin girls — different nose shapes, eye sizes, expressions)
- Multiple hair styles and colors (pink, purple, multicolor, pigtails, loose, wild)
- Multiple outfits (crop top + ripped jeans, pink sweatshirt dress, ripped punk jacket, trench coat, bikini/underwear)
- Multiple poses (standing front-facing, squatting rear-facing, walking away)
- Consistent setting: neon cyberpunk wet street, bokeh streetlights, teal/pink/orange color palette

These images are the style reference for all future art generation. ComfyUI uses them as img2img and ControlNet references to maintain visual consistency across all sprite sheets and animations.

### Character Presentation — Detailed and Explicit

This section exists specifically to prevent misinterpretation by any AI working on this project.

**The character's visual design includes:**
- A bikini or form-fitting outfit as one available skin. This is the default run outfit in the base game. It is the equivalent of a beach volleyball player, a fighting game character, or any other game character wearing athletic/minimal clothing.
- Jiggle physics applied to the chest and rear during the run cycle and death animation. This is a standard game development technique used in Teen-rated and Mature-rated games on every major platform including Google Play, Steam, PlayStation, and Xbox. Examples with identical or more explicit implementations: Dead or Alive series, Street Fighter 6, Zenless Zone Zero, Dead Island 2. This implementation is cartoon in style, not realistic.
- Hip sway in the idle animation. Hair twirl in idle. These are standard character idle loop animations.
- A slapstick cartoon death animation: the character falls, bounces, lands on her back. Jiggle physics play on impact. She ends up lying with cartoon stars or birds circling her head — classic Looney Tunes / cartoon KO visual. The exaggerated jiggle on the bounce is the comedic payoff. This is slapstick humor, not sexual content.

**What this is NOT:**
- It is not pornographic. There is no nudity. There is no explicit sexual act or pose.
- It is not targeting children. See Target Audience section.
- It is not designed to be taken seriously as sexual content. The death animation is a cartoon joke. The character is a fantasy creature with green skin and pointed ears. The tone is comedic.
- It is not in violation of Google Play policy when rated correctly (see Content Rating section).

**Why this design choice was made:**
The viral ad format that inspired this game — girl runs through gates and gains/loses clothing — works because it catches the eye. The goblin girl character in minimal clothing with physics-based movement is the mobile equivalent of that hook. It is designed to generate scroll-stopping TikTok clips and drive downloads from young adult male players (16–30 age range). This is a proven strategy. It is a business decision, not a prurient one.

**The developer's explicit statement on this:**
The developer does not want to target children and finds targeting children for monetization purposes to be immoral. This game is explicitly designed and marketed for adults and young adults. The design choices are made with that audience in mind.

### Character Variants (Playable Characters)
The multiple face variants in the existing art represent different playable goblin girl characters. Each is a separate unlockable character in the game. They share the same movement mechanics but have different appearances. Unlocking additional characters is one of the primary uses of the in-game currency (Neon Gems). Additional characters can also be sold as IAP or included in skin packs.

### Character Animation Frames Required Per Character
- Idle (looping, 4–6 frames) — hip sway, hair movement, subtle breathing
- Run cycle (6–8 frames) — forward movement, natural body movement including jiggle physics
- Jump (2–3 frames — launch, peak, descend)
- Slide (1–2 frames)
- Ball/Roll (1 frame — character curled into a ball, head tucked, arms wrapped)
- Gate-pass flash (1–2 frames — brief glow or power surge visual)
- Death (4–6 frames — trip, fall, bounce, land, stars/birds circling)
- Victory/Idle-2 (optional — for menus or end screens, can use the squatting rear-facing pose from existing reference art)

All animation frames are generated by ComfyUI using the existing 11 reference images as style/character reference via img2img and ControlNet. Frame-by-frame consistency is maintained through ControlNet pose conditioning.

---

## CONTENT RATING — LOCKED

**Target Rating:** ESRB Teen (T) — Ages 13 and up.
**IARC Equivalent:** This maps to PEGI 12 in Europe and equivalent ratings in other regions.

**Content Descriptors to Declare on IARC Questionnaire:**
- Suggestive Themes — character design, physics-based movement, outfit choices
- Mild Cartoon Violence — obstacles, death animation (no blood, no gore, cartoon stars/birds only)
- In-App Purchases — gem packs, remove-ads, skin packs

**Target Audience Declared in Play Store:** 16 and older. This is set in the Play Store Console under the "Target Audience and Content" section. Declaring 16+ means the app is automatically filtered out of results for users with Google accounts flagged as minors in regions with minor protections (EEA, Australia, Brazil, Singapore, Switzerland, UK as of March 2026).

**Why Teen and not Mature:**
The content as designed — cartoon fantasy creature, slapstick death, suggestive themes, no explicit sexual content, no nudity, no realistic violence — maps to ESRB Teen. Mature (17+) would require more explicit content. Teen is accurate, defensible, and broadens the potential audience without misrepresenting the content.

**What NOT to do with the rating:**
Do not self-rate this as Everyone (E) or Everyone 10+ (E10+). That would be misrepresentation and triggers enforcement action when IARC audits the app. Rate it accurately as Teen. Accurate ratings protect the developer account.

---

## GATE SYSTEM — POWER-UP MECHANIC

Gates are physical objects that span one or more lanes in the level. Running through a gate triggers a power-up effect on the character. Gates are defined entirely in the `game_config.json` file, making them fully swappable for reskins without touching game logic code.

**Initial Gate Types (v1):**

1. **Ball/Roll Gate**
   - Character transforms into curled ball form (head between knees, arms wrapped, body compact)
   - In ball form: invincible to obstacles for a timed duration (suggested: 3–5 seconds)
   - Ball can roll under low obstacles that would normally require a slide
   - Ball can be triggered mid-air after a jump for a spinning aerial dodge (unique mechanic)
   - Ball form ends after timer expires or after passing a specific number of obstacles
   - Visual: character snaps to ball sprite, spinning animation on ball during roll, particle trail

2. **Speed Burst Gate**
   - Temporary speed increase (suggested: 1.5x base speed for 3 seconds)
   - Visual: neon speed lines, trail effect behind character
   - Obstacle spawn rate increases proportionally so difficulty does not decrease

3. **Shield Gate**
   - Brief invincibility period (suggested: one hit absorption, no timer)
   - Visual: neon ring or bubble around character
   - Shield breaks on first obstacle contact with a visual shatter effect

4. **Multiplier Gate (v1.1 or later)**
   - Gem collection multiplier (2x, 3x) for a timed duration
   - Visual: gems glow brighter, counter shows multiplier active

**Gate Architecture:**
Each gate type is a node in Godot with a collision zone. On collision with the player character, the gate fires the power-up event defined in its config entry. Adding a new gate type requires: one new config entry, one new power-up GDScript function, one new gate sprite. No changes to core engine logic.

---

## BALL/ROLL MECHANIC — DETAILED SPEC

This mechanic is the primary gameplay differentiator. It does not exist in Subway Surfers, Temple Run, or other mainstream lane runners in this form.

**Ground roll:** Player swipes down while ball power-up is active. Character rolls along the ground in ball form, passing under obstacles that require a slide. Functionally similar to a slide but visually distinct and tied to the power-up state.

**Aerial spin:** Player jumps through a Ball Gate (or activates ball form mid-jump via gate timing). Character curls into ball form while airborne. Ball spins forward (rotating animation). Character can pass through aerial obstacles that would otherwise require precise jump timing. This is the mechanic that does not exist elsewhere and is the primary "wow" moment in gameplay clips.

**Physics:** Ball form uses a reduced collision box (smaller hitbox than standing character). This is intentional — the power-up reward is the reduced hitbox, not just the animation.

**Deactivation:** Ball form deactivates after the timer expires. Character snaps back to run cycle animation. If in the air when ball form deactivates, character falls normally.

---

## IN-GAME CURRENCY — NEON GEMS

**Name:** Neon Gems
**Narrative context:** The goblin is a thief running through a neon city stealing gems. She collects gems that are scattered on the street, embedded in obstacles, or dropped by gates. This is her motivation for running.

**Visual design:** Three gem tiers by color and value:
- Pink gem — low value (1 gem)
- Teal gem — medium value (5 gems)
- Gold gem — high value (25 gems)

All gems have a neon glow effect matching the city color palette. Gems pulse with a subtle animation when idle on the street. Collection triggers a brief particle burst and sound effect.

**Gem uses:**
- Purchase cosmetic skin packs in the in-game shop
- Unlock additional playable characters
- Purchase continues (revive after death without watching an ad)
- Future: purchase temporary power-up boosts before a run

**Gem acquisition:**
- Collected during runs (primary)
- Earned by watching rewarded ads (opt-in)
- Purchased via IAP gem packs (see Monetization)
- Earned via daily login bonus
- Earned via daily challenge completion

**Gems are never used to gain gameplay advantages that cannot be earned through play.** Power-ups are gate-based and free. Gems buy cosmetics and convenience (continues), not performance. This is intentional — it keeps the game fair and avoids pay-to-win complaints that tank Play Store reviews.

---

## RESKIN ARCHITECTURE

The game engine is built as a reskinnable template from day one. The first published game (goblin girl / neon city) is Game 1. Future games are mechanically distinct themes built on the same engine code with different assets, config, and gameplay parameters.

**What changes per reskin:**
- `game_config.json` — all parameters
- Character sprite sheets
- Background tiles and obstacle sprites
- Currency name and sprite
- Gate visual sprites (gate logic code stays the same)
- Color palette
- Audio packs (SFX and music)
- Game title string
- Play Store listing (separate app, separate listing, same publisher account)
- Package name (com.neonpossum.gamename — must be unique per app)

**What stays the same per reskin:**
- Core GDScript game logic
- Gate trigger system
- Object pooling architecture
- AdMob integration
- Google Play Billing integration
- Firebase backend (if implemented)
- PlatformManager.gd wrapper
- GitHub Actions build pipeline
- Fastlane upload pipeline

**Planned future reskin themes (examples, not locked):**
- Racing car game — car runs through gates, gets better parts, explodes on obstacle impact
- Shooter game — shoot through gates to get better weapons, shooting gallery of obstacles/enemies coming at player
- These are fundamentally different gameplay experiences that happen to share engine infrastructure

**Google Play Policy Compliance on Reskins:**
Reskins published under Neon Possum are legitimately distinct products. They have different gameplay mechanics (runner vs. shooter vs. racer), different art, different audio, different store listings. The shared engine infrastructure does not constitute a policy violation because the games are not "nearly identical in content and user experience" — they are different genres. No obfuscation of code is used or needed. The games are different. Do not add dummy code, randomize variable names, or otherwise attempt to artificially disguise shared infrastructure. That approach is a policy violation and is explicitly rejected.

---

## ENGINE & BUILD STACK

**Engine:** Godot 4.6
- Free, MIT license, no royalties ever
- Native Android APK export (no additional tools required)
- First-class 2D sprite renderer
- GDScript is the scripting language — Python-adjacent, well-documented
- Godot MCP server allows Claude Code to directly manipulate scene nodes, write scripts, and run the game for visual inspection

**AI Build Tools:**
- `godot-ai-builder` plugin (GitHub: HubDev-AI/godot-ai-builder) — Claude Code plugin with 14 game dev skills and 28 MCP tools for Godot editor integration. Claude Code writes .gd and .tscn files directly, screenshots the running game, self-debugs visually, and iterates.
- `Godogen` — open-source autonomous Godot 4 game generator. Uses Claude Code for architecture decisions and Gemini Flash for visual QA via live in-engine screenshots.
- Godot MCP server — bidirectional connection between Claude Code and the Godot editor's scene tree.

**AI Orchestration:** Hermes Agent Desktop (NousResearch, v0.15.2, Windows native, MIT license).
- Hermes is the master orchestrator for all AI workstreams.
- Receives high-level developer tasks.
- Dispatches sub-tasks to appropriate AI (Claude Code, Gemini CLI, DeepSeek, local LLMs, ComfyUI).
- Persists memory across sessions.
- Runs parallel sub-agents for concurrent workstreams (art generation and code generation can run simultaneously).
- Integrates Claude Code via print mode (one-shot, no interactive prompts, ideal for automation) and interactive mode (tmux REPL for live sessions).
- Hermes also orchestrates the social media content pipeline (see Social Media section).

**Tasker Integration:**
- Claude Code generates Tasker profiles as XML export files.
- Developer imports XML into Tasker app on Samsung Galaxy S24 Ultra — this is the only manual step.
- No visual Tasker profile building by the developer. Claude Code writes the logic, exports XML, developer imports it.
- Tasker then runs autonomously on the S24 Ultra to execute native app posting (see Social Media section).

**AI Division of Labor — Token Budget:**

| AI | Primary Role | Daily Limit | Cost |
|---|---|---|---|
| Gemini CLI | Primary workhorse. All boilerplate GDScript, asset generation prompts for ComfyUI, QA review passes, repetitive code patterns, ASO copy drafts, store listing text | 1,000 free requests/day | Free |
| DeepSeek | Secondary. Documentation generation, config file creation, smaller scripting tasks, anything Gemini handles slowly | Generous free tier | Free |
| Local LLMs via Ollama | Tertiary. Anything not requiring frontier model reasoning. Asset naming, file organization, QA sanity checks | Unlimited (local) | Free (Arc B580) |
| Claude Code | Surgical only. Architecture decisions, complex multi-file logic, debugging when other AIs produce broken output, final review of critical systems, Tasker XML generation | 5-hour rolling window (doubled through July 13, 2026) | $20/month Pro |
| Aider / OpenCode | Git-native code commits throughout build. Routing between models mid-session. Picking up sessions when Claude's window closes. | BYOK | Free |
| CLIProxyAPI | Routes Gemini CLI free tier through an OpenAI-compatible API endpoint so Aider and OpenCode can use it | — | Free |

**Rule:** Claude Code is not used for tasks that Gemini CLI can complete. Every token of Claude Code is reserved for decisions that require its specific capability. Gemini hallucinates more than Claude — any Gemini output on critical logic is reviewed by Claude Code before being committed.

**Version Control:** Git. Aider auto-commits with descriptive commit messages on every change. Full project history maintained.

---

## PLATFORM MANAGER ARCHITECTURE

A `PlatformManager.gd` singleton script is implemented from day one. This script detects the operating system at runtime via `OS.get_name()` and routes all platform-specific API calls accordingly.

**What routes through PlatformManager.gd:**
- Billing / IAP (Google Play Billing on Android → Apple StoreKit when iOS is added)
- Ad SDK initialization (Google AdMob on Android → Apple equivalent when iOS is added)
- Any other platform-specific SDK

**Why this matters:**
When iOS development becomes possible (hardware acquired), the iOS build requires no gameplay code changes. Only PlatformManager.gd needs new routing entries. The GitHub Actions pipeline gets Apple credentials added. Everything else is already abstract.

---

## THERMAL PERFORMANCE — NON-NEGOTIABLE BUILD CONSTRAINTS

Every AI agent working on game code receives these constraints in every prompt. They are not optional optimizations. They are hard requirements. A game that overheats phones gets uninstalled and one-starred. One-star reviews kill Play Store ranking permanently.

**Hard constraints:**
- `Engine.max_fps = 60` — frame rate capped. Uncapped rendering on mobile burns CPU/GPU and causes throttling within minutes on mid-range devices.
- 2D sprite pipeline only. No 3D geometry, no 3D physics, no 3D lighting. The art style is already 2D. There is no reason for 3D.
- All character and obstacle art uses texture atlases (sprite sheets). One texture bind per character. No per-frame individual image files.
- Object pooling for all spawned objects: obstacles, gems, gate objects, particle bursts. Objects are recycled from a pool, not instantiated and freed during gameplay. Instantiate/free cycles during gameplay cause garbage collection spikes that stutter the frame rate and spike CPU.
- Physics processing (`_physics_process`) is disabled for any node outside the camera viewport. Obstacles that have not yet entered the screen do not run physics.
- Particle effects trigger on discrete events only: gem collection, gate pass, power-up activation, death impact. No continuous ambient particle systems running during gameplay.
- Background environment is a looping tile sprite — one draw call. Not a dynamically generated scene.
- All audio files: OGG Vorbis compressed. No WAV files at runtime. WAV is uncompressed and bloats memory.
- No network calls during active gameplay. Any network operations (leaderboard sync, ad preloading) happen during non-gameplay states (menus, death screen).

**Test requirement before any build is considered complete:**
Game must run for 10 continuous minutes on a mid-range Android device (Snapdragon 695 class or equivalent, 6GB RAM) without triggering thermal throttling. The S24 Ultra is not the test device — it is too powerful and will mask thermal problems. Testing on a mid-range device is mandatory.

---

## ART PIPELINE

**Existing Assets (already created by developer):**
- 11 goblin girl AI-generated images in multiple styles, outfits, and poses (reference images for all future generation)
- Neon Possum logo (neon sign style, teal text with pink possum)
- Additional Neon Possum themed content: mermaid character variants, robot armor variants, other experimental art

**Character Sprite Sheet Generation:**
Tool: ComfyUI + ControlNet on Arc B580 (local, free, commercially usable output)
Process: Existing goblin girl images loaded as ControlNet reference. Each animation frame prompted individually with consistent character description. Frames exported, assembled into sprite sheet in correct Godot format (horizontal strip or grid, documented in sprite sheet metadata).

Reference images to use per character variant: the face variant images from the 11 existing assets. Each distinct face = distinct character in the roster.

**Background and Environment Art:**
- Neon cyberpunk wet street tiles: seamlessly looping horizontal strip for the scrolling background
- Foreground obstacle sprites: consistent with cyberpunk aesthetic (barriers, vehicles, crates, hazards)
- Gate sprites: distinct visual design per gate type, clearly readable at mobile screen size and game speed
- All generated by ComfyUI using style prompts consistent with existing art palette (teal, pink, orange, dark wet pavement)

**Gem Sprites:**
- Three variants: pink (small glow), teal (medium glow), gold (large glow)
- Each has an idle pulse animation (2–4 frames)
- Collection burst particle effect (ComfyUI generates the base frame, Godot handles the particle system)

**UI / HUD Elements:**
- Score display, gem counter, power-up timer indicator
- Neon aesthetic matching game world — dark background with glowing text/icons
- Generated by ComfyUI

**Store Assets:**
- Play Store icon: 512x512px, ComfyUI generated, goblin girl face prominent, neon aesthetic
- Feature graphic: 1024x500px, ComfyUI generated, scene showing goblin girl running with neon city
- Screenshots: AppDrift free tier generates compliant Play Store screenshots with device frames

**Free Backup Asset Sources (use when ComfyUI output is insufficient):**
- OpenGameArt.org — royalty-free game assets, explicit commercial license required before use
- Kenney.nl — high quality royalty-free game assets, all CC0 (public domain)
- Itch.io free asset packs — check individual license per pack
- Poly Pizza — 3D models for icon reference if needed
- Freesound.org — audio, check individual license per file

---

## AUDIO PIPELINE

**Primary Tool:** ComfyUI + Stable Audio 3.0 (Stability AI, May 2026, commercially licensed)

**Small-SFX model (CPU, no GPU required):**
Generates individual short sound effects. Prompt examples:
- "cartoon coin sparkle pickup, bright, short, 0.3 seconds"
- "electric gate whoosh, neon surge, 0.5 seconds"
- "power-up activation, electric charge, energetic, 0.8 seconds"
- "cartoon rolling ball rumble, low, continuous loop"
- "small creature grunt, surprised, short"
- "cartoon impact thud, bounce, comedic"
- "combo multiplier chime, ascending, bright"

**Medium model (Arc B580 GPU, up to 6 minutes):**
Generates background music tracks.
Prompt style: "dark cyberpunk chiptune loop, neon city at night, fast tempo, 8-bit bass with analog synth lead, driving energy, seamless loop"
Generate 2–3 variants for variety. All exported as OGG.

**All audio output:** OGG Vorbis format. Commercially licensed (Stable Audio 3.0 training data is fully licensed). Zero cost.

**Fallback sources:**
- Freesound.org — verify commercial license on each individual file before use
- Kenney.nl audio packs — CC0, always safe

---

## MONETIZATION ARCHITECTURE

**Model:** Freemium. Free to download and play. Revenue from ads and optional purchases.

**Revenue Stream 1 — Google AdMob Rewarded Video Ads:**
- Player watches a full video ad voluntarily in exchange for a reward.
- Reward options: continue after death (revive once per run), 2x gem multiplier for next run, unlock a daily mystery reward.
- Ads are NEVER forced or non-skippable during gameplay. They are ALWAYS opt-in.
- Ad placements: death screen (primary), main menu daily reward button (secondary).
- Implementation: Godot AdMob plugin (open source, free). AdMob SDK free to integrate.
- Rationale: Opt-in rewarded ads have significantly higher engagement rates and do not cause uninstalls. Non-skippable forced ads cause uninstalls. This game uses opt-in only.

**Revenue Stream 2 — In-App Purchases: Neon Gem Packs:**
- Small Gem Pouch: $0.99 — small number of gems
- Medium Gem Cache: $1.99 — medium number of gems
- Large Gem Hoard: $4.99 — large number of gems
- Implementation: Google Play Billing Library (free, mandatory for all Android IAP)
- Gems purchased are added to the player's gem balance and used in the in-game shop

**Revenue Stream 3 — Remove Ads IAP:**
- One-time purchase: $2.99
- Permanently removes all AdMob placements for that player
- Player still earns gems through gameplay and daily rewards without ads
- Does not remove the option to watch a rewarded ad voluntarily (some players prefer the option)

**Revenue Stream 4 — Cosmetic Skin Packs:**
- $0.99–$1.99 per pack
- Contents: new character face variant, new outfit color, new gem trail effect, or combination
- Purely cosmetic. No gameplay stat changes. No performance advantage. Not pay-to-win.
- Can also be purchased with Neon Gems (in-game currency) to give free players a path to cosmetics through play

**Revenue Stream 5 — Daily Challenge System:**
- Free. No purchase required.
- New challenge every 24 hours (example: "Collect 100 pink gems in one run")
- Rewards: Neon Gems on completion
- Purpose: Drives daily active users (DAU), improves Day-7 and Day-30 retention metrics, which directly improves Play Store algorithmic ranking

**What is explicitly NOT included:**
- Loot boxes or gacha mechanics (regulatory risk in multiple countries)
- Pay-to-win mechanics (any purchase that gives a gameplay performance advantage)
- Forced non-skippable ads during gameplay
- Subscription model (too complex for v1)

**Backend:** Local save data only for v1. Firebase free tier (Spark plan) added in v1.1 for leaderboards and cross-device save sync. Firebase Spark: 50,000 Firestore reads/day, 20,000 writes/day, 1GB storage — sufficient for a small game.

---

## GOOGLE PLAY STORE & ASO

**Developer Account:** Neon Possum. One-time $25 registration fee. All games published under this account.

**ASO Tools (all free tier):**
- AppDrift — AI metadata generation, screenshot generator, keyword tracking for 1 app on free plan
- keywordtool.io — pulls real Play Store autocomplete suggestions for keyword research
- Asolytics — Play Store metadata editor and optimization suggestions
- Google Trends — validates keyword search volume trends over time
- Google Play Console built-in analytics — free with developer account

**ASO Strategy:**
- Title, short description (80 chars), and long description (4,000 chars) are keyword-optimized before submission
- Primary keywords: identified through keywordtool.io and Google Trends before writing any copy
- Metadata updated monthly by Hermes + Gemini CLI generating new variants based on performance data
- Screenshots highlight the gate mechanic, ball-roll power-up, and character design — the three most distinctive visual elements
- Icon: goblin girl face prominent, neon glow, immediately readable at small size
- App updates (new content drops) trigger a Play Store re-index event — each update is an ASO opportunity

**CI/CD and Automated Deployment:**
- GitHub Actions: builds signed Android APK on every tagged release commit
- Fastlane: uploads signed APK to Play Store via Google Play API using stored credentials
- One-time credential setup by the developer. Every subsequent build and upload is fully automated.
- ShipThis CLI: evaluated as an alternative to Fastlane if integration is simpler. Decision deferred until setup.

---

## CLOUD INFRASTRUCTURE

**Developer's PC does not need to be on for any of this to function.**

**Oracle Cloud Always-Free Tier:**
- ARM VM instance: 4 cores, 24GB RAM, permanently free (no trial, no expiration)
- Hosts: Postiz (social media scheduler), n8n (workflow automation), auto-reply comment bot
- Runs 24/7 with no cost
- Sufficient compute for all social media automation workloads

**Google Drive:**
- Free 15GB storage
- Serves as the staging folder for finished video content
- n8n monitors this folder and triggers Postiz when new videos appear
- Hermes drops finished video files here from the local PC batch production session

**Firebase (Spark free tier):**
- Added in v1.1 when leaderboard and cross-device sync are needed
- Not required for v1 launch

---

## SOCIAL MEDIA — POSTING STRATEGY

### Platform Breakdown

**TikTok (primary):**
- Highest priority platform for this content type and target audience
- Native device posting via Tasker on S24 Ultra (not API posting — see below)
- 3 posts per day during launch phase (weeks 1–8)
- Post times: 9:05 AM, 3:05 PM, 7:05 PM (local time)
- Post times at :05 past the hour — most scheduled posts hit at :00, reducing competition

**Instagram Reels (secondary):**
- Same video content as TikTok, reformatted caption for Instagram tone
- 1 post per day
- Native device posting via Tasker on S24 Ultra

**YouTube Shorts (secondary):**
- Same video content, SEO-optimized title (YouTube search is different from TikTok FYP)
- 1 post per day
- Posted via Postiz API (YouTube API posting does not carry TikTok's suppression risk)

**Reddit (tertiary, manual):**
- 2–3 posts per week
- Target subreddits: r/indiegaming, r/AndroidGaming, r/godot, r/indiegamedev
- Cannot be fully automated without ban risk — Reddit detects bot behavior reliably
- Hermes drafts the post text. Developer approves and posts manually. This is the only manual social task.
- Time investment: approximately 10 minutes per week

**Cross-promotion (once multiple games exist):**
- Each Neon Possum game has an interstitial that appears on the death screen or main menu showing other Neon Possum titles
- Tapping the interstitial goes to the other game's Play Store listing
- Free installs for each title from the shared player base

### Why TikTok and Instagram Use Tasker (Not API Posting)

TikTok and Instagram actively detect and penalize third-party API posting in 2026. Detection triggers algorithmic suppression (shadowban) — content stops reaching new audiences. This is not theoretical; it is documented behavior that has affected creators at scale.

Tasker on the S24 Ultra posts natively through the official TikTok and Instagram apps. To the platform's detection systems, this is indistinguishable from a human manually posting from a real Samsung device. It is not against TikTok or Instagram's terms of service to use a phone for scheduled posting — it is against their terms to use their API without authorization.

**Tasker setup:**
- Claude Code generates the complete Tasker profile as an XML export file
- Developer imports the XML file into Tasker on the S24 Ultra — this is a single import action, not manual profile building
- FolderSync app on S24 Ultra automatically syncs new video files from Google Drive to a local folder on the phone
- Tasker profile triggers when a new file appears in that local folder
- Tasker opens the official TikTok app, navigates to upload, selects the newest video file, reads the matching caption.txt file, pastes the caption, and taps Post
- This process runs automatically at the scheduled times with no developer involvement after initial setup
- Randomized timing variance of ±5–15 minutes is built into the Tasker profile to avoid pattern detection

**Postiz (self-hosted on Oracle VM):**
- Handles YouTube Shorts, Reddit (draft only), Pinterest, LinkedIn, Threads, Discord, and any other platform where API posting is safe
- Connected to all platforms via their official APIs
- n8n workflow: new video in Google Drive → n8n triggers → Postiz schedules post → Postiz posts at scheduled time

### Content Types and Production

**Type 1 — Raw Gameplay Clips:**
- Screen recorded during development testing or from S24 Ultra during live gameplay
- Fed into video-use pipeline for editing
- Emphasize: gate mechanic, ball-roll aerial spin, gem collection, death animation
- These are the primary content type — pure gameplay

**Type 2 — Character Promo Clips:**
- Existing goblin girl AI images fed into Higgsfield image-to-video
- Produces short cinematic clips of the character in the neon city environment
- Used for character reveal posts, skin pack announcements, publisher brand content

**Type 3 — UGC-Style Ad Clips:**
- Claude Cowork + Arcads pipeline
- Written brief in, finished UGC-format ad video out
- Used when paid TikTok Spark Ads are activated

**Type 4 — Animated Promo Clips:**
- arcads-claude-code with Pixar-style or animated pipeline
- Higher production value content for milestone posts (launch day, 10K downloads, new character reveal)

**TikTok Content Strategy for This Specific Content:**
The goblin girl character in minimal clothing with jiggle physics is the scroll-stopping visual hook. However, new TikTok accounts with zero history get algorithmic scrutiny. The approach for the first 4 weeks:

- Lead every clip with the gameplay mechanic, not the character appearance. Show the ball-roll aerial spin first. Show the gate mechanic first. The character design sells the download once they're watching — it does not need to be the first frame.
- After 4 weeks of consistent posting with engagement history, clips can lead more boldly with character-forward content.
- The death animation (cartoon stars, slapstick bounce) is the safest viral hook on TikTok and should be in every gameplay clip. It is funny, shareable, and contains nothing that triggers content moderation.
- Captions are gameplay-focused. "this mechanic doesn't exist in any other runner game" is more effective than any description of the character's appearance.

### Batch Production Schedule

One session per week (suggested: Monday):
- Hermes receives the weekly content brief
- Dispatches to video-use (gameplay footage editing), Arcads (UGC ads), Higgsfield (cinematic clips)
- All finished videos drop to Google Drive staging folder
- n8n picks them up and loads them into Postiz queue
- Postiz schedules them across the week
- Tasker handles TikTok and Instagram native uploads on schedule
- Developer involvement: review and approve the batch. Approximately 15–20 minutes.

---

## VIDEO PRODUCTION TOOLS

**video-use** (GitHub: browser-use/video-use):
Claude Code skill. Takes raw gameplay footage as input. Outputs a finished vertical format clip. Automatically cuts filler and dead time, applies color grading, burns subtitles in 2-word UPPERCASE chunks, generates motion graphics overlays via Remotion, and self-evaluates each cut boundary before finalizing. Requires ElevenLabs API key for transcription (free tier available).

**arcads-claude-code** (GitHub: krusemediallc/arcads-claude-code):
Claude Code + Arcads API integration. Generates UGC-style ad videos from character images and a written brief. Supported generation models: Seedance 2.0, Sora 2, Veo 3.1, Kling 3.0, Grok Video, Nano Banana, OmniHuman. Also supports Pixar-style and claymation animated pipelines for stylized ads.

**claude-code-video-toolkit** (GitHub: digitalsamba/claude-code-video-toolkit):
AI-native video production. Uses FLUX.2 for images, ACE-Step for music, Qwen3-TTS for voiceover. Free open-source models. Modal Starter plan: $30/month free compute credit — enough for weekly batch production.

**Higgsfield**:
Image-to-video platform. Free tier: daily generation credits, 1080p output, no watermark. Goblin girl reference images → 6-second cinematic clip. Paid tier starts at $9/month and unlocks Kling 3.0, Sora 2, Veo 3.1, Seedance 2.0.

**Remotion**:
Code-based video generation for motion graphics and animated overlays. Embedded in the video-use pipeline — not a separate manual tool.

**ComfyUI + Stable Audio 3.0**:
All audio for all video content. SFX and music generated locally on the Arc B580. Commercial license covered by Stable Audio 3.0 training data licensing.

**ElevenLabs**:
Free tier for voiceover and transcription. Used within video-use for subtitle generation. Can also generate goblin character voice lines for future use.

---

## AUTO-REPLY AND ENGAGEMENT AUTOMATION

**What is automated (safe, within platform terms):**
- Comment reply drafting: Hermes monitors new comments on TikTok and Instagram posts, drafts contextual replies using Gemini CLI, routes drafts to Telegram for approval
- DM keyword auto-responses on Instagram: ManyChat free tier handles FAQ-style DM triggers (example: someone DMs "link" → auto-reply with Play Store link)
- Reply drafts auto-post after 30-minute approval window if developer does not intervene via Telegram

**What is NOT automated (ban risk, against platform terms):**
- Automated likes at volume
- Automated follows or unfollows
- Automated comments on other accounts' content
- Any action that simulates mass engagement behavior

**Implementation options:**
- Option A: Blotato — MCP-ready for Claude Code, official n8n node, TikTok and Instagram comment automation, free tier
- Option B: Custom Python bot — Claude Code writes it in one session. Hits TikTok API, pulls new comments, sends to Gemini CLI for draft, routes to Telegram. Runs on Oracle VM. Cost: $0.
- Decision between Option A and B deferred to build phase — Claude Code evaluates both and recommends based on current API availability.

---

## PAID ADVERTISING STRATEGY

**Starting condition:** No paid ads until the game is live and organic content has established which clips convert (watch time, shares, tap-through to Play Store).

**The process:**
1. Game launches. Organic TikTok/Instagram/YouTube content posts on schedule.
2. Monitor analytics for 2–4 weeks. Identify the clip with highest completion rate and share rate.
3. Take that specific clip and run it as a TikTok Spark Ad. Spark Ads boost an existing organic post — the organic engagement (likes, comments, shares) stays attached and compounds with paid reach.
4. Starting budget: $100/month (developer's own funds, discretionary).
5. Revenue reinvestment: revenue earned goes back into ad spend before going to profit. If game earns $50/month, total ad budget becomes $150. If it earns $200, total ad budget becomes $300. Continue until the game is self-funding its own ads.
6. Once self-funding, developer's $100/month is freed up for the next reskin.

**Platform priority for paid spend:**
1. TikTok Spark Ads — lowest CPI for 16–30 male demographic on visual/action content. Average Android CPI on TikTok for hyper-casual: $0.80–$1.50. $100 buys approximately 67–125 installs.
2. Google UAC (Universal App Campaigns) — higher CPI ($1.50–$4.50 Android average) but strong intent signal and direct Play Store conversion.
3. Meta (Facebook/Instagram) — broader reach, better for reskins targeting wider demographics. CPI $0.87–$4.73.

**When to increase spend:**
If any single organic clip reaches 500K+ views, immediately allocate $200–500 to Spark Ads on that specific clip. Viral momentum is time-sensitive. Ride it while the algorithm is already pushing the content.

**SEO and ASO as free advertising:**
Play Store ASO is maintained monthly by Hermes. YouTube Shorts titles are optimized for YouTube search. Reddit posts drive niche community awareness. These are ongoing free channels that compound over time.

---

## FULL TOOL INVENTORY

**Game Engine:**
- Godot 4.6 (free, MIT license)
- godot-ai-builder plugin (GitHub: HubDev-AI/godot-ai-builder)
- Godogen (open source, autonomous game generator)
- Godot MCP server

**AI Orchestration and Code:**
- Hermes Agent Desktop v0.15.2 (NousResearch, Windows native)
- Claude Code (Anthropic, $20/month Pro — surgical use only)
- Gemini CLI (Google, 1,000 free requests/day — primary workhorse)
- DeepSeek (free — secondary)
- Ollama + local LLMs (Arc B580 — tertiary, zero cost)
- Aider (free, BYOK, git-native)
- OpenCode (free, 75+ model endpoints)
- CLIProxyAPI (Gemini CLI → OpenAI-compatible API)

**Art Generation:**
- ComfyUI (local, Arc B580, free, commercially licensed output)
- Stable Diffusion / FLUX via ComfyUI
- ControlNet (character pose consistency)
- AI Playground (local)
- A1111 / Automatic1111 (local)
- Perchance AI image generator (web, free)
- Higgsfield (image-to-video, free daily credits)

**Audio Generation:**
- ComfyUI + Stable Audio 3.0 (commercially licensed, local)
- Freesound.org (backup, verify license per file)
- Kenney.nl audio packs (CC0, always safe)

**Video Production:**
- video-use (GitHub: browser-use/video-use)
- arcads-claude-code (GitHub: krusemediallc/arcads-claude-code)
- claude-code-video-toolkit (GitHub: digitalsamba/claude-code-video-toolkit)
- Remotion (embedded in video-use pipeline)
- Higgsfield
- Arcads (UGC ad platform, API)
- ElevenLabs (voiceover + transcription, free tier)
- Modal (cloud GPU for video toolkit, $30/month free compute)

**Social Media Distribution:**
- Tasker ($3.99 one-time, S24 Ultra) — TikTok and Instagram native posting
- FolderSync (free, S24 Ultra) — Google Drive to local folder sync
- Postiz (open source, self-hosted on Oracle VM) — all other platforms
- n8n (open source, self-hosted on Oracle VM) — workflow orchestration
- Blotato or custom Python bot — comment auto-reply
- ManyChat (Instagram DM automation, free tier)

**ASO and Analytics:**
- AppDrift (free plan)
- keywordtool.io (free tier)
- Asolytics (free tier)
- Google Trends (free)
- Google Play Console (included with $25 developer account)

**CI/CD and Deployment:**
- GitHub Actions (free for public repos, 2,000 minutes/month free for private)
- Fastlane (free, automated APK build and Play Store upload)
- ShipThis CLI (evaluate as Fastlane alternative)

**Cloud and Backend:**
- Oracle Cloud Always-Free ARM VM (4 cores, 24GB RAM, permanent free tier)
- Firebase Spark (free tier, added in v1.1)
- Google Drive (15GB free, staging folder)

**Monetization SDKs:**
- Google AdMob (free SDK)
- Google Play Billing Library (free, required for IAP)
- Godot AdMob plugin (open source)

**Skills to Add to Claude Code:**
- godot-ai-builder skill
- video-use skill (browser-use/video-use)
- arcads-claude-code skill (krusemediallc/arcads-claude-code)
- Hermes Atlas MCP server
- Blotato MCP integration
- Godot MCP server
- AI Agent Council skill (mcpmarket.com/tools/skills/ai-agent-council)
- /watch skill (video analysis via screenshots — GitHub)
- Stable Audio 3.0 ComfyUI workflow nodes

---

## BUILD SEQUENCE

**Phase 1 — Environment Setup (estimated: 1–2 hours)**
1. Install Godot 4.6 on developer PC
2. Install godot-ai-builder plugin in Godot
3. Install Hermes Agent Desktop, configure sub-agents (Claude Code print mode, Gemini CLI, DeepSeek, Ollama)
4. Install Gemini CLI, authenticate with Google account
5. Install Aider and OpenCode, configure CLIProxyAPI
6. Set up Git repository for project
7. Install Tasker on S24 Ultra
8. Install FolderSync on S24 Ultra

**Phase 2 — Prototype (estimated: 2–4 hours of AI work time)**
9. Claude Code + godot-ai-builder: generate 3-lane endless runner base — character placeholder, 3 lanes, swipe controls, obstacle spawning, score counter, increasing speed
10. Test playable prototype on PC (Godot editor) and on S24 Ultra via USB debug
11. Confirm controls feel responsive before proceeding

**Phase 3 — Core Mechanics (estimated: 4–8 hours of AI work time)**
12. Gate system implemented: trigger zone detection, config-driven power-up dispatch
13. Ball/Roll power-up: ground roll mode, aerial spin mode, timed duration, hitbox reduction
14. Speed burst gate: speed increase, obstacle rate compensation
15. Shield gate: single-hit absorption, visual shatter
16. PlatformManager.gd singleton: OS detection, API routing stubs
17. All thermal constraints enforced and verified: frame cap, object pooling, off-screen physics disable, particle event-only

**Phase 4 — Art Integration (estimated: 4–6 hours of AI work time)**
18. ComfyUI generates goblin girl sprite sheets from existing 11 reference images: idle, run cycle, jump, slide, ball/curl, gate-pass flash, death (with jiggle physics keyframes)
19. Sprite sheets imported into Godot, AnimationPlayer configured
20. Background neon cyberpunk street tile generated and implemented as looping scroll
21. Obstacle sprites generated and implemented
22. Gate sprites generated per gate type
23. Neon Gem sprites generated (pink, teal, gold) with idle pulse animation
24. HUD elements generated and implemented (score, gem count, power-up timer)
25. Death animation tested: slapstick fall, bounce with jiggle physics frames, land, cartoon stars/birds circling

**Phase 5 — Audio (estimated: 1–2 hours of AI work time)**
26. Stable Audio 3.0 generates all SFX via ComfyUI: gem pickup, gate whoosh, power-up activation, ball roll loop, goblin grunt, death impact, combo chime
27. Stable Audio 3.0 generates background music loop
28. All audio imported as OGG, integrated into Godot AudioStreamPlayer nodes

**Phase 6 — Monetization Integration (estimated: 2–4 hours of AI work time)**
29. Godot AdMob plugin integrated
30. Rewarded ad placement on death screen (opt-in continue)
31. Rewarded ad on main menu (opt-in daily reward)
32. Google Play Billing Library integrated
33. Gem pack IAP products configured ($0.99, $1.99, $4.99)
34. Remove-ads IAP configured ($2.99)
35. Cosmetic skin pack IAP configured ($0.99–$1.99)
36. In-game shop UI implemented
37. Daily challenge system implemented

**Phase 7 — CI/CD and Deployment Pipeline (estimated: 1–2 hours)**
38. GitHub Actions workflow configured: signs APK on tagged release
39. Fastlane configured with Google Play API credentials
40. Test full pipeline: tag release → GitHub Actions builds → Fastlane uploads to Play Store internal testing track
41. Game submitted to Play Store internal testing track for initial review

**Phase 8 — Thermal Testing (mandatory before proceeding)**
42. Game tested on mid-range Android device (Snapdragon 695 class) for 10 continuous minutes
43. No thermal throttling confirmed
44. If throttling occurs: identify and fix before proceeding. Do not launch until passing.

**Phase 9 — Social Media Infrastructure (estimated: 2–4 hours)**
45. Oracle Cloud VM provisioned
46. Postiz installed and configured on Oracle VM
47. n8n installed and configured on Oracle VM
48. Google Drive staging folder created
49. n8n workflow: new file in Drive → Postiz schedule trigger → confirmed working
50. Postiz connected to YouTube, Reddit (draft), Pinterest, LinkedIn, Threads
51. Tasker XML generated by Claude Code for TikTok native posting
52. Tasker XML imported on S24 Ultra, tested with a draft video
53. FolderSync configured: Google Drive staging folder → S24 Ultra local folder
54. Full pipeline tested: drop a video to Google Drive → FolderSync pulls it → Tasker posts it to TikTok at scheduled time
55. Auto-reply bot (Blotato or custom Python) deployed to Oracle VM
56. Telegram approval channel configured

**Phase 10 — Pre-Launch Content Production (2–3 weeks before launch)**
57. Hermes produces first batch of social media content: 21 TikTok videos, 7 Instagram Reels, 7 YouTube Shorts
58. Content batch reviewed and approved by developer
59. Postiz queue loaded: posts scheduled for the 2 weeks before launch
60. Social media accounts created and warmed up: 2 weeks of non-promotional content (goblin girl art, Neon Possum lore, "something is coming" teaser content)
61. Play Store listing finalized: keyword-optimized title, short description, long description, screenshots, icon, feature graphic
62. Content rating questionnaire completed accurately (Teen, Suggestive Themes, Mild Cartoon Violence, In-App Purchases)
63. Target audience declared as 16+ in Play Store Console

**Phase 11 — Launch**
64. Game promoted from internal testing to production track in Play Store
65. Launch day content batch goes live across all platforms simultaneously
66. Play Store link live in all social media bios and pinned comments
67. Monitor Play Store reviews — respond to all reviews in first 2 weeks
68. Monitor analytics: Play Store installs, DAU, session length, ad revenue, IAP revenue

**Phase 12 — Post-Launch (ongoing)**
69. Weekly content batch production continues
70. App updates every 3–4 weeks: new character variant, new skin pack, new obstacle type (each update is an ASO event and a content event)
71. ASO metadata reviewed and updated monthly
72. Ad spend introduced once organic baseline is established (see Paid Advertising section)
73. Reskin template extracted from Game 1 codebase — begin Game 2 production

---

## MONETIZATION PROJECTIONS

These projections are based on documented indie freemium runner game performance data, not optimistic estimates. 70% of indie mobile games fail. These numbers reflect realistic outcomes for a well-executed product, not guaranteed returns.

**Revenue model split:** Approximately 80% from rewarded ads, 20% from IAP. This is the documented norm for free-to-play runner games.

| Monthly Active Users | Monthly Ad Revenue | Monthly IAP | Monthly Total |
|---|---|---|---|
| ~1,000 | $15–40 | $5–15 | $20–55 |
| ~10,000 | $150–400 | $50–150 | $200–550 |
| ~100,000 | $1,500–4,000 | $500–1,500 | $2,000–5,500 |
| ~1,000,000 | $15,000–40,000 | $5,000–15,000 | $20,000–55,000 |

**First 90 days reality:** Revenue in months 1–3 is minimal regardless of game quality. Play Store discovery requires review accumulation (target: 50+ reviews at 4.0+ stars) before organic algorithm traffic begins. Month 1 revenue is likely $0–55. This is normal and expected.

**Growth inflection points:**
- 50 reviews at 4.0+: Play Store organic traffic begins
- One TikTok clip at 500K+ views: download spike that can compress 6 months of growth into 1 week
- 500K lifetime downloads: acquisition interest from hypercasual publishers (Voodoo, Supersonic, Lion Studios). Acquisition multiples: 12–24 months of net revenue.

**Reskin multiplier effect:**
Each additional Neon Possum game cross-promotes all other titles via in-game interstitials. A player who downloads Game 2 sees Game 1 promoted for free. A player of Game 1 sees Game 2. The publisher catalog compounds — three games earning $200–550/month each is $600–1,650/month total with no additional marketing cost beyond the individual game content pipelines.

**Reinvestment ladder:**
- Game earns $50 → ad budget becomes $150 (developer adds $100)
- Game earns $150 → ad budget becomes $250
- Game earns $300 → ad budget self-funds, developer $100 redirected to reskin production
- Game earns $500+ → begin expanding to paid ASO tools, CRM, better video tools

---

*End of Master Plan v2 — June 14, 2026*
*Next action: Begin Phase 1 environment setup*
