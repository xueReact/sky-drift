class_name SafetySystem
extends Node
## High-priority virtual protection monitor.
## Cannot be disabled by any player input, camera mode, or world configuration.
## Guarantees smooth boundary return, automatic pre-endpoint deceleration, and gentle capture.

signal protection_engaged(reason: String)
signal boundary_guided(offset_ratio: float)

const MIN_SAFE_FLOOR_CLEARANCE := 2.4

var world_bounds_radius: float = 520.0
var min_safe_y: float = -40.0
var protection_active: bool = false
var last_protection_reason: String = ""

func enforce_corridor(local_offset: Vector2, profile: MotionProfile, delta: float) -> Vector2:
	var clamped := local_offset
	var rx := absf(local_offset.x) / maxf(profile.max_lateral_offset, 1.0)
	var ry := absf(local_offset.y) / maxf(profile.max_vertical_offset, 1.0)
	if rx > 0.85 or ry > 0.85:
		boundary_guided.emit(maxf(rx, ry))
		# Elastic airflow cushion gently nudging back inside safe scenic channel
		clamped.x = lerpf(clamped.x, clampf(clamped.x, -profile.max_lateral_offset * 0.82, profile.max_lateral_offset * 0.82), clampf(delta * 4.0, 0.0, 1.0))
		clamped.y = lerpf(clamped.y, clampf(clamped.y, -profile.max_vertical_offset * 0.82, profile.max_vertical_offset * 0.82), clampf(delta * 4.0, 0.0, 1.0))
	clamped.x = clampf(clamped.x, -profile.max_lateral_offset, profile.max_lateral_offset)
	clamped.y = clampf(clamped.y, -profile.max_vertical_offset, profile.max_vertical_offset)
	return clamped

func enforce_world_position(pos: Vector3, deck_spawn: Vector3) -> Dictionary:
	# Never allow out-of-bounds escape or unintended floor penetration.
	if pos.length() > world_bounds_radius or pos.y < min_safe_y:
		protection_active = true
		last_protection_reason = "boundary_return"
		protection_engaged.emit(last_protection_reason)
		return {"reset_to_deck": true, "position": deck_spawn}
	return {"reset_to_deck": false, "position": pos}

func should_engage_deceleration(progress_t: float, profile: MotionProfile) -> bool:
	return progress_t >= profile.decel_start_t

func should_engage_capture(progress_t: float, profile: MotionProfile) -> bool:
	return progress_t >= profile.capture_start_t
