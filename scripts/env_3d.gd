extends SubViewportContainer
# ---------------------------------------------------------------------------
# 3D ENVIRONMENT LAYER — the "carousel fix" (John-approved pivot, 2026-07-02).
#
# The 2D billboard walls always read as flat cards sliding past. This layer
# renders REAL textured boxes in a transparent SubViewport sandwiched between
# PerspectiveFloor (sky + road, below) and the 2D gameplay (obstacles/player,
# above). True GPU perspective gives correct foreshortening, corners, varied
# heights/depths and alley gaps — the structural difference between a carousel
# and a city street.
#
# Drop-in contract preserved: if a zone has no facade art, `has_art` is false,
# this layer hides itself and main re-enables the floor's billboard drawing.
# Gameplay code untouched: buildings are scenery keyed to main.get_speed().
#
# CAMERA CALIBRATION (matches scripts/perspective.gd's fake projection at the
# two anchor points that matter — horizon and player plane):
#   fov 55° vertical, pitch -10.44°  → horizon projects to logical y=620
#   cam height 865, player plane z=-1716
#     → ground point x=±450 (wall-base line: track edge 405 + walk 45) at the
#       player plane projects to (±990, ~1500) = the 2D wall-base anchor.
# Between the anchors the true-perspective curve differs slightly from the 2D
# pow() curves; the sidewalk AO band visually absorbs that seam.
# ---------------------------------------------------------------------------

const ObstacleScript := preload("res://scripts/obstacle.gd")   # shadow_tex()
const BUILDING_SHADER := preload("res://assets/shaders/env_building.gdshader")
const SIGN_SHADER := preload("res://assets/shaders/env_sign.gdshader")
const FLAT_SHADER := preload("res://assets/shaders/env_flat.gdshader")
const LOGO_TEX := preload("res://assets/sprites/ui/menu_logo_t.png")
# SIGN PASS (2026-07-27): real sign faces cropped from John's inspo "city
# alone" frames. perp = hanging banner/box signs jutting over the sidewalk;
# flush = big wall-mounted brand neon. Loaded via ResourceLoader.exists like
# the facades (export-safe), shared across zones.
const SIGN_DIR := "res://assets/env/signs/"
# SIGN PASS 2 (7/27 late-2): pool is now John's Gemini renders (crop +
# luma/difference key, recipe in CLAUDE.md). Old soft video crops retired —
# files stay on disk, just not listed here.
const SIGN_PERP_NAMES := ["ban_kanji_soap", "ban_ramen", "ban_izakaya",
	"box_denki1", "box_denki2", "box_pawn", "box_noodle", "box_lounge"]
const SIGN_FLUSH_NAMES := ["brand_possum", "brand_possumbox", "brand_script",
	"brand_np_gem", "brand_possum_gem"]
# Lever 3: sidewalk props — cross-quad billboards at the wall base. Hydrant is
# an inspo crop; cone/trashcan REFERENCE the existing night-graded obstacle
# art (read-only — never copy/move John's assets). h = world-unit height,
# weight = relative spawn frequency.
const PROP_SPECS := [
	{ "path": "res://assets/env/signs/prop_hydrant.png", "h": 90.0, "weight": 0.25 },
	{ "path": "res://assets/sprites/obstacles/cone.png", "h": 60.0, "weight": 0.40 },
	{ "path": "res://assets/sprites/obstacles/trashcan.png", "h": 95.0, "weight": 0.35 },
]

const CAM_FOV: float = 55.0
const CAM_PITCH_DEG: float = -10.44
const CAM_H: float = 865.0
const STREET_HALF: float = 450.0     # street-face line at the player plane
const NEAR_Z: float = 250.0          # recycle once fully past the camera
const FAR_Z: float = -12000.0        # true perspective compresses hard: the
                                     # street needs ~12k units to fill the view
                                     # up toward the horizon plate
const PLAYER_DZ: float = 1715.0      # camera-to-player-plane distance
# WAS 0.0135: the OLD 2D road's fake projection bowed wider than true
# perspective mid-distance, and this splay chased that bow. perspective.gd
# is a true pinhole now (2026-07-03) — the 2D road edges are straight rays
# that agree with this camera, so the compensation is retired. If a chasm
# reappears beside the road, tune the sidewalk overshoot in
# perspective_floor._draw_sidewalks, don't bring the splay back.
const SPLAY_PER_UNIT: float = 0.0
# Trim-sheet mode (Pass C): world units covered by one repeat of the upper-
# floor tile, and the height of the street-level storefront band.
const TRIM_WLEN: float = 340.0
const STREET_H: float = 420.0

var has_art: bool = false

var _vp: SubViewport
var _cam: Camera3D
var _world: Node3D
var _mats: Array = []                # ShaderMaterial per facade texture
var _upper_mats: Array = []          # trim mode: upper-floor tile materials
var _street_mats: Array = []         # trim mode: storefront strip materials
var _builds: Array = []              # {node, side, depth}
var _perp_mats: Array = []           # hanging sign materials {mat, tex}
var _flush_mats: Array = []          # flush brand billboard materials {mat, tex}
var _sign_bag: Array = []            # shuffle-bag over _perp_mats (no clustering)
var _prop_mats: Array = []           # sidewalk prop materials {mat, tex, h, weight}
var _hazes: Array = []               # drifting fog quads {node, drift}
var _cables: Array = []              # catenary spans crossing the street {node}
var _flat_mat: ShaderMaterial        # shared fogged vertex-color mat (poles/cables)
var _lamp_mats: Array = []           # [warm, cool] additive glow-billboard mats
var _lamp_tex: GradientTexture2D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # NEVER eat touch input
	position = Vector2.ZERO
	size = Vector2(1080.0, 1920.0)
	stretch = true
	# FULL internal res + MSAA (was stretch_shrink=2 → 540×960 internal).
	# The 2D layer renders at native screen res under canvas_items stretch,
	# but this viewport's pixels are fixed — at 540 wide the street was the
	# only half-res thing on screen, upscaled ~3× on the S24U with jagged
	# unantialiased edges ("pixelated and blocky… PS1" — John 2026-07-27).
	# Scene is unshaded textured quads: full res + 4× MSAA is cheap.
	stretch_shrink = 1
	_rng.seed = 4242

	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	_world = Node3D.new()
	_vp.add_child(_world)

	_cam = Camera3D.new()
	_cam.fov = CAM_FOV
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.position = Vector3(0.0, CAM_H, 0.0)
	_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)
	_cam.near = 20.0
	# MUST cover the full street: buildings fill to FAR_Z (-12000) and the
	# obstacle spawn plane maps to z≈-12005 (weight 1/R_FAR). At the old 6000
	# a spawned bus existed (2D shadow and all) but its MESH was far-clipped
	# until z=-6000 — a third of the way down the road — so John saw "a shadow,
	# then they appear" (2026-07-19). 13500 = spawn depth + margin.
	_cam.far = 13500.0
	_vp.add_child(_cam)

func _process(delta: float) -> void:
	if not visible or _builds.is_empty():
		return
	var spd: float = 600.0
	var main: Node = get_parent()
	if main and main.has_method("get_speed"):
		spd = main.get_speed()
	for b in _builds:
		b.node.position.z += spd * delta
		if b.node.position.z - b.depth * 0.5 > NEAR_Z:
			_recycle(b)
		# street splay: wider with distance (see SPLAY_PER_UNIT note). The
		# lateral drift as a building approaches is ~13 units/s — invisible.
		var dist_past: float = maxf(0.0, -b.node.position.z - PLAYER_DZ)
		b.node.position.x = b.side * (STREET_HALF + b.setback + SPLAY_PER_UNIT * dist_past)
	# haze banks ride at 30% world speed (they're "far air", not street props)
	# plus their own slow lateral drift; recycle deep once past the camera.
	for hz in _hazes:
		hz.node.position.z += spd * 0.30 * delta
		hz.node.position.x += hz.drift * delta
		if hz.node.position.z > NEAR_Z:
			hz.node.position.z = -_rng.randf_range(4200.0, 5600.0)
			hz.node.position.x = _rng.randf_range(-700.0, 700.0)
	# catenary spans ride at full world speed like the buildings; a span past
	# the camera rejoins the queue behind the deepest one.
	for c in _cables:
		c.node.position.z += spd * delta
		if c.node.position.z > NEAR_Z + 200.0:
			var far_c: float = 0.0
			for o in _cables:
				far_c = minf(far_c, o.node.position.z)
			c.node.position.z = far_c - _rng.randf_range(1500.0, 2400.0)

func _recycle(b: Dictionary) -> void:
	# Send past-camera building to the far end of its own side's row.
	var far_edge: float = 0.0
	for o in _builds:
		if o.side == b.side:
			far_edge = minf(far_edge, o.node.position.z - o.depth * 0.5)
	b.node.position.z = far_edge - _rng.randf_range(40.0, 380.0) - b.depth * 0.5

# --- zone / art loading ----------------------------------------------------

func set_zone(zone: int, fog_color: Color = Color(0.30, 0.22, 0.42)) -> void:
	for b in _builds:
		b.node.queue_free()
	_builds.clear()
	_mats.clear()
	for hz in _hazes:
		hz.node.queue_free()
	_hazes.clear()
	for c in _cables:
		c.node.queue_free()
	_cables.clear()

	_upper_mats.clear()
	_street_mats.clear()

	var dir := "res://assets/env/zone%d/" % zone
	var facades: Array = []
	for i in range(1, 17):
		var p := dir + "facade_%02d.png" % i
		if ResourceLoader.exists(p):
			facades.append(load(p))
	has_art = not facades.is_empty()
	visible = has_art
	if not has_art:
		return

	for tex in facades:
		_mats.append({ "mat": _make_bldg_mat(tex, fog_color), "tex": tex })
	# Trim-sheet textures (Pass C): sharp storefront strip + seamless upper
	# tile. Optional per zone — absent files mean whole-facade mode as before.
	# Lever 2 glow split: upper tiles hold way back (0.40) — their uniform lit
	# windows were flattening the street; storefronts keep more life (0.70).
	for i in range(1, 9):
		var pu := dir + "trim_upper_%02d.png" % i
		if ResourceLoader.exists(pu):
			var t: Texture2D = load(pu)
			_upper_mats.append({ "mat": _make_bldg_mat(t, fog_color, 0.40), "tex": t })
		var ps := dir + "trim_street_%02d.png" % i
		if ResourceLoader.exists(ps):
			var t2: Texture2D = load(ps)
			_street_mats.append({ "mat": _make_bldg_mat(t2, fog_color, 0.70), "tex": t2 })

	_perp_mats.clear()
	_flush_mats.clear()
	for nm in SIGN_PERP_NAMES:
		var sp: String = SIGN_DIR + "sign_" + nm + ".png"
		if ResourceLoader.exists(sp):
			_perp_mats.append(_make_sign_entry(load(sp), fog_color))
	for nm in SIGN_FLUSH_NAMES:
		var sp2: String = SIGN_DIR + "sign_" + nm + ".png"
		if ResourceLoader.exists(sp2):
			_flush_mats.append(_make_sign_entry(load(sp2), fog_color))
	_flush_mats.append(_make_sign_entry(LOGO_TEX, fog_color))
	# Lever 6 (procedural depth, 7/27 late): shared fogged flat mat for poles
	# and cables, plus the two lamp-glow billboard mats (fog-independent).
	_flat_mat = ShaderMaterial.new()
	_flat_mat.shader = FLAT_SHADER
	_flat_mat.set_shader_parameter("fog_color", fog_color)
	_flat_mat.set_shader_parameter("fog_start", 2600.0)
	_flat_mat.set_shader_parameter("fog_end", 9500.0)
	if _lamp_mats.is_empty():
		_lamp_mats = [_make_lamp_mat(true), _make_lamp_mat(false)]

	_prop_mats.clear()
	for spec in PROP_SPECS:
		if ResourceLoader.exists(spec.path):
			var pe: Dictionary = _make_sign_entry(load(spec.path), fog_color)
			pe["h"] = spec.h
			pe["weight"] = spec.weight
			_prop_mats.append(pe)

	# Fill each side of the street from the camera out to FAR_Z.
	for side in [-1.0, 1.0]:
		var z_edge: float = NEAR_Z   # near edge of the next building to place
		while z_edge > FAR_Z:
			var depth: float = _rng.randf_range(550.0, 1300.0)
			var b := _spawn_building(side, z_edge - depth * 0.5, depth)
			_builds.append(b)
			z_edge -= depth + _rng.randf_range(40.0, 380.0)

	_spawn_cables()
	_spawn_haze(fog_color)

func _make_bldg_mat(tex: Texture2D, fog_color: Color, glow: float = 0.55) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BUILDING_SHADER
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("fog_color", fog_color)
	m.set_shader_parameter("fog_start", 2600.0)
	m.set_shader_parameter("fog_end", 9500.0)   # buildings dissolve into the
	                                            # sky plate's painted city
	# PALETTE RESTRAINT (Sign Pass lever 2): "when everything glows nothing
	# glows" — walls hold back so the sign layer owns the neon budget.
	m.set_shader_parameter("glow_strength", glow)
	return m

func _make_sign_entry(tex: Texture2D, fog_color: Color) -> Dictionary:
	var m := ShaderMaterial.new()
	m.shader = SIGN_SHADER
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("fog_color", fog_color)
	m.set_shader_parameter("fog_start", 2600.0)
	m.set_shader_parameter("fog_end", 9500.0)
	return { "mat": m, "tex": tex }

func _spawn_building(side: float, z_center: float, depth: float) -> Dictionary:
	# HEIGHT RULE (John's "I can see the tops" fix, 2026-07-02): camera sits at
	# y=865, so any box shorter than that exposes its bare roof from above —
	# instant "boxes on a conveyor" tell. Floor is 1450 (near buildings run past
	# the screen top); occasional mid-rise for skyline variety stays above 865.
	var h: float = _rng.randf_range(1450.0, 3300.0)
	if _rng.randf() < 0.15:
		h = _rng.randf_range(950.0, 1300.0)
	var w: float = _rng.randf_range(250.0, 450.0)
	var setback: float = _rng.randf_range(0.0, 60.0)
	# Trim mode (Pass C): tower body wears the seamless upper-floor tile at
	# constant real-world texel density (TRIM_WLEN units per repeat) instead of
	# one whole-building photo stretched over the full height — that stretch
	# was the up-close blur. Street level gets its own sharp storefront band.
	var trim_mode: bool = not _upper_mats.is_empty()
	var pick: Dictionary = (_upper_mats if trim_mode else _mats)[_rng.randi() % (_upper_mats.size() if trim_mode else _mats.size())]
	var tex: Texture2D = pick.tex
	var u_off: float = _rng.randf()
	# per-building tint so adjacent boxes sharing a facade never read identical;
	# alpha channel carries the neon-flicker phase into the shared shader
	var phase: float = _rng.randf()
	# Lever 2: walls sit darker (was 0.80..1.0) so the sign layer owns the
	# glow — the inspo's walls are near-charcoal between the neon.
	var tv: float = _rng.randf_range(0.62, 0.84)
	var tint := Color(tv * _rng.randf_range(0.95, 1.03),
			tv * _rng.randf_range(0.95, 1.03),
			tv * _rng.randf_range(0.97, 1.07), phase)

	# Mesh is LOCAL: street face at x=0, box extends outward; node.position.x
	# carries STREET_HALF + setback + splay (updated per frame in _process).
	var xo: float = side * w
	# facade tiles at native aspect along the wall AND vertically on tall
	# boxes (stretching one storefront over a 2000-unit tower reads as taffy —
	# the near-camera true perspective makes that obvious where the 2D walls
	# hid it). Integer v repeats keep the roofline row aligned.
	var v_span: float = maxf(1.0, roundf(h / 1000.0))
	var u_span: float = (depth / (h / v_span)) * (float(tex.get_height()) / float(tex.get_width()))
	if trim_mode:
		# XY-seamless tile: constant world density, no integer rounding needed
		v_span = h / TRIM_WLEN
		u_span = depth / TRIM_WLEN
	var hd: float = depth * 0.5

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# street-facing wall — full-bright facade; u flipped on the left side so
	# storefront art never reads mirrored (same convention as the 2D walls)
	var ua: float = u_off
	var ub: float = u_off + u_span
	if side < 0.0:
		var tswap: float = ua
		ua = ub
		ub = tswap
	_quad(st,
		Vector3(0.0, h, -hd), Vector3(0.0, h, hd), Vector3(0.0, 0.0, hd), Vector3(0.0, 0.0, -hd),
		Vector2(ua, 0.0), Vector2(ub, 0.0), Vector2(ub, v_span), Vector2(ua, v_span),
		tint)
	# camera-facing near cap — darker (faces away from the street glow)
	_quad(st,
		Vector3(0.0, h, hd), Vector3(xo, h, hd), Vector3(xo, 0.0, hd), Vector3(0.0, 0.0, hd),
		Vector2(u_off, 0.0), Vector2(u_off + 0.30, 0.0), Vector2(u_off + 0.30, v_span), Vector2(u_off, v_span),
		Color(0.50 * tint.r, 0.50 * tint.g, 0.58 * tint.b, phase))
	# rooftop — near-black slab so the top edge reads as thickness
	_quad(st,
		Vector3(0.0, h, -hd), Vector3(xo, h, -hd), Vector3(xo, h, hd), Vector3(0.0, h, hd),
		Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.3, 0.1), Vector2(0.0, 0.1),
		Color(0.07, 0.06, 0.12, phase))
	# --- RELIEF PASS ("modular kit", 2026-07-02): flatness is defeated by
	# parallax, not prettier textures. Small geometry proud of the wall makes
	# surface features move at different rates as the building passes — the
	# structural difference between "photo on a box" and "building". All cut
	# from the same facade material: still ONE draw call per building.
	# Street-level protrusion budget: wall base is 45u from the road edge, so
	# anything below y≈400 stays ≤40u proud or it overlaps the road visually.
	var n_pil: int = maxi(2, int(depth / 240.0))
	for pi in range(n_pil):
		var pz: float = lerpf(-hd, hd, (float(pi) + 0.5) / float(n_pil)) + _rng.randf_range(-30.0, 30.0)
		var pw: float = _rng.randf_range(14.0, 20.0)
		var uu: float = _rng.randf()
		_relief_box(st, side, pz - pw, pz + pw, 0.0, h,
			_rng.randf_range(16.0, 30.0), uu, uu + 0.02, 0.0, v_span, tint)
	var ly: float = _rng.randf_range(360.0, 480.0)
	while ly < h - 160.0:
		if _rng.randf() < 0.7:
			var lu: float = _rng.randf()
			_relief_box(st, side, -hd, hd, ly, ly + _rng.randf_range(14.0, 22.0),
				_rng.randf_range(12.0, 20.0), lu, lu + 0.25, 0.0, 0.02, tint)
		ly += _rng.randf_range(300.0, 380.0)
	if _rng.randf() < 0.8:   # street-level awning / marquee ledge
		var ay: float = _rng.randf_range(300.0, 420.0)
		_relief_box(st, side, -hd, hd, ay, ay + 18.0, 40.0, 0.1, 0.4, 0.0, 0.02, tint)
	_relief_box(st, side, -hd, hd, h - 22.0, h + 6.0, 20.0, 0.0, 0.3, 0.0, 0.02,
		Color(0.20 * tint.r, 0.20 * tint.g, 0.24 * tint.b, phase))
	for gi in range(_rng.randi_range(3, 7)):   # greebles: AC boxes + balconies
		var gz: float = _rng.randf_range(-hd * 0.85, hd * 0.85)
		var gy: float = _rng.randf_range(420.0, minf(h * 0.85, 2000.0))
		var gu: float = _rng.randf()
		var gv: float = _rng.randf() * v_span
		if _rng.randf() < 0.35:
			_relief_box(st, side, gz - _rng.randf_range(70.0, 110.0),
				gz + _rng.randf_range(70.0, 110.0), gy, gy + 14.0,
				_rng.randf_range(40.0, 60.0), gu, gu + 0.05, gv, gv + 0.01, tint)
		else:
			var gw: float = _rng.randf_range(25.0, 45.0)
			_relief_box(st, side, gz - gw, gz + gw, gy, gy + _rng.randf_range(38.0, 70.0),
				_rng.randf_range(28.0, 46.0), gu, gu + 0.06, gv, gv + 0.04,
				Color(0.55 * tint.r, 0.55 * tint.g, 0.60 * tint.b, phase))
	if h < 1350.0:   # antennas: mid-rise rooflines show against the sky
		for ai in range(_rng.randi_range(1, 2)):
			var az: float = _rng.randf_range(-hd * 0.6, hd * 0.6)
			_relief_box(st, side, az - 6.0, az + 6.0, h, h + _rng.randf_range(120.0, 260.0),
				10.0, 0.0, 0.01, 0.0, 0.01, Color(0.12, 0.10, 0.16, phase))

	var mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = pick.mat
	mi.position = Vector3(side * (STREET_HALF + setback), 0.0, z_center)
	_world.add_child(mi)
	# SIGN PASS (7/27): flush brand billboards (existing pattern, texture now
	# varied) + perpendicular hanging signs — the inspo corridor's read comes
	# from stacked banner/box signs jutting over the sidewalk, not the walls.
	# Children of the building so they recycle/splay with it.
	if _rng.randf() < 0.4 and not _flush_mats.is_empty():
		mi.add_child(_make_sign(side, h, hd))
	if not _perp_mats.is_empty():
		var n_signs: int = maxi(1, int(depth / 420.0))
		for si in range(n_signs):
			if _rng.randf() < 0.75:
				mi.add_child(_make_perp_sign(side, h, hd))
	# Lever 3: sidewalk dressing at the wall base (hydrant/cone/trashcan).
	# Cross-quad billboards ≤40u proud — the street-level protrusion budget
	# (wall base is 45u from the road edge).
	if not _prop_mats.is_empty():
		var n_props: int = _rng.randi_range(0, 2)
		for pi2 in range(n_props):
			mi.add_child(_make_prop(side, hd))
	if trim_mode and not _street_mats.is_empty():
		mi.add_child(_make_street_band(side, hd, phase))
	# Lever 6: curb-line streetlight — frame_0001's receding line of glowing
	# heads is the strongest depth cue in the reference. Child of the building
	# so it recycles with it; local x cancels the setback so every pole sits
	# on the true curb line (world |x| = 405).
	if _rng.randf() < 0.85:
		mi.add_child(_make_streetlight(side, setback, hd))
	return { "node": mi, "side": side, "depth": depth, "setback": setback }

# Storefront band: sharp street-level strip over the tower tile, 3 units proud
# of the wall (avoids z-fighting; pilasters at 16-30 still sit proud of it).
func _make_street_band(side: float, hd: float, phase: float) -> MeshInstance3D:
	var pick: Dictionary = _street_mats[_rng.randi() % _street_mats.size()]
	var tex: Texture2D = pick.tex
	var xb: float = -side * 3.0
	# strip covers STREET_H world units of height at native aspect
	var u_span: float = (hd * 2.0) / (STREET_H * float(tex.get_width()) / float(tex.get_height()))
	var u0: float = _rng.randf()
	var u1: float = u0 + u_span
	if side < 0.0:   # same mirror convention as the main facade
		var tswap: float = u0
		u0 = u1
		u1 = tswap
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st,
		Vector3(xb, STREET_H, -hd), Vector3(xb, STREET_H, hd),
		Vector3(xb, 0.0, hd), Vector3(xb, 0.0, -hd),
		Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0),
		Color(1.0, 1.0, 1.0, phase))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = pick.mat
	return mi

# Wall-mounted BILLBOARD, flush with the facade. The old perpendicular
# marquees read as "randomly poking out / floating" (John 7/16) — his zone-3
# reference mounts panels ON the wall face like real billboards, so the NP
# logo now sits parallel to the facade with a small standoff.
func _make_sign(side: float, h: float, hd: float) -> MeshInstance3D:
	var pick: Dictionary = _flush_mats[_rng.randi() % _flush_mats.size()]
	var ptex: Texture2D = pick.tex
	var sw: float = _rng.randf_range(300.0, 460.0)   # width along the street (z)
	var sh: float = sw * (float(ptex.get_height()) / float(ptex.get_width()))
	var y0: float = _rng.randf_range(280.0, minf(950.0, h * 0.6))
	var zc: float = _rng.randf_range(-hd * 0.55, hd * 0.55 - sw)
	var xo: float = -side * 14.0   # small standoff toward the street
	# Camera views from +z; u must grow toward -z on the right wall or the
	# logo mirrors (same rule as the old marquee, axis is z now).
	var u_a: float = 0.0 if side < 0.0 else 1.0
	var u_b: float = 1.0 - u_a
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st,
		Vector3(xo, y0 + sh, zc), Vector3(xo, y0 + sh, zc + sw),
		Vector3(xo, y0, zc + sw), Vector3(xo, y0, zc),
		Vector2(u_a, 0.0), Vector2(u_b, 0.0), Vector2(u_b, 1.0), Vector2(u_a, 1.0),
		Color(1, 1, 1))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = pick.mat
	return mi

# Perpendicular hanging sign: quad spanning FROM the wall face outward so its
# inner edge touches the facade — zero standoff gap, which is what made the
# old 7/16 marquees read as "floating / randomly poking out". The crops carry
# their own baked sign-box borders; alpha scissor trims the surround.
# cull_disabled shows the back face mirrored, but only from behind the camera.
func _make_perp_sign(side: float, h: float, hd: float) -> MeshInstance3D:
	# shuffle-bag pick: uniform random clustered same-texture runs down the
	# street (six orange banners in a row on first capture) — the bag cycles
	# the whole pool before any repeat.
	if _sign_bag.is_empty():
		_sign_bag = _perp_mats.duplicate()
		_sign_bag.shuffle()
	var pick: Dictionary = _sign_bag.pop_back()
	var tex: Texture2D = pick.tex
	var aspect: float = float(tex.get_height()) / float(tex.get_width())
	var vertical: bool = aspect > 1.0
	# banners hang tall+narrow up the wall; box signs sit lower and wider
	var prot: float = _rng.randf_range(110.0, 170.0) if vertical else _rng.randf_range(150.0, 230.0)
	var sh: float = prot * aspect
	var y_lo: float = 380.0 if vertical else 300.0
	var y_hi: float = minf(1500.0 if vertical else 720.0, h - sh - 60.0)
	if y_hi <= y_lo:
		y_hi = y_lo + 1.0
	var y0: float = _rng.randf_range(y_lo, y_hi)
	var zc: float = _rng.randf_range(-hd * 0.8, hd * 0.8)
	var xf: float = -side * prot
	# camera looks down -z: screen-left = smaller world x, so u running 0→1
	# across ascending x keeps the visible (+z) face reading unmirrored
	var xa: float = minf(0.0, xf)
	var xb: float = maxf(0.0, xf)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st,
		Vector3(xa, y0 + sh, zc), Vector3(xb, y0 + sh, zc),
		Vector3(xb, y0, zc), Vector3(xa, y0, zc),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		Color(1, 1, 1))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = pick.mat
	return mi

# --- Lever 6: procedural street furniture (poles, lamps, cables) -----------

func _lamp_glow_tex() -> GradientTexture2D:
	if _lamp_tex:
		return _lamp_tex
	# procedural radial glow (same recipe as obstacle.shadow_tex — no import)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.add_point(0.20, Color(1.0, 0.97, 0.90, 0.90))
	g.add_point(0.52, Color(1.0, 0.86, 0.62, 0.26))
	g.set_color(g.get_point_count() - 1, Color(1.0, 0.80, 0.50, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	_lamp_tex = t
	return t

func _make_lamp_mat(warm: bool) -> StandardMaterial3D:
	# Additive billboard glow: no depth write, so it can't glass-box (the
	# 7/20 transparency lesson only bites depth-sorted alpha BOXES). Lamps
	# deliberately skip fog — lights punching through the haze IS the inspo.
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _lamp_glow_tex()
	m.albedo_color = Color(1.0, 0.93, 0.78) if warm else Color(0.82, 0.95, 1.0)
	return m

func _make_streetlight(side: float, setback: float, hd: float) -> Node3D:
	var root := Node3D.new()
	var px: float = -side * (45.0 + setback)   # curb line, setback cancelled
	var pz: float = _rng.randf_range(-hd * 0.7, hd * 0.7)
	var ph: float = _rng.randf_range(520.0, 600.0)
	var steel := Color(0.10, 0.10, 0.14)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# crossed thin ribbons = pole silhouette from every angle (cull_disabled)
	_quad(st, Vector3(px - 6.0, ph, pz), Vector3(px + 6.0, ph, pz),
		Vector3(px + 6.0, 0.0, pz), Vector3(px - 6.0, 0.0, pz),
		Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, steel)
	_quad(st, Vector3(px, ph, pz - 6.0), Vector3(px, ph, pz + 6.0),
		Vector3(px, 0.0, pz + 6.0), Vector3(px, 0.0, pz - 6.0),
		Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, steel)
	# arm drooping out over the road edge
	var ax: float = px - side * 78.0
	_quad(st, Vector3(px, ph, pz), Vector3(ax, ph - 14.0, pz),
		Vector3(ax, ph - 22.0, pz), Vector3(px, ph - 10.0, pz),
		Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, steel)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flat_mat
	root.add_child(mi)
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(64.0, 64.0)
	glow.mesh = qm
	glow.material_override = _lamp_mats[0] if _rng.randf() < 0.7 else _lamp_mats[1]
	glow.position = Vector3(ax, ph - 26.0, pz)
	root.add_child(glow)
	return root

func _spawn_cables() -> void:
	var z: float = -1400.0
	while z > FAR_Z:
		var node := _make_cable_span(z)
		_world.add_child(node)
		_cables.append({ "node": node })
		z -= _rng.randf_range(1500.0, 2400.0)

func _make_cable_span(z: float) -> MeshInstance3D:
	# Utility cables sagging wall-to-wall across the street (frame_0001 has a
	# bundle crossing every block). Camera-facing ribbons, near-black; the
	# flat shader's fog dissolves the deep ones into the haze.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.05, 0.05, 0.08)
	for ci in range(_rng.randi_range(2, 3)):
		var y0: float = _rng.randf_range(760.0, 1060.0)
		var sag: float = _rng.randf_range(70.0, 150.0)
		var segs: int = 12
		for si in range(segs):
			var t0: float = float(si) / float(segs)
			var t1: float = float(si + 1) / float(segs)
			var x0: float = lerpf(-470.0, 470.0, t0)
			var x1: float = lerpf(-470.0, 470.0, t1)
			var ya: float = y0 - sag * (1.0 - pow(2.0 * t0 - 1.0, 2.0))
			var yb: float = y0 - sag * (1.0 - pow(2.0 * t1 - 1.0, 2.0))
			_quad(st,
				Vector3(x0, ya, 0.0), Vector3(x1, yb, 0.0),
				Vector3(x1, yb - 4.5, 0.0), Vector3(x0, ya - 4.5, 0.0),
				Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flat_mat
	mi.position = Vector3(0.0, 0.0, z)
	return mi

# Sidewalk prop: two crossed billboard quads (+ shape) standing on the
# pavement at the wall base. The z-facing quad is what the camera reads at
# speed; the x-facing one fills the silhouette on approach. Weighted pick
# keeps hydrants rarer than cones (one per block in the inspo).
func _make_prop(side: float, hd: float) -> MeshInstance3D:
	var total_w: float = 0.0
	for p in _prop_mats:
		total_w += p.weight
	var roll: float = _rng.randf() * total_w
	var pick: Dictionary = _prop_mats[0]
	for p in _prop_mats:
		roll -= p.weight
		if roll <= 0.0:
			pick = p
			break
	var tex: Texture2D = pick.tex
	var ph: float = pick.h * _rng.randf_range(0.9, 1.1)
	var pw: float = ph * (float(tex.get_width()) / float(tex.get_height()))
	# stand just proud of the wall, inside the 40u street-level budget
	var xc: float = -side * (8.0 + pw * 0.5)
	var zc: float = _rng.randf_range(-hd * 0.9, hd * 0.9)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# z-facing quad (seen head-on as it approaches)
	_quad(st,
		Vector3(xc - pw * 0.5, ph, zc), Vector3(xc + pw * 0.5, ph, zc),
		Vector3(xc + pw * 0.5, 0.0, zc), Vector3(xc - pw * 0.5, 0.0, zc),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		Color(1, 1, 1))
	# x-facing quad (fills the silhouette from the side)
	_quad(st,
		Vector3(xc, ph, zc - pw * 0.5), Vector3(xc, ph, zc + pw * 0.5),
		Vector3(xc, 0.0, zc + pw * 0.5), Vector3(xc, 0.0, zc - pw * 0.5),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		Color(1, 1, 1))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = pick.mat
	return mi

# Soft drifting fog banks between the building rows — the inspo's depth trick.
# Radial-gradient blob texture built in code (no asset), alpha-blended quads
# at 30% world speed so they read as distant air, not street furniture.
func _spawn_haze(fog_color: Color) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 256
	gt.height = 256
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = gt
	m.albedo_color = Color(fog_color.r, fog_color.g, fog_color.b, 0.13)
	for i in range(5):
		var q := QuadMesh.new()
		q.size = Vector2(_rng.randf_range(1500.0, 2200.0), _rng.randf_range(500.0, 800.0))
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = Vector3(_rng.randf_range(-700.0, 700.0),
				_rng.randf_range(250.0, 850.0),
				-_rng.randf_range(1400.0, 5600.0))
		_world.add_child(mi)
		_hazes.append({ "node": mi, "drift": _rng.randf_range(-14.0, 14.0) })

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2, col: Color) -> void:
	for v in [[a, uva], [b, uvb], [c, uvc], [a, uva], [c, uvc], [d, uvd]]:
		st.set_color(col)
		st.set_uv(v[1])
		st.add_vertex(v[0])

# Five-face box proud of the wall plane (back face against the wall is
# skipped). The shader is unshaded, so volume is sold with vertex-color "fake
# lighting": front full, z-sides 0.55 (key-light contrast), top/bottom darker
# (shadowed). base.a carries the building's flicker phase through unchanged.
# Local frame: wall at x=0, street is toward -side, so the box spans
# x = 0 .. -side*prot.
func _relief_box(st: SurfaceTool, side: float, z0: float, z1: float,
		y0: float, y1: float, prot: float, u0: float, u1: float,
		v0: float, v1: float, base: Color) -> void:
	var xf: float = -side * prot
	var ph: float = base.a
	var sidec := Color(base.r * 0.55, base.g * 0.55, base.b * 0.60, ph)
	var capc := Color(base.r * 0.36, base.g * 0.36, base.b * 0.42, ph)
	# front (street-facing, parallel to the wall)
	_quad(st, Vector3(xf, y1, z0), Vector3(xf, y1, z1), Vector3(xf, y0, z1), Vector3(xf, y0, z0),
		Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), base)
	# z-side returns (these catch the eye as the building sweeps past)
	_quad(st, Vector3(0.0, y1, z0), Vector3(xf, y1, z0), Vector3(xf, y0, z0), Vector3(0.0, y0, z0),
		Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), sidec)
	_quad(st, Vector3(0.0, y1, z1), Vector3(xf, y1, z1), Vector3(xf, y0, z1), Vector3(0.0, y0, z1),
		Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), sidec)
	# top + underside
	_quad(st, Vector3(0.0, y1, z0), Vector3(xf, y1, z0), Vector3(xf, y1, z1), Vector3(0.0, y1, z1),
		Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), capc)
	_quad(st, Vector3(0.0, y0, z0), Vector3(xf, y0, z0), Vector3(xf, y0, z1), Vector3(0.0, y0, z1),
		Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), capc)


# ---------------------------------------------------------------------------
# 3D VEHICLE PROXIES (2026-07-19)
#
# John, on the flat bus sprite: "those busses look like total shit… you can
# see the tops and sides at different times." A single 2D sprite is ONE fixed
# viewpoint forever, so it can never do that — no amount of re-cropping fixes
# it. Minion Rush's buses are real geometry; ours now are too.
#
# These are VISUAL ONLY. Collision, scoring, roof-riding and every spacing
# tunable still run off the 2D obstacle in obstacle.gd — this layer just draws
# a box where that obstacle is. If this node is missing the 2D sprite path
# still works, so the feature is drop-out safe.
#
# Placement rides the calibration this camera already shares with
# perspective.gd (see the header): 3D units are 2D logical pixels at the
# player plane, lane x maps as (lane_x - 540), and depth is the same 1/d law
#   weight(p) = PLAYER_DZ / dist   =>   z = -PLAYER_DZ / weight(p)
# so a vehicle sits exactly where the 2D projection would have drawn it.
# ---------------------------------------------------------------------------

const Perspective = preload("res://scripts/perspective.gd")
const OBS_DIR := "res://assets/sprites/obstacles/"

# size = (width, height, length) in player-plane pixels. Widths match the old
# 2D draw (rear-art aspect × config height) so hitbox feel is unchanged.
# An empty texture path SKIPS that face (cone has no roof; symmetric objects
# reuse their rear art as the side). "" rear is never valid.
const VEH_SPECS := {
	"bus": {
		"size": Vector3(380.0, 470.0, 1100.0),
		"rear": OBS_DIR + "bus.png",
		"side": OBS_DIR + "bus_side.png",
		"top": OBS_DIR + "bus_top.png",
	},
	"train": {
		# Zone-2 train reuses the bus art (config sprite:"bus") stretched
		# taller/longer, exactly like its 2D draw did at height 620.
		"size": Vector3(380.0, 620.0, 1400.0),
		"rear": OBS_DIR + "bus.png",
		"side": OBS_DIR + "bus_side.png",
		"top": OBS_DIR + "bus_top.png",
	},
	"car": {
		"size": Vector3(270.0, 173.0, 500.0),
		"rear": OBS_DIR + "car.png",
		"side": OBS_DIR + "car_side.png",
		"top": OBS_DIR + "car_top.png",
		# Two-box body: one full-height slab read as "a box on top of the
		# car" (John 2026-07-20). body_h = hood height fraction; cabin =
		# raised greenhouse box, z0/z1 along length (0 = rear), w = width
		# fraction. Faces UV-crop the same textures — no extra art.
		"body_h": 0.56,
		"cabin": {"z0": 0.22, "z1": 0.68, "w": 0.86},
	},
	"dumpster": {
		"size": Vector3(392.0, 200.0, 300.0),
		"rear": OBS_DIR + "dumpster.png",
		"side": OBS_DIR + "dumpster_side.png",
		# No top quad: rear/side art already bake in the closed, sloped lid
		# (see dumpster.png / dumpster_side.png) — a separate flat roof quad
		# duplicated it as a disconnected slab hovering above the body
		# (John 2026-07-20 "black box above the dumpster"). Same convention
		# as cone's apex — the silhouette is already complete without a
		# roof face.
		"top": "",
	},
	"moto": {
		# Thin bike: real side art from John's Gemini orbit (7/20). No top —
		# open above the tank reads right with the alpha-scissor cutouts.
		"size": Vector3(93.0, 170.0, 420.0),
		"rear": OBS_DIR + "moto.png",
		"side": OBS_DIR + "moto_side.png",
		"top": "",
	},
	"cone": {
		"size": Vector3(80.0, 140.0, 80.0),
		"rear": OBS_DIR + "cone.png",
		"side": OBS_DIR + "cone.png",   # rotationally symmetric
		"top": "",                       # apex — no roof quad
	},
	"trashcan": {
		"size": Vector3(123.0, 150.0, 120.0),
		"rear": OBS_DIR + "trashcan.png",
		"side": OBS_DIR + "trashcan.png",  # cylinder — same look all round
		"top": OBS_DIR + "trashcan_top.png",
	},
	"barrier": {
		"size": Vector3(396.0, 150.0, 50.0),
		"rear": OBS_DIR + "barrier.png",
		"side": "",                      # 50px-thin ends — not worth quads
		"top": OBS_DIR + "barrier_top.png",
	},
}

var _vehicles: Dictionary = {}      # instance_id -> Node3D


static func z_for_progress(p: float) -> float:
	return -PLAYER_DZ / maxf(Perspective.weight(p), 0.0001)


func _veh_mat(path: String, uv_s: Vector2 = Vector2.ONE,
		uv_o: Vector2 = Vector2.ZERO, dither: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# Unshaded so the art reads exactly as authored — the textures are already
	# night-graded, and there are no lights in this viewport.
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# CULL_BACK, not DISABLED: every face is built pointing OUTWARD, and with
	# culling off you could see the vehicle's INTERIOR rear face through a
	# dithered/faded front ("I wouldn't see the back side of the bus head
	# on" — John 2026-07-20).
	m.cull_mode = BaseMaterial3D.CULL_BACK
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	# uv crop lets a sub-box (e.g. the car cabin) sample just its band of the
	# shared texture instead of shipping extra art.
	m.uv1_scale = Vector3(uv_s.x, uv_s.y, 1.0)
	m.uv1_offset = Vector3(uv_o.x, uv_o.y, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	# Occluder fade for TALL vehicles only, as DITHER not blend: John's 7/20
	# screenshot showed the blend ghost turning boxes into "glass" — blended
	# faces stop depth-sorting so every face shows through every other.
	# Pixel dither discards pixels instead: depth stays correct, and the
	# vehicle speckles out as it nears the camera so Zee reads behind it.
	if dither:
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		# Godot's dither fade is LINEAR min->max, 100%-solid down to 0%-solid
		# (fully discarded/invisible) at min_distance. A positive min_distance
		# (was 800) meant the vehicle could reach true camera distances below
		# 800 while still passing the player (the box briefly overlaps the
		# camera's Z as Zee runs alongside it) and vanish completely — "I
		# should not be able to momentarily see through the bus" (John
		# 2026-07-20). Pushing min_distance NEGATIVE keeps the same linear
		# slope but the floor (at distance=0, the closest physically possible)
		# lands at ~45% discard instead of 100% — a capped ghost, never a
		# hole, matching the intentional occluder-fade design.
		m.distance_fade_min_distance = -3000.0
		m.distance_fade_max_distance = 2400.0   # fully solid beyond this
	return m


func _veh_face(parent: Node3D, size: Vector2, pos: Vector3,
		rot_deg: Vector3, tex: String,
		uv_s: Vector2 = Vector2.ONE, uv_o: Vector2 = Vector2.ZERO,
		dither: bool = false) -> void:
	if tex == "":
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = _veh_mat(tex, uv_s, uv_o, dither)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)


# One textured box segment. y0f..y1f = height band (0 = ground),
# z0f..z1f = length band (0 = rear), wf = width fraction. Every face
# UV-crops its own region of the shared rear/side/top art, so sub-boxes
# (car cabin) need no extra textures.
func _veh_box(parent: Node3D, s: Dictionary, sz: Vector3,
		y0f: float, y1f: float, z0f: float, z1f: float, wf: float,
		dither: bool = false) -> void:
	var w: float = sz.x * wf
	var h: float = sz.y * (y1f - y0f)
	var yc: float = sz.y * (y0f + y1f) * 0.5
	var hl: float = sz.z * 0.5
	var zn: float = hl - z0f * sz.z
	var zf: float = hl - z1f * sz.z
	var zc: float = (zn + zf) * 0.5
	var seg: float = sz.z * (z1f - z0f)
	var uvx := Vector2(wf, y1f - y0f)
	var uox := Vector2((1.0 - wf) * 0.5, 1.0 - y1f)
	# Rear faces the camera (+Z) = the back of a vehicle driving away; front
	# reuses the rear art, barely ever seen and never head-on.
	_veh_face(parent, Vector2(w, h), Vector3(0.0, yc, zn), Vector3.ZERO,
		s.rear, uvx, uox, dither)
	_veh_face(parent, Vector2(w, h), Vector3(0.0, yc, zf),
		Vector3(0.0, 180.0, 0.0), s.rear, uvx, uox, dither)
	# Flanks (side texture LEFT edge = vehicle rear).
	var uvs := Vector2(z1f - z0f, y1f - y0f)
	var uos := Vector2(z0f, 1.0 - y1f)
	_veh_face(parent, Vector2(seg, h), Vector3(-w * 0.5, yc, zc),
		Vector3(0.0, -90.0, 0.0), s.side, uvs, uos, dither)
	_veh_face(parent, Vector2(seg, h), Vector3(w * 0.5, yc, zc),
		Vector3(0.0, 90.0, 0.0), s.side, uvs, uos, dither)
	# Roof (top texture TOP edge = vehicle front).
	_veh_face(parent, Vector2(w, seg), Vector3(0.0, sz.y * y1f, zc),
		Vector3(-90.0, 0.0, 0.0), s.top,
		Vector2(wf, z1f - z0f), Vector2((1.0 - wf) * 0.5, 1.0 - z1f), dither)

# Blob shadow: soft dark gradient quad lying flat under the vehicle, INSIDE
# this 3D scene — the standard mobile-runner grounding trick. The old 2D
# canvas ellipse drew in the gameplay layer ABOVE this viewport, so the
# "shadow" painted on top of the box and was visible through the vehicle
# (John 2026-07-27). Here the body depth-occludes its own shadow for free;
# only the soft margin peeks out around the base, which is the correct read.
func _blob_shadow(sz: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "blob_shadow"
	var q := QuadMesh.new()
	q.size = Vector2(sz.x * 1.22, sz.z * 1.10)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ObstacleScript.shadow_tex()
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	# Slightly above the ground plane so it can't z-fight the road line.
	mi.position = Vector3(0.0, 2.0, 0.0)
	return mi

func vehicle_add(key: int, kind: String) -> bool:
	if not VEH_SPECS.has(kind) or _vehicles.has(key):
		return false
	var s: Dictionary = VEH_SPECS[kind]
	var sz: Vector3 = s.size
	var root := Node3D.new()
	# Only TALL vehicles can stand between the camera and Zee; low ones
	# stay permanently solid (no fade artifacts possible on them).
	var dither: bool = sz.y >= 300.0
	if s.has("cabin"):
		# Low body slab + raised greenhouse — a single full-height box read
		# as "a box on top of the car" (John 2026-07-20).
		var bh: float = float(s.get("body_h", 0.55))
		var c: Dictionary = s.cabin
		_veh_box(root, s, sz, 0.0, bh, 0.0, 1.0, 1.0, dither)
		_veh_box(root, s, sz, bh, 1.0, float(c.z0), float(c.z1), float(c.w), dither)
	else:
		_veh_box(root, s, sz, 0.0, 1.0, 0.0, 1.0, 1.0, dither)
	root.add_child(_blob_shadow(sz))
	root.set_meta("dither", dither)
	_world.add_child(root)
	_vehicles[key] = root
	return true


func vehicle_move(key: int, lane_x: float, world_y: float,
		ghost_exempt: bool = false, player_x: float = -10000.0) -> void:
	var n: Node3D = _vehicles.get(key)
	if n == null or not is_instance_valid(n):
		return
	var p: float = Perspective.progress(world_y)
	n.position = Vector3(lane_x - Perspective.VANISH_X, 0.0, z_for_progress(p))
	# Emerge through the horizon haze like the 2D obstacles do (obstacle.gd
	# _apply_perspective modulate fade) instead of popping in at the spawn
	# plane — John 2026-07-19: "they just appear". Band is 2x the 2D one
	# because a 2-lane bus is the biggest silhouette on the road.
	var fade: float = clampf((p - 0.04) / 0.12, 0.0, 1.0)
	# Near-camera occlusion is handled by DISTANCE_FADE_PIXEL_DITHER baked
	# into tall vehicles' materials (see _veh_mat) — NOT by this transparency,
	# which alpha-blends and made boxes read as glass (John 2026-07-20).
	# transparency here is ONLY the brief spawn emergence at the horizon,
	# where the vehicle is a dozen pixels tall.
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.transparency = 1.0 - fade
	# Occluder dither fires ONLY when the vehicle can actually hide Zee:
	# near/at the player plane AND roughly in her screen column. A bus she
	# runs BESIDE stays fully solid (John 2026-07-20: passing a bus should
	# never see through it). Ridden vehicle always solid.
	if n.get_meta("dither", false):
		# p > 0.86, not 0.84: dodge/pass reads need to stay solid while Zee is
		# still approaching or running alongside a vehicle — 0.84 let the
		# dither arm during that pass, and combined with the old 100%-discard
		# floor that read as "seeing through the bus" (John 2026-07-20).
		var occluding: bool = not ghost_exempt and p > 0.86 \
			and absf(lane_x - player_x) < 330.0
		var mode: int = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER if occluding \
			else BaseMaterial3D.DISTANCE_FADE_DISABLED
		for c in n.get_children():
			# blob_shadow is exempt: dither-speckling the ground shadow along
			# with the occluding body just makes the road sparkle.
			if c is GeometryInstance3D and c.name != "blob_shadow" \
					and c.material_override is StandardMaterial3D:
				c.material_override.distance_fade_mode = mode


func vehicle_remove(key: int) -> void:
	var n: Node3D = _vehicles.get(key)
	if n != null and is_instance_valid(n):
		n.queue_free()
	_vehicles.erase(key)
