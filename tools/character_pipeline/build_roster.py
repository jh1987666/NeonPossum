#!/usr/bin/env python3
"""
Merges master_characters.json (parsed from characters.txt) with the 13
playables + second-string + concept-backlog good guys (which live only in
"Character prompts..txt", not characters.txt), assigns each character a
category + a target folder (existing folder on disk, or a new one under
.../Working/<Name>/), and writes final_roster.json + a human progress tracker.
"""
import json, re, os

ROOT = r"D:\J Hayes\AI\NeonPossum"
PIPE = os.path.join(ROOT, "tools", "character_pipeline")

with open(os.path.join(PIPE, "master_characters.json"), encoding="utf-8") as f:
    parsed = json.load(f)

# --- existing folders on disk (real character dirs, not .import/system junk) ---
def list_char_dirs(path):
    out = []
    for name in os.listdir(path):
        full = os.path.join(path, name)
        if not os.path.isdir(full):
            continue
        if name.endswith(".import") or name in ("Vehicles",):
            continue
        out.append(name)
    return out

good_guys_dirs = list_char_dirs(os.path.join(ROOT, "assets", "sprites", "Good Guys"))
enemies_dirs = list_char_dirs(os.path.join(ROOT, "assets", "sprites", "Enemies"))

def norm(s):
    s = s.lower()
    s = re.sub(r'^(the|a|an)\s+', '', s)
    s = re.sub(r'\([^)]*\)', '', s)
    s = re.sub(r'[^a-z0-9]+', '', s)
    return s

gg_index = {norm(d): d for d in good_guys_dirs}
en_index = {norm(d): d for d in enemies_dirs}

roster = {}
BOSS_CATS = {"boss"}

def bucket(category):
    return "boss" if category in BOSS_CATS else "good"

def add_entry(name, category, description, notes=""):
    key = (bucket(category), norm(name))
    if key in roster:
        return
    roster[key] = {
        "name": name.strip(),
        "category": category,
        "description": description.strip(),
        "notes": notes,
    }

# 1) Playables (13) — from Character prompts..txt Section 1
PLAYABLES = [
    ("Zee", "STATUS: DONE, 27-frame run cycle in game. Goblin girl, purple mohawk/pigtails, leather jacket. Default starter, no perk (balanced)."),
    ("Zoe", "Goblin-adjacent runner, ALWAYS wears an oversized hoodie with the hood up (non-negotiable, named after John's wife). Gem-magnet perk."),
    ("Lumen", "John's favorite. Ref image on file — carries her own look (see ref)."),
    ("Nova", "Playable roster member — ref image on file."),
    ("Rix", "Male playable — ref image on file."),
    ("Kane", "Male playable — ref image on file. Tank perk candidate per audit notes."),
    ("Echo", "Playable roster member — ref image on file."),
    ("Vibe", "Has a 4-frame run + rear-view sheet already. Outfit flagged for streetwear-safety swap if it gets refused by Gemini."),
    ("Pixel", "Playable roster member — ref image on file. Overclock perk candidate per audit notes."),
    ("Jinx", "Playable roster member — ref image on file."),
    ("Sable", "Playable roster member — ref image on file."),
    ("Cira", "Playable roster member — ref image on file."),
    ("Dr Hoodie (The Better Half)", "Inner Circle medic/healer. Wears her hoodie UNDER a doctor's coat, both stay on for the entire video. Tiny, 4'6\", Stew's wife."),
]
for name, desc in PLAYABLES:
    add_entry(name, "playable", desc)

# 2) Second-string good guys (have a ref image, no full description yet)
SECOND_STRING = ["Ash", "Byte", "Iris", "Luna", "Onyx", "Raven", "Vega", "Wren", "Zara",
                  "Arcade Token Kid", "pirate possum", "Ember"]
for name in SECOND_STRING:
    add_entry(name, "goodguy_secondstring", "Has a reference image on file, no physical description written yet — describe from the ref image + name vibe.")

# 3) Concept-backlog good guys (empty folders, one-line seeds only)
CONCEPT_SEEDS = {
    "Alley-Cat Siren": "cyborg alley-cat busker girl, glowing guitar, torn jacket",
    "Buggy Builder": "grease-stained goblin mechanic kid, wrench bigger than her",
    "Cable-Management Troll": "tiny troll wrapped in glowing cables he \"organized\"",
    "Carrier Pigeon Rebel": "courier girl with cyber-pigeon wings backpack",
    "Claude": "friendly copper-orange robot assistant, glowing spiral eye",
    "Cryptologic Analyst": "hoodie kid drowning in floating holo-code",
    "Cyber-Opossum Cadet": "possum kid in an oversized academy uniform",
    "Dish Pit Berserker": "wild-eyed dishwasher kid, spatula warpaint, pot-lid shield",
    "Exhaust-Hood Phantom": "soot-black ghost-girl who lives in the kitchen vents",
    "Gemma": "sleek silver android girl with a gem-shaped core",
    "Junkyard Badger": "armored badger in scrap-metal plate",
    "Lodestone": "magnet-powered heavy kid, floating bolts orbit him",
    "Motor-Pool Grease-Monkey": "chimp mechanic in coveralls, jet-wrench",
    "Pothole Surfer": "skater kid who surfs road potholes like waves",
    "Sewer Rat Skate-Punk": "rat kid, mohawk, board made of a STOP sign",
    "Short-Circuited Strobe": "glitchy neon dancer, one arm flickers",
    "Stew": "a very calm capybara in a beanie",
    "Supply Sergeant": "no-nonsense quartermaster goblin, clipboard, snack ammo belt",
    "The Boombox Nomad": "wanderer with a shoulder boombox that IS his voice",
    "The Dishwasher Automaton": "boxy retro robot, steam vents, plate-throwing arms",
    "The Hazmat Scavenger": "small figure in an oversized yellow hazmat suit",
    "The Pothole Inspector": "bureaucrat bot with a measuring laser and zero chill",
    "The Rogue Line Cook": "bandana cook with dual spatulas, flame tattoos",
    "The Roller-Derby Rebel": "derby girl, neon skates, shoulder pads",
    "The Serbian": "trench coat, sunglasses, never explained",
    "The Soda-Jerk Mutant": "three-armed soda jockey, root-beer-float energy",
    "Trash-Bag Raccoon": "raccoon knight in trash-bag cape, lid shield",
    "Wraith": "translucent hooded runner, feet never quite touch the ground",
}
for name, seed in CONCEPT_SEEDS.items():
    add_entry(name, "goodguy_conceptbacklog", seed)

# 4) Everything parsed from characters.txt
CAT_MAP = {
    "boss_early": "boss",
    "boss_bullet": "boss",
    "boss_bullet_more": "boss",
    "goodguy_early": "goodguy",
    "goodguy_premium": "goodguy",
    "goodguy_faction": "goodguy_faction",
}
for row in parsed:
    cat = CAT_MAP.get(row["category"], "goodguy")
    add_entry(row["name"], cat, row["description"])

# --- assign target folders ---
def clean_folder_name(name):
    # Strip a "(parenthetical)" suffix for the folder name only if it's decorative;
    # keep it if it's the only distinguishing text (rare). Windows-illegal chars stripped.
    n = re.sub(r'[<>:"/\\|?*]', "", name).strip()
    n = re.sub(r"\s+", " ", n)
    return n[:80]  # keep paths sane

ALIAS_FOLDER_MATCH = {
    # roster full-name -> folder key it should claim (handles non-contiguous abbreviations)
    norm('The Bodega Defense Unit (Model: "No Loitering")'): "bodegaunit",
    norm("The Cybernetic Pit Bull"): "cyberpitbull",
    norm("The Infrastructure Malfunction Droid"): "inframalfunction",
    norm("The Pigeon Swarm Lord"): "pigeonlord",
}

def fuzzy_match(key, index):
    """Exact match first; else longest folder-name that is a substring of the
    character name or vice versa (handles John's shortened folder names like
    'Cyber-Doc' for 'The Black-Market Cyber-Doc')."""
    if key in ALIAS_FOLDER_MATCH and ALIAS_FOLDER_MATCH[key] in index:
        return index[ALIAS_FOLDER_MATCH[key]]
    if key in index:
        return index[key]
    if len(key) < 4:
        return None  # too short to fuzzy-match safely (e.g. "ex" false-matching "apex")
    candidates = []
    for fkey, fname in index.items():
        if len(fkey) < 4:
            continue  # too short, too many false positives
        if fkey in key or key in fkey:
            candidates.append((len(fkey), fname))
    if candidates:
        candidates.sort(reverse=True)
        return candidates[0][1]
    return None

used_folders = set()
for key, entry in roster.items():
    cat = entry["category"]
    is_bad = cat == "boss"
    index = en_index if is_bad else gg_index
    base = os.path.join(ROOT, "assets", "sprites", "Enemies" if is_bad else "Good Guys")
    match = fuzzy_match(key[1], index)
    if match and (base, match) not in used_folders:
        entry["folder"] = os.path.join(base, match)
        entry["folder_status"] = "existing"
        used_folders.add((base, match))
    else:
        entry["folder"] = os.path.join(base, "Working", clean_folder_name(entry["name"]))
        entry["folder_status"] = "new_working"

# report any existing folders that STILL matched nothing (dangling art)
unmatched_gg = [d for d in good_guys_dirs if (os.path.join(ROOT, "assets", "sprites", "Good Guys"), d) not in used_folders]
unmatched_en = [d for d in enemies_dirs if (os.path.join(ROOT, "assets", "sprites", "Enemies"), d) not in used_folders]

final = sorted(roster.values(), key=lambda r: (r["category"], r["name"]))
with open(os.path.join(PIPE, "final_roster.json"), "w", encoding="utf-8") as f:
    json.dump(final, f, indent=2, ensure_ascii=False)

print(f"Total unique characters: {len(final)}")
from collections import Counter
print(Counter(r["category"] for r in final))
print(Counter(r["folder_status"] for r in final))
print("Unmatched Good Guys dirs (no character claimed them):", unmatched_gg)
print("Unmatched Enemies dirs (no character claimed them):", unmatched_en)
