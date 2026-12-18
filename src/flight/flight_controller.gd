class_name FlightController
extends Node
## Unified 6-state virtual aerial exploration controller using fixed physics stepping.
## Decouples player viewing orientation from scenic flight trajectory.

signal state_changed(old_state: int, new_state: int)
signal progress_updated(progress: float, normalized_intensity: float)
signal reveal_triggered
signal capture_entered(capture_type: String)
signal flight_completed

enum State {
	IDLE_OBSERVE = 0,
	DEPARTING = 1,
	CRUISING = 2,
	DECELERATING = 3,
	SAFE_CAPTURE = 4,
	COMPLETED = 5,
}

var state: int = State.IDLE_OBSERVE
var profile: MotionProfile = MotionProfile.new()
var safety: SafetySystem = null
var path_3d: Path3D = null
var capture_type: String = "protected_water_portal"
var reveal_progress_t: float = 0.34

# Runtime kinematic state (virtual units, fixed physics step)
var progress_t: float = 0.0
var depart_timer: float = 0.0
var normalized_intensity: float = 0.0
var lateral_offset: Vector2 = Vector2.ZERO
var lateral_velocity: Vector2 = Vector2.ZERO
var bank_angle: float = 0.0
var pitch_drift: float = 0.0
var current_world_pos: Vector3 = Vector3.ZERO
var current_forward: Vector3 = Vector3.FORWARD
var deck_origin: Vector3 = Vector3.ZERO
var deck_bounds_half: Vector2 = Vector2(3.4, 3.0)
var deck_local_pos: Vector3 = Vector3(0.0, 0.0, 1.2)
var deck_departure_z: float = -2.2
var near_departure_gate: bool = false
var reveal_fired: bool = false
var capture_fired: bool = false
var post_capture_timer: float = 0.0
var underwater_mode: bool = false
var sightseeing_auto: bool = false

# World-specific post-capture behavior
var capture_anchor_pos: Vector3 = Vector3.ZERO
var capture_glide_radius: float = 16.0

func setup(p_path: Path3D, p_deck_origin: Vector3, p_profile: MotionProfile, p_safety: SafetySystem, p_capture_type: String, p_reveal_t: float = 0.34) -> void:
	path_3d = p_path
	deck_origin = p_deck_origin
	profile = p_profile
	safety = p_safety
	capture_type = p_capture_type
	reveal_progress_t = p_reveal_t
	reset_to_deck()

func reset_to_deck() -> void:
	var old := state
	state = State.IDLE_OBSERVE
	progress_t = 0.0
	depart_timer = 0.0
	normalized_intensity = 0.0
	lateral_offset = Vector2.ZERO
	lateral_velocity = Vector2.ZERO
	bank_angle = 0.0
	pitch_drift = 0.0
	deck_local_pos = Vector3(0.0, 0.0, 1.4)
	current_world_pos = deck_origin + deck_local_pos
	current_forward = Vector3(0.0, -0.15, -1.0).normalized()
	reveal_fired = false
	capture_fired = false
	post_capture_timer = 0.0
	underwater_mode = false
	near_departure_gate = false
	state_changed.emit(old, state)

func request_depart() -> bool:
	if state != State.IDLE_OBSERVE:
		return false
	_transition(State.DEPARTING)
	depart_timer = 0.0
	progress_t = 0.0
	lateral_offset = Vector2.ZERO
	lateral_velocity = Vector2.ZERO
	return true

func step_physics(delta: float, move_input: Vector2, look_yaw: float) -> void:
	if path_3d == null or path_3d.curve == null or path_3d.curve.get_baked_length() <= 0.1:
		return

	match state:
		State.IDLE_OBSERVE:
			_step_observe(delta, move_input, look_yaw)
		State.DEPARTING:
			_step_departing(delta)
		State.CRUISING:
			_step_cruising(delta, move_input)
		State.DECELERATING:
			_step_decelerating(delta, move_input)
		State.SAFE_CAPTURE:
			_step_safe_capture(delta, move_input)
		State.COMPLETED:
			_step_completed(delta, move_input)

	# SafetySystem absolute invariant check
	if safety != null:
		var check := safety.enforce_world_position(current_world_pos, deck_origin + Vector3(0, 0, 1.4))
		if bool(check["reset_to_deck"]):
			reset_to_deck()

	progress_updated.emit(progress_t, normalized_intensity)

func _step_observe(delta: float, move_input: Vector2, look_yaw: float) -> void:
	normalized_intensity = lerpf(normalized_intensity, 0.0, delta * 5.0)
	bank_angle = lerpf(bank_angle, 0.0, delta * 6.0)
	var walk_speed := 3.6
	var forward := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	var right := Vector3(cos(look_yaw), 0.0, -sin(look_yaw))
	var wish := (forward * (-move_input.y) + right * move_input.x)
	if wish.length() > 1.0:
		wish = wish.normalized()
	deck_local_pos += wish * walk_speed * delta
	deck_local_pos.x = clampf(deck_local_pos.x, -deck_bounds_half.x, deck_bounds_half.x)
	deck_local_pos.z = clampf(deck_local_pos.z, -deck_bounds_half.y, deck_bounds_half.y)
	deck_local_pos.y = 0.0
	current_world_pos = deck_origin + deck_local_pos
	near_departure_gate = deck_local_pos.z <= deck_departure_z + 1.8

func _step_departing(delta: float) -> void:
	depart_timer += delta
	var u := clampf(depart_timer / maxf(profile.depart_duration, 0.5), 0.0, 1.0)
	var ease_u := u * u * (3.0 - 2.0 * u)
	var start_pos := deck_origin + deck_local_pos
	var curve_start := _sample_curve_pos(0.025)
	current_world_pos = start_pos.lerp(curve_start, ease_u)
	current_forward = _sample_curve_tangent(0.025)
	normalized_intensity = lerpf(0.0, 0.42, ease_u)
	progress_t = lerpf(0.0, 0.025, ease_u)
	bank_angle = lerpf(bank_angle, 0.0, delta * 4.0)
	if u >= 1.0:
		_transition(State.CRUISING)

func _step_cruising(delta: float, move_input: Vector2) -> void:
	var dt_progress := delta / maxf(profile.route_duration, 10.0)
	# Smooth acceleration curve: gentle start, rich sustained cruise
	var speed_curve := 0.65 + 0.55 * sin(clampf(progress_t / profile.decel_start_t, 0.0, 1.0) * PI * 0.85)
	progress_t = minf(progress_t + dt_progress * speed_curve, 1.0)
	normalized_intensity = lerpf(normalized_intensity, clampf(0.45 + 0.55 * speed_curve * 0.8, 0.0, 1.0), delta * 2.5)

	var effective_input := Vector2.ZERO if sightseeing_auto else move_input
	_update_steering(delta, effective_input, 1.0)
	_apply_path_transform(progress_t, delta)

	if not reveal_fired and progress_t >= reveal_progress_t:
		reveal_fired = true
		reveal_triggered.emit()

	if safety != null and safety.should_engage_deceleration(progress_t, profile):
		_transition(State.DECELERATING)
	elif progress_t >= profile.decel_start_t:
		_transition(State.DECELERATING)

func _step_decelerating(delta: float, move_input: Vector2) -> void:
	var decel_span := maxf(profile.capture_start_t - profile.decel_start_t, 0.05)
	var decel_u := clampf((progress_t - profile.decel_start_t) / decel_span, 0.0, 1.0)
	var speed_factor := lerpf(0.85, 0.28, decel_u * decel_u)
	progress_t = minf(progress_t + (delta / maxf(profile.route_duration, 10.0)) * speed_factor, 1.0)
	normalized_intensity = lerpf(normalized_intensity, lerpf(0.65, 0.16, decel_u), delta * 3.0)

	# Gradually center lateral offset into the glowing capture portal
	lateral_offset = lateral_offset.lerp(Vector2.ZERO, clampf(delta * 2.2, 0.0, 1.0))
	lateral_velocity = lateral_velocity.lerp(Vector2.ZERO, clampf(delta * 3.0, 0.0, 1.0))
	var damped_input := (Vector2.ZERO if sightseeing_auto else move_input) * (1.0 - decel_u) * 0.35
	_update_steering(delta, damped_input, 0.35)
	_apply_path_transform(progress_t, delta)

	if safety != null and safety.should_engage_capture(progress_t, profile):
		_enter_safe_capture()
	elif progress_t >= profile.capture_start_t:
		_enter_safe_capture()

func _enter_safe_capture() -> void:
	_transition(State.SAFE_CAPTURE)
	post_capture_timer = 0.0
	capture_anchor_pos = _sample_curve_pos(1.0)
	if not capture_fired:
		capture_fired = true
		capture_entered.emit(capture_type)

func _step_safe_capture(delta: float, _move_input: Vector2) -> void:
	post_capture_timer += delta
	var cap_span := maxf(1.0 - profile.capture_start_t, 0.05)
	var rate := (delta / maxf(profile.route_duration, 10.0)) * 0.32
	progress_t = minf(progress_t + rate, 1.0)
	var cap_u := clampf((progress_t - profile.capture_start_t) / cap_span, 0.0, 1.0)

	normalized_intensity = lerpf(normalized_intensity, 0.08, delta * 3.2)
	lateral_offset = lateral_offset.lerp(Vector2.ZERO, clampf(delta * 3.5, 0.0, 1.0))
	bank_angle = lerpf(bank_angle, 0.0, delta * 4.5)
	_apply_path_transform(progress_t, delta)

	if capture_type == "protected_water_portal" and cap_u > 0.45:
		underwater_mode = true

	if progress_t >= 0.999 and post_capture_timer >= 3.2:
		capture_anchor_pos = current_world_pos
		_transition(State.COMPLETED)
		flight_completed.emit()

func _step_completed(delta: float, move_input: Vector2) -> void:
	post_capture_timer += delta
	normalized_intensity = lerpf(normalized_intensity, 0.04, delta * 2.5)
	bank_angle = lerpf(bank_angle, 0.0, delta * 4.0)

	match capture_type:
		"protected_water_portal":
			# Gentle weightless underwater / surface viewing drift
			underwater_mode = true
			var t := post_capture_timer
			var drift := Vector3(sin(t * 0.28) * 6.0, sin(t * 0.55) * 0.65, cos(t * 0.24) * 6.0)
			current_world_pos = current_world_pos.lerp(capture_anchor_pos + drift, clampf(delta * 1.4, 0.0, 1.0))
		"floating_flower_canopy":
			# Protected low-altitude gentle gliding above the valley blossoms
			var t := post_capture_timer
			var orbit := Vector3(sin(t * 0.22) * capture_glide_radius, 2.2 + sin(t * 0.6) * 0.5, cos(t * 0.22) * capture_glide_radius - capture_glide_radius)
			current_world_pos = current_world_pos.lerp(capture_anchor_pos + orbit, clampf(delta * 1.2, 0.0, 1.0))
		_:
			# Starlight ring / lunar sanctuary gentle panoramic hover
			var t := post_capture_timer
			var sway := Vector3(sin(t * 0.25) * 4.0, sin(t * 0.5) * 0.45, cos(t * 0.25) * 3.0)
			current_world_pos = current_world_pos.lerp(capture_anchor_pos + sway, clampf(delta * 1.3, 0.0, 1.0))

	if move_input.length() > 0.05:
		capture_anchor_pos.x += move_input.x * delta * 3.0
		capture_anchor_pos.z += move_input.y * delta * 3.0

func _update_steering(delta: float, move_input: Vector2, authority: float) -> void:
	var target_vel := Vector2(move_input.x * 11.0, -move_input.y * 5.2) * authority
	lateral_velocity = lateral_velocity.lerp(target_vel, clampf(delta * profile.steer_responsiveness, 0.0, 1.0))
	if move_input.length() < 0.05:
		lateral_velocity = lateral_velocity.lerp(Vector2.ZERO, clampf(delta * profile.air_drag * 0.5, 0.0, 1.0))
	lateral_offset += lateral_velocity * delta
	if safety != null:
		lateral_offset = safety.enforce_corridor(lateral_offset, profile, delta)
	var target_bank := clampf(-lateral_velocity.x * 0.032, -profile.bank_strength, profile.bank_strength)
	bank_angle = lerpf(bank_angle, target_bank, clampf(delta * 4.5, 0.0, 1.0))

func _apply_path_transform(t: float, _delta: float) -> void:
	var base_pos := _sample_curve_pos(t)
	var tangent := _sample_curve_tangent(t)
	current_forward = tangent
	var right := tangent.cross(Vector3.UP)
	if right.length() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(tangent).normalized()
	var bob := sin(Time.get_ticks_msec() * 0.001 * profile.float_bob_freq * TAU) * profile.float_bob_amp * normalized_intensity
	current_world_pos = base_pos + right * lateral_offset.x + up * (lateral_offset.y + bob)

func _sample_curve_pos(t: float) -> Vector3:
	var length := path_3d.curve.get_baked_length()
	var local_p := path_3d.curve.sample_baked(clampf(t, 0.0, 1.0) * length, true)
	return path_3d.to_global(local_p)

func _sample_curve_tangent(t: float) -> Vector3:
	var t0 := clampf(t, 0.0, 0.995)
	var t1 := clampf(t0 + 0.005, 0.005, 1.0)
	var p0 := _sample_curve_pos(t0)
	var p1 := _sample_curve_pos(t1)
	var d := p1 - p0
	return d.normalized() if d.length() > 0.0001 else Vector3.FORWARD

func _transition(new_state: int) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	state_changed.emit(old, new_state)

func get_state_label() -> String:
	match state:
		State.IDLE_OBSERVE: return "观景舱自由观察"
		State.DEPARTING: return "正在进入云端通道"
		State.CRUISING: return "云端漫游中"
		State.DECELERATING: return "保护气流减速中"
		State.SAFE_CAPTURE: return "奇幻安全承接"
		State.COMPLETED: return "静赏全景"
	return ""
