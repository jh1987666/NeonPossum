extends Node

# Persistent player progress, stored as JSON in the user data dir
# (user://neonpossum_save.json — survives between runs and app restarts).

const SAVE_PATH := "user://neonpossum_save.json"

var high_score: int = 0
var best_distance: int = 0
var total_distance: int = 0  # lifetime ft across all runs (death screen + Rex-style unlocks)
var best_combo: int = 0
var total_gems: int = 0      # lifetime gems collected across all runs
var runs: int = 0
var last_claim_day: int = 0  # unix day index of last daily-reward claim
var daily_streak: int = 0
var sound_on: bool = true
var haptics_on: bool = true
var music_vol: float = 1.0
var sfx_vol: float = 1.0
var upgrades: Dictionary = {}   # powerup_id -> level (0..MAX_UP_LEVEL), bought in the shop
# Local device leaderboard (PRD §12, no internet): top-5 runs, each
# {"score": int, "dist": int, "char": String, "day": int(unix day)}.
var best_runs: Array = []
# Distance milestones (PRD §10): ft values already paid out, lifetime.
var milestones_claimed: Array = []
# Achievements (PRD §12): id -> unix day unlocked, plus the lifetime
# counters that feed the threshold checks. Google Play Games sync later.
var achievements: Dictionary = {}
var lifetime_punches: int = 0
var lifetime_powerups: Dictionary = {}   # gate_type -> lifetime count
var gems_spent: int = 0                  # shop + revive spend (Shopaholic tracker)
var bosses_beaten: Array = []            # zone numbers beaten, lifetime

const MAX_UP_LEVEL: int = 5

func _ready() -> void:
	load_game()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	high_score     = int(data.get("high_score", 0))
	best_distance  = int(data.get("best_distance", 0))
	total_distance = int(data.get("total_distance", 0))
	best_combo     = int(data.get("best_combo", 0))
	total_gems     = int(data.get("total_gems", 0))
	runs           = int(data.get("runs", 0))
	last_claim_day = int(data.get("last_claim_day", 0))
	daily_streak   = int(data.get("daily_streak", 0))
	sound_on       = bool(data.get("sound_on", true))
	haptics_on     = bool(data.get("haptics_on", true))
	music_vol      = clampf(float(data.get("music_vol", 1.0)), 0.0, 1.0)
	sfx_vol        = clampf(float(data.get("sfx_vol", 1.0)), 0.0, 1.0)
	var up = data.get("upgrades", {})
	upgrades = up if typeof(up) == TYPE_DICTIONARY else {}
	var br = data.get("best_runs", [])
	best_runs = br if typeof(br) == TYPE_ARRAY else []
	var mc = data.get("milestones_claimed", [])
	milestones_claimed = mc if typeof(mc) == TYPE_ARRAY else []
	var ach = data.get("achievements", {})
	achievements = ach if typeof(ach) == TYPE_DICTIONARY else {}
	lifetime_punches = int(data.get("lifetime_punches", 0))
	var lp = data.get("lifetime_powerups", {})
	lifetime_powerups = lp if typeof(lp) == TYPE_DICTIONARY else {}
	gems_spent = int(data.get("gems_spent", 0))
	var bb = data.get("bosses_beaten", [])
	bosses_beaten = bb if typeof(bb) == TYPE_ARRAY else []

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"high_score": high_score,
		"best_distance": best_distance,
		"total_distance": total_distance,
		"best_combo": best_combo,
		"total_gems": total_gems,
		"runs": runs,
		"last_claim_day": last_claim_day,
		"daily_streak": daily_streak,
		"sound_on": sound_on,
		"haptics_on": haptics_on,
		"music_vol": music_vol,
		"sfx_vol": sfx_vol,
		"upgrades": upgrades,
		"best_runs": best_runs,
		"milestones_claimed": milestones_claimed,
		"achievements": achievements,
		"lifetime_punches": lifetime_punches,
		"lifetime_powerups": lifetime_powerups,
		"gems_spent": gems_spent,
		"bosses_beaten": bosses_beaten,
	}))

# Daily login reward. Returns {claimed, reward, streak}. Reward escalates with
# the streak (resets if a day was missed). Only pays out once per calendar day.
func try_daily_reward() -> Dictionary:
	var today: int = int(Time.get_unix_time_from_system() / 86400.0)
	if today == last_claim_day:
		return {"claimed": false, "reward": 0, "streak": daily_streak}
	if today == last_claim_day + 1:
		daily_streak += 1
	else:
		daily_streak = 1
	last_claim_day = today
	var reward: int = mini(25 + (daily_streak - 1) * 15, 150)
	total_gems += reward
	save_game()
	return {"claimed": true, "reward": reward, "streak": daily_streak}

# --- Shop upgrades -------------------------------------------------------
func get_upgrade(id: String) -> int:
	return int(upgrades.get(id, 0))

func upgrade_cost(id: String) -> int:
	return 60 * (get_upgrade(id) + 1)   # 60, 120, 180, 240, 300

# A powerup's duration scales 1.0 .. 2.0× across its 5 upgrade levels.
func upgrade_mult(id: String) -> float:
	return 1.0 + 0.2 * float(get_upgrade(id))

func try_buy_upgrade(id: String) -> bool:
	if get_upgrade(id) >= MAX_UP_LEVEL:
		return false
	var cost: int = upgrade_cost(id)
	if total_gems < cost:
		return false
	total_gems -= cost
	gems_spent += cost
	upgrades[id] = get_upgrade(id) + 1
	save_game()
	return true

func count_powerup(id: String) -> void:
	lifetime_powerups[id] = int(lifetime_powerups.get(id, 0)) + 1

# Returns true only the FIRST time an achievement id is unlocked.
func try_unlock(id: String) -> bool:
	if achievements.has(id):
		return false
	achievements[id] = int(Time.get_unix_time_from_system() / 86400.0)
	save_game()
	return true

# Add gems (e.g. mission rewards) to the lifetime/spendable tally.
func add_gems(n: int) -> void:
	total_gems += n
	save_game()

# Call at the end of a run. Returns true if this run set a new high score.
# NOTE: gems are banked live (in main.on_gem_collected) so they're spendable
# mid-run; we do NOT add them here or they'd be counted twice.
func record_run(score: int, distance: int, gems: int, run_combo: int = 0, char_id: String = "") -> bool:
	runs += 1
	total_distance += distance
	best_distance = maxi(best_distance, distance)
	best_combo = maxi(best_combo, run_combo)
	var is_best: bool = score > high_score
	if is_best:
		high_score = score
	# Local leaderboard: keep the 5 highest-scoring runs on this device.
	best_runs.append({"score": score, "dist": distance, "char": char_id,
		"day": int(Time.get_unix_time_from_system() / 86400.0)})
	best_runs.sort_custom(func(a, b): return int(a.score) > int(b.score))
	if best_runs.size() > 5:
		best_runs.resize(5)
	save_game()
	return is_best

# 1-based rank of a score on the local board, 0 if it doesn't place.
func best_rank(score: int) -> int:
	for i in range(best_runs.size()):
		if score >= int(best_runs[i].score):
			return i + 1
	return best_runs.size() + 1 if best_runs.size() < 5 else 0
