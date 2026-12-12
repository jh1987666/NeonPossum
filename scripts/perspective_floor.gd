extends Node2D

const Perspective = preload("res://scripts/perspective.gd")
const LOGO = preload("res://assets/sprites/ui/menu_logo_t.png")

# Synthwave 3D track: gradient sky + sun, a receding road with scrolling grid +
# lane dashes, and PARALLAX SIDE BUILDINGS carrying neon signs (some the Neon
# Possum logo). Purely visual — sells depth, speed and place.

const RUNG_COUNT: int = 22
const SCROLL_K: float = 0.00020

# Building system: discrete neon storefronts that scroll up the sides of the
# track from the horizon, recycling once they pass the camera.
const BUILDS_PER_SIDE: int = 5       # few LONG walls read as buildings; many short ones read as a fence of cards
const BUILD_SPAN: float = 1600.0     # world-Y distance over which they recycle

var phase: float = 0.0
var builds: Array = []               # {wy, side, w, h, base, sign, hue, tex_pick}
var _rng := RandomNumberGenerator.new()

# --- Studio-look env art (docs/STUDIO_LOOK_PLAYBOOK.md) ---
# Painted per-zone textures dropped in assets/env/zone<N>/. Missing files fall
# back to the procedural drawing below, so art is optional per zone forever.
var _env_sky: Texture2D = null       # static horizon plate (1080x620, vanishing-point view)
var _env_facades: Array = []         # facade_01.png.. used by the side-building billboards
var _env_road: Texture2D = null      # tileable wet-asphalt square, scrolled in perspective
var _road_dist: float = 0.0          # accumulated world distance driving road scroll
var suppress_buildings: bool = false # true while the Env3D layer owns the buildings

func _load_env_art(zone: int) -> void:
	_env_sky = null
	_env_facades = []
	_env_road = null
	var dir := "res://assets/env/zone%d/" % zone
	if ResourceLoader.exists(dir + "sky.png"):
		_env_sky = load(dir + "sky.png")
	if ResourceLoader.exists(dir + "road.png"):
		_env_road = load(dir + "road.png")
	for i in range(1, 17):
		var p := dir + "facade_%02d.png" % i
		if ResourceLoader.exists(p):
			_env_facades.append(load(p))

# Wet-asphalt reflective flecks scattered on the road, scrolling toward the
# camera to give the ground real texture and speed (instead of a flat color).
var flecks: Array = []               # {xf (-1..1 across track), poff, sz}
var far_phase: float = 0.0           # slow parallax for the distant skyline

# Zone palette — each entry: [sky_top, sky_bot, road, grid, curb]
const ZONE_PALETTES := [
	[Color(0.04,0.024,0.09,1), Color(0.31,0.07,0.44,1), Color(0.09,0.075,0.16,1), Color(0.0,0.92,1.0,1),  Color(1.0,0.16,0.67,1)],  # 1 Neon City
	[Color(0.03,0.02,0.03,1),  Color(0.12,0.08,0.02,1), Color(0.07,0.06,0.05,1),  Color(1.0,0.75,0.0,1),  Color(1.0,0.55,0.0,1)],  # 2 Transit
	[Color(0.02,0.04,0.06,1),  Color(0.05,0.22,0.24,1), Color(0.06,0.08,0.10,1),  Color(0.0,0.9,0.85,1),  Color(1.0,0.25,0.6,1)],  # 3 Steel Canyon (teal+pink, canon 7/18; old sewer-green in git)
	[Color(0.03,0.04,0.12,1),  Color(0.04,0.12,0.40,1), Color(0.07,0.08,0.18,1),  Color(0.3,0.7,1.0,1),   Color(0.5,0.8,1.0,1)],   # 4 Corporate
	[Color(0.07,0.08,0.20,1),  Color(0.28,0.18,0.52,1), Color(0.12,0.10,0.20,1),  Color(0.8,0.5,1.0,1),   Color(1.0,0.4,0.8,1)],   # 5 Rooftop
]

var _pal_from: Array = []
var _pal_to:   Array = []
var _pal_t:    float = 1.0      # 1.0 = fully arrived, 0.0 = transition start
const PAL_SPEED: float = 0.5    # palette fully blends in 2 seconds
var _current_zone: int = 1

func set_zone(z: int) -> void:
	var idx: int = clampi(z - 1, 0, ZONE_PALETTES.size() - 1)
	_pal_from = _current_pal()
	_pal_to = ZONE_PALETTES[idx]
	_pal_t = 0.0
	_current_zone = z
	_load_env_art(z)

func reset_zone() -> void:
	_pal_from = ZONE_PALETTES[0]
	_pal_to   = ZONE_PALETTES[0]
	_pal_t    = 1.0
	_current_zone = 1
	_load_env_art(1)

func _current_pal() -> Array:
	if _pal_from.is_empty() or _pal_to.is_empty():
		return ZONE_PALETTES[0]
	var result: Array = []
	for i in range(5):
		result.append(_pal_from[i].lerp(_pal_to[i], _pal_t))
	return result

func _pal_color(idx: int) -> Color:
	if _pal_from.is_empty() or _pal_to.is_empty():
		return ZONE_PALETTES[0][idx]
	return _pal_from[idx].lerp(_pal_to[idx], _pal_t)

# Palette of neon facade hues.
const NEON := [
	Color(1.0, 0.16, 0.67),   # magenta
	Color(0.0, 0.92, 1.0),    # cyan
	Color(0.6, 0.2, 1.0),     # purple
	Color(1.0, 0.55, 0.0),    # amber
	Color(0.2, 1.0, 0.5),     # green
]

func _ready() -> void:
	z_index = 0
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # road tile scrolls past 0..1 UVs
	_rng.seed = 1337
	_pal_from = ZONE_PALETTES[0]
	_pal_to   = ZONE_PALETTES[0]
	_pal_t    = 1.0
	_load_env_art(1)
	_init_builds()
	_init_flecks()
	_init_puddles()

func _init_flecks() -> void:
	flecks.clear()
	for i in range(72):
		flecks.append({
			"xf": _rng.randf_range(-0.96, 0.96),
			"poff": _rng.randf(),
			"sz": _rng.randf_range(0.7, 2.2),
		})

func _init_builds() -> void:
	builds.clear()
	for side in [-1, 1]:
		for i in range(BUILDS_PER_SIDE):
			var wy: float = Perspective.SPAWN_WY + BUILD_SPAN * float(i) / float(BUILDS_PER_SIDE)
			builds.append(_make_build(side, wy))

const ZONE_NEON := [
	[],  # unused (index 0)
	[],  # zone 1: use base NEON array
	[Color(1.0,0.55,0.0), Color(1.0,0.75,0.2), Color(0.9,0.40,0.0)],   # 2 amber
	[Color(0.0,0.9,0.85), Color(1.0,0.3,0.65), Color(0.2,0.7,0.8)],    # 3 teal+pink (Steel Canyon)
	[Color(0.3,0.7,1.0),  Color(0.5,0.8,1.0),  Color(0.1,0.5,1.0)],    # 4 blue
	[Color(0.8,0.5,1.0),  Color(1.0,0.4,0.8),  Color(0.6,0.3,1.0)],    # 5 purple
]

func _make_build(side: int, wy: float) -> Dictionary:
	var pool: Array = ZONE_NEON[_current_zone] if _current_zone >= 2 else NEON
	var hue: Color = pool[_rng.randi() % pool.size()]
	return {
		"wy": wy,
		"side": side,
		"w": _rng.randf_range(360.0, 560.0),
		"h": _rng.randf_range(560.0, 880.0),
		"hue": hue,
		"sign": _rng.randi() % 5,
		"tex_pick": _rng.randi(),   # stable facade choice when env art is present
		# world length of the wall segment along the street; just under the spawn
		# spacing (BUILD_SPAN/BUILDS_PER_SIDE = 320) so the canyon reads continuous
		# with occasional thin alley gaps.
		"len": _rng.randf_range(300.0, 318.0),
	}

func _process(delta: float) -> void:
	if _pal_t < 1.0:
		_pal_t = minf(_pal_t + PAL_SPEED * delta, 1.0)
	var spd: float = 600.0
	var main: Node = get_parent()
	if main and main.has_method("get_speed"):
		spd = main.get_speed()
	phase = fmod(phase + spd * delta * SCROLL_K, 1.0)
	far_phase = fmod(far_phase + spd * delta * SCROLL_K * 0.18, 1.0)
	_road_dist += spd * delta   # world units; drives the perspective road texture
	# Scroll buildings toward the camera; recycle past the player plane.
	for b in builds:
		b.wy += spd * delta
		if b.wy > Perspective.PLAYER_WY + 250.0:
			var fresh := _make_build(b.side, b.wy - BUILD_SPAN)
			b.wy = fresh.wy
			b.w = fresh.w
			b.h = fresh.h
			b.hue = fresh.hue
			b.sign = fresh.sign
			b.tex_pick = fresh.tex_pick
			b.len = fresh.len
	queue_redraw()

func _draw() -> void:
	var hz: float = Perspective.HORIZON_Y
	var vx: float = Perspective.VANISH_X
	var vanish := Vector2(vx, hz)

	if _env_sky:
		# --- painted horizon plate (STATIC on purpose: it's a vanishing-point
		# view, so its center must stay glued to where the lanes converge;
		# forward motion is sold by the walls, not by sliding the plate).
		# Drawn at the texture's own aspect so a taller plate reaches BELOW the
		# horizon line — ground poly, road and walls cover its center, while its
		# building content fills the upper side corners with city instead of void.
		var plate_h: float = 1080.0 * float(_env_sky.get_height()) / float(_env_sky.get_width())
		draw_texture_rect(_env_sky, Rect2(0.0, 0.0, 1080.0, maxf(plate_h, hz)), false)
	else:
		# --- sky gradient (top dark -> horizon color, zone-aware) ---
		var sky_top: Color = _pal_color(0)
		var sky_bot: Color = _pal_color(1)
		var bands := 32
		for i in range(bands):
			var t := float(i) / float(bands)
			var y0 := hz * t
			var y1 := hz * (t + 1.0 / bands)
			var c := sky_top.lerp(sky_bot, t * t)
			draw_rect(Rect2(0.0, y0, 1080.0, y1 - y0 + 1.0), c)

		# --- sun glow ---
		draw_circle(Vector2(vx, hz - 80.0), 150.0, Color(1.0, 0.35, 0.63, 0.28))
		draw_circle(Vector2(vx, hz - 80.0), 95.0, Color(1.0, 0.47, 0.71, 0.5))

		# --- distant parallax skyline (two layers, scrolling slowly, zone-tinted) ---
		var sky_tint: Color = _pal_color(1)
		var rim_tint: Color = _pal_color(3)
		# Far layer: dark silhouettes, barely moving.
		var off_far: int = int(far_phase * 108.0)
		var bx := -108
		while bx < 1080:
			var seed: int = absi(bx + off_far)
			var bh := 26 + (seed * 37) % 70
			var bw := 40 + (seed * 13) % 34
			draw_rect(Rect2(bx - off_far, hz - bh, bw, bh),
				Color(sky_tint.r * 0.35, sky_tint.g * 0.35, sky_tint.b * 0.45, 0.9))
			bx += 58
		# Mid layer: taller towers with a few lit windows + rim-lit tops.
		var off_mid: int = int(far_phase * 220.0)
		bx = -90
		while bx < 1080:
			var seed2: int = absi(bx * 3 + off_mid)
			var bh2 := 60 + (seed2 * 29) % 150
			var bw2 := 54 + (seed2 * 17) % 40
			var rx: float = float(bx) - float(off_mid % 64)
			draw_rect(Rect2(rx, hz - bh2, bw2, bh2), Color(0.05, 0.05, 0.11, 1.0))
			# rim-lit roofline
			draw_line(Vector2(rx, hz - bh2), Vector2(rx + bw2, hz - bh2),
				Color(rim_tint.r, rim_tint.g, rim_tint.b, 0.5), 2.0)
			# scattered lit windows
			for wi in range(3):
				if (seed2 + wi * 7) % 3 == 0:
					var wx: float = rx + 8 + wi * (bw2 / 3.0)
					draw_rect(Rect2(wx, hz - bh2 + 12 + (wi * 13) % (bh2 - 16), 6, 8),
						Color(rim_tint.r, rim_tint.g, rim_tint.b, 0.6))
			bx += 78

	# --- ground plane (zone-aware color) ---
	# Skipped when a sky plate exists: the plate's own street/sidewalk content
	# fills the area beside the road; this flat triangle would paint over it.
	if not _env_sky:
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, 1920.0), Vector2(1080.0, 1920.0), vanish
		]), _pal_color(2))

	# --- side buildings (far -> near so nearer ones overlap) ---
	# When Env3D owns the buildings the billboards stay off, but `ordered` is
	# still built: the wet reflections keyed to building hues keep animating.
	var ordered := builds.duplicate()
	ordered.sort_custom(func(a, b): return a.wy < b.wy)
	if not suppress_buildings:
		for b in ordered:
			_draw_building(b)

	# --- asphalt strip just inside the curbs (a touch lighter than ground) ---
	_draw_road_fill(vanish)

	# --- studio look: perspective-mapped wet-asphalt texture (road.png) ---
	if _env_road:
		_draw_road_texture_plate()
		# painted street furniture (Sign Pass lever 4): zebra crosswalk bands
		# rolling past on the same world scroll as the road surface
		_draw_crosswalks()
		# Sidewalks bridge the gap between the road edges and the building
		# bases (same texture, darkened, same scroll — reads as curbside
		# concrete moving with the world instead of a void).
		_draw_sidewalks()

	# --- horizon haze: translucent gradient over the far road AND far wall
	# slices, blending them toward the sky tint. Vertex-color fades on the
	# geometry can only darken; this actually fogs toward a color, which is
	# what makes distance read (John's v3 "still flat" note). ---
	if _env_road or _env_sky:
		_draw_horizon_haze()

	# --- scrolling wet-asphalt texture (flecks + sheen) for ground depth ---
	_draw_road_texture()

	# --- wet-road neon reflections (subtle smears below the buildings) ---
	_draw_wet_reflections(ordered)
	# --- puddle streaks (Sign Pass lever 4): the inspo mirrors its pink/cyan
	# signs in road puddles — long low-alpha neon smears fixed to the surface
	_draw_puddle_streaks()

	# With painted env art the synthwave grid clashes (reads as Tron stairs
	# between photoreal buildings) — dim the stylized road overlays so the
	# surface reads as wet asphalt. Wet flecks/reflections stay full strength.
	# 0.35→0.18 (Sign Pass): with real signs + painted road marks carrying the
	# scene, even dimmed synthwave overlays read as Tron. Lane dashes and the
	# jump line keep full strength — they're gameplay, not dressing.
	var dim: float = 0.18 if not _env_facades.is_empty() else 1.0

	# --- lane channel tints so WHICH lane is obvious ---
	var chans := [
		[Perspective.TRACK_LEFT, Perspective.DIV_LEFT],
		[Perspective.DIV_LEFT, Perspective.DIV_RIGHT],
		[Perspective.DIV_RIGHT, Perspective.TRACK_RIGHT],
	]
	for ci in range(chans.size()):
		var tint := Color(0.20, 0.10, 0.32, 0.20 * dim) if ci == 1 else Color(0.10, 0.20, 0.32, 0.13 * dim)
		draw_colored_polygon(PackedVector2Array([
			Vector2(chans[ci][0], 1920.0), Vector2(chans[ci][1], 1920.0), vanish
		]), tint)

	# --- grid rungs (scrolling transverse lines, zone-aware color) ---
	var grid_col: Color = _pal_color(3)
	for i in range(RUNG_COUNT):
		var p: float = fmod(phase + float(i) / float(RUNG_COUNT), 1.0)
		if p <= 0.015:
			continue
		var y: float = Perspective.screen_y(p)
		var lx: float = Perspective.converge_x(Perspective.TRACK_LEFT, p)
		var rx: float = Perspective.converge_x(Perspective.TRACK_RIGHT, p)
		var a: float = clampf(0.16 + 0.55 * p, 0.0, 0.8) * dim
		draw_line(Vector2(lx, y), Vector2(rx, y), Color(grid_col.r, grid_col.g, grid_col.b, a), 1.0 + 6.0 * p)

	# --- bright curbs at the outer track edges (zone-aware color) ---
	var curb_col: Color = _pal_color(4)
	for ex in [Perspective.TRACK_LEFT, Perspective.TRACK_RIGHT]:
		draw_line(vanish, Vector2(ex, 1920.0), Color(curb_col.r, curb_col.g, curb_col.b, 0.85 * maxf(dim, 0.38)), 4.0)
	# --- painted yellow edge line just inside each curb (Sign Pass 2, 7/27:
	# frame_0001 breaks the all-neon palette with road-paint yellow; the neon
	# curb keeps the identity, this reads as municipal paint beside it) ---
	var paint := Color(0.95, 0.78, 0.22, 0.50 * maxf(dim, 0.38))
	draw_line(vanish, Vector2(Perspective.TRACK_LEFT + 16.0, 1920.0), paint, 3.0)
	draw_line(vanish, Vector2(Perspective.TRACK_RIGHT - 16.0, 1920.0), paint, 3.0)
	# --- dashed lane dividers (scrolling) ---
	for ex in [Perspective.DIV_LEFT, Perspective.DIV_RIGHT]:
		_draw_lane_dashes(ex)

	# --- "jump-ready" timing line near the player ---
	var jp := 0.82
	var jy: float = Perspective.screen_y(jp)
	var jl: float = Perspective.converge_x(Perspective.TRACK_LEFT, jp)
	var jr: float = Perspective.converge_x(Perspective.TRACK_RIGHT, jp)
	draw_line(Vector2(jl, jy), Vector2(jr, jy), Color(1.0, 0.86, 0.24, 0.55), 4.0)

# Zebra crosswalk rolling past every CW_CYCLE world units (lever 4). Bars are
# longitudinal white slabs spanning the track, drawn under flecks/reflections
# so the wet sheen sits ON the paint. Alpha fades in with distance like the
# grid rungs so it never pops at the horizon.
const CW_CYCLE: float = 2600.0        # world units between crossings
const CW_DEPTH: float = 150.0         # crossing depth in world units
const CW_BARS: int = 8
func _draw_crosswalks() -> void:
	var span: float = Perspective.PLAYER_WY - Perspective.SPAWN_WY   # 1600
	var base: float = fmod(_road_dist, CW_CYCLE) / span
	var k: int = 0
	while true:
		var pc: float = base + float(k) * (CW_CYCLE / span)
		k += 1
		if pc > 1.34:
			break
		var dp: float = (CW_DEPTH / span) * 0.5
		var p0: float = pc - dp
		var p1: float = pc + dp
		if p1 <= 0.03:
			continue
		p0 = maxf(p0, 0.02)
		var y0: float = Perspective.screen_y(p0)
		var y1: float = Perspective.screen_y(p1)
		var a: float = clampf(0.06 + 0.40 * pc, 0.0, 0.46)
		for bi in range(CW_BARS):
			var f0: float = (float(bi) + 0.18) / float(CW_BARS)
			var f1: float = (float(bi) + 0.82) / float(CW_BARS)
			var bx0: float = lerpf(Perspective.TRACK_LEFT, Perspective.TRACK_RIGHT, f0)
			var bx1: float = lerpf(Perspective.TRACK_LEFT, Perspective.TRACK_RIGHT, f1)
			draw_colored_polygon(PackedVector2Array([
				Vector2(Perspective.converge_x(bx0, p0), y0),
				Vector2(Perspective.converge_x(bx1, p0), y0),
				Vector2(Perspective.converge_x(bx1, p1), y1),
				Vector2(Perspective.converge_x(bx0, p1), y1),
			]), Color(0.82, 0.85, 0.92, a))

# Neon puddle streaks fixed to the road surface (lever 4): long vertical
# smears in the sign palette's pink/cyan, scrolling with the world — the
# fake mirror of the sign layer overhead.
var _puddles: Array = []             # {xf, poff, hue, lf, wf}
func _init_puddles() -> void:
	_puddles.clear()
	var pr := RandomNumberGenerator.new()
	pr.seed = 777
	for i in range(14):
		_puddles.append({
			"xf": pr.randf_range(-1.0, 1.0),
			"poff": pr.randf(),
			"hue": NEON[0] if pr.randf() < 0.45 else (NEON[1] if pr.randf() < 0.75 else NEON[2]),
			"lf": pr.randf_range(0.7, 1.5),
			"wf": pr.randf_range(0.6, 1.4),
		})

func _draw_puddle_streaks() -> void:
	for pd in _puddles:
		var p: float = fmod(pd.poff + phase, 1.0)
		if p <= 0.08:
			continue
		var sc: float = Perspective.depth_scale(p)
		var base_x: float = 540.0 + pd.xf * 350.0
		var sx: float = Perspective.converge_x(base_x, p)
		var sy: float = Perspective.screen_y(p)
		var hue: Color = pd.hue
		var ln: float = 260.0 * sc * pd.lf
		var w: float = 14.0 * sc * pd.wf
		var a: float = clampf(p * 1.1, 0.10, 0.55)
		# soft body + brighter core, both tapering toward the camera
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx - w, sy), Vector2(sx + w, sy), Vector2(sx, sy + ln),
		]), Color(hue.r, hue.g, hue.b, 0.11 * a))
		draw_line(Vector2(sx, sy), Vector2(sx, sy + ln * 0.75),
			Color(hue.r, hue.g, hue.b, 0.18 * a), maxf(1.0, 4.0 * sc))

# Faint vertical neon smears on the wet asphalt, mirroring each building's hue
# down toward the camera. Kept very low alpha so it reads as a sheen, not paint.
func _draw_wet_reflections(ordered: Array) -> void:
	for b in ordered:
		var p: float = Perspective.progress(b.wy + b.get("len", 0.0) * 0.5)
		if p <= 0.05 or p >= 1.05:
			continue
		var sc: float = Perspective.depth_scale(p)
		var sy: float = Perspective.screen_y(p)
		var edge: float = Perspective.TRACK_LEFT if b.side < 0 else Perspective.TRACK_RIGHT
		var inner_x: float = Perspective.converge_x(edge, p)
		var fade: float = clampf(p * 1.3, 0.05, 0.7)
		var refl_len: float = 150.0 * sc
		var w: float = 34.0 * sc
		# tapering smear pointing toward the camera (downward on screen)
		var hue: Color = b.hue
		draw_colored_polygon(PackedVector2Array([
			Vector2(inner_x - w, sy), Vector2(inner_x + w, sy),
			Vector2(inner_x, sy + refl_len),
		]), Color(hue.r, hue.g, hue.b, 0.10 * fade))
		# brighter thin core
		draw_line(Vector2(inner_x, sy), Vector2(inner_x, sy + refl_len * 0.8),
			Color(hue.r, hue.g, hue.b, 0.16 * fade), maxf(1.0, 3.0 * sc))

# Scrolling reflective flecks + sheen streaks on the asphalt. Sells texture,
# wetness and speed so the ground doesn't read as a flat painted triangle.
func _draw_road_texture() -> void:
	var rim: Color = _pal_color(3)
	var curb: Color = _pal_color(4)
	# Scrolling transverse asphalt panels — alternating tone bands give the road
	# a tiled, physical surface instead of a flat gradient. Redundant when the
	# real road.png texture is doing that job.
	for i in range(0 if _env_road == null else RUNG_COUNT, RUNG_COUNT):
		var pp: float = fmod(phase + float(i) / float(RUNG_COUNT), 1.0)
		if pp <= 0.02:
			continue
		if i % 2 == 0:
			var y0: float = Perspective.screen_y(pp)
			var pp2: float = clampf(pp + 1.0 / float(RUNG_COUNT), 0.0, 1.0)
			var y1: float = Perspective.screen_y(pp2)
			var lx0: float = Perspective.converge_x(Perspective.TRACK_LEFT, pp)
			var rx0: float = Perspective.converge_x(Perspective.TRACK_RIGHT, pp)
			var lx1: float = Perspective.converge_x(Perspective.TRACK_LEFT, pp2)
			var rx1: float = Perspective.converge_x(Perspective.TRACK_RIGHT, pp2)
			draw_colored_polygon(PackedVector2Array([
				Vector2(lx0, y0), Vector2(rx0, y0), Vector2(rx1, y1), Vector2(lx1, y1)]),
				Color(curb.r, curb.g, curb.b, 0.05))
	# Reflective wet flecks scattered across the surface.
	for f in flecks:
		var p: float = fmod(f.poff + phase * 2.3, 1.0)
		if p <= 0.06 or p >= 1.0:
			continue
		var base_x: float = 540.0 + f.xf * 360.0
		var sx: float = Perspective.converge_x(base_x, p)
		var sy: float = Perspective.screen_y(p)
		var sc: float = Perspective.depth_scale(p)
		var a: float = clampf(p * 0.7, 0.06, 0.55)
		var r: float = maxf(1.0, 3.0 * sc * f.sz)
		draw_circle(Vector2(sx, sy), r, Color(rim.r, rim.g, rim.b, a))
		draw_line(Vector2(sx, sy), Vector2(sx, sy + 22.0 * sc * f.sz),
			Color(rim.r, rim.g, rim.b, a * 0.5), maxf(1.0, 1.6 * sc))

# Studio-look road: the tileable road.png mapped onto the track in perspective.
# Piecewise-affine strip of quads — visually identical to a perspective shader
# at this density, but pure GDScript, so no mobile shader-compile risk.
# Bands are spaced evenly in SCREEN-Y (constant ~28px rows, 2026-07-02): even-in-
# progress spacing made the near-camera bands hundreds of px tall, and affine UV
# warp inside those giant bands is what read as "texture not scaling with depth"
# (John, v3 feedback). Screen-even rows put the subdivision where the perspective
# curvature actually is — residual warp per 28px row is sub-pixel at 540x960.
# Texture V is tied to accumulated world distance (_road_dist), so surface
# features approach the camera at exactly the same speed as obstacles — the road
# is physically "the ground they stand on". Flecks, reflections, lane tints and
# grid draw on top and keep animating.
const ROAD_BANDS: int = 48
const ROAD_P_MAX: float = 1.5         # legacy cap; drawing now spans to ROAD_Y_BOT
const ROAD_Y_TOP: float = 622.0       # first textured row (just under the horizon)
const ROAD_Y_BOT: float = 1980.0      # past the screen bottom (progress ≈ 1.34)
const ROAD_TILE_WLEN: float = 300.0   # world units per texture repeat — smaller keeps
                                      # near-camera texels from ballooning ("melting")
func _draw_road_texture_plate() -> void:
	var span: float = Perspective.PLAYER_WY - Perspective.SPAWN_WY   # 1600 world units
	var scroll: float = _road_dist / ROAD_TILE_WLEN
	for i in range(ROAD_BANDS):
		var y0: float = lerpf(ROAD_Y_TOP, ROAD_Y_BOT, float(i) / float(ROAD_BANDS))
		var y1: float = lerpf(ROAD_Y_TOP, ROAD_Y_BOT, float(i + 1) / float(ROAD_BANDS))
		var p0: float = Perspective.progress_from_screen_y(y0)
		var p1: float = Perspective.progress_from_screen_y(y1)
		# UNCLAMPED converge: past the player plane (p>1) the road must keep
		# widening to the screen bottom. Clamping froze the width while y kept
		# growing, which read as the road "rolling under" (John, 2026-07-01).
		var t0: float = Perspective.weight(p0)
		var t1: float = Perspective.weight(p1)
		var l0: float = lerpf(Perspective.VANISH_X, Perspective.TRACK_LEFT, t0)
		var r0: float = lerpf(Perspective.VANISH_X, Perspective.TRACK_RIGHT, t0)
		var l1: float = lerpf(Perspective.VANISH_X, Perspective.TRACK_LEFT, t1)
		var r1: float = lerpf(Perspective.VANISH_X, Perspective.TRACK_RIGHT, t1)
		# V grows with world distance so the pattern rushes the camera with the world.
		var v0: float = p0 * span / ROAD_TILE_WLEN - scroll
		var v1: float = p1 * span / ROAD_TILE_WLEN - scroll
		# Distance fade doubles as fog; slight lift near the camera. Floor
		# raised 0.35→0.50 (lever 4): the inspo road is mid-grey wet asphalt,
		# ours read near-black once the walls darkened.
		var c0 := Color(0.50 + 0.50 * clampf(p0, 0.0, 1.0), 0.50 + 0.50 * clampf(p0, 0.0, 1.0),
			0.55 + 0.45 * clampf(p0, 0.0, 1.0), 1.0)
		var c1 := Color(0.50 + 0.50 * clampf(p1, 0.0, 1.0), 0.50 + 0.50 * clampf(p1, 0.0, 1.0),
			0.55 + 0.45 * clampf(p1, 0.0, 1.0), 1.0)
		draw_polygon(
			PackedVector2Array([Vector2(l0, y0), Vector2(r0, y0), Vector2(r1, y1), Vector2(l1, y1)]),
			PackedColorArray([c0, c0, c1, c1]),
			PackedVector2Array([Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1)]),
			_env_road)

# Curbside concrete from the road edge out to the building bases. Same band
# math and scroll as the road so the whole ground plane moves as one surface;
# the road texture is reused darkened so it reads as adjacent pavement.
func _draw_sidewalks() -> void:
	var span: float = Perspective.PLAYER_WY - Perspective.SPAWN_WY
	var scroll: float = _road_dist / ROAD_TILE_WLEN
	for side in [-1, 1]:
		var edge: float = Perspective.TRACK_LEFT if side < 0 else Perspective.TRACK_RIGHT
		for i in range(ROAD_BANDS):
			# screen-even rows, same as _draw_road_texture_plate (see note there)
			var y0: float = lerpf(ROAD_Y_TOP, ROAD_Y_BOT, float(i) / float(ROAD_BANDS))
			var y1: float = lerpf(ROAD_Y_TOP, ROAD_Y_BOT, float(i + 1) / float(ROAD_BANDS))
			var p0: float = Perspective.progress_from_screen_y(y0)
			var p1: float = Perspective.progress_from_screen_y(y1)
			# inner edge = road edge (unclamped); outer edge = building base line
			# (same canyon-opening offset as _wall_end so walls sit ON the walk).
			var t0: float = Perspective.weight(p0)
			var t1: float = Perspective.weight(p1)
			var in0: float = lerpf(Perspective.VANISH_X, edge, t0)
			var in1: float = lerpf(Perspective.VANISH_X, edge, t1)
			# With the 3D building layer active, its wall bases splay outward on
			# a different curve than this 2D canyon-open offset — the mismatch
			# reads as a dark chasm beside the road. Overshoot generously: the
			# opaque 3D boxes draw ON TOP and cover the excess, and pavement
			# showing through alley gaps looks correct anyway.
			var wide: float = 3.2 if suppress_buildings else 1.0
			var off0: float = (45.0 + lerpf(240.0, 0.0, clampf(p0, 0.0, 1.0))) * wide
			var off1: float = (45.0 + lerpf(240.0, 0.0, clampf(p1, 0.0, 1.0))) * wide
			var out0: float = lerpf(Perspective.VANISH_X, edge + float(side) * off0, t0)
			var out1: float = lerpf(Perspective.VANISH_X, edge + float(side) * off1, t1)
			var v0: float = p0 * span / ROAD_TILE_WLEN - scroll
			var v1: float = p1 * span / ROAD_TILE_WLEN - scroll
			# darker than the road so the curb line reads
			var g0: float = (0.35 + 0.65 * clampf(p0, 0.0, 1.0)) * 0.55
			var g1: float = (0.35 + 0.65 * clampf(p1, 0.0, 1.0)) * 0.55
			draw_polygon(
				PackedVector2Array([Vector2(in0, y0), Vector2(out0, y0),
					Vector2(out1, y1), Vector2(in1, y1)]),
				PackedColorArray([Color(g0, g0, g0 * 1.15), Color(g0, g0, g0 * 1.15),
					Color(g1, g1, g1 * 1.15), Color(g1, g1, g1 * 1.15)]),
				PackedVector2Array([Vector2(0.0, v0), Vector2(0.34, v0),
					Vector2(0.34, v1), Vector2(0.0, v1)]),
				_env_road)
			# Contact-shadow (AO) gradient hugging the wall bases: transparent
			# mid-walk, dark at the outer edge. Grounds the buildings on the
			# pavement instead of floating beside it (depth-cue pass 2026-07-02).
			var ao0: float = lerpf(in0, out0, 0.60)
			var ao1: float = lerpf(in1, out1, 0.60)
			var ao_a0: float = 0.34 * clampf(p0 * 1.4, 0.0, 1.0)
			var ao_a1: float = 0.34 * clampf(p1 * 1.4, 0.0, 1.0)
			draw_polygon(
				PackedVector2Array([Vector2(ao0, y0), Vector2(out0, y0),
					Vector2(out1, y1), Vector2(ao1, y1)]),
				PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, ao_a0),
					Color(0, 0, 0, ao_a1), Color(0, 0, 0, 0)]))

# Full-width fog band from the horizon down: strongest at the horizon line,
# quadratic falloff to nothing by HAZE_BOT. Drawn after walls/road/sidewalks so
# it fogs all of them toward one atmosphere color; flecks/grid draw after and
# keep their own distance fades.
const HAZE_BOT: float = 1020.0
func _draw_horizon_haze() -> void:
	var sky_bot: Color = _pal_color(1)
	# lift toward a pale haze so fog reads as air, not shadow
	var haze := sky_bot.lerp(Color(0.72, 0.62, 0.88), 0.35)
	var bands := 16
	for i in range(bands):
		var t0: float = float(i) / float(bands)
		var t1: float = float(i + 1) / float(bands)
		var y0: float = lerpf(Perspective.HORIZON_Y, HAZE_BOT, t0)
		var y1: float = lerpf(Perspective.HORIZON_Y, HAZE_BOT, t1)
		var a: float = 0.42 * (1.0 - t0) * (1.0 - t0)
		draw_rect(Rect2(0.0, y0, 1080.0, y1 - y0 + 1.0), Color(haze.r, haze.g, haze.b, a))

func _draw_road_fill(vanish: Vector2) -> void:
	var road_col: Color = _pal_color(2)
	# Slightly lighter than the ground plane — add a touch of brightness
	var fill_col := Color(road_col.r + 0.02, road_col.g + 0.015, road_col.b + 0.03, 1.0)
	var lb := Vector2(Perspective.TRACK_LEFT, 1920.0)
	var rb := Vector2(Perspective.TRACK_RIGHT, 1920.0)
	draw_colored_polygon(PackedVector2Array([lb, rb, vanish]), fill_col)

func _draw_lane_dashes(edge_x: float) -> void:
	# Dashes marching toward the camera along a lane divider.
	for i in range(RUNG_COUNT):
		var p: float = fmod(phase * 1.0 + float(i) / float(RUNG_COUNT), 1.0)
		if p <= 0.04:
			continue
		var p2: float = clampf(p + 0.022, 0.0, 1.0)
		var y0: float = Perspective.screen_y(p)
		var y1: float = Perspective.screen_y(p2)
		var x0: float = Perspective.converge_x(edge_x, p)
		var x1: float = Perspective.converge_x(edge_x, p2)
		var a: float = clampf(0.12 + 0.5 * p, 0.0, 0.7)
		draw_line(Vector2(x0, y0), Vector2(x1, y1), Color(1.0, 1.0, 1.0, a), 1.0 + 5.0 * p)

# Dispatch to zone-specific building style based on current zone.
func _draw_building(b: Dictionary) -> void:
	# Studio look: buildings are WALL SEGMENTS along the street (you run PAST
	# them), not camera-facing cards. John's 2026-07-01 note: "they are both to
	# the side and in front" — that's what walls receding to the vanishing
	# point give you.
	if not _env_facades.is_empty():
		_draw_wall_segment(b)
		return

	var p: float = Perspective.progress(b.wy)
	if p <= 0.0 or p >= 1.05:
		return
	var sc: float = Perspective.depth_scale(p)
	var sy: float = Perspective.screen_y(p)
	var edge: float = Perspective.TRACK_LEFT if b.side < 0 else Perspective.TRACK_RIGHT
	var inner_x: float = Perspective.converge_x(edge, p)
	var bw: float = b.w * sc
	var bh: float = b.h * sc
	var fade: float = clampf(p * 1.6, 0.15, 1.0)
	var x_out: float = inner_x - bw if b.side < 0 else inner_x + bw
	var left_x: float = minf(inner_x, x_out)
	var facade := Rect2(left_x, sy - bh, bw, bh)

	match _current_zone:
		2: _draw_tunnel_arch(b, facade, sc, fade, sy)
		3: _draw_sewer_wall(b, facade, sc, fade)
		4: _draw_arcology_panel(b, facade, sc, fade)
		5: _draw_rooftop_silhouette(b, facade, sc, fade, sy)
		_: _draw_city_storefront(b, facade, sc, fade)

# Studio-look path: the building is a textured WALL running along the street
# from world-Y b.wy (far end) to b.wy+b.len (near end). Both ends are projected
# independently, so the wall recedes toward the vanishing point exactly like a
# real 3D street canyon. Subdivided into slices for perspective-correct UVs
# (single-quad affine texturing would visibly shear). Distance fade per vertex
# doubles as atmospheric fog.
const WALL_SLICES: int = 6

# Projected wall end at progress p: x of the street edge (UNCLAMPED past the
# player plane so near walls keep widening off-screen instead of freezing),
# y of the wall top, y of the street level. Returned as Vector3(x, y_top, y_base).
# The canyon OPENS OUTWARD toward the horizon (extra setback fading 240->45 as
# walls approach): rotates far walls to face the camera more, so facade art
# stays readable instead of mushing at a grazing angle. Same cheat real 3D
# runners use — "both to the side and in front" (John).
func _wall_end(edge: float, p: float, h: float) -> Vector3:
	var t: float = Perspective.weight(p)
	var open: float = lerpf(240.0, 0.0, clampf(p, 0.0, 1.0))
	var e: float = edge - open if edge < Perspective.VANISH_X else edge + open
	var x: float = lerpf(Perspective.VANISH_X, e, t)
	var y: float = Perspective.screen_y(p)
	var sc: float = Perspective.depth_scale(p)
	return Vector3(x, y - h * sc, y)

func _draw_wall_segment(b: Dictionary) -> void:
	var p_far: float = Perspective.progress(b.wy)
	var p_near: float = Perspective.progress(b.wy + b.get("len", 300.0))
	# Cull below 0.10: distant slivers are pure noise — the sky plate already
	# paints the far canyon.
	if p_near <= 0.10 or p_far >= 1.30:
		return
	p_far = maxf(p_far, 0.02)
	p_near = minf(p_near, 1.30)
	if p_near - p_far < 0.004:
		return
	# Walls sit a sidewalk's width outside the curbs, not on the track edge.
	var edge: float = (Perspective.TRACK_LEFT - 45.0) if b.side < 0 else (Perspective.TRACK_RIGHT + 45.0)
	var tex: Texture2D = _env_facades[int(b.tex_pick) % _env_facades.size()]

	# Tile the facade along the wall at its NATIVE aspect ratio (cropping is
	# invisible, squeezing reads as vertical streaks). Random start offset per
	# building so identical textures don't show the same storefront slice.
	var u_span: float = (b.len / b.h) * (float(tex.get_height()) / float(tex.get_width()))
	var u_off: float = float(int(b.tex_pick) % 97) / 97.0

	for si in range(WALL_SLICES):
		var ta: float = float(si) / float(WALL_SLICES)
		var tb: float = float(si + 1) / float(WALL_SLICES)
		var pa: float = lerpf(p_far, p_near, ta)
		var pb: float = lerpf(p_far, p_near, tb)
		var qa := _wall_end(edge, pa, b.h)
		var qb := _wall_end(edge, pb, b.h)
		# u runs far->near; flipped on the left wall so storefront art (and any
		# text in it) never renders mirrored.
		if b.side < 0:
			ta = 1.0 - ta
			tb = 1.0 - tb
		var ua: float = u_off + u_span * ta
		var ub: float = u_off + u_span * tb
		var fa: float = clampf(pa * 1.6, 0.15, 1.0)
		var fb: float = clampf(pb * 1.6, 0.15, 1.0)
		draw_polygon(
			PackedVector2Array([Vector2(qa.x, qa.y), Vector2(qb.x, qb.y),
				Vector2(qb.x, qb.z), Vector2(qa.x, qa.z)]),
			PackedColorArray([Color(fa, fa, fa), Color(fb, fb, fb),
				Color(fb, fb, fb), Color(fa, fa, fa)]),
			PackedVector2Array([Vector2(ua, 0.0), Vector2(ub, 0.0),
				Vector2(ub, 1.0), Vector2(ua, 1.0)]),
			tex)

	# Faux-3D volume: a camera-facing FRONT face at the near end of the wall,
	# extending OUTWARD from the street. Together with the side wall this makes
	# an L-shaped corner — buildings read as blocks you run past, not paper.
	var qn := _wall_end(edge, p_near, b.h)
	if p_near < 1.30:   # cap the block until the wall itself stops drawing —
		# culling at 1.02 exposed the hollow inside near the screen bottom
		# while the side wall was still visible ("I see when they open", John)
		var sc_n: float = Perspective.depth_scale(p_near)
		var fw: float = b.w * sc_n * 0.55
		var out_x: float = qn.x - fw if b.side < 0 else qn.x + fw
		var ff: float = clampf(p_near * 1.6, 0.15, 1.0) * 0.62   # darker: faces away from street glow
		var u_face0: float = u_off + (0.0 if b.side < 0 else u_span)
		var u_face1: float = u_face0 + 0.30
		draw_polygon(
			PackedVector2Array([Vector2(qn.x, qn.y), Vector2(out_x, qn.y),
				Vector2(out_x, qn.z), Vector2(qn.x, qn.z)]),
			PackedColorArray([Color(ff, ff, ff), Color(ff, ff, ff),
				Color(ff, ff, ff), Color(ff, ff, ff)]),
			PackedVector2Array([Vector2(u_face0, 0.0), Vector2(u_face1, 0.0),
				Vector2(u_face1, 1.0), Vector2(u_face0, 1.0)]),
			tex)
		# corner edge highlight sells the 3D fold
		draw_line(Vector2(qn.x, qn.y), Vector2(qn.x, qn.z),
			Color(b.hue.r, b.hue.g, b.hue.b, 0.5 * clampf(p_near, 0.2, 1.0)), 2.0)

	# Neon roofline rim: keeps the canyon silhouette readable against the sky.
	var qf := _wall_end(edge, p_far, b.h)
	var fmid: float = clampf((p_far + p_near) * 0.8, 0.15, 1.0)
	# Thin dark rooftop cap first: offsets the roofline outward so the top edge
	# reads as a slab with thickness, not a paper sheet (depth-cue pass).
	var roof_t: float = maxf(4.0, 10.0 * Perspective.depth_scale(p_near))
	var roof_dir: float = -1.0 if b.side < 0 else 1.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(qf.x, qf.y), Vector2(qn.x, qn.y),
		Vector2(qn.x + roof_dir * roof_t, qn.y - roof_t * 0.5),
		Vector2(qf.x + roof_dir * roof_t * 0.3, qf.y - roof_t * 0.15)]),
		Color(0.05, 0.04, 0.10, 0.9 * fmid))
	draw_line(Vector2(qf.x, qf.y), Vector2(qn.x, qn.y),
		Color(b.hue.r, b.hue.g, b.hue.b, 0.45 * fmid), 2.0)

	# Neon Possum logo sign, perspective-mapped onto random walls (brand ask —
	# John wants them common enough to notice: 2 of 5 buildings).
	if b.sign <= 1:
		var ps0: float = lerpf(p_far, p_near, 0.28)
		var ps1: float = lerpf(p_far, p_near, 0.72)
		var e0 := _wall_end(edge, ps0, b.h)
		var e1 := _wall_end(edge, ps1, b.h)
		var v0 := 0.10
		var v1 := 0.34
		var pts := PackedVector2Array([
			Vector2(e0.x, lerpf(e0.y, e0.z, v0)), Vector2(e1.x, lerpf(e1.y, e1.z, v0)),
			Vector2(e1.x, lerpf(e1.y, e1.z, v1)), Vector2(e0.x, lerpf(e0.y, e0.z, v1))])
		var u0 := 0.0
		var u1 := 1.0
		if b.side < 0:
			u0 = 1.0
			u1 = 0.0
		var f: float = clampf((ps0 + ps1) * 0.8, 0.15, 1.0)
		draw_colored_polygon(pts, Color(0.0, 0.9, 1.0, 0.10 * f))   # glow backing
		draw_polygon(pts,
			PackedColorArray([Color(f, f, f), Color(f, f, f), Color(f, f, f), Color(f, f, f)]),
			PackedVector2Array([Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)]),
			LOGO)

func _draw_city_storefront(b: Dictionary, facade: Rect2, sc: float, fade: float) -> void:
	# Base wall
	draw_rect(facade, Color(0.06, 0.05, 0.11, 1.0))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.06 * fade))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.85 * fade), false, maxf(1.0, 3.0 * sc))

	# Depth stripe on street-facing edge — bright highlight + dark inner shadow
	var edge_w: float = maxf(4.0, 8.0 * sc)
	var street_x: float = facade.position.x + facade.size.x if b.side < 0 else facade.position.x
	var depth_rect := Rect2(street_x - edge_w if b.side < 0 else street_x,
		facade.position.y, edge_w, facade.size.y)
	draw_rect(depth_rect, Color(b.hue.r, b.hue.g, b.hue.b, 0.55 * fade))
	draw_rect(depth_rect, Color(1.0, 1.0, 1.0, 0.18 * fade), false, maxf(1.0, sc))

	# Rooftop cornice — architectural band at the top
	var cornice_h: float = facade.size.y * 0.08
	var cornice := Rect2(facade.position.x - edge_w * 0.5, facade.position.y,
		facade.size.x + edge_w, cornice_h)
	draw_rect(cornice, Color(0.09, 0.07, 0.18, 1.0))
	draw_rect(cornice, Color(b.hue.r, b.hue.g, b.hue.b, 0.9 * fade), false, maxf(1.0, 2.0 * sc))
	# Cornice inner highlight line
	draw_line(Vector2(cornice.position.x, cornice.position.y + cornice_h),
		Vector2(cornice.position.x + cornice.size.x, cornice.position.y + cornice_h),
		Color(b.hue.r, b.hue.g, b.hue.b, 0.7 * fade), maxf(1.0, 2.0 * sc))

	# Windows — with blinds variant on some
	var cols := 3
	var rows := int(clampf(b.h / 240.0, 2.0, 4.0))
	var mx: float = facade.size.x * 0.16
	var my: float = facade.size.y * 0.12
	var cw: float = (facade.size.x - mx * (cols + 1)) / cols
	var ch: float = (facade.size.y - my * (rows + 1)) / rows
	var has_blinds: bool = (int(b.wy / 120.0) % 3) == 0
	for r in range(rows):
		for cc in range(cols):
			var wx: float = facade.position.x + mx + cc * (cw + mx)
			var wy_: float = facade.position.y + cornice_h + my + r * (ch + my)
			var lit: bool = ((int(b.wy / 50.0) + r * 3 + cc * 7) % 5) != 0
			draw_rect(Rect2(wx, wy_, cw, ch),
				Color(b.hue.r, b.hue.g, b.hue.b, (0.5 if lit else 0.12) * fade))
			# Horizontal blinds on some lit windows
			if lit and has_blinds:
				var blind_count := 3
				for bi in range(blind_count):
					var by: float = wy_ + ch * float(bi + 1) / float(blind_count + 1)
					draw_line(Vector2(wx + 1, by), Vector2(wx + cw - 1, by),
						Color(0.0, 0.0, 0.0, 0.4 * fade), maxf(1.0, sc))

	# Street-level awning on some buildings
	if (int(b.wy / 200.0) % 3) != 2:
		var aw_h: float = facade.size.y * 0.07
		var aw_y: float = facade.position.y + facade.size.y - aw_h
		var awning := Rect2(facade.position.x, aw_y, facade.size.x, aw_h)
		draw_rect(awning, Color(b.hue.r * 0.6, b.hue.g * 0.6, b.hue.b * 0.6, 0.9 * fade))
		draw_rect(awning, Color(b.hue.r, b.hue.g, b.hue.b, 0.8 * fade), false, maxf(1.0, 2.0 * sc))
		# Awning stripe pattern
		var stripe_count := 4
		for si in range(stripe_count):
			var sx: float = facade.position.x + facade.size.x * float(si) / float(stripe_count)
			draw_line(Vector2(sx, aw_y), Vector2(sx, aw_y + aw_h),
				Color(1.0, 1.0, 1.0, 0.15 * fade), maxf(1.0, sc))

	# Fire escape on some buildings (zigzag metal structure)
	if (int(b.wy / 350.0) % 2) == 1:
		var fe_x: float = facade.position.x + facade.size.x * 0.72
		var fe_w: float = facade.size.x * 0.2
		var fe_top: float = facade.position.y + cornice_h
		var fe_bot: float = facade.position.y + facade.size.y
		var fe_floors: int = rows
		for fi in range(fe_floors):
			var fy: float = fe_top + (fe_bot - fe_top) * float(fi) / float(fe_floors)
			var fy2: float = fe_top + (fe_bot - fe_top) * float(fi + 1) / float(fe_floors)
			# Platform
			draw_line(Vector2(fe_x, fy), Vector2(fe_x + fe_w, fy),
				Color(b.hue.r, b.hue.g, b.hue.b, 0.55 * fade), maxf(1.0, 2.0 * sc))
			# Diagonal stair
			var stair_x: float = fe_x if (fi % 2 == 0) else fe_x + fe_w
			var stair_x2: float = fe_x + fe_w if (fi % 2 == 0) else fe_x
			draw_line(Vector2(stair_x, fy), Vector2(stair_x2, fy2),
				Color(b.hue.r, b.hue.g, b.hue.b, 0.4 * fade), maxf(1.0, sc))

	_draw_sign(b, facade, sc, fade)

# Zone 2 — Transit Underground: concrete tunnel arch with amber overhead lights
func _draw_tunnel_arch(b: Dictionary, facade: Rect2, sc: float, fade: float, sy: float) -> void:
	draw_rect(facade, Color(0.09, 0.08, 0.07, 1.0))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.05 * fade))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.6 * fade), false, maxf(1.0, 2.5 * sc))
	# Support pillars
	var pillar_w: float = facade.size.x * 0.11
	for i in range(3):
		var px: float = facade.position.x + facade.size.x * (float(i) + 0.5) / 3.0 - pillar_w * 0.5
		var pr := Rect2(px, facade.position.y, pillar_w, facade.size.y)
		draw_rect(pr, Color(0.12, 0.10, 0.08, 0.9))
		draw_rect(pr, Color(b.hue.r, b.hue.g, b.hue.b, 0.55 * fade), false, maxf(1.0, 2.0 * sc))
	# Amber overhead light strip
	var strip_h: float = facade.size.y * 0.07
	draw_rect(Rect2(facade.position.x, facade.position.y, facade.size.x, strip_h),
		Color(1.0, 0.75, 0.2, 0.75 * fade))
	draw_rect(Rect2(facade.position.x, facade.position.y + strip_h, facade.size.x, strip_h * 2.5),
		Color(1.0, 0.55, 0.0, 0.14 * fade))

# Zone 3 — Sewer Network: mossy brick walls with dripping green pipes
func _draw_sewer_wall(b: Dictionary, facade: Rect2, sc: float, fade: float) -> void:
	draw_rect(facade, Color(0.04, 0.07, 0.04, 1.0))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.04 * fade))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.5 * fade), false, maxf(1.0, 2.0 * sc))
	# Brick lines
	var rows: int = int(clampf(facade.size.y / (22.0 * sc), 3.0, 8.0))
	for r in range(rows):
		var ry: float = facade.position.y + facade.size.y * float(r) / float(rows)
		draw_line(Vector2(facade.position.x, ry), Vector2(facade.position.x + facade.size.x, ry),
			Color(0.1, 0.18, 0.1, 0.5 * fade), maxf(1.0, sc))
	# Dripping pipe
	var pw: float = maxf(8.0, 14.0 * sc)
	var pipe_x: float = facade.position.x + facade.size.x * 0.3
	draw_rect(Rect2(pipe_x, facade.position.y, pw, facade.size.y), Color(0.10, 0.14, 0.08, 0.85))
	draw_rect(Rect2(pipe_x, facade.position.y, pw, facade.size.y),
		Color(b.hue.r, b.hue.g, b.hue.b, 0.45 * fade), false, maxf(1.0, sc))
	# Animated drip (uses wy as clock so each building drips at its own rate)
	var drip_t: float = fmod(b.wy / 90.0, 1.0)
	var dy: float = facade.position.y + facade.size.y * drip_t
	draw_circle(Vector2(pipe_x + pw * 0.5, dy), maxf(3.0, 4.0 * sc),
		Color(b.hue.r, b.hue.g, b.hue.b, 0.7 * fade))

# Zone 4 — Corporate Arcology: sleek glass curtain-wall panels, lit offices
func _draw_arcology_panel(b: Dictionary, facade: Rect2, sc: float, fade: float) -> void:
	draw_rect(facade, Color(0.04, 0.08, 0.20, 0.95))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.06 * fade))
	draw_rect(facade, Color(b.hue.r, b.hue.g, b.hue.b, 0.75 * fade), false, maxf(1.0, 2.0 * sc))
	var cols := 4
	var rows: int = int(clampf(facade.size.y / (18.0 * sc), 3.0, 6.0))
	var wx: float = facade.size.x / float(cols)
	var wh: float = facade.size.y / float(rows)
	for r in range(rows):
		for cc in range(cols):
			var lit: bool = ((int(b.wy / 40.0) + r + cc) % 3) != 2
			var wl: float = facade.position.x + cc * wx + wx * 0.12
			var wt: float = facade.position.y + r * wh + wh * 0.15
			draw_rect(Rect2(wl, wt, wx * 0.76, wh * 0.7),
				Color(b.hue.r, b.hue.g, b.hue.b, (0.55 if lit else 0.08) * fade))
	# Corporate stripe near top
	var bar_h: float = facade.size.y * 0.04
	draw_rect(Rect2(facade.position.x + facade.size.x*0.1, facade.position.y,
		facade.size.x * 0.8, bar_h), Color(b.hue.r, b.hue.g, b.hue.b, 0.7 * fade))

# Zone 5 — Rooftop Chase: open air, just parapet walls + antennas + water tanks
func _draw_rooftop_silhouette(b: Dictionary, facade: Rect2, sc: float, fade: float, sy: float) -> void:
	var parapet_h: float = facade.size.y * 0.24
	var parapet := Rect2(facade.position.x, sy - parapet_h, facade.size.x, parapet_h)
	draw_rect(parapet, Color(0.10, 0.08, 0.18, 0.92))
	draw_rect(parapet, Color(b.hue.r, b.hue.g, b.hue.b, 0.65 * fade), false, maxf(1.0, 2.0 * sc))
	# Antennas
	var num_ant: int = 2 + (int(b.wy / 300.0) % 2)
	for i in range(num_ant):
		var ax: float = facade.position.x + facade.size.x * (float(i) + 0.5) / float(num_ant)
		var ah: float = facade.size.y * (0.35 + float(i) * 0.15)
		draw_line(Vector2(ax, sy - parapet_h), Vector2(ax, sy - parapet_h - ah),
			Color(b.hue.r, b.hue.g, b.hue.b, 0.75 * fade), maxf(2.0, 3.0 * sc))
		var blink: float = 0.5 + 0.5 * sin(b.wy * 0.08 + float(i) * 1.7)
		draw_circle(Vector2(ax, sy - parapet_h - ah),
			maxf(3.0, 5.0 * sc), Color(1.0, 0.15, 0.15, blink * fade))
	# Water tank (every other building)
	if int(b.wy / 280.0) % 2 == 0:
		var tw: float = facade.size.x * 0.28
		var th: float = facade.size.y * 0.32
		var tx: float = facade.position.x + facade.size.x * 0.58
		draw_rect(Rect2(tx - tw*0.5, sy - parapet_h - th, tw, th),
			Color(0.14, 0.11, 0.22, 0.88))
		draw_rect(Rect2(tx - tw*0.5, sy - parapet_h - th, tw, th),
			Color(b.hue.r, b.hue.g, b.hue.b, 0.5 * fade), false, maxf(1.0, 2.0 * sc))

func _draw_sign(b: Dictionary, facade: Rect2, sc: float, fade: float) -> void:
	if b.sign == 0:
		# Neon Possum logo sign across the storefront top.
		var lw: float = facade.size.x * 0.9
		var lh: float = lw * (float(LOGO.get_height()) / float(LOGO.get_width()))
		lh = minf(lh, facade.size.y * 0.42)
		lw = lh * (float(LOGO.get_width()) / float(LOGO.get_height()))
		var lx: float = facade.position.x + (facade.size.x - lw) * 0.5
		var ly: float = facade.position.y + facade.size.y * 0.10
		# glow backing
		draw_rect(Rect2(lx - 6, ly - 6, lw + 12, lh + 12), Color(0, 0.9, 1.0, 0.10 * fade))
		draw_texture_rect(LOGO, Rect2(lx, ly, lw, lh), false, Color(1, 1, 1, fade))
	else:
		# Abstract neon sign bar (glowing rounded panel).
		var sw: float = facade.size.x * 0.66
		var sh: float = facade.size.y * 0.18
		var sx: float = facade.position.x + (facade.size.x - sw) * 0.5
		var syy: float = facade.position.y + facade.size.y * 0.12
		var panel := Rect2(sx, syy, sw, sh)
		draw_rect(panel, Color(b.hue.r, b.hue.g, b.hue.b, 0.18 * fade))
		draw_rect(panel, Color(b.hue.r, b.hue.g, b.hue.b, 0.95 * fade), false, maxf(1.0, 3.0 * sc))
		# a couple of "text" strokes
		var ty: float = panel.position.y + panel.size.y * 0.5
		var pad: float = panel.size.x * 0.14
		draw_line(Vector2(panel.position.x + pad, ty),
			Vector2(panel.position.x + panel.size.x - pad, ty),
			Color(1, 1, 1, 0.85 * fade), maxf(1.0, 4.0 * sc))
