extends Node2D

const Perspective = preload("res://scripts/perspective.gd")

signal hit_player(cause: String)
signal punched(score: int)
signal cleared(kind: String)   # safely jumped/slid past — drives the leap combo
signal near_miss()             # squeaked past a hazard in the next lane — "close call"

const LANE_X := [270.0, 540.0, 810.0]
const DESPAWN_Y := 2100.0

# Zone accent colors — matches perspective_floor ZONE_PALETTES grid color (index 3).
const ZONE_ACCENTS := [
	Color(0.0,  0.92, 1.0,  1),  # 1 Neon City  — cyan
	Color(1.0,  0.75, 0.0,  1),  # 2 Transit     — gold
	Color(0.2,  1.0,  0.1,  1),  # 3 Sewer       — acid green
	Color(0.3,  0.7,  1.0,  1),  # 4 Corporate   — ice blue
	Color(0.8,  0.5,  1.0,  1),  # 5 Rooftop     — purple
]

func _zone_accent() -> Color:
	return ZONE_ACCENTS[clampi(zone - 1, 0, ZONE_ACCENTS.size() - 1)]

var speed: float = 600.0
var obstacle_type: Dictionary
var lanes: Array = [0]          # one or more lane indices this obstacle covers
var style: String = "barrier"   # barrier | beam | slick | npc
var action: String = "jump"     # jump | slide | punch
var checked_hit: bool = false
var near_checked: bool = false
var t_anim: float = 0.0          # local clock for neon animation
var knocked: float = 0.0        # >0 = NPC has been punched (flying away)
var salvo_projectile: bool = false  # true = boss salvo missile; draws as orb not goblin
var self_speed: float = 0.0     # extra closing speed for oncoming vehicles (0 = parked)

# --- Lateral movement (PRD §6 "Moving/Swerving Obstacles") -------------------
# "cross":  spawns on one sidewalk and walks across all 3 lanes (cart pusher).
# "swerve": telegraphed single-lane hop, timed by seconds-to-arrival so it is
#           readable at any world speed (swerving moto).
# Collision/near-miss need no changes — they read position.x every frame.
var lateral_mode: String = ""
var lateral_speed: float = 180.0
var lateral_dir: int = 0             # -1 = toward smaller x; cart art faces LEFT natively
const CROSS_MARGIN := 260.0          # how far beyond the edge lanes a crosser starts/stops
const PLAYER_PLANE_Y := 1480.0
const SWERVE_TELEGRAPH := 0.6        # blink time before the hop
const SWERVE_HOP := 0.35             # hop duration
const SWERVE_LEAD := 1.6             # start telegraph this many sec before arrival
var _swerve_state: int = 0           # 0 idle / 1 telegraph / 2 hopping / 3 done
var _swerve_t: float = 0.0
var _swerve_from_x: float = 0.0
var _swerve_to_x: float = 0.0
var safe_lane: int = 0          # wall_gap only: which lane index (0/1/2) has the opening
var zone: int = 1               # current zone — drives pit/hole appearance

# Half-width of this obstacle in flat world-X (drives collision + drawing).
var half_w: float = 45.0
var height: float = 180.0
var npc_tex: Texture2D = null
var sprite_tex: Texture2D = null
# True once env_3d owns this obstacle's visuals (see "mesh3d" in setup()).
var use_mesh3d: bool = false

# Shared pool of little-one cutouts, loaded once across all obstacle instances.
static var _npc_textures: Array = []
# Cache of solid-obstacle sprite VARIANTS by id (car/bus/cart/barrier/cone).
# An id may ship extra looks alongside the base art as <id>_02.png, _03.png…
# Every file found is a valid look for that obstacle and one is chosen per
# spawn, so a common type doesn't read as the same decal stamped repeatedly.
# A single-file id is the normal case and behaves exactly as before.
static var _sprite_cache: Dictionary = {}

# Soft radial blob for ground-contact shadows. draw_circle has a razor edge —
# at 50% black it read as a vinyl decal, not a shadow (John 2026-07-27).
# Procedural texture: nothing to import, built once, shared by all obstacles
# (env_3d borrows it for the 3D vehicles' ground quads too).
static var _shadow_tex: GradientTexture2D = null

static func shadow_tex() -> GradientTexture2D:
	if _shadow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([
			Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.0)])
		_shadow_tex = GradientTexture2D.new()
		_shadow_tex.gradient = g
		_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
		_shadow_tex.fill_from = Vector2(0.5, 0.5)
		_shadow_tex.fill_to = Vector2(1.0, 0.5)
		_shadow_tex.width = 128
		_shadow_tex.height = 128
	return _shadow_tex

static func _sprite_variants(id: String) -> Array:
	if not _sprite_cache.has(id):
		var found: Array = []
		var base := "res://assets/sprites/obstacles/%s.png" % id
		if ResourceLoader.exists(base):
			found.append(load(base) as Texture2D)
		for i in range(2, 6):
			var p := "res://assets/sprites/obstacles/%s_%02d.png" % [id, i]
			if ResourceLoader.exists(p):
				found.append(load(p) as Texture2D)
		_sprite_cache[id] = found
	return _sprite_cache[id]

static func _sprite_for(id: String) -> Texture2D:
	var v: Array = _sprite_variants(id)
	return null if v.is_empty() else v[randi() % v.size()]

static var _cart_anim: Array = []
static var _beam_tex: Dictionary = {}

# John's beam-gate art (2026-07-03): endpoint hardware boxes + tileable
# twisted-cable band. Empty dict = files absent = procedural beam stays.
static func _beam_parts() -> Dictionary:
	if _beam_tex.is_empty():
		var parts := {}
		for k in ["left", "right", "mid"]:
			var p := "res://assets/sprites/obstacles/beam_%s.png" % k
			if ResourceLoader.exists(p):
				parts[k] = load(p)
		if parts.size() == 3:
			_beam_tex = parts
		else:
			_beam_tex = { "missing": true }
	return {} if _beam_tex.has("missing") else _beam_tex

# 6-frame cart-pusher walk cycle (obstacles/cart_pusher_01..06.png). Empty
# array = files absent = procedural fallback stays.
static func _cart_anim_pool() -> Array:
	if _cart_anim.is_empty():
		for i in range(1, 7):
			var p := "res://assets/sprites/obstacles/cart_pusher_%02d.png" % i
			if ResourceLoader.exists(p):
				_cart_anim.append(load(p))
	return _cart_anim

static func _npc_pool() -> Array:
	if _npc_textures.is_empty():
		for i in range(1, 10):   # 08 trash panda + 09 courier bot added 7/20
			var t := load("res://assets/sprites/npc/npc_0%d.png" % i) as Texture2D
			if t:
				_npc_textures.append(t)
	return _npc_textures

@onready var visual: Node2D = $Visual
@onready var body: ColorRect = $Visual/Body
@onready var hint_label: Label = $Visual/HintLabel

func setup(t: Dictionary, lane_list: Array, spd: float) -> void:
	obstacle_type = t
	lanes = lane_list.duplicate()
	speed = spd
	style = t.get("style", "barrier")
	action = t.get("action", "jump")
	height = float(t.height)

	# Center X across the covered lanes; half-width spans them (+ a little).
	var lx_min: float = LANE_X[lanes.min()]
	var lx_max: float = LANE_X[lanes.max()]
	var center_x: float = (lx_min + lx_max) * 0.5
	half_w = (lx_max - lx_min) * 0.5 + (110.0 if style == "beam" else 55.0)
	position = Vector2(center_x, float(t.get("y_offset", 0)) - 100.0)

	# The ColorRect Body is only used for the solid "barrier" style; every other
	# style is drawn procedurally in _draw(). Hide the rect for those.
	if style == "barrier":
		body.visible = true
		body.size = Vector2(half_w * 2.0, height)
		body.position = Vector2(-half_w, -height)
		body.color = Color.from_string("#" + str(t.color), Color.RED)
	else:
		body.visible = false

	if style == "npc":
		var pool := _npc_pool()
		if not pool.is_empty():
			npc_tex = pool[randi() % pool.size()]
	elif style == "sprite":
		# Allow a "sprite" override key so e.g. car_oncoming reuses the car texture
		var sprite_id: String = t.get("sprite", str(t.id))
		sprite_tex = _sprite_for(sprite_id)

	# A "mesh3d" key hands the VISUALS to the 3D layer (env_3d.vehicle_*), which
	# draws real geometry so tops/sides show as the vehicle moves — a flat
	# sprite can't (John 2026-07-19). Everything else about this obstacle is
	# unchanged. Falls back to the 2D sprite if the layer is absent.
	var mesh_kind: String = str(t.get("mesh3d", ""))
	if mesh_kind != "":
		var e: Node = get_tree().get_first_node_in_group("env3d")
		if e != null and e.has_method("vehicle_add") and e.vehicle_add(get_instance_id(), mesh_kind):
			use_mesh3d = true

	self_speed = float(t.get("self_speed", 0.0))
	lateral_mode = str(t.get("lateral", ""))
	lateral_speed = float(t.get("lateral_speed", 180.0))
	if lateral_mode == "cross":
		# Ignore the assigned lane: start on a random sidewalk, aimed at the other.
		lateral_dir = 1 if randi() % 2 == 0 else -1
		position.x = (LANE_X[0] - CROSS_MARGIN) if lateral_dir > 0 else (LANE_X[2] + CROSS_MARGIN)
	if style == "wall_gap":
		safe_lane = randi() % 3

	_set_hint()

func _set_hint() -> void:
	match action:
		"slide":
			# Wide beams span all lanes — both jump and slide are valid
			if int(obstacle_type.get("lanes", 1)) >= 3:
				hint_label.text = "▲ JUMP  or  ▼ SLIDE"
			else:
				hint_label.text = "▼ SLIDE"
			hint_label.add_theme_color_override("font_color", Color(1, 0.6, 0.0, 1))
		"punch":
			hint_label.text = "✦ PUNCH"
			hint_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.8, 1))
		"evade":
			var arrows := ["← LEFT", "↑ CENTER", "→ RIGHT"]
			hint_label.text = "HOLE! " + arrows[safe_lane]
			hint_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.4, 1))
		"spring":
			hint_label.text = "🌀 SPRING"
			hint_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.55, 1))
		_:
			hint_label.text = "▲ JUMP"
			hint_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3, 1))
	hint_label.position = Vector2(-60.0, -height - 60.0)

func _process(delta: float) -> void:
	t_anim += delta
	# Move at the CURRENT world speed (so speed power-ups + ramp keep everything
	# in lockstep with the floor and gems), falling back to the spawn speed.
	var main: Node = get_parent().get_parent()
	var spd: float = (main.get_speed() if main and main.has_method("get_speed") else speed) + self_speed
	position.y += spd * delta
	if lateral_mode != "":
		_update_lateral(delta, spd)
	if knocked > 0.0:
		knocked += delta
	_apply_perspective()
	if obstacle_type.get("rideable", false) and action == "jump":
		_check_ride()
	else:
		_check_collision()
	_check_near_miss()
	if position.y > DESPAWN_Y:
		_release_rider()
		queue_free()

# Lateral movement update. Runs every frame after the down-road move; collision
# and near-miss both re-read position.x, so a mover is dodged where it IS, not
# where it spawned.
func _update_lateral(delta: float, spd: float) -> void:
	match lateral_mode:
		"cross":
			# Jaywalker: constant walk; stops on the far sidewalk.
			position.x += float(lateral_dir) * lateral_speed * delta
			if lateral_dir > 0 and position.x >= LANE_X[2] + CROSS_MARGIN:
				position.x = LANE_X[2] + CROSS_MARGIN
			elif lateral_dir < 0 and position.x <= LANE_X[0] - CROSS_MARGIN:
				position.x = LANE_X[0] - CROSS_MARGIN
		"swerve":
			# Timing keys off seconds-to-arrival, not distance, so the telegraph
			# window stays readable as the speed ramp compresses distances.
			var tta: float = (PLAYER_PLANE_Y - position.y) / maxf(spd, 1.0)
			match _swerve_state:
				0:
					if tta <= SWERVE_LEAD and tta > 0.0:
						var lane: int = clampi(int(roundf((position.x - LANE_X[0]) / 270.0)), 0, 2)
						var dir: int = (1 if randi() % 2 == 0 else -1)
						if lane == 0: dir = 1
						elif lane == 2: dir = -1
						_swerve_from_x = position.x
						_swerve_to_x = LANE_X[lane + dir]
						lateral_dir = dir
						_swerve_state = 1
						_swerve_t = 0.0
				1:
					_swerve_t += delta
					if _swerve_t >= SWERVE_TELEGRAPH:
						_swerve_state = 2
						_swerve_t = 0.0
				2:
					_swerve_t += delta
					var k: float = clampf(_swerve_t / SWERVE_HOP, 0.0, 1.0)
					k = k * k * (3.0 - 2.0 * k)   # smoothstep ease
					position.x = lerpf(_swerve_from_x, _swerve_to_x, k)
					if k >= 1.0:
						_swerve_state = 3

func _check_collision() -> void:
	if checked_hit:
		return
	var main: Node = get_parent().get_parent()
	if main.state != 1:  # only while PLAYING
		return
	var player: Node = main.player

	# X overlap test (flat world coords).
	var x_overlap: bool = position.x + half_w > player.position.x - 45.0 \
		and position.x - half_w < player.position.x + 45.0
	if not x_overlap:
		return

	# Only resolve when the obstacle reaches the player plane.
	# Window recalibrated 2026-07-03 for the pinhole projection: [1360,1610]
	# world lands on the same SCREEN contact band the old [1320,1640] hit
	# under the old curves (~140px before Zee's feet to ~120px past). If the
	# projection pacing (NEAR_A) changes, re-derive via Perspective.screen_y.
	if position.y < 1360.0 or position.y > 1610.0:
		return

	match action:
		"slide":
			# Slide-action obstacles: duck under (slide/ball) or fly over (jump/jet).
			# Head-height beams: jumping CLEARS them — you're above the beam.
			# Floor slicks: jumping also clears (hop the puddle).
			# Both cases: being airborne is always safe.
			var safe: bool = player.state == player.State.SLIDE \
				or player.state == player.State.BALL \
				or player.state == player.State.JETPACK \
				or player.state == player.State.HOVERBIKE \
				or player.state == player.State.JUMP
			checked_hit = true
			if not safe:
				emit_signal("hit_player", "wipeout")
		"jump":
			# Solid: safe only if airborne. A real JUMP earns leap-combo credit;
			# ball/jetpack pass safely but don't (they're auto-clears, not skill).
			checked_hit = true
			if player.state == player.State.JUMP:
				emit_signal("cleared", "jump")
			elif player.state == player.State.BALL \
					or player.state == player.State.JETPACK \
					or player.state == player.State.HOVERBIKE:
				pass
			else:
				emit_signal("hit_player", "frontal")
		"punch":
			checked_hit = true
			# smash_only targets (the cart, John 7/17): plowing through requires
			# ball/jetpack/hoverbike/speed. Bare-handed contact HURTS — jump it
			# like a solid (earns leap credit), or spend a powerup to smash it.
			if obstacle_type.get("smash_only", false):
				if player.has_method("can_smash") and player.can_smash():
					knocked = 0.0001
					emit_signal("punched", int(obstacle_type.get("score", 50)))
				elif player.state == player.State.JUMP:
					emit_signal("cleared", "jump")
				else:
					emit_signal("hit_player", "frontal")
			elif player.state != player.State.JUMP:
				knocked = 0.0001
				emit_signal("punched", int(obstacle_type.get("score", 50)))
		"spring":
			# Springboard: always safe, always launches. No action required from player.
			checked_hit = true
			player.spring_launch()
			emit_signal("cleared", "spring")
		"evade":
			# A hole across the lanes with one solid path. The safe lane has a
			# springboard that auto-launches the player over the gap.
			# NOTE: do NOT set checked_hit while merely airborne over a doomed
			# lane — that was the pass-through bug (jump late, land INSIDE the
			# hole, survive because the one-shot check already fired). Keep
			# re-checking every frame the hole is under her; landing in it kills.
			var airborne: bool = player.state == player.State.JUMP \
				or player.state == player.State.BALL \
				or player.state == player.State.JETPACK \
				or player.state == player.State.HOVERBIKE
			if player.lane == safe_lane:
				checked_hit = true
				if not airborne:
					# Springboard in the safe lane auto-launches.
					player.spring_launch()
					emit_signal("cleared", "jump")
			elif not airborne:
				checked_hit = true
				emit_signal("hit_player", "fall")

# The roof line in the player's vertical space. Clamped so it's always reachable
# at the peak of a normal jump (you can't land on something above your apex).
func _roof_y(player: Node) -> float:
	var apex_reach: float = player.GROUND_Y - player.cfg_jump_height + 70.0
	return maxf(player.GROUND_Y - height, apex_reach)

# Rideable tall vehicle: land on the roof when descending onto it, ride until it
# scrolls out from under you, crash if you run into it grounded.
func _check_ride() -> void:
	var main: Node = get_parent().get_parent()
	if not main or main.state != 1:
		return
	var player: Node = main.player
	var x_overlap: bool = position.x + half_w > player.position.x - 45.0 \
		and position.x - half_w < player.position.x + 45.0
	var in_window: bool = position.y > 1340.0 and position.y < 1700.0
	var roof_y: float = _roof_y(player)

	# Already riding THIS vehicle: keep her pinned to the roof; release when it
	# slides past or she's no longer above it.
	if player.ride_obstacle == self:
		if not x_overlap or position.y >= 1690.0:
			player.dismount(self)
		elif player.state == player.State.RUN:
			player.position.y = roof_y
		return

	if not (x_overlap and in_window):
		return

	# Flying over the top (ball / jetpack): always safe, no mount.
	if player.state == player.State.BALL or player.state == player.State.JETPACK:
		return

	# Airborne and dropping onto the roof -> mount.
	if player.state == player.State.JUMP and player.jump_velocity >= -60.0 \
			and player.position.y >= roof_y - 8.0:
		player.mount_roof(roof_y, self)
		return

	# Grounded smack into the side -> crash (once).
	# Dumpsters earn a special comedic fall-in cause instead of a plain frontal.
	if player.state != player.State.JUMP and not checked_hit:
		checked_hit = true
		var cause: String = "dumpster" if obstacle_type.get("id", "") == "dumpster" else "frontal"
		emit_signal("hit_player", cause)

func _release_rider() -> void:
	var main: Node = get_parent().get_parent()
	if main and is_instance_valid(main.player):
		if main.player.ride_obstacle == self:
			main.player.dismount(self)

# "Close call": a dangerous hazard slides past in the NEXT lane (no collision,
# but within a hair of one). Fires once per obstacle.
func _check_near_miss() -> void:
	if near_checked or not (action in ["jump", "slide", "evade"]):
		return
	var main: Node = get_parent().get_parent()
	if not main or main.state != 1:
		return
	var player: Node = main.player
	if not player.is_alive:
		return
	if position.y < 1420.0 or position.y > 1560.0:
		return
	var dx: float = absf(position.x - player.position.x)
	var collide_dist: float = half_w + 45.0
	if dx > collide_dist and dx < collide_dist + 190.0:
		near_checked = true
		emit_signal("near_miss")

func _exit_tree() -> void:
	if use_mesh3d:
		var e: Node = get_tree().get_first_node_in_group("env3d") if is_inside_tree() else null
		if e != null and e.has_method("vehicle_remove"):
			e.vehicle_remove(get_instance_id())

func _apply_perspective() -> void:
	var p: float = Perspective.progress(position.y)
	if use_mesh3d:
		var e: Node = get_tree().get_first_node_in_group("env3d")
		if e != null and e.has_method("vehicle_move"):
			# The vehicle Zee is riding must stay solid (occluder ghost
			# would leave her standing on glass).
			var main: Node = get_parent().get_parent()
			var riding: bool = false
			var px: float = -10000.0
			if main != null and "player" in main and main.player != null:
				riding = main.player.ride_obstacle == self
				px = main.player.position.x
			e.vehicle_move(get_instance_id(), position.x, position.y, riding, px)
	visual.global_position = Vector2(Perspective.converge_x(position.x, p), Perspective.screen_y(p))
	var s: float = Perspective.depth_scale(p)
	visual.scale = Vector2(s, s)
	# Fade in through the horizon haze instead of popping/parking at the vanish
	# point — freshly spawned obstacles shouldn't be visible parked in the fog.
	# mesh3d obstacles use the 3D layer's longer band (env_3d.vehicle_move) so
	# the 2D contact shadow can't arrive before its faded 3D body does.
	visual.modulate.a = clampf((p - 0.04) / (0.16 if use_mesh3d else 0.08), 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	if not visual:
		return
	var s: float = visual.scale.x
	var base: Vector2 = visual.position
	var hw: float = half_w * s          # on-screen half width
	var hh: float = height * s           # on-screen height

	# Ground-contact shadow — soft radial blob for every 2D hazard so you can
	# read where on the track it sits and time your move. NOT for mesh3d
	# vehicles: this canvas draws ABOVE the 3D viewport, so a shadow here
	# paints ON TOP of the box ("I can see the circle through the bus" — John
	# 2026-07-27); those get a depth-sorted ground quad in env_3d instead.
	# Alpha tracks the spawn fade so the shadow can't arrive before its body.
	if not use_mesh3d and visual.modulate.a > 0.01:
		var shr: float = hw * 1.05          # footprint radius (was 1.7 — landing pad)
		draw_set_transform(base, 0.0, Vector2(shr / 64.0, shr * 0.30 / 64.0))
		draw_texture_rect(shadow_tex(), Rect2(-64.0, -64.0, 128.0, 128.0),
			false, Color(1, 1, 1, visual.modulate.a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	match style:
		"beam":        _draw_beam(base, hw, hh, s)
		"slick":       _draw_slick(base, hw, s)
		"npc":         _draw_npc(base, hw, hh, s)
		"sprite":
			# John's animated cart (man + loaded cart in one frame, 2026-07-03)
			# replaces sprite + procedural pusher when the frames exist.
			if obstacle_type.get("id", "") == "cart" and not _cart_anim_pool().is_empty():
				_draw_cart_anim(base, hh, s)
			else:
				_draw_sprite_obj(base, hh, s)
				if obstacle_type.get("id", "") == "cart":
					_draw_cart_pusher(base, hh, s)
		"wall_gap":    _draw_wall_gap(base, hw, hh, s)
		"springboard": _draw_springboard(base, hw, hh, s)
		_:             _draw_barrier_glow(base, hw, hh)

# Crackling horizontal electric bar spanning the obstacle's width.
func _draw_beam(base: Vector2, hw: float, hh: float, s: float) -> void:
	var col := Color.from_string("#" + str(obstacle_type.color), Color(1, 0.16, 0.29))
	col = col.lerp(_zone_accent(), 0.35)   # tint toward zone palette
	# Slide-beams hang at head height (duck under); jump-beams sit low (hop over).
	var bar_y: float = base.y - (hh * 1.1 if action == "slide" else hh * 0.28)
	var pulse: float = 0.55 + 0.45 * sin(t_anim * 9.0)
	var parts: Dictionary = _beam_parts()
	if not parts.is_empty():
		# Textured beam: hardware boxes at the ends, twisted-cable band tiled
		# between (John's art). Soft glow underlay + pulse keep it alive; the
		# slide posts/ground stripe below still draw for timing readability.
		var bh: float = 64.0 * s                     # box height on screen
		var k: float = bh / float(parts.left.get_height())
		var lw: float = float(parts.left.get_width()) * k
		var rw: float = float(parts.right.get_width()) * k
		draw_line(Vector2(base.x - hw, bar_y), Vector2(base.x + hw, bar_y),
			Color(col.r, col.g, col.b, 0.16 + 0.10 * pulse), 30.0 * s)
		var y0: float = bar_y - bh * 0.5
		var span: float = maxf(0.0, hw * 2.0 - lw - rw)
		draw_set_transform(Vector2(base.x - hw + lw, y0), 0.0, Vector2(k, k))
		draw_texture_rect(parts.mid, Rect2(0.0, 0.0, span / k,
			float(parts.mid.get_height())), true)
		draw_set_transform(Vector2(base.x - hw, y0), 0.0, Vector2(k, k))
		draw_texture_rect(parts.left, Rect2(0.0, 0.0,
			float(parts.left.get_width()), float(parts.left.get_height())), false)
		draw_set_transform(Vector2(base.x + hw - rw, y0), 0.0, Vector2(k, k))
		draw_texture_rect(parts.right, Rect2(0.0, 0.0,
			float(parts.right.get_width()), float(parts.right.get_height())), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# ANIMATED ELECTRIFICATION (John 7/30, punch item 6): dancing arcs,
		# a periodic white snap-flash, and endpoint spark bursts layered over
		# the (static) cable band. John's lightning-curtain sprite sheets in
		# obstacles/ (74da6aa2*, ece5307a*) are a future full-art pass — they
		# bake a fake checkerboard bg, so they need a real keying job first.
		var arc_x0: float = base.x - hw + lw * 0.6
		var arc_x1: float = base.x + hw - rw * 0.6
		for arc_i in range(2):
			var apts := PackedVector2Array()
			var ph: float = t_anim * (16.0 + 5.0 * float(arc_i)) + float(arc_i) * 2.6
			for i2 in range(13):
				var fx2: float = float(i2) / 12.0
				var jit: float = sin(ph + fx2 * 21.0) * cos(ph * 0.7 + fx2 * 9.0) * bh * 0.28
				apts.append(Vector2(lerpf(arc_x0, arc_x1, fx2), bar_y + jit))
			var acol: Color = Color(1.0, 0.5, 0.9) if arc_i == 0 else Color(0.5, 1.0, 0.95)
			draw_polyline(apts, Color(acol.r, acol.g, acol.b, 0.55 + 0.30 * sin(ph * 1.3)), 2.2 * s)
		var snap: float = fmod(t_anim, 0.9)
		if snap < 0.08:
			draw_line(Vector2(arc_x0, bar_y), Vector2(arc_x1, bar_y),
				Color(1, 1, 1, 0.75 * (1.0 - snap / 0.08)), 3.5 * s)
		for side_i in range(2):
			var ex2: float = (base.x - hw + lw * 0.5) if side_i == 0 else (base.x + hw - rw * 0.5)
			var sph: float = t_anim * 13.0 + float(side_i) * 3.1
			if sin(sph) > 0.55:
				for k2 in range(3):
					var a3: float = sph * 1.7 + float(k2) * 2.1
					var dir3 := Vector2(cos(a3), sin(a3) * 0.7)
					draw_line(Vector2(ex2, bar_y), Vector2(ex2, bar_y) + dir3 * (10.0 + 6.0 * float(k2)) * s,
						Color(1.0, 0.9, 0.6, 0.8), 1.8 * s)
		if action == "slide":
			for ex in [base.x - hw, base.x + hw]:
				draw_line(Vector2(ex, bar_y), Vector2(ex, base.y),
					Color(col.r, col.g, col.b, 0.35 * pulse), 3.0 * s)
			draw_line(Vector2(base.x - hw, base.y), Vector2(base.x + hw, base.y),
				Color(col.r, col.g, col.b, 0.7 * pulse), 4.0 * s)
		return
	# Outer glow
	draw_line(Vector2(base.x - hw, bar_y), Vector2(base.x + hw, bar_y),
		Color(col.r, col.g, col.b, 0.22), 26.0 * s)
	draw_line(Vector2(base.x - hw, bar_y), Vector2(base.x + hw, bar_y),
		Color(col.r, col.g, col.b, 0.4 * pulse), 14.0 * s)
	# Jagged electric core
	var pts := PackedVector2Array()
	var segs := 14
	for i in range(segs + 1):
		var fx: float = float(i) / float(segs)
		var x: float = base.x - hw + fx * hw * 2.0
		var jitter: float = sin(t_anim * 22.0 + fx * 18.0) * 7.0 * s
		pts.append(Vector2(x, bar_y + jitter))
	draw_polyline(pts, Color(1, 1, 1, 0.9), 3.0 * s)
	draw_polyline(pts, Color(col.r, col.g, col.b, 1.0), 6.0 * s)
	# End emitter nodes
	for ex in [base.x - hw, base.x + hw]:
		draw_circle(Vector2(ex, bar_y), 14.0 * s, Color(col.r, col.g, col.b, 0.9))
		draw_circle(Vector2(ex, bar_y), 7.0 * s, Color(1, 1, 1, 0.9))
	# Depth cue: drop posts from the bar to the track + a bright ground stripe,
	# so a head-height SLIDE beam is clearly planted and easy to time.
	if action == "slide":
		for ex in [base.x - hw, base.x + hw]:
			draw_line(Vector2(ex, bar_y), Vector2(ex, base.y),
				Color(col.r, col.g, col.b, 0.35 * pulse), 3.0 * s)
		draw_line(Vector2(base.x - hw, base.y), Vector2(base.x + hw, base.y),
			Color(col.r, col.g, col.b, 0.7 * pulse), 4.0 * s)

# Glowing acid/oil puddle on the floor — slide to skim over it.
func _draw_slick(base: Vector2, hw: float, s: float) -> void:
	# Oil-slick restyle (decided with John 7/30): dark iridescent puddle
	# mirroring the street's pink/cyan signage — the 7/19 "dark disc + green
	# rim" still read as a green circle. Telegraphs kept: leading-edge bar +
	# a visible (now cool/wet) rim so the slide read survives at speed.
	var pulse: float = 0.6 + 0.4 * sin(t_anim * 4.0)
	var pink := Color(1.0, 0.13, 0.4)
	var cyan := Color(0.0, 1.0, 0.8)
	# Puddle body — near-black wet asphalt, faintly cooler toward the middle.
	draw_set_transform(base, 0.0, Vector2(hw * 1.2, hw * 0.5))
	draw_circle(Vector2.ZERO, 1.0, Color(0.01, 0.01, 0.03, 0.78))
	draw_circle(Vector2.ZERO, 0.8, Color(0.05, 0.04, 0.09, 0.85))
	draw_circle(Vector2.ZERO, 0.45, Color(0.09, 0.07, 0.13, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Iridescent film — thin oil-rainbow rings hugging the edge, slow shimmer.
	for k in range(3):
		var f: float = 1.0 - 0.09 * float(k)
		var ring := PackedVector2Array()
		for i in range(25):
			var a: float = TAU * float(i) / 24.0
			var wob: float = 1.0 + 0.04 * sin(a * 3.0 + t_anim * 1.3 + float(k) * 2.1)
			ring.append(base + Vector2(cos(a) * hw * 1.2, sin(a) * hw * 0.5) * f * wob)
		var irid: Color = [Color(0.8, 0.3, 1.0), pink, cyan][k]
		draw_polyline(ring, Color(irid.r, irid.g, irid.b,
			0.16 + 0.10 * sin(t_anim * 2.0 + float(k) * 1.4)), 2.0 * s)
	# Sign reflections smeared in the film — pink / cyan / violet verticals,
	# each with a thin white hot-line (same language as the road's puddles).
	for i in range(3):
		var cfg: Array = [[-0.5, pink], [0.05, cyan], [0.55, Color(0.7, 0.3, 1.0)]][i]
		var sx: float = base.x + float(cfg[0]) * hw
		var rc: Color = cfg[1]
		var wob: float = sin(t_anim * 2.0 + float(i) * 2.3) * 3.0 * s
		var hlen: float = hw * (0.34 + 0.10 * float(i))
		draw_line(Vector2(sx + wob, base.y - hlen * 0.5),
			Vector2(sx - wob, base.y + hlen * 0.5),
			Color(rc.r, rc.g, rc.b, 0.30 + 0.14 * pulse), 3.0 * s)
		draw_line(Vector2(sx + wob + 2.5 * s, base.y - hlen * 0.35),
			Vector2(sx - wob + 2.5 * s, base.y + hlen * 0.35),
			Color(1, 1, 1, 0.10 + 0.08 * pulse), 1.2 * s)
	# Wet-edge highlight — thin cool rim for readability, no neon-green ring.
	var rim := PackedVector2Array()
	for i in range(25):
		var a: float = TAU * float(i) / 24.0
		rim.append(base + Vector2(cos(a) * hw * 1.2, sin(a) * hw * 0.5))
	draw_polyline(rim, Color(0.75, 0.85, 1.0, 0.28 + 0.15 * pulse), 1.8 * s)
	# Leading-edge bar — the line you must be sliding by the time you reach it.
	draw_line(base + Vector2(-hw * 1.1, hw * 0.5), base + Vector2(hw * 1.1, hw * 0.5),
		Color(pink.r, pink.g, pink.b, 0.8 * pulse), 3.0 * s)

# PUNT LAUNCH (John 7/30, punch item 9): punched targets rocket up-and-away
# with spin + squash-stretch + a contact spark burst, instead of the old
# tip-over-and-fade. Returns [offset, spin, scale_mul, fade]; also draws the
# spark burst, so call it from inside a _draw pass only.
func _punt_state(base: Vector2, hw: float, hh: float, s: float) -> Array:
	var p: float = clampf(knocked / 0.55, 0.0, 1.0)
	var side: float = -1.0 if (get_instance_id() & 2) == 0 else 1.0
	var off := Vector2(side * p * hw * 1.6, -(p * 1.2 + p * p * 0.6) * hh * 1.5)
	var spin: float = side * p * 4.5
	var sq: float = clampf(1.0 - knocked / 0.12, 0.0, 1.0)   # impact squash
	var mul := Vector2(1.0 + 0.30 * sq, 1.0 - 0.25 * sq) * (1.0 - 0.5 * p)
	var fade: float = 1.0 if p < 0.75 else clampf(1.0 - (p - 0.75) * 4.0, 0.0, 1.0)
	if knocked < 0.18:
		var bs: float = knocked / 0.18
		for i in range(6):
			var a: float = TAU * float(i) / 6.0 + 0.5
			var dirv := Vector2(cos(a), sin(a) * 0.8)
			draw_line(base + Vector2(0, -hh * 0.45) + dirv * hh * (0.15 + 0.55 * bs),
				base + Vector2(0, -hh * 0.45) + dirv * hh * (0.35 + 0.75 * bs),
				Color(1.0, 0.9, 0.4, 0.9 * (1.0 - bs)), 3.0 * s)
	return [off, spin, mul, fade]

# Little-one NPC: real goblin-kid cutout standing in the lane. Punt-launched
# once punched. Falls back to a neon capsule if no texture loaded.
func _draw_npc(base: Vector2, hw: float, hh: float, s: float) -> void:
	var punt := Vector2.ZERO
	var spin: float = 0.0
	var pmul := Vector2.ONE
	var fade: float = 1.0
	if knocked > 0.0:
		var st: Array = _punt_state(base, hw, hh, s)
		punt = st[0]; spin = st[1]; pmul = st[2]; fade = st[3]

	# Boss salvo missiles: spinning neon GEAR (the boss roster's gear-core
	# motif — Commissioner's chest gears, Apex's gear cannons), not a plain
	# yellow orb (John 7/30, punch item 12).
	if salvo_projectile:
		var c := Vector2(0, -hh * 0.5)
		var r: float = hw * 0.7
		var pulse: float = 0.55 + 0.45 * sin(t_anim * 12.0)
		var gspin: float = t_anim * 5.0
		var pink := Color(1.0, 0.25, 0.55)
		# outer warning glow
		draw_circle(c, r * 1.5, Color(pink.r, pink.g, pink.b, 0.18 * pulse))
		# gear teeth — stubby trapezoids riding the rim
		for i in range(8):
			var a: float = gspin + TAU * float(i) / 8.0
			var dirv := Vector2(cos(a), sin(a))
			var perp := Vector2(-dirv.y, dirv.x)
			var t_in: Vector2 = c + dirv * r * 0.86
			var t_out: Vector2 = c + dirv * r * 1.18
			var pts := PackedVector2Array([
				t_in + perp * r * 0.20, t_out + perp * r * 0.11,
				t_out - perp * r * 0.11, t_in - perp * r * 0.20])
			draw_colored_polygon(pts, Color(0.16, 0.10, 0.16, 0.95))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]),
				Color(pink.r, pink.g, pink.b, 0.8), 1.5)
		# dark metal body + glowing core ring + counter-spinning spokes + hub
		draw_circle(c, r * 0.92, Color(0.13, 0.08, 0.14, 0.96))
		draw_arc(c, r * 0.62, 0, TAU, 24, Color(pink.r, pink.g, pink.b, 0.85 + 0.15 * pulse), 4.0)
		for i in range(4):
			var a2: float = -gspin * 0.7 + TAU * float(i) / 4.0
			draw_line(c + Vector2(cos(a2), sin(a2)) * r * 0.18,
				c + Vector2(cos(a2), sin(a2)) * r * 0.55,
				Color(pink.r, pink.g, pink.b, 0.55), 2.5)
		draw_circle(c, r * 0.16, Color(1, 1, 1, 0.95))
		return

	if npc_tex:
		var tw: float = float(npc_tex.get_width())
		var th: float = float(npc_tex.get_height())
		if th <= 0.0:
			return
		var scale: float = (hh / th)                  # fit to target on-screen height
		# Pivot at the feet (base + punt offset); the punt spin tumbles him.
		draw_set_transform(base + punt, spin, Vector2(scale, scale) * pmul)
		var dst := Rect2(-tw * 0.5, -th, tw, th)       # centered X, bottom at origin
		draw_texture_rect(npc_tex, dst, false, Color(1, 1, 1, fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# Fallback capsule — variant styling by npc type
	var npc_id: String = str(obstacle_type.get("id", "npc"))
	var col := Color.from_string("#" + str(obstacle_type.color), Color(1, 0.4, 0.8))
	var w: float = hw * 0.55
	draw_set_transform(base + punt, spin, pmul)
	match npc_id:
		"npc_small":
			# Small fast runner — thin, bright blue, visor flash
			draw_circle(Vector2(0, -hh * 0.5), w * 0.65, Color(col.r, col.g, col.b, 0.9 * fade))
			draw_circle(Vector2(0, -hh * 0.82), w * 0.55, Color(col.r, col.g, col.b, 0.9 * fade))
			# Speed lines
			for i in range(3):
				var ly: float = -hh * (0.25 + i * 0.18)
				draw_line(Vector2(-w * 1.8, ly), Vector2(-w * 0.9, ly), Color(1, 1, 1, 0.35 * fade), 2.0)
		"npc_big":
			# Big bruiser — wide, orange, thick neck
			draw_circle(Vector2(0, -hh * 0.42), w * 1.2, Color(col.r, col.g, col.b, 0.9 * fade))
			draw_circle(Vector2(0, -hh * 0.78), w * 0.9, Color(col.r, col.g, col.b, 0.9 * fade))
			# Fists
			draw_circle(Vector2(-w * 1.3, -hh * 0.55), w * 0.5, Color(col.r * 0.8, col.g * 0.6, 0.3, 0.9 * fade))
			draw_circle(Vector2( w * 1.3, -hh * 0.55), w * 0.5, Color(col.r * 0.8, col.g * 0.6, 0.3, 0.9 * fade))
		"npc_gold":
			# Gold rare goblin — glowing, sparkles, crown
			var gpulse: float = 0.7 + 0.3 * sin(t_anim * 8.0)
			draw_circle(Vector2(0, -hh * 0.5),  w * 1.1, Color(1.0, 0.9, 0.0, 0.3 * gpulse * fade))
			draw_circle(Vector2(0, -hh * 0.5),  w * 0.8, Color(1.0, 0.85, 0.1, 0.95 * fade))
			draw_circle(Vector2(0, -hh * 0.82), w * 0.65, Color(1.0, 0.92, 0.3, 0.95 * fade))
			# Crown points
			for i in range(3):
				var cx2: float = (i - 1) * w * 0.65
				draw_circle(Vector2(cx2, -hh * 0.96), w * 0.22, Color(1.0, 0.8, 0.0, fade))
		_:
			# Standard goblin capsule
			draw_circle(Vector2(0, -hh * 0.5), w, Color(col.r, col.g, col.b, 0.85 * fade))
			draw_circle(Vector2(0, -hh * 0.78), w * 0.85, Color(col.r, col.g, col.b, 0.85 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# Real obstacle cutout (car/bus/cart/barrier/cone), feet/base anchored to the
# track at its depth, scaled to the type's target height.
func _draw_sprite_obj(base: Vector2, hh: float, s: float) -> void:
	# env_3d is drawing this one as real geometry, blob shadow included.
	if use_mesh3d:
		return
	if not sprite_tex:
		_draw_barrier_glow(base, half_w * s, hh)
		return
	var tw: float = float(sprite_tex.get_width())
	var th: float = float(sprite_tex.get_height())
	if th <= 0.0:
		return
	var scale: float = hh / th
	# Multi-lane vehicles must VISUALLY cover the lanes they block, or the
	# player reads the hitbox edge as safe road. Stretch width-only if the
	# art is narrower than ~95% of the collision span (slight aspect stretch
	# beats an invisible wall).
	var scale_x: float = scale
	if int(obstacle_type.get("lanes", 1)) > 1:
		scale_x = maxf(scale, (half_w * 2.0 * s * 0.95) / tw)
	var sprite_w: float = tw * scale_x

	# (Rideable vehicles used to stack a SECOND ellipse here on top of the
	# universal one — two overlapping ovals. The single soft blob in _draw
	# is the only contact shadow now — John 2026-07-27.)
	draw_set_transform(base, 0.0, Vector2(scale_x, scale))
	draw_texture_rect(sprite_tex, Rect2(-tw * 0.5, -th, tw, th), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Swerve telegraph (PRD §6 "telegraphed with light indicator"): a blinking
	# amber chevron beside the vehicle pointing at the lane it's about to take.
	if lateral_mode == "swerve" and _swerve_state == 1:
		var blink: float = 0.5 + 0.5 * sin(t_anim * 22.0)
		var acol := Color(1.0, 0.72, 0.0, 0.35 + 0.6 * blink)
		var d: float = float(lateral_dir)
		var ax: float = base.x + d * (sprite_w * 0.5 + 26.0 * s)
		var ay: float = base.y - hh * 0.45
		var aw: float = 30.0 * s
		draw_colored_polygon(PackedVector2Array([
			Vector2(ax, ay - aw * 0.7),
			Vector2(ax + d * aw, ay),
			Vector2(ax, ay + aw * 0.7),
		]), acol)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ax - d * aw * 0.7, ay - aw * 0.7),
			Vector2(ax + d * aw * 0.3, ay),
			Vector2(ax - d * aw * 0.7, ay + aw * 0.7),
		]), acol)

# Animated man-plus-cart cutout, feet anchored, ~8fps walk. Frame cells share
# one geometry (sliced on a fixed grid) so the anchor never jitters. Taller
# than the cart's collision height on purpose — the man rises above the cart;
# hitbox is unchanged (visual only).
func _draw_cart_anim(base: Vector2, hh: float, s: float) -> void:
	var pool: Array = _cart_anim_pool()
	var tex: Texture2D = pool[int(t_anim * 8.0) % pool.size()]
	var tw: float = float(tex.get_width())
	var th: float = float(tex.get_height())
	if th <= 0.0:
		return
	var scale: float = (hh * 1.5) / th
	# Punched (cart is a punch target since 7/16): punt launch, same feel as
	# the goblin NPCs (shared _punt_state).
	var punt := Vector2.ZERO
	var spin: float = 0.0
	var pmul := Vector2.ONE
	var fade: float = 1.0
	if knocked > 0.0:
		var st: Array = _punt_state(base, hh, hh, s)
		punt = st[0]; spin = st[1]; pmul = st[2]; fade = st[3]
		if fade <= 0.0:
			return
	# John's frames face LEFT; walking right (lateral_dir > 0) mirrors them so
	# the man leads with the cart in his direction of travel.
	var sx: float = -scale if lateral_dir > 0 else scale
	draw_set_transform(base + punt, spin, Vector2(sx, scale) * pmul)
	draw_texture_rect(tex, Rect2(-tw * 0.5, -th, tw, th), false,
		Color(1, 1, 1, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# Homeless person hunched behind the cart, arms forward on the handle.
func _draw_cart_pusher(base: Vector2, hh: float, s: float) -> void:
	var bob: float = sin(t_anim * 9.0) * 2.5 * s   # walking stride bob
	# Position behind the cart (farther up the screen = "behind" in pseudo-3D)
	var px: float = base.x - 18.0 * s
	var py: float = base.y + bob
	var body_h: float = hh * 0.62
	var skin := Color(0.85, 0.65, 0.45)
	var coat := Color(0.28, 0.22, 0.16)   # dirty coat
	var pant := Color(0.22, 0.22, 0.30)

	# Legs (two rects, alternating stride)
	var stride: float = sin(t_anim * 9.0) * 7.0 * s
	draw_rect(Rect2(px - 8.0 * s, py - body_h * 0.38, 10.0 * s, body_h * 0.38), pant)
	draw_rect(Rect2(px + 2.0 * s, py - body_h * 0.38 + stride, 10.0 * s, body_h * 0.38), pant)

	# Torso (hunched — tilted forward)
	draw_colored_polygon(PackedVector2Array([
		Vector2(px - 12.0 * s, py - body_h * 0.38),
		Vector2(px + 12.0 * s, py - body_h * 0.38),
		Vector2(px + 6.0 * s,  py - body_h * 0.82),
		Vector2(px - 6.0 * s,  py - body_h * 0.82),
	]), coat)

	# Arms outstretched forward to cart handle
	var handle_x: float = base.x + 4.0 * s
	var handle_y: float = py - body_h * 0.68
	draw_line(Vector2(px - 4.0 * s, py - body_h * 0.72), Vector2(handle_x, handle_y),
		coat, 7.0 * s)
	draw_line(Vector2(px + 4.0 * s, py - body_h * 0.72), Vector2(handle_x, handle_y),
		coat, 7.0 * s)

	# Head (small, hunched down)
	draw_circle(Vector2(px - 4.0 * s, py - body_h * 0.88), 11.0 * s, skin)
	# Beanie
	draw_colored_polygon(PackedVector2Array([
		Vector2(px - 15.0 * s, py - body_h * 0.88),
		Vector2(px + 7.0 * s,  py - body_h * 0.88),
		Vector2(px + 4.0 * s,  py - body_h * 1.04),
		Vector2(px - 12.0 * s, py - body_h * 1.04),
	]), Color(0.6, 0.15, 0.1))   # red beanie

# Neon spring coil + launch platform. Draws from ground (base.y) upward.
static var _springboard_tex: Texture2D = null
static var _springboard_checked: bool = false

func _draw_springboard(base: Vector2, hw: float, hh: float, s: float) -> void:
	# Real ramp art (John 2026-07-20: "small ramp head on… then the sprite
	# bounces" — gymnastics springboard, green deck, 9 springs). The old
	# floating pad+zigzag read as a black box hovering near other obstacles.
	var col := Color(0.0, 1.0, 0.55)
	var pulse: float = 0.6 + 0.4 * sin(t_anim * 9.0)
	if not _springboard_checked:
		_springboard_checked = true
		if ResourceLoader.exists("res://assets/sprites/obstacles/springboard.png"):
			_springboard_tex = load("res://assets/sprites/obstacles/springboard.png")
	var pad_y: float = base.y - hh
	if _springboard_tex:
		var tw: float = float(_springboard_tex.get_width())
		var th: float = float(_springboard_tex.get_height())
		var bw: float = hw * 1.9
		var bh: float = bw * th / tw
		pad_y = base.y - bh
		draw_texture_rect(_springboard_tex, Rect2(base.x - bw * 0.5, base.y - bh, bw, bh), false)
	else:
		draw_rect(Rect2(base.x - hw * 0.8, base.y - hh * 0.4, hw * 1.6, hh * 0.4),
			Color(col.r, col.g, col.b, 0.75))
	# Pulsing upward chevrons stay — that's the "bounce me" telegraph.
	for ai in range(3):
		var ay: float = pad_y - (16.0 + float(ai) * 14.0) * s
		var aw: float = hw * (0.55 - float(ai) * 0.12)
		var alpha: float = (0.9 - float(ai) * 0.25) * pulse
		draw_line(Vector2(base.x - aw, ay + 10.0 * s), Vector2(base.x, ay),
			Color(col.r, col.g, col.b, alpha), 3.0 * s)
		draw_line(Vector2(base.x + aw, ay + 10.0 * s), Vector2(base.x, ay),
			Color(col.r, col.g, col.b, alpha), 3.0 * s)

# Soft neon outline around the solid barrier rect.
func _draw_barrier_glow(base: Vector2, hw: float, hh: float) -> void:
	var col := Color.from_string("#" + str(obstacle_type.color), Color(1, 0.13, 0.33))
	col = col.lerp(_zone_accent(), 0.3)
	var r := Rect2(base.x - hw, base.y - hh, hw * 2.0, hh)
	draw_rect(r, Color(col.r, col.g, col.b, 0.85), false, 4.0)

# Zone-keyed murk (deep color at the bottom of the hole) and rim glow.
const PIT_MURK := [
	Color(0.02, 0.03, 0.05),  # 1 city — black void / open manhole
	Color(0.05, 0.03, 0.0),   # 2 transit — dark track gap
	Color(0.02, 0.10, 0.03),  # 3 sewer — green murk below
	Color(0.02, 0.05, 0.12),  # 4 corporate — maintenance shaft
	Color(0.04, 0.02, 0.08),  # 5 rooftop — open void, city far below
]
const PIT_RIM := [
	Color(0.0, 0.92, 1.0),    # 1 cyan
	Color(1.0, 0.7, 0.1),     # 2 amber
	Color(0.3, 1.0, 0.3),     # 3 green
	Color(0.4, 0.7, 1.0),     # 4 blue
	Color(0.85, 0.5, 1.0),    # 5 purple
]

# A hole punched across the lanes — fall in unless you're on the solid path
# (safe lane), or you jump/jet over it. The opening recedes UPWARD (away toward
# the far edge), with a bright near lip and a dark shaft suggesting real depth.
func _draw_wall_gap(base: Vector2, hw: float, hh: float, s: float) -> void:
	var zi: int = clampi(zone - 1, 0, PIT_MURK.size() - 1)
	var murk: Color = PIT_MURK[zi]
	var rim: Color = PIT_RIM[zi]
	var pulse: float = 0.6 + 0.4 * sin(t_anim * 6.0)
	var lx: float = base.x - hw
	var rx: float = base.x + hw
	# The hole opening sits on the ground: near lip at base.y, far lip up the screen.
	var depth: float = hh * 0.85
	var far_y: float = base.y - depth
	var lane_w: float = hw * 2.0 / 3.0
	var lane_offsets := [-lane_w, 0.0, lane_w]
	var path_cx: float = base.x + lane_offsets[safe_lane]
	var path_lx: float = path_cx - lane_w * 0.5
	var path_rx: float = path_cx + lane_w * 0.5

	# --- HOLE SECTIONS (everything except the safe path) ---
	for seg in [[lx, path_lx], [path_rx, rx]]:
		var sx: float = seg[0]; var ex: float = seg[1]
		if ex - sx < 2.0:
			continue
		# Cavity: dark fill, slightly inset at the far edge to fake perspective depth.
		var inset: float = (ex - sx) * 0.10
		var cavity := PackedVector2Array([
			Vector2(sx, base.y), Vector2(ex, base.y),
			Vector2(ex - inset, far_y), Vector2(sx + inset, far_y),
		])
		draw_colored_polygon(cavity, Color(murk.r, murk.g, murk.b, 1.0))
		# Far inner wall: the vertical face you see when looking into a pit.
		# Stacked bands from the far lip downward — concrete-toned at the lit
		# lip, falling off into the murk. Band edges track the trapezoid taper
		# so the wall stays inside the opening.
		var wall_lit := Color(
			lerpf(0.20, murk.r, 0.45), lerpf(0.21, murk.g, 0.45),
			lerpf(0.24, murk.b, 0.45))
		var wall_h: float = depth * 0.45
		var bands: int = 5
		for b in range(bands):
			var f0: float = float(b) / float(bands)
			var f1: float = float(b + 1) / float(bands)
			# taper: at far_y the edges are inset; they relax toward the lips
			var tx0: float = inset * (1.0 - f0 * wall_h / depth)
			var tx1: float = inset * (1.0 - f1 * wall_h / depth)
			var tone := wall_lit.lerp(Color(murk.r * 0.4, murk.g * 0.4, murk.b * 0.4), f1)
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx + tx0, far_y + wall_h * f0),
				Vector2(ex - tx0, far_y + wall_h * f0),
				Vector2(ex - tx1, far_y + wall_h * f1),
				Vector2(sx + tx1, far_y + wall_h * f1),
			]), tone)
		# Striations: exposed strata / brick courses on the far wall.
		for si in range(2):
			var sy: float = far_y + wall_h * (0.30 + 0.35 * float(si))
			draw_line(Vector2(sx + inset * 0.6, sy), Vector2(ex - inset * 0.6, sy),
					Color(0.0, 0.0, 0.0, 0.35), 2.0 * s)
		# Below the wall: bottom falls to black (deepest at the near lip).
		var floor0: float = far_y + wall_h
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx, floor0), Vector2(ex, floor0),
			Vector2(ex, base.y), Vector2(sx, base.y),
		]), Color(0.0, 0.0, 0.0, 0.72))
		# Interior shadow tucked under the near lip — the overhang you'd fall past.
		draw_line(Vector2(sx, base.y - 3.0 * s), Vector2(ex, base.y - 3.0 * s),
				Color(0.0, 0.0, 0.0, 0.85), 6.0 * s)
		# Faint zone glow pooling on the wall base (light caught in the shaft).
		draw_line(Vector2(sx + inset * 0.5, floor0), Vector2(ex - inset * 0.5, floor0),
				Color(rim.r, rim.g, rim.b, 0.12 * pulse), 8.0 * s)
		# Zone murk glow rising from the bottom (e.g. green sewer light).
		draw_line(Vector2(sx + inset, far_y), Vector2(ex - inset, far_y),
				Color(rim.r, rim.g, rim.b, 0.30 * pulse), 4.0 * s)
		# Bright near lip — the edge you'd trip over.
		draw_line(Vector2(sx, base.y), Vector2(ex, base.y),
				Color(rim.r, rim.g, rim.b, 0.95 * pulse), maxf(3.0, 5.0 * s))
		# Hazard chevrons on the lip warning DO-NOT-ENTER.
		var stripes := int((ex - sx) / (26.0 * s)) + 1
		for k in range(stripes):
			var hx: float = sx + (ex - sx) * float(k) / float(stripes)
			draw_line(Vector2(hx, base.y), Vector2(hx + 10.0*s, base.y - 12.0*s),
					Color(rim.r, rim.g, rim.b, 0.5 * pulse), 2.0 * s)

	# --- SAFE PATH: springboard that auto-launches the player over the gap ---
	# Real ramp art — same texture as the standalone springboard obstacle
	# (John's 7/20 solution; swapped in here 7/30, the last neon-coil holdout).
	var path_col := Color(0.0, 1.0, 0.55)
	var spring_hw: float = lane_w * 0.42
	if not _springboard_checked:
		_springboard_checked = true
		if ResourceLoader.exists("res://assets/sprites/obstacles/springboard.png"):
			_springboard_tex = load("res://assets/sprites/obstacles/springboard.png")
	var pad_top: float = base.y - depth * 0.5
	if _springboard_tex:
		var stw: float = float(_springboard_tex.get_width())
		var sth: float = float(_springboard_tex.get_height())
		var bw: float = spring_hw * 2.4
		var bh: float = bw * sth / stw
		pad_top = base.y - bh
		draw_texture_rect(_springboard_tex,
			Rect2(path_cx - bw * 0.5, base.y - bh, bw, bh), false)
	else:
		# Fallback (art missing): simple neon pad so the safe lane still reads.
		draw_rect(Rect2(path_cx - spring_hw, base.y - 12.0 * s, spring_hw * 2.0, 12.0 * s),
			Color(path_col.r, path_col.g, path_col.b, 0.95))
	# Upward chevrons above the board — the "bounce me" telegraph.
	for ai in range(3):
		var ay: float = pad_top - (14.0 + float(ai) * 12.0) * s
		var aw: float = spring_hw * (0.7 - float(ai) * 0.18)
		var alpha: float = (0.9 - float(ai) * 0.25) * pulse
		draw_line(Vector2(path_cx - aw, ay + 9.0 * s), Vector2(path_cx, ay),
			Color(path_col.r, path_col.g, path_col.b, alpha), 3.0 * s)
		draw_line(Vector2(path_cx + aw, ay + 9.0 * s), Vector2(path_cx, ay),
			Color(path_col.r, path_col.g, path_col.b, alpha), 3.0 * s)
