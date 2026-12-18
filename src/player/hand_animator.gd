class_name HandAnimator
extends Node3D
## Drives real 5-finger skeletal poses across all 6 flight states for left & right explorer hands.
## Uses quaternion slerp on Skeleton3D finger & wrist bones so transitions never snap or hit T-pose.

var left_hand_root: Node3D
var right_hand_root: Node3D
var left_skel: Skeleton3D
var right_skel: Skeleton3D

var _left_rest_poses: Dictionary = {}
var _right_rest_poses: Dictionary = {}
var _left_current_rot: Dictionary = {}
var _right_current_rot: Dictionary = {}

var _time: float = 0.0
var _smooth_intensity: float = 0.0
var _smooth_steer: Vector2 = Vector2.ZERO
var _state: int = FlightController.State.IDLE_OBSERVE
var _near_rail: bool = false

# Base framing transforms relative to Camera3D so forearms enter cleanly from bottom-left / bottom-right
var _l_target_pos := Vector3(-0.24, -0.22, -0.40)
var _r_target_pos := Vector3(0.24, -0.22, -0.40)
var _l_target_rot := Vector3(0.22, 0.25, -0.18)
var _r_target_rot := Vector3(0.22, -0.25, 0.18)

func setup_hands(l_scene_path: String, r_scene_path: String) -> void:
	for child in get_children():
		child.queue_free()

	left_hand_root = Node3D.new()
	left_hand_root.name = "LeftHandMount"
	add_child(left_hand_root)

	right_hand_root = Node3D.new()
	right_hand_root.name = "RightHandMount"
	add_child(right_hand_root)

	var l_model := _instantiate_hand(l_scene_path, left_hand_root, true)
	var r_model := _instantiate_hand(r_scene_path, right_hand_root, false)

	left_skel = _find_skeleton(l_model)
	right_skel = _find_skeleton(r_model)
	_cache_rest_poses(left_skel, _left_rest_poses, _left_current_rot)
	_cache_rest_poses(right_skel, _right_rest_poses, _right_current_rot)

	left_hand_root.position = _l_target_pos
	right_hand_root.position = _r_target_pos

func _instantiate_hand(scene_path: String, mount: Node3D, is_left: bool) -> Node3D:
	if not ResourceLoader.exists(scene_path):
		push_warning("HandAnimator: Hand model not found at " + scene_path)
		return mount
	var packed: PackedScene = load(scene_path)
	if packed == null:
		return mount
	var inst := packed.instantiate()
	mount.add_child(inst)
	# Godot XR Tools hands face -Z with palm facing inward; orient so palms face gently down/inward naturally
	inst.scale = Vector3.ONE * 1.05
	inst.rotation_degrees = Vector3(-12.0, 12.0 if is_left else -12.0, -72.0 if is_left else 72.0)
	_set_no_clip_layers(inst)
	return inst

func _set_no_clip_layers(node: Node) -> void:
	if node is MeshInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 1.0
		var nm := node.name.to_lower()
		if "glove" in nm:
			var gmat := StandardMaterial3D.new()
			gmat.albedo_color = Color(0.68, 0.74, 0.80)
			gmat.roughness = 0.62
			gmat.metallic = 0.12
			var alb := "res://assets/imported/hands/xr_tools/textures/glove_caucasian_dark_camo.png"
			var nrm := "res://assets/imported/hands/xr_tools/textures/glove_normal.png"
			var orm := "res://assets/imported/hands/xr_tools/textures/glove_occlusionRoughnessMetallic.png"
			if ResourceLoader.exists(alb):
				gmat.albedo_texture = load(alb)
			if ResourceLoader.exists(nrm):
				gmat.normal_enabled = true
				gmat.normal_texture = load(nrm)
				gmat.normal_scale = 0.85
			if ResourceLoader.exists(orm):
				gmat.roughness_texture = load(orm)
				gmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				gmat.ao_enabled = true
				gmat.ao_texture = load(orm)
				gmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			node.material_override = gmat
	for c in node.get_children():
		_set_no_clip_layers(c)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node == null:
		return null
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null

func _cache_rest_poses(skel: Skeleton3D, rest_map: Dictionary, curr_map: Dictionary) -> void:
	rest_map.clear()
	curr_map.clear()
	if skel == null:
		return
	for i in range(skel.get_bone_count()):
		var q := skel.get_bone_pose_rotation(i)
		rest_map[i] = q
		curr_map[i] = q

func update_hands(delta: float, flight_state: int, intensity: float, steer_input: Vector2, near_rail: bool, look_sway: Vector2) -> void:
	_time += delta
	_state = flight_state
	_near_rail = near_rail
	_smooth_intensity = lerpf(_smooth_intensity, intensity, clampf(delta * 4.0, 0.0, 1.0))
	_smooth_steer = _smooth_steer.lerp(steer_input, clampf(delta * 5.0, 0.0, 1.0))

	if left_hand_root == null or right_hand_root == null:
		return

	var breath := sin(_time * 1.8) * 0.008
	var wind_flutter := sin(_time * (4.5 + _smooth_intensity * 6.5)) * (0.004 + 0.012 * _smooth_intensity)

	var finger_curl := 0.25
	var finger_spread := 0.05
	var thumb_curl := 0.18

	match flight_state:
		FlightController.State.IDLE_OBSERVE:
			if near_rail:
				# Hands gently poised near observation safety rail
				_l_target_pos = Vector3(-0.22, -0.19 + breath, -0.44)
				_r_target_pos = Vector3(0.22, -0.19 + breath, -0.44)
				_l_target_rot = Vector3(0.10, 0.16, -0.06)
				_r_target_rot = Vector3(0.10, -0.16, 0.06)
				finger_curl = 0.58
				thumb_curl = 0.38
			else:
				# Relaxed peripheral framing so view is completely clear
				_l_target_pos = Vector3(-0.27, -0.25 + breath, -0.37)
				_r_target_pos = Vector3(0.27, -0.25 + breath, -0.37)
				_l_target_rot = Vector3(0.24, 0.28, -0.18)
				_r_target_rot = Vector3(0.24, -0.28, 0.18)
				finger_curl = 0.34
				thumb_curl = 0.22

		FlightController.State.DEPARTING:
			# Smooth release from rail into open air (forearms stay angled forward/downward!)
			_l_target_pos = Vector3(-0.27, -0.22 + breath, -0.45)
			_r_target_pos = Vector3(0.27, -0.22 + breath, -0.45)
			_l_target_rot = Vector3(0.18, 0.22, -0.14)
			_r_target_rot = Vector3(0.18, -0.22, 0.14)
			finger_curl = 0.16
			finger_spread = 0.12
			thumb_curl = 0.12

		FlightController.State.CRUISING:
			# Expressive wind-gliding posture: gloved hands clearly extended forward, never tilting elbow toward lens
			var sx := _smooth_steer.x
			var sy := _smooth_steer.y
			_l_target_pos = Vector3(-0.30 - sx * 0.025, -0.23 + wind_flutter + sx * 0.028 - sy * 0.018, -0.46)
			_r_target_pos = Vector3(0.30 - sx * 0.025, -0.23 - wind_flutter - sx * 0.028 - sy * 0.018, -0.46)
			_l_target_rot = Vector3(0.16 - sy * 0.08, 0.28, -0.18 - sx * 0.16)
			_r_target_rot = Vector3(0.16 - sy * 0.08, -0.28, 0.18 - sx * 0.16)
			finger_curl = 0.14 + 0.06 * sin(_time * 2.4)
			finger_spread = 0.15
			thumb_curl = 0.10

		FlightController.State.DECELERATING:
			# Palms gently open forward to meet luminous deceleration airflow
			_l_target_pos = Vector3(-0.26, -0.21 + breath * 1.4, -0.46)
			_r_target_pos = Vector3(0.26, -0.21 + breath * 1.4, -0.46)
			_l_target_rot = Vector3(0.28, 0.18, -0.12)
			_r_target_rot = Vector3(0.28, -0.18, 0.12)
			finger_curl = 0.10
			finger_spread = 0.14
			thumb_curl = 0.08

		FlightController.State.SAFE_CAPTURE:
			# Weightless floating grace in water portal / flower canopy / starlight field
			var float_w := sin(_time * 1.5) * 0.018
			_l_target_pos = Vector3(-0.27, -0.22 + float_w, -0.44)
			_r_target_pos = Vector3(0.27, -0.22 - float_w, -0.44)
			_l_target_rot = Vector3(0.20, 0.24, -0.12 + float_w * 2.2)
			_r_target_rot = Vector3(0.20, -0.24, 0.12 + float_w * 2.2)
			finger_curl = 0.22 + sin(_time * 1.9) * 0.07
			finger_spread = 0.10
			thumb_curl = 0.14

		FlightController.State.COMPLETED:
			# Calm relaxed framing at panoramic sanctuary
			_l_target_pos = Vector3(-0.28, -0.25 + breath, -0.37)
			_r_target_pos = Vector3(0.28, -0.25 + breath, -0.37)
			_l_target_rot = Vector3(0.22, 0.26, -0.16)
			_r_target_rot = Vector3(0.22, -0.26, 0.16)
			finger_curl = 0.32
			thumb_curl = 0.20

	# Subtle inertia lag from mouse look
	var lag := Vector3(clampf(-look_sway.x * 0.018, -0.035, 0.035), clampf(look_sway.y * 0.015, -0.03, 0.03), 0.0)
	var k := clampf(delta * 6.5, 0.0, 1.0)
	left_hand_root.position = left_hand_root.position.lerp(_l_target_pos + lag, k)
	right_hand_root.position = right_hand_root.position.lerp(_r_target_pos + lag, k)
	left_hand_root.rotation = left_hand_root.rotation.lerp(_l_target_rot, k)
	right_hand_root.rotation = right_hand_root.rotation.lerp(_r_target_rot, k)

	_apply_finger_bones(left_skel, _left_rest_poses, _left_current_rot, finger_curl, finger_spread, thumb_curl, delta, true)
	_apply_finger_bones(right_skel, _right_rest_poses, _right_current_rot, finger_curl, finger_spread, thumb_curl, delta, false)

func _apply_finger_bones(skel: Skeleton3D, rest_map: Dictionary, curr_map: Dictionary, curl: float, spread: float, thumb_curl: float, delta: float, is_left: bool) -> void:
	if skel == null:
		return
	var blend_k := clampf(delta * 7.5, 0.0, 1.0)
	var side_sign := 1.0 if is_left else -1.0

	for i in range(skel.get_bone_count()):
		var bname := skel.get_bone_name(i).to_lower()
		var rest_q: Quaternion = rest_map.get(i, Quaternion.IDENTITY)
		var delta_euler := Vector3.ZERO

		if "thumb" in bname:
			delta_euler = Vector3(thumb_curl * 0.7, 0.0, side_sign * thumb_curl * 0.25)
		elif "index" in bname:
			delta_euler = Vector3(curl * 0.85, 0.0, side_sign * spread * 0.45)
		elif "middle" in bname:
			delta_euler = Vector3(curl * 0.95, 0.0, 0.0)
		elif "ring" in bname:
			delta_euler = Vector3(curl * 1.05, 0.0, -side_sign * spread * 0.35)
		elif "little" in bname or "pinky" in bname:
			delta_euler = Vector3(curl * 1.15, 0.0, -side_sign * spread * 0.65)
		elif "wrist" in bname:
			delta_euler = Vector3(sin(_time * 1.4) * 0.04, 0.0, 0.0)

		var target_q := rest_q * Quaternion.from_euler(delta_euler)
		var prev_q: Quaternion = curr_map.get(i, rest_q)
		var next_q := prev_q.slerp(target_q, blend_k)
		curr_map[i] = next_q
		skel.set_bone_pose_rotation(i, next_q)
