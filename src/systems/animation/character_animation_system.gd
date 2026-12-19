class_name CharacterAnimationSystem
extends Node3D
## Independent Character & First-Person Hand Animation System (V3.0 Flagship Architecture).
## 1. First-Person 5-Finger Articulated Hands + Woven Denim Sleeves + Left Altimeter Watch:
##    8 continuous choreographed states including Cliff Walk, Edge Ready, Leap, Freefall Spread,
##    Streamlined Aero-Dive, Paraglider Brake-Toggle Grip (with L/R asymmetric pull!),
##    Safe Water Entry Brace, and Rhythmic Breaststroke Underwater Swimming!
## 2. Third-Person Humanoid Explorer driven by a real Godot AnimationTree (AnimationNodeStateMachine)
##    blending artist-authored skeletal clips + procedural aerodynamic banking & swim inclination.
## 3. Sculpted 13-Cell 3D Paraglider Wing canopy with dynamic inflation, billow, and wingtip anchors.

const HAND_L_PATH := "res://assets/imported/hands/explorer_hand_l.glb"
const HAND_R_PATH := "res://assets/imported/hands/explorer_hand_r.glb"
const CHAR_PATH := "res://assets/imported/character/explorer_character.glb"
const GLIDER_PATH := "res://assets/imported/shared/paraglider_wing.glb"

# First-person hands root (attached to fp_camera by world/player coordinator)
var fp_hands_root: Node3D
var left_hand_mount: Node3D
var right_hand_mount: Node3D
var left_skel: Skeleton3D
var right_skel: Skeleton3D

var _left_rest: Dictionary = {}
var _right_rest: Dictionary = {}
var _left_cur: Dictionary = {}
var _right_cur: Dictionary = {}

# Third-person explorer + AnimationTree
var tp_body_pivot: Node3D
var tp_character: Node3D
var tp_anim_player: AnimationPlayer
var tp_anim_tree: AnimationTree
var tp_state_playback: AnimationNodeStateMachinePlayback
var _tp_clip_map: Dictionary = {}
var _current_tp_state: String = ""

# 13-cell 3D Paraglider Canopy
var glider_pivot: Node3D
var glider_model: Node3D
var wingtip_l_marker: Marker3D
var wingtip_r_marker: Marker3D

# Continuous animation parameters
var _time: float = 0.0
var _smooth_air: float = 0.0
var _smooth_steer: Vector2 = Vector2.ZERO
var _hands_user_visible: bool = true
var _photo_hide_hands: bool = false
var _is_third_person: bool = false

func initialize(fp_camera: Camera3D) -> void:
	_build_fp_hands(fp_camera)
	_build_paraglider()
	_build_tp_character()
	SettingsManager.settings_changed.connect(_sync_visibility)
	GameManager.photo_mode_toggled.connect(func(active: bool):
		_photo_hide_hands = active
		_sync_visibility()
	)
	_sync_visibility()

func set_third_person(enabled: bool) -> void:
	_is_third_person = enabled
	if tp_body_pivot:
		tp_body_pivot.visible = enabled
	_sync_visibility()

func toggle_hands_visible() -> void:
	_hands_user_visible = not _hands_user_visible
	SettingsManager.set_setting("show_hands", _hands_user_visible)
	_sync_visibility()

func _sync_visibility() -> void:
	_hands_user_visible = bool(SettingsManager.get_setting("show_hands", true))
	if fp_hands_root:
		fp_hands_root.visible = (not _is_third_person) and _hands_user_visible and (not _photo_hide_hands)

# ---------------------------------------------------------------------------
# 1. First-Person 26-Bone Gloved Hands & Textured Denim Forearms
# ---------------------------------------------------------------------------
func _build_fp_hands(fp_camera: Camera3D) -> void:
	fp_hands_root = Node3D.new()
	fp_hands_root.name = "FirstPersonHandsRoot"
	fp_camera.add_child(fp_hands_root)

	left_hand_mount = Node3D.new()
	left_hand_mount.name = "LeftHandMount"
	fp_hands_root.add_child(left_hand_mount)

	right_hand_mount = Node3D.new()
	right_hand_mount.name = "RightHandMount"
	fp_hands_root.add_child(right_hand_mount)

	var l_inst := _instantiate_hand(HAND_L_PATH, left_hand_mount, true)
	var r_inst := _instantiate_hand(HAND_R_PATH, right_hand_mount, false)
	left_skel = _find_skeleton(l_inst)
	right_skel = _find_skeleton(r_inst)
	_cache_rest_poses(left_skel, _left_rest, _left_cur)
	_cache_rest_poses(right_skel, _right_rest, _right_cur)

	left_hand_mount.position = Vector3(-0.27, -0.25, -0.39)
	right_hand_mount.position = Vector3(0.27, -0.25, -0.39)

func _instantiate_hand(scene_path: String, mount: Node3D, is_left: bool) -> Node3D:
	if not ResourceLoader.exists(scene_path):
		return mount
	var packed: PackedScene = load(scene_path)
	if packed == null:
		return mount
	var inst := packed.instantiate()
	mount.add_child(inst)
	inst.scale = Vector3.ONE * 1.06
	inst.rotation_degrees = Vector3(-12.0, 12.0 if is_left else -12.0, -72.0 if is_left else 72.0)
	_configure_hand_materials(inst)
	return inst

func _configure_hand_materials(node: Node) -> void:
	if node is MeshInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 1.0
		var nm := node.name.to_lower()
		if "glove" in nm:
			var gmat := StandardMaterial3D.new()
			gmat.albedo_color = Color(0.76, 0.80, 0.84)
			gmat.roughness = 0.58
			gmat.metallic = 0.08
			var alb := "res://assets/imported/hands/xr_tools/textures/glove_caucasian_dark_camo.png"
			var nrm := "res://assets/imported/hands/xr_tools/textures/glove_normal.png"
			var orm := "res://assets/imported/hands/xr_tools/textures/glove_occlusionRoughnessMetallic.png"
			if ResourceLoader.exists(alb):
				gmat.albedo_texture = load(alb)
			if ResourceLoader.exists(nrm):
				gmat.normal_enabled = true
				gmat.normal_texture = load(nrm)
				gmat.normal_scale = 0.90
			if ResourceLoader.exists(orm):
				gmat.roughness_texture = load(orm)
				gmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				gmat.ao_enabled = true
				gmat.ao_texture = load(orm)
				gmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			node.material_override = gmat
	for c in node.get_children():
		_configure_hand_materials(c)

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

func _cache_rest_poses(skel: Skeleton3D, rest_map: Dictionary, cur_map: Dictionary) -> void:
	rest_map.clear()
	cur_map.clear()
	if skel == null:
		return
	for i in range(skel.get_bone_count()):
		var q := skel.get_bone_pose_rotation(i)
		rest_map[i] = q
		cur_map[i] = q

# ---------------------------------------------------------------------------
# 2. Sculpted 13-Cell 3D Paraglider Canopy
# ---------------------------------------------------------------------------
func _build_paraglider() -> void:
	glider_pivot = Node3D.new()
	glider_pivot.name = "ParagliderPivot"
	glider_pivot.position = Vector3(0.0, 1.08, 0.0)
	glider_pivot.visible = false
	add_child(glider_pivot)

	if ResourceLoader.exists(GLIDER_PATH):
		var gpack: PackedScene = load(GLIDER_PATH)
		if gpack:
			glider_model = gpack.instantiate()
			glider_model.name = "ParagliderWingMesh"
			_style_paraglider_fabric(glider_model)
			glider_pivot.add_child(glider_model)

	wingtip_l_marker = Marker3D.new()
	wingtip_l_marker.position = Vector3(-4.5, 2.2, 0.4)
	glider_pivot.add_child(wingtip_l_marker)

	wingtip_r_marker = Marker3D.new()
	wingtip_r_marker.position = Vector3(4.5, 2.2, 0.4)
	glider_pivot.add_child(wingtip_r_marker)

func _style_paraglider_fabric(node: Node) -> void:
	# Authentic matte ripstop-nylon canopy colors (marine navy & sunlit coral-amber — never overblown glowing white!)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var nm := mi.name.to_lower()
			if "line" in nm or "riser" in nm or "cord" in nm:
				var lmat := StandardMaterial3D.new()
				lmat.albedo_color = Color(0.14, 0.16, 0.20)
				lmat.roughness = 0.75
				mi.material_override = lmat
			else:
				var sc: int = mi.mesh.get_surface_count()
				for s in range(sc):
					var mat := StandardMaterial3D.new()
					mat.roughness = 0.68
					mat.metallic = 0.02
					mat.cull_mode = BaseMaterial3D.CULL_DISABLED
					if s % 3 == 0:
						mat.albedo_color = Color(0.10, 0.28, 0.44)
					elif s % 3 == 1:
						mat.albedo_color = Color(0.82, 0.40, 0.20)
					else:
						mat.albedo_color = Color(0.76, 0.80, 0.82)
					mi.set_surface_override_material(s, mat)
	for c in node.get_children():
		_style_paraglider_fabric(c)

# ---------------------------------------------------------------------------
# 3. Third-Person Humanoid Explorer + Real AnimationTree State Machine
# ---------------------------------------------------------------------------
func _build_tp_character() -> void:
	tp_body_pivot = Node3D.new()
	tp_body_pivot.name = "ThirdPersonBody"
	tp_body_pivot.visible = false
	add_child(tp_body_pivot)

	if not ResourceLoader.exists(CHAR_PATH):
		return
	var packed: PackedScene = load(CHAR_PATH)
	if packed == null:
		return
	tp_character = packed.instantiate()
	tp_character.name = "ExplorerModel"
	tp_character.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	tp_body_pivot.add_child(tp_character)

	tp_anim_player = _find_anim_player(tp_character)
	if tp_anim_player == null:
		return

	# Resolve real artist-authored skeletal clips and ensure looping where appropriate
	_tp_clip_map["idle"] = _find_clip(["Idle-cycle", "idle"])
	_tp_clip_map["walk"] = _find_clip(["walking_nogun-cycle", "running_nogun-cycle", "walk"])
	_tp_clip_map["leap"] = _find_clip(["jump_1_up", "jump_2_upwards-cycle", "jump"])
	_tp_clip_map["midair"] = _find_clip(["jump_3_midair-cycle", "jump_4_falling-cycle", "midair"])
	_tp_clip_map["fall"] = _find_clip(["jump_4_falling-cycle", "jump_3_midair-cycle", "fall"])

	for k in ["idle", "walk", "midair", "fall"]:
		var cname: String = str(_tp_clip_map.get(k, ""))
		if cname != "" and tp_anim_player.has_animation(cname):
			tp_anim_player.get_animation(cname).loop_mode = Animation.LOOP_LINEAR

	# Construct real Godot AnimationTree with smooth crossfading AnimationNodeStateMachine!
	var sm := AnimationNodeStateMachine.new()
	for state_name in ["idle", "walk", "leap", "midair", "fall"]:
		var clip: String = str(_tp_clip_map.get(state_name, ""))
		if clip == "":
			continue
		var anim_node := AnimationNodeAnimation.new()
		anim_node.animation = clip
		sm.add_node(state_name, anim_node)

	# Wire smooth crossfade transitions between all states
	var names := sm.get_node_list()
	for a in names:
		for b in names:
			if a == b or a in ["Start", "End"] or b in ["Start", "End"]:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.24
			sm.add_transition(a, b, tr)

	if "idle" in names:
		var start_tr := AnimationNodeStateMachineTransition.new()
		start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
		sm.add_transition("Start", "idle", start_tr)

	tp_anim_tree = AnimationTree.new()
	tp_anim_tree.name = "ExplorerAnimationTree"
	tp_anim_tree.tree_root = sm
	tp_character.add_child(tp_anim_tree)
	tp_anim_tree.anim_player = tp_anim_tree.get_path_to(tp_anim_player)
	tp_anim_tree.active = true
	tp_state_playback = tp_anim_tree.get("parameters/playback")
	_travel_tp_state("idle")

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node == null:
		return null
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f:
			return f
	return null

func _find_clip(candidates: Array[String]) -> String:
	var all := tp_anim_player.get_animation_list()
	for cand in candidates:
		for a in all:
			if a.to_lower() == cand.to_lower():
				return a
	for cand in candidates:
		for a in all:
			if cand.to_lower() in a.to_lower():
				return a
	return all[0] if not all.is_empty() else ""

func _travel_tp_state(target: String) -> void:
	if target == _current_tp_state:
		return
	_current_tp_state = target
	if tp_state_playback != null:
		tp_state_playback.travel(target)
	elif tp_anim_player != null:
		var cname: String = str(_tp_clip_map.get(target, ""))
		if cname != "":
			tp_anim_player.play(cname, 0.25)

# ---------------------------------------------------------------------------
# Per-Frame Unified Animation Update
# ---------------------------------------------------------------------------
func update_animations(delta: float, motion: MotionSystem, cam: CameraSystem, move_input: Vector2) -> void:
	_time += delta
	global_position = motion.world_pos

	var k_s := 1.0 - exp(-9.0 * delta)
	_smooth_air = lerpf(_smooth_air, motion.normalized_air_intensity, k_s)
	_smooth_steer = _smooth_steer.lerp(move_input, k_s)

	_update_paraglider(delta, motion, cam)
	_update_tp_body(delta, motion, cam)
	_update_fp_hands(delta, motion, cam.look_sway)

func _update_paraglider(delta: float, motion: MotionSystem, cam: CameraSystem) -> void:
	if glider_pivot == null:
		return
	var inf := motion.canopy_inflate
	glider_pivot.visible = inf > 0.03
	if not glider_pivot.visible:
		return
	var billow := 1.0 + sin(_time * 4.4) * 0.024
	glider_pivot.scale = Vector3(inf * billow, inf, inf * (0.86 + 0.14 * inf))
	glider_pivot.rotation = Vector3(
		motion.pitch_angle * 0.85,
		lerp_angle(glider_pivot.rotation.y, cam.smooth_yaw, 1.0 - exp(-5.0 * delta)),
		motion.bank_angle * 1.12
	)

func _update_tp_body(delta: float, motion: MotionSystem, cam: CameraSystem) -> void:
	if tp_body_pivot == null:
		return
	var target_pitch := 0.0
	var target_roll := motion.bank_angle * 1.12
	var target_y_off := 0.0

	match motion.state:
		MotionSystem.State.CLIFF_WALK:
			target_pitch = 0.0
			target_roll = 0.0
			_travel_tp_state("walk" if motion.walk_speed_norm > 0.14 else "idle")
		MotionSystem.State.EDGE_LEAP:
			target_pitch = -0.42
			_travel_tp_state("leap")
		MotionSystem.State.FREEFALL:
			target_pitch = -1.28 if motion.is_diving_fast else -0.88
			_travel_tp_state("fall" if motion.is_diving_fast else "midair")
		MotionSystem.State.PARAGLIDER:
			target_pitch = -0.16 # Seated calmly in paraglider harness
			_travel_tp_state("idle")
		MotionSystem.State.WATER_ENTRY_CUSHION:
			target_pitch = -0.26
			_travel_tp_state("midair")
		MotionSystem.State.UNDERWATER_SWIM:
			# Smooth horizontal breaststroke diving tilt!
			target_pitch = -1.18 + cam.smooth_pitch * 0.45
			target_y_off = -0.35
			_travel_tp_state("midair" if motion.normalized_swim_effort > 0.18 else "idle")
		MotionSystem.State.SURFACE_FLOAT:
			target_pitch = -0.18
			target_y_off = -0.85
			_travel_tp_state("idle")

	var bk := 1.0 - exp(-6.2 * delta)
	var cur := tp_body_pivot.rotation
	cur.y = lerp_angle(cur.y, cam.smooth_yaw, bk)
	cur.x = lerpf(cur.x, target_pitch, bk)
	cur.z = lerpf(cur.z, target_roll, bk)
	tp_body_pivot.rotation = cur
	tp_body_pivot.position.y = lerpf(tp_body_pivot.position.y, target_y_off, bk)

func _update_fp_hands(delta: float, motion: MotionSystem, look_sway: Vector2) -> void:
	if left_hand_mount == null or right_hand_mount == null:
		return

	var breath := sin(_time * 1.75) * 0.0065
	var buffet_amp := 0.0
	if motion.state == MotionSystem.State.FREEFALL:
		buffet_amp = 0.0025 + 0.013 * _smooth_air * _smooth_air
	elif motion.state == MotionSystem.State.PARAGLIDER:
		buffet_amp = 0.0018 + 0.003 * _smooth_air

	var buffet_l := Vector3(sin(_time * 19.5) * buffet_amp * 0.65, cos(_time * 24.0) * buffet_amp, 0.0)
	var buffet_r := Vector3(cos(_time * 21.0) * buffet_amp * 0.65, sin(_time * 26.5) * buffet_amp, 0.0)

	var l_pos := Vector3(-0.27, -0.25, -0.39)
	var r_pos := Vector3(0.27, -0.25, -0.39)
	var l_rot := Vector3(0.22, 0.26, -0.16)
	var r_rot := Vector3(0.22, -0.26, 0.16)

	var l_curl := 0.30
	var r_curl := 0.30
	var spread := 0.08
	var thumb_curl := 0.20
	var finger_flutter := 0.0

	match motion.state:
		MotionSystem.State.CLIFF_WALK:
			var stride := sin(motion.walk_phase) * 0.022 * motion.walk_speed_norm
			var lift_bob := absf(cos(motion.walk_phase)) * 0.012 * motion.walk_speed_norm
			if motion.near_cliff_edge:
				# Approaching open cliff timber edge — hands poised forward feeling the sea breeze!
				l_pos = Vector3(-0.24, -0.20 + breath - lift_bob, -0.44 + stride * 0.5)
				r_pos = Vector3(0.24, -0.20 + breath - lift_bob, -0.44 - stride * 0.5)
				l_rot = Vector3(0.14, 0.20, -0.09)
				r_rot = Vector3(0.14, -0.20, 0.09)
				l_curl = 0.42
				r_curl = 0.42
				thumb_curl = 0.28
			else:
				# Natural walking arm swing on stone fortress ramparts
				l_pos = Vector3(-0.28, -0.26 + breath + lift_bob, -0.37 + stride)
				r_pos = Vector3(0.28, -0.26 + breath + lift_bob, -0.37 - stride)
				l_rot = Vector3(0.24 + stride * 1.4, 0.28, -0.18)
				r_rot = Vector3(0.24 - stride * 1.4, -0.28, 0.18)
				l_curl = 0.34
				r_curl = 0.34
				thumb_curl = 0.22

		MotionSystem.State.EDGE_LEAP:
			l_pos = Vector3(-0.30, -0.19 + breath, -0.47)
			r_pos = Vector3(0.30, -0.19 + breath, -0.47)
			l_rot = Vector3(0.14, 0.28, -0.18)
			r_rot = Vector3(0.14, -0.28, 0.18)
			l_curl = 0.12
			r_curl = 0.12
			spread = 0.18
			thumb_curl = 0.08

		MotionSystem.State.FREEFALL:
			var sx := _smooth_steer.x
			var sy := _smooth_steer.y
			finger_flutter = 0.065 * _smooth_air
			if motion.is_diving_fast:
				# Streamlined high-speed aero-dive tuck — hands sleekly angled forward slicing wind!
				l_pos = Vector3(-0.23 - sx * 0.02, -0.23 - sy * 0.02, -0.48)
				r_pos = Vector3(0.23 - sx * 0.02, -0.23 - sy * 0.02, -0.48)
				l_rot = Vector3(0.08, 0.16, -0.08 - sx * 0.15)
				r_rot = Vector3(0.08, -0.16, 0.08 - sx * 0.15)
				l_curl = 0.05
				r_curl = 0.05
				spread = 0.04
				thumb_curl = 0.04
			else:
				# Classic skydiving spread palms catching the rushing sea air
				l_pos = Vector3(-0.31 - sx * 0.035, -0.21 + sx * 0.035 - sy * 0.02, -0.46)
				r_pos = Vector3(0.31 - sx * 0.035, -0.21 - sx * 0.035 - sy * 0.02, -0.46)
				l_rot = Vector3(0.16 - sy * 0.08, 0.30, -0.22 - sx * 0.20)
				r_rot = Vector3(0.16 - sy * 0.08, -0.30, 0.22 - sx * 0.20)
				l_curl = 0.12
				r_curl = 0.12
				spread = 0.20
				thumb_curl = 0.08

		MotionSystem.State.PARAGLIDER:
			var sx := _smooth_steer.x
			# Asymmetric brake-handle pull: turning left pulls left toggle cleanly down while right rises!
			var pull_l := clampf(-sx * 0.095, -0.025, 0.10) + (0.06 if motion.is_braking else 0.0)
			var pull_r := clampf(sx * 0.095, -0.025, 0.10) + (0.06 if motion.is_braking else 0.0)
			l_pos = Vector3(-0.33, -0.05 - pull_l + breath, -0.42)
			r_pos = Vector3(0.33, -0.05 - pull_r + breath, -0.42)
			l_rot = Vector3(0.44 + pull_l * 1.4, 0.18, 0.14)
			r_rot = Vector3(0.44 + pull_r * 1.4, -0.18, -0.14)
			l_curl = 0.94 # Firmly gripping brake handle loop
			r_curl = 0.94
			spread = 0.02
			thumb_curl = 0.78

		MotionSystem.State.WATER_ENTRY_CUSHION:
			# Graceful streamlined entry brace — hands converging gently forward for clean splashless plunge
			l_pos = Vector3(-0.20, -0.18 + breath, -0.49)
			r_pos = Vector3(0.20, -0.18 + breath, -0.49)
			l_rot = Vector3(0.06, 0.36, -0.12)
			r_rot = Vector3(0.06, -0.36, 0.12)
			l_curl = 0.08
			r_curl = 0.08
			spread = 0.04
			thumb_curl = 0.06

		MotionSystem.State.UNDERWATER_SWIM:
			# Authentic rhythmic breaststroke arm sweep when swimming, serene buoyant float when idle!
			var eff := motion.normalized_swim_effort
			var ph := motion.swim_stroke_phase
			var reach_z := -0.48 - cos(ph) * 0.09 * eff
			var sweep_x := 0.25 + (0.5 + 0.5 * sin(ph)) * 0.14 * eff
			var dip_y := -0.22 - sin(ph * 2.0) * 0.035 * eff + sin(_time * 1.5) * 0.016
			var palm_out := (0.28 + sin(ph) * 0.34 * eff)
			l_pos = Vector3(-sweep_x, dip_y, reach_z)
			r_pos = Vector3(sweep_x, dip_y, reach_z)
			l_rot = Vector3(0.14 + cos(ph) * 0.16 * eff, palm_out, -0.16 - sin(ph) * 0.22 * eff)
			r_rot = Vector3(0.14 + cos(ph) * 0.16 * eff, -palm_out, 0.16 + sin(ph) * 0.22 * eff)
			# Cupped relaxed palms pushing water cleanly
			l_curl = 0.18 + (0.5 - 0.5 * cos(ph)) * 0.16 * eff
			r_curl = l_curl
			spread = 0.05
			thumb_curl = 0.14

		MotionSystem.State.SURFACE_FLOAT:
			var tread := sin(_time * 2.2) * 0.025
			l_pos = Vector3(-0.29, -0.22 + tread, -0.42)
			r_pos = Vector3(0.29, -0.22 - tread, -0.42)
			l_rot = Vector3(0.22, 0.26, -0.14 + tread * 2.0)
			r_rot = Vector3(0.22, -0.26, 0.14 + tread * 2.0)
			l_curl = 0.24
			r_curl = 0.24
			spread = 0.10
			thumb_curl = 0.16

	var lag := Vector3(clampf(-look_sway.x * 0.016, -0.032, 0.032), clampf(look_sway.y * 0.014, -0.028, 0.028), 0.0)
	var k := 1.0 - exp(-10.5 * delta)
	left_hand_mount.position = left_hand_mount.position.lerp(l_pos + lag + buffet_l, k)
	right_hand_mount.position = right_hand_mount.position.lerp(r_pos + lag + buffet_r, k)
	left_hand_mount.rotation = left_hand_mount.rotation.lerp(l_rot, k)
	right_hand_mount.rotation = right_hand_mount.rotation.lerp(r_rot, k)

	_apply_finger_bones(left_skel, _left_rest, _left_cur, l_curl, spread, thumb_curl, finger_flutter, delta, true)
	_apply_finger_bones(right_skel, _right_rest, _right_cur, r_curl, spread, thumb_curl, finger_flutter, delta, false)

func _apply_finger_bones(skel: Skeleton3D, rest_map: Dictionary, cur_map: Dictionary, curl: float, spread: float, thumb_curl: float, flutter: float, delta: float, is_left: bool) -> void:
	if skel == null:
		return
	var blend_k := 1.0 - exp(-12.0 * delta)
	var side_sign := 1.0 if is_left else -1.0
	var phase_off := 0.0 if is_left else 1.7

	for i in range(skel.get_bone_count()):
		var bname := skel.get_bone_name(i).to_lower()
		var rest_q: Quaternion = rest_map.get(i, Quaternion.IDENTITY)
		var d_euler := Vector3.ZERO
		# Subtle per-finger phase offset makes hands look genuinely alive!
		var f_wave := sin(_time * 16.0 + float(i) * 0.7 + phase_off) * flutter

		if "thumb" in bname:
			d_euler = Vector3(thumb_curl * 0.72, 0.0, side_sign * thumb_curl * 0.26)
		elif "index" in bname:
			d_euler = Vector3(curl * 0.85 + f_wave, 0.0, side_sign * spread * 0.48)
		elif "middle" in bname:
			d_euler = Vector3(curl * 0.95 + f_wave * 0.85, 0.0, 0.0)
		elif "ring" in bname:
			d_euler = Vector3(curl * 1.05 + f_wave * 1.1, 0.0, -side_sign * spread * 0.36)
		elif "little" in bname or "pinky" in bname:
			d_euler = Vector3(curl * 1.15 + f_wave * 1.25, 0.0, -side_sign * spread * 0.68)
		elif "wrist" in bname:
			d_euler = Vector3(sin(_time * 1.5 + phase_off) * 0.025, 0.0, 0.0)

		var target_q := rest_q * Quaternion.from_euler(d_euler)
		var prev_q: Quaternion = cur_map.get(i, rest_q)
		var next_q := prev_q.slerp(target_q, blend_k)
		cur_map[i] = next_q
		skel.set_bone_pose_rotation(i, next_q)

func get_wingtip_positions(motion: MotionSystem, cam: CameraSystem) -> Array[Vector3]:
	if motion.paraglider_open and glider_pivot and glider_pivot.visible:
		return [wingtip_l_marker.global_position, wingtip_r_marker.global_position]
	var right_v := Vector3(cos(cam.smooth_yaw), 0.0, -sin(cam.smooth_yaw))
	return [
		global_position + Vector3(0.0, 1.35, 0.0) - right_v * 0.85,
		global_position + Vector3(0.0, 1.35, 0.0) + right_v * 0.85
	]
