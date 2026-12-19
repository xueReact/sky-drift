class_name Character2DRig
extends Node2D
## SKY DRIFT V4.0 — Exquisite Hand-Painted 2D Explorer Character Rig
## Features:
## - 4 hand-painted Studio Ghibli watercolor poses (Idle, Freefall, Silk Paraglider, Underwater Swim)
## - Smooth spring squash-and-stretch pose transitions + subtle cloth-flutter wind shader
## - Live 16-node Verlet-physics Flowing Coral-Red Scarf (Alto's Odyssey / Journey silk trail!)
## - Translucent aerodynamic wind-silk wingtip ribbons during dives & paragliding

const ART_DIR := "res://assets/art_2d/"
const CLOTH_SHADER := "res://assets/art_2d/shaders/cloth_flutter_2d.gdshader"

var sprite_holder: Node2D
var active_sprite: Sprite2D
var _textures: Dictionary = {}
var _cloth_mat: ShaderMaterial

# Live Verlet-physics flowing coral-red scarf ribbon!
var scarf_line: Line2D
var _scarf_pts: Array[Vector2] = []
const SCARF_NODES := 16
const SCARF_SEG_LEN := 9.5

# Delicate translucent wind-silk trails streaming from wingtips / hands!
var trail_a: Line2D
var trail_b: Line2D
var _trail_a_pts: Array[Vector2] = []
var _trail_b_pts: Array[Vector2] = []
const MAX_TRAIL_PTS := 26

var _current_pose: String = ""
var _spring_scale: Vector2 = Vector2.ONE
var _time: float = 0.0

func _ready() -> void:
	_load_textures()
	_build_visuals()

func _load_textures() -> void:
	var keys: Array[String] = ["idle", "freefall", "paraglider", "swim"]
	for k in keys:
		var p: String = ART_DIR + "char_" + k + ".png"
		var tex: Texture2D = null
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img:
				tex = ImageTexture.create_from_image(img)
		elif ResourceLoader.exists(p):
			tex = load(p)
		_textures[k] = tex

func _build_visuals() -> void:
	# 1. Wind-silk trails rendered softly BEHIND the traveler
	trail_a = _make_trail_line(Color(1.0, 0.99, 0.96, 0.42), 5.5)
	trail_b = _make_trail_line(Color(1.0, 0.99, 0.96, 0.36), 4.5)
	trail_a.top_level = true
	trail_b.top_level = true
	add_child(trail_a)
	add_child(trail_b)

	# 2. Live Verlet-physics Flowing Coral-Red Scarf trailing behind neck!
	scarf_line = Line2D.new()
	scarf_line.name = "FlowingSilkScarf"
	scarf_line.top_level = true
	scarf_line.width = 11.5
	scarf_line.joint_mode = Line2D.LINE_JOINT_ROUND
	scarf_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	scarf_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 0.95))
	wc.add_point(Vector2(0.55, 0.80))
	wc.add_point(Vector2(1.0, 0.22))
	scarf_line.width_curve = wc
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.88, 0.30, 0.25, 0.96), Color(0.95, 0.42, 0.33, 0.90), Color(0.96, 0.56, 0.44, 0.72)])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	scarf_line.gradient = grad
	add_child(scarf_line)

	# 3. Hand-painted Studio Ghibli Explorer Sprite
	sprite_holder = Node2D.new()
	sprite_holder.name = "SpriteHolder"
	add_child(sprite_holder)

	active_sprite = Sprite2D.new()
	active_sprite.name = "ExplorerSprite"
	active_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(CLOTH_SHADER):
		_cloth_mat = ShaderMaterial.new()
		_cloth_mat.shader = load(CLOTH_SHADER)
		_cloth_mat.set_shader_parameter("flutter_speed", 4.5)
		_cloth_mat.set_shader_parameter("flutter_amp", 0.004)
		active_sprite.material = _cloth_mat
	sprite_holder.add_child(active_sprite)

	_set_pose("idle")
	reset_scarf(global_position)

func _make_trail_line(col: Color, width: float) -> Line2D:
	var l := Line2D.new()
	l.width = width
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 0.0))
	wc.add_point(Vector2(0.7, 0.65))
	wc.add_point(Vector2(1.0, 1.0))
	l.width_curve = wc
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, col.a)])
	l.gradient = g
	return l

func reset_scarf(world_origin: Vector2) -> void:
	_scarf_pts.clear()
	for i in range(SCARF_NODES):
		_scarf_pts.append(world_origin + Vector2(-i * SCARF_SEG_LEN, -62.0))
	_trail_a_pts.clear()
	_trail_b_pts.clear()
	if trail_a:
		trail_a.clear_points()
	if trail_b:
		trail_b.clear_points()

func _set_pose(pose: String) -> void:
	if pose == _current_pose:
		return
	_current_pose = pose
	var tex: Texture2D = _textures.get(pose, null)
	if tex != null:
		active_sprite.texture = tex

	# Pixel-exact artistic scale & anchor pivot so feet sit flush on wooden deck and canopy floats overhead!
	match pose:
		"idle":
			active_sprite.scale = Vector2(0.32, 0.32)
			active_sprite.offset = Vector2(0.0, -tex.get_height() * 0.48 if tex else -200.0)
		"freefall":
			active_sprite.scale = Vector2(0.36, 0.36)
			active_sprite.offset = Vector2(0.0, 0.0)
		"paraglider":
			active_sprite.scale = Vector2(0.46, 0.46)
			active_sprite.offset = Vector2(0.0, -tex.get_height() * 0.24 if tex else -110.0)
		"swim":
			active_sprite.scale = Vector2(0.35, 0.35)
			active_sprite.offset = Vector2(0.0, 0.0)

	# Tactile squash-and-stretch spring pop on pose transition!
	_spring_scale = Vector2(1.16, 0.86) if pose == "paraglider" else Vector2(1.10, 0.92)

func update_rig(delta: float, motion: Motion2D) -> void:
	_time += delta
	global_position = motion.pos

	# Select continuous pose matching motion state
	var desired_pose := "idle"
	match motion.state:
		Motion2D.State.CLIFF_WALK:
			desired_pose = "idle"
		Motion2D.State.EDGE_LEAP, Motion2D.State.FREEFALL, Motion2D.State.WATER_ENTRY_CUSHION:
			desired_pose = "freefall"
		Motion2D.State.PARAGLIDER:
			desired_pose = "paraglider"
		Motion2D.State.UNDERWATER_SWIM, Motion2D.State.SURFACE_FLOAT:
			desired_pose = "swim"
	_set_pose(desired_pose)

	# Spring back to (1,1) smoothly + subtle walking bob / breathing / swim kick
	_spring_scale = _spring_scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
	var breath := 1.0 + sin(_time * 2.2) * 0.015
	var walk_bob_y := 0.0
	var walk_tilt := 0.0
	if motion.state == Motion2D.State.CLIFF_WALK and motion.walk_speed_norm > 0.08:
		walk_bob_y = -absf(sin(motion.walk_phase)) * 5.5 * motion.walk_speed_norm
		walk_tilt = sin(motion.walk_phase) * 0.045 * motion.walk_speed_norm
	elif motion.state == Motion2D.State.UNDERWATER_SWIM:
		walk_bob_y = sin(motion.swim_phase) * 4.5
		walk_tilt = cos(motion.swim_phase) * 0.055

	sprite_holder.position = Vector2(0.0, walk_bob_y)
	sprite_holder.scale = Vector2(_spring_scale.x * motion.facing, _spring_scale.y * breath)
	sprite_holder.rotation = lerpf(sprite_holder.rotation, motion.bank_tilt + walk_tilt, 1.0 - exp(-9.0 * delta))

	# Dynamic painterly cloth flutter intensity coupled to real airspeed!
	if _cloth_mat:
		var spd_f := 3.5 + motion.normalized_air_intensity * 10.5
		var amp_f := 0.0025 + motion.normalized_air_intensity * 0.0085
		if motion.is_underwater:
			spd_f = 2.8
			amp_f = 0.0065
		_cloth_mat.set_shader_parameter("flutter_speed", spd_f)
		_cloth_mat.set_shader_parameter("flutter_amp", amp_f)

	_update_scarf(delta, motion)
	_update_wind_trails(motion)

func _update_scarf(delta: float, motion: Motion2D) -> void:
	# Neck attachment anchor tailored per pose!
	var neck_off := Vector2(4.0 * motion.facing, -94.0)
	match _current_pose:
		"freefall":
			neck_off = Vector2(18.0 * motion.facing, -6.0)
		"paraglider":
			neck_off = Vector2(-6.0 * motion.facing, -20.0)
		"swim":
			neck_off = Vector2(18.0 * motion.facing, -6.0)

	var anchor := global_position + neck_off.rotated(sprite_holder.rotation * 0.5)
	if _scarf_pts.is_empty():
		reset_scarf(global_position)
	_scarf_pts[0] = anchor

	# Ambient coastal wind blows gently from left-to-right on cliff, or opposite velocity in flight!
	var wind_dir := Vector2(-135.0 * motion.facing, -16.0)
	if motion.state != Motion2D.State.CLIFF_WALK:
		wind_dir = -motion.velocity * 0.55 + Vector2(-45.0 * motion.facing, -20.0)
	if motion.is_underwater:
		wind_dir = -motion.velocity * 0.35 + Vector2(-28.0 * motion.facing, -18.0)

	for i in range(1, SCARF_NODES):
		var fi := float(i)
		var wave_amp := (24.0 + fi * 6.5)
		var wave_x := cos(_time * (5.2 + motion.normalized_air_intensity * 6.5) - fi * 0.55) * wave_amp * 0.45
		var wave_y := sin(_time * (6.0 + motion.normalized_air_intensity * 7.5) - fi * 0.72) * wave_amp
		var drift := (wind_dir + Vector2(wave_x, wave_y)) * delta
		_scarf_pts[i] += drift * 0.36
		var dir := _scarf_pts[i] - _scarf_pts[i - 1]
		if dir.length() > 0.001:
			_scarf_pts[i] = _scarf_pts[i - 1] + dir.normalized() * SCARF_SEG_LEN

	scarf_line.clear_points()
	for p in _scarf_pts:
		scarf_line.add_point(p)

func _update_wind_trails(motion: Motion2D) -> void:
	var show := motion.state in [Motion2D.State.FREEFALL, Motion2D.State.PARAGLIDER] and (motion.paraglider_open or motion.normalized_air_intensity > 0.35)
	if not show or bool(SettingsManager.get_setting("reduce_particles", false)):
		if not _trail_a_pts.is_empty():
			_trail_a_pts.clear()
			_trail_b_pts.clear()
			trail_a.clear_points()
			trail_b.clear_points()
		return

	var off_a := Vector2(-58.0 * motion.facing, -138.0) if motion.paraglider_open else Vector2(-38.0 * motion.facing, -14.0)
	var off_b := Vector2(62.0 * motion.facing, -124.0) if motion.paraglider_open else Vector2(44.0 * motion.facing, 12.0)
	var pt_a := global_position + off_a.rotated(sprite_holder.rotation)
	var pt_b := global_position + off_b.rotated(sprite_holder.rotation)

	_push_trail(_trail_a_pts, pt_a)
	_push_trail(_trail_b_pts, pt_b)

	trail_a.clear_points()
	for p in _trail_a_pts:
		trail_a.add_point(p)
	trail_b.clear_points()
	for p in _trail_b_pts:
		trail_b.add_point(p)

func _push_trail(arr: Array[Vector2], pt: Vector2) -> void:
	if arr.is_empty() or arr[arr.size() - 1].distance_to(pt) > 7.5:
		arr.append(pt)
		if arr.size() > MAX_TRAIL_PTS:
			arr.remove_at(0)
