class_name FlightController
extends Node
## Silky-smooth frame-rate-independent 3D freefall + deployable paraglider flight physics.
## Runs in _process with exponential smoothing (zero 60Hz micro-stutter on high-refresh monitors).
## Supports player-controlled dive speed (0.5x..2.0x), Shift aero-dive boost, Ctrl air-brake,
## Space deploy/stow 3D Paraglider Wing, thermal updrafts, and mandatory automatic safe capture.

signal state_changed(old_state: int, new_state: int)
signal progress_updated(progress: float, normalized_intensity: float)
signal reveal_triggered
signal capture_entered(capture_type: String)
signal flight_completed
signal paraglider_toggled(deployed: bool)
signal speed_scale_changed(speed_mult: float)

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
var reveal_progress_t: float = 0.30

# World vertical geometry parameters (tall dramatic drop!)
var deck_origin: Vector3 = Vector3(0.0, 210.0, 110.0)
var capture_surface_y: float = 0.0
var capture_center_xz: Vector2 = Vector2(0.0, -70.0)
var gravity_scale: float = 1.0 # 0.36 for Lunar low gravity
var thermal_columns: Array[Dictionary] = [] # [{pos: Vector3, radius: float, height: float, lift: float}]

# Real-time 3D velocity & silky pose state
var current_world_pos: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var current_forward: Vector3 = Vector3.FORWARD
var normalized_intensity: float = 0.0
var progress_t: float = 0.0
var bank_angle: float = 0.0
var pitch_angle: float = 0.0
var speed_multiplier: float = 1.0 # Player-adjustable 0.5x .. 2.0x
var paraglider_open: bool = false
var canopy_inflate: float = 0.0 # 0..1 smooth animation value
var is_diving_fast: bool = false
var is_braking: bool = false
var in_thermal: bool = false

# Observation deck smooth walk kinematics
var deck_bounds_half: Vector2 = Vector2(3.6, 3.6)
var deck_local_pos: Vector3 = Vector3(0.0, 0.0, 1.4)
var _deck_walk_vel: Vector3 = Vector3.ZERO
var near_departure_gate: bool = false

var depart_timer: float = 0.0
var _depart_start_pos: Vector3 = Vector3.ZERO
var _depart_launch_vel: Vector3 = Vector3.ZERO
var reveal_fired: bool = false
var capture_fired: bool = false
var post_capture_timer: float = 0.0
var underwater_mode: bool = false
var sightseeing_auto: bool = false
var capture_anchor_pos: Vector3 = Vector3.ZERO
var start_with_glider: bool = false

func setup(p_path: Path3D, p_deck_origin: Vector3, p_profile: MotionProfile, p_safety: SafetySystem, p_capture_type: String, p_reveal_t: float = 0.30) -> void:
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
	velocity = Vector3.ZERO
	_deck_walk_vel = Vector3.ZERO
	bank_angle = 0.0
	pitch_angle = 0.0
	paraglider_open = false
	canopy_inflate = 0.0
	is_diving_fast = false
	is_braking = false
	in_thermal = false
	deck_local_pos = Vector3(0.0, 0.0, 1.2)
	current_world_pos = deck_origin + deck_local_pos
	current_forward = Vector3(0.0, -0.15, -1.0).normalized()
	reveal_fired = false
	capture_fired = false
	post_capture_timer = 0.0
	underwater_mode = false
	near_departure_gate = false
	state_changed.emit(old, state)

func adjust_speed_multiplier(delta_step: float) -> void:
	speed_multiplier = clampf(snappedf(speed_multiplier + delta_step, 0.1), 0.5, 2.0)
	speed_scale_changed.emit(speed_multiplier)

func toggle_paraglider() -> bool:
	if state not in [State.CRUISING, State.DECELERATING, State.DEPARTING]:
		return false
	paraglider_open = not paraglider_open
	if paraglider_open:
		# Smooth aerodynamic flare bounce when canopy inflates
		velocity.y = maxf(velocity.y * 0.42, -14.0)
	paraglider_toggled.emit(paraglider_open)
	return paraglider_open

func request_depart(look_yaw: float = 0.0) -> bool:
	if state != State.IDLE_OBSERVE:
		return false
	_transition(State.DEPARTING)
	depart_timer = 0.0
	_depart_start_pos = current_world_pos
	var fwd := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	_depart_launch_vel = fwd * 18.0 + Vector3(0.0, 4.8, 0.0) # Smooth athletic leap forward & slightly up over the rail
	velocity = _depart_launch_vel
	paraglider_open = start_with_glider
	if paraglider_open:
		paraglider_toggled.emit(true)
	return true

func step_smooth(delta: float, move_input: Vector2, look_yaw: float, dive_held: bool, brake_held: bool) -> void:
	var dt := minf(delta, 0.035)
	if dt <= 0.00001:
		return

	is_diving_fast = dive_held and not paraglider_open
	is_braking = brake_held

	# Smooth canopy inflation animation
	var target_inflate := 1.0 if paraglider_open else 0.0
	canopy_inflate = lerpf(canopy_inflate, target_inflate, 1.0 - exp(-7.5 * dt))

	match state:
		State.IDLE_OBSERVE:
			_step_observe(dt, move_input, look_yaw)
		State.DEPARTING:
			_step_departing(dt, move_input, look_yaw)
		State.CRUISING:
			_step_freefall_or_glide(dt, move_input, look_yaw)
		State.DECELERATING:
			_step_decelerating(dt, move_input, look_yaw)
		State.SAFE_CAPTURE:
			_step_safe_capture(dt, move_input, look_yaw)
		State.COMPLETED:
			_step_completed(dt, move_input, look_yaw)

	# Compute normalized intensity (0..1) directly from actual 3D speed for wind VFX, FOV, hands & sound!
	var speed := velocity.length()
	var target_int := clampf((speed - 6.0) / 76.0, 0.0, 1.0)
	normalized_intensity = lerpf(normalized_intensity, target_int, 1.0 - exp(-6.0 * dt))

	# Progress ratio based on vertical descent from deck_origin.y down to capture_surface_y
	var total_drop := maxf(deck_origin.y - capture_surface_y, 30.0)
	var cur_drop := clampf(deck_origin.y - current_world_pos.y, 0.0, total_drop)
	if state != State.IDLE_OBSERVE:
		progress_t = maxf(progress_t, clampf(cur_drop / total_drop, 0.0, 1.0))

	# SafetySystem absolute world boundary guard
	if safety != null:
		var check := safety.enforce_world_position(current_world_pos, deck_origin + Vector3(0, 0, 1.2))
		if bool(check["reset_to_deck"]):
			reset_to_deck()

	progress_updated.emit(progress_t, normalized_intensity)

func _step_observe(dt: float, move_input: Vector2, look_yaw: float) -> void:
	bank_angle = lerpf(bank_angle, 0.0, 1.0 - exp(-8.0 * dt))
	pitch_angle = lerpf(pitch_angle, 0.0, 1.0 - exp(-8.0 * dt))
	var forward := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	var right := Vector3(cos(look_yaw), 0.0, -sin(look_yaw))
	var wish := forward * (-move_input.y) + right * move_input.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	var target_vel := wish * 4.4
	_deck_walk_vel = _deck_walk_vel.lerp(target_vel, 1.0 - exp(-12.0 * dt))
	deck_local_pos += _deck_walk_vel * dt
	deck_local_pos.x = clampf(deck_local_pos.x, -deck_bounds_half.x, deck_bounds_half.x)
	deck_local_pos.z = clampf(deck_local_pos.z, -deck_bounds_half.y - 1.0, deck_bounds_half.y)
	deck_local_pos.y = 0.0
	current_world_pos = deck_origin + deck_local_pos
	velocity = _deck_walk_vel
	near_departure_gate = deck_local_pos.z < -1.4

	# Intuitive auto-leap when walking straight out through the glowing open front portal!
	if deck_local_pos.z < -3.35 and absf(deck_local_pos.x) < 2.2:
		request_depart(look_yaw)

func _step_departing(dt: float, _move_input: Vector2, look_yaw: float) -> void:
	depart_timer += dt
	var grav := 34.0 * gravity_scale * speed_multiplier
	velocity.y -= grav * dt
	current_world_pos += velocity * dt
	current_forward = Vector3(-sin(look_yaw), clampf(velocity.y * 0.02, -0.7, 0.2), -cos(look_yaw)).normalized()
	if depart_timer >= 0.65:
		_transition(State.CRUISING)

func _step_freefall_or_glide(dt: float, move_input: Vector2, look_yaw: float) -> void:
	var fwd_flat := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	var right_flat := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()

	# Check if inside any glowing thermal updraft column
	in_thermal = false
	var thermal_lift := 0.0
	for th in thermal_columns:
		var tp: Vector3 = th["pos"]
		var d_xz := Vector2(current_world_pos.x - tp.x, current_world_pos.z - tp.z).length()
		if d_xz < float(th["radius"]) and current_world_pos.y >= tp.y and current_world_pos.y <= tp.y + float(th["height"]):
			in_thermal = true
			thermal_lift = float(th.get("lift", 24.0))
			break

	# Sightseeing auto-pilot softly steers toward scenic landmarks & capture zone
	var steer := move_input
	if sightseeing_auto:
		var to_cap := Vector2(capture_center_xz.x - current_world_pos.x, capture_center_xz.y - current_world_pos.z)
		if to_cap.length() > 14.0:
			var desired_dir := to_cap.normalized()
			var fwd2 := Vector2(fwd_flat.x, fwd_flat.z)
			var right2 := Vector2(right_flat.x, right_flat.z)
			steer = Vector2(desired_dir.dot(right2) * 0.65, -desired_dir.dot(fwd2) * 0.65)

	var gentle_factor := 0.62 if bool(SettingsManager.get_setting("gentle_tour_speed", false)) else 1.0
	var sm := speed_multiplier * gentle_factor

	if paraglider_open:
		# Authentic soaring 3D Paraglider aerodynamics!
		var cruise_fwd := (28.0 + (-steer.y) * 14.0) * clampf(sm, 0.7, 1.45)
		if is_braking:
			cruise_fwd *= 0.55
		var target_vx_vz := fwd_flat * cruise_fwd + right_flat * (steer.x * 18.0)
		var horiz := Vector3(velocity.x, 0.0, velocity.z).lerp(target_vx_vz, 1.0 - exp(-3.4 * dt))
		velocity.x = horiz.x
		velocity.z = horiz.z

		var target_sink := (-6.2 - maxf(0.0, -steer.y) * 4.5) * gravity_scale * clampf(sm, 0.65, 1.4)
		if is_braking:
			target_sink *= 0.65
		if in_thermal:
			target_sink = thermal_lift * 0.72
		velocity.y = lerpf(velocity.y, target_sink, 1.0 - exp(-4.2 * dt))

		var target_bank := clampf(-steer.x * 0.44, -0.48, 0.48)
		bank_angle = lerpf(bank_angle, target_bank, 1.0 - exp(-5.2 * dt))
		pitch_angle = lerpf(pitch_angle, clampf(-steer.y * 0.18, -0.22, 0.22), 1.0 - exp(-4.5 * dt))
	else:
		# VISCERAL HIGH-SPEED FREEFALL / SKYDIVING PHYSICS!
		# Fast gravitational acceleration + player-adjustable terminal speed (0.5x..2.0x) + Shift dive tuck!
		var dive_mult := 1.55 if is_diving_fast else (0.55 if is_braking else 1.0)
		var g_accel := 44.0 * gravity_scale * sm * dive_mult
		var terminal_vy := -68.0 * sqrt(gravity_scale) * sm * dive_mult

		# Accelerate rapidly toward terminal dive velocity
		if velocity.y > terminal_vy:
			velocity.y = maxf(terminal_vy, velocity.y - g_accel * dt)
		else:
			velocity.y = lerpf(velocity.y, terminal_vy, 1.0 - exp(-3.6 * dt))

		if in_thermal:
			velocity.y += thermal_lift * 0.45 * dt

		# Responsive aerodynamic body-tracking horizontal flight (WASD glides smoothly toward where you look)
		var base_drift := 12.0 * sm
		var steer_speed := (34.0 if is_diving_fast else 26.0) * sm
		var target_horiz := fwd_flat * (base_drift + (-steer.y) * steer_speed) + right_flat * (steer.x * steer_speed)
		var horiz := Vector3(velocity.x, 0.0, velocity.z).lerp(target_horiz, 1.0 - exp(-3.8 * dt))
		velocity.x = horiz.x
		velocity.z = horiz.z

		var target_bank := clampf(-steer.x * 0.36, -0.42, 0.42)
		bank_angle = lerpf(bank_angle, target_bank, 1.0 - exp(-6.5 * dt))
		pitch_angle = lerpf(pitch_angle, -0.55 if is_diving_fast else -0.25, 1.0 - exp(-5.0 * dt))

	# Gentle horizontal corridor boundary cushion so player never drifts off the edge of the world
	var horiz_r := Vector2(current_world_pos.x, current_world_pos.z + 60.0).length()
	if horiz_r > 235.0:
		var inward := Vector2(-current_world_pos.x, -(current_world_pos.z + 60.0)).normalized()
		velocity.x += inward.x * 28.0 * dt
		velocity.z += inward.y * 28.0 * dt

	current_world_pos += velocity * dt
	if velocity.length() > 1.0:
		current_forward = current_forward.lerp(velocity.normalized(), 1.0 - exp(-6.0 * dt)).normalized()

	# Landscape reveal event triggers smoothly ~30% down the drop
	if not reveal_fired and progress_t >= reveal_progress_t:
		reveal_fired = true
		reveal_triggered.emit()

	# Mandatory Automatic Safety Deceleration triggers well before reaching surface!
	var alt_above_surface := current_world_pos.y - capture_surface_y
	var brake_alt := 42.0 if not paraglider_open else 22.0
	if alt_above_surface <= brake_alt and velocity.y < 0.0:
		_transition(State.DECELERATING)

func _step_decelerating(dt: float, move_input: Vector2, look_yaw: float) -> void:
	# Smooth luminous airflow cushion braking vertical dive before water/cloud/hover capture
	var alt := current_world_pos.y - capture_surface_y
	var fwd_flat := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	var right_flat := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()

	var target_vy := clampf(-alt * 0.72 - 3.5, -24.0, -4.5)
	velocity.y = lerpf(velocity.y, target_vy, 1.0 - exp(-5.2 * dt))
	var target_horiz := (fwd_flat * (-move_input.y * 12.0) + right_flat * (move_input.x * 12.0))
	velocity.x = lerpf(velocity.x, target_horiz.x, 1.0 - exp(-3.5 * dt))
	velocity.z = lerpf(velocity.z, target_horiz.z, 1.0 - exp(-3.5 * dt))
	bank_angle = lerpf(bank_angle, 0.0, 1.0 - exp(-6.0 * dt))
	pitch_angle = lerpf(pitch_angle, 0.0, 1.0 - exp(-5.0 * dt))

	current_world_pos += velocity * dt
	if velocity.length() > 0.5:
		current_forward = current_forward.lerp(velocity.normalized(), 1.0 - exp(-5.0 * dt)).normalized()

	if alt <= 3.2:
		_enter_safe_capture()

func _enter_safe_capture() -> void:
	paraglider_open = false
	paraglider_toggled.emit(false)
	_transition(State.SAFE_CAPTURE)
	post_capture_timer = 0.0
	capture_anchor_pos = current_world_pos
	if not capture_fired:
		capture_fired = true
		capture_entered.emit(capture_type)
	# Give world-specific magical capture impulse!
	if capture_type == "cloud_bed_bounce":
		velocity.y = 22.0 # Weightless joyful cloud bounce!
	elif capture_type == "protected_water_portal":
		velocity.y = -7.5 # Smooth exhilarating plunge beneath the crystal surface!

func _step_safe_capture(dt: float, move_input: Vector2, look_yaw: float) -> void:
	post_capture_timer += dt
	bank_angle = lerpf(bank_angle, 0.0, 1.0 - exp(-6.0 * dt))
	var fwd := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	var right := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()

	match capture_type:
		"protected_water_portal":
			# Plunge smoothly down to -4.5m underwater, then float weightlessly in crystal water
			underwater_mode = current_world_pos.y < capture_surface_y - 0.15
			var target_y := capture_surface_y - 3.6 + sin(post_capture_timer * 1.1) * 0.65
			velocity.y = lerpf(velocity.y, (target_y - current_world_pos.y) * 2.2, 1.0 - exp(-4.5 * dt))
			var swim := (fwd * (-move_input.y) + right * move_input.x) * 7.0
			velocity.x = lerpf(velocity.x, swim.x, 1.0 - exp(-3.5 * dt))
			velocity.z = lerpf(velocity.z, swim.z, 1.0 - exp(-3.5 * dt))
		"cloud_bed_bounce":
			# Elastic dreamlike cloud rebound floating softly upward & hovering
			var target_y := capture_surface_y + 16.0 + sin(post_capture_timer * 1.2) * 2.5
			velocity.y = lerpf(velocity.y, (target_y - current_world_pos.y) * 1.4, 1.0 - exp(-2.8 * dt))
			var drift := (fwd * (-move_input.y) + right * move_input.x) * 10.0
			velocity.x = lerpf(velocity.x, drift.x, 1.0 - exp(-3.0 * dt))
			velocity.z = lerpf(velocity.z, drift.z, 1.0 - exp(-3.0 * dt))
		_:
			# Hover-cushion / flower glide / starlight ring gentle sanctuary hover
			var target_y := capture_surface_y + 4.5 + sin(post_capture_timer * 1.1) * 0.7
			velocity.y = lerpf(velocity.y, (target_y - current_world_pos.y) * 2.4, 1.0 - exp(-4.5 * dt))
			var glide := (fwd * (-move_input.y + 0.25) + right * move_input.x) * 11.0
			velocity.x = lerpf(velocity.x, glide.x, 1.0 - exp(-3.2 * dt))
			velocity.z = lerpf(velocity.z, glide.z, 1.0 - exp(-3.2 * dt))

	current_world_pos += velocity * dt

	if post_capture_timer >= 3.0:
		_transition(State.COMPLETED)
		flight_completed.emit()

func _step_completed(dt: float, move_input: Vector2, look_yaw: float) -> void:
	_step_safe_capture(dt, move_input, look_yaw)

func _transition(new_state: int) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	state_changed.emit(old, new_state)

func get_state_label() -> String:
	match state:
		State.IDLE_OBSERVE: return "观景台"
		State.DEPARTING: return "跃入云端"
		State.CRUISING: return "滑翔伞" if paraglider_open else ("高速俯冲" if is_diving_fast else "自由速降")
		State.DECELERATING: return "气流缓冲"
		State.SAFE_CAPTURE: return "奇幻承接"
		State.COMPLETED: return "漫游完成"
	return ""
