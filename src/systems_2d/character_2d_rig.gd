class_name Character2DRig
extends Node2D
## SKY DRIFT V5.0 — True 26-Frame Hand-Drawn Studio Ghibli / Spiritfarer 2D Character Animator
## Drives genuine frame-by-frame AnimatedSprite2D cycles:
## - idle (1f poised stance + organic breathing & cloth breeze)
## - walk (8f fluid stride cycle coupled to real walk speed + footstep motes)
## - freefall (6f lively skydiving & aero-dive loop coupled to airspeed)
## - paraglider (6f billowing silk canopy & leg-swing soaring loop)
## - swim (6f full breaststroke arm-sweep & frog-kick underwater loop coupled to swim effort)
## Paired with delicate luminous wind-silk trails & world-matched atmospheric color integration!

const ART_DIR := "res://assets/art_2d/"
const ANIM_DIR := "res://assets/art_2d/anim/"
const CLOTH_SHADER := "res://assets/art_2d/shaders/cloth_flutter_2d.gdshader"

var sprite_holder: Node2D
var anim_sprite: AnimatedSprite2D
var _cloth_mat: ShaderMaterial

# Delicate luminous aerodynamic wind-silk wingtip / fingertip trails (GRIS / Alto's Odyssey style)
var trail_a: Line2D
var trail_b: Line2D
var _trail_a_pts: Array[Vector2] = []
var _trail_b_pts: Array[Vector2] = []
const MAX_TRAIL_PTS := 28

# Subtle tactile footstep dust/petal puffs on cliff/rooftop stride!
var footstep_particles: GPUParticles2D

var _current_anim: String = ""
var _spring_scale: Vector2 = Vector2.ONE
var _time: float = 0.0
var _last_walk_frame: int = -1
var _world_tint: Color = Color.WHITE

func _ready() -> void:
	_build_visuals()

func _load_tex(res_path: String) -> Texture2D:
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img:
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		return load(res_path)
	return null

func _build_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	# 1. Idle poised stance
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 4.0)
	sf.set_animation_loop("idle", true)
	var idle_t := _load_tex(ART_DIR + "char_idle.png")
	if idle_t:
		sf.add_frame("idle", idle_t)

	# 2. True 8-frame Walk/Jog Cycle
	_add_frame_sequence(sf, "walk", ANIM_DIR + "walk/", 8, 10.5)

	# 3. True 6-frame Skydiving / Freefall Cycle
	_add_frame_sequence(sf, "freefall", ANIM_DIR + "freefall/", 6, 9.5)

	# 4. True 6-frame Silk Paraglider Soaring Cycle
	_add_frame_sequence(sf, "paraglider", ANIM_DIR + "paraglider/", 6, 7.5)

	# 5. True 6-frame Breaststroke Underwater Swimming Cycle
	_add_frame_sequence(sf, "swim", ANIM_DIR + "swim/", 6, 8.0)

	return sf

func _add_frame_sequence(sf: SpriteFrames, anim_name: String, dir_path: String, count: int, fps: float) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, true)
	for i in range(count):
		var fp: String = dir_path + ("frame_%02d.png" % i)
		var t := _load_tex(fp)
		if t:
			sf.add_frame(anim_name, t)

func _build_visuals() -> void:
	# 1. Luminous translucent wind-silk trails
	trail_a = _make_trail_line(Color(1.0, 0.98, 0.94, 0.44), 4.6)
	trail_b = _make_trail_line(Color(1.0, 0.98, 0.94, 0.36), 3.8)
	trail_a.top_level = true
	trail_b.top_level = true
	add_child(trail_a)
	add_child(trail_b)

	# 2. Delicate footstep puffs when walking along cliff planks / rainy rooftops
	footstep_particles = GPUParticles2D.new()
	footstep_particles.name = "FootstepPuffs"
	footstep_particles.amount = 18
	footstep_particles.lifetime = 0.55
	footstep_particles.one_shot = true
	footstep_particles.explosiveness = 0.85
	footstep_particles.emitting = false
	footstep_particles.texture = _make_soft_dot_tex(16)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(-0.6, -1.0, 0.0)
	pm.spread = 45.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 68.0
	pm.gravity = Vector3(0.0, 90.0, 0.0)
	pm.scale_min = 0.25
	pm.scale_max = 0.55
	pm.color = Color(1.0, 0.96, 0.88, 0.65)
	footstep_particles.process_material = pm
	add_child(footstep_particles)

	# 3. Animated 26-frame Explorer Sprite Holder
	sprite_holder = Node2D.new()
	sprite_holder.name = "SpriteHolder"
	add_child(sprite_holder)

	anim_sprite = AnimatedSprite2D.new()
	anim_sprite.name = "ExplorerAnimatedSprite"
	anim_sprite.sprite_frames = _build_sprite_frames()
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(CLOTH_SHADER):
		_cloth_mat = ShaderMaterial.new()
		_cloth_mat.shader = load(CLOTH_SHADER)
		_cloth_mat.set_shader_parameter("flutter_speed", 3.5)
		_cloth_mat.set_shader_parameter("flutter_amp", 0.0022)
		anim_sprite.material = _cloth_mat
	sprite_holder.add_child(anim_sprite)

	_set_anim("idle")

func _make_soft_dot_tex(sz: int = 16) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)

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

func set_world_atmosphere(character_tint: Color, trail_color: Color) -> void:
	_world_tint = character_tint
	if anim_sprite:
		anim_sprite.modulate = _world_tint
	for line in [trail_a, trail_b]:
		if line and line.gradient:
			line.gradient.colors = PackedColorArray([
				Color(trail_color.r, trail_color.g, trail_color.b, 0.0),
				Color(trail_color.r, trail_color.g, trail_color.b, 0.46)
			])

func reset_scarf(_world_origin: Vector2) -> void:
	_trail_a_pts.clear()
	_trail_b_pts.clear()
	if trail_a:
		trail_a.clear_points()
	if trail_b:
		trail_b.clear_points()

func _set_anim(anim_name: String) -> void:
	if anim_name == _current_anim:
		return
	_current_anim = anim_name
	anim_sprite.play(anim_name)

	# Calibrated scale & anchor offsets so feet stand flush on decks & canopy floats harmoniously overhead!
	match anim_name:
		"idle":
			anim_sprite.scale = Vector2(0.32, 0.32)
			anim_sprite.offset = Vector2(0.0, -200.0)
		"walk":
			anim_sprite.scale = Vector2(0.39, 0.39)
			anim_sprite.offset = Vector2(0.0, -165.0)
		"freefall":
			anim_sprite.scale = Vector2(0.37, 0.37)
			anim_sprite.offset = Vector2(0.0, 0.0)
		"paraglider":
			anim_sprite.scale = Vector2(0.62, 0.62)
			anim_sprite.offset = Vector2(0.0, -82.0)
		"swim":
			anim_sprite.scale = Vector2(0.36, 0.36)
			anim_sprite.offset = Vector2(0.0, 0.0)

	# Expressive squash-and-stretch spring accent on state change!
	_spring_scale = Vector2(1.16, 0.86) if anim_name == "paraglider" else Vector2(1.09, 0.93)

func update_rig(delta: float, motion: Motion2D) -> void:
	_time += delta
	global_position = motion.pos

	var desired := "idle"
	match motion.state:
		Motion2D.State.CLIFF_WALK:
			desired = "walk" if motion.walk_speed_norm > 0.12 else "idle"
		Motion2D.State.EDGE_LEAP, Motion2D.State.FREEFALL, Motion2D.State.WATER_ENTRY_CUSHION:
			desired = "freefall"
		Motion2D.State.PARAGLIDER:
			desired = "paraglider"
		Motion2D.State.UNDERWATER_SWIM, Motion2D.State.SURFACE_FLOAT:
			desired = "swim"
		Motion2D.State.CLOUD_SURF:
			desired = "paraglider" if motion.paraglider_open else "freefall"
	_set_anim(desired)

	# Dynamic velocity-coupled frame rate so animation cadence matches real movement!
	match desired:
		"walk":
			anim_sprite.speed_scale = 0.65 + motion.walk_speed_norm * 0.95
			# Emit subtle footstep dust/petal puff on contact frames 0 and 4!
			var fr := anim_sprite.frame
			if fr != _last_walk_frame:
				_last_walk_frame = fr
				if fr in [0, 4] and footstep_particles:
					footstep_particles.position = Vector2(-6.0 * motion.facing, -4.0)
					footstep_particles.restart()
					footstep_particles.emitting = true
		"freefall":
			anim_sprite.speed_scale = (1.38 if motion.is_diving_fast else 0.85) + motion.normalized_air_intensity * 0.55
		"paraglider":
			anim_sprite.speed_scale = 0.80 + motion.normalized_air_intensity * 0.55
		"swim":
			var effort := clampf(motion.velocity.length() / 240.0, 0.0, 1.4)
			anim_sprite.speed_scale = 0.45 + effort * 1.15
		_:
			anim_sprite.speed_scale = 1.0

	_spring_scale = _spring_scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
	var breath := 1.0 + sin(_time * 2.1) * 0.014 if desired == "idle" else 1.0
	var swim_bob := sin(motion.swim_phase) * 4.5 if motion.state == Motion2D.State.UNDERWATER_SWIM else 0.0

	sprite_holder.position = Vector2(0.0, swim_bob)
	sprite_holder.scale = Vector2(_spring_scale.x * motion.facing, _spring_scale.y * breath)
	sprite_holder.rotation = lerpf(sprite_holder.rotation, motion.bank_tilt, 1.0 - exp(-9.0 * delta))

	# Gentle secondary cloth micro-flutter on top of real frame-by-frame animation!
	if _cloth_mat:
		var spd_f := 3.2 + motion.normalized_air_intensity * 6.0
		var amp_f := 0.0014 + motion.normalized_air_intensity * 0.0038
		if motion.is_underwater:
			spd_f = 2.4
			amp_f = 0.0032
		_cloth_mat.set_shader_parameter("flutter_speed", spd_f)
		_cloth_mat.set_shader_parameter("flutter_amp", amp_f)

	_update_wind_trails(motion)

func _update_wind_trails(motion: Motion2D) -> void:
	var show := motion.state in [Motion2D.State.FREEFALL, Motion2D.State.PARAGLIDER, Motion2D.State.CLOUD_SURF] and (motion.paraglider_open or motion.normalized_air_intensity > 0.30)
	if not show or bool(SettingsManager.get_setting("reduce_particles", false)):
		if not _trail_a_pts.is_empty():
			_trail_a_pts.clear()
			_trail_b_pts.clear()
			trail_a.clear_points()
			trail_b.clear_points()
		return

	var off_a := Vector2(-62.0 * motion.facing, -142.0) if motion.paraglider_open else Vector2(-40.0 * motion.facing, -14.0)
	var off_b := Vector2(66.0 * motion.facing, -126.0) if motion.paraglider_open else Vector2(46.0 * motion.facing, 12.0)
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
