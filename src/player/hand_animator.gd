class_name HandAnimator
extends Node3D
## Drives real 5-finger skeletal poses across Freefall, High-Speed Dive, Paraglider Brake Grip,
## Observation Deck, Safe Capture, and Relaxed Rest — with realistic aerodynamic wind buffet!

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
		return mount
	var packed: PackedScene = load(scene_path)
	if packed == null:
		return mount
	var inst := packed.instantiate()
	mount.add_child(inst)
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

func update_hands(delta: float, flight: FlightController, steer_input: Vector2, look_sway: Vector2) -> void:
	_time += delta
	var k_smooth := 1.0 - exp(-9.0 * delta)
	_smooth_intensity = lerpf(_smooth_intensity, flight.normalized_intensity, k_smooth)
	_smooth_steer = _smooth_steer.lerp(steer_input, k_smooth)

	if left_hand_root == null or right_hand_root == null:
		return

	var breath := sin(_time * 1.8) * 0.007
	# Authentic aerodynamic wind-buffet vibration during high-speed freefall!
	var buffet_amp := (0.003 + 0.014 * _smooth_intensity * _smooth_intensity) * (0.25 if flight.paraglider_open else 1.0)
	var buffet_l := Vector3(sin(_time * 19.0) * buffet_amp * 0.6, cos(_time * 24.0) * buffet_amp, 0.0)
	var buffet_r := Vector3(cos(_time * 21.0) * buffet_amp * 0.6, sin(_time * 26.0) * buffet_amp, 0.0)

	var finger_curl := 0.25
	var finger_spread := 0.06
	var thumb_curl := 0.18

	match flight.state:
		FlightController.State.IDLE_OBSERVE:
			if flight.near_departure_gate:
				_l_target_pos = Vector3(-0.23, -0.20 + breath, -0.44)
				_r_target_pos = Vector3(0.23, -0.20 + breath, -0.44)
				_l_target_rot = Vector3(0.14, 0.18, -0.08)
				_r_target_rot = Vector3(0.14, -0.18, 0.08)
				finger_curl = 0.56
				thumb_curl = 0.36
			else:
				_l_target_pos = Vector3(-0.28, -0.26 + breath, -0.37)
				_r_target_pos = Vector3(0.28, -0.26 + breath, -0.37)
				_l_target_rot = Vector3(0.24, 0.28, -0.18)
				_r_target_rot = Vector3(0.24, -0.28, 0.18)
				finger_curl = 0.34
				thumb_curl = 0.22

		FlightController.State.DEPARTING:
			_l_target_pos = Vector3(-0.29, -0.20 + breath, -0.46)
			_r_target_pos = Vector3(0.29, -0.20 + breath, -0.46)
			_l_target_rot = Vector3(0.16, 0.26, -0.16)
			_r_target_rot = Vector3(0.16, -0.26, 0.16)
			finger_curl = 0.14
			finger_spread = 0.15
			thumb_curl = 0.10

		FlightController.State.CRUISING:
			var sx := _smooth_steer.x
			var sy := _smooth_steer.y
			if flight.paraglider_open:
				# Hands raised to grip the left & right Paraglider brake toggles, pulling down on the turning side!
				var pull_l := clampf(-sx * 0.08, -0.02, 0.09)
				var pull_r := clampf(sx * 0.08, -0.02, 0.09)
				_l_target_pos = Vector3(-0.34, -0.06 - pull_l + breath, -0.42)
				_r_target_pos = Vector3(0.34, -0.06 - pull_r + breath, -0.42)
				_l_target_rot = Vector3(0.42, 0.18, 0.12)
				_r_target_rot = Vector3(0.42, -0.18, -0.12)
				finger_curl = 0.92 # Firmly gripping brake toggle handles!
				finger_spread = 0.02
				thumb_curl = 0.75
			elif flight.is_diving_fast:
				# High-speed tucked aero-dive posture
				_l_target_pos = Vector3(-0.24 - sx * 0.02, -0.24 - sy * 0.02, -0.47)
				_r_target_pos = Vector3(0.24 - sx * 0.02, -0.24 - sy * 0.02, -0.47)
				_l_target_rot = Vector3(0.10, 0.18, -0.10 - sx * 0.14)
				_r_target_rot = Vector3(0.10, -0.18, 0.10 - sx * 0.14)
				finger_curl = 0.06
				finger_spread = 0.05
				thumb_curl = 0.05
			else:
				# Exhilarating freefall skydiving spread
				_l_target_pos = Vector3(-0.31 - sx * 0.03, -0.22 + sx * 0.03 - sy * 0.02, -0.46)
				_r_target_pos = Vector3(0.31 - sx * 0.03, -0.22 - sx * 0.03 - sy * 0.02, -0.46)
				_l_target_rot = Vector3(0.16 - sy * 0.08, 0.30, -0.20 - sx * 0.18)
				_r_target_rot = Vector3(0.16 - sy * 0.08, -0.30, 0.20 - sx * 0.18)
				finger_curl = 0.12 + 0.05 * sin(_time * 4.0)
				finger_spread = 0.18
				thumb_curl = 0.08

		FlightController.State.DECELERATING:
			_l_target_pos = Vector3(-0.27, -0.20 + breath * 1.4, -0.46)
			_r_target_pos = Vector3(0.27, -0.20 + breath * 1.4, -0.46)
			_l_target_rot = Vector3(0.28, 0.20, -0.12)
			_r_target_rot = Vector3(0.28, -0.20, 0.12)
			finger_curl = 0.10
			finger_spread = 0.16
			thumb_curl = 0.08

		FlightController.State.SAFE_CAPTURE:
			var float_w := sin(_time * 1.6) * 0.018
			_l_target_pos = Vector3(-0.27, -0.22 + float_w, -0.44)
			_r_target_pos = Vector3(0.27, -0.22 - float_w, -0.44)
			_l_target_rot = Vector3(0.20, 0.24, -0.12 + float_w * 2.2)
			_r_target_rot = Vector3(0.20, -0.24, 0.12 + float_w * 2.2)
			finger_curl = 0.22 + sin(_time * 1.9) * 0.07
			finger_spread = 0.10
			thumb_curl = 0.14

		FlightController.State.COMPLETED:
			_l_target_pos = Vector3(-0.28, -0.25 + breath, -0.38)
			_r_target_pos = Vector3(0.28, -0.25 + breath, -0.38)
			_l_target_rot = Vector3(0.22, 0.26, -0.16)
			_r_target_rot = Vector3(0.22, -0.26, 0.16)
			finger_curl = 0.30
			thumb_curl = 0.18

	var lag := Vector3(clampf(-look_sway.x * 0.016, -0.032, 0.032), clampf(look_sway.y * 0.014, -0.028, 0.028), 0.0)
	var k := 1.0 - exp(-10.0 * delta)
	left_hand_root.position = left_hand_root.position.lerp(_l_target_pos + lag + buffet_l, k)
	right_hand_root.position = right_hand_root.position.lerp(_r_target_pos + lag + buffet_r, k)
	left_hand_root.rotation = left_hand_root.rotation.lerp(_l_target_rot, k)
	right_hand_root.rotation = right_hand_root.rotation.lerp(_r_target_rot, k)

	_apply_finger_bones(left_skel, _left_rest_poses, _left_current_rot, finger_curl, finger_spread, thumb_curl, delta, true)
	_apply_finger_bones(right_skel, _right_rest_poses, _right_current_rot, finger_curl, finger_spread, thumb_curl, delta, false)

func _apply_finger_bones(skel: Skeleton3D, rest_map: Dictionary, curr_map: Dictionary, curl: float, spread: float, thumb_curl: float, delta: float, is_left: bool) -> void:
	if skel == null:
		return
	var blend_k := 1.0 - exp(-11.0 * delta)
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
			delta_euler = Vector3(sin(_time * 1.6) * 0.03, 0.0, 0.0)

		var target_q := rest_q * Quaternion.from_euler(delta_euler)
		var prev_q: Quaternion = curr_map.get(i, rest_q)
		var next_q := prev_q.slerp(target_q, blend_k)
		curr_map[i] = next_q
		skel.set_bone_pose_rotation(i, next_q)
