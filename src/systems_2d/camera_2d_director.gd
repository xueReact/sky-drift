class_name Camera2DDirector
extends Camera2D
## SKY DRIFT V4.0 — Cinema-Grade 2D Director Camera
## Handles smooth title-screen diorama framing, silky exponential follow with velocity look-ahead,
## dynamic panoramic zoom-out during dives & paragliding, and subtle air-buffet (comfort-safe).

var title_mode: bool = false
var _time: float = 0.0
var _target_pos: Vector2 = Vector2.ZERO
var _target_zoom: float = 1.0

func _ready() -> void:
	enabled = true
	position_smoothing_enabled = false # We use our own native-refresh exponential damping for butter-smoothness!

func snap_to(p: Vector2, z: float = 1.0) -> void:
	global_position = p
	zoom = Vector2(z, z)
	_target_pos = p
	_target_zoom = z

func update_camera(delta: float, motion: Motion2D) -> void:
	_time += delta
	var fixed_fov := bool(SettingsManager.get_setting("fixed_fov", false))
	var no_shake := bool(SettingsManager.get_setting("disable_camera_shake", false))

	if title_mode:
		# Museum-grade live diorama framing: stone archway, pine, hanging lantern & traveler on left-third,
		# breathtaking sunlit clouds & distant turquoise cove opening across the right two-thirds!
		_target_pos = motion.cliff_origin + Vector2(310.0, -35.0)
		_target_zoom = 1.02 + sin(_time * 0.25) * 0.015
	else:
		var look_ahead := Vector2.ZERO
		match motion.state:
			Motion2D.State.CLIFF_WALK:
				look_ahead = Vector2(210.0 * motion.facing, -55.0)
				_target_zoom = 1.04
			Motion2D.State.EDGE_LEAP:
				look_ahead = Vector2(220.0, 90.0)
				_target_zoom = 0.94
			Motion2D.State.FREEFALL:
				look_ahead = Vector2(motion.velocity.x * 0.34, clampf(motion.velocity.y * 0.30, 60.0, 230.0))
				_target_zoom = 0.82 if motion.is_diving_fast else 0.88
			Motion2D.State.PARAGLIDER:
				look_ahead = Vector2(motion.velocity.x * 0.42 + 80.0 * motion.facing, 75.0)
				_target_zoom = 0.84
			Motion2D.State.WATER_ENTRY_CUSHION:
				look_ahead = Vector2(motion.velocity.x * 0.25, 130.0)
				_target_zoom = 0.92
			Motion2D.State.UNDERWATER_SWIM:
				look_ahead = motion.velocity * 0.35
				_target_zoom = 0.98
			Motion2D.State.SURFACE_FLOAT:
				look_ahead = Vector2(motion.velocity.x * 0.3, -45.0)
				_target_zoom = 0.96

		if fixed_fov:
			_target_zoom = 0.94
		_target_pos = motion.pos + look_ahead

	var pk := 1.0 - exp(-5.2 * delta)
	var zk := 1.0 - exp(-3.4 * delta)
	global_position = global_position.lerp(_target_pos, pk)
	var nz := lerpf(zoom.x, _target_zoom, zk)
	zoom = Vector2(nz, nz)

	# Subtle tactile air-buffet during high-speed dives (disabled in comfort mode)
	if not no_shake and not title_mode and motion.state == Motion2D.State.FREEFALL and motion.normalized_air_intensity > 0.35:
		var amp := (1.5 + 3.8 * motion.normalized_air_intensity) * (1.4 if motion.is_diving_fast else 1.0)
		offset = Vector2(sin(_time * 21.0) * amp, cos(_time * 18.5) * amp)
	else:
		offset = offset.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
