extends Node2D

# Boss duel, Minion Rush style: the boss broadcasts from a jumbotron at the end
# of the track and fires CHEST-CANNON LASERS down telegraphed lanes — dodge by
# switching lanes. Between volleys it exposes a STRIKE TARGET in a lane; run into
# it to fire back and chip the boss's health. You can't win by only surviving —
# you have to land hits. Get lasered (in the wrong lane) and it's a wipeout.

signal boss_defeated(reward: int)

const Perspective = preload("res://scripts/perspective.gd")
const LANE_WX := [270.0, 540.0, 810.0]   # world-X of the three lanes
const PLAYER_P := 0.82                    # progress of the player plane

# One entry per zone. `tex` is the broadcast portrait shown on the jumbotron.
# NOTE 2026-07-03: the old root-level Enemies/*.png defaults were MOVED into
# boss folders during the scaffold reorg — those tex loads silently returned
# null (empty jumbotron). Every boss now has Enemies/<folder>/portrait.png
# (copied from the surviving originals), which the loader prefers anyway;
# tex paths below point at the surviving source files as last-resort backup.
const BOSSES := [
	# NO MORE JUMBOTRON BOXES (John 2026-07-10): every boss is IN the world,
	# placed on the road with the same perspective projection as obstacles.
	#   height_ft — physical height (the goblin is ~4 ft); drawn size derives
	#     from it via Perspective.depth_scale(p), so 10 ft reads as 10 ft.
	#   p        — road progress where she stands (player plane is 1.0).
	#   hover    — floats above the road (glow disc instead of contact shadow);
	#     use for hologram/winged bosses and any art without feet.
	#   core_dx/core_yf — chest-core (laser origin) as a fraction of drawn
	#     half-width / height-from-top.
	# Art source: flipbook jumbo_*.png frames, else stand_still.png cutout.
	# Canon name per John 2026-07-09 (PRD §5B); folder keeps its historical name.
	# core_dx_fire/core_yf_fire (2026-07-20): jumbo_fire_NN is a DIFFERENT pose/
	# crop than idle (leans in, arms move) — a single dx/yf eyeballed against
	# idle lands beams in empty air once FIRE swaps the texture (John: lasers
	# from nowhere). Re-measured against jumbo_fire_02 per boss, same recipe as
	# the Apex fix below. Only used while phase == FIRE; core_dx/core_yf still
	# cover idle/telegraph/strike/salvo poses.
	{"name": "THE COMMISSIONER", "folder": "Sentinel Prime", "tex": "res://assets/sprites/Enemies/Sentinel Prime/1759451820042.png", "hp": 6,  "rim": Color(1.0, 0.16, 0.67),
		"stand": true, "height_ft": 10.0, "p": 0.72, "core_dx": 0.24, "core_yf": 0.37,
		"core_dx_fire": 0.13, "core_yf_fire": 0.39},
	# Male transit-cop robot (John's Gemini video 7/10) — grounded, lasers
	# from his FISTS (forearm launchers). Fire pose spreads the arms wide —
	# fists sit near the frame edges, much farther out than the idle chest dx.
	{"name": "TRANSIT WARDEN",  "folder": "Transit Warden", "tex": "res://assets/sprites/Enemies/Transit Warden/1759459781440.png", "hp": 8,  "rim": Color(1.0, 0.75, 0.1),
		"stand": true, "height_ft": 11.0, "p": 0.72, "core_dx": 0.54, "core_yf": 0.45,
		# 7/30 recal off the BAKED muzzle flash in jumbo_fire_02 (launcher mouth
		# at canvas x 0.28 / y 0.33) — 0.84 was aiming at the fist's outer edge.
		"core_dx_fire": 0.44, "core_yf_fire": 0.33},
	# Machine-empress (John's Gemini video 7/10) — grounded, palm-fire (one
	# outstretched hand, not a symmetric chest). dx_fire pulled in from the
	# raised hand to her shoulder line so the mirrored (unused) side still
	# lands on her body instead of empty air.
	{"name": "THE RAT QUEEN",   "folder": "Rat Queen", "tex": "res://assets/sprites/Enemies/Transit Warden/1759464122346.png", "hp": 8,  "rim": Color(0.75, 0.4, 1.0),
		"stand": true, "height_ft": 12.0, "p": 0.74, "core_dx": 0.30, "core_yf": 0.31,
		"core_dx_fire": 0.35, "core_yf_fire": 0.30},
	# Blue hologram AI (John's Gemini video 7/10) — hovers, palm-fire (crossed
	# palms in front of chest, angled pose).
	{"name": "SYNAPSIS",        "folder": "Synapsis", "tex": "res://assets/sprites/Enemies/Transit Warden/1759468156743.png", "hp": 10, "rim": Color(0.4, 0.7, 1.0),
		"stand": true, "hover": true, "height_ft": 10.0, "p": 0.70, "core_dx": 0.23, "core_yf": 0.21,
		# 7/30: her body sits RIGHT of canvas center (~x 0.65) in the fire art —
		# cxf shifts both cores onto her; small dx keeps them on the crossed arms.
		"core_dx_fire": 0.10, "core_yf_fire": 0.27, "core_cxf_fire": 0.15},
	# APEX = the gear-maiden TWINS (John 2026-07-09, from his Gemini video).
	# Full-body frames (rebuild_apex_fullbody.py) — grounded, feet on the road.
	{"name": "APEX",            "folder": "Apex", "tex": "res://assets/sprites/Enemies/Transit Warden/1759468823536.png", "hp": 10, "rim": Color(0.85, 0.5, 1.0),
		# dx 0.62 = each TWIN's chest (0.27 was the empty space BETWEEN them —
		# beams fired from thin air; John 7/16). Re-read from jumbo_fire_02 grid.
		"stand": true, "height_ft": 11.0, "p": 0.68, "core_dx": 0.62, "core_yf": 0.24,
		# 7/30: fire art = twins holding gear-cannons INBOARD (rings at canvas
		# x ~0.32 / 0.57, y ~0.22), not at their chests — shift left + pull in.
		"core_dx_fire": 0.25, "core_yf_fire": 0.22, "core_cxf_fire": -0.05},
]

enum Phase { IDLE, INTRO, TELEGRAPH, FIRE, STRIKE, SALVO, COOLDOWN }

var main: Node = null
var spawner: Node = null
var active: bool = false
var hp: int = 4
var max_hp: int = 4
var zone: int = 1
var rim: Color = Color(1.0, 0.16, 0.67)
var t: float = 0.0
var flash: float = 0.0
var boss_sprite: Sprite2D = null
var _fx: Node2D = null   # beam/flare overlay — must render ABOVE the body art
var base_scale: Vector2 = Vector2.ONE

# Jumbotron flipbook (2026-07-03). Drop numbered frames in the boss folder:
#   jumbo_01.png..jumbo_NN.png            — idle loop (required for animation)
#   jumbo_telegraph_01.png.. / jumbo_fire_01.png.. / jumbo_strike_01.png..
#     — optional per-phase clips; fire plays one-shot, others loop.
# Slice sheets with tools/sprite_pipeline/slice_boss_sheet.py. Fallback
# chain: phase clip -> idle loop -> portrait.png -> default tex.
var anim_pools: Dictionary = {}
const JUMBO_FPS: float = 6.0
# s into FIRE when the beam commits: she winds up first, then the beam lances out
# and holds. The hit resolves here too, so the player is only struck once the beam
# actually fires from her body — not the instant the FIRE phase starts.
const FIRE_LANCE: float = 0.30

var phase: int = Phase.IDLE
var phase_t: float = 0.0
var target_lanes: Array = []      # lanes the chest cannons are aiming at
var fired_hit: bool = false       # laser already resolved against the player
var strike_obs: Node = null       # the current strike target (if any)
var salvo_targets: Array = []     # multiple punch targets during a missile salvo
var phase_count: int = 0          # fire cycles completed — drives strike vs salvo cadence
var counter_t: float = 0.0        # counter-shot bolt animation clock

# Jumbotron geometry (world space, top-center of the 1080-wide play area).
const SCREEN_CX: float = 540.0
const SCREEN_TOP: float = 110.0
const SCREEN_W: float = 620.0
const SCREEN_H: float = 460.0

# Stand mode: the boss is physically in the world — feet (or hover point) on
# the road at progress `p`, sized by the same depth_scale the obstacles use.
const PLAYER_VIS_H: float = 280.0   # player.gd VIS_H_STAND — the 4 ft goblin
const PLAYER_FT: float = 4.0
var stand_mode: bool = false
var stand_hover: bool = false
var stand_target_h: float = 400.0   # drawn height, computed in start()
var stand_ground_y: float = 1100.0  # screen y of her spot on the road
var core_dx: float = 0.26
var core_yf: float = 0.40
# FIRE-phase-only overrides (2026-07-20 fix) — the jumbo_fire_NN pose differs
# from idle enough that one offset can't cover both; falls back to core_dx/
# core_yf when a boss has no override (e.g. Apex, whose base dx/yf is already
# fire-calibrated per the 7/16 note above).
var core_dx_fire: float = -1.0   # -1 sentinel = "no override, use core_dx"
var core_yf_fire: float = -1.0
# Horizontal CENTER shift (fraction of drawn width) applied only during FIRE.
# Bosses whose fire art isn't centered on its canvas (Synapsis right-of-center,
# Apex twins inboard-left) can't be hit by the symmetric ±dx formula alone.
var core_cxf_fire: float = 0.0

func setup(main_ref: Node) -> void:
	main = main_ref
	spawner = main.obstacle_spawner
	z_index = 40
	boss_sprite = Sprite2D.new()
	boss_sprite.centered = true
	add_child(boss_sprite)
	# FX overlay: beams/cores/muzzle flares draw ABOVE the body art. A node's
	# own _draw renders BELOW its children, so drawing beams there buried the
	# first stretch of every beam (and the whole muzzle flare) behind the boss
	# sprite — the beam only surfaced past her silhouette, reading as "fired
	# from thin air behind her" (John 7/30). Same child-above-parent-canvas
	# rule as the 7/20 jetpack fix.
	_fx = Node2D.new()
	add_child(_fx)   # added after boss_sprite = renders above it
	_fx.draw.connect(_draw_fx)
	visible = false

func is_active() -> bool:
	return active

func start(z: int) -> void:
	zone = z
	var def: Dictionary = BOSSES[clampi(z - 1, 0, BOSSES.size() - 1)]
	max_hp = int(def.hp)
	hp = max_hp
	rim = def.rim
	# Prefer a clean sliced portrait dropped at Enemies/<Folder>/portrait.png; else the default.
	var tex_path: String = def.tex
	if def.has("folder"):
		var p := "res://assets/sprites/Enemies/%s/portrait.png" % def.folder
		if ResourceLoader.exists(p):
			tex_path = p
	_load_anim_pools(str(def.get("folder", "")))
	# A boss without flipbook frames can still stand in the world via a single
	# cutout still at Enemies/<folder>/stand_still.png (rembg'd portrait).
	if not anim_pools.has("idle"):
		var still_p := "res://assets/sprites/Enemies/%s/stand_still.png" % str(def.get("folder", ""))
		if ResourceLoader.exists(still_p):
			anim_pools["idle"] = [load(still_p)]
	var tex: Texture2D = load(tex_path)
	if anim_pools.has("idle"):
		tex = anim_pools["idle"][0]   # frames share cell geometry; scale from frame 1
	# Stand mode needs cutout art — a full-scene portrait standing on the road
	# would read as a floating rectangle. Without it: legacy jumbotron box.
	stand_mode = bool(def.get("stand", false)) and anim_pools.has("idle")
	stand_hover = bool(def.get("hover", false))
	core_dx = float(def.get("core_dx", 0.26))
	core_yf = float(def.get("core_yf", 0.40))
	core_dx_fire = float(def.get("core_dx_fire", -1.0))
	core_yf_fire = float(def.get("core_yf_fire", -1.0))
	core_cxf_fire = float(def.get("core_cxf_fire", 0.0))
	var boss_p: float = float(def.get("p", 0.72))
	stand_ground_y = Perspective.screen_y(boss_p)
	stand_target_h = PLAYER_VIS_H * (float(def.get("height_ft", 10.0)) / PLAYER_FT) \
		* Perspective.depth_scale(boss_p)
	boss_sprite.texture = tex
	if tex:
		var sc: float
		if stand_mode:
			sc = stand_target_h / float(tex.get_height())
			base_scale = Vector2(sc, sc)
			boss_sprite.scale = base_scale
			boss_sprite.position = Vector2(SCREEN_CX, stand_ground_y - stand_target_h * 0.5)
		else:
			sc = minf(SCREEN_W / float(tex.get_width()), SCREEN_H / float(tex.get_height()))
			base_scale = Vector2(sc, sc)
			boss_sprite.scale = base_scale
			boss_sprite.position = Vector2(SCREEN_CX, SCREEN_TOP + SCREEN_H * 0.5)
	# Freeze normal spawners — the boss owns the track now.
	spawner.stop()
	main.gem_spawner.stop()
	main.gate_spawner.stop()
	main._clear_spawned()
	active = true
	t = 0.0
	flash = 0.0
	counter_t = 0.0
	phase_count = 0
	target_lanes = []
	salvo_targets.clear()
	_set_phase(Phase.INTRO)
	visible = true
	_boss_intro_card(z, def.name, def.rim)
	_announce(def.name)
	Sfx.play_voice("boss", 0.9)
	queue_redraw()
	if _fx:
		_fx.queue_redraw()

func stop() -> void:
	active = false
	visible = false
	if is_instance_valid(strike_obs):
		strike_obs.queue_free()
	strike_obs = null
	for o in salvo_targets:
		if is_instance_valid(o):
			o.queue_free()
	salvo_targets.clear()

func _set_phase(p: int) -> void:
	phase = p
	phase_t = 0.0

func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 3.0)
	if counter_t > 0.0:
		counter_t = maxf(0.0, counter_t - delta * 2.4)
	_animate_boss()
	phase_t += delta

	match phase:
		Phase.INTRO:
			if phase_t > 1.7:
				_begin_telegraph()
		Phase.TELEGRAPH:
			# Rage: telegraph is 30% shorter below half HP — less time to react
			var tele_dur: float = 0.6 if hp <= max_hp / 2 else 0.9
			if phase_t > tele_dur:
				_begin_fire()
		Phase.FIRE:
			_resolve_laser()
			if phase_t > 0.5:
				# Odd cycles: single strike target. Even cycles (or wounded): missile salvo.
				if phase_count % 2 == 0 or hp <= max_hp / 2:
					_begin_salvo()
				else:
					_begin_strike()
		Phase.STRIKE:
			# Window to catch the strike target. Ends when it's hit (freed) or times out.
			if not is_instance_valid(strike_obs):
				strike_obs = null
				_set_phase(Phase.COOLDOWN)
			elif phase_t > 2.6:
				if is_instance_valid(strike_obs):
					strike_obs.queue_free()
				strike_obs = null
				_set_phase(Phase.COOLDOWN)
		Phase.SALVO:
			# Scrub any targets that scrolled off or were already freed.
			salvo_targets = salvo_targets.filter(func(o): return is_instance_valid(o))
			if salvo_targets.is_empty():
				_set_phase(Phase.COOLDOWN)
			elif phase_t > 3.5:
				for o in salvo_targets:
					if is_instance_valid(o):
						o.queue_free()
				salvo_targets.clear()
				_set_phase(Phase.COOLDOWN)
		Phase.COOLDOWN:
			if phase_t > 0.6:
				_begin_telegraph()
	queue_redraw()
	if _fx:
		_fx.queue_redraw()

# --- Phase entries ---------------------------------------------------------

func _begin_telegraph() -> void:
	# Aim at 1 lane early, 2 lanes once the boss is wounded (harder).
	var n: int = 1 if hp > max_hp / 2 else 2
	target_lanes = _pick_lanes(n)
	fired_hit = false
	_set_phase(Phase.TELEGRAPH)

func _begin_fire() -> void:
	fired_hit = false
	flash = 0.5
	phase_count += 1
	var shake_amt: float = 14.0 if hp <= max_hp / 2 else 7.0
	main.add_shake(shake_amt)
	Sfx.play("hit")
	_set_phase(Phase.FIRE)

func _resolve_laser() -> void:
	if fired_hit or not is_instance_valid(main.player):
		return
	var pl: Node = main.player
	if not pl.is_alive:
		return
	if phase_t < FIRE_LANCE:
		return   # beam is still winding up — no hit until it lances (see _draw_fx)
	# Lasers sweep whole lanes; only a lane change (or flying) saves you.
	if pl.lane in target_lanes \
			and pl.state != pl.State.BALL and pl.state != pl.State.JETPACK:
		fired_hit = true
		# Greater/lesser boss damage (John 7/16): an enraged boss (below half
		# HP) burns 2 player hearts per laser; normal lasers burn 1.
		pl.take_hit("frontal", 2 if hp <= max_hp / 2 else 1)

func _begin_strike() -> void:
	target_lanes = []
	# Expose a strike target: an npc-style "punch" you run into to fire back.
	var def: Dictionary = _type_def("npc")
	if def.is_empty():
		_set_phase(Phase.COOLDOWN)
		return
	var obs: Node = preload("res://scenes/obstacle.tscn").instantiate()
	spawner.add_child(obs)
	obs.zone = zone
	obs.setup(def, [randi() % 3], main.get_speed())
	obs.punched.connect(_on_strike_hit)
	strike_obs = obs
	_set_phase(Phase.STRIKE)

func _begin_salvo() -> void:
	target_lanes = []
	salvo_targets.clear()
	# 2 missiles at full health, 3 when wounded (below half HP).
	var n: int = 3 if hp <= max_hp / 2 else 2
	var lanes: Array = [0, 1, 2]
	lanes.shuffle()
	var used: Array = lanes.slice(0, n)
	var def: Dictionary = _type_def("npc")
	if def.is_empty():
		_set_phase(Phase.COOLDOWN)
		return
	for li in used:
		var obs: Node = preload("res://scenes/obstacle.tscn").instantiate()
		spawner.add_child(obs)
		obs.zone = zone
		obs.setup(def, [li], main.get_speed())
		obs.salvo_projectile = true
		obs.punched.connect(func(_sc: int): _on_salvo_hit(obs))
		salvo_targets.append(obs)
	_set_phase(Phase.SALVO)
	# Brief HUD prompt so the player knows to punch back.
	var label: Label = main.get_node("HUD/ComboLabel")
	label.text = "PUNCH BACK!"
	label.modulate = Color(1.0, 0.9, 0.1, 1.0)
	label.scale = Vector2(1.2, 1.2)
	var tw := create_tween()
	tw.tween_property(label, "scale", Vector2.ONE, 0.2)
	tw.tween_interval(1.2)
	tw.tween_callback(func(): if active and phase == Phase.SALVO: label.text = "")

func _on_salvo_hit(obs: Node) -> void:
	salvo_targets.erase(obs)
	counter_t = 1.0
	_take_damage()

func _on_strike_hit(_score: int) -> void:
	# Player landed a hit — fire a counter-bolt up at the boss and damage it.
	counter_t = 1.0
	strike_obs = null
	_take_damage()

func _take_damage() -> void:
	hp -= 1
	flash = 1.0
	Sfx.play_voice("boss_taunt", 0.5)
	Sfx.play("powerup")
	main.add_shake(16.0)
	get_node("/root/Missions").report("boss_hit", 1)
	if hp <= 0:
		_defeat()

func _defeat() -> void:
	active = false
	if is_instance_valid(strike_obs):
		strike_obs.queue_free()
	strike_obs = null
	var reward: int = 50 + zone * 50
	Sfx.play("powerup")
	main.add_shake(40.0)
	var label: Label = main.get_node("HUD/ComboLabel")
	label.text = "BOSS DOWN!\n+%d ◈" % reward
	label.modulate = Color(0.4, 1.0, 0.5, 1.0)
	label.scale = Vector2(1.4, 1.4)
	var tw := create_tween()
	tw.tween_property(label, "scale", Vector2.ONE, 0.4)
	tw.tween_interval(1.4)
	tw.tween_callback(func(): label.text = "")
	var ft := create_tween()
	ft.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.8)
	ft.tween_callback(func():
		visible = false
		modulate = Color.WHITE)
	emit_signal("boss_defeated", reward)

# --- Helpers ---------------------------------------------------------------

func _pick_lanes(n: int) -> Array:
	# Each boss has a signature pattern that makes it feel distinct.
	match zone:
		1:  # THE COMMISSIONER — sweeping single shot, alternates sides
			var side: int = phase_count % 2   # left then right then left
			return [side * 2]                 # 0 or 2 (never center)
		2:  # TRANSIT WARDEN — pincer: both outer lanes simultaneously
			if n >= 2:
				return [0, 2]
			return [[0, 2][randi() % 2]]
		3:  # RAT QUEEN — random but always hits center on odd cycles
			if phase_count % 2 == 1:
				return [1]
			var sides := [0, 2]; sides.shuffle()
			return sides.slice(0, clampi(n, 1, 2))
		4:  # SYNAPSIS — rapid salvo rotating through lane PAIRS. Cap is 2, not
			# 3: lasers are lane-dodge-only, so 3 lanes = unavoidable hit
			# (same bug class as the enraged-Apex fix, John 2026-07-27).
			var order := [[0,1],[1,2],[0,2],[1,0],[2,1],[0,2]]
			return order[phase_count % order.size()].slice(0, clampi(n, 1, 2))
		5:  # APEX — pure random (the unpredictability IS the difficulty).
			# NEVER all 3 lanes: lasers are lane-dodge-only (_resolve_laser),
			# so a 3-lane volley was a guaranteed unavoidable hit — and enraged
			# lasers burn 2 hearts, so "there's literally no way to win"
			# (John 2026-07-27). Cardinal rule: every volley leaves a safe lane.
			var all := [0, 1, 2]; all.shuffle()
			return all.slice(0, clampi(n, 1, 2))
		_:
			var all2 := [0, 1, 2]; all2.shuffle()
			return all2.slice(0, clampi(n, 1, 2))

func _type_def(id: String) -> Dictionary:
	for ty in main.config.obstacles.types:
		if str(ty.id) == id:
			return ty
	return {}

# Full-screen 2-second title card: zone name top, boss name large center, rimlight color.
# Engine.time_scale briefly freezes gameplay to let the card land before lasers start.
func _boss_intro_card(zone_num: int, boss_name: String, rim: Color) -> void:
	var zone_names: Array = main.config.zones.names if main.config.has("zones") else []
	var zone_label: String = zone_names[clampi(zone_num - 1, 0, zone_names.size() - 1)] if zone_names.size() > 0 else ("ZONE %d" % zone_num)

	var card := CanvasLayer.new()
	card.layer = 30
	main.add_child(card)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.01, 0.06, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(bg)

	var zone_lbl := Label.new()
	zone_lbl.text = "— ZONE %d —\n%s" % [zone_num, zone_label.to_upper()]
	zone_lbl.add_theme_font_size_override("font_size", 34)
	zone_lbl.add_theme_color_override("font_color", Color(rim.r, rim.g, rim.b, 0.75))
	zone_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone_lbl.anchor_left = 0.0; zone_lbl.anchor_right = 1.0
	zone_lbl.offset_top = 660; zone_lbl.offset_bottom = 760
	card.add_child(zone_lbl)

	var boss_lbl := Label.new()
	boss_lbl.text = boss_name
	boss_lbl.add_theme_font_size_override("font_size", 76)
	boss_lbl.add_theme_color_override("font_color", Color(rim.r, rim.g, rim.b, 1.0))
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.anchor_left = 0.0; boss_lbl.anchor_right = 1.0
	boss_lbl.offset_top = 800; boss_lbl.offset_bottom = 920
	card.add_child(boss_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "INCOMING"
	sub_lbl.add_theme_font_size_override("font_size", 30)
	sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.85, 0.65))
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.anchor_left = 0.0; sub_lbl.anchor_right = 1.0
	sub_lbl.offset_top = 920; sub_lbl.offset_bottom = 970
	card.add_child(sub_lbl)

	# Hold 1.2s, then fade out and remove
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(bg, "color", Color(0.02, 0.01, 0.06, 0.0), 0.4)
	tw.parallel().tween_property(boss_lbl, "modulate", Color(1, 1, 1, 0), 0.4)
	tw.parallel().tween_property(zone_lbl, "modulate", Color(1, 1, 1, 0), 0.4)
	tw.parallel().tween_property(sub_lbl, "modulate", Color(1, 1, 1, 0), 0.4)
	tw.tween_callback(func(): card.queue_free())

func _announce(boss_name: String) -> void:
	var label: Label = main.get_node("HUD/ComboLabel")
	label.text = "⚠ BOSS ⚠\n%s" % boss_name
	label.modulate = Color(1.0, 0.2, 0.3, 1.0)
	label.scale = Vector2(1.4, 1.4)
	var tw := create_tween()
	tw.tween_property(label, "scale", Vector2.ONE, 0.4)
	tw.tween_interval(1.5)
	tw.tween_callback(func(): if active: label.text = "")

# --- Drawing ---------------------------------------------------------------

func _lane_target(lane: int) -> Vector2:
	return Vector2(Perspective.converge_x(LANE_WX[lane], PLAYER_P), Perspective.screen_y(PLAYER_P))

# Keeps the boss feeling alive even on a single still: a slow ken-burns zoom +
# sway, a charge-up swell while the cores spin up, and a forward LUNGE on fire.
# Load flipbook clips for this boss. Frames must be numbered from 01 with no
# gaps; the scan stops at the first missing index.
func _load_anim_pools(folder: String) -> void:
	anim_pools.clear()
	if folder.is_empty():
		return
	var base := "res://assets/sprites/Enemies/%s/" % folder
	for clip in ["idle", "telegraph", "fire", "strike"]:
		var prefix: String = "jumbo_" if clip == "idle" else "jumbo_%s_" % clip
		var frames: Array = []
		for i in range(1, 25):
			var p: String = base + prefix + "%02d.png" % i
			if not ResourceLoader.exists(p):
				break
			frames.append(load(p))
		if not frames.is_empty():
			anim_pools[clip] = frames

# Swap the jumbotron texture from the flipbook. Runs before _animate_boss so
# the breathe/sway/lunge transforms stack on top of the frame change.
func _update_flipbook() -> void:
	if anim_pools.is_empty() or not boss_sprite:
		return
	var clip := "idle"
	var one_shot := false
	if phase == Phase.TELEGRAPH and anim_pools.has("telegraph"):
		clip = "telegraph"
	elif phase == Phase.FIRE and anim_pools.has("fire"):
		clip = "fire"
		one_shot = true
	elif (phase == Phase.STRIKE or phase == Phase.SALVO) and anim_pools.has("strike"):
		clip = "strike"
	var pool: Array = anim_pools.get(clip, anim_pools.get("idle", []))
	if pool.is_empty():
		return
	# Phase clips are clocked from phase start; idle rides the global clock.
	var clock: float = t if clip == "idle" else phase_t
	var idx: int = int(clock * JUMBO_FPS)
	idx = mini(idx, pool.size() - 1) if one_shot else idx % pool.size()
	if boss_sprite.texture != pool[idx]:
		boss_sprite.texture = pool[idx]
		# Flipbook frames are usually a different resolution than the portrait
		# base_scale was derived from (256px cells vs 1024px portrait) — refit
		# so the frame fills its target regardless of source sheet size.
		var tex: Texture2D = pool[idx]
		if tex.get_width() > 0:
			var sc: float = stand_target_h / float(tex.get_height()) if stand_mode \
				else minf(SCREEN_W / float(tex.get_width()), SCREEN_H / float(tex.get_height()))
			base_scale = Vector2(sc, sc)

func _animate_boss() -> void:
	if not boss_sprite:
		return
	_update_flipbook()
	# Still-image bosses (single idle frame) get amplified procedural motion —
	# stronger breathing, wider sway, slow lean — so they never read frozen.
	var still_boss: bool = anim_pools.get("idle", []).size() <= 1
	var breathe: float = 1.0 + (0.045 if still_boss else 0.02) * sin(t * 1.1)
	var sway_x: float = sin(t * 0.9) * (15.0 if still_boss else 8.0)
	var bob_y: float = sin(t * 1.6) * 10.0
	boss_sprite.rotation = sin(t * 0.7) * 0.035 if (still_boss and stand_mode) else 0.0
	var punch: float = 0.0
	match phase:
		Phase.TELEGRAPH:
			breathe += 0.06 * clampf(phase_t / 0.9, 0.0, 1.0)
		Phase.FIRE:
			punch = 1.0 - clampf(phase_t / 0.5, 0.0, 1.0)   # snap forward, then ease back
	boss_sprite.scale = base_scale * (breathe + 0.10 * punch)
	if stand_mode:
		# Scale around the FEET: breathing/lunging must not lift her off the road.
		var h: float = float(boss_sprite.texture.get_height()) * boss_sprite.scale.y if boss_sprite.texture else stand_target_h
		var bottom: float = stand_ground_y
		if stand_hover:
			bottom += -0.14 * stand_target_h + sin(t * 1.3) * 12.0
		boss_sprite.position = Vector2(
			SCREEN_CX + sway_x * 0.35,
			bottom - h * 0.5 + 10.0 * punch)
	else:
		boss_sprite.position = Vector2(
			SCREEN_CX + sway_x,
			SCREEN_TOP + SCREEN_H * 0.5 + bob_y + 26.0 * punch)

# The two glowing chest cores — where the lasers fire from. Tracked to her actual
# (swaying/lunging) position so the beams stay locked to her chest.
func _chest_origin(side: float) -> Vector2:
	var cx: float = boss_sprite.position.x if boss_sprite else SCREEN_CX
	if stand_mode and boss_sprite and boss_sprite.texture:
		# Cores at a configured spot on the standing body (per-boss: single
		# figure = her chest gears; Apex twins = one core per twin's chest).
		# During FIRE, boss_sprite's texture has been swapped to jumbo_fire_NN
		# (a different pose/crop than idle) by _update_flipbook — use the
		# fire-calibrated offset when one is defined for this boss.
		var dx: float = core_dx_fire if (phase == Phase.FIRE and core_dx_fire >= 0.0) else core_dx
		var yf: float = core_yf_fire if (phase == Phase.FIRE and core_yf_fire >= 0.0) else core_yf
		var w: float = float(boss_sprite.texture.get_width()) * boss_sprite.scale.x
		var h: float = float(boss_sprite.texture.get_height()) * boss_sprite.scale.y
		var top_y: float = boss_sprite.position.y - h * 0.5
		if phase == Phase.FIRE:
			cx += core_cxf_fire * w   # off-center fire-art canvases (see decl)
		return Vector2(cx + side * dx * w * 0.5, top_y + yf * h)
	var cy: float = (boss_sprite.position.y if boss_sprite else SCREEN_TOP + SCREEN_H * 0.5) - SCREEN_H * 0.10
	return Vector2(cx + side * 46.0, cy)

func _draw() -> void:
	if not active and modulate.a <= 0.01:
		return
	var top := SCREEN_TOP - 16.0
	var frame := Rect2(SCREEN_CX - SCREEN_W * 0.5 - 16.0, top, SCREEN_W + 32.0, SCREEN_H + 64.0)
	var enraged: bool = hp <= max_hp / 2
	var pulse_speed: float = 9.0 if enraged else 4.0
	var pulse: float = 0.6 + 0.4 * sin(t * pulse_speed)
	var glow: float = clampf(flash, 0.0, 1.0)
	# Rage: rim bleeds red when wounded
	var draw_rim: Color = rim.lerp(Color(1.0, 0.1, 0.15), 0.55 * float(enraged))
	if stand_mode:
		# Giant on the road: ground contact at her spot + rage/hit tint.
		var sw: float = (float(boss_sprite.texture.get_width()) * boss_sprite.scale.x * 0.38) if (boss_sprite and boss_sprite.texture) else 180.0
		var fx: float = boss_sprite.position.x if boss_sprite else SCREEN_CX
		draw_set_transform(Vector2(fx, stand_ground_y), 0.0, Vector2(1.0, 0.22))
		if stand_hover:
			# Hovering: rim-colored repulsor glow on the road instead of a shadow.
			draw_circle(Vector2.ZERO, sw * 0.8, Color(rim.r, rim.g, rim.b, 0.10 + 0.10 * pulse))
			draw_circle(Vector2.ZERO, sw * 0.45, Color(rim.r, rim.g, rim.b, 0.22 + 0.12 * pulse))
			draw_circle(Vector2.ZERO, sw * 0.55, Color(0, 0, 0, 0.18))
		else:
			draw_circle(Vector2.ZERO, sw, Color(0, 0, 0, 0.32))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if boss_sprite:
			var tint := Color(1, 1, 1)
			if enraged:
				tint = tint.lerp(Color(1.0, 0.55, 0.55), 0.25 + 0.15 * pulse)
			if glow > 0.0:
				tint = tint.lerp(Color(1.0, 0.3, 0.3), 0.5 * glow)
			boss_sprite.modulate = tint
	else:
		# Jumbotron backing + neon frame + scanlines.
		draw_rect(frame, Color(0.02, 0.02, 0.05, 0.92))
		draw_rect(frame, Color(draw_rim.r, draw_rim.g, draw_rim.b, 0.85 * pulse + 0.15 * glow), false, 5.0)
		draw_rect(frame.grow(8.0), Color(draw_rim.r, draw_rim.g, draw_rim.b, 0.18 * pulse), false, 2.0)
		# Rage vignette: red inner glow when enraged
		if enraged:
			draw_rect(frame.grow(-4.0), Color(1.0, 0.05, 0.05, 0.06 * pulse), true)
		var y: float = top
		while y < top + SCREEN_H + 64.0:
			draw_line(Vector2(frame.position.x, y), Vector2(frame.position.x + frame.size.x, y),
				Color(0, 0, 0, 0.12), 1.0)
			y += 6.0
		# Hologram sweep — a brighter scanline travels down the broadcast.
		var sweep_y: float = top + fmod(t * 140.0, SCREEN_H + 64.0)
		draw_line(Vector2(frame.position.x, sweep_y), Vector2(frame.position.x + frame.size.x, sweep_y),
			Color(rim.r, rim.g, rim.b, 0.22), 2.0)
		# Occasional glitch slice — brief signal-tear on the feed.
		if fmod(t, 1.7) < 0.06:
			var gy: float = top + fmod(t * 533.0, SCREEN_H)
			draw_rect(Rect2(frame.position.x, gy, frame.size.x, 10.0), Color(rim.r, rim.g, rim.b, 0.30))
			draw_rect(Rect2(frame.position.x + 6, gy + 3, frame.size.x, 4.0), Color(0.0, 0.9, 1.0, 0.2))
		if glow > 0.0:
			draw_rect(frame, Color(1.0, 0.2, 0.2, 0.22 * glow))
	_draw_health_bar(top)

# Telegraph rails, chest-core glow, fire beams + muzzle flares live on the _fx
# overlay child so they render ABOVE the body art (the node's own _draw sits
# below child sprites — see setup()). Coordinates are identical: _fx sits at
# the node origin with no transform.
func _draw_fx() -> void:
	if not active and modulate.a <= 0.01:
		return
	# Muzzle size scales with the drawn boss (fixed 18px read as "thin air"
	# on a 10ft body — John 7/16). ~9% of drawn width, clamped.
	var _bw: float = (float(boss_sprite.texture.get_width()) * boss_sprite.scale.x) if (boss_sprite and boss_sprite.texture) else 220.0
	var muz: float = clampf(_bw * 0.09, 20.0, 64.0)

	# --- Telegraph: chest cores spin up + warning rails down the targeted lanes ---
	if phase == Phase.TELEGRAPH:
		var warn: float = 0.4 + 0.6 * abs(sin(t * 14.0))
		var chg: float = clampf(phase_t / 0.9, 0.0, 1.0)   # cores brighten as they charge
		for s in [-1.0, 1.0]:
			var core: Vector2 = _chest_origin(s)
			_fx.draw_circle(core, muz * (0.6 + 1.4 * chg), Color(rim.r, rim.g, rim.b, 0.18 + 0.30 * chg * warn))
			_fx.draw_circle(core, muz * (0.35 + 0.55 * chg), Color(1.0, 0.2, 0.5, 0.25 + 0.4 * chg * warn))
			_fx.draw_circle(core, muz * (0.2 + 0.2 * chg), Color(1.0, 0.6, 0.75, 0.9))
		# Warning rails from the CORES themselves (was center-origin — for the
		# Apex twins that's the empty gap between them).
		for li in range(target_lanes.size()):
			var tp: Vector2 = _lane_target(target_lanes[li])
			var o: Vector2 = _chest_origin(-1.0 if li == 0 else 1.0)
			_fx.draw_line(o, tp, Color(1.0, 0.2, 0.2, 0.5 * warn), 4.0)
			_fx.draw_circle(tp, 26.0, Color(1.0, 0.2, 0.2, 0.25 * warn))

	# --- Fire: chest-cannon laser beams into the targeted lanes ---
	if phase == Phase.FIRE:
		# DEBUG hook: NP_DEBUG_CORE=1 prints the computed beam-origin geometry
		# each fire frame (headless laser-origin calibration).
		if OS.has_environment("NP_DEBUG_CORE") and boss_sprite and boss_sprite.texture:
			print("CORE pos=", boss_sprite.position, " tex=", boss_sprite.texture.get_size(),
				" scale=", boss_sprite.scale, " o=", _chest_origin(-1.0),
				" lanes=", target_lanes, " gy=", stand_ground_y, " th=", stand_target_h)
		# She winds up (cores brighten), then the beam LANCES out on the fire frame
		# and holds — so the laser arrives WHEN she fires, synced to the animation,
		# not the instant FIRE starts. charge = wind-up 0..1; lance = beam 0..1.
		var charge: float = clampf(phase_t / FIRE_LANCE, 0.0, 1.0)
		var lance: float = clampf((phase_t - FIRE_LANCE) / 0.10, 0.0, 1.0)
		var mp: float = 0.85 + 0.15 * sin(t * 22.0)
		for i in range(target_lanes.size()):
			var lane: int = target_lanes[i]
			var tp: Vector2 = _lane_target(lane)
			var o: Vector2 = _chest_origin(-1.0 if i == 0 else 1.0)
			# muzzle flare — glows on the wind-up, flares hard on the lance; anchors
			# the eye to the origin even if the core fraction is a hair off the art.
			var mglow: float = 0.35 * charge + 0.65 * lance
			_fx.draw_circle(o, muz * (0.9 + 1.0 * lance) * mp, Color(rim.r, rim.g, rim.b, 0.30 * mglow))
			_fx.draw_circle(o, muz * (0.6 + 0.5 * lance) * mp, Color(rim.r, rim.g, rim.b, 0.55 * mglow))
			_fx.draw_circle(o, muz * (0.3 + 0.3 * lance), Color(1, 1, 1, 0.6 + 0.35 * mglow))
			# beam (outer glow + hot core) — width + alpha ramp in with the lance
			if lance > 0.0:
				_fx.draw_line(o, tp, Color(rim.r, rim.g, rim.b, 0.35 * lance), 30.0 * lance)
				_fx.draw_line(o, tp, Color(1.0, 0.3, 0.4, 0.8 * lance), 12.0 * lance)
				_fx.draw_line(o, tp, Color(1, 1, 1, 0.95 * lance), 4.0 * lance)
				_fx.draw_circle(tp, 30.0 * lance, Color(1.0, 0.4, 0.4, 0.6 * lance))

	# --- Salvo: small spinning missile orbs orbiting the chest cores ---
	if phase == Phase.SALVO:
		var n_orbs: int = salvo_targets.size()
		for i in range(n_orbs):
			var angle: float = t * 4.0 + TAU * float(i) / float(max(n_orbs, 1))
			for s in [-1.0, 1.0]:
				var core: Vector2 = _chest_origin(s)
				var orb: Vector2 = core + Vector2(cos(angle) * 28.0, sin(angle) * 18.0)
				# mini-gears matching the salvo projectile restyle (item 12)
				_fx.draw_circle(orb, 9.0, Color(0.14, 0.09, 0.15, 0.95))
				_fx.draw_arc(orb, 6.5, 0.0, TAU, 12, Color(1.0, 0.3, 0.55, 0.9), 2.0)
				_fx.draw_circle(orb, 2.5, Color(1, 1, 1, 1.0))

	# --- Counter-bolt: player's return fire streaking up to the boss ---
	if counter_t > 0.0:
		var prog: float = 1.0 - counter_t
		var from := Vector2(SCREEN_CX, 1480.0)
		var to := _chest_origin(0.0)
		var head: Vector2 = from.lerp(to, clampf(prog * 1.2, 0.0, 1.0))
		_fx.draw_line(from, head, Color(0.3, 1.0, 0.6, 0.5), 8.0)
		_fx.draw_circle(head, 14.0, Color(0.6, 1.0, 0.8, 0.95))

func _draw_health_bar(top: float) -> void:
	# --- Health bar: bottom of the jumbotron, or overhead when she stands ---
	var bar_w: float = SCREEN_W
	var bx: float = SCREEN_CX - bar_w * 0.5
	var by: float = 58.0 if stand_mode else top + SCREEN_H + 30.0
	draw_rect(Rect2(bx, by, bar_w, 22.0), Color(0.1, 0.05, 0.08, 1.0))
	var frac: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var hb_col := Color(1.0, 0.2, 0.3) if frac < 0.34 else (Color(1.0, 0.7, 0.1) if frac < 0.67 else Color(0.3, 1.0, 0.4))
	draw_rect(Rect2(bx, by, bar_w * frac, 22.0), hb_col)
	draw_rect(Rect2(bx, by, bar_w, 22.0), Color(rim.r, rim.g, rim.b, 0.9), false, 2.0)
	for i in range(1, max_hp):
		var px: float = bx + bar_w * float(i) / float(max_hp)
		draw_line(Vector2(px, by), Vector2(px, by + 22.0), Color(0, 0, 0, 0.6), 2.0)
