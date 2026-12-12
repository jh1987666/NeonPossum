extends Node2D

# Distance-based gate spawning — a fixed PIXEL spacing so power-up gates stay
# evenly paced instead of becoming 3x rarer as the world speeds up.

var config: Dictionary
var active: bool = false
var gate_scene: PackedScene

var dist_since_spawn: float = 0.0
var gate_gap_px: float = 7200.0

func _ready() -> void:
	gate_scene = preload("res://scenes/gate.tscn")

func start(cfg: Dictionary) -> void:
	config = cfg
	# Convert the old 12s interval into a constant pixel spacing at start speed
	gate_gap_px = cfg.world.start_speed * cfg.gates.spawn_interval
	dist_since_spawn = 0.0
	# DEBUG hook: NP_GATE_SOON=1 spawns the first gate ~immediately after run
	# start (headless gate-ART checks — NP_FORCE_GATE only picks the TYPE,
	# it never spawns visible art, and the NP_AUTO bot dies before a natural
	# gate appears).
	if OS.get_environment("NP_GATE_SOON") != "":
		dist_since_spawn = gate_gap_px - 200.0
	active = true
	for child in get_children():
		child.queue_free()

func stop() -> void:
	active = false

func _process(delta: float) -> void:
	if not active:
		return
	dist_since_spawn += _get_main().get_speed() * delta
	if dist_since_spawn >= gate_gap_px:
		dist_since_spawn = 0.0
		_spawn_gate()

func _spawn_gate() -> void:
	var types: Array = config.gates.types
	var t: Dictionary = types[randi() % types.size()]
	# DEBUG hook: NP_FORCE_GATE=<id> forces every gate to that powerup
	# (headless ride-visual checks — mirrors NP_FORCE_OBS). No-op when unset.
	var forced: String = OS.get_environment("NP_FORCE_GATE")
	if forced != "":
		for ft in types:
			if ft.get("id", "") == forced:
				t = ft
				break
	var lane: int = _pick_clear_lane()
	var gate: Node2D = gate_scene.instantiate()
	add_child(gate)
	gate.setup(t, lane, _get_main().get_speed(), config.gates)
	gate.activated.connect(_on_gate_activated)

# Gates and obstacles BOTH spawn at y=-100 and ride the same world speed, so a
# gate that picks a lane already holding a parked obstacle stays tucked behind
# it the whole way down — invisible until it's too late to swerve for it (John
# 7/30: "ensure the placement is dialed in so it doesn't end up directly under
# or behind something"). Score each lane by the nearest obstacle's depth and
# take the clearest; ties break randomly so gates don't favour one lane.
const SPAWN_Y: float = -100.0
const CLEAR_WINDOW: float = 1500.0   # depth band that reads as "same place"

func _pick_clear_lane() -> int:
	var main: Node = _get_main()
	if main == null or not main.has_method("get_speed"):
		return randi() % 3
	var spawner: Node = main.get("obstacle_spawner")
	if spawner == null:
		return randi() % 3
	var busy := [0.0, 0.0, 0.0]
	for obs in spawner.get_children():
		if not (obs is Node2D):
			continue
		var lns = obs.get("lanes")
		if lns == null:
			continue
		# Only obstacles still at/behind the gate's spawn depth can shadow it;
		# ones already past the spawn plane are ahead and will pull away.
		var dy: float = absf(float(obs.position.y) - SPAWN_Y)
		if dy > CLEAR_WINDOW:
			continue
		var weight: float = 1.0 - dy / CLEAR_WINDOW
		# A tall 2-lane occluder (bus/train) hides a gate completely, not just
		# partially — weight it hard so we never share its lanes.
		var ot = obs.get("obstacle_type")
		if ot is Dictionary and int(ot.get("lanes", 1)) >= 2:
			weight += 1.0
		for ln in lns:
			var li: int = int(ln)
			if li >= 0 and li < 3:
				busy[li] = maxf(busy[li], weight)
	var best: float = busy.min()
	var open_lanes: Array[int] = []
	for i in range(3):
		if busy[i] <= best + 0.001:
			open_lanes.append(i)
	return open_lanes[randi() % open_lanes.size()]

func _on_gate_activated(gate_type: String) -> void:
	_get_main().on_gate_activated(gate_type)

func _get_main() -> Node:
	return get_parent()
