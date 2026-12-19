class_name Motion2D
extends Node
## SKY DRIFT V4.0 — Independent Silky-Smooth 2D Flight, Paraglider & Underwater Swim Physics System.
## Runs at native display refresh rate in _process(delta) with exponential damping.
## Non-violent, automatic safe water-entry cushion, zero floating rings.

signal state_changed(old_state: int, new_state: int)
signal paraglider_toggled(deployed: bool)
signal speed_scale_changed(speed_mult: float)
signal water_crossed(entered_water: bool, entry_speed: float, pos: Vector2)
signal cloud_bounced(pos: Vector2)

enum State {
	CLIFF_WALK = 0,
	EDGE_LEAP = 1,
	FREEFALL = 2,
	PARAGLIDER = 3,
	WATER_ENTRY_CUSHION = 4,
	UNDERWATER_SWIM = 5,
	SURFACE_FLOAT = 6,
	CLOUD_SURF = 7,
}

# Vertical 2D World Coordinates (pixels):
# Cliff deck sits high in the clouds at Y = -2150; Ocean/Cloud-Sea surface is at Y = 0; Deep sanctuary is at Y = +1040.
var cliff_origin: Vector2 = Vector2(540.0, -2150.0)
var water_surface_y: float = 0.0
var seabed_y: float = 1040.0
var world_min_x: float = -760.0
var world_max_x: float = 2860.0
var landing_mode: String = "water" # "water" or "cloud_bounce"

var state: int = State.CLIFF_WALK
var pos: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var facing: float = 1.0 # +1 right, -1 left
var speed_multiplier: float = 1.0
var normalized_air_intensity: float = 0.0
var descent_progress: float = 0.0
var bank_tilt: float = 0.0

var paraglider_open: bool = false
var canopy_inflate: float = 0.0
var is_diving_fast: bool = false
var is_braking: bool = false
var is_underwater: bool = false
var walk_speed_norm: float = 0.0
var walk_phase: float = 0.0
var swim_phase: float = 0.0
var sightseeing_auto: bool = false

var _leap_timer: float = 0.0
var _water_timer: float = 0.0
var _was_underwater: bool = false

func setup(p_cliff_origin: Vector2) -> void:
	cliff_origin = p_cliff_origin
	reset_to_cliff()

func reset_to_cliff() -> void:
	var old := state
	state = State.CLIFF_WALK
	pos = cliff_origin + Vector2(65.0, 0.0)
	velocity = Vector2.ZERO
	facing = 1.0
	bank_tilt = 0.0
	paraglider_open = false
	canopy_inflate = 0.0
	is_diving_fast = false
	is_braking = false
	is_underwater = false
	_was_underwater = false
	normalized_air_intensity = 0.0
	descent_progress = 0.0
	walk_speed_norm = 0.0
	_leap_timer = 0.0
	_water_timer = 0.0
	state_changed.emit(old, state)

func adjust_speed_multiplier(delta_step: float) -> void:
	speed_multiplier = clampf(snappedf(speed_multiplier + delta_step, 0.1), 0.5, 2.0)
	speed_scale_changed.emit(speed_multiplier)

func request_leap() -> bool:
	if state != State.CLIFF_WALK:
		return false
	facing = 1.0
	_leap_timer = 0.0
	# Graceful athletic forward-upward arc off the cantilevered wooden diving plank!
	velocity = Vector2(310.0, -240.0)
	_transition(State.EDGE_LEAP)
	return true

func toggle_paraglider() -> bool:
	if state not in [State.FREEFALL, State.PARAGLIDER, State.EDGE_LEAP, State.WATER_ENTRY_CUSHION]:
		return false
	if state == State.WATER_ENTRY_CUSHION and (water_surface_y - pos.y) < 110.0:
		return false
	paraglider_open = not paraglider_open
	if paraglider_open:
		velocity.y = minf(velocity.y * 0.36, 170.0)
		_transition(State.PARAGLIDER)
	else:
		_transition(State.FREEFALL)
	paraglider_toggled.emit(paraglider_open)
	return paraglider_open

func step(delta: float, move_input: Vector2, dive_held: bool, brake_held: bool, rise_held: bool) -> void:
	var dt := minf(delta, 0.035)
	if dt <= 0.00001:
		return

	is_diving_fast = dive_held and (state == State.FREEFALL)
	is_braking = brake_held
	canopy_inflate = lerpf(canopy_inflate, 1.0 if paraglider_open else 0.0, 1.0 - exp(-8.0 * dt))

	match state:
		State.CLIFF_WALK:
			_step_cliff_walk(dt, move_input)
		State.EDGE_LEAP:
			_step_edge_leap(dt)
		State.FREEFALL:
			_step_freefall(dt, move_input)
		State.PARAGLIDER:
			_step_paraglider(dt, move_input)
		State.WATER_ENTRY_CUSHION:
			_step_water_entry_cushion(dt, move_input)
		State.UNDERWATER_SWIM:
			_step_underwater_swim(dt, move_input, dive_held, brake_held, rise_held)
		State.SURFACE_FLOAT:
			_step_surface_float(dt, move_input, brake_held)
		State.CLOUD_SURF:
			_step_cloud_surf(dt, move_input, rise_held)

	var now_uw := (landing_mode == "water") and (pos.y > water_surface_y + 14.0)
	if now_uw != _was_underwater:
		_was_underwater = now_uw
		is_underwater = now_uw
		water_crossed.emit(now_uw, absf(velocity.y), Vector2(pos.x, water_surface_y))
	else:
		is_underwater = now_uw

	var spd := velocity.length()
	var target_air := 0.0 if state in [State.CLIFF_WALK, State.UNDERWATER_SWIM, State.SURFACE_FLOAT] else clampf((spd - 120.0) / 720.0, 0.0, 1.0)
	normalized_air_intensity = lerpf(normalized_air_intensity, target_air, 1.0 - exp(-6.5 * dt))

	if state != State.CLIFF_WALK:
		var total_drop := maxf(water_surface_y - cliff_origin.y, 100.0)
		descent_progress = clampf((pos.y - cliff_origin.y) / total_drop, 0.0, 1.0)

func _step_cliff_walk(dt: float, move_input: Vector2) -> void:
	var target_vx := move_input.x * 195.0
	velocity.x = lerpf(velocity.x, target_vx, 1.0 - exp(-12.0 * dt))
	velocity.y = 0.0
	pos.x += velocity.x * dt
	pos.y = cliff_origin.y

	if absf(move_input.x) > 0.1:
		facing = 1.0 if move_input.x > 0.0 else -1.0

	walk_speed_norm = clampf(absf(velocity.x) / 195.0, 0.0, 1.0)
	if walk_speed_norm > 0.08:
		walk_phase += dt * (5.5 + walk_speed_norm * 5.0)
	bank_tilt = lerpf(bank_tilt, 0.0, 1.0 - exp(-8.0 * dt))

	# Left boundary at stone archway; walking off the right tip of the wooden diving plank launches smoothly!
	var min_deck_x := cliff_origin.x - 195.0
	var max_deck_x := cliff_origin.x + 215.0
	if pos.x < min_deck_x:
		pos.x = min_deck_x
		velocity.x = 0.0
	elif pos.x > max_deck_x:
		request_leap()

func _step_edge_leap(dt: float) -> void:
	_leap_timer += dt
	velocity.y += 580.0 * speed_multiplier * dt
	pos += velocity * dt
	bank_tilt = lerpf(bank_tilt, 0.28, 1.0 - exp(-6.0 * dt))
	if _leap_timer >= 0.48:
		_transition(State.FREEFALL)

func _step_freefall(dt: float, move_input: Vector2) -> void:
	var gentle := 0.65 if bool(SettingsManager.get_setting("gentle_tour_speed", false)) else 1.0
	var sm := speed_multiplier * gentle
	var steer_x := move_input.x
	if sightseeing_auto:
		steer_x = sin(pos.y * 0.0025) * 0.45

	var dive_mult := 1.55 if is_diving_fast else (0.58 if is_braking else 1.0)
	var gravity := 540.0 * sm * dive_mult
	var terminal_vy := 690.0 * sm * dive_mult

	if velocity.y < terminal_vy:
		velocity.y = minf(terminal_vy, velocity.y + gravity * dt)
	else:
		velocity.y = lerpf(velocity.y, terminal_vy, 1.0 - exp(-4.0 * dt))

	var target_vx := (85.0 * facing) + steer_x * (420.0 if is_diving_fast else 340.0) * sm
	velocity.x = lerpf(velocity.x, target_vx, 1.0 - exp(-4.2 * dt))

	if absf(steer_x) > 0.15:
		facing = 1.0 if steer_x > 0.0 else -1.0

	pos += velocity * dt
	pos.x = clampf(pos.x, world_min_x, world_max_x)

	var target_tilt := clampf((velocity.y * 0.00055) + (steer_x * 0.24), -0.35, 0.65)
	if is_diving_fast:
		target_tilt += 0.25
	bank_tilt = lerpf(bank_tilt, target_tilt * facing, 1.0 - exp(-6.0 * dt))

	if (water_surface_y - pos.y) <= 270.0 and velocity.y > 0.0:
		_transition(State.WATER_ENTRY_CUSHION)

func _step_paraglider(dt: float, move_input: Vector2) -> void:
	var gentle := 0.70 if bool(SettingsManager.get_setting("gentle_tour_speed", false)) else 1.0
	var sm := clampf(speed_multiplier * gentle, 0.65, 1.45)
	var steer_x := move_input.x
	if sightseeing_auto:
		steer_x = cos(pos.y * 0.003) * 0.55

	if absf(steer_x) > 0.15:
		facing = 1.0 if steer_x > 0.0 else -1.0

	# Serene soaring paraglider aerodynamics with subtle sea-breeze coastal lift!
	var cruise_vx := facing * (190.0 + absf(steer_x) * 180.0) * sm
	if is_braking:
		cruise_vx *= 0.48
	velocity.x = lerpf(velocity.x, cruise_vx, 1.0 - exp(-3.2 * dt))

	var sink_vy := (115.0 + maxf(0.0, move_input.y) * 95.0) * sm
	if is_braking:
		sink_vy *= 0.58
	# Gentle invisible coastal thermal lift when gliding over sunlit waves/cliffs
	var thermal := sin(pos.x * 0.0045) * 42.0
	velocity.y = lerpf(velocity.y, maxf(35.0, sink_vy - thermal), 1.0 - exp(-3.8 * dt))

	pos += velocity * dt
	pos.x = clampf(pos.x, world_min_x, world_max_x)

	# Graceful pendulum sway beneath the silk canopy
	var target_tilt := clampf(-steer_x * 0.22, -0.26, 0.26)
	bank_tilt = lerpf(bank_tilt, target_tilt, 1.0 - exp(-4.8 * dt))

	if (water_surface_y - pos.y) <= 140.0 and velocity.y > 0.0:
		_transition(State.WATER_ENTRY_CUSHION)

func _step_water_entry_cushion(dt: float, move_input: Vector2) -> void:
	# Automatic non-violent aerodynamic cushion right before entering the turquoise bay!
	var alt := water_surface_y - pos.y
	var target_vy := clampf(alt * 1.15 + 145.0, 145.0, 340.0)
	velocity.y = lerpf(velocity.y, target_vy, 1.0 - exp(-6.0 * dt))
	velocity.x = lerpf(velocity.x, move_input.x * 180.0 + facing * 70.0, 1.0 - exp(-4.0 * dt))
	bank_tilt = lerpf(bank_tilt, 0.35 * facing, 1.0 - exp(-6.0 * dt))
	pos += velocity * dt
	pos.x = clampf(pos.x, world_min_x, world_max_x)

	if pos.y >= water_surface_y + 12.0:
		if landing_mode == "cloud_bounce":
			# Weightless joyful elastic bounce off the sunlit golden Cloud-Sea Sanctuary!
			_water_timer = 0.0
			velocity.y = -430.0
			pos.y = water_surface_y - 4.0
			cloud_bounced.emit(Vector2(pos.x, water_surface_y))
			_transition(State.CLOUD_SURF)
		else:
			if paraglider_open:
				paraglider_open = false
				paraglider_toggled.emit(false)
			_water_timer = 0.0
			velocity.y = clampf(velocity.y, 240.0, 340.0)
			_transition(State.UNDERWATER_SWIM)

func _step_underwater_swim(dt: float, move_input: Vector2, swift_held: bool, dive_down_held: bool, rise_held: bool) -> void:
	_water_timer += dt
	var wish := move_input
	if rise_held:
		wish.y -= 1.0
	if dive_down_held:
		wish.y += 1.0
	if wish.length() > 1.0:
		wish = wish.normalized()

	var spd := 330.0 if swift_held else 235.0
	var target_vel := wish * spd
	if _water_timer < 0.85:
		# Smooth downward plunge momentum right after breaking the waves down into the sunlit coral sanctuary!
		target_vel = Vector2(velocity.x * 0.65 + wish.x * 140.0, maxf(180.0, (340.0 - pos.y) * 1.6))
	elif wish.length() < 0.08:
		# Gentle weightless underwater drift
		target_vel = Vector2(0.0, sin(_water_timer * 1.6) * 24.0)

	velocity = velocity.lerp(target_vel, 1.0 - exp(-4.2 * dt))
	pos += velocity * dt
	pos.x = clampf(pos.x, world_min_x + 120.0, world_max_x - 120.0)
	pos.y = clampf(pos.y, water_surface_y + 6.0, seabed_y - 75.0)

	if absf(velocity.x) > 18.0:
		facing = 1.0 if velocity.x > 0.0 else -1.0

	swim_phase += dt * (2.2 + clampf(velocity.length() / 220.0, 0.0, 1.4) * 3.0)
	var swim_angle := clampf(velocity.y * 0.0018, -0.52, 0.52)
	bank_tilt = lerpf(bank_tilt, swim_angle * facing, 1.0 - exp(-6.0 * dt))

	# Smoothly breach back onto the shimmering surface when swimming upward!
	if _water_timer > 1.0 and pos.y <= water_surface_y + 24.0 and (rise_held or move_input.y < -0.25):
		_transition(State.SURFACE_FLOAT)

func _step_surface_float(dt: float, move_input: Vector2, dive_down_held: bool) -> void:
	_water_timer += dt
	var target_vx := move_input.x * 185.0
	velocity.x = lerpf(velocity.x, target_vx, 1.0 - exp(-4.0 * dt))
	var wave_y := water_surface_y + 12.0 + sin(_water_timer * 2.1 + pos.x * 0.015) * 9.0
	velocity.y = lerpf(velocity.y, (wave_y - pos.y) * 5.0, 1.0 - exp(-5.5 * dt))
	pos += velocity * dt
	pos.x = clampf(pos.x, world_min_x + 120.0, world_max_x - 120.0)

	if absf(move_input.x) > 0.12:
		facing = 1.0 if move_input.x > 0.0 else -1.0
	bank_tilt = lerpf(bank_tilt, sin(_water_timer * 1.9) * 0.06, 1.0 - exp(-5.0 * dt))

	# Press S or Ctrl while floating to dive back down into the sunken coral sanctuary!
	if dive_down_held or move_input.y > 0.35:
		_water_timer = 0.0
		velocity.y = 220.0
		pos.y = water_surface_y + 38.0
		_transition(State.UNDERWATER_SWIM)

func _step_cloud_surf(dt: float, move_input: Vector2, rise_held: bool) -> void:
	_water_timer += dt
	var target_vx := facing * 175.0 + move_input.x * 260.0
	velocity.x = lerpf(velocity.x, target_vx, 1.0 - exp(-3.6 * dt))
	if absf(move_input.x) > 0.12:
		facing = 1.0 if move_input.x > 0.0 else -1.0
	# Gentle buoyant dreamlike gravity & elastic cloud-pillow rebounds!
	velocity.y += (180.0 if not rise_held else -120.0) * dt
	velocity.y = clampf(velocity.y, -420.0, 290.0)
	pos += velocity * dt
	pos.x = clampf(pos.x, world_min_x + 120.0, world_max_x - 120.0)
	if pos.y >= water_surface_y + 24.0 and velocity.y > 0.0:
		velocity.y = -360.0
		cloud_bounced.emit(Vector2(pos.x, water_surface_y))
	pos.y = maxf(pos.y, -740.0)
	bank_tilt = lerpf(bank_tilt, clampf(-move_input.x * 0.24, -0.28, 0.28), 1.0 - exp(-5.0 * dt))

func _transition(new_state: int) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	state_changed.emit(old, new_state)

func get_state_label() -> String:
	match state:
		State.CLIFF_WALK: return "云崖启程"
		State.EDGE_LEAP: return "纵身跃出"
		State.FREEFALL: return "极速俯冲" if is_diving_fast else "自由速降"
		State.PARAGLIDER: return "丝翼滑翔"
		State.WATER_ENTRY_CUSHION: return "轻盈承接"
		State.UNDERWATER_SWIM: return "碧海潜游"
		State.SURFACE_FLOAT: return "海面浮游"
		State.CLOUD_SURF: return "云海跃浪"
	return ""
