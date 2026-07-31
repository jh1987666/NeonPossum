extends Node2D

signal score_changed(score: int)
signal gems_changed(gems: int)
signal game_over

enum State { MENU, PLAYING, DEAD }

var config: Dictionary
var state: State = State.MENU
var score: int = 0
var gem_count: int = 0
var distance: float = 0.0
var elapsed: float = 0.0
var current_speed: float = 0.0
var speed_timer: float = 0.0
var speed_peak_timer: float = 0.0   # counts up while at max speed; triggers decay after hold
var speed_decaying: bool = false
var hit_relief_timer: float = 0.0  # seconds of enforced speed drop after a non-fatal hit
var slow_timer: float = 0.0         # SLOW gate: world speed dampened while > 0
var slow_target_speed: float = 0.0  # fixed target speed captured at gate activation
var gem_multiplier: int = 1
var bonus_score: int = 0   # punch/combo points (score is otherwise recomputed each frame)

@onready var player: Node2D = $Player
@onready var obstacle_spawner: Node2D = $ObstacleSpawner
@onready var gem_spawner: Node2D = $GemSpawner
@onready var gate_spawner: Node2D = $GateSpawner
@onready var bg_scroller: Node2D = $BackgroundScroller
@onready var hud: CanvasLayer = $HUD
@onready var menu_layer: CanvasLayer = $MenuLayer
@onready var death_layer: CanvasLayer = $DeathLayer

var State_PLAYING = 1  # expose for child scripts

# Screen shake: offsets this Node2D (the game world) briefly. CanvasLayers
# (HUD/menus) ignore the Node2D transform, so they stay rock-steady.
var shake_amt: float = 0.0
var shake_decay: float = 6.0

# Punch combo: consecutive minion bowl-overs within COMBO_WINDOW stack a score
# multiplier. Lapse the window and the combo resets.
var combo: int = 0
var combo_timer: float = 0.0
var run_max_combo: int = 0
const COMBO_WINDOW: float = 2.2

# Leap combo (Zombie Tsunami style): jump over obstacles in sequence to build a
# multiplier. Lapses if you go too long without a hop.
var leap_combo: int = 0
var leap_timer: float = 0.0
const LEAP_WINDOW: float = 3.2

var revives_used: int = 0   # this run; revive cost escalates per use
var run_finalized: bool = true   # true = nothing pending; first start_game is a no-op
var current_zone: int = 1
var selected_char: String = "zee"
# ZONE JUMP (John 7/30): menu picker starts a run right at a zone so phone
# checks don't need a 20-30 min survival run. Jump runs are TEST runs: no
# milestones/achievements, not recorded (the jumped distance would be fake).
var _pending_zone: int = 0        # menu pick; 0/1 = normal run from 0 ft
var _zone_jump_run: bool = false  # true while a jump-started test run is live

var _char_select: Node = null
var _env3d: Node = null        # 3D building layer; null-safe everywhere
var _shop: Node = null
var _boss_picker: VBoxContainer = null
var _zone_picker: Control = null
var _menu_idle_t: float = 0.0
var _near_lbl: Label = null
var run_near_misses: int = 0

# Smash meter (John 7/17: "points should actually count towards something").
# Trick plays — punches, near-misses, leap combos — charge it; a full meter
# auto-fires a random powerup you don't already have. Rates: game_config.json
# "smash_meter". UI: thin bar under the ♥♥ row, built lazily like _hp_lbl.
var smash_meter: float = 0.0
var _smash_bar: Control = null
var _smash_fill: ColorRect = null

# Distance milestones (PRD §10, first-time gem rewards; table in
# game_config "milestones") + achievements (PRD §12). run_hits feeds the
# UNTOUCHABLE check (1,000 ft without taking a hit).
var _next_ms_idx: int = -1   # -1 = recompute from claimed list at run start
var run_hits: int = 0
var _toast_lbl: Label = null
var boss: Node = null
var boss_cleared: Array = []   # zones whose boss has been beaten this run

# Fetch the SaveData autoload by tree path so this script parses even if the
# editor hasn't registered the global name yet (autoload added mid-session).
@onready var save_data: Node = get_node("/root/SaveData")
@onready var missions: Node = get_node("/root/Missions")

func _ready() -> void:
	# Keep processing while the tree is paused so the pause toggle/ESC still work.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# ...but the gameplay nodes must STOP when paused. They're children of this
	# ALWAYS node, so without this they'd inherit ALWAYS and ignore the pause.
	for n in [$Player, $ObstacleSpawner, $GemSpawner, $GateSpawner,
			$BackgroundScroller, $PerspectiveFloor]:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
	config = _load_config()
	current_speed = config.world.start_speed

	# 3D environment layer (built in code): real textured-box buildings behind
	# the 2D game — the billboard-carousel fix (John-approved 2026-07-02).
	# Sits between PerspectiveFloor and the gameplay nodes; when a zone has no
	# facade art it hides itself and the floor's 2D billboards come back.
	_env3d = load("res://scripts/env_3d.gd").new()
	_env3d.name = "Env3D"
	# Obstacles look this up by group to register 3D vehicle proxies without
	# needing a parent path (obstacle.gd -> spawner -> main would be brittle).
	_env3d.add_to_group("env3d")
	add_child(_env3d)
	move_child(_env3d, $PerspectiveFloor.get_index() + 1)
	_sync_env3d(1)

	# Character select layer (built in code, no scene file needed)
	_char_select = load("res://scripts/char_select_layer.gd").new()
	_char_select.name = "CharSelectLayer"
	add_child(_char_select)
	_char_select.play_pressed.connect(_on_char_select_play)
	_char_select.back_pressed.connect(_show_menu)

	# Boss encounter controller (built in code; drawn in world space at track top)
	boss = load("res://scripts/boss.gd").new()
	boss.name = "Boss"
	boss.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(boss)
	boss.setup(self)
	boss.boss_defeated.connect(_on_boss_defeated)

	# Dev: jump straight into the boss fight from the menu.
	var boss_btn := Button.new()
	boss_btn.text = "BOSS FIGHT"
	boss_btn.add_theme_font_size_override("font_size", 34)
	boss_btn.anchor_left = 0.5
	boss_btn.anchor_right = 0.5
	boss_btn.offset_left = -410
	boss_btn.offset_right = -20
	boss_btn.offset_top = 1200
	boss_btn.offset_bottom = 1270
	boss_btn.add_theme_color_override("font_color", Color(1.0, 0.3, 0.4))
	boss_btn.pressed.connect(_toggle_boss_picker)
	menu_layer.add_child(boss_btn)

	# Boss picker (John 2026-07-10): tap BOSS FIGHT to reveal one button per
	# boss, so any of the five can be tested straight from the menu.
	_boss_picker = VBoxContainer.new()
	_boss_picker.name = "BossPicker"
	_boss_picker.anchor_left = 0.5
	_boss_picker.anchor_right = 0.5
	_boss_picker.offset_left = -410
	_boss_picker.offset_right = -20
	_boss_picker.offset_top = 820
	_boss_picker.offset_bottom = 1190
	_boss_picker.visible = false
	var boss_script := load("res://scripts/boss.gd")
	for i in range(boss_script.BOSSES.size()):
		var bdef: Dictionary = boss_script.BOSSES[i]
		var bb := Button.new()
		bb.text = "%d · %s" % [i + 1, bdef.name]
		bb.add_theme_font_size_override("font_size", 26)
		bb.add_theme_color_override("font_color", bdef.rim)
		var zz: int = i + 1
		bb.pressed.connect(func():
			_boss_picker.visible = false
			_start_boss_zone(zz))
		_boss_picker.add_child(bb)
	menu_layer.add_child(_boss_picker)

	# Upgrade shop (built in code; spend gems on powerup upgrades)
	_shop = load("res://scripts/shop_layer.gd").new()
	_shop.name = "ShopLayer"
	add_child(_shop)
	_shop.back_pressed.connect(_show_menu)
	var shop_btn := Button.new()
	shop_btn.text = "◈ SHOP"
	shop_btn.add_theme_font_size_override("font_size", 34)
	shop_btn.anchor_left = 0.5
	shop_btn.anchor_right = 0.5
	shop_btn.offset_left = 20
	shop_btn.offset_right = 410
	shop_btn.offset_top = 1200
	shop_btn.offset_bottom = 1270
	shop_btn.add_theme_color_override("font_color", Color(1.0, 0.4, 0.8))
	shop_btn.pressed.connect(_show_shop)
	menu_layer.add_child(shop_btn)

	# ZONE JUMP (John 7/30): a labelled button + named picker, same pattern as
	# BOSS FIGHT. v1 was a row of cryptic "Z1..Z5" chips at the very bottom of
	# the menu and John never found them — dev shortcuts still have to be
	# legible. Both pickers close each other so they can share the screen band.
	var zone_btn := Button.new()
	zone_btn.name = "ZoneJumpButton"
	zone_btn.text = "▼ ZONE JUMP"
	zone_btn.add_theme_font_size_override("font_size", 34)
	zone_btn.anchor_left = 0.5
	zone_btn.anchor_right = 0.5
	zone_btn.offset_left = -410
	zone_btn.offset_right = 410
	zone_btn.offset_top = 1640
	zone_btn.offset_bottom = 1710
	zone_btn.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0))
	zone_btn.pressed.connect(_toggle_zone_picker)
	menu_layer.add_child(zone_btn)

	# Backing panel: the picker sits over the hero art, and plain buttons on
	# top of it were unreadable.
	var zone_wrap := PanelContainer.new()
	zone_wrap.name = "ZonePicker"
	zone_wrap.anchor_left = 0.5
	zone_wrap.anchor_right = 0.5
	zone_wrap.offset_left = -420
	zone_wrap.offset_right = 420
	zone_wrap.offset_top = 800
	zone_wrap.offset_bottom = 1065
	zone_wrap.visible = false
	var zsb := StyleBoxFlat.new()
	zsb.bg_color = Color(0.03, 0.02, 0.07, 0.93)
	zsb.border_color = Color(0.4, 0.95, 1.0, 0.8)
	zsb.set_border_width_all(3)
	zsb.set_corner_radius_all(10)
	zsb.set_content_margin_all(14)
	zone_wrap.add_theme_stylebox_override("panel", zsb)
	menu_layer.add_child(zone_wrap)
	_zone_picker = zone_wrap
	var zone_list := VBoxContainer.new()
	zone_wrap.add_child(zone_list)
	var zone_names: Array = config.zones.names if config.has("zones") else []
	var zone_cols := [Color(1.0, 0.35, 0.7), Color(1.0, 0.75, 0.1),
		Color(0.3, 1.0, 0.6), Color(0.4, 0.7, 1.0), Color(0.85, 0.5, 1.0)]
	for zi in range(1, 6):
		var zname: String = str(zone_names[zi - 1]).to_upper() if zone_names.size() >= zi else "ZONE %d" % zi
		var zb := Button.new()
		zb.text = "%d · %s" % [zi, zname]
		zb.add_theme_font_size_override("font_size", 26)
		zb.add_theme_color_override("font_color", zone_cols[zi - 1])
		var zc: int = zi
		zb.pressed.connect(func():
			_zone_picker.visible = false
			_start_zone_run(zc))
		zone_list.add_child(zb)

	_build_postfx()

	# Near-miss "close call" feedback label (own label so it never fights the
	# combo/zone text).
	_near_lbl = Label.new()
	_near_lbl.add_theme_font_size_override("font_size", 42)
	_near_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_near_lbl.anchor_left = 0.5
	_near_lbl.anchor_right = 0.5
	_near_lbl.offset_left = -320
	_near_lbl.offset_right = 320
	_near_lbl.offset_top = 1280
	_near_lbl.offset_bottom = 1345
	_near_lbl.modulate = Color(1, 1, 1, 0)
	$HUD.add_child(_near_lbl)

	# Mission mini-bar: 3 tiny progress labels at the very bottom of the screen
	for i in range(3):
		var ml := Label.new()
		ml.name = "MissionMini%d" % i
		ml.add_theme_font_size_override("font_size", 18)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.anchor_left = 0.0; ml.anchor_right = 1.0
		ml.offset_top  = 1820 + i * 28
		ml.offset_bottom = 1820 + i * 28 + 26
		ml.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0, 0.65))
		$HUD.add_child(ml)

	# Wire buttons
	$MenuLayer/StartButton.pressed.connect(_show_char_select)
	$DeathLayer/RetryButton.pressed.connect(start_game)
	$DeathLayer/ReviveButton.pressed.connect(revive)
	# Return to the main menu after dying (was: had to close the game).
	var death_menu := Button.new()
	death_menu.text = "MENU"
	death_menu.add_theme_font_size_override("font_size", 36)
	death_menu.anchor_left = 0.5
	death_menu.anchor_right = 0.5
	death_menu.anchor_top = 1.0
	death_menu.anchor_bottom = 1.0
	death_menu.offset_left = -200
	death_menu.offset_right = 200
	death_menu.offset_top = -160
	death_menu.offset_bottom = -80
	death_menu.pressed.connect(_death_to_menu)
	$DeathLayer.add_child(death_menu)
	# Pause controls
	$HUD/PauseButton.pressed.connect(func(): set_paused(true))
	$PauseLayer/ResumeButton.pressed.connect(func(): set_paused(false))
	$PauseLayer/RestartButton.pressed.connect(func(): _instant_unpause(); start_game())
	$PauseLayer/MenuButton.pressed.connect(_pause_to_menu)
	# Sound toggle (persisted)
	Sfx.set_muted(not save_data.sound_on)
	$MenuLayer/SoundButton.pressed.connect(_toggle_sound)
	_refresh_sound_button()
	$MenuLayer/HapticsButton.pressed.connect(_toggle_haptics)
	_refresh_haptics_button()
	# Volume sliders (backlog #4 remainder): apply saved levels, build UI.
	Sfx.set_music_volume(save_data.music_vol)
	Sfx.set_sfx_volume(save_data.sfx_vol)
	_build_volume_sliders()
	# Wire player death
	$Player.died.connect(on_player_died)
	# Wire shield on/off to the HUD powerup label
	$Player.shield_changed.connect(_on_shield_changed)
	$Player.hp_changed.connect(_on_hp_changed)
	$Player.heart_regained.connect(_on_heart_regained)
	# Wire HUD score updates
	score_changed.connect(func(s): $HUD/ScoreLabel.text = str(s))
	gems_changed.connect(_on_gems_changed)
	# Mission completion feedback
	missions.mission_completed.connect(_on_mission_completed)
	# Full-screen black intro: play the neon-sign animation once, then the menu.
	$IntroLayer/IntroVideo.finished.connect(_end_intro)
	_build_menu_hero()
	_start_intro()
	# Dev capture hook: NP_AUTO=run|boss boots straight into gameplay so the
	# renderer can be screenshotted. No effect in normal play.
	if OS.has_environment("NP_AUTO"):
		call_deferred("_debug_autostart", OS.get_environment("NP_AUTO"))

func _debug_autostart(mode: String) -> void:
	_end_intro()
	if mode == "boss":
		start_boss_run()
	elif mode == "select":
		_show_char_select()
	elif mode == "menu":
		# _end_intro above already lands on the menu. NP_PICKER=zone|boss also
		# opens that dev picker so it can be capture-verified headlessly.
		var pk: String = OS.get_environment("NP_PICKER")
		if pk == "zone":
			_toggle_zone_picker()
		elif pk == "boss":
			_toggle_boss_picker()
	elif mode == "shop":
		_show_shop()
	else:
		# NP_CHAR=<id> picks the runner for headless art checks (default zee)
		selected_char = OS.get_environment("NP_CHAR") if OS.has_environment("NP_CHAR") else "zee"
		start_game()
		# NP_ZONE=<1..5> jumps distance to that zone's threshold (env art checks)
		if OS.has_environment("NP_ZONE") and config.has("zones"):
			var zz: int = clampi(int(OS.get_environment("NP_ZONE")), 1, 5)
			var ths: Array = config.zones.thresholds
			if zz >= 2 and ths.size() >= zz:
				distance = float(ths[zz - 1]) + 10.0
				_zone_jump_run = true   # headless jump = TEST run too
		# NP_FORCE_GATE + NP_AUTO=run: auto-fire that powerup 2s in, so ride
		# visuals can be captured without the autorunner surviving to a gate.
		if OS.has_environment("NP_FORCE_GATE"):
			var gid: String = OS.get_environment("NP_FORCE_GATE")
			get_tree().create_timer(2.0).timeout.connect(
				func():
					if state == State.PLAYING:
						on_gate_activated(gid))

func _on_mission_completed(text: String, reward: int) -> void:
	save_data.add_gems(reward)
	# Flash on the combo line (free real estate mid-screen).
	var label: Label = $HUD/ComboLabel
	label.text = "MISSION! +%d ◈" % reward
	label.modulate = Color(0.4, 1.0, 0.5, 1)
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		if combo < 2:
			label.text = "")

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and state == State.PLAYING:
			set_paused(not get_tree().paused)
			return
		if $IntroLayer.visible:
			_end_intro()
		elif state == State.MENU and event.keycode in [KEY_ENTER, KEY_SPACE]:
			_show_char_select()
		elif state == State.DEAD and event.keycode in [KEY_ENTER, KEY_SPACE, KEY_R]:
			start_game()

# --- Pause ----------------------------------------------------------------

func set_paused(p: bool) -> void:
	if state != State.PLAYING:
		return
	if not p:
		# UNPAUSE COUNTDOWN (backlog #3): resuming straight into traffic at
		# full speed was a free hit. 3-2-1 while the tree STAYS paused — only
		# the label ticks (main is ALWAYS; the timer's process_always=true).
		if not _resuming:
			_resume_countdown()
		return
	get_tree().paused = true
	$PauseLayer.visible = true

var _resume_lbl: Label = null
var _resuming: bool = false

func _resume_countdown() -> void:
	_resuming = true
	$PauseLayer.visible = false
	if _resume_lbl == null:
		_resume_lbl = Label.new()
		_resume_lbl.add_theme_font_size_override("font_size", 130)
		_resume_lbl.add_theme_color_override("font_color", Color(0.0, 1.0, 0.8))
		_resume_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_resume_lbl.anchor_left = 0.0
		_resume_lbl.anchor_right = 1.0
		_resume_lbl.offset_top = 700.0
		_resume_lbl.offset_bottom = 880.0
		$HUD.add_child(_resume_lbl)
	_resume_lbl.visible = true
	_tick_resume(3)

func _tick_resume(n: int) -> void:
	if state != State.PLAYING:   # run ended out from under the count
		_instant_unpause()
		return
	if n <= 0:
		_resume_lbl.visible = false
		_resuming = false
		get_tree().paused = false
		return
	_resume_lbl.text = str(n)
	_resume_lbl.scale = Vector2(1.25, 1.25)
	_resume_lbl.pivot_offset = Vector2(_resume_lbl.size.x * 0.5, _resume_lbl.size.y * 0.5)
	var tw := create_tween()
	tw.tween_property(_resume_lbl, "scale", Vector2.ONE, 0.55)
	var tmr: SceneTreeTimer = get_tree().create_timer(0.7, true)
	tmr.timeout.connect(func(): _tick_resume(n - 1))

func _instant_unpause() -> void:
	_resuming = false
	if _resume_lbl != null:
		_resume_lbl.visible = false
	get_tree().paused = false
	$PauseLayer.visible = false

func _pause_to_menu() -> void:
	get_tree().paused = false
	$PauseLayer.visible = false
	_finalize_run()   # abandoned run still banks its gems/stats
	obstacle_spawner.stop()
	gem_spawner.stop()
	gate_spawner.stop()
	if boss:
		boss.stop()
	player.is_alive = false
	Sfx.stop_music()
	_clear_spawned()
	_show_menu()

# Free leftover obstacles/gems/gates when bailing to the menu.
func _clear_spawned() -> void:
	for n in obstacle_spawner.get_children():
		n.queue_free()
	for n in gem_spawner.get_children():
		n.queue_free()
	for n in gate_spawner.get_children():
		n.queue_free()

func spawn_roof_gems(roof_y: float, obs: Node) -> void:
	# Spread 5 teal gems in the player's lane above the roof, staggered ahead.
	# They move at world speed so they stay planted on the vehicle top.
	var gem_scene: PackedScene = load("res://scenes/gem.tscn")
	if gem_scene == null:
		return
	var lane: int = player.lane
	var gem_cfg: Dictionary = config.gems.teal
	for i in range(5):
		var gem: Node2D = gem_scene.instantiate()
		gem_spawner.add_child(gem)
		gem.setup(gem_cfg, lane, get_speed(), roof_y - 120.0 - i * 90.0)
		gem.collected.connect(func(v: int): on_gem_collected(v))

func _input(event: InputEvent) -> void:
	# Tap/click anywhere skips the intro splash. _input, NOT _unhandled_input:
	# the fullscreen VideoStreamPlayer control consumes touches as GUI input
	# first, so unhandled never fired on device (John's phone, 2026-07-03).
	if not $IntroLayer.visible:
		return
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if pressed:
		_end_intro()

func _load_config() -> Dictionary:
	var f := FileAccess.open("res://game_config.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_update_shake(delta)
	if state != State.PLAYING:
		# Menu-idle Easter eggs (John 7/11): linger long enough and Zee busts
		# out the Kid Rock rap or the infinity-knives speech. Long refractory
		# so it's a treat, not a loop.
		if state == State.MENU and menu_layer and menu_layer.visible:
			_menu_idle_t += delta
			if _menu_idle_t > 45.0:
				Sfx.play_voice("easter", 1.0)
				_menu_idle_t = -180.0   # next one no sooner than ~4 min
		else:
			_menu_idle_t = 0.0
		return
	_menu_idle_t = 0.0

	_update_combo(delta)
	_update_leap(delta)
	_update_zone()
	_update_mission_minibars()
	elapsed += delta
	var old_score := score
	distance += current_speed * delta * config.scoring.distance_per_second / 1000.0
	_check_milestones()
	_check_heart_regen()
	var jinx_mult: float = 1.0 + float(player.get_meta("score_bonus_pct", 0.0))
	score = int(float(int(distance) + gem_count * gem_multiplier + bonus_score) * jinx_mult)
	if score != old_score:
		emit_signal("score_changed", score)

	# SLOW gate: ease to fixed target speed, then ramp back when expired.
	if slow_timer > 0.0:
		slow_timer -= delta
		current_speed = move_toward(current_speed, slow_target_speed, 500.0 * delta)
		speed_peak_timer = 0.0
		if slow_timer <= 0.0:
			# Expired — ramp back up from wherever we are; reset decay state so
			# normal increment logic takes over immediately.
			speed_decaying = false
			speed_peak_timer = 0.0

	# Hit relief: non-fatal shield hits drop speed to 70% of current for a few seconds.
	if hit_relief_timer > 0.0:
		hit_relief_timer -= delta
		var relief_target: float = config.world.start_speed + (current_speed - config.world.start_speed) * 0.55
		current_speed = move_toward(current_speed, relief_target, 180.0 * delta)
		speed_peak_timer = 0.0   # don't count toward peak hold during relief

	speed_timer += delta
	if speed_timer >= config.world.speed_increment_interval:
		speed_timer = 0.0
		if hit_relief_timer > 0.0 or slow_timer > 0.0:
			pass   # suppress ramp during relief / slow windows
		elif not speed_decaying and current_speed < config.world.max_speed:
			current_speed = minf(
				current_speed + config.world.speed_increment,
				config.world.max_speed
			)
			_flash_speed_up()
	# Once at peak, hold for speed_peak_hold seconds then decay back to start_speed.
	var peak_hold: float = config.world.get("speed_peak_hold", 45.0)
	var decay_rate: float = config.world.get("speed_decay", 6.0)
	if not speed_decaying and current_speed >= config.world.max_speed:
		speed_peak_timer += delta
		if speed_peak_timer >= peak_hold:
			speed_decaying = true
	if speed_decaying:
		# Escalating wave floor: valleys rise with distance so long runs keep getting
		# harder instead of resetting to start_speed every wave (curbs endless runs).
		var wave_floor: float = minf(
			config.world.max_speed - 60.0,
			config.world.start_speed + distance * 0.08
		)
		current_speed = maxf(
			wave_floor,
			current_speed - decay_rate * delta
		)
		if current_speed <= wave_floor:
			# Bottom out at the (rising) floor: ramp back up again (wave pattern).
			speed_decaying = false
			speed_peak_timer = 0.0

func _flash_speed_up() -> void:
	var label: Label = $HUD/ComboLabel
	if combo >= 2:
		return  # don't stomp an active combo display
	label.text = "SPEED UP!"
	label.modulate = Color(1, 0.86, 0.24, 1)
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(func():
		if combo < 2:
			label.text = "")

# --- Zone progression ---------------------------------------------------

func _update_mission_minibars() -> void:
	var sums: Array = missions.summaries()
	for i in range(3):
		var lbl: Label = $HUD.get_node_or_null("MissionMini%d" % i)
		if lbl == null:
			return
		if i < sums.size():
			lbl.text = sums[i]
		else:
			lbl.text = ""

func _update_zone() -> void:
	if not config.has("zones"):
		return
	if boss and boss.is_active():
		return   # hold zone progression hostage until the boss is down
	var thresholds: Array = config.zones.thresholds
	var new_zone: int = 1
	for i in range(thresholds.size()):
		if distance >= float(thresholds[i]):
			new_zone = i + 1
	if new_zone != current_zone:
		_enter_zone(new_zone)

# Point the 3D building layer at a zone's art and let the floor know whether
# to keep drawing its 2D billboard walls (fallback when the zone has no art).
# Fog color mirrors the floor's haze so both systems share one atmosphere.
func _sync_env3d(z: int) -> void:
	if _env3d == null:
		return
	var sky_bot: Color = $PerspectiveFloor._pal_color(1)
	# lighter/greyer than the 2D haze band: far boxes must dissolve into the
	# sky plate's painted city, which is desaturated by its baked-in air
	var haze: Color = sky_bot.lerp(Color(0.68, 0.66, 0.80), 0.55)
	_env3d.set_zone(z, haze)
	$PerspectiveFloor.suppress_buildings = _env3d.has_art

func _enter_zone(z: int) -> void:
	current_zone = z
	obstacle_spawner.set_zone(z)
	$PerspectiveFloor.set_zone(z)
	_sync_env3d(z)
	add_shake(10.0)
	Sfx.play("powerup")
	_flash_zone_name(z)
	# Each zone's boss guards the gateway into the NEXT zone: fight the boss of
	# the zone you just finished the first time you cross its threshold.
	var prev_zone: int = z - 1
	if prev_zone >= 1 and not boss_cleared.has(prev_zone):
		_begin_boss(prev_zone)

# Full-screen radial vignette so the bright neon center pops and the edges
# fall into shadow — cheap cinematic depth, no shader needed.
func _build_postfx() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0, 0, 0, 0.5))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 270
	gtex.height = 480
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.52)
	gtex.fill_to = Vector2(1.0, 1.0)
	var layer := CanvasLayer.new()
	layer.layer = 0   # same plane as the world; tree order puts it above, HUD(1) above it
	var vig := TextureRect.new()
	vig.texture = gtex
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.z_index = 0
	layer.add_child(vig)
	# Rain overlay (studio look, docs/STUDIO_LOOK_PLAYBOOK.md) — optional shader
	# file; skipped cleanly if absent so the build never depends on it.
	if ResourceLoader.exists("res://assets/shaders/rain_overlay.gdshader"):
		var rain := ColorRect.new()
		rain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rmat := ShaderMaterial.new()
		rmat.shader = load("res://assets/shaders/rain_overlay.gdshader")
		rain.material = rmat
		layer.add_child(rain)
	add_child(layer)

func _on_gems_changed(g: int) -> void:
	var lbl: Label = $HUD/GemsLabel
	lbl.text = "GEMS: %d" % g
	lbl.pivot_offset = lbl.size * 0.5
	lbl.scale = Vector2(1.18, 1.18)
	var tw := create_tween()
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.16)

func _show_controls_hint() -> void:
	var cl: Label = $HUD/ComboLabel
	cl.text = "SWIPE  ←  →  to move\n↑ jump          ↓ slide"
	cl.modulate = Color(1, 1, 1, 0.9)
	var tw := create_tween()
	tw.tween_interval(4.0)
	tw.tween_callback(func(): if combo < 2: cl.text = "")

func _flash_now_playing() -> void:
	if not _char_select:
		return
	var nm: String = _char_select.display_name(selected_char)
	var col: Color = _char_select.color_for(selected_char)
	var perk: String = _char_select.perk_for(selected_char)

	var label: Label = $HUD/PowerupLabel
	label.text = "▶ %s" % nm
	label.modulate = col

	# Perk banner — second label below the name, fades after 2.5s
	if not $HUD.has_node("PerkBanner"):
		var pb := Label.new()
		pb.name = "PerkBanner"
		pb.add_theme_font_size_override("font_size", 28)
		pb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pb.anchor_left = 0.5
		pb.anchor_right = 0.5
		pb.offset_left = -400
		pb.offset_right = 400
		pb.offset_top = 420
		pb.offset_bottom = 470
		pb.modulate = Color(1, 1, 1, 0)
		$HUD.add_child(pb)
	var pb: Label = $HUD.get_node("PerkBanner")
	pb.text = "✦ %s" % perk.to_upper()
	pb.add_theme_color_override("font_color", col.lightened(0.3))
	pb.modulate = Color(1, 1, 1, 1)
	var tw2 := create_tween()
	tw2.tween_interval(2.0)
	tw2.tween_property(pb, "modulate:a", 0.0, 0.6)

	var tw := create_tween()
	tw.tween_interval(1.3)
	tw.tween_callback(func(): label.text = "")

func _begin_boss(z: int) -> void:
	if boss and not boss.is_active():
		boss.start(z)
		# Boss attacks REPLACE street hazards (PRD §8). Leaving the normal
		# spawner running made elec beams appear mid-fight — John 7/20:
		# "lasers coming from the environment not from their body". Gems
		# keep flowing for the pickup rhythm.
		obstacle_spawner.stop()
		gate_spawner.stop()

func _toggle_boss_picker() -> void:
	if _boss_picker:
		_boss_picker.visible = not _boss_picker.visible
		if _boss_picker.visible and _zone_picker:
			_zone_picker.visible = false

func _toggle_zone_picker() -> void:
	if _zone_picker:
		_zone_picker.visible = not _zone_picker.visible
		if _zone_picker.visible and _boss_picker:
			_boss_picker.visible = false

func _start_zone_run(z: int) -> void:
	# Menu zone-jump: TEST run starting right at zone z. Retry keeps the zone
	# (dying in zone 4 shouldn't cost another 20-min climb); the normal START
	# path clears it in _show_char_select.
	_pending_zone = z
	if _char_select:
		_char_select.hide_screen()
	start_game()

func _start_boss_zone(z: int) -> void:
	if _char_select:
		_char_select.hide_screen()
	start_game()
	_begin_boss(z)

func start_boss_run() -> void:
	# Dev/headless entry (NP_AUTO=boss): NP_BOSS_ZONE=<1..5> picks the boss.
	var z := 1
	if OS.has_environment("NP_BOSS_ZONE"):
		z = clampi(int(OS.get_environment("NP_BOSS_ZONE")), 1, 5)
	_start_boss_zone(z)

func _on_boss_defeated(reward: int) -> void:
	if not save_data.bosses_beaten.has(current_zone):
		save_data.bosses_beaten.append(current_zone)
	if save_data.bosses_beaten.size() >= 5:
		_grant_ach("boss_slayer", "BOSS SLAYER — ALL 5 DOWN")
	Sfx.play_voice("boss_win", 1.0, true)
	boss_cleared.append(boss.zone)
	# Street hazards resume now that the boss owns no more lanes.
	obstacle_spawner.start(config)
	gate_spawner.start(config)
	gem_count += reward
	save_data.total_gems += reward
	emit_signal("gems_changed", gem_count)
	# Hand the track back to the normal spawners.
	if state == State.PLAYING:
		obstacle_spawner.start(config)
		obstacle_spawner.set_zone(current_zone)
		gem_spawner.start(config)
		gate_spawner.start(config)

func _flash_zone_name(z: int) -> void:
	if not config.has("zones"):
		return
	var names: Array = config.zones.names
	if z < 1 or z > names.size():
		return
	var zone_name: String = str(names[z - 1])
	var label: Label = $HUD/ComboLabel
	label.text = "ZONE %d\n%s" % [z, zone_name.to_upper()]
	label.modulate = Color(0.0, 1.0, 0.8, 1.0)
	label.scale = Vector2(1.3, 1.3)
	var tw := create_tween()
	tw.tween_property(label, "scale", Vector2.ONE, 0.35)
	tw.tween_interval(2.0)
	tw.tween_callback(func():
		if combo < 2:
			label.text = "")

func start_game() -> void:
	_finalize_run()   # close out the previous (dead) run exactly once
	get_tree().paused = false
	Engine.time_scale = 1.0   # clear any leftover hit-stop slow-mo
	$PauseLayer.visible = false
	run_finalized = false
	state = State.PLAYING
	Sfx.play_voice("start", 0.8)
	score = 0
	gem_count = 0
	bonus_score = 0
	distance = 0.0
	_regen_anchor_ft = 0.0
	elapsed = 0.0
	speed_timer = 0.0
	speed_peak_timer = 0.0
	speed_decaying = false
	hit_relief_timer = 0.0
	slow_timer = 0.0
	slow_target_speed = 0.0
	current_speed = config.world.start_speed
	gem_multiplier = 1
	menu_layer.hide()
	death_layer.hide()
	$HUD/PowerupLabel.text = ""
	$HUD/ComboLabel.text = ""
	combo = 0
	combo_timer = 0.0
	run_max_combo = 0
	leap_combo = 0
	leap_timer = 0.0
	run_near_misses = 0
	smash_meter = 0.0
	_update_smash_bar()
	run_hits = 0
	_next_ms_idx = -1
	revives_used = 0
	current_zone = 1
	boss_cleared = []
	if boss:
		boss.stop()
	obstacle_spawner.set_zone(1)
	($PerspectiveFloor as Node2D).call("reset_zone")
	_sync_env3d(1)
	hud.show()
	_flash_now_playing()
	if save_data.runs == 0:
		_show_controls_hint()
	Sfx.start_music()
	player.config = config
	player.start()
	if player.has_meta("score_bonus_pct"): player.remove_meta("score_bonus_pct")
	if player.has_meta("combo_hold_bonus"): player.remove_meta("combo_hold_bonus")
	_apply_char_perk(selected_char)
	# Per-runner voice pack: chars without their own assets/audio/voice/<id>/
	# folder run SILENT — Zee's lines on other runners read broken (John 7/16).
	Sfx.load_voice(selected_char)
	obstacle_spawner.start(config)
	gem_spawner.start(config)
	gate_spawner.start(config)
	bg_scroller.start(config)
	# ZONE JUMP: apply the picked zone's threshold after the reset above; the
	# per-frame zone check handles the transition (same as the NP_ZONE hook).
	_zone_jump_run = _pending_zone >= 2
	if _zone_jump_run and config.has("zones"):
		var ths: Array = config.zones.thresholds
		if ths.size() >= _pending_zone:
			distance = float(ths[_pending_zone - 1]) + 10.0

func on_player_died() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	Sfx.play_voice("death", 1.0, true)
	obstacle_spawner.stop()
	gem_spawner.stop()
	gate_spawner.stop()
	if boss:
		boss.stop()
	Sfx.play("hit")
	Sfx.stop_music()
	add_shake(34.0)
	_hitstop(0.11)
	_play_screenhit()   # comedic splat (if art present) → then death screen
	emit_signal("game_over")

# Minion-Rush-style comedic death: briefly slam a full-screen "splat" image (face-plant
# or butt-hit) before the death screen. No-op (straight to death screen) until the art
# exists at res://assets/sprites/ui/screenhit_{face,butt}.png — drop sliced art there to enable.
var _screenhit_layer: CanvasLayer = null

func _play_screenhit() -> void:
	# The splat art is ZEE's face/butt — wrong runner splattering reads broken
	# (John 7/16). Others go straight to the death screen until per-char or
	# generic splat art exists.
	if selected_char != "zee":
		_show_death_screen()
		return
	var which: String = "butt" if player._in_dumpster else ["face", "butt"][randi() % 2]
	var path := "res://assets/sprites/ui/screenhit_%s.png" % which
	if not ResourceLoader.exists(path):
		_show_death_screen()
		return
	if _screenhit_layer == null:
		_screenhit_layer = CanvasLayer.new()
		_screenhit_layer.layer = 90
		_screenhit_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_screenhit_layer)
	for c in _screenhit_layer.get_children():
		c.queue_free()
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_screenhit_layer.add_child(tr)
	_screenhit_layer.show()
	# Quick punch-in for impact (real-time, survives the hitstop time_scale).
	tr.pivot_offset = Vector2(540, 960)  # screen center (1080x1920)
	tr.scale = Vector2(1.15, 1.15)
	var tw := create_tween()
	tw.tween_property(tr, "scale", Vector2.ONE, 0.18)
	var t: SceneTreeTimer = get_tree().create_timer(0.8, true, false, true)
	t.timeout.connect(func():
		if _screenhit_layer:
			_screenhit_layer.hide()
			for c in _screenhit_layer.get_children():
				c.queue_free()
		_show_death_screen())

# Brief slow-mo freeze at the moment of impact — cheap, high-value "juice".
func _hitstop(real_secs: float) -> void:
	Engine.time_scale = 0.12
	var tmr: SceneTreeTimer = get_tree().create_timer(real_secs, true, false, true)
	tmr.timeout.connect(func(): Engine.time_scale = 1.0)

# HAPTICS (backlog #2): short buzzes on impact-class events. Android-only;
# vibrate_handheld is a silent no-op on desktop, so captures are unaffected.
func _buzz(ms: int) -> void:
	if save_data.haptics_on:
		Input.vibrate_handheld(ms)

# HEART REGEN (backlog #1): distance (ft) at the last hit / heal / run start.
# Run config.player.heart_regen_ft past it with no hit -> regain 1 heart.
# John 2026-07-18: "shouldn't be extremely easy" — one flat tunable.
var _regen_anchor_ft: float = 0.0

func _check_heart_regen() -> void:
	if state != State.PLAYING or not player.is_alive:
		return
	if player.hp <= 0 or player.hp >= player.max_hp:
		return
	var need: float = float(config.player.get("heart_regen_ft", 2500.0))
	if distance - _regen_anchor_ft >= need:
		player.regain_heart()
		_regen_anchor_ft = distance   # next heart needs a fresh clean stretch

var _hp_lbl: Label = null
func _on_hp_changed(hp: int, max_hp: int) -> void:
	if _hp_lbl == null:
		_hp_lbl = Label.new()
		_hp_lbl.add_theme_font_size_override("font_size", 34)
		_hp_lbl.offset_left = 24
		_hp_lbl.offset_top = 96
		_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.45))
		$HUD.add_child(_hp_lbl)
	_hp_lbl.text = "♥".repeat(maxi(hp, 0)) + "♡".repeat(maxi(max_hp - hp, 0))
	# Non-fatal chunk of damage: sell the hit without ending the run.
	if hp > 0 and hp < max_hp and state == State.PLAYING:
		run_hits += 1   # UNTOUCHABLE tracker (shield hits counted separately)
		hit_relief_timer = 4.0
		_regen_anchor_ft = distance   # heart regen: no-hit stretch restarts
		add_shake(14.0)
		_hitstop(0.09)
		_buzz(60)

# Heal path (player.regain_heart) — label refresh + green flash, none of the
# damage juice above.
func _on_heart_regained(hp: int, max_hp: int) -> void:
	if _hp_lbl != null:
		_hp_lbl.text = "♥".repeat(maxi(hp, 0)) + "♡".repeat(maxi(max_hp - hp, 0))
		var tw := create_tween()
		_hp_lbl.modulate = Color(0.3, 1.0, 0.5)
		tw.tween_property(_hp_lbl, "modulate", Color.WHITE, 0.9)
	_toast("♥ RECOVERED", Color(0.35, 1.0, 0.55))
	Sfx.play("powerup")

func _on_shield_changed(active: bool) -> void:
	var label: Label = $HUD/PowerupLabel
	if active:
		label.text = "🛡 SHIELD"
		label.modulate = Color(0.0, 0.9, 1.0, 1.0)
	else:
		# Brief "SHIELD DOWN!" flash, then clear
		run_hits += 1   # shield only drops when something hit it
		_regen_anchor_ft = distance   # a shield hit is still a hit — regen restarts
		_buzz(60)
		label.text = "SHIELD DOWN!"
		label.modulate = Color(1.0, 0.3, 0.3, 1.0)
		var tw := create_tween()
		tw.tween_interval(0.8)
		tw.tween_callback(func(): label.text = "")
		# Give the player a 4-second speed relief after absorbing a hit
		hit_relief_timer = 4.0

# ---- Milestones + achievements -------------------------------------------
func _check_milestones() -> void:
	if _zone_jump_run:
		return   # TEST run: jumped distance must not claim milestones/achievements
	var table: Array = config.get("milestones", [])
	if _next_ms_idx == -1:
		_next_ms_idx = 0
		while _next_ms_idx < table.size() \
				and int(table[_next_ms_idx].ft) in save_data.milestones_claimed:
			_next_ms_idx += 1
	if _next_ms_idx < table.size() and int(distance) >= int(table[_next_ms_idx].ft):
		var m: Dictionary = table[_next_ms_idx]
		save_data.milestones_claimed.append(int(m.ft))
		save_data.add_gems(int(m.gems))   # banks + saves
		Sfx.play("powerup")
		_toast("MILESTONE %d FT   +%d ◈" % [int(m.ft), int(m.gems)], Color(0.3, 1.0, 0.8))
		_next_ms_idx += 1
	# Run-distance achievements piggyback on the same per-frame check.
	if int(distance) >= 1000 and run_hits == 0:
		_grant_ach("untouchable", "UNTOUCHABLE — 1,000 FT CLEAN")
	if current_zone >= 5:
		_grant_ach("globe_trotter", "GLOBE TROTTER — ZONE 5")
	if int(distance) >= 100000:
		_grant_ach("legendary", "LEGENDARY — 100,000 FT")

func _grant_ach(id: String, title: String) -> void:
	if save_data.try_unlock(id):
		if state == State.PLAYING:   # HUD is hidden on menu — silent there
			Sfx.play("powerup")
			_toast("🏆 " + title, Color(1.0, 0.85, 0.25))

# One-line HUD flash (milestones, achievements). Center-screen, self-fading.
func _toast(text: String, col: Color) -> void:
	if _toast_lbl == null:
		_toast_lbl = Label.new()
		_toast_lbl.add_theme_font_size_override("font_size", 44)
		_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_lbl.anchor_left = 0.0
		_toast_lbl.anchor_right = 1.0
		_toast_lbl.offset_top = 360.0
		_toast_lbl.offset_bottom = 430.0
		$HUD.add_child(_toast_lbl)
	_toast_lbl.text = text
	_toast_lbl.add_theme_color_override("font_color", col)
	_toast_lbl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_toast_lbl, "modulate:a", 0.0, 0.6)

# ---- Smash meter ---------------------------------------------------------
func _sm_cfg(key: String, def: float) -> float:
	var sm: Dictionary = config.get("smash_meter", {})
	return float(sm.get(key, def))

func _charge_smash(amount: float) -> void:
	if state != State.PLAYING:
		return
	smash_meter = clampf(smash_meter + amount, 0.0, 1.0)
	if smash_meter >= 1.0:
		smash_meter = 0.0
		_fire_smash_reward()
	_update_smash_bar()

func _fire_smash_reward() -> void:
	# Full meter = a free powerup, picked among gate types that aren't the
	# slow-trap and aren't already running on the player.
	var pool: Array = []
	for g in config.gates.types:
		if g.id == "slow":
			continue
		if player.has_method("is_powerup_active") and player.is_powerup_active(g.id):
			continue
		pool.append(g.id)
	if pool.is_empty():
		bonus_score += 500   # everything's already active — pay score instead
		return
	var pick: String = pool[randi() % pool.size()]
	_buzz(35)   # meter full — reward buzz, distinct from the 60ms hit buzz
	on_gate_activated(pick)   # reuses gate flow: activation + SFX + voice line
	var cl: Label = $HUD/ComboLabel
	if combo < 2:
		cl.text = "SMASH BONUS: %s!" % pick.to_upper()
		cl.modulate = Color(1.0, 0.85, 0.2, 1.0)
		var tw := create_tween()
		tw.tween_interval(1.1)
		tw.tween_callback(func(): if combo < 2: cl.text = "")

func _update_smash_bar() -> void:
	if _smash_bar == null:
		_smash_bar = Control.new()
		_smash_bar.position = Vector2(24, 158)   # under the ♥♥ row at (24,96)
		var bg := ColorRect.new()
		bg.color = Color(0.08, 0.08, 0.16, 0.72)
		bg.size = Vector2(260, 14)
		_smash_bar.add_child(bg)
		_smash_fill = ColorRect.new()
		_smash_fill.color = Color(1.0, 0.55, 0.1, 0.95)
		_smash_fill.position = Vector2(2, 2)
		_smash_fill.size = Vector2(0, 10)
		_smash_bar.add_child(_smash_fill)
		var lbl := Label.new()
		lbl.text = "SMASH"
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3, 0.85))
		lbl.position = Vector2(2, -22)
		_smash_bar.add_child(lbl)
		$HUD.add_child(_smash_bar)
	_smash_fill.size.x = 256.0 * smash_meter

var _gem_chain: int = 0
var _gem_chain_t: float = 0.0

func on_gem_collected(value: int) -> void:
	# gem_count is the raw gem tally; the score formula applies the multiplier
	# (don't multiply here too, or gems would be counted twice over).
	gem_count += value
	save_data.total_gems += value   # bank live so it's spendable (e.g. revive)
	emit_signal("gems_changed", gem_count)
	# PRD §13: pitch-scaled chain — each gem within 0.9s of the last plays a
	# semitone-ish higher, resets when the chain lapses.
	var now: float = Time.get_ticks_msec() / 1000.0
	_gem_chain = _gem_chain + 1 if now - _gem_chain_t < 0.9 else 0
	_gem_chain_t = now
	Sfx.play("gem", 1.0 + 0.06 * float(mini(_gem_chain, 8)))
	Sfx.play_voice("gem", 0.03)
	missions.report("gems", 1)

func on_minion_punched(value: int) -> void:
	# NPC bowled over — pure score bonus, no death (like Minion Rush "Punch Minion").
	# Consecutive punches stack a combo multiplier.
	combo += 1
	combo_timer = COMBO_WINDOW
	run_max_combo = maxi(run_max_combo, combo)
	bonus_score += value * combo   # persists; score formula in _process adds it
	if combo >= 2:
		Sfx.play_voice("combo", 0.35)
	else:
		Sfx.play_voice("flavor", 0.02)   # rare off-hand quips keep her human
	missions.report("punch", 1)
	_charge_smash(_sm_cfg("charge_punch", 0.07) + _sm_cfg("charge_combo_bonus", 0.01) * float(mini(combo, 5)))
	save_data.lifetime_punches += 1   # persisted on the next save_game()
	if save_data.lifetime_punches >= 100:
		_grant_ach("bowl_o_rama", "BOWL-O-RAMA — 100 BOWLED")
	if combo >= 10:
		_grant_ach("combo_king", "COMBO KING — x10")
	emit_signal("score_changed", score)
	Sfx.play("gem")
	add_shake(10.0 + 2.0 * float(combo))  # bigger thump as the combo climbs
	var cl: Label = $HUD/ComboLabel
	if combo >= 2:
		cl.text = "COMBO x%d  +%d" % [combo, value * combo]
		cl.modulate = Color(1, 0.4, 0.8, 1)
		cl.scale = Vector2(1.3, 1.3)
		var tw := create_tween()
		tw.tween_property(cl, "scale", Vector2.ONE, 0.18)
	else:
		cl.text = "+%d" % (value * combo)
		cl.modulate = Color(1.0, 0.6, 0.9, 1)
		cl.scale = Vector2(1.15, 1.15)
		var tw2 := create_tween()
		tw2.tween_property(cl, "scale", Vector2.ONE, 0.16)
		tw2.tween_interval(0.5)
		tw2.tween_callback(func(): if combo < 2: cl.text = "")

func on_near_miss() -> void:
	if state != State.PLAYING:
		return
	run_near_misses += 1
	_buzz(18)
	Sfx.play_voice("near_miss", 0.35)
	var base_near_bonus: int = 5
	if selected_char == "zee":
		base_near_bonus *= run_near_misses   # ×1 first, ×2 second, ×3 third … cap feel good
		base_near_bonus = mini(base_near_bonus, 50)
	bonus_score += base_near_bonus
	missions.report("near_miss", 1)
	_charge_smash(_sm_cfg("charge_near_miss", 0.05))
	emit_signal("score_changed", score)
	if _near_lbl:
		_near_lbl.text = "CLOSE!  +%d" % base_near_bonus if selected_char == "zee" else "CLOSE!  +5"
		_near_lbl.add_theme_color_override("font_color", Color(0.5, 1.0, 1.0))
		_near_lbl.modulate = Color(1, 1, 1, 1)
		var tw := create_tween()
		tw.tween_property(_near_lbl, "modulate:a", 0.0, 0.55)

func on_obstacle_cleared(kind: String) -> void:
	if kind == "spring":
		missions.report("spring", 1)
	if kind != "jump" and kind != "spring":
		return
	leap_combo += 1
	var cira_bonus: float = float(player.get_meta("combo_hold_bonus", 0.0))
	leap_timer = LEAP_WINDOW + cira_bonus
	# Escalating reward; every clear is worth more as the chain grows.
	bonus_score += 2 * leap_combo
	_charge_smash(_sm_cfg("charge_leap", 0.035))
	emit_signal("score_changed", score)
	# Flashy milestone every 5 leaps.
	if leap_combo >= 3 and leap_combo % 5 == 0:
		bonus_score += leap_combo * 10
		Sfx.play("gem")
		add_shake(8.0)
		var cl: Label = $HUD/ComboLabel
		if combo < 2:   # don't stomp an active punch combo
			cl.text = "LEAP ×%d!" % leap_combo
			cl.modulate = Color(0.4, 1.0, 0.9, 1)
			cl.scale = Vector2(1.4, 1.4)
			var tw := create_tween()
			tw.tween_property(cl, "scale", Vector2.ONE, 0.22)
			tw.tween_interval(0.8)
			tw.tween_callback(func():
				if combo < 2 and leap_combo == 0:
					cl.text = "")
	elif leap_combo >= 2 and combo < 2:
		var cl2: Label = $HUD/ComboLabel
		cl2.text = "LEAP ×%d" % leap_combo
		# Color tier: cyan→yellow→orange→red as the chain climbs
		var leap_col: Color
		if leap_combo < 5:
			leap_col = Color(0.4, 1.0, 0.9, 0.9)    # cyan
		elif leap_combo < 10:
			leap_col = Color(1.0, 0.95, 0.2, 0.95)   # yellow
		elif leap_combo < 20:
			leap_col = Color(1.0, 0.55, 0.1, 1.0)    # orange
		else:
			leap_col = Color(1.0, 0.2, 0.3, 1.0)     # red — you're insane
		cl2.modulate = leap_col
		cl2.scale = Vector2(1.0 + minf(float(leap_combo) * 0.015, 0.35), 1.0 + minf(float(leap_combo) * 0.015, 0.35))
		var tw3 := create_tween()
		tw3.tween_property(cl2, "scale", Vector2.ONE, 0.14)

func _update_leap(delta: float) -> void:
	if leap_timer <= 0.0:
		return
	leap_timer -= delta
	if leap_timer <= 0.0:
		leap_combo = 0
		if combo < 2:
			$HUD/ComboLabel.text = ""

func _update_combo(delta: float) -> void:
	if combo_timer <= 0.0:
		return
	combo_timer -= delta
	if combo_timer <= 0.0:
		combo = 0
		$HUD/ComboLabel.text = ""

func on_gate_activated(gate_type: String) -> void:
	# SLOW is handled entirely in main — no player state change needed.
	if gate_type == "slow":
		for g in config.gates.types:
			if g.id == "slow":
				slow_timer = float(g.duration)
				# Capture fixed target NOW — don't recalculate per-frame
				slow_target_speed = maxf(
					config.world.start_speed,
					current_speed * float(g.get("multiplier", 0.55))
				)
				break
		Sfx.play("powerup")
		missions.report("powerups", 1)
		var label: Label = $HUD/PowerupLabel
		label.text = "⏳ TIME WARP"
		label.modulate = Color(0.8, 0.3, 1.0, 1.0)
		return
	player.activate_powerup(gate_type, config.gates)
	save_data.count_powerup(gate_type)
	if int(save_data.lifetime_powerups.get("speed", 0)) >= 10:
		_grant_ach("speed_demon", "SPEED DEMON — 10 BOOSTS")
	Sfx.play("powerup")
	# Gate-specific lines first ("Magnet! Nice!" only on magnets, "Hell yeah
	# brother!" only on hoverbikes...), generic pool otherwise — John 7/11.
	var vpool := "powerup_" + gate_type
	Sfx.play_voice(vpool if Sfx.has_voice_pool(vpool) else "powerup",
		0.9 if Sfx.has_voice_pool(vpool) else 0.4)
	missions.report("powerups", 1)
	if gate_type == "hoverbike":
		missions.report("hoverbike", 1)
	# Flash a HUD tag for the timed powerups (shield handles its own indicator).
	var tags := {"ball": "● GOBLIN BALL", "speed": "» SPEED", "magnet": "🧲 MAGNET", "jetpack": "🚀 JETPACK", "hoverbike": "🏍 HOVERBIKE"}
	if tags.has(gate_type):
		var label: Label = $HUD/PowerupLabel
		label.text = tags[gate_type]
		label.modulate = Color(1, 0.93, 0.27, 1) if gate_type == "magnet" else Color(0, 0.8, 1, 1)

func _toggle_sound() -> void:
	save_data.sound_on = not save_data.sound_on
	save_data.save_game()
	Sfx.set_muted(not save_data.sound_on)
	if save_data.sound_on and state == State.PLAYING:
		Sfx.start_music()
	_refresh_sound_button()

func _refresh_sound_button() -> void:
	$MenuLayer/SoundButton.text = "SOUND: ON" if save_data.sound_on else "SOUND: OFF"

func _toggle_haptics() -> void:
	save_data.haptics_on = not save_data.haptics_on
	save_data.save_game()
	if save_data.haptics_on:
		Input.vibrate_handheld(35)   # confirmation buzz so ON is felt immediately
	_refresh_haptics_button()

func _refresh_haptics_button() -> void:
	$MenuLayer/HapticsButton.text = "HAPTICS: ON" if save_data.haptics_on else "HAPTICS: OFF"

func _apply_sfx_vol(v: float) -> void:
	Sfx.set_sfx_volume(v)
	Sfx.play("gem")   # audible tick so dragging the slider previews the level

# MUSIC / SFX sliders under the sound+haptics toggles (menu, right column).
# Live-apply on drag; save once on release (not every tick — JSON write).
func _build_volume_sliders() -> void:
	var defs := [
		["MUSIC", save_data.music_vol, 232,
			func(v: float): Sfx.set_music_volume(v),
			func(v: float): save_data.music_vol = v],
		["SFX", save_data.sfx_vol, 320,
			_apply_sfx_vol,
			func(v: float): save_data.sfx_vol = v],
	]
	for def in defs:
		var lbl := Label.new()
		lbl.text = def[0]
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
		lbl.anchor_left = 1.0
		lbl.anchor_right = 1.0
		lbl.offset_left = -260
		lbl.offset_right = -180
		lbl.offset_top = def[2]
		lbl.offset_bottom = def[2] + 34
		$MenuLayer.add_child(lbl)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = def[1]
		sl.anchor_left = 1.0
		sl.anchor_right = 1.0
		sl.offset_left = -260
		sl.offset_right = -40
		sl.offset_top = def[2] + 34
		sl.offset_bottom = def[2] + 66
		var apply: Callable = def[3]
		var store: Callable = def[4]
		sl.value_changed.connect(func(v: float): apply.call(v))
		sl.drag_ended.connect(func(changed: bool):
			if changed:
				store.call(sl.value)
				save_data.save_game())
		$MenuLayer.add_child(sl)

func set_gem_multiplier(mult: int) -> void:
	gem_multiplier = mult

func get_speed() -> float:
	# Factor in the player's active speed power-up so world matches the runner
	return current_speed * player.speed_mult

func add_shake(amount: float) -> void:
	shake_amt = maxf(shake_amt, amount)

func _update_shake(delta: float) -> void:
	if shake_amt <= 0.01:
		if position != Vector2.ZERO:
			position = Vector2.ZERO
		shake_amt = 0.0
		return
	position = Vector2(randf_range(-shake_amt, shake_amt), randf_range(-shake_amt, shake_amt))
	shake_amt = lerpf(shake_amt, 0.0, shake_decay * delta)

# --- Intro splash ---------------------------------------------------------

func _start_intro() -> void:
	state = State.MENU
	$IntroLayer.show()
	menu_layer.hide()
	death_layer.hide()
	hud.hide()
	$IntroLayer/IntroVideo.play()

func _end_intro() -> void:
	if not $IntroLayer.visible:
		return
	$IntroLayer/IntroVideo.stop()
	$IntroLayer.hide()
	_show_menu()

func _show_char_select() -> void:
	menu_layer.hide()
	_pending_zone = 0   # normal START path — next run is a real run from 0 ft
	if _char_select:
		_char_select.show_screen()

func _show_shop() -> void:
	menu_layer.hide()
	Sfx.play_voice("shop", 0.7)
	if _shop:
		_shop.show_screen()

func _death_to_menu() -> void:
	_finalize_run()       # bank stats/gems for the run we're abandoning
	_clear_spawned()
	Engine.time_scale = 1.0
	death_layer.hide()
	_show_menu()

func _apply_char_perk(char_id: String) -> void:
	# Mechanical hookups for per-character perks. Player-side perks (shield, jump,
	# lane speed, magnet, duration mult) are set in player.apply_perk().
	player.apply_perk(char_id)
	match char_id:
		"rix":
			pass   # handled via revive_cap() — RIX gets 4 revives instead of 3
		"echo":
			gem_multiplier = 2  # +100% gem value (generous for alpha; tune to 1.1x later)
		"jinx":
			# Bonus score multiplier — applied in score calc each frame.
			# Stored on player so score formula can read it.
			player.set_meta("score_bonus_pct", 0.15)
		"sable":
			# Head-start sprint: bump world speed up 20% for the first 8 seconds
			current_speed = minf(current_speed * 1.25, config.world.max_speed * 0.6)
		"cira":
			# Combos hold longer — handled by bumping combo_timer on next cleared obstacle.
			player.set_meta("combo_hold_bonus", 1.5)

func _on_char_select_play(char_id: String) -> void:
	selected_char = char_id
	if _char_select:
		_char_select.hide_screen()
	start_game()

func _build_menu_hero() -> void:
	# Full-bleed hero: Zee's face-smash image covers the entire screen.
	var bg: ColorRect = menu_layer.get_node_or_null("BG")
	if bg:
		bg.color = Color(0, 0, 0, 0.0)  # transparent — image is the background now

	var tex: Texture2D = load("res://assets/sprites/ui/screenhit_face.png")
	if not tex:
		return
	var hero := TextureRect.new()
	hero.name = "ZeeHero"
	hero.texture = tex
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # fill, crop overflow
	hero.anchor_top    = 0.0
	hero.anchor_bottom = 1.0
	hero.anchor_left   = 0.0
	hero.anchor_right  = 1.0
	hero.offset_top    = 0
	hero.offset_bottom = 0
	hero.offset_left   = 0
	hero.offset_right  = 0
	hero.modulate = Color(1, 1, 1, 1.0)
	menu_layer.add_child(hero)
	menu_layer.move_child(hero, 1)  # behind text, in front of BG

	# Dark scrim over the bottom 55% so labels and buttons stay readable.
	var scrim := ColorRect.new()
	scrim.color = Color(0, 0, 0, 0.70)
	scrim.anchor_top    = 0.45
	scrim.anchor_bottom = 1.0
	scrim.anchor_left   = 0.0
	scrim.anchor_right  = 1.0
	scrim.offset_top    = 0
	scrim.offset_bottom = 0
	scrim.offset_left   = 0
	scrim.offset_right  = 0
	menu_layer.add_child(scrim)
	menu_layer.move_child(scrim, 2)  # above hero image, below text

func _show_menu() -> void:
	if _char_select:
		_char_select.hide_screen()
	if _shop:
		_shop.hide_screen()
	state = State.MENU
	menu_layer.show()
	death_layer.hide()
	hud.hide()
	# Dev pickers always return closed — otherwise one left open covers the
	# hero art the next time the menu appears.
	if _boss_picker:
		_boss_picker.visible = false
	if _zone_picker:
		_zone_picker.visible = false
	# Menu-time achievement checks (silent — HUD toasts don't show here).
	if save_data.gems_spent >= 1000:
		_grant_ach("shopaholic", "SHOPAHOLIC — 1,000 ◈ SPENT")
	if save_data.daily_streak >= 7:
		_grant_ach("dedicated", "DEDICATED — 7-DAY STREAK")
	menu_layer.get_node("BestLabel").text = "BEST %d   COMBO x%d   GEMS %d   🏆 %d/10" % [
		save_data.high_score, save_data.best_combo, save_data.total_gems,
		save_data.achievements.size()]
	menu_layer.get_node("MissionsLabel").text = "\n".join(missions.summaries())
	# Daily login reward (pays out once per calendar day, escalates with streak).
	var daily: Dictionary = save_data.try_daily_reward()
	var dl: Label = menu_layer.get_node("DailyLabel")
	if daily.claimed:
		dl.text = "DAILY REWARD  +%d ◈   (streak %d)" % [daily.reward, daily.streak]
	else:
		dl.text = ""

func _show_death_screen() -> void:
	# Peek whether this beats the record (actual persistence happens in
	# _finalize_run, once, so a revive doesn't double-count stats).
	var is_best: bool = score > save_data.high_score
	death_layer.show()
	var go_label: Label = death_layer.get_node("GameOverLabel")
	if is_best:
		go_label.text = "NEW BEST!"
		go_label.add_theme_color_override("font_color", Color(1, 0.86, 0.24, 1))
	elif player._in_dumpster:
		go_label.text = "BONK. 🗑️"
		go_label.add_theme_color_override("font_color", Color(1, 0.55, 0.0, 1))
	else:
		go_label.text = "GAME OVER"
		go_label.add_theme_color_override("font_color", Color(1, 0.13, 0.33, 1))
	death_layer.get_node("ScoreLabel").text = "SCORE: %d" % score
	death_layer.get_node("GemsLabel").text = "GEMS: %d" % gem_count
	death_layer.get_node("BestLabel").text = "BEST: %d" % maxi(score, save_data.high_score)
	# Local device leaderboard (PRD §12 "Local Device" — offline top-5).
	# Shown BEFORE _finalize_run records, so this run appears as a "would
	# rank #N" line rather than in the list (revives can still change it).
	if not death_layer.has_node("LocalBests"):
		var lb := Label.new()
		lb.name = "LocalBests"
		lb.add_theme_font_size_override("font_size", 30)
		lb.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0, 0.92))
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.anchor_left = 0.0
		lb.anchor_right = 1.0
		lb.offset_top = 1380.0
		lb.offset_bottom = 1760.0
		death_layer.add_child(lb)
	var rows: PackedStringArray = ["— LOCAL BESTS —"]
	for i in range(save_data.best_runs.size()):
		var r: Dictionary = save_data.best_runs[i]
		var who: String = String(r.get("char", ""))
		rows.append("%d.  %d   %d ft   %s" % [i + 1, int(r.score), int(r.dist),
			who.to_upper() if who != "" else "—"])
	var rank: int = save_data.best_rank(score)
	if rank > 0:
		rows.append("▶ this run ranks #%d" % rank)
	# Career line (John 2026-07-20): lifetime distance + high score. The
	# "vs other players" half waits on Google Play Games leaderboards.
	rows.append("LIFETIME %s ft  ·  HIGH SCORE %s" % [
		_fmt_thousands(save_data.total_distance + int(distance)),
		_fmt_thousands(maxi(save_data.high_score, score))])
	death_layer.get_node("LocalBests").text = "\n".join(rows)
	# Run stat line — gives players context on how the run went
	var stat_parts: Array = []
	if run_near_misses > 0:
		stat_parts.append("%d close call%s" % [run_near_misses, "s" if run_near_misses > 1 else ""])
	if run_max_combo > 1:
		stat_parts.append("×%d combo" % run_max_combo)
	if leap_combo > 0 or (leap_timer <= 0 and leap_combo == 0 and bonus_score > 0):
		pass  # leap already captured in score
	if stat_parts.size() > 0:
		var sl: Label = death_layer.get_node_or_null("StatLabel")
		if sl == null:
			sl = Label.new()
			sl.name = "StatLabel"
			sl.add_theme_font_size_override("font_size", 26)
			sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sl.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0, 0.85))
			sl.anchor_left = 0.0; sl.anchor_right = 1.0
			sl.offset_top = 620; sl.offset_bottom = 660
			death_layer.add_child(sl)
		sl.text = " · ".join(stat_parts)
	else:
		var sl: Label = death_layer.get_node_or_null("StatLabel")
		if sl: sl.text = ""
	# Offer a paid revive while affordable and under the per-run cap.
	var rbtn: Button = death_layer.get_node("ReviveButton")
	var cost: int = revive_cost()
	var revive_cap: int = 4 if selected_char in ["rix", "drhoodie"] else 3
	if revives_used < revive_cap and save_data.total_gems >= cost:
		rbtn.visible = true
		rbtn.text = "REVIVE  ◈%d" % cost
	else:
		rbtn.visible = false

# Record stats + mission progress exactly once when a run truly ends (player
# declines revive and leaves the death screen, or abandons via pause→menu).
func _finalize_run() -> void:
	if run_finalized:
		return
	run_finalized = true
	if _zone_jump_run:
		return   # TEST run: don't record fake distance or feed missions
	save_data.record_run(score, int(distance), gem_count, run_max_combo, selected_char)
	_grant_ach("first_run", "FIRST RUN")
	missions.report("distance", int(distance))
	missions.report("runs", 1)
	missions.report_max("combo", run_max_combo)

func _fmt_thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

func revive_cost() -> int:
	return 40 + revives_used * 40   # 40, 80, 120

func revive() -> void:
	var cost: int = revive_cost()
	if save_data.total_gems < cost:
		return
	save_data.total_gems -= cost
	save_data.gems_spent += cost   # Shopaholic counts revives too (PRD §12 gap closed 7/19)
	save_data.save_game()
	revives_used += 1
	death_layer.hide()
	state = State.PLAYING
	Sfx.play_voice("revive", 1.0, true)
	_clear_spawned()                 # wipe hazards so you don't instantly re-die
	player.revive()
	obstacle_spawner.start(config)
	gem_spawner.start(config)
	gate_spawner.start(config)
	Sfx.start_music()
