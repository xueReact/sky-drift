class_name PlayerRig
extends Node3D
## Manages First-Person Camera + Rigged Hands, Third-Person Explorer Character + SpringArm Camera,
## seamless perspective switching (preserving look direction and flight state), and comfort camera options.

signal perspective_changed(is_third_person: bool)

const HAND_L_PATH := "res://assets/imported/hands/explorer_hand_l.glb"
const HAND_R_PATH := "res://assets/imported/hands/explorer_hand_r.glb"
const CHAR_PATH := "res://assets/imported/character/explorer_character.glb"

var is_third_person: bool = false
var yaw: float = 0.0
var pitch: float = -0.10
var base_fov: float = 72.0

var head_pivot: Node3D
var fp_camera: Camera3D
var hand_animator: HandAnimator

var tp_body_pivot: Node3D
var tp_character: Node3D
var tp_anim_player: AnimationPlayer
var tp_spring_arm: SpringArm3D
var tp_camera: Camera3D

var _look_delta_accum: Vector2 = Vector2.ZERO
var _hands_user_visible: bool = true
var _photo_hide_hands: bool = false
var _shake_phase: float = 0.0

func _ready() -> void:
	_build_rig()
	SettingsManager.settings_changed.connect(_sync_visibility)
	GameManager.photo_mode_toggled.connect(_on_photo_mode_toggled)
	_sync_visibility()

func _build_rig() -> void:
	# Head pivot at eye height (1.62m above deck floor / flight anchor)
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.62, 0.0)
	add_child(head_pivot)

	fp_camera = Camera3D.new()
	fp_camera.name = "FirstPersonCamera"
	fp_camera.fov = base_fov
	fp_camera.near = 0.04
	fp_camera.far = 2200.0
	fp_camera.current = true
	head_pivot.add_child(fp_camera)

	hand_animator = HandAnimator.new()
	hand_animator.name = "FirstPersonHands"
	fp_camera.add_child(hand_animator)
	hand_animator.setup_hands(HAND_L_PATH, HAND_R_PATH)

	# Third-person explorer character body
	tp_body_pivot = Node3D.new()
	tp_body_pivot.name = "ThirdPersonBody"
	tp_body_pivot.visible = false
	add_child(tp_body_pivot)

	if ResourceLoader.exists(CHAR_PATH):
		var packed: PackedScene = load(CHAR_PATH)
		if packed:
			tp_character = packed.instantiate()
			tp_character.name = "ExplorerModel"
			# Face -Z forward
			tp_character.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			tp_body_pivot.add_child(tp_character)
			tp_anim_player = _find_anim_player(tp_character)
			_play_best_idle_anim()

	# Third-person smooth SpringArm camera (occlusion-safe)
	tp_spring_arm = SpringArm3D.new()
	tp_spring_arm.name = "ThirdPersonSpringArm"
	tp_spring_arm.position = Vector3(0.0, 1.85, 0.0)
	tp_spring_arm.spring_length = 4.2
	tp_spring_arm.margin = 0.35
	add_child(tp_spring_arm)

	tp_camera = Camera3D.new()
	tp_camera.name = "ThirdPersonCamera"
	tp_camera.fov = 70.0
	tp_camera.near = 0.1
	tp_camera.far = 2200.0
	tp_camera.current = false
	tp_spring_arm.add_child(tp_camera)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node == null:
		return null
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found:
			return found
	return null

func _play_best_idle_anim() -> void:
	if tp_anim_player == null:
		return
	var anims := tp_anim_player.get_animation_list()
	for pref in ["Idle", "idle", "Run", "Jump", "Fall"]:
		for a in anims:
			if pref.to_lower() in a.to_lower():
				tp_anim_player.play(a)
				var anim_res := tp_anim_player.get_animation(a)
				if anim_res:
					anim_res.loop_mode = Animation.LOOP_LINEAR
				return
	if anims.size() > 0:
		tp_anim_player.play(anims[0])

func handle_mouse_motion(relative: Vector2) -> void:
	var sens := float(SettingsManager.get_setting("mouse_sensitivity", 0.22)) * 0.01
	yaw -= relative.x * sens
	pitch = clampf(pitch - relative.y * sens, deg_to_rad(-80.0), deg_to_rad(80.0))
	_look_delta_accum = relative * 0.08

func toggle_perspective() -> void:
	set_third_person(not is_third_person)

func set_third_person(enabled: bool) -> void:
	is_third_person = enabled
	fp_camera.current = not is_third_person
	tp_camera.current = is_third_person
	tp_body_pivot.visible = is_third_person
	_sync_visibility()
	perspective_changed.emit(is_third_person)

func toggle_hands_visible() -> void:
	_hands_user_visible = not _hands_user_visible
	SettingsManager.set_setting("show_hands", _hands_user_visible)
	_sync_visibility()

func _on_photo_mode_toggled(active: bool) -> void:
	_photo_hide_hands = active
	_sync_visibility()

func _sync_visibility() -> void:
	_hands_user_visible = bool(SettingsManager.get_setting("show_hands", true))
	if hand_animator:
		hand_animator.visible = (not is_third_person) and _hands_user_visible and (not _photo_hide_hands)

func set_look_angles(p_yaw: float, p_pitch: float) -> void:
	yaw = p_yaw
	pitch = clampf(p_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))

func update_visuals(delta: float, flight: FlightController, move_input: Vector2) -> void:
	global_position = flight.current_world_pos
	_shake_phase += delta

	var fixed_fov := bool(SettingsManager.get_setting("fixed_fov", false))
	var no_shake := bool(SettingsManager.get_setting("disable_camera_shake", false))

	var target_fov := base_fov
	if not fixed_fov:
		target_fov = base_fov + flight.profile.cruise_fov_boost * flight.normalized_intensity

	fp_camera.fov = lerpf(fp_camera.fov, target_fov, clampf(delta * 3.5, 0.0, 1.0))
	tp_camera.fov = lerpf(tp_camera.fov, target_fov - 2.0, clampf(delta * 3.5, 0.0, 1.0))

	# Gentle aerodynamic camera micro-sway (strictly off in comfort mode)
	var shake_pitch := 0.0
	var shake_roll := 0.0
	if not no_shake and flight.normalized_intensity > 0.2:
		shake_pitch = sin(_shake_phase * 5.2) * 0.0045 * flight.normalized_intensity
		shake_roll = cos(_shake_phase * 3.9) * 0.0055 * flight.normalized_intensity

	var roll_bank := 0.0 if no_shake else flight.bank_angle * 0.45

	head_pivot.rotation = Vector3(pitch + shake_pitch, yaw, roll_bank + shake_roll)
	tp_spring_arm.rotation = Vector3(pitch - 0.14, yaw, 0.0)

	# Smoothly orient third-person explorer body along trajectory and tilt gracefully into glide
	if tp_body_pivot:
		var fwd := flight.current_forward
		var target_body_yaw := atan2(-fwd.x, -fwd.z) if flight.state != FlightController.State.IDLE_OBSERVE else yaw
		var target_body_pitch := 0.0
		match flight.state:
			FlightController.State.CRUISING:
				target_body_pitch = -0.78 # Aerodynamic sky-glide inclination
			FlightController.State.DEPARTING:
				target_body_pitch = -0.35
			FlightController.State.DECELERATING:
				target_body_pitch = -0.22
			FlightController.State.SAFE_CAPTURE:
				target_body_pitch = -0.10
			_:
				target_body_pitch = 0.0

		var cur_rot := tp_body_pivot.rotation
		cur_rot.y = lerp_angle(cur_rot.y, target_body_yaw, clampf(delta * 4.5, 0.0, 1.0))
		cur_rot.x = lerpf(cur_rot.x, target_body_pitch, clampf(delta * 3.2, 0.0, 1.0))
		cur_rot.z = lerpf(cur_rot.z, flight.bank_angle * 1.15, clampf(delta * 4.0, 0.0, 1.0))
		tp_body_pivot.rotation = cur_rot

	# Update rigged first-person hands
	if hand_animator:
		hand_animator.update_hands(
			delta,
			flight.state,
			flight.normalized_intensity,
			move_input,
			flight.near_departure_gate,
			_look_delta_accum
		)
	_look_delta_accum = _look_delta_accum.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))

func get_active_camera() -> Camera3D:
	return tp_camera if is_third_person else fp_camera
