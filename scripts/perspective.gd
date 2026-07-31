extends RefCounted

# Loaded via `const Perspective = preload(...)` in the scripts that use it, so it
# doesn't depend on Godot's global class-name cache being built first.

# ---------------------------------------------------------------------------
# TRUE pinhole projection (2026-07-03 rework).
#
# The old version used three separate pow() easings (Y_POW / S_POW / X_POW)
# for approach, scale and lane fan-out. They disagreed with each other, so:
# obstacles slid sideways along bowed lane paths, size grew on a different
# curve than spacing (read as "bunching up" near the player — John's videos),
# and the road flared open late instead of tapering like a real street.
#
# A real camera uses ONE law for everything on the ground plane: screen
# offset from the horizon, lateral spread, and apparent size are ALL
# proportional to 1/distance. weight() is that law, normalized to 1.0 at
# the player plane. screen_y, converge_x and depth_scale share it — which
# is exactly what makes lanes perfectly straight rays out of the vanishing
# point, the same as genuinely-3D runners (Subway Surfers et al).
#
# Gameplay still happens in flat world coords (collision/spawn unchanged).
#
# R_FAR is the main tunable: spawn distance as a multiple of the
# camera→player distance (≈ 12000/1715 from the env_3d camera calibration).
# Bigger = harder compression toward the horizon.
# ---------------------------------------------------------------------------

const VANISH_X: float   = 540.0     # horizon / vanishing point X (screen center)
const HORIZON_Y: float  = 620.0     # screen Y of the horizon — matches env_3d + sky plate pin
const NEAR_Y: float     = 1500.0    # screen Y at the player plane (near)

const SPAWN_WY: float   = -100.0    # world Y where things spawn (far)
const PLAYER_WY: float  = 1500.0    # world Y of the player / collision plane (near)

const NEAR_SCALE: float = 1.0       # size multiplier at the player
const MAX_SCALE: float  = 1.5       # cap when something blows past the camera

# Two tunables shape the pacing (lane straightness is unaffected by either —
# it only needs x/y/scale to share weight(), which they always do):
#   R_FAR  — spawn-plane distance / player-plane distance. Horizon depth.
#   NEAR_A — d(p) slope AT the player plane. Near-field apparent speed.
#            Strict pinhole would use R_FAR-1 (=6) here; that made the last
#            stretch rush ~4x the old game and John called it ("road moving
#            way fast", 2026-07-03). 1.8 ≈ 1.2x the old near-field speed.
# Must keep NEAR_A < R_FAR - 1 (the difference is the quadratic term).
const R_FAR: float = 7.0
const NEAR_A: float = 1.8

# Outer track edges + lane dividers at the NEAR plane (screen X).
const TRACK_LEFT: float  = 135.0
const TRACK_RIGHT: float = 945.0
const DIV_LEFT: float    = 405.0
const DIV_RIGHT: float   = 675.0


# 0.0 at spawn (far), 1.0 at the player plane (near), >1 past the camera.
static func progress(world_y: float) -> float:
	return (world_y - SPAWN_WY) / (PLAYER_WY - SPAWN_WY)

# Projective weight = (camera→player dist) / (camera→point dist).
# 1.0 at the player plane, 1/R_FAR at spawn, →0 toward the horizon.
# d(p) is quadratic in (1-p): slope NEAR_A at the player plane (slow,
# playable near field), steepening toward R_FAR at spawn (deep horizon).
# Past the plane it extends linearly (the parabola would double back).
# The clamp keeps far extrapolation finite and BELOW the screen instead of
# flipping sign and drawing above the horizon.
static func weight(p: float) -> float:
	var q: float = 1.0 - p
	var d: float
	if p > 1.0:
		d = 1.0 + NEAR_A * q
	else:
		d = 1.0 + NEAR_A * q + (R_FAR - 1.0 - NEAR_A) * q * q
	return 1.0 / maxf(d, 0.05)

static func screen_y(p: float) -> float:
	return HORIZON_Y + (NEAR_Y - HORIZON_Y) * weight(p)

# Inverse of screen_y: which progress lands on this screen row. Lets drawers
# subdivide evenly in SCREEN space (constant-height bands). NOTE: rows just
# under the horizon map to p < 0 — beyond the spawn plane. That's meaningful
# for road-texture rows (the street keeps going), so it is NOT clamped.
static func progress_from_screen_y(y: float) -> float:
	var w: float = maxf(y - HORIZON_Y, 0.001) / (NEAR_Y - HORIZON_Y)
	var d: float = 1.0 / w
	if d <= 1.0:
		return 1.0 + (1.0 - d) / NEAR_A
	# Invert the quadratic branch: B*q^2 + NEAR_A*q + (1 - d) = 0, q = 1-p.
	var b: float = R_FAR - 1.0 - NEAR_A
	var q: float = (-NEAR_A + sqrt(NEAR_A * NEAR_A + 4.0 * b * (d - 1.0))) / (2.0 * b)
	return 1.0 - q

static func depth_scale(p: float) -> float:
	return clampf(NEAR_SCALE * weight(p), 0.0, MAX_SCALE)

# Fan a lane's near-plane X out from the vanishing point. Same weight as
# screen_y — that's the invariant that keeps lanes straight. Deliberately
# UNCLAMPED past the player plane (the old clamp froze fan-out at p=1 while
# things kept moving down-screen — one more "slides sideways" artifact).
static func converge_x(lane_x: float, p: float) -> float:
	return VANISH_X + (lane_x - VANISH_X) * weight(p)

# Convenience: full screen position for a world point on a given lane X.
static func project(lane_x: float, world_y: float) -> Vector2:
	var p: float = progress(world_y)
	return Vector2(converge_x(lane_x, p), screen_y(p))
