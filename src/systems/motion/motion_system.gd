class_name MotionSystem
extends Node
## Independent Movement & Aerodynamic/Hydrodynamic Physics System (V3.0 Flagship Architecture).
## Runs smoothly at native display refresh rate in _process(delta) with exponential damping.
## Supports:
## - CLIFF_WALK: Grounded walk on stone fortress terrace & cantilevered wooden jump-balcony
## - EDGE_LEAP: Athletic launch off the open cliff overlook
## - FREEFALL: Visceral adjustable-speed dive (0.5x..2.0x), Shift aero-dive tuck, Ctrl flare brake
## - PARAGLIDER: Deployable 13-cell soaring wing with realistic ridge-lift near sea cliffs (zero visible rings!)
## - WATER_ENTRY_CUSHION: Invisible, automatic non-violent aerodynamic/hydrodynamic safe water entry
## - UNDERWATER_SWIM & SURFACE_FLOAT: Full 3D reef swimming (WASD + look direction, Space rise, Ctrl dive) + ocean surface floating!

signal state_changed(old_state: int, new_state: int)
signal paraglider_toggled(deployed: bool)
signal speed_scale_changed(speed_mult: float)
signal water_crossed(entered_water: bool, entry_speed: float, pos: Vector3)
signal reveal_triggered

enum State {
	CLIFF_WALK = 0,
	EDGE_LEAP = 1,
	FREEFALL = 2,
	PARAGLIDER = 3,
	WATER_ENTRY_CUSHION = 4,
	UNDERWATER_SWIM = 5,
	SURFACE_FLOAT = 6,
}

var state: int = State.CLIFF_WALK
var safety: SafetySystem = null

# Flagship cliff overlook & sea geometry coordinates
var cliff_origin: Vector3 = Vector3(0.0, 104.0, 94.0)
var water_surface_y: float = 0.0
var seabed_min_y: float = -16.5

# Natural invisible cliff ridge-lift zones (real paragliding updrafts along sea cliffs — ZERO floating rings!)
var ridge_lift_zones: Array[Dictionary] = []

# Real-time 3D kinematic state
var world_pos: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var forward_dir: Vector3 = Vector3.FORWARD
var speed_multiplier: float = 1.0
var normalized_air_intensity: float = 0.0
var normalized_swim_effort: float = 0.0
var descent_progress: float = 0.0

# Continuous aerodynamic/posture angles for Camera & Animation systems
var bank_angle: float = 0.0
var pitch_angle: float = 0.0
var walk_speed_norm: float = 0.0
var walk_phase: float = 0.0
var swim_stroke_phase: float = 0.0

# Flags
var paraglider_open: bool = false
var canopy_inflate: float = 0.0
var is_diving_fast: bool = false
var is_braking: bool = false
var near_cliff_edge: bool = false
var is_underwater: bool = false
var in_ridge_lift: bool = false
var sightseeing_auto: bool = false

# Internal deck walk & timers
var _local_deck_pos: Vector3 = Vector3(0.0, 0.0, 2.2)
var _deck_vel: Vector3 = Vector3.ZERO
var _leap_timer: float = 0.0
var _water_timer: float = 0.0
var _reveal_fired: bool = false
var _was_below_surface: bool = false

func setup(p_cliff_origin: Vector3, p_safety: SafetySystem) -> void:
	cliff_origin = p_cliff_origin
	safety = p_safety
	reset_to_cliff()

func reset_to_cliff() -> void:
	var old := state
	state = State.CLIFF_WALK
	_local_deck_pos = Vector3(0.0, 0.0, 2.2)
	_deck_vel = Vector3.ZERO
	world_pos = cliff_origin + _local_deck_pos
	velocity = Vector3.ZERO
	forward_dir = Vector3(0.0, -0.12, -1.0).normalized()
	bank_angle = 0.0
	pitch_angle = 0.0
	walk_speed_norm = 0.0
	walk_phase = 0.0
	swim_stroke_phase = 0.0
	paraglider_open = false
	canopy_inflate = 0.0
	is_diving_fast = false
	is_braking = false
	near_cliff_edge = false
	is_underwater = false
	in_ridge_lift = false
	normalized_air_intensity = 0.0
	normalized_swim_effort = 0.0
	descent_progress = 0.0
	_leap_timer = 0.0
	_water_timer = 0.0
	_reveal_fired = false
	_was_below_surface = false
	state_changed.emit(old, state)

func adjust_speed_multiplier(delta_step: float) -> void:
	speed_multiplier = clampf(snappedf(speed_multiplier + delta_step, 0.1), 0.5, 2.0)
	speed_scale_changed.emit(speed_multiplier)

func request_leap(look_yaw: float) -> bool:
	if state != State.CLIFF_WALK:
		return false
	_transition(State.EDGE_LEAP)
	_leap_timer = 0.0
	var fwd := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	# Clean athletic forward jump clearing the timber balcony edge out over the open turquoise lagoon!
	velocity = fwd * 25.0 + Vector3(0.0, 5.8, 0.0)
	return true

func toggle_paraglider() -> bool:
	if state not in [State.FREEFALL, State.PARAGLIDER, State.EDGE_LEAP, State.WATER_ENTRY_CUSHION]:
		return false
	if state == State.WATER_ENTRY_CUSHION and (world_pos.y - water_surface_y) < 10.0:
		return false
	paraglider_open = not paraglider_open
	if paraglider_open:
		velocity.y = maxf(velocity.y * 0.44, -12.0)
		_transition(State.PARAGLIDER)
	else:
		_transition(State.FREEFALL)
	paraglider_toggled.emit(paraglider_open)
	return paraglider_open

func step(delta: float, move_input: Vector2, look_yaw: float, look_pitch: float, dive_held: bool, brake_held: bool, rise_held: bool) -> void:
	var dt := minf(delta, 0.035)
	if dt <= 0.00001:
		return

	is_diving_fast = dive_held and (state == State.FREEFALL)
	is_braking = brake_held

	var target_inf := 1.0 if paraglider_open else 0.0
	canopy_inflate = lerpf(canopy_inflate, target_inf, 1.0 - exp(-7.2 * dt))

	match state:
		State.CLIFF_WALK:
			_step_cliff_walk(dt, move_input, look_yaw)
		State.EDGE_LEAP:
			_step_edge_leap(dt, look_yaw)
		State.FREEFALL:
			_step_freefall(dt, move_input, look_yaw)
		State.PARAGLIDER:
			_step_paraglider(dt, move_input, look_yaw)
		State.WATER_ENTRY_CUSHION:
			_step_water_entry_cushion(dt, move_input, look_yaw)
		State.UNDERWATER_SWIM:
			_step_underwater_swim(dt, move_input, look_yaw, look_pitch, rise_held, brake_held)
		State.SURFACE_FLOAT:
			_step_surface_float(dt, move_input, look_yaw, brake_held)

	# Detect surface crossing for splash burst, bubbles & spatial audio transition!
	var now_below := world_pos.y < water_surface_y - 0.18
	if now_below != _was_below_surface:
		_was_below_surface = now_below
		is_underwater = now_below
		water_crossed.emit(now_below, absf(velocity.y), Vector3(world_pos.x, water_surface_y, world_pos.z))
	else:
		is_underwater = now_below

	# Compute normalized aerodynamic intensity (0 in water/on cliff, 0..1 in flight)
	var spd := velocity.length()
	var target_air := 0.0 if state in [State.CLIFF_WALK, State.UNDERWATER_SWIM, State.SURFACE_FLOAT] else clampf((spd - 5.0) / 70.0, 0.0, 1.0)
	normalized_air_intensity = lerpf(normalized_air_intensity, target_air, 1.0 - exp(-6.5 * dt))

	# Descent progress from cliff summit down to water surface
	if state != State.CLIFF_WALK:
		var total_h := maxf(cliff_origin.y - water_surface_y, 20.0)
		descent_progress = clampf((cliff_origin.y - world_pos.y) / total_h, 0.0, 1.0)

	# Absolute world safety boundary guard
	if safety != null:
		var check := safety.enforce_world_position(world_pos, cliff_origin + Vector3(0.0, 0.0, 2.2))
		if bool(check["reset_to_deck"]):
			reset_to_cliff()

func _step_cliff_walk(dt: float, move_input: Vector2, look_yaw: float) -> void:
	bank_angle = lerpf(bank_angle, 0.0, 1.0 - exp(-8.0 * dt))
	pitch_angle = lerpf(pitch_angle, 0.0, 1.0 - exp(-8.0 * dt))
	var fwd := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	var right := Vector3(cos(look_yaw), 0.0, -sin(look_yaw))
	var wish := fwd * (-move_input.y) + right * move_input.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	_deck_vel = _deck_vel.lerp(wish * 4.5, 1.0 - exp(-12.0 * dt))
	_local_deck_pos += _deck_vel * dt

	# Keep inside stone parapet on terrace (z >= -2.5), narrow smoothly onto timber cliff balcony (-2.5 > z >= -6.6)
	var half_x := 5.2 if _local_deck_pos.z > -2.35 else (1.55 if _local_deck_pos.z > -5.1 else 1.1)
	_local_deck_pos.x = clampf(_local_deck_pos.x, -half_x, half_x)
	_local_deck_pos.z = clampf(_local_deck_pos.z, -6.9, 5.2)
	_local_deck_pos.y = 0.0

	world_pos = cliff_origin + _local_deck_pos
	velocity = _deck_vel
	walk_speed_norm = clampf(_deck_vel.length() / 4.5, 0.0, 1.0)
	if walk_speed_norm > 0.08:
		walk_phase += dt * (4.2 + walk_speed_norm * 5.2)
	near_cliff_edge = _local_deck_pos.z < -2.6

	# Stepping right off the open cantilevered wooden plank tip launches naturally into the cove sky!
	if _local_deck_pos.z < -6.45 and absf(_local_deck_pos.x) < 1.2:
		request_leap(look_yaw)

func _step_edge_leap(dt: float, look_yaw: float) -> void:
	_leap_timer += dt
	walk_speed_norm = lerpf(walk_speed_norm, 0.0, 1.0 - exp(-10.0 * dt))
	velocity.y -= 32.0 * speed_multiplier * dt
	world_pos += velocity * dt
	forward_dir = Vector3(-sin(look_yaw), clampf(velocity.y * 0.025, -0.75, 0.25), -cos(look_yaw)).normalized()
	pitch_angle = lerpf(pitch_angle, -0.35, 1.0 - exp(-6.0 * dt))
	if _leap_timer >= 0.58:
		_transition(State.FREEFALL)

func _sample_ridge_lift() -> float:
	in_ridge_lift = false
	for z in ridge_lift_zones:
		var p: Vector3 = z["pos"]
		var d_xz := Vector2(world_pos.x - p.x, world_pos.z - p.z).length()
		if d_xz < float(z["radius"]) and world_pos.y >= p.y and world_pos.y <= p.y + float(z["height"]):
			in_ridge_lift = true
			return float(z.get("lift", 14.0))
	return 0.0

func _compute_steer(move_input: Vector2, fwd_flat: Vector3, right_flat: Vector3) -> Vector2:
	if not sightseeing_auto:
		return move_input
	var to_lagoon := Vector2(0.0 - world_pos.x, -76.0 - world_pos.z)
	if to_lagoon.length() > 16.0:
		var d := to_lagoon.normalized()
		return Vector2(d.dot(Vector2(right_flat.x, right_flat.z)) * 0.6, -d.dot(Vector2(fwd_flat.x, fwd_flat.z)) * 0.6)
	return Vector2.ZERO

func _step_freefall(dt: float, move_input: Vector2, look_yaw: float) -> void:
	var fwd_flat := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	var right_flat := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()
	var steer := _compute_steer(move_input, fwd_flat, right_flat)
	var gentle := 0.62 if bool(SettingsManager.get_setting("gentle_tour_speed", false)) else 1.0
	var sm := speed_multiplier * gentle

	var dive_mult := 1.52 if is_diving_fast else (0.58 if is_braking else 1.0)
	var g_accel := 42.0 * sm * dive_mult
	var terminal_vy := -64.0 * sm * dive_mult

	if velocity.y > terminal_vy:
		velocity.y = maxf(terminal_vy, velocity.y - g_accel * dt)
	else:
		velocity.y = lerpf(velocity.y, terminal_vy, 1.0 - exp(-3.5 * dt))

	var lift := _sample_ridge_lift()
	if lift > 0.0:
		velocity.y += lift * 0.35 * dt

	var base_fwd := 13.0 * sm
	var steer_spd := (32.0 if is_diving_fast else 25.0) * sm
	var target_horiz := fwd_flat * (base_fwd + (-steer.y) * steer_spd) + right_flat * (steer.x * steer_spd)
	var horiz := Vector3(velocity.x, 0.0, velocity.z).lerp(target_horiz, 1.0 - exp(-3.8 * dt))
	velocity.x = horiz.x
	velocity.z = horiz.z

	bank_angle = lerpf(bank_angle, clampf(-steer.x * 0.38, -0.44, 0.44), 1.0 - exp(-6.2 * dt))
	pitch_angle = lerpf(pitch_angle, -0.58 if is_diving_fast else -0.26, 1.0 - exp(-5.0 * dt))

	_apply_cove_corridor_guard(dt)
	world_pos += velocity * dt
	if velocity.length() > 1.0:
		forward_dir = forward_dir.lerp(velocity.normalized(), 1.0 - exp(-6.0 * dt)).normalized()

	if not _reveal_fired and descent_progress >= 0.25:
		_reveal_fired = true
		reveal_triggered.emit()

	# Smooth automatic safety cushion begins naturally above the waves (zero glowing rings!)
	if (world_pos.y - water_surface_y) <= 32.0 and velocity.y < 0.0:
		_transition(State.WATER_ENTRY_CUSHION)

func _step_paraglider(dt: float, move_input: Vector2, look_yaw: float) -> void:
	var fwd_flat := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	var right_flat := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()
	var steer := _compute_steer(move_input, fwd_flat, right_flat)
	var gentle := 0.68 if bool(SettingsManager.get_setting("gentle_tour_speed", false)) else 1.0
	var sm := clampf(speed_multiplier * gentle, 0.65, 1.45)

	var cruise_fwd := (26.0 + (-steer.y) * 13.0) * sm
	if is_braking:
		cruise_fwd *= 0.56
	var target_horiz := fwd_flat * cruise_fwd + right_flat * (steer.x * 16.0)
	var horiz := Vector3(velocity.x, 0.0, velocity.z).lerp(target_horiz, 1.0 - exp(-3.2 * dt))
	velocity.x = horiz.x
	velocity.z = horiz.z

	var target_sink := (-5.6 - maxf(0.0, -steer.y) * 3.8) * sm
	if is_braking:
		target_sink *= 0.62
	var lift := _sample_ridge_lift()
	if lift > 0.0:
		target_sink = lift * 0.55
	velocity.y = lerpf(velocity.y, target_sink, 1.0 - exp(-4.0 * dt))

	bank_angle = lerpf(bank_angle, clampf(-steer.x * 0.44, -0.48, 0.48), 1.0 - exp(-5.0 * dt))
	pitch_angle = lerpf(pitch_angle, clampf(-steer.y * 0.18, -0.22, 0.22), 1.0 - exp(-4.5 * dt))

	_apply_cove_corridor_guard(dt)
	world_pos += velocity * dt
	if velocity.length() > 1.0:
		forward_dir = forward_dir.lerp(velocity.normalized(), 1.0 - exp(-5.5 * dt)).normalized()

	if not _reveal_fired and descent_progress >= 0.25:
		_reveal_fired = true
		reveal_triggered.emit()

	if (world_pos.y - water_surface_y) <= 14.0 and velocity.y < 0.0:
		_transition(State.WATER_ENTRY_CUSHION)

func _step_water_entry_cushion(dt: float, move_input: Vector2, look_yaw: float) -> void:
	# Seamless, invisible safe-entry hydrodynamic flare (non-violent & completely natural!)
	var alt := world_pos.y - water_surface_y
	var fwd_flat := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	var right_flat := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()

	var target_vy := clampf(-alt * 0.65 - 4.2, -20.0, -5.2)
	velocity.y = lerpf(velocity.y, target_vy, 1.0 - exp(-5.6 * dt))
	var target_horiz := fwd_flat * (4.0 + (-move_input.y) * 10.0) + right_flat * (move_input.x * 10.0)
	velocity.x = lerpf(velocity.x, target_horiz.x, 1.0 - exp(-3.8 * dt))
	velocity.z = lerpf(velocity.z, target_horiz.z, 1.0 - exp(-3.8 * dt))
	bank_angle = lerpf(bank_angle, 0.0, 1.0 - exp(-6.0 * dt))
	pitch_angle = lerpf(pitch_angle, -0.20, 1.0 - exp(-5.0 * dt))

	# Gently steer into open lagoon water if player drifted too close to outer rock headlands
	var to_lagoon := Vector2(0.0 - world_pos.x, -74.0 - world_pos.z)
	if to_lagoon.length() > 68.0:
		var inward := to_lagoon.normalized()
		velocity.x += inward.x * 18.0 * dt
		velocity.z += inward.y * 18.0 * dt

	world_pos += velocity * dt

	if alt <= 0.35:
		if paraglider_open:
			paraglider_open = false
			paraglider_toggled.emit(false)
		_water_timer = 0.0
		velocity.y = clampf(velocity.y, -11.0, -6.5) # Smooth exhilarating plunge beneath waves!
		_transition(State.UNDERWATER_SWIM)

func _step_underwater_swim(dt: float, move_input: Vector2, look_yaw: float, look_pitch: float, rise_held: bool, dive_down_held: bool) -> void:
	_water_timer += dt
	# Full 3D look-directed underwater reef swimming!
	var look_fwd := Vector3(
		-sin(look_yaw) * cos(look_pitch),
		sin(look_pitch),
		-cos(look_yaw) * cos(look_pitch)
	).normalized()
	var right := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()

	var wish := look_fwd * (-move_input.y) + right * move_input.x
	if rise_held:
		wish.y += 0.92
	if dive_down_held:
		wish.y -= 0.85
	if wish.length() > 1.0:
		wish = wish.normalized()

	var swim_speed := 8.8
	# During the initial 1.15s right after plunging through the waves, preserve natural downward dive momentum to ~-5.5m!
	var target_vel := wish * swim_speed
	if _water_timer < 1.15:
		var depth_push := clampf((-5.8 - world_pos.y) * 2.4, -7.5, -1.8)
		target_vel = Vector3(wish.x * 5.0, depth_push, wish.z * 5.0)
	elif wish.length() < 0.08:
		# Serene gentle weightless underwater drift
		target_vel = Vector3(0.0, sin(_water_timer * 1.4) * 0.35, 0.0)
	velocity = velocity.lerp(target_vel, 1.0 - exp(-3.6 * dt))

	# Soft seabed & lagoon boundary cushion so player glides smoothly above sand & around reefs
	if world_pos.y < seabed_min_y + 1.8 and velocity.y < 0.0:
		velocity.y = lerpf(velocity.y, 1.5, 1.0 - exp(-5.0 * dt))

	world_pos += velocity * dt
	world_pos.y = clampf(world_pos.y, seabed_min_y + 1.0, water_surface_y + 0.15)

	# Lagoon horizontal reef exploration radius
	var rel_lagoon := Vector2(world_pos.x, world_pos.z + 74.0)
	if rel_lagoon.length() > 92.0:
		var pull := -rel_lagoon.normalized()
		world_pos.x += pull.x * 6.0 * dt
		world_pos.z += pull.y * 6.0 * dt

	normalized_swim_effort = lerpf(normalized_swim_effort, clampf(wish.length(), 0.0, 1.0), 1.0 - exp(-6.0 * dt))
	swim_stroke_phase += dt * (1.5 + normalized_swim_effort * 3.4)
	bank_angle = lerpf(bank_angle, clampf(-move_input.x * 0.22, -0.25, 0.25), 1.0 - exp(-4.5 * dt))
	pitch_angle = lerpf(pitch_angle, clampf(look_pitch * 0.45, -0.45, 0.45), 1.0 - exp(-4.5 * dt))

	# Resurface smoothly when swimming upward to the sparkling cove surface (after initial 1.2s plunge!)
	if _water_timer > 1.2 and world_pos.y >= water_surface_y - 0.32 and (rise_held or velocity.y > 0.6):
		_transition(State.SURFACE_FLOAT)

func _step_surface_float(dt: float, move_input: Vector2, look_yaw: float, dive_down_held: bool) -> void:
	_water_timer += dt
	var fwd := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw)).normalized()
	var right := Vector3(cos(look_yaw), 0.0, -sin(look_yaw)).normalized()
	var wish := fwd * (-move_input.y) + right * move_input.x
	if wish.length() > 1.0:
		wish = wish.normalized()

	var target_horiz := wish * 6.2
	velocity.x = lerpf(velocity.x, target_horiz.x, 1.0 - exp(-3.5 * dt))
	velocity.z = lerpf(velocity.z, target_horiz.z, 1.0 - exp(-3.5 * dt))
	var wave_bob := water_surface_y + 0.15 + sin(_water_timer * 1.8) * 0.22
	velocity.y = lerpf(velocity.y, (wave_bob - world_pos.y) * 4.0, 1.0 - exp(-5.0 * dt))

	world_pos += velocity * dt
	normalized_swim_effort = lerpf(normalized_swim_effort, clampf(wish.length(), 0.0, 1.0), 1.0 - exp(-5.0 * dt))
	swim_stroke_phase += dt * (1.2 + normalized_swim_effort * 2.8)
	bank_angle = lerpf(bank_angle, 0.0, 1.0 - exp(-5.0 * dt))
	pitch_angle = lerpf(pitch_angle, 0.0, 1.0 - exp(-5.0 * dt))

	# Press Ctrl while floating to dive back underwater anytime!
	if dive_down_held:
		velocity.y = -5.5
		world_pos.y = water_surface_y - 0.65
		_water_timer = 0.0
		_transition(State.UNDERWATER_SWIM)

func _apply_cove_corridor_guard(dt: float) -> void:
	var horiz_r := Vector2(world_pos.x, world_pos.z + 55.0).length()
	if horiz_r > 235.0:
		var inward := Vector2(-world_pos.x, -(world_pos.z + 55.0)).normalized()
		velocity.x += inward.x * 28.0 * dt
		velocity.z += inward.y * 28.0 * dt

func _transition(new_state: int) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	state_changed.emit(old, new_state)

func get_state_label() -> String:
	match state:
		State.CLIFF_WALK: return "崖顶要塞"
		State.EDGE_LEAP: return "跃入海湾"
		State.FREEFALL: return "高速俯冲" if is_diving_fast else "自由速降"
		State.PARAGLIDER: return "海岸滑翔"
		State.WATER_ENTRY_CUSHION: return "轻盈入水"
		State.UNDERWATER_SWIM: return "水下潜游"
		State.SURFACE_FLOAT: return "海面浮游"
	return ""
