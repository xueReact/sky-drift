class_name PlayerRig
extends Node3D
## Silky native-refresh-rate First/Third-Person Rig with sculpted 13-Cell 3D Paraglider Wing,
## velocity-driven dynamic FOV, aerodynamic camera wind-buffet, and wingtip trail anchors.

signal perspective_changed(is_third_person: bool)

const HAND_L_PATH := "res://assets/imported/hands/explorer_hand_l.glb"
const HAND_R_PATH := "res://assets/imported/hands/explorer_hand_r.glb"
const CHAR_PATH := "res://assets/imported/character/explorer_character.glb"
const GLIDER_PATH := "res://assets/imported/shared/paraglider_wing.glb"

var is_third_person: bool = false
var yaw: float = 0.0
var pitch: float = -0.22
var _smooth_yaw: float = 0.0
var _smooth_pitch: float = -0.22
var base_fov: float = 74.0

var head_pivot: Node3D
var fp_camera: Camera3D
var hand_animator: HandAnimator

var glider_pivot: Node3D
var glider_model: Node3D
var wingtip_l_marker: Marker3D
var wingtip_r_marker: Marker3D

var tp_body_pivot: Node3D
var tp_character: Node3D
var tp_anim_player: AnimationPlayer
var tp_spring_arm: SpringArm3D
var tp_camera: Camera3D

var _look_delta_accum: Vector2 = Vector2.ZERO
var _hands_user_visible: bool = true
var _photo_hide_hands: bool = false
var _buffet_t: float = 0.0

func _ready() -> void:
	_build_rig()
	SettingsManager.settings_changed.connect(_sync_visibility)
	GameManager.photo_mode_toggled.connect(_on_photo_mode_toggled)
	_sync_visibility()

func _build_rig() -> void:
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.62, 0.0)
	add_child(head_pivot)

	fp_camera = Camera3D.new()
	fp_camera.name = "FirstPersonCamera"
	fp_camera.fov = base_fov
	fp_camera.near = 0.04
	fp_camera.far = 3200.0
	fp_camera.current = true
	head_pivot.add_child(fp_camera)

	hand_animator = HandAnimator.new()
	hand_animator.name = "FirstPersonHands"
	fp_camera.add_child(hand_animator)
	hand_animator.setup_hands(HAND_L_PATH, HAND_R_PATH)

	# Real 3D Sculpted 13-Cell Paraglider Canopy overhead (visible in BOTH 1P when looking up AND 3P!)
	glider_pivot = Node3D.new()
	glider_pivot.name = "ParagliderPivot"
	glider_pivot.position = Vector3(0.0, 1.05, 0.0)
	glider_pivot.visible = false
	add_child(glider_pivot)

	if ResourceLoader.exists(GLIDER_PATH):
		var gpack: PackedScene = load(GLIDER_PATH)
		if gpack:
			glider_model = gpack.instantiate()
			glider_model.name = "ParagliderWingMesh"
			glider_pivot.add_child(glider_model)

	wingtip_l_marker = Marker3D.new()
	wingtip_l_marker.position = Vector3(-4.5, 2.2, 0.4)
	glider_pivot.add_child(wingtip_l_marker)

	wingtip_r_marker = Marker3D.new()
	wingtip_r_marker.position = Vector3(4.5, 2.2, 0.4)
	glider_pivot.add_child(wingtip_r_marker)

	# Third-person explorer character
	tp_body_pivot = Node3D.new()
	tp_body_pivot.name = "ThirdPersonBody"
	tp_body_pivot.visible = false
	add_child(tp_body_pivot)

	if ResourceLoader.exists(CHAR_PATH):
		var packed: PackedScene = load(CHAR_PATH)
		if packed:
			tp_character = packed.instantiate()
			tp_character.name = "ExplorerModel"
			tp_character.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			tp_body_pivot.add_child(tp_character)
			tp_anim_player = _find_anim_player(tp_character)
			_play_anim_match("Idle")

	tp_spring_arm = SpringArm3D.new()
	tp_spring_arm.name = "ThirdPersonSpringArm"
	tp_spring_arm.position = Vector3(0.0, 2.1, 0.0)
	tp_spring_arm.spring_length = 5.4
	tp_spring_arm.margin = 0.4
	add_child(tp_spring_arm)

	tp_camera = Camera3D.new()
	tp_camera.name = "ThirdPersonCamera"
	tp_camera.fov = 72.0
	tp_camera.near = 0.1
	tp_camera.far = 3200.0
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

func _play_anim_match(keyword: String) -> void:
	if tp_anim_player == null:
		return
	for a in tp_anim_player.get_animation_list():
		if keyword.to_lower() in a.to_lower():
			if tp_anim_player.current_animation != a:
				tp_anim_player.play(a, 0.25)
				var anim_res := tp_anim_player.get_animation(a)
				if anim_res:
					anim_res.loop_mode = Animation.LOOP_LINEAR
			return

func handle_mouse_motion(relative: Vector2) -> void:
	var sens := float(SettingsManager.get_setting("mouse_sensitivity", 0.22)) * 0.009
	yaw -= relative.x * sens
	pitch = clampf(pitch - relative.y * sens, deg_to_rad(-84.0), deg_to_rad(84.0))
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
	pitch = clampf(p_pitch, deg_to_rad(-84.0), deg_to_rad(84.0))
	_smooth_yaw = yaw
	_smooth_pitch = pitch

func update_visuals(delta: float, flight: FlightController, move_input: Vector2) -> void:
	# Silky frame-rate-independent interpolation (zero 60Hz stutter!)
	global_position = flight.current_world_pos
	_buffet_t += delta

	# Ultra-responsive exponential micro-smoothing on camera look (feels crisp + velvety!)
	var cam_k := 1.0 - exp(-32.0 * delta)
	_smooth_yaw = lerp_angle(_smooth_yaw, yaw, cam_k)
	_smooth_pitch = lerpf(_smooth_pitch, pitch, cam_k)

	var fixed_fov := bool(SettingsManager.get_setting("fixed_fov", false))
	var no_shake := bool(SettingsManager.get_setting("disable_camera_shake", false))

	# Dramatic FOV rush during high-speed freefall dive, serene FOV under paraglider
	var fov_boost := 0.0
	if not fixed_fov:
		if flight.paraglider_open:
			fov_boost = 5.0 * flight.normalized_intensity
		else:
			fov_boost = (22.0 if flight.is_diving_fast else 14.0) * flight.normalized_intensity
	var fov_k := 1.0 - exp(-5.0 * delta)
	fp_camera.fov = lerpf(fp_camera.fov, base_fov + fov_boost, fov_k)
	tp_camera.fov = lerpf(tp_camera.fov, 72.0 + fov_boost * 0.75, fov_k)

	# Pull third-person SpringArm further back smoothly when Paraglider is deployed so full canopy fits gloriously in frame!
	var target_arm := 9.2 if flight.paraglider_open else (5.8 if flight.state == FlightController.State.CRUISING else 4.5)
	tp_spring_arm.spring_length = lerpf(tp_spring_arm.spring_length, target_arm, 1.0 - exp(-4.0 * delta))

	# Realistic wind-pressure micro-buffet in high-speed dive (off in comfort mode)
	var shake_pitch := 0.0
	var shake_roll := 0.0
	if not no_shake and flight.normalized_intensity > 0.25 and not flight.paraglider_open:
		var amp := (0.004 + 0.008 * flight.normalized_intensity) * (1.4 if flight.is_diving_fast else 1.0)
		shake_pitch = sin(_buffet_t * 17.5) * amp
		shake_roll = cos(_buffet_t * 14.2) * amp * 1.15

	var roll_bank := 0.0 if no_shake else flight.bank_angle * (0.55 if flight.paraglider_open else 0.42)
	head_pivot.rotation = Vector3(_smooth_pitch + shake_pitch, _smooth_yaw, roll_bank + shake_roll)
	tp_spring_arm.rotation = Vector3(_smooth_pitch - 0.16, _smooth_yaw, 0.0)

	# Update sculpted 3D Paraglider Canopy inflation, banking, and canopy billow!
	if glider_pivot:
		var inf := flight.canopy_inflate
		glider_pivot.visible = inf > 0.03
		if glider_pivot.visible:
			var billow := 1.0 + sin(_buffet_t * 4.2) * 0.025
			glider_pivot.scale = Vector3(inf * billow, inf, inf * (0.85 + 0.15 * inf))
			glider_pivot.rotation = Vector3(
				flight.pitch_angle * 0.85,
				lerp_angle(glider_pivot.rotation.y, _smooth_yaw, 1.0 - exp(-5.0 * delta)),
				flight.bank_angle * 1.1
			)

	# Third-person Explorer dynamic skydiving / paragliding body posture
	if tp_body_pivot:
		var target_body_yaw := _smooth_yaw
		var target_body_pitch := 0.0
		match flight.state:
			FlightController.State.CRUISING:
				if flight.paraglider_open:
					target_body_pitch = -0.18 # Seated upright beneath canopy harness!
					_play_anim_match("Idle")
				else:
					target_body_pitch = -1.25 if flight.is_diving_fast else -0.88 # Dramatic aerodynamic sky-dive!
					_play_anim_match("midair")
			FlightController.State.DEPARTING:
				target_body_pitch = -0.45
				_play_anim_match("jump")
			FlightController.State.DECELERATING:
				target_body_pitch = -0.20
				_play_anim_match("Idle")
			_:
				target_body_pitch = 0.0
				_play_anim_match("Idle")

		var bk := 1.0 - exp(-6.0 * delta)
		var cur := tp_body_pivot.rotation
		cur.y = lerp_angle(cur.y, target_body_yaw, bk)
		cur.x = lerpf(cur.x, target_body_pitch, bk)
		cur.z = lerpf(cur.z, flight.bank_angle * 1.15, bk)
		tp_body_pivot.rotation = cur

	if hand_animator:
		hand_animator.update_hands(delta, flight, move_input, _look_delta_accum)
	_look_delta_accum = _look_delta_accum.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))

func get_wingtip_positions(flight: FlightController) -> Array[Vector3]:
	if flight.paraglider_open and glider_pivot.visible:
		return [wingtip_l_marker.global_position, wingtip_r_marker.global_position]
	# During freefall, trail off left/right shoulders/hands
	var right_v := Vector3(cos(_smooth_yaw), 0.0, -sin(_smooth_yaw))
	return [global_position + Vector3(0, 1.3, 0) - right_v * 0.9, global_position + Vector3(0, 1.3, 0) + right_v * 0.9]

func get_active_camera() -> Camera3D:
	return tp_camera if is_third_person else fp_camera
