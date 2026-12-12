#!/usr/bin/env python3
"""
Consumes final_roster.json and, for every character:
  1. Creates the target folder if missing (existing folder reused as-is, or a
     new one under .../Working/<Name>/).
  2. Creates "<folder>/Do not delete do not move originals/" (per-character,
     per John's rule) and COPIES (never moves) any image files already sitting
     loose in that folder into it, so the original art is protected.
  3. Writes "<folder>/<slug>_description.txt": full physical description +
     wardrobe-safety note (+ wardrobe flag if scanned and flagged) + a
     ready-to-paste Gemini prompt.

GEMINI PROMPT DESIGN (corrected 2026-07-13 per John's example): the prompt
must describe ONLY the character's physical appearance -- ability/mechanic
text ("fires a laser," "leaves a trail of gems," "creates a hazard zone")
must NEVER leak into the prompt, because that language pulls Gemini toward
drawing an environment or effect instead of an isolated character. So the
source "description" field (which for many entries mixes lore + mechanics)
is stripped down to visual_only() before it goes into a prompt. The full
original description still appears in the doc's PHYSICAL DESCRIPTION section
for reference/flavor.

Safe to re-run: skips writing a description file that already exists unless
--force is passed, and only ever COPIES source images (shutil.copy2).
"""
import json, os, re, shutil, sys

ROOT = r"F:\J Hayes\AI\NeonPossum"
PIPE = os.path.join(ROOT, "tools", "character_pipeline")
FORCE = "--force" in sys.argv

with open(os.path.join(PIPE, "final_roster.json"), encoding="utf-8") as f:
    roster = json.load(f)

IMG_EXT = (".png", ".jpg", ".jpeg", ".webp")
PROTECT_DIR = "Do not delete do not move originals"

SAFETY_CLAUSE = (
    "GEMINI SAFETY RULES (bake into every generation): open with \"family-friendly "
    "stylized 3D mobile game\"; describe ARMOR, OUTFITS, HAIR, GEAR only, never bodies; "
    "if an outfit reads as swimwear/underwear, swap it for sporty cyberpunk streetwear "
    "(cropped jacket, athletic shorts or leggings, high-top sneakers) and keep everything "
    "else about the character identical -- edgy/teen-appropriate is fine, skin-focus is not; "
    "FULL BODY head to toe including feet at all times; if refused anyway, add \"toy "
    "action-figure style\" and resubmit."
)

def slug(name):
    s = re.sub(r'[<>:"/\\|?*]', "", name)
    s = re.sub(r"\s+", "_", s.strip())
    return s[:60]

# ---------------------------------------------------------------------------
# Strip ability/mechanic text out of a description, keeping only the visual
# lead-in. This is the core fix: raw roster descriptions often read like
# "Goblin girl in a leather jacket. Ability: doubles her jump height" or
# "...chest core; Punch: swings a hydraulic fist; Salvo: launches missiles" --
# none of that second half is a physical trait, and feeding it to Gemini
# pulls the generation toward drawing effects/environment instead of an
# isolated character portrait.
# ---------------------------------------------------------------------------
CUT_MARKERS = [
    "•", "Cycle 1 Ranged:", "Ability:", "3-Lane Mechanic:", "Perk:", "Perk (",
    "Abilities/Powers:", "Punch:", "Salvo:", "Core/Laser:",
    "WARDROBE FLAGGED", "CONTRADICTION IN SOURCE MATERIAL",  # meta-notes, never belong in a prompt
]

def visual_only(desc):
    cut = len(desc)
    for m in CUT_MARKERS:
        i = desc.find(m)
        if i != -1:
            cut = min(cut, i)
    visual = desc[:cut].strip()
    # drop a trailing dangling sentence fragment left by the cut, and any
    # trailing period (the prompt templates add their own)
    visual = re.sub(r"[\s,;:.\-]+$", "", visual)
    return visual

HOVER_WORDS = ("hover", "floating", "flies", "flying", "drone", "hologram", "airborne", "wings")
LASER_WORDS = ("laser", "beam", "energy blast", "plasma")
STRIKE_WORDS = ("fist", "punch", "claw", "talon", "hammer", "strike", "slam")
PROJECTILE_WORDS = ("missile", "swarm", "drone", "salvo", "launches")

def pose_and_action(full_desc):
    low = full_desc.lower()
    pose = "hovering a few inches above the floor" if any(w in low for w in HOVER_WORDS) else "standing"
    if any(w in low for w in LASER_WORDS):
        action = "its eyes and core flare bright, then it fires a beam of energy forward"
    elif any(w in low for w in STRIKE_WORDS):
        action = "it winds up, then delivers one heavy signature strike forward"
    elif any(w in low for w in PROJECTILE_WORDS):
        action = "a hidden compartment glows, then it launches its signature attack forward"
    else:
        action = "it charges up with a glow, then unleashes its signature attack"
    return pose, action

# Shared good-guy choreography (John 2026-07-16: must ask for the jump AND a
# slide OR ball-roll, good guys only; bosses keep their own cycle).
RUN_CHOREO = (
    'FULL BODY visible head to toe including feet at all times, seen directly FROM BEHIND, '
    'centered on a plain dark gray studio background. Static camera, no text, no logos, '
    'nothing else in the scene. Over 10 seconds: the character runs in place at a steady '
    'athletic jog for six seconds, then performs one big jump and lands back into the run, '
    'then drops into a low slide (or curls up and rolls forward like a ball) for a moment '
    'and pops back up to running.\n'
    '(Run a second still-image pass FROM THE FRONT, same background/rules, for the '
    'character-select card.) this is for a video game'
)

def short_tag(visual):
    # first comma-clause of the visual description, e.g. "grimlin girl"
    tag = visual.split(",")[0].split(" -- ")[0].strip()
    return tag if len(tag) <= 60 else tag[:57] + "..."

def runner_prompt(name, visual):
    return (
        f'Animate the character described below for a pg-13 stylized 3D mobile '
        f'game cinematic: {name} -- {visual}. ' + RUN_CHOREO
    )

def runner_prompt_image(name, visual):
    # For characters that ALREADY have reference art on disk: John attaches the
    # image in Gemini, so the prompt names the character + a short tag only
    # (John's exact format, 2026-07-16).
    return (
        f'Animate the character in the image for a pg-13 stylized 3D mobile game '
        f'cinematic: {name}-- {short_tag(visual)}, ' + RUN_CHOREO
    )

IMG_EXTS = (".png", ".jpg", ".jpeg", ".webp")
def has_ref_images(entry):
    from pathlib import Path as _P
    f = _P(entry["folder"])
    if not f.is_absolute():
        f = _P(ROOT) / f
    if not f.exists():
        return False
    for d in [f, f / "Do not delete do not move originals"]:
        if d.exists():
            for x in d.iterdir():
                if x.suffix.lower() in IMG_EXTS:
                    return True
    return False

def boss_prompt(name, visual, full_desc):
    pose, action = pose_and_action(full_desc)
    return (
        f'A stylized 3D animated cinematic of a boss character for a family-friendly mobile '
        f'video game: {name} -- {visual}. FULL BODY visible head to toe including feet at all '
        f'times, {pose}, centered on a plain black studio background. Static camera, no text, '
        f'no logos, nothing else in the scene. Over 10 seconds: it holds still with calm '
        f'menace, then {action}, then returns to a calm resting pose.'
    )

def build_doc(entry):
    name = entry["name"]
    cat = entry["category"]
    desc = entry["description"].strip()
    if not desc:
        desc = "(no physical description in source material -- invent one consistent with the name and role, then update this file.)"
    visual = visual_only(desc)
    if not visual:
        visual = f"{name} (no distinct physical description in source material -- invent one consistent with the name and role)"
    is_boss = cat == "boss"
    if is_boss:
        prompt = boss_prompt(name, visual, desc)
    elif has_ref_images(entry):
        prompt = runner_prompt_image(name, visual)
    else:
        prompt = runner_prompt(name, visual)
    lines = [
        f"NEON POSSUM CHARACTER — {name}",
        f"Category: {cat}",
        "=" * 70,
        "",
    ]
    if entry.get("wardrobe_flag"):
        lines += [
            ">>> WARDROBE FLAG (scanned 2026-07-13) <<<",
            "-" * 70,
            entry["wardrobe_flag"],
            "When generating this character in Gemini, swap the outfit for sporty cyberpunk "
            "streetwear (cropped jacket, athletic shorts or leggings, high-top sneakers) per "
            "John's rule -- keep hair/face/colors/proportions identical, just change the outfit.",
            "=" * 70,
            "",
        ]
    lines += [
        "PHYSICAL DESCRIPTION (full, incl. lore/abilities for reference)",
        "-" * 70,
        desc,
        "",
        "VISUAL-ONLY (this is what actually goes into the Gemini prompt below --",
        "ability/mechanic text is deliberately excluded so Gemini draws ONLY the",
        "character, isolated, nothing else in frame)",
        "-" * 70,
        visual,
        "",
        SAFETY_CLAUSE,
        "",
        "READY-TO-PASTE GEMINI PROMPT",
        "-" * 70,
        prompt,
        "",
        "STATUS",
        "-" * 70,
        f"Folder status at generation time: {entry['folder_status']}",
        "Save the result into THIS folder as <name>_run.mp4 (video) or <name>_canon.png (image).",
        "Tell Claude when art lands -- ingestion is automated.",
    ]
    return "\n".join(lines) + "\n"

created_folders = 0
created_protect_dirs = 0
copied_images = 0
written_docs = 0
skipped_docs = 0

for entry in roster:
    folder = entry["folder"]
    os.makedirs(folder, exist_ok=True)
    if not os.path.isdir(folder):
        continue
    created_folders += 1

    protect = os.path.join(folder, PROTECT_DIR)
    os.makedirs(protect, exist_ok=True)
    created_protect_dirs += 1

    # copy (never move) any loose image files sitting directly in the folder
    try:
        for fname in os.listdir(folder):
            src = os.path.join(folder, fname)
            if not os.path.isfile(src):
                continue
            if not fname.lower().endswith(IMG_EXT):
                continue
            dst = os.path.join(protect, fname)
            if not os.path.exists(dst):
                shutil.copy2(src, dst)
                copied_images += 1
    except OSError as e:
        print(f"WARN: could not scan {folder}: {e}")

    doc_path = os.path.join(folder, f"{slug(entry['name'])}_description.txt")
    if os.path.exists(doc_path) and not FORCE:
        skipped_docs += 1
        continue
    with open(doc_path, "w", encoding="utf-8") as f:
        f.write(build_doc(entry))
    written_docs += 1

print(f"Folders ensured: {created_folders}")
print(f"Protect subdirs ensured: {created_protect_dirs}")
print(f"Images copied into protect dirs: {copied_images}")
print(f"Description docs written: {written_docs}")
print(f"Description docs skipped (already existed, use --force to overwrite): {skipped_docs}")
