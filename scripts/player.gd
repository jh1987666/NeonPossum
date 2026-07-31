extends Node2D

enum State { IDLE, RUN, JUMP, SLIDE, BALL, JETPACK, HOVERBIKE, DEAD }

const LANE_X := [270.0, 540.0, 810.0]
const GROUND_Y := 1500.0
const JETPACK_Y    := GROUND_Y - 380.0
const HOVERBIKE_Y  := GROUND_Y - 200.0

var state: State = State.IDLE
var lane: int = 1
var target_x: float = LANE_X[1]
var jump_velocity: float = 0.0
var jump_timer: float = 0.0
var slide_timer: float = 0.0
var slide_held: bool = false
var _slide_queued: bool = false   # slide pressed mid-air → dive + slide on landing
var ball_timer: float = 0.0
var jetpack_timer: float = 0.0
# Ride visuals (2026-07-20, replaces "shit" procedural blocks — John):
# Drawn on a Sprite2D child ABOVE player_sprite — from behind, worn/ridden
# gear sits between the camera and her back, so it must overlap her, not
# hide behind her (the _draw layer renders behind children).
var tex_hoverbike: Texture2D = load("res://assets/sprites/rides/hoverbike_ride.png") if ResourceLoader.exists("res://assets/sprites/rides/hoverbike_ride.png") else null
var tex_jetpack: Texture2D = load("res://assets/sprites/rides/jetpack_ride.png") if ResourceLoader.exists("res://assets/sprites/rides/jetpack_ride.png") else null
var _ride_spr: Sprite2D = null

func _update_ride_visual() -> void:
	if _ride_spr == null:
		_ride_spr = Sprite2D.new()
		add_child(_ride_spr)   # added last = renders over player_sprite
	if state == State.JETPACK and tex_jetpack:
		_ride_spr.texture = tex_jetpack
		var s: float = 120.0 / float(tex_jetpack.get_width())
		_ride_spr.scale = Vector2(s, s)
		_ride_spr.position = Vector2(0.0, -176.0)
		_ride_spr.visible = true
	elif state == State.HOVERBIKE and tex_hoverbike:
		# Dead-on rear bike (Gemini 7/20): narrow/tall, sits over her lower
		# body — camera-behind-the-bike read, head and pigtails above it.
		_ride_spr.texture = tex_hoverbike
		var s2: float = 170.0 / float(tex_hoverbike.get_width())
		_ride_spr.scale = Vector2(s2, s2)
		_ride_spr.position = Vector2(0.0, 36.0 - float(tex_hoverbike.get_height()) * s2 * 0.5)
		_ride_spr.visible = true
	else:
		_ride_spr.visible = false
var hoverbike_timer: float = 0.0

# Character perk state (reset each run via apply_perk)
var perk_duration_mult: float = 1.0   # LUMEN: power-up duration bonus
var perk_passive_magnet: bool = false  # ZOE: always-on small magnet
var perk_passive_magnet_range: float = 280.0
# DR HOODIE (healer class): shield regenerates on a cooldown after it's consumed,
# and her revive grants a longer invulnerability window.
var perk_regen_shield: bool = false
var perk_regen_cooldown: float = 12.0
var perk_regen_timer: float = 0.0
var perk_revive_invuln: float = 2.0    # base i-frames on revive (all chars)
var invuln_timer: float = 0.0
# Hit points (John 7/16: "a single hit shouldn't immediately kill"). Shield
# still absorbs first; then hp soaks hits with brief i-frames; 0 hp = death.
var max_hp: int = 2
var hp: int = 2
signal hp_changed(hp: int, max_hp: int)
# Roof-riding: when she lands on top of a tall vehicle, her "ground" is raised to
# that vehicle's roof until it scrolls out from under her, then she drops off.
var ground_override: float = GROUND_Y
var ride_obstacle: Node = null
var shield_active: bool = false
var speed_mult: float = 1.0
var speed_timer: float = 0.0
var magnet_timer: float = 0.0
var magnet_range: float = 620.0
var jump_buffer_timer: float = 0.0
const JUMP_BUFFER: float = 0.13
var cfg_ball_jump_height: float = 300.0
var cfg_ball_jump_duration: float = 0.35
var is_alive: bool = false

var config: Dictionary
var cfg_lane_duration: float = 0.12
var cfg_jump_height: float = 480.0
var cfg_jump_duration: float = 0.5
var cfg_slide_duration: float = 1.5

var touch_start: Vector2 = Vector2.ZERO
var swipe_threshold: float = 120.0

# Run cycle
var run_dist: float = 0.0
var run_frame_idx: int = 0
const RUN_FRAME_DIST: float = 110  # Balanced out at 65.0 to handle the frames naturally
const BALL_FRAME_DIST: float = 55.0  # ball has 8 frames so advances faster per frame

@onready var player_sprite: Sprite2D = $PlayerSprite
@onready var collision: Area2D = $Hitbox
@onready var anim: AnimationPlayer = $AnimationPlayer

var tex_run: Array[Texture2D] = []
var tex_ball_frames: Array[Texture2D] = []
var tex_jump_frames: Array[Texture2D] = []
var tex_jump: Texture2D
var tex_slide: Texture2D
var tex_ball: Texture2D
var tex_death_face: Texture2D
var tex_death_butt: Texture2D

var shield_pulse: float = 0.0
var _ball_rot: float = 0.0     # roll distance accumulator
var ball_frame_idx: int = 0    # current frame in tex_ball_frames
var _ball_color: Color = Color(0.45, 0.80, 0.35)  # per-char tint for greyscale ball

# Goblin ball tint per character — greyscale sprite × this color = their ball
const BALL_COLORS: Dictionary = {
	"zee":       Color(0.30, 0.95, 0.22),   # goblin green tint over greyscale ball
	"zoe":       Color(0.30, 0.75, 0.55),   # teal green
	"lumen":     Color(0.90, 0.80, 0.20),   # gold
	"nova":      Color(0.55, 0.35, 0.85),   # purple
	"rix":       Color(0.85, 0.35, 0.35),   # red
	"kane":      Color(0.30, 0.55, 0.90),   # blue
	"echo":      Color(0.85, 0.55, 0.20),   # orange
	"vibe":      Color(0.75, 0.30, 0.75),   # magenta
	"pixel":     Color(0.20, 0.85, 0.85),   # cyan
	"jinx":      Color(0.90, 0.90, 0.30),   # yellow
	"sable":     Color(0.50, 0.50, 0.60),   # silver-grey
	"cira":      Color(0.85, 0.45, 0.65),   # pink
	"drhoodie":  Color(0.35, 0.70, 0.45),   # med green
	"siren":     Color(0.80, 0.82, 0.88),   # silver metal (chrome cat)
	"gemma":     Color(0.86, 0.88, 0.94),   # chrome silver (gynoid, not goblin green)
}
# Per-char stride stretch (multiplies RUN_FRAME_DIST). The 8-frame video
# sets cover ONE full stride; at 1.0 that's 880 world-px per stride, which
# reads as skating at game speed ("legs too slow for the pace", John 7/16
# playtest #2 — overrides the earlier "too fast" read). 0.5 = 440px/stride
# ≈ 1.6 strides/s at start speed, scaling up with the speed ramp.
const RUN_STRIDE_MULT: Dictionary = {
	"siren": 0.5, "zoe": 0.5, "lumen": 0.5,
	"vibe": 0.5, "jinx": 0.5, "drhoodie": 0.5,
	"sable": 0.5, "pixel": 0.5, "cira": 0.5,
}
var _stride_mult: float = 1.0
var puffs: Array = []   # {t, s} expanding dust rings at the feet
var anim_t: float = 0.0  # continuous time for visual animations
var _in_dumpster: bool = false
var _dumpster_t: float = 0.0

signal died
signal shield_changed(active: bool)

func _ready() -> void:
	position = Vector2(LANE_X[1], GROUND_Y)
	z_index = 50
	_load_textures()
	hide()

const GG_BASE := "res://assets/sprites/Good Guys/"
const CHAR_SPRITE_FOLDERS: Dictionary = {
	"zee":   GG_BASE + "Zee/",
	"zoe":   GG_BASE + "Zoe/",
	"lumen": GG_BASE + "Lumen/",
	"nova":  GG_BASE + "Nova/",
	"rix":   GG_BASE + "Rix/",
	"kane":  GG_BASE + "Kane/",
	"echo":  GG_BASE + "Echo/",
	"vibe":  GG_BASE + "Vibe/",
	"pixel": GG_BASE + "Pixel/",
	"jinx":  GG_BASE + "Jinx/",
	"sable": GG_BASE + "Sable/",
	"cira":  GG_BASE + "Cira/",
	"drhoodie": GG_BASE + "Dr Hoodie (The Better Half)/",
	"siren": GG_BASE + "Alley-Cat Siren/",
	"gemma": GG_BASE + "Gemma/",
	"arcade": GG_BASE + "Arcade Token Kid/",
}

# Per-char BALL-form restyle. "plow": no pillbug curl — the character leans
# in and RUNS through things (John 2026-07-27: a tank-tread arcade cabinet
# can't ball up). Mechanics identical (invincible, ball hitbox/timer/jump);
# only the visual changes: run frames keep cycling, hunkered to ball height.
const ROLL_STYLE: Dictionary = { "arcade": "plow" }
var _roll_plow: bool = false
# How far into the lean sheet the plow HOLDS (1-based; 0 = all the way).
# John's sheet runs "standing to PARALLEL", but the last cells go so flat that
# the camera sees the cabinet's TOP face instead of its back panel — it reads
# as fallen-over, not charging (John 7/30: "it's leaning back"). Holding at 8
# keeps a hard forward pitch WITH the rear panel + cables still legible, which
# is the back-view identity the whole rear-view re-shoot existed to protect.
# Nudge this 6-10 to taste; it is the one knob for the plow lean.
const PLOW_HOLD_FRAME: int = 8
const FALLBACK_SPRITES := "res://assets/sprites/final/"

func _load_textures(char_id: String = "") -> void:
	_ball_color = BALL_COLORS.get(char_id, Color(0.45, 0.80, 0.35))
	_roll_plow = ROLL_STYLE.get(char_id, "") == "plow"
	_stride_mult = RUN_STRIDE_MULT.get(char_id, 1.0)
	var base: String = CHAR_SPRITE_FOLDERS.get(char_id, FALLBACK_SPRITES)
	tex_run.clear()

	# Two run-frame naming schemes coexist:
	#  - John's Zee video export: run001..run027, hand-picked list below
	#  - sheet-sliced characters + the possum fallback: run_01..run_0N
	var custom_frames = [2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 27]

	for i in custom_frames:
		var p := base + "run%03d.png" % i
		if ResourceLoader.exists(p):
			tex_run.append(load(p) as Texture2D)
	if tex_run.is_empty():
		for i in range(1, 9):
			var p := base + "run_%02d.png" % i
			if not ResourceLoader.exists(p):
				break
			tex_run.append(load(p) as Texture2D)
	if tex_run.is_empty() and base != FALLBACK_SPRITES:
		# Fall back to the shared possum frames if the char has no run art
		base = FALLBACK_SPRITES
		for i in range(1, 9):
			var p := base + "run_%02d.png" % i
			if not ResourceLoader.exists(p):
				break
			tex_run.append(load(p) as Texture2D)
					
	# Jump fallback order: own jump.png > own mid-stride run frame > shared
	# jump.png. The shared final/jump.png is a bad Zee photo — "should not be
	# used for anything" (John 2026-07-27) — so a char with real run frames
	# jumps as herself (flight-phase stride pose), never as photo-Zee.
	if ResourceLoader.exists(base + "jump.png"):
		tex_jump = load(base + "jump.png")
	elif tex_run.size() > 0:
		tex_jump = tex_run[tex_run.size() >> 1]
	else:
		tex_jump = load(FALLBACK_SPRITES + "jump.png")
	tex_jump_frames.clear()
	for i in range(1, 5):  # supports up to 4 frames (jump_01.png rising .. jump_04.png landing)
		var jf := (base + "jump_0%d.png" % i) as String
		if ResourceLoader.exists(jf):
			tex_jump_frames.append(load(jf) as Texture2D)
	tex_slide      = load(base + "slide.png")      if ResourceLoader.exists(base + "slide.png")      else load(FALLBACK_SPRITES + "slide.png")
	tex_ball       = load(base + "ball.png")       if ResourceLoader.exists(base + "ball.png")       else load(FALLBACK_SPRITES + "ball.png")
	tex_ball_frames.clear()
	for i in range(1, 13):  # supports up to 12 frames (Token Kid lean sheet = 10)
		var bf := (base + "ball_%02d.png" % i) as String
		if ResourceLoader.exists(bf):
			tex_ball_frames.append(load(bf) as Texture2D)
	if tex_ball_frames.is_empty():
		# Shared pillbug roll (greyscale, tinted by _ball_color) — every char
		# rolls like Zee unless they bring their own ball frames (John 7/16).
		for i in range(1, 9):
			var sf := (FALLBACK_SPRITES + "ball_%02d.png" % i) as String
			if not ResourceLoader.exists(sf):
				break
			tex_ball_frames.append(load(sf) as Texture2D)
	tex_death_face = load(base + "death_face.png") if ResourceLoader.exists(base + "death_face.png") else load(FALLBACK_SPRITES + "death_face.png")
	tex_death_butt = load(base + "death_butt.png") if ResourceLoader.exists(base + "death_butt.png") else load(FALLBACK_SPRITES + "death_butt.png")
	
	if tex_run.size() > 0:
		player_sprite.texture = tex_run[0]

func start() -> void:
	if config and config.has("player"):
		cfg_jump_height = config.player.jump_height
		cfg_jump_duration = config.player.jump_duration
		cfg_ball_jump_height = config.player.get("ball_jump_height", 300.0)
		cfg_ball_jump_duration = config.player.get("ball_jump_duration", 0.35)
		cfg_slide_duration = config.player.slide_duration
		cfg_lane_duration = config.lanes.switch_duration
	show()
	is_alive = true
	lane = 1
	position = Vector2(LANE_X[1], GROUND_Y)
	target_x = LANE_X[1]
	state = State.RUN
	shield_active = false
	speed_mult = 1.0
	_lean = 0.0
	_ball_rot = 0.0
	ball_frame_idx = 0
	player_sprite.rotation = 0.0
	player_sprite.position.y = 0.0
	player_sprite.visible = true
	ground_override = GROUND_Y
	ride_obstacle = null
	_slide_queued = false
	_in_dumpster = false
	_dumpster_t = 0.0
	perk_regen_shield = false
	perk_regen_timer = 0.0
	perk_revive_invuln = 2.0
	invuln_timer = 0.0
	max_hp = int(config.player.get("max_hp", 2)) if (config and config.has("player")) else 2
	hp = max_hp
	emit_signal("hp_changed", hp, max_hp)

func apply_perk(char_id: String) -> void:
	_load_textures(char_id)
	match char_id:
		"zoe":
			perk_passive_magnet = true
		"lumen":
			perk_duration_mult = 1.25
		"nova", "kane", "siren":
			shield_active = true
			emit_signal("shield_changed", true)
		"drhoodie":
			shield_active = true
			perk_regen_shield = true
			perk_revive_invuln = 3.5
			emit_signal("shield_changed", true)
		"vibe":
			cfg_lane_duration = maxf(0.06, cfg_lane_duration * 0.7)
		"pixel":
			cfg_jump_height *= 1.25

func _process(delta: float) -> void:
	anim_t += delta
	if _in_dumpster and state == State.DEAD:
		_dumpster_t = minf(_dumpster_t + delta * 2.5, 1.0)
		queue_redraw()
	if not is_alive:
		return
	_handle_lane_slide(delta)
	_handle_jump(delta)
	_handle_slide_timer(delta)
	_handle_ball_timer(delta)
	_handle_jetpack_timer(delta)
	_handle_hoverbike_timer(delta)
	_update_ride_visual()
	_handle_speed_timer(delta)
	_handle_healer_timers(delta)
	var spd: float = get_parent().get_speed() if has_node("..") else 600.0
	_advance_run_anim(spd * delta)
	_update_hitbox()
	_apply_run_feel(delta)
	_age_puffs(delta)
	shield_pulse += delta
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_alive:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:  _move_left()
			KEY_RIGHT, KEY_D: _move_right()
			KEY_UP, KEY_W, KEY_SPACE: _jump()
			KEY_DOWN, KEY_S:  _slide()

	if event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
		else:
			_evaluate_swipe(event.position - touch_start)

	# Real mouse only: on touch devices Godot ALSO emits an emulated mouse
	# event (device == DEVICE_ID_EMULATION) for every touch — without this
	# guard one finger swipe evaluated TWICE and jumped two lanes (John's
	# phone test, 2026-07-03).
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			touch_start = event.position
		else:
			_evaluate_swipe(event.position - touch_start)

func _evaluate_swipe(delta: Vector2) -> void:
	if delta.length() < swipe_threshold:
		return
	if abs(delta.x) > abs(delta.y):
		if delta.x < 0:
			_move_left()
		else:
			_move_right()
	else:
		if delta.y < 0:
			_jump()
		else:
			_slide()

func _move_left() -> void:
	if lane > 0:
		lane -= 1
		target_x = LANE_X[lane]

func _move_right() -> void:
	if lane < 2:
		lane += 1
		target_x = LANE_X[lane]

func _jump() -> void:
	if state == State.JUMP:
		jump_buffer_timer = JUMP_BUFFER
		return
	if state == State.JETPACK or state == State.HOVERBIKE or state == State.DEAD:
		return
	if state == State.SLIDE:
		slide_timer = 0.0
		slide_held = false
	if state == State.BALL:
		if position.y >= ground_override:
			jump_velocity = -(2.0 * cfg_ball_jump_height) / cfg_ball_jump_duration
			Sfx.play("jump")
		return
	state = State.JUMP
	jump_velocity = -(2.0 * cfg_jump_height) / cfg_jump_duration
	_spawn_puff(0.7)
	Sfx.play("jump")

func _slide() -> void:
	if state == State.JETPACK or state == State.HOVERBIKE or state == State.BALL:
		return
	if state == State.JUMP:
		if jump_velocity < 0.0:
			jump_velocity = 0.0
		jump_velocity += 950.0
		_slide_queued = true
		return
	state = State.SLIDE
	_ball_rot = 0.0            # plow chars re-lean from standing each slide
	ball_frame_idx = 0
	slide_held = false
	slide_timer = cfg_slide_duration
	Sfx.play("slide")

func _handle_lane_slide(delta: float) -> void:
	var speed := LANE_X[1] / cfg_lane_duration
	position.x = move_toward(position.x, target_x, speed * delta)

func _handle_jump(delta: float) -> void:
	if state != State.JUMP and state != State.BALL:
		return
	var gravity: float
	if state == State.BALL:
		gravity = (2.0 * cfg_ball_jump_height) / (cfg_ball_jump_duration * cfg_ball_jump_duration)
	else:
		gravity = (2.0 * cfg_jump_height) / (cfg_jump_duration * cfg_jump_duration)
	jump_velocity += gravity * delta
	position.y += jump_velocity * delta
	if position.y >= ground_override:
		position.y = ground_override
		jump_velocity = 0.0
		if state == State.JUMP:
			if jump_buffer_timer > 0.0:
				jump_buffer_timer = 0.0
				jump_velocity = -(2.0 * cfg_jump_height) / cfg_jump_duration
				Sfx.play("jump")
			else:
				state = State.RUN
				_spawn_puff(1.0)
				if _slide_queued:
					_slide_queued = false
					_slide()

func _handle_slide_timer(delta: float) -> void:
	if state != State.SLIDE:
		return
	slide_timer -= delta
	if slide_timer <= 0:
		state = State.RUN

func _handle_ball_timer(delta: float) -> void:
	if state != State.BALL:
		return
	ball_timer -= delta
	if ball_timer <= 0:
		state = State.RUN if position.y >= ground_override else State.JUMP

func _handle_jetpack_timer(delta: float) -> void:
	if state != State.JETPACK:
		return
	jetpack_timer -= delta
	var target_y: float = JETPACK_Y if jetpack_timer > 0.4 else GROUND_Y
	position.y = move_toward(position.y, target_y, 1100.0 * delta)
	if jetpack_timer <= 0.0 and position.y >= GROUND_Y - 2.0:
		state = State.RUN
		position.y = GROUND_Y

func _handle_hoverbike_timer(delta: float) -> void:
	if state != State.HOVERBIKE:
		return
	hoverbike_timer -= delta
	var target_y: float = HOVERBIKE_Y if hoverbike_timer > 0.5 else GROUND_Y
	position.y = move_toward(position.y, target_y, 900.0 * delta)
	if hoverbike_timer <= 0.0 and position.y >= GROUND_Y - 2.0:
		state = State.RUN
		position.y = GROUND_Y

func _handle_speed_timer(delta: float) -> void:
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
	if magnet_timer > 0.0:
		magnet_timer -= delta
	if speed_mult == 1.0:
		return
	speed_timer -= delta
	if speed_timer <= 0:
		speed_mult = 1.0

func _update_hitbox() -> void:
	_update_sprite()

const VIS_H_STAND: float = 280.0
const VIS_H_SLIDE: float = 150.0
const VIS_H_BALL: float  = 200.0

func _update_sprite() -> void:
	var tex: Texture2D
	var target_h: float = VIS_H_STAND
	match state:
		State.RUN, State.IDLE:
			if tex_run.size() > 0:
				tex = tex_run[run_frame_idx % tex_run.size()]
			target_h = VIS_H_STAND
		State.JUMP:
			if tex_jump_frames.size() > 0:
				var half: int = maxi(1, tex_jump_frames.size() / 2)
				if jump_velocity < 0.0:
					tex = tex_jump_frames[0]
				else:
					tex = tex_jump_frames[mini(half, tex_jump_frames.size() - 1)]
			else:
				tex = tex_jump
			target_h = VIS_H_STAND
		State.SLIDE, State.BALL:
			if _roll_plow and tex_ball_frames.size() > 0:
				# plow lean-in: John's rear-view lean sheet as ball_01..NN —
				# progresses standing→parallel and HOLDS (clamped, no cycle).
				# Full-body art on a shared canvas: render at STANDING scale —
				# the lean itself lowers him. Forcing VIS_H_BALL shrank the
				# whole kid instead of leaning him (John 7/30).
				tex = tex_ball_frames[clampi(ball_frame_idx, 0, tex_ball_frames.size() - 1)]
				target_h = VIS_H_STAND
			elif _roll_plow and tex_run.size() > 0:
				# no lean art: fall back to run frames hunkered to ball height
				tex = tex_run[run_frame_idx % tex_run.size()]
				target_h = VIS_H_BALL
			elif tex_ball_frames.size() > 0:
				tex = tex_ball_frames[ball_frame_idx % tex_ball_frames.size()]
				target_h = VIS_H_BALL
			else:
				tex = tex_ball
				target_h = VIS_H_BALL
		State.JETPACK, State.HOVERBIKE:
			if tex_run.size() > 0:
				tex = tex_run[run_frame_idx % tex_run.size()]
			target_h = VIS_H_STAND
		State.DEAD:
			tex = player_sprite.texture
			target_h = VIS_H_STAND
	if tex:
		player_sprite.texture = tex
		_anchor_feet(tex, target_h)

func _anchor_feet(tex: Texture2D, target_h: float) -> void:
	var tex_h: float = float(tex.get_height())
	if tex_h <= 0.0:
		return
	
	# Scale by the texture's own canvas height. Every character's frame set
	# uses ONE canvas size (Zee 750, Vibe 768, possum 1240), so this is
	# jitter-free within a set AND sizes every character correctly — a fixed
	# baseline (e.g. Zee's 750) made the 1240-tall possum render giant.
	var s: float = target_h / tex_h
	player_sprite.scale  = Vector2(s, s)
	player_sprite.offset = Vector2(0.0, -tex_h * 0.5)

func _draw() -> void:
	draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(95.0, 24.0))
	draw_circle(Vector2.ZERO, 1.0, Color(0.0, 0.0, 0.0, 0.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if perk_passive_magnet and state != State.DEAD:
		var mpulse: float = 0.35 + 0.15 * sin(anim_t * 3.0)
		draw_arc(Vector2(0.0, -80.0), perk_passive_magnet_range * 0.38, 0.0, TAU,
				 40, Color(0.7, 0.4, 1.0, mpulse), 2.5, true)

	for p in puffs:
		var rad: float = lerpf(12.0, 78.0 * p.s, p.t)
		var a: float = (1.0 - p.t) * 0.45 * p.s
		draw_set_transform(Vector2(0.0, -6.0), 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color(0.7, 0.85, 1.0, a), 3.0, true)
		draw_arc(Vector2.ZERO, rad * 0.6, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, a * 0.7), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if state == State.HOVERBIKE:
		# Real bike art (John's Gemini sheet, 7/20) drawn under Zee — this
		# _draw renders BEHIND the player_sprite child, so she overlaps it.
		var flicker: float = 0.7 + 0.3 * sin(shield_pulse * 22.0)
		# Bike itself is on _ride_spr (over her); only the anti-grav pad glow
		# on the road lives back here.
		for tx in [-52.0, 26.0]:
			draw_set_transform(Vector2(tx, 40.0), 0.0, Vector2(1.0, 0.32))
			draw_circle(Vector2.ZERO, 30.0 * flicker, Color(0.10, 1.0, 0.9, 0.30))
			draw_circle(Vector2.ZERO, 16.0 * flicker, Color(0.6, 1.0, 0.95, 0.35))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not tex_hoverbike:
			draw_rect(Rect2(-52.0, -8.0, 104.0, 22.0), Color(0.12, 0.12, 0.14, 0.95))
			draw_rect(Rect2(-52.0, -8.0, 104.0, 22.0), Color(1.0, 0.42, 0.0, 0.8), false, 2.5)

	if state == State.JETPACK:
		var flicker: float = 0.6 + 0.4 * sin(shield_pulse * 18.0)
		# Pack art is on _ride_spr (over her back); flames start at its
		# nozzles (~pack bottom) and shoot down past her legs, drawn back
		# here so they trail BEHIND her.
		var noz_y: float = -132.0 if tex_jetpack else 0.0
		for side: float in [-1.0, 1.0]:
			var jx: float = side * 26.0
			var jlen: float = 110.0 + 60.0 * flicker
			draw_line(Vector2(jx - 3.0, noz_y), Vector2(jx + randf_range(-4.0, 4.0), noz_y + jlen),
				Color(0.0, 0.6, 1.0, 0.55 * flicker), 14.0)
			draw_line(Vector2(jx, noz_y), Vector2(jx, noz_y + jlen * 0.55),
				Color(1.0, 1.0, 1.0, 0.85), 4.0)
		draw_arc(Vector2(0.0, -160.0), 52.0, 0.0, TAU, 24,
			Color(0.0, 0.85, 1.0, 0.30 + 0.25 * flicker), 5.0, true)

	if magnet_timer > 0.0:
		var mp: float = 0.5 + 0.5 * sin(shield_pulse * 5.0)
		var seg := 16
		for i in range(seg):
			if i % 2 == 1:
				continue
			var a0: float = shield_pulse * 2.0 + TAU * float(i) / float(seg)
			var a1: float = a0 + TAU / float(seg)
			draw_arc(Vector2(0.0, -10.0), 120.0, a0, a1, 4,
				Color(1.0, 0.93, 0.27, 0.5 + 0.4 * mp), 6.0, true)

	if _in_dumpster:
		_draw_dumpster_legs()

	if not shield_active:
		return
	var pulse: float = 0.5 + 0.5 * sin(shield_pulse * 7.0)
	var center := Vector2(0.0, -130.0)
	draw_set_transform(center, 0.0, Vector2(0.62, 1.0))
	draw_circle(Vector2.ZERO, 165.0, Color(0.2, 0.9, 1.0, 0.10 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, 165.0, 0.0, TAU, 56, Color(0.4, 1.0, 1.0, 0.55 + 0.45 * pulse), 5.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _spawn_puff(strength: float) -> void:
	puffs.append({"t": 0.0, "s": strength})

func _age_puffs(delta: float) -> void:
	if puffs.is_empty():
		return
	for p in puffs:
		p.t += delta * 2.6
	puffs = puffs.filter(func(p): return p.t < 1.0)

const RUN_BOB_AMP: float = 20.0
var _lean: float = 0.0
func _apply_run_feel(delta: float) -> void:
	var bob_y: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0
	match state:
		State.BALL, State.SLIDE:
			if _roll_plow:
				# Lean-in plow: no tint, keep lane lean + a light run bob —
				# he's still "running", just hunkered (height does the lean read).
				var dxp: float = target_x - position.x
				var tlp: float = clampf(dxp * 0.0011, -0.18, 0.18)
				_lean = lerpf(_lean, tlp, clampf(delta * 14.0, 0.0, 1.0))
				var php: float = run_dist / RUN_FRAME_DIST * PI
				player_sprite.modulate = Color.WHITE
				player_sprite.rotation = _lean
				player_sprite.position.y = -absf(sin(php)) * RUN_BOB_AMP * 0.5
				player_sprite.scale.x = absf(player_sprite.scale.x)
				player_sprite.scale.y = absf(player_sprite.scale.y)
				return
			player_sprite.modulate = _ball_color
			player_sprite.rotation = 0.0
			player_sprite.position.y = 0.0
			player_sprite.scale.x = absf(player_sprite.scale.x)
			player_sprite.scale.y = absf(player_sprite.scale.y)
			return
		State.RUN:
			var dx: float = target_x - position.x
			var target_lean: float = clampf(dx * 0.0011, -0.18, 0.18)
			_lean = lerpf(_lean, target_lean, clampf(delta * 14.0, 0.0, 1.0))
			var phase: float = run_dist / RUN_FRAME_DIST * PI
			bob_y = -absf(sin(phase)) * RUN_BOB_AMP
		State.JUMP:
			var dx: float = target_x - position.x
			var target_lean: float = clampf(dx * 0.0011, -0.18, 0.18)
			_lean = lerpf(_lean, target_lean, clampf(delta * 14.0, 0.0, 1.0))
			var vy: float = jump_velocity
			sy = clampf(1.0 + vy * 0.00018, 0.86, 1.12)
			sx = 2.0 - sy
		_:
			var dx: float = target_x - position.x
			var target_lean: float = clampf(dx * 0.0011, -0.18, 0.18)
			_lean = lerpf(_lean, target_lean, clampf(delta * 14.0, 0.0, 1.0))
	player_sprite.modulate = Color.WHITE
	player_sprite.rotation = _lean
	player_sprite.position.y = bob_y
	player_sprite.scale.x = absf(player_sprite.scale.x) * sx
	player_sprite.scale.y = absf(player_sprite.scale.y) * sy

func _advance_run_anim(dist_step: float) -> void:
	if state == State.BALL or state == State.SLIDE:
		if not _roll_plow:
			if tex_ball_frames.size() > 0:
				_ball_rot += dist_step
				ball_frame_idx = int(_ball_rot / BALL_FRAME_DIST) % tex_ball_frames.size()
			return
		# plow style: lean-in PROGRESSES then holds parallel (clamp, no
		# modulo); the run cycle also keeps advancing for the no-lean-art
		# fallback visual.
		if tex_ball_frames.size() > 0:
			_ball_rot += dist_step
			var last: int = tex_ball_frames.size() - 1
			if PLOW_HOLD_FRAME > 0:
				last = mini(PLOW_HOLD_FRAME - 1, last)
			ball_frame_idx = mini(int(_ball_rot / BALL_FRAME_DIST), last)
	elif state != State.RUN:
		return
	if tex_run.is_empty():
		return
	run_dist += dist_step
	var new_frame := int(run_dist / (RUN_FRAME_DIST * _stride_mult)) % tex_run.size()
	if new_frame != run_frame_idx:
		run_frame_idx = new_frame

func _up_mult(id: String) -> float:
	var sd: Node = get_node_or_null("/root/SaveData")
	return sd.upgrade_mult(id) if sd else 1.0

# True while the named powerup is running. Used by the smash meter (don't
# grant what's already active).
func is_powerup_active(id: String) -> bool:
	match id:
		"ball":      return state == State.BALL
		"jetpack":   return state == State.JETPACK
		"hoverbike": return state == State.HOVERBIKE
		"speed":     return speed_timer > 0.0
		"magnet":    return is_magnet_active()
		"shield":    return shield_active
		_:           return false

# Any state that lets the runner PLOW THROUGH a smash-only target (the cart).
# John 7/17: "should be punch only if you're in a ball, or other powerups."
func can_smash() -> bool:
	return state == State.BALL or state == State.JETPACK \
		or state == State.HOVERBIKE or speed_timer > 0.0

func activate_powerup(gate_type: String, gate_cfg: Dictionary) -> void:
	for g in gate_cfg.types:
		if g.id == gate_type:
			var mult: float = _up_mult(gate_type) * perk_duration_mult
			match gate_type:
				"ball":
					state = State.BALL
					_ball_rot = 0.0        # plow chars re-lean from standing
					ball_frame_idx = 0
					ball_timer = g.duration * mult
					if position.y >= GROUND_Y:
						jump_velocity = -(2.0 * cfg_ball_jump_height) / cfg_ball_jump_duration
				"speed":
					speed_mult = g.multiplier
					speed_timer = g.duration * mult
				"shield":
					shield_active = true
					shield_pulse = 0.0
					emit_signal("shield_changed", true)
				"magnet":
					magnet_timer = g.duration * mult
					magnet_range = float(g.get("range", 720)) * mult
				"jetpack":
					state = State.JETPACK
					jetpack_timer = g.duration * mult
				"hoverbike":
					state = State.HOVERBIKE
					hoverbike_timer = g.duration * mult
					position.y = minf(position.y, HOVERBIKE_Y + 10.0)
			return

func is_magnet_active() -> bool:
	return magnet_timer > 0.0 or perk_passive_magnet \
		or state == State.JETPACK or state == State.HOVERBIKE

func effective_magnet_range() -> float:
	# Flying states hoover the whole road (PRD §7: jetpack auto-collects
	# everything that would be in the lanes).
	if state == State.JETPACK or state == State.HOVERBIKE:
		return 1400.0
	if magnet_timer > 0.0:
		return magnet_range
	return perk_passive_magnet_range

func mount_roof(roof_y: float, obs: Node) -> void:
	if state == State.DEAD or state == State.JETPACK:
		return
	ground_override = roof_y
	ride_obstacle = obs
	if position.y > roof_y:
		position.y = roof_y
	jump_velocity = 0.0
	if state == State.JUMP or state == State.BALL:
		state = State.RUN
	Sfx.play("jump")
	var main: Node = get_parent()
	if main and main.has_method("spawn_roof_gems"):
		main.spawn_roof_gems(roof_y, obs)

func dismount(obs: Node) -> void:
	if ride_obstacle != obs:
		return
	ride_obstacle = null
	ground_override = GROUND_Y
	if position.y < GROUND_Y and state == State.RUN:
		state = State.JUMP

func is_riding() -> bool:
	return ride_obstacle != null

func _handle_healer_timers(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
	if perk_regen_shield and not shield_active and perk_regen_timer > 0.0:
		perk_regen_timer -= delta
		if perk_regen_timer <= 0.0:
			shield_active = true
			emit_signal("shield_changed", true)
			queue_redraw()

# HEART REGEN (backlog #1, John 2026-07-18): main calls this after a clean
# no-hit stretch. Own signal (not hp_changed) so main's damage branch —
# shake/hitstop/UNTOUCHABLE counter — can't misfire on a heal.
signal heart_regained(hp: int, max_hp: int)

func regain_heart() -> void:
	if not is_alive or hp <= 0 or hp >= max_hp:
		return
	hp += 1
	emit_signal("heart_regained", hp, max_hp)
	queue_redraw()

func take_hit(cause: String = "", dmg: int = 1) -> void:
	# dmg lets bosses hit harder than street obstacles (greater/lesser
	# damage, John 7/16): standard hazards 1, a boss direct strike can pass 2.
	if invuln_timer > 0.0:
		return
	if shield_active:
		shield_active = false
		emit_signal("shield_changed", false)
		if perk_regen_shield:
			perk_regen_timer = perk_regen_cooldown
		queue_redraw()
		return
	if state == State.BALL:
		return
	hp -= maxi(1, dmg)
	emit_signal("hp_changed", hp, max_hp)
	if hp > 0:
		invuln_timer = 1.3
		queue_redraw()
		return
	_die(cause)

func _die(cause: String = "") -> void:
	is_alive = false
	state = State.DEAD
	ground_override = GROUND_Y
	ride_obstacle = null
	_in_dumpster = cause == "dumpster"
	_dumpster_t = 0.0
	if _in_dumpster:
		player_sprite.visible = false
	else:
		var use_butt: bool
		match cause:
			"wipeout": use_butt = true
			"fall":    use_butt = true
			"frontal": use_butt = false
			_:         use_butt = randi() % 2 == 0
		var dtex: Texture2D = tex_death_butt if use_butt else tex_death_face
		if dtex:
			player_sprite.texture = dtex
			_anchor_feet(dtex, VIS_H_STAND)
	player_sprite.rotation = 0.0
	player_sprite.position.y = 0.0
	_lean = 0.0
	emit_signal("died")

func spring_launch() -> void:
	if state == State.DEAD or state == State.JETPACK:
		return
	if state == State.SLIDE:
		slide_timer = 0.0
		slide_held = false
	if state == State.JUMP:
		jump_velocity = minf(jump_velocity, -(2.0 * cfg_jump_height * 1.4) / cfg_jump_duration)
		return
	state = State.JUMP
	jump_velocity = -(2.0 * cfg_jump_height * 1.4) / cfg_jump_duration
	_spawn_puff(1.3)
	Sfx.play("jump")

func is_ball_active() -> bool:
	return state == State.BALL

func revive() -> void:
	is_alive = true
	hp = max_hp
	emit_signal("hp_changed", hp, max_hp)
	lane = 1
	position = Vector2(LANE_X[1], GROUND_Y)
	target_x = LANE_X[1]
	state = State.RUN
	jump_velocity = 0.0
	magnet_timer = 0.0
	speed_mult = 1.0
	shield_active = true
	shield_pulse = 0.0
	ground_override = GROUND_Y
	ride_obstacle = null
	_in_dumpster = false
	_dumpster_t = 0.0
	hoverbike_timer = 0.0
	perk_duration_mult = 1.0
	perk_passive_magnet = false
	invuln_timer = perk_revive_invuln
	perk_regen_timer = 0.0
	player_sprite.visible = true
	emit_signal("shield_changed", true)
	show()
	queue_redraw()

func _draw_dumpster_legs() -> void:
	var sink: float = minf(_dumpster_t * 3.0, 1.0)
	var leg_h: float = 130.0 * sink
	var wobble: float = maxf(0.0, _dumpster_t - 0.25)
	var sway: float = sin(wobble * 13.0) * 20.0 * maxf(0.0, 1.0 - wobble * 1.2)
	var lw: float = 18.0
	var gap: float = 10.0
	for si in range(2):
		var side: float = -1.0 if si == 0 else 1.0
		var cx: float = side * (lw * 0.5 + gap * 0.5) + sway
		draw_rect(Rect2(cx - lw * 0.5, -leg_h, lw, leg_h), Color(0.15, 0.15, 0.65, 0.95))
		draw_rect(Rect2(cx - lw * 0.5, -leg_h, lw, leg_h), Color(0.3, 0.3, 1.0, 0.7), false, 2.0)
		if leg_h > 40.0:
			draw_circle(Vector2(cx + side * 4.0, -leg_h), 11.0, Color(0.05, 0.05, 0.05, 1.0))
	if sink < 0.9:
		var a: float = (1.0 - sink) * 0.85
		var r: float = (1.0 - sink) * 28.0
		draw_circle(Vector2(52.0, -leg_h - 18.0), r * 0.5, Color(1.0, 0.9, 0.1, a))
		draw_circle(Vector2(-52.0, -leg_h - 22.0), r * 0.4, Color(1.0, 0.3, 0.2, a))
		draw_circle(Vector2(10.0, -leg_h - 35.0), r * 0.35, Color(1.0, 1.0, 1.0, a * 0.6))

func get_hitbox_rect() -> Rect2:
	var w: float
	var h: float
	match state:
		State.SLIDE:
			w = 130.0
			h = 120.0
		State.BALL:
			w = 90.0
			h = 115.0
		_:
			w = 90.0
			h = 215.0
	return Rect2(position.x - w * 0.5, position.y - h, w, h)