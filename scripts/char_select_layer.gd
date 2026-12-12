extends CanvasLayer

signal play_pressed(char_id: String)
signal back_pressed

# The wife-approved roster. `tex` is the selection-card portrait. Perks are shown
# as flavor for now; the mechanical hookups land per-character later. Names for
# the unnamed folders are placeholders — easy to rename here.
const GG := "res://assets/sprites/Good Guys/"
var CHARS := [
	{"id": "zee",  "name": "ZEE",   "tex": GG + "Zee/card_portrait.png",          "perk": "Close calls score x2 each", "color": Color(0.0, 0.92, 1.0)},
	{"id": "zoe",  "name": "ZOE",   "tex": GG + "Zoe/card_portrait.png",          "perk": "Passive gem magnet",        "color": Color(0.7, 0.4, 1.0)},
	{"id": "lumen","name": "LUMEN", "tex": GG + "Lumen/card_portrait.png",        "perk": "Power-ups last longer",     "color": Color(0.85, 0.5, 1.0)},
	{"id": "nova", "name": "NOVA",  "tex": GG + "Nova/card_portrait.jpeg",        "perk": "Starts with a shield",      "color": Color(1.0, 0.4, 0.8)},
	{"id": "rix",  "name": "RIX",   "tex": GG + "Rix/card_portrait.jpeg",         "perk": "+1 revive per run",         "color": Color(1.0, 0.55, 0.0)},
	{"id": "kane", "name": "KANE",  "tex": GG + "Kane/card_portrait.jpeg",        "perk": "Shrugs off the first hit",  "color": Color(0.2, 1.0, 0.5)},
	{"id": "echo", "name": "ECHO",  "tex": GG + "Echo/card_portrait.jpeg",        "perk": "+10% coins",                "color": Color(0.0, 1.0, 0.8)},
	{"id": "vibe", "name": "VIBE",  "tex": GG + "Vibe/card_portrait.png",         "perk": "Snappier lane changes",     "color": Color(1.0, 0.75, 0.2)},
	{"id": "pixel","name": "PIXEL", "tex": GG + "Pixel/card_portrait.png",        "perk": "Higher jump",               "color": Color(0.3, 0.7, 1.0)},
	{"id": "jinx", "name": "JINX",  "tex": GG + "Jinx/card_portrait.png",         "perk": "Bonus score multiplier",    "color": Color(1.0, 0.16, 0.67)},
	{"id": "sable","name": "SABLE", "tex": GG + "Sable/card_portrait.png",        "perk": "Head-start sprint",         "color": Color(0.5, 0.8, 1.0)},
	{"id": "cira", "name": "CIRA",  "tex": GG + "Cira/card_portrait.png",         "perk": "Combos hold longer",        "color": Color(0.4, 1.0, 0.3)},
	{"id": "drhoodie", "name": "DR. HOODIE", "tex": GG + "Dr Hoodie (The Better Half)/card_portrait.png", "perk": "Healer: extra revive", "color": Color(0.55, 0.85, 0.75)},
	{"id": "siren", "name": "SIREN", "tex": GG + "Alley-Cat Siren/card_portrait.png", "perk": "Starts with a shield", "color": Color(0.3, 0.95, 0.85)},
	# First of John's 7/22-27 new-cast drop to get the full video pipeline
	# (quality gate char). No mechanical perk yet — absent from apply_perk/
	# _apply_char_perk = balanced; text leans into her "unreliable unit" gag.
	{"id": "gemma", "name": "GEMMA", "tex": GG + "Gemma/card_portrait.jpg", "perk": "Prototype: perfectly balanced", "color": Color(0.82, 0.84, 1.0)},
	# Tread-bot: ball form restyled to "plow" (leans in and runs through) —
	# see player.ROLL_STYLE. Front-view art (his video has no back shot).
	{"id": "arcade", "name": "TOKEN KID", "tex": GG + "Arcade Token Kid/card_portrait.jpg", "perk": "Plows through everything", "color": Color(1.0, 0.84, 0.25)},
]

const COLS: int = 3
const CARD_W: float = 312.0
const CARD_H: float = 286.0   # MAX height; 6+ rows auto-shrink (_card_h) so the
                              # grid always fits above RUN — no scrolling
var _card_h: float = CARD_H   # effective height this build (rows > 5 shrink it)
const GAP_X: float = 18.0
const GAP_Y: float = 14.0
const GRID_TOP: float = 150.0

var selected: int = 0
var _card_panels: Array = []
var _card_rects: Array = []      # Rect2 per card, in catcher-local space
var _dbg: Label = null           # TEMP on-screen debug readout (remove later)

func _ready() -> void:
	layer = 15
	visible = false
	_build_ui()

func show_screen() -> void:
	visible = true
	_refresh_selection()

func hide_screen() -> void:
	visible = false

func _build_ui() -> void:
	var vp := get_viewport().get_visible_rect().size

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.01, 0.06, 0.98)
	bg.size = vp
	add_child(bg)

	var title := Label.new()
	title.text = "CHOOSE YOUR RUNNER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	title.position = Vector2(0, 48)
	title.size = Vector2(vp.x, 80)
	add_child(title)

	# No ScrollContainer — cards laid out flat in the CanvasLayer so touch events
	# reach the buttons directly. On S22 Ultra (2340px) all 5 rows fit above the
	# play button; no scrolling needed.
	var grid_w: float = CARD_W * COLS + GAP_X * (COLS - 1)
	var left: float = (vp.x - grid_w) * 0.5
	var rows: int = int(ceil(float(CHARS.size()) / float(COLS)))
	# Fit every row above the RUN button (bottom ~170px): 5 rows use full
	# CARD_H; a growing roster shrinks cards instead of overflowing.
	_card_h = minf(CARD_H, (vp.y - GRID_TOP - 170.0) / float(rows) - GAP_Y)

	var grid_h: float = rows * (_card_h + GAP_Y) + 40
	var holder := Control.new()
	holder.position = Vector2(0, GRID_TOP)
	holder.size = Vector2(vp.x, grid_h)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE   # purely visual; catcher handles taps
	add_child(holder)

	_card_rects.clear()
	for i in range(CHARS.size()):
		var r: int = i / COLS
		var c: int = i % COLS
		var x: float = left + c * (CARD_W + GAP_X)
		var y: float = r * (_card_h + GAP_Y)
		var card := _make_card(CHARS[i], x, y, i)
		holder.add_child(card)
		_card_panels.append(card)
		# Store the hit-rect in catcher-local space (catcher shares holder's origin).
		_card_rects.append(Rect2(x, y, CARD_W, _card_h))

	# Geometry catcher: a direct child of the CanvasLayer (same level as the RUN
	# button, which works), covering only the grid area so it never blocks RUN/BACK.
	# We hit-test taps against _card_rects ourselves — no reliance on nested button
	# input, which for reasons unknown wasn't reaching the cards.
	var catcher := Control.new()
	catcher.position = Vector2(0, GRID_TOP)
	catcher.size = Vector2(vp.x, grid_h)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(_on_grid_input)
	add_child(catcher)

	# PLAY button pinned to the bottom.
	var play_btn := Button.new()
	play_btn.text = "▶  RUN"
	play_btn.add_theme_font_size_override("font_size", 52)
	play_btn.anchor_top = 1.0
	play_btn.anchor_bottom = 1.0
	play_btn.anchor_left = 0.5
	play_btn.anchor_right = 0.5
	play_btn.offset_left = -230
	play_btn.offset_right = 230
	play_btn.offset_top = -150
	play_btn.offset_bottom = -56
	play_btn.pressed.connect(_on_play)
	add_child(play_btn)

	var back_btn := Button.new()
	back_btn.text = "← BACK"
	back_btn.add_theme_font_size_override("font_size", 30)
	back_btn.anchor_top = 1.0
	back_btn.anchor_bottom = 1.0
	back_btn.offset_left = 36
	back_btn.offset_right = 220
	back_btn.offset_top = -140
	back_btn.offset_bottom = -66
	back_btn.pressed.connect(func(): hide_screen(); emit_signal("back_pressed"))
	add_child(back_btn)


# Geometry-based tap handling: figure out which card was tapped from the click
# position instead of relying on per-card Button input.
func _on_grid_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	var p: Vector2 = event.position   # local to the catcher (origin at 0,GRID_TOP)
	for i in range(_card_rects.size()):
		if (_card_rects[i] as Rect2).has_point(p):
			_select(i)
			_dbg_log("PICKED %s  (idx %d) @ %d,%d" % [CHARS[i].name, i, int(p.x), int(p.y)])
			return
	_dbg_log("tap MISS @ %d,%d" % [int(p.x), int(p.y)])

func _dbg_log(msg: String) -> void:
	print("[charselect] ", msg)
	if is_instance_valid(_dbg):
		_dbg.text = msg

func _make_card(ch: Dictionary, x: float, y: float, idx: int) -> Button:
	# The card root IS the Button. Every decorative child is MOUSE_FILTER_IGNORE,
	# so a tap anywhere on the card is guaranteed to hit the button — no nested
	# Panel/Container can swallow the touch.
	var card := Button.new()
	card.flat = true
	card.position = Vector2(x, y)
	card.size = Vector2(CARD_W, _card_h)
	card.clip_contents = true
	card.pressed.connect(func(): _select(idx))

	# Portrait fills the card, cover-cropped.
	var pic := TextureRect.new()
	pic.texture = load(ch.tex)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2.ZERO
	pic.size = Vector2(CARD_W, _card_h)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pic)

	# Bottom gradient so the name reads on any art.
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	shade.position = Vector2(0, _card_h - 88)
	shade.size = Vector2(CARD_W, 88)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shade)

	var name_lbl := Label.new()
	name_lbl.text = ch.name
	name_lbl.add_theme_font_size_override("font_size", 36)
	name_lbl.add_theme_color_override("font_color", ch.color)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(0, _card_h - 84)
	name_lbl.size = Vector2(CARD_W, 42)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(name_lbl)

	var perk_lbl := Label.new()
	perk_lbl.text = ch.perk
	perk_lbl.add_theme_font_size_override("font_size", 20)
	perk_lbl.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0, 0.95))
	perk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	perk_lbl.position = Vector2(4, _card_h - 44)
	perk_lbl.size = Vector2(CARD_W - 8, 40)
	perk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(perk_lbl)

	return card

func _select(idx: int) -> void:
	selected = idx
	_refresh_selection()

func _refresh_selection() -> void:
	for i in range(_card_panels.size()):
		if not is_instance_valid(_card_panels[i]):
			continue
		var col: Color = CHARS[i].color
		var is_sel: bool = (i == selected)
		var card: Button = _card_panels[i]
		# The cover-cropped portrait child paints OVER the Button's stylebox, so
		# a stylebox border is invisible ("selection isn't lighting up", John
		# 7/16). Highlight = a border-only Panel overlay drawn ABOVE the art +
		# dimming the unselected portraits.
		var border: Panel = card.get_node_or_null("SelBorder")
		if border == null:
			border = Panel.new()
			border.name = "SelBorder"
			border.set_anchors_preset(Control.PRESET_FULL_RECT)
			border.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(border)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0)
		style.set_border_width_all(8 if is_sel else 2)
		style.border_color = Color(col.r, col.g, col.b, 1.0 if is_sel else 0.35)
		style.set_corner_radius_all(10)
		# NOTE: no stylebox shadow here — a shadow on a transparent-bg panel
		# renders as a translucent slab over the portrait (cyan-wash bug).
		border.add_theme_stylebox_override("panel", style)
		card.modulate = Color(1, 1, 1, 1) if is_sel else Color(0.62, 0.62, 0.70, 1)

func _on_play() -> void:
	_dbg_log("RUN pressed -> launching %s" % CHARS[selected].name)
	emit_signal("play_pressed", CHARS[selected].id)

func display_name(id: String) -> String:
	for c in CHARS:
		if c.id == id:
			return c.name
	return "ZEE"

func color_for(id: String) -> Color:
	for c in CHARS:
		if c.id == id:
			return c.color
	return Color(0.0, 0.92, 1.0)

func perk_for(id: String) -> String:
	for c in CHARS:
		if c.id == id:
			return c.perk
	return ""
