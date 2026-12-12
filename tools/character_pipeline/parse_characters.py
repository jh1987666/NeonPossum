#!/usr/bin/env python3
"""
Parses F:\\J Hayes\\AI\\NeonPossum\\characters.txt (the master lore doc) into a
structured JSON roster: master_characters.json.

The source file mixes several hand-written formats across its ~2300 lines.
This script scopes regexes to line-ranges per format rather than trying one
universal pattern (the formats are too inconsistent for that).

Later-occurring entries with the same normalized name OVERWRITE earlier ones,
because later sections in the file are consistently the richer/expanded
rewrite of an earlier one-liner (e.g. bullet "Cycle 1 Ranged" boss blocks are
richer than the early "Abilities/Powers:" prose for the same boss).

Output: one row per unique character:
  name, category, description, folder_hint, source_line
"""
import re, json, sys

SRC = r"F:\J Hayes\AI\NeonPossum\characters.txt"

with open(SRC, encoding="utf-8") as f:
    lines = f.readlines()

def join(a, b):
    """1-indexed inclusive line range -> text block"""
    return "".join(lines[a-1:b])

roster = {}  # normalized_name -> dict

def norm(name):
    return re.sub(r"\s+", " ", name).strip().lower()

def add(name, category, description, source_line):
    name = re.sub(r"\s+", " ", name).strip()
    if not name or len(name) > 90:
        return
    key = norm(name)
    roster[key] = {
        "name": name,
        "category": category,
        "description": re.sub(r"\s+", " ", description).strip(),
        "source_line": source_line,
    }

# ---------------------------------------------------------------------------
# FORMAT A: "Name\n\nInfo: ...\n\nAbilities/Powers: ...\n\n" prose blocks.
# Used for bad guys (lines ~6-461) and good guys (lines ~465-1087).
# Some entries use "* Info:" / "* Abilities/Powers:" bullet style instead.
# ---------------------------------------------------------------------------
def parse_format_a(block_text, base_line, category):
    # Normalize the "* Info:" bullet variant to match the blank-line variant
    text = block_text
    pattern = re.compile(
        r"(?P<name>^[A-Z][^\n]{2,90}?)\n+"
        r"[\*\s]*Info:\s*(?P<info>.+?)\n+"
        r"[\*\s]*Abilities/Powers:\s*(?P<abilities>.+?)"
        r"(?=\n{2,}[A-Z]|\n+Faction:|\Z)",
        re.MULTILINE | re.DOTALL,
    )
    for m in pattern.finditer(text):
        name = m.group("name").strip()
        if name.startswith("Faction:") or name.startswith("Info:"):
            continue
        info = m.group("info").strip()
        line_no = base_line + text[:m.start()].count("\n")
        add(name, category, info, line_no)

# Bad guys prose (lines 6-461)
parse_format_a(join(6, 461), 6, "boss_early")
# Good guys prose incl. inline faction prose lists (lines 465-1087)
parse_format_a(join(465, 1087), 465, "goodguy_early")

# ---------------------------------------------------------------------------
# FORMAT B: numbered "N. Name <desc sentence(s)>\n• Core/Laser: ...\n
#            • Punch: ...\n• Salvo: ...\n________" boss blocks.
# Used lines ~1090-1488 (standard/mutant/human/AI/animal/special/holiday bosses)
# and lines ~1818-2288 ("More bad guys" 76-150).
# Also matches un-numbered named bosses like ELIZA / Magnitude (no leading N.).
# ---------------------------------------------------------------------------
def parse_format_b(block_text, base_line, category):
    text = block_text
    pattern = re.compile(
        r"^(?:\d+\.\s*)?"
        r"(?P<name>[A-Z][^\n]{2,90}?)"
        r"(?:\s+(?P<inline_desc>[A-Z][^\n]*))?\n"
        r"(?P<bullets>(?:•[^\n]*\n)+)"
        r"_{5,}",
        re.MULTILINE,
    )
    for m in pattern.finditer(text):
        name = m.group("name").strip()
        # Strip a trailing parenthetical from the name into description context
        desc = (m.group("inline_desc") or "").strip()
        bullets = m.group("bullets").strip().replace("\n", " ")
        full_desc = (desc + " " + bullets).strip() if desc else bullets
        line_no = base_line + text[:m.start()].count("\n")
        add(name, category, full_desc, line_no)

parse_format_b(join(1090, 1488), 1090, "boss_bullet")
parse_format_b(join(1818, 2288), 1818, "boss_bullet_more")

# ---------------------------------------------------------------------------
# FORMAT C: good-guy prose-with-bullets, e.g.
#   "Captain Neon Possum (The Chemist) — \"Safety First!\" <desc>\n
#    • 3-Lane Mechanic: ...\n________"
# lines ~1497-1588
# ---------------------------------------------------------------------------
def parse_format_c(block_text, base_line, category):
    text = block_text
    pattern = re.compile(
        r"^(?P<name>[A-Z][^\n—]{2,60}?)"
        r"(?:\s*\([^)]*\))?"
        r"(?:\s*—\s*(?P<desc1>[^\n]*))?\n"
        r"(?P<bullets>(?:•[^\n]*\n)+)"
        r"_{5,}",
        re.MULTILINE,
    )
    for m in pattern.finditer(text):
        name = m.group("name").strip()
        desc = (m.group("desc1") or "").strip()
        bullets = m.group("bullets").strip().replace("\n", " ")
        full_desc = (desc + " " + bullets).strip()
        line_no = base_line + text[:m.start()].count("\n")
        add(name, category, full_desc, line_no)

parse_format_c(join(1495, 1588), 1495, "goodguy_premium")

# ---------------------------------------------------------------------------
# FORMAT D: tab-separated faction tables:
#   "Name (parenthetical physical detail)\tMechanic description"
# lines ~1589-1816 (Faction 1-10 + Seasonal Reserves)
# ---------------------------------------------------------------------------
def parse_format_d(block_text, base_line, category):
    text = block_text
    for i, raw in enumerate(text.split("\n")):
        if "\t" not in raw:
            continue
        parts = raw.split("\t")
        if len(parts) < 2:
            continue
        name_part = parts[0].strip()
        mech = parts[-1].strip()
        m = re.match(r"^(?P<name>The [^(]+?|[A-Z][^(]{2,40}?)\s*(?:\((?P<paren>[^)]*)\))?$", name_part)
        if not m:
            continue
        name = m.group("name").strip()
        paren = (m.group("paren") or "").strip()
        if not name or name in ("Runner", "Event"):
            continue
        desc = f"{paren}. Ability: {mech}" if paren else f"Ability: {mech}"
        line_no = base_line + i
        add(name, category, desc, line_no)

parse_format_d(join(1589, 1816), 1589, "goodguy_faction")

# ---------------------------------------------------------------------------
print(f"Parsed {len(roster)} unique characters.")
by_cat = {}
for v in roster.values():
    by_cat[v["category"]] = by_cat.get(v["category"], 0) + 1
for k, v in sorted(by_cat.items()):
    print(f"  {k}: {v}")

out = sorted(roster.values(), key=lambda r: r["source_line"])
with open(r"F:\J Hayes\AI\NeonPossum\tools\character_pipeline\master_characters.json", "w", encoding="utf-8") as f:
    json.dump(out, f, indent=2, ensure_ascii=False)
print("Wrote master_characters.json")
