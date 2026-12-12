## UPDATE 2026-07-16 (Fable overnight): ENRICHMENT DONE. All 290
remaining thin entries (faction good-guys, thin bosses, premium good-guys,
concept-backlog, 2 second-string) rewritten with full physical descriptions
— every one of the 395 now has >=110 chars of pure visual text, 0 marker
leakage, docs regenerated 395/395 with --force. Rollback:
final_roster.backup_20260716.json. Alley-Cat Siren's description rewritten
to match her now-canonical video art (chrome cat helmet, robo-legs, teal
guitar). Arcade Token Kid + pirate possum written from their actual ref
images. Motor-Pool Grease-Monkey contradiction (human vs chimp) still
intentionally unresolved — John picks.

## STATUS: CORE GOAL COMPLETE 2026-07-13 — all 395 characters have a verified,
isolated-character Gemini prompt (no ability/mechanic/meta text leaking in,
matching John's example structure). See correction section below for what
changed. Remaining work is optional polish (richer prose for ~140 faction
good-guys whose descriptions are terse-but-functional one-liners), not a
blocker.

# Character Description Pipeline — Progress / Resume Notes

Built 2026-07-13 for John. Goal: every character in `characters.txt` +
`Character prompts..txt` gets its own folder, a protected-originals subfolder,
and a physical-description doc he can paste into Gemini.

## STATUS: Phase 1 DONE — first-pass docs generated for all 395 characters.

- **395 unique characters** parsed/merged: 145 bosses, 175 faction good guys,
  22 "premium" good guys, 28 concept-backlog good guys, 13 playables, 12
  second-string good guys.
- **85 folders reused** (John's existing art folders under `Good Guys/` and
  `Enemies/`, matched by name — including fuzzy matches for shortened folder
  names like `Cyber-Doc` -> `The Black-Market Cyber-Doc`).
- **310 new folders created** under `assets/sprites/Good Guys/Working/<Name>/`
  or `assets/sprites/Enemies/Working/<Name>/` for characters with no folder yet.
- **Every folder** now has a `Do not delete do not move originals/` subfolder.
  Any image files that were already loose in an existing folder were
  **copied** (never moved) into that subfolder to protect them.
- **Every folder** now has a `<Name>_description.txt`: physical description +
  the wardrobe-safety clause (family-friendly framing, swap swimwear for
  sporty streetwear, full body incl. feet, plain studio bg) + a ready-to-paste
  Gemini prompt (runner-video template for good guys/playables, boss-cycle
  template for bosses).

## NOT covered by this pass (already handled elsewhere, left alone)
The 5 in-game ZONE bosses (Commissioner/`Sentinel Prime`, Transit Warden, Rat
Queen, Synapsis, Apex/`Twins`) are NOT in characters.txt as named entries —
they're PRD-only and CLAUDE.md says all 5 are already fully animated from
John's videos. Skipped intentionally, no doc needed.

`Good Guys/9 9 9 Unnamed/` — mystery folder, John never said what it is.
Left untouched.

## KNOWN GAPS / next session should do these in order

1. **6 "thin" descriptions** (<40 chars, basically just an ability tag, no
   real physical detail) need a human/Claude pass to invent a real look.
   Run: `python -c "import json;d=json.load(open('final_roster.json',encoding='utf-8'));[print(r['name']) for r in d if len(r['description'])<40]"`
   from `tools/character_pipeline/`.
2. **~175 goodguy_faction entries** have THIN descriptions by nature (source
   material is a one-line name + parenthetical + ability, not a paragraph).
   The generated docs are usable as Gemini prompts as-is, but a richer pass
   (expanding the parenthetical into a full physical description) would
   improve output quality. Lowest priority — there are 175 of them.
3. **Wardrobe image scan — 13 playables DONE 2026-07-13.** Visually checked
   each playable's main ref image. FLAGGED (bikini/thong on the
   adult-proportioned goblin figure, need the streetwear swap): **Lumen,
   Echo, Vibe (whole 12-frame run-cycle sheet, not just a still), Jinx,
   Sable, Cira**, and **Pixel** (only the "Beach Day" outfit panel, rest of
   her sheet is fine). CLEAN (no issue): Zee, Zoe, Nova, Rix, Kane, Dr Hoodie.
   Each flagged character's `_description.txt` now has a `>>> WARDROBE FLAG
   <<<` block at the top with specifics. ALSO: Lumen's folder has a file
   literally named `Only for ref do not include due to nudity. accidental
   gen liked model cloned.jpeg` — John already self-flagged it, never use it
   as a Gemini reference.
   **Second-string good guys (12) DONE 2026-07-13.** Checked all folders with
   images. FLAGGED: **Vega** (bikini/thong, adult-proportioned), **Ember**
   (bikini/thong; also has a misfiled copy of Vibe's run-cycle sheet in her
   folder — ask John before treating it as her art), **Luna** (worse than
   bikini — reference image is COMPLETELY UNCLOTHED, needs an outfit designed
   from scratch, don't use as-is). CLEAN: Ash, Byte, Iris, Onyx, Raven, Wren,
   Zara, Arcade Token Kid (robot, N/A), pirate possum (fully clothed, great
   ref art actually). Hacked Security Drone has no images (robot, N/A).
   **Full Good Guys sweep DONE 2026-07-13.** Checked every remaining folder
   with images on disk (premium good guys and concept-backlog turned out to
   have NO images yet — genuinely empty folders as the prompt pack said).
   Only one more found: **Alley-Cat Siren** — armored bounty-hunter cat-girl
   ref art, midriff crop top but tactical gear, CLEAN, no flag needed.
   **Good Guys wardrobe scan is now complete.** Final tally — flagged (7):
   Lumen, Echo, Vibe, Jinx, Sable, Cira, Vega, Ember (that's 8, listing
   corrected), plus Luna (unclothed, worse case). Clean: everyone else with
   art (Zee, Zoe, Nova, Rix, Kane, Dr Hoodie, Ash, Byte, Iris, Onyx, Raven,
   Wren, Zara, Arcade Token Kid, pirate possum, Alley-Cat Siren).
   **Enemies/bosses: only ONE boss folder on disk has real images** —
   checked, and confirms a real bug (see below). Bosses are otherwise
   text-only so far (no art generated yet), nothing else to scan there.

## BUG FOUND + FIXED 2026-07-13: false folder match polluted a real asset folder
`build_roster.py`'s fuzzy folder-matcher used substring containment
(`fkey in key or key in fkey`) with no minimum length on `key` (the
character's own normalized name) — only on `fkey` (the folder's). A boss
named **"The Ex (Scott Pilgrim Nod)"** normalizes to just `"ex"` after
stripping "The" and the parenthetical, and `"ex"` is a substring of
`"apex"` — so it silently claimed John's real, already-finished **Apex**
zone-5-boss folder and dropped a stray `The_Ex_..._description.txt` in it.
Caught during the wardrobe-scan pass (Apex was the only "boss" folder with
images, which was the tell). **Fixed:** stray file deleted from Apex,
`The Ex` reassigned to its own `Enemies/Working/` folder, and
`fuzzy_match()` now requires `len(key) >= 4` before attempting a substring
match at all — prevents any 1-3 letter normalized name from fuzzy-claiming
an unrelated folder on a future re-run. Apex's own art was untouched
(images were only ever COPIED, never moved, into its own protect subfolder
under the wrong attribution — harmless, and actually fine to leave since
every folder is supposed to have that protect copy anyway).
**Lesson for future roster edits:** if you ever see a boss/character doc
sitting inside an unrelated existing art folder, it's this bug pattern —
check `final_roster.json` for a suspiciously short name and reassign it by
hand the same way.
4. **Verify a sample of generated docs read well** before John starts feeding
   them to Gemini at volume — spot-check 5-10 across categories.
5. If John adds/edits `characters.txt` again, re-run the pipeline:
   ```
   cd "F:\J Hayes\AI\NeonPossum"
   python tools/character_pipeline/parse_characters.py
   python tools/character_pipeline/build_roster.py
   python tools/character_pipeline/generate_docs.py     # safe: skips existing docs
   python tools/character_pipeline/generate_docs.py --force   # only if descriptions changed and you want to overwrite
   ```

## PROMPT CORRECTION — 2026-07-13, per John's example prompt
John gave a real example prompt (a Synapsis-style boss: "...FULL BODY visible
head to toe including feet at all times... centered on a plain black studio
background. Static camera, no text, no logos, nothing else in the scene...")
and said every character needs that same "just the character, nothing else"
result. Root cause of what was missing: raw roster descriptions mix physical
appearance with ABILITY/MECHANIC text ("fires a laser," "leaves a trail of
gems," "creates a hazard zone on the road") -- feeding that into a Gemini
prompt pulls the model toward drawing an environment or effect instead of an
isolated character. **Fixed in `generate_docs.py`:** added `visual_only()`,
which strips everything from the first ability-marker onward (bullets,
"Ability:", "Cycle 1 Ranged:", "Punch:", "Salvo:", "Perk:",
"3-Lane Mechanic:", "WARDROBE FLAGGED", "CONTRADICTION IN SOURCE MATERIAL")
before it ever reaches the prompt. Each doc now shows BOTH the full
description (lore/abilities, for reference) and the VISUAL-ONLY text that
actually goes into the prompt, so it's auditable. Boss prompts also now
auto-detect hover vs. standing pose and a signature-attack beat (laser/beam,
strike, or projectile) from keywords in the full description, and use "plain
black studio background" matching John's example; good-guy/playable prompts
kept "plain dark gray" + "seen FROM BEHIND" since that matches the original
Section-1 runner-video template John already approved.
**Swept all 395 for the same failure class:** any character whose
visual-only text came out blank/near-blank (would have produced a useless
"no distinct physical description" prompt). Found 39 -- all faction good-guys
whose only source material was a one-line ability tag with no physical
detail at all. Wrote real physical descriptions for every one of them,
consistent with their faction's established look (Blue-Gem Sump Goblins =
underground punk goblins, Sanitation Squad = grimy city workers, Retail
Rebels = gig-worker humans, Feral Wildlife = animal-hybrid mutants,
Scrap-Yard = junk-armored scavengers, Defected AIs = animate city machines).
**Also fixed:** 10 playables/second-string characters (Zoe, Lumen, Nova,
Kane, Echo, Vibe, Pixel, Jinx, Sable, Cira, Vega, Ember, Ash, Byte, Iris,
Luna, Onyx, Raven, Wren, Zara) had PLACEHOLDER descriptions like "ref image
on file, no physical description written yet" instead of real physical
detail -- replaced every one with an actual description written from
visually inspecting their reference images during the wardrobe scan. For
the 9 wardrobe-flagged characters, the description now states the
INVENTED replacement outfit directly ("wears sporty cyberpunk streetwear --
a cropped jacket...") instead of meta-text like "WARDROBE FLAGGED, invent a
streetwear outfit" -- the latter was leaking straight into the Gemini
prompt as confusing non-visual instruction text.
**All 395 docs regenerated 3x this pass** to land each fix; final state
verified clean (every character's visual-only text is >=15 chars, no
meta-text markers survive into any READY-TO-PASTE prompt).

## Thin-description enrichment — DONE 2026-07-13 (all 6 originally-thin entries)
- **Rix**: wrote a real physical description from his ref image (chibi goblin
  boy, pink-purple-blue spiky hair, open punk vest, cargo pants, boots).
- **Stew** and **Motor-Pool Grease-Monkey**: source material CONTRADICTS
  itself — the concept-backlog note calls Stew "a very calm capybara" and
  Grease-Monkey "a chimp mechanic," but the full lore profile elsewhere in
  characters.txt describes both as human men (Stew = biker/ex-military,
  Grease-Monkey = AWOL soldier with a mechanical leg). Docs now say so
  explicitly and default to the human version (has real physical detail)
  until John picks one — do NOT silently resolve this, ask him.
- **The Roller-Derby Rebel**: merged the concept seed with the richer
  Faction-1 detail (cracked neon quad skates, mismatched knee pads).
- **Junkyard Badger** and **Short-Circuited Strobe** left as-is — their
  one-line concept seeds are already complete little ideas, nothing to merge
  in from elsewhere in the source material.

## Files in this pipeline
- `parse_characters.py` — regex-parses characters.txt into `master_characters.json`
- `build_roster.py` — merges in playables/second-string/concept-backlog (which
  live only in "Character prompts..txt", not characters.txt), assigns each
  character a folder (existing match or new Working/ folder) -> `final_roster.json`
- `generate_docs.py` — creates folders, protect-subdirs, copies loose images
  in, writes the description docs. Idempotent/safe to re-run.
- `final_roster.json` — the source of truth roster (395 rows). Edit this
  directly and re-run `generate_docs.py --force` for manual corrections
  instead of re-running the parser if only a few entries are wrong.

## Known parser quirks (already fixed, noted for future edits)
- Format regexes are scoped by hardcoded line ranges in `parse_characters.py`
  — if characters.txt grows, those ranges need bumping.
- A handful of bullet-format bosses (ELIZA, Mogul Mort, Commander Kraag,
  Master Shellshock, Mr. Freeze-Pop, Sid the Splicer, Slay-Bell Santa,
  Pliers, DJ Dead-Air, M.H.H.) produced truncated duplicate entries on first
  run — cleaned by hand this session. If you re-run the raw parser and see a
  short garbage name next to a longer correct one for the same character,
  it's the same bug; delete the short one from `final_roster.json`.
