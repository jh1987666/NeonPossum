extends Node2D

const Perspective = preload("res://scripts/perspective.gd")
const ObstacleScript = preload("res://scripts/obstacle.gd")   # shadow_tex()

signal activated(gate_type: String)

const LANE_X := [270.0, 540.0, 810.0]
const DESPAWN_Y := 2100.0
const COLLECT_RADIUS := 100.0

# Rotating "?" marker (John 2026-07-30): one identical mystery symbol for
# EVERY powerup gate — floating, bobbing, neon glow. Frames cut from his
# Gates video → assets/sprites/gates/q_01..12. The source video sways rather
# than doing a full 360, so the anim ping-pongs to hide the loop seam.
# Powerup identity stays on the text label for now (labels retired later).
static var _q_frames: Array = []
static var _q_glow: GradientTexture2D = null

static func _load_q() -> void:
	if not _q_frames.is_empty():
		return
	for i in range(1, 13):
		var p := "res://assets/sprites/gates/q_%02d.png" % i
		if ResourceLoader.exists(p):
			_q_frames.append(load(p))
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.85, 0.25, 0.55), Color(1.0, 0.8, 0.2, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	_q_glow = GradientTexture2D.new()
	_q_glow.gradient = g
	_q_glow.fill = GradientTexture2D.FILL_RADIAL
	_q_glow.fill_from = Vector2(0.5, 0.5)
	_q_glow.fill_to = Vector2(0.5, 0.0)
	_q_glow.width = 256
	_q_glow.height = 256

var gate_type: String = "ball"
var speed: float = 600.0
var triggered: bool = false
var gate_w: float = 180.0
var gate_h: float = 400.0
var gate_color: Color = Color.WHITE
var t_anim: float = 0.0

@onready var visual: Node2D = $Visual
@onready var body: ColorRect = $Visual/Body
@onready var label: Label = $Visual/Label

func setup(t: Dictionary, lane: int, spd: float, gate_cfg: Dictionary) -> void:
	_load_q()
	gate_type = t.id
	speed = spd
	position = Vector2(LANE_X[lane], -100.0)
	gate_w = float(gate_cfg.width)
	gate_h = float(gate_cfg.height)
	gate_color = Color.from_string("#" + t.color, Color.WHITE)
	body.visible = false   # drawn procedurally as a neon portal now
	label.text = t.id.to_upper()
	label.position = Vector2(-gate_w * 0.5, -gate_h - 50.0)
	label.size = Vector2(gate_w, 40)
	label.add_theme_color_override("font_color", gate_color)

func _process(delta: float) -> void:
	if triggered:
		return
	t_anim += delta
	var main: Node = get_parent().get_parent()
	var spd: float = main.get_speed() if main and main.has_method("get_speed") else speed
	position.y += spd * delta
	var pp: float = Perspective.progress(position.y)
	visual.global_position = Vector2(Perspective.converge_x(position.x, pp), Perspective.screen_y(pp))
	var gsc: float = Perspective.depth_scale(pp)
	visual.scale = Vector2(gsc, gsc)
	queue_redraw()

	if main.state == 1:
		var player_pos: Vector2 = main.player.position
		# Speed-scaled lead, same reason as gem.gd: exact-contact triggers read
		# late against the perspective-projected visuals.
		if position.distance_to(player_pos) < COLLECT_RADIUS + spd * 0.06:
			triggered = true
			emit_signal("activated", gate_type)
			_play_flash()
			return

	if position.y > DESPAWN_Y:
		queue_free()

func _draw() -> void:
	if not visual:
		return
	var s: float = visual.scale.x
	var base: Vector2 = visual.position           # ground-center at this depth
	var w: float = gate_w * s
	var h: float = gate_h * s
	var col := gate_color
	var pulse: float = 0.6 + 0.4 * sin(t_anim * 6.0)

	# ground-contact shadow — soft blob shared with obstacles (the old hard
	# draw_circle edge read as a black decal — John 2026-07-27)
	draw_set_transform(base, 0.0, Vector2(w * 0.6 / 64.0, w * 0.18 / 64.0))
	draw_texture_rect(ObstacleScript.shadow_tex(),
		Rect2(-64.0, -64.0, 128.0, 128.0), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not _q_frames.is_empty():
		# Floating rotating "?" — identical for every powerup (mystery-box
		# read). Ping-pong through the sway frames; bob + pulsing gold halo.
		var n: int = _q_frames.size()
		# 9 fps, was 14 — John 7/30: "spins slightly too fast".
		var idx: int = int(t_anim * 9.0) % (2 * n - 2)
		if idx >= n:
			idx = 2 * n - 2 - idx
		var tex: Texture2D = _q_frames[idx]
		var qh: float = h * 0.85
		var qw: float = qh * float(tex.get_width()) / float(tex.get_height())
		var bob: float = sin(t_anim * 2.4) * 10.0 * s
		var cy: float = base.y - h * 0.55 + bob
		var gr: float = qw * (1.25 + 0.10 * pulse)
		draw_texture_rect(_q_glow, Rect2(base.x - gr, cy - gr, gr * 2.0, gr * 2.0),
			false, Color(1, 1, 1, 0.30 + 0.30 * pulse))
		draw_texture_rect(tex, Rect2(base.x - qw * 0.5, cy - qh * 0.5, qw, qh), false)
		return
	# fallback (frames missing): the old neon portal
	var lft: float = base.x - w * 0.5
	var rgt: float = base.x + w * 0.5
	var top: float = base.y - h
	# translucent energy field with vertical scan lines
	draw_rect(Rect2(lft, top, w, h), Color(col.r, col.g, col.b, 0.12 * pulse))
	var rungs := 7
	for i in range(rungs):
		var fy: float = fmod(t_anim * 0.4 + float(i) / float(rungs), 1.0)
		var y: float = top + fy * h
		draw_line(Vector2(lft, y), Vector2(rgt, y), Color(col.r, col.g, col.b, 0.18 * pulse), 2.0 * s)
	# neon frame: glow then bright core on posts + top bar
	var glow := Color(col.r, col.g, col.b, 0.35 * pulse)
	var core := Color(col.r, col.g, col.b, 0.95)
	for pass_w in [16.0 * s, 6.0 * s]:
		var c: Color = glow if pass_w > 9.0 * s else core
		draw_line(Vector2(lft, base.y), Vector2(lft, top), c, pass_w)   # left post
		draw_line(Vector2(rgt, base.y), Vector2(rgt, top), c, pass_w)   # right post
		draw_line(Vector2(lft, top), Vector2(rgt, top), c, pass_w)      # top bar
	# emitter caps
	for cx in [lft, rgt]:
		draw_circle(Vector2(cx, top), 9.0 * s, core)
		draw_circle(Vector2(cx, top), 4.0 * s, Color(1, 1, 1, 0.9))

func _play_flash() -> void:
	var tween := create_tween()
	tween.tween_property(body, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)
