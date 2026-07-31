"""Gem-economy simulator (backlog #10: "economy sim pass FIRST").

Reads the LIVE numbers from game_config.json and mirrors the code-side
constants (missions.gd rewards, save_data.upgrade_cost, main.revive_cost),
then models daily gem inflow for three player profiles and compares it to
every sink. Re-run after any tuning change:

    python tools/economy_sim.py

Code-side constants mirrored here (update if the code changes):
  - missions.gd POOL rewards            (checked 2026-07-19)
  - save_data.upgrade_cost = 60*(lvl+1), 5 levels  -> 900/powerup
  - main.revive_cost = 40 + 40*used               (40/80/120)
"""
import json
from pathlib import Path

CFG = json.loads((Path(__file__).parent.parent / "game_config.json").read_text(encoding="utf-8"))

# --- Inflow model ----------------------------------------------------------
# Gem pickup rate: anchored to PRD §9 "average casual run 15-40 gems" and the
# mission scale ("Collect 30 gems" = roughly one run). We model gems/1000 ft
# and let profiles differ by distance + pickup skill (magnet use, lines).
# CALIBRATED 2026-07-20 from John's live screenshots: ~104 gems at ~1,850 ft
# and 316 at ~2,400 ft with jetpack hoovering — call it 56/1000 ft baseline
# (was a 14/1000 guess; real spawns + magnet + meter run ~4x hotter).
GEMS_PER_1000FT = 56.0
SKILL_MULT = {"casual": 0.85, "regular": 1.15, "grinder": 1.35}   # magnet/meter use

# Profile: distance per run (ft), runs per day, missions completed per day.
PROFILES = {
    "casual":  {"ft": 1500,  "runs": 3,  "missions": 1.0},
    "regular": {"ft": 3500,  "runs": 6,  "missions": 2.5},
    "grinder": {"ft": 8000,  "runs": 12, "missions": 4.0},
}
MISSION_AVG = sum(m["reward"] for m in [
    {"reward": 25}, {"reward": 60}, {"reward": 30}, {"reward": 80},
    {"reward": 30}, {"reward": 70}, {"reward": 35}, {"reward": 50}, {"reward": 20},
]) / 9.0

MILESTONE_TOTAL = sum(m["gems"] for m in CFG["milestones"])

def daily_inflow(p):
    prof = PROFILES[p]
    run_gems = prof["ft"] / 1000.0 * GEMS_PER_1000FT * SKILL_MULT[p]
    return prof["runs"] * run_gems + prof["missions"] * MISSION_AVG

# --- Sinks -----------------------------------------------------------------
UPGRADE_FULL_ONE = sum(60 * (l + 1) for l in range(5))          # 900
UPGRADE_IDS = ["magnet", "ball", "speed", "jetpack"]
UPGRADE_FULL_ALL = UPGRADE_FULL_ONE * len(UPGRADE_IDS)          # 3600
REVIVES_DAY = 40 + 80                                           # ~2 revives/day habit

def main():
    print(f"milestone lifetime pool: {MILESTONE_TOTAL} gems (one-time)")
    print(f"mission avg reward: {MISSION_AVG:.0f} gems")
    print(f"full upgrade sink: {UPGRADE_FULL_ONE}/powerup, {UPGRADE_FULL_ALL} all\n")
    hdr = f"{'profile':9} {'gems/run':>9} {'gems/day':>9} {'days->1 maxed':>14} {'days->all maxed':>16}"
    print(hdr); print("-" * len(hdr))
    for p in PROFILES:
        prof = PROFILES[p]
        run_gems = prof["ft"] / 1000.0 * GEMS_PER_1000FT * SKILL_MULT[p]
        day = daily_inflow(p)
        print(f"{p:9} {run_gems:9.0f} {day:9.0f} {UPGRADE_FULL_ONE/day:14.1f} {UPGRADE_FULL_ALL/day:16.1f}")
    print("\ncharacter-price bands for the 14-card roster (target: 1 unlock per")
    print("2-4 regular days early, 1 per 1-2 weeks late):")
    reg = daily_inflow("regular")
    for name, mult in [("starter tier (cards 2-5)", 2.5), ("mid tier (6-10)", 6.0),
                       ("late tier (11-13)", 11.0), ("prestige (14th)", 18.0)]:
        print(f"  {name:24} ~{int(round(reg * mult / 50) * 50)} gems")

if __name__ == "__main__":
    main()
