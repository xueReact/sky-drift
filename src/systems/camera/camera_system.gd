class_name CameraSystem
extends Node3D
## Independent Cinema Camera System (V3.0 Flagship Architecture).
## Manages:
## - Silky frame-rate-independent exponential look damping (zero 60Hz stutter)
## - Natural cliff-walk footstep head-bob, velocity-coupled FOV surge, high-speed aero-buffet
## - Gentle aquatic wave sway & narrower optical FOV underwater
## - Damped Third-Person SpringArm framing (adapts cleanly for walking, diving, paragliding & swimming)
## - Comfort settings compliance (fixed_fov, disable_camera_shake)

signal perspective_changed(is_third_person: bool)

var is_third_person: bool = false
var yaw: float = 0.0
var pitch: float = -0.24
var smooth_yaw: float = 0.0
var smooth_pitch: float = -0.24
var base_fov: float = 72.0

var head_pivot: Node3D
var fp_camera: Camera3D
var tp_spring_arm: SpringArm3D
var tp_camera: Camera3D

var look_sway: Vector2 = Vector2.ZERO
var _time: float = 0.0

func _ready() -> void:
	_build_cameras()

func _build_cameras() -> void:
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.66, 0.0)
	add_child(head_pivot)

	fp_camera = Camera3D.new()
	fp_camera.name = "FirstPersonCamera"
	fp_camera.fov = base_fov
	fp_camera.near = 0.04
	fp_camera.far = 4200.0
	fp_camera.current = true
	head_pivot.add_child(fp_camera)

	tp_spring_arm = SpringArm3D.new()
	tp_spring_arm.name = "ThirdPersonSpringArm"
	tp_spring_arm.position = Vector3(0.0, 1.95, 0.0)
	tp_spring_arm.spring_length = 4.6
	tp_spring_arm.margin = 0.45
	add_child(tp_spring_arm)

	tp_camera = Camera3D.new()
	tp_camera.name = "ThirdPersonCamera"
	tp_camera.fov = 70.0
	tp_camera.near = 0.1
	tp_camera.far = 4200.0
	tp_camera.current = false
	tp_spring_arm.add_child(tp_camera)

func handle_mouse_motion(relative: Vector2) -> void:
	var sens := float(SettingsManager.get_setting("mouse_sensitivity", 0.22)) * 0.0085
	yaw -= relative.x * sens
	pitch = clampf(pitch - relative.y * sens, deg_to_rad(-84.0), deg_to_rad(84.0))
	look_sway = relative * 0.075

func set_look_angles(p_yaw: float, p_pitch: float) -> void:
	yaw = p_yaw
	pitch = clampf(p_pitch, deg_to_rad(-84.0), deg_to_rad(84.0))
	smooth_yaw = yaw
	smooth_pitch = pitch

func toggle_perspective() -> void:
	set_third_person(not is_third_person)

func set_third_person(enabled: bool) -> void:
	is_third_person = enabled
	if fp_camera:
		fp_camera.current = not is_third_person
	if tp_camera:
		tp_camera.current = is_third_person
	perspective_changed.emit(is_third_person)

func get_active_camera() -> Camera3D:
	return tp_camera if is_third_person else fp_camera

func update_camera(delta: float, motion: MotionSystem) -> void:
	_time += delta
	global_position = motion.world_pos

	var cam_k := 1.0 - exp(-30.0 * delta)
	smooth_yaw = lerp_angle(smooth_yaw, yaw, cam_k)
	smooth_pitch = lerpf(smooth_pitch, pitch, cam_k)

	var fixed_fov := bool(SettingsManager.get_setting("fixed_fov", false))
	var no_shake := bool(SettingsManager.get_setting("disable_camera_shake", false))

	# Adaptive optical FOV per state
	var target_fp_fov := base_fov
	var target_tp_fov := 70.0
	if not fixed_fov:
		match motion.state:
			MotionSystem.State.FREEFALL:
				var boost := (20.0 if motion.is_diving_fast else 13.0) * motion.normalized_air_intensity
				target_fp_fov = base_fov + boost
				target_tp_fov = 70.0 + boost * 0.72
			MotionSystem.State.PARAGLIDER:
				target_fp_fov = base_fov + 5.0 * motion.normalized_air_intensity
				target_tp_fov = 74.0
			MotionSystem.State.UNDERWATER_SWIM:
				# Authentic optical magnification underwater (slightly narrower serene FOV)
				target_fp_fov = 65.0
				target_tp_fov = 66.0
			MotionSystem.State.SURFACE_FLOAT:
				target_fp_fov = 70.0
				target_tp_fov = 69.0

	var fk := 1.0 - exp(-4.8 * delta)
	fp_camera.fov = lerpf(fp_camera.fov, target_fp_fov, fk)
	tp_camera.fov = lerpf(tp_camera.fov, target_tp_fov, fk)

	# Adaptive head height & walking footstep bob / aquatic swell bob
	var target_head_y := 1.66
	var head_x := 0.0
	if motion.state == MotionSystem.State.CLIFF_WALK:
		if not no_shake and motion.walk_speed_norm > 0.08:
			target_head_y += sin(motion.walk_phase * 2.0) * 0.036 * motion.walk_speed_norm
			head_x = cos(motion.walk_phase) * 0.018 * motion.walk_speed_norm
	elif motion.state == MotionSystem.State.UNDERWATER_SWIM:
		target_head_y = 0.35 + sin(_time * 1.6) * 0.05
	elif motion.state == MotionSystem.State.SURFACE_FLOAT:
		target_head_y = 0.58 + sin(_time * 1.9) * 0.04

	var hk := 1.0 - exp(-9.0 * delta)
	head_pivot.position.y = lerpf(head_pivot.position.y, target_head_y, hk)
	head_pivot.position.x = lerpf(head_pivot.position.x, head_x, hk)

	# Micro aero-buffet during high-speed freefall or soft aquatic roll underwater
	var shake_p := 0.0
	var shake_r := 0.0
	if not no_shake:
		if motion.state == MotionSystem.State.FREEFALL and motion.normalized_air_intensity > 0.25:
			var amp := (0.003 + 0.007 * motion.normalized_air_intensity) * (1.35 if motion.is_diving_fast else 1.0)
			shake_p = sin(_time * 17.5) * amp
			shake_r = cos(_time * 14.2) * amp * 1.15
		elif motion.state == MotionSystem.State.UNDERWATER_SWIM:
			shake_r = sin(_time * 1.1) * 0.022

	var roll_bank := 0.0 if no_shake else motion.bank_angle * (0.52 if motion.paraglider_open else 0.38)
	head_pivot.rotation = Vector3(smooth_pitch + shake_p, smooth_yaw, roll_bank + shake_r)

	# Adaptive Third-Person SpringArm framing
	var target_arm := 4.4
	var target_arm_y := 1.95
	match motion.state:
		MotionSystem.State.CLIFF_WALK:
			target_arm = 4.2
			target_arm_y = 1.85
		MotionSystem.State.FREEFALL:
			target_arm = 6.0 if motion.is_diving_fast else 5.5
			target_arm_y = 1.6
		MotionSystem.State.PARAGLIDER:
			target_arm = 9.4 # Frames entire 13-cell paraglider canopy cleanly!
			target_arm_y = 2.4
		MotionSystem.State.UNDERWATER_SWIM, MotionSystem.State.SURFACE_FLOAT:
			target_arm = 4.6
			target_arm_y = 0.9

	var ak := 1.0 - exp(-4.2 * delta)
	tp_spring_arm.spring_length = lerpf(tp_spring_arm.spring_length, target_arm, ak)
	tp_spring_arm.position.y = lerpf(tp_spring_arm.position.y, target_arm_y, ak)
	tp_spring_arm.rotation = Vector3(smooth_pitch - 0.14, smooth_yaw, 0.0)

	look_sway = look_sway.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
