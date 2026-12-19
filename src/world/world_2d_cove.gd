class_name World2DCove
extends Node2D
## SKY DRIFT V4.0 — Hand-Painted 2D Studio Ghibli × GRIS × Alto's Odyssey Flagship World
## Living 7-layer watercolor parallax diorama spanning:
##   Cumulus Cloud Cathedral -> Cliff Stone-Arch Launch Balcony -> Sunlit Glass Cove & Sailing Ships
##   -> Shimmering Painterly Ocean Surface -> Sunken Stone-Arch Underwater Coral & Jellyfish Sanctuary!
## Zero floating rings, strictly non-violent, silky native-refresh-rate motion & full CC0 layered audio.

signal hud_message(title: String, subtitle: String, duration: float)
signal state_updated(state: int, label: String, progress: float, speed_mult: float, paraglider_open: bool, intensity: float)

const ART_DIR := "res://assets/art_2d/"
const AUDIO_DIR := "res://assets/imported/audio/"
const SKY_SHADER := "res://assets/art_2d/shaders/sky_atmosphere_2d.gdshader"
const WATER_SHADER := "res://assets/art_2d/shaders/water_2d_surface.gdshader"
const UW_SHADER := "res://assets/art_2d/shaders/underwater_2d_caustics.gdshader"
const CLOTH_SHADER := "res://assets/art_2d/shaders/cloth_flutter_2d.gdshader"
const VBLEND_SHADER := "res://assets/art_2d/shaders/vertical_blend_2d.gdshader"

var world_config: Dictionary = {}
var current_weather: String = "clear"
var is_title_mode: bool = false

# Core Independent 2D Subsystems
var motion: Motion2D
var char_rig: Character2DRig
var cam: Camera2DDirector

# Visual Layer References
var _sky_layer: CanvasLayer
var _sky_rect: TextureRect
var _sky_mat: ShaderMaterial
var _mood_modulate: CanvasModulate
var _cove_parallax: Parallax2D
var _cloud_parallax: Parallax2D
var _water_surface_rect: ColorRect
var _water_mat: ShaderMaterial
var _uw_mat: ShaderMaterial
var _lantern_glow: Sprite2D

# Living Animated Entities
var _drifting_clouds: Array[Dictionary] = []
var _seagulls: Array[Dictionary] = []
var _galleons: Array[Dictionary] = []
var _jellyfish: Array[Dictionary] = []
var _fish_school: Array[Dictionary] = []

# Painterly VFX
var _wind_particles: GPUParticles2D
var _splash_particles: GPUParticles2D
var _bubble_particles: GPUParticles2D
var _petal_particles: GPUParticles2D

# Layered CC0 Audio
var _seagull_audio: AudioStreamPlayer
var _underwater_audio: AudioStreamPlayer
var _canopy_audio: AudioStreamPlayer
var _plunge_audio: AudioStreamPlayer

var _time: float = 0.0
var _splash_strength: float = 0.0
var _shutter_cooldown: float = 0.0
var _uw_audio_blend: float = 0.0
var _built: bool = false

var cliff_origin: Vector2 = Vector2(540.0, -2150.0)

func _load_art(filename: String) -> Texture2D:
	var p := ART_DIR + filename
	var abs_p := ProjectSettings.globalize_path(p)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img:
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(p):
		return load(p)
	return null

func _load_ogg(filename: String, loop_flag: bool) -> AudioStream:
	var full := AUDIO_DIR + filename
	if ResourceLoader.exists(full):
		var s = load(full)
		if s is AudioStreamOggVorbis:
			s.loop = loop_flag
			return s
		if s is AudioStream:
			return s
	return null

func configure_session(cfg: Dictionary, weather: String, _route_scale: String = "cloud_pass") -> void:
	world_config = cfg
	current_weather = weather
	if not _built:
		_built = true
		_setup_subsystems()
		_build_hand_painted_world()
		_setup_2d_audio()
	apply_weather(current_weather, false)
	reset_to_observation_deck()
	if not is_title_mode:
		hud_message.emit(str(cfg.get("display_name", "琉璃海湾")), "", 2.4)

func set_title_mode(enabled: bool) -> void:
	is_title_mode = enabled
	if cam:
		cam.title_mode = enabled
		if enabled:
			cam.snap_to(cliff_origin + Vector2(310.0, -35.0), 1.02)

func _exit_tree() -> void:
	AudioDirector.stop_world_audio()
	for p in [_seagull_audio, _underwater_audio, _canopy_audio, _plunge_audio]:
		if is_instance_valid(p) and p.playing:
			p.stop()

func _setup_subsystems() -> void:
	motion = Motion2D.new()
	motion.name = "Motion2D"
	add_child(motion)
	motion.paraglider_toggled.connect(func(deployed: bool):
		_play_sfx("paraglider_flap.ogg" if deployed else "wind_soft_loop.ogg", 1.15 if deployed else 0.85, -3.5)
		hud_message.emit("滑翔伞展开" if deployed else "收伞 · 自由速降", "", 1.5)
	)
	motion.speed_scale_changed.connect(func(sm: float):
		hud_message.emit("速降倍率 %.1f×" % sm, "", 1.2)
	)
	motion.water_crossed.connect(_on_water_crossed)

	cam = Camera2DDirector.new()
	cam.name = "Camera2DDirector"
	add_child(cam)

	_mood_modulate = CanvasModulate.new()
	_mood_modulate.name = "TimeOfDayMood"
	add_child(_mood_modulate)

func _build_hand_painted_world() -> void:
	# -----------------------------------------------------------------------
	# LAYER 0: Full-Screen Hand-Painted Cumulus Sky Cathedral + Live Time-of-Day Shader
	# -----------------------------------------------------------------------
	_sky_layer = CanvasLayer.new()
	_sky_layer.name = "PaintedSkyBackdrop"
	_sky_layer.layer = -20
	add_child(_sky_layer)

	_sky_rect = TextureRect.new()
	_sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_sky_rect.texture = _load_art("bg_sky_clouds.png")
	if ResourceLoader.exists(SKY_SHADER):
		_sky_mat = ShaderMaterial.new()
		_sky_mat.shader = load(SKY_SHADER)
		_sky_rect.material = _sky_mat
	_sky_layer.add_child(_sky_rect)

	# -----------------------------------------------------------------------
	# LAYER 1: Seamless Full-Bleed Hand-Painted Glass Cove & Lighthouse Panorama
	# Spans cleanly from high sky down to the waterline (Y = 0) with ZERO bottom edge cut!
	# -----------------------------------------------------------------------
	_cove_parallax = Parallax2D.new()
	_cove_parallax.name = "GlassCovePanoramaParallax"
	_cove_parallax.scroll_scale = Vector2(0.14, 0.34)
	_cove_parallax.z_index = -15
	add_child(_cove_parallax)

	var vblend_mat: ShaderMaterial = null
	if ResourceLoader.exists(VBLEND_SHADER):
		vblend_mat = ShaderMaterial.new()
		vblend_mat.shader = load(VBLEND_SHADER)
		vblend_mat.set_shader_parameter("fade_top", 0.20)
		vblend_mat.set_shader_parameter("fade_bottom", 0.0)

	var cove_tex := _load_art("bg_cove_panorama.png")
	if cove_tex:
		# Large 2.9x scale covers the entire vertical viewport edge-to-edge even at panoramic 0.82x flight zoom!
		for i in [-1, 0, 1]:
			var sp := Sprite2D.new()
			sp.texture = cove_tex
			sp.scale = Vector2(2.90, 2.90)
			sp.flip_h = (i != 0)
			var w_px := cove_tex.get_width() * sp.scale.x
			sp.position = Vector2(1020.0 + float(i) * (w_px - 8.0), -460.0)
			if vblend_mat:
				sp.material = vblend_mat
			_cove_parallax.add_child(sp)

	# -----------------------------------------------------------------------
	# LAYER 2: Drifting Hand-Painted Watercolor Cloud Veils (Mid-Sky Depth Parallax!)
	# -----------------------------------------------------------------------
	_cloud_parallax = Parallax2D.new()
	_cloud_parallax.name = "WatercolorCloudsParallax"
	_cloud_parallax.scroll_scale = Vector2(0.55, 0.62)
	_cloud_parallax.z_index = -8
	add_child(_cloud_parallax)

	var cloud_tex := _load_art("fx_cloud_wisp.png")
	if cloud_tex:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4042026
		for i in range(18):
			var sp := Sprite2D.new()
			sp.texture = cloud_tex
			var scl := rng.randf_range(0.75, 2.1)
			sp.scale = Vector2(scl, scl * rng.randf_range(0.75, 1.05))
			var base_p := Vector2(rng.randf_range(-650.0, 2900.0), rng.randf_range(-2100.0, -340.0))
			sp.position = base_p
			sp.modulate = Color(1.0, 0.99, 0.97, rng.randf_range(0.42, 0.78))
			_cloud_parallax.add_child(sp)
			_drifting_clouds.append({"node": sp, "speed": rng.randf_range(12.0, 34.0)})

	# -----------------------------------------------------------------------
	# LAYER 3: Single Continuous Hand-Painted Underwater Sanctuary (Y = -8 down to Y = +1450)
	# Wide 2.15x single centerpiece canvas covers entire swim zone with ZERO center mirror seam!
	# -----------------------------------------------------------------------
	var uw_root := Node2D.new()
	uw_root.name = "UnderwaterSanctuaryLayer"
	uw_root.z_index = -6
	add_child(uw_root)

	var uw_tex := _load_art("bg_underwater_sanctuary.png")
	if ResourceLoader.exists(UW_SHADER):
		_uw_mat = ShaderMaterial.new()
		_uw_mat.shader = load(UW_SHADER)
	if uw_tex:
		for i in [-1, 0, 1]:
			var sp := Sprite2D.new()
			sp.texture = uw_tex
			sp.scale = Vector2(2.15, 2.05)
			sp.flip_h = (i != 0)
			var w_px := uw_tex.get_width() * sp.scale.x
			var h_px := uw_tex.get_height() * sp.scale.y
			sp.position = Vector2(1180.0 + float(i) * (w_px - 6.0), h_px * 0.49 - 6.0)
			if _uw_mat:
				sp.material = _uw_mat
			uw_root.add_child(sp)

	# -----------------------------------------------------------------------
	# LAYER 4: Anchored Hand-Painted Tall Sailing Ships + Soaring Seagulls
	# -----------------------------------------------------------------------
	var ship_tex := _load_art("prop_galleon.png")
	if ship_tex:
		for spec in [
			[Vector2(1420.0, -76.0), 0.78, false, 0.0],
			[Vector2(2180.0, -64.0), 0.58, true, 1.8],
			[Vector2(240.0, -68.0), 0.64, false, 3.1],
		]:
			var sp := Sprite2D.new()
			sp.texture = ship_tex
			sp.position = spec[0]
			sp.scale = Vector2(spec[1], spec[1])
			sp.flip_h = spec[2]
			sp.z_index = 11
			add_child(sp)
			_galleons.append({"node": sp, "base_y": spec[0].y, "phase": spec[3]})

	var gull_tex := _load_art("prop_seagull.png")
	if gull_tex:
		var rng_g := RandomNumberGenerator.new()
		rng_g.seed = 9091
		for i in range(7):
			var sp := Sprite2D.new()
			sp.texture = gull_tex
			var scl := rng_g.randf_range(0.18, 0.34)
			sp.scale = Vector2(scl, scl)
			var gp := Vector2(rng_g.randf_range(-200.0, 2400.0), rng_g.randf_range(-2200.0, -320.0))
			sp.position = gp
			sp.z_index = 2
			add_child(sp)
			_seagulls.append({
				"node": sp,
				"base_y": gp.y,
				"speed": rng_g.randf_range(55.0, 105.0),
				"phase": rng_g.randf_range(0.0, TAU),
				"base_scale": scl,
			})

	# -----------------------------------------------------------------------
	# LAYER 5: Underwater Living Ecosystem (Bioluminescent Jellyfish & Reef Fish Schools!)
	# -----------------------------------------------------------------------
	var cloth_sh := load(CLOTH_SHADER) if ResourceLoader.exists(CLOTH_SHADER) else null
	var jelly_tex := _load_art("prop_jellyfish.png")
	if jelly_tex:
		var rng_j := RandomNumberGenerator.new()
		rng_j.seed = 7771
		for i in range(9):
			var sp := Sprite2D.new()
			sp.texture = jelly_tex
			var scl := rng_j.randf_range(0.28, 0.52)
			sp.scale = Vector2(scl, scl)
			var jp := Vector2(rng_j.randf_range(120.0, 2350.0), rng_j.randf_range(180.0, 820.0))
			sp.position = jp
			sp.z_index = 1
			if cloth_sh:
				var jm := ShaderMaterial.new()
				jm.shader = cloth_sh
				jm.set_shader_parameter("flutter_speed", 2.4 + rng_j.randf() * 1.2)
				jm.set_shader_parameter("flutter_amp", 0.012)
				jm.set_shader_parameter("vertical_bias", -0.35)
				sp.material = jm
			add_child(sp)
			_jellyfish.append({"node": sp, "base_y": jp.y, "phase": rng_j.randf_range(0.0, TAU), "base_scale": scl})

	var fish_tex := _load_art("prop_fish.png")
	if fish_tex:
		var rng_f := RandomNumberGenerator.new()
		rng_f.seed = 8882
		for i in range(24):
			var sp := Sprite2D.new()
			sp.texture = fish_tex
			var scl := rng_f.randf_range(0.14, 0.28)
			var dir := 1.0 if (i % 2 == 0) else -1.0
			sp.scale = Vector2(scl * dir, scl)
			var fp := Vector2(rng_f.randf_range(-200.0, 2600.0), rng_f.randf_range(140.0, 880.0))
			sp.position = fp
			sp.z_index = 2
			add_child(sp)
			_fish_school.append({
				"node": sp,
				"base_y": fp.y,
				"dir": dir,
				"speed": rng_f.randf_range(42.0, 96.0),
				"phase": rng_f.randf_range(0.0, TAU),
				"base_scale": scl,
			})

	# -----------------------------------------------------------------------
	# LAYER 6: Foreground Hand-Painted Cliff Sanctuary & Wooden Diving Balcony (Y = -2150)
	# -----------------------------------------------------------------------
	var cliff_tex := _load_art("fg_cliff_platform.png")
	if cliff_tex:
		var cliff_sp := Sprite2D.new()
		cliff_sp.name = "CliffSanctuaryPlatform"
		cliff_sp.texture = cliff_tex
		cliff_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# Align top of cantilevered wooden diving plank precisely with cliff_origin.y!
		cliff_sp.scale = Vector2(0.95, 0.95)
		cliff_sp.position = cliff_origin + Vector2(-95.0, -34.0)
		cliff_sp.z_index = 4
		add_child(cliff_sp)

		# Warm flickering golden glow aura around the hanging brass lantern under the plank!
		_lantern_glow = Sprite2D.new()
		_lantern_glow.name = "BrassLanternGlow"
		var gtex := GradientTexture2D.new()
		gtex.width = 128
		gtex.height = 128
		gtex.fill = GradientTexture2D.FILL_RADIAL
		gtex.fill_from = Vector2(0.5, 0.5)
		gtex.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1.0, 0.84, 0.44, 0.72), Color(1.0, 0.68, 0.24, 0.22), Color(1.0, 0.60, 0.20, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		gtex.gradient = g
		_lantern_glow.texture = gtex
		_lantern_glow.position = cliff_origin + Vector2(118.0, 114.0)
		_lantern_glow.scale = Vector2(1.4, 1.4)
		_lantern_glow.z_index = 5
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_lantern_glow.material = add_mat
		add_child(_lantern_glow)

	# -----------------------------------------------------------------------
	# LAYER 7: Playable Hand-Painted Studio Ghibli Explorer + Live Flowing Red Scarf
	# -----------------------------------------------------------------------
	char_rig = Character2DRig.new()
	char_rig.name = "Explorer2DRig"
	char_rig.z_index = 8
	add_child(char_rig)

	# -----------------------------------------------------------------------
	# LAYER 8: Shimmering Animated Painterly Ocean Waterline Band (Y = -36..+240)
	# Rendered OVER the swimmer when plunging through so you visibly slice into the liquid surface!
	# -----------------------------------------------------------------------
	_water_surface_rect = ColorRect.new()
	_water_surface_rect.name = "PainterlyOceanWaterline"
	_water_surface_rect.position = Vector2(-1200.0, -42.0)
	_water_surface_rect.size = Vector2(4800.0, 270.0)
	_water_surface_rect.z_index = 12
	_water_surface_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(WATER_SHADER):
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = load(WATER_SHADER)
		_water_surface_rect.material = _water_mat
	add_child(_water_surface_rect)

	# -----------------------------------------------------------------------
	# LAYER 9: Painterly 2D Particle Systems (Meadow Petals, Wind Streaks, Splash Crown, Micro-Bubbles)
	# -----------------------------------------------------------------------
	_build_particles()

func _make_soft_dot_tex(sz: int = 24) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)

func _make_wind_streak_tex() -> ImageTexture:
	var img := Image.create(6, 72, false, Image.FORMAT_RGBA8)
	for y in range(72):
		var vy := sin((float(y) / 71.0) * PI)
		for x in range(6):
			var vx := sin((float(x) / 5.0) * PI)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, vy * vx * 0.85))
	return ImageTexture.create_from_image(img)

func _build_particles() -> void:
	var dot_tex := _make_soft_dot_tex(20)

	# 1. Sunlit drifting wildflowers / golden pollen motes floating around the cliff sanctuary
	_petal_particles = GPUParticles2D.new()
	_petal_particles.name = "CliffMeadowMotes"
	_petal_particles.position = cliff_origin + Vector2(60.0, -90.0)
	_petal_particles.amount = 34
	_petal_particles.lifetime = 5.5
	_petal_particles.texture = dot_tex
	_petal_particles.z_index = 9
	var pm0 := ParticleProcessMaterial.new()
	pm0.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm0.emission_box_extents = Vector3(360.0, 180.0, 0.0)
	pm0.direction = Vector3(1.0, -0.15, 0.0)
	pm0.spread = 28.0
	pm0.initial_velocity_min = 24.0
	pm0.initial_velocity_max = 62.0
	pm0.gravity = Vector3(0.0, 6.0, 0.0)
	pm0.scale_min = 0.25
	pm0.scale_max = 0.58
	pm0.color = Color(1.0, 0.94, 0.72, 0.65)
	_petal_particles.process_material = pm0
	add_child(_petal_particles)

	# 2. Translucent Wind-Flow Filaments rushing past during freefall!
	_wind_particles = GPUParticles2D.new()
	_wind_particles.name = "WindStreamlines2D"
	_wind_particles.amount = 64
	_wind_particles.lifetime = 0.65
	_wind_particles.emitting = false
	_wind_particles.texture = _make_wind_streak_tex()
	_wind_particles.z_index = 11
	var pm1 := ParticleProcessMaterial.new()
	pm1.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm1.emission_box_extents = Vector3(720.0, 260.0, 0.0)
	pm1.direction = Vector3(0.0, -1.0, 0.0)
	pm1.spread = 6.0
	pm1.initial_velocity_min = 620.0
	pm1.initial_velocity_max = 1040.0
	pm1.gravity = Vector3.ZERO
	pm1.scale_min = 0.7
	pm1.scale_max = 1.4
	pm1.color = Color(1.0, 0.99, 0.96, 0.36)
	_wind_particles.process_material = pm1
	add_child(_wind_particles)

	# 3. Hand-painted turquoise & ivory Water Entry Splash Crown!
	_splash_particles = GPUParticles2D.new()
	_splash_particles.name = "WaterSplashCrown2D"
	_splash_particles.amount = 85
	_splash_particles.lifetime = 1.15
	_splash_particles.one_shot = true
	_splash_particles.explosiveness = 0.88
	_splash_particles.emitting = false
	_splash_particles.texture = dot_tex
	_splash_particles.z_index = 14
	var pm2 := ParticleProcessMaterial.new()
	pm2.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm2.emission_box_extents = Vector3(48.0, 6.0, 0.0)
	pm2.direction = Vector3(0.0, -1.0, 0.0)
	pm2.spread = 52.0
	pm2.initial_velocity_min = 190.0
	pm2.initial_velocity_max = 460.0
	pm2.gravity = Vector3(0.0, 560.0, 0.0)
	pm2.scale_min = 0.45
	pm2.scale_max = 1.35
	pm2.color = Color(0.92, 0.99, 1.0, 0.88)
	_splash_particles.process_material = pm2
	add_child(_splash_particles)

	# 4. Sparkling Underwater Rising Micro-Bubbles!
	_bubble_particles = GPUParticles2D.new()
	_bubble_particles.name = "UnderwaterBubbles2D"
	_bubble_particles.amount = 48
	_bubble_particles.lifetime = 2.6
	_bubble_particles.emitting = false
	_bubble_particles.texture = dot_tex
	_bubble_particles.z_index = 10
	var pm3 := ParticleProcessMaterial.new()
	pm3.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm3.emission_sphere_radius = 44.0
	pm3.direction = Vector3(0.0, -1.0, 0.0)
	pm3.spread = 24.0
	pm3.initial_velocity_min = 48.0
	pm3.initial_velocity_max = 115.0
	pm3.gravity = Vector3(0.0, -32.0, 0.0)
	pm3.scale_min = 0.20
	pm3.scale_max = 0.62
	pm3.color = Color(0.84, 0.98, 1.0, 0.58)
	_bubble_particles.process_material = pm3
	add_child(_bubble_particles)

func _setup_2d_audio() -> void:
	AudioDirector.start_world_audio("coastal_layers")

	_seagull_audio = _make_audio_player("Ambient", -12.0, "coastal_seagulls.ogg", true)
	if _seagull_audio.stream:
		_seagull_audio.play()

	_underwater_audio = _make_audio_player("Ambient", -60.0, "underwater_ambience.ogg", true)
	if _underwater_audio.stream:
		_underwater_audio.play()

	_canopy_audio = _make_audio_player("Wind", -60.0, "paraglider_flap.ogg", true)
	_plunge_audio = _make_audio_player("SFX", -2.0, "", false)

func _make_audio_player(bus_name: String, vol_db: float, fname: String, loop_flag: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = vol_db
	if fname != "":
		p.stream = _load_ogg(fname, loop_flag)
	add_child(p)
	return p

func _play_sfx(fname: String, pitch: float = 1.0, vol_db: float = -2.0) -> void:
	if _plunge_audio == null:
		return
	var s := _load_ogg(fname, false)
	if s:
		_plunge_audio.stream = s
		_plunge_audio.pitch_scale = pitch
		_plunge_audio.volume_db = vol_db
		_plunge_audio.play()

func _on_water_crossed(entered_water: bool, _spd: float, cross_pos: Vector2) -> void:
	_splash_strength = 1.0
	if _water_mat:
		var rel_u := clampf((cross_pos.x - _water_surface_rect.position.x) / _water_surface_rect.size.x, 0.05, 0.95)
		_water_mat.set_shader_parameter("splash_ripple_x", rel_u)
	if _splash_particles:
		_splash_particles.global_position = cross_pos
		_splash_particles.restart()
		_splash_particles.emitting = true
	_play_sfx("water_submerge.ogg" if entered_water else "water_splash_big.ogg", 0.96 if entered_water else 1.12, -1.5)
	if entered_water and not is_title_mode:
		hud_message.emit("碧海潜游  ·  Space 上浮 · Ctrl 下潜", "", 2.4)

func reset_to_observation_deck() -> void:
	motion.setup(cliff_origin)
	motion.sightseeing_auto = (GameManager.play_mode == GameManager.PlayMode.SIGHTSEEING)
	char_rig.global_position = motion.pos
	char_rig.reset_scarf(motion.pos)
	char_rig.update_rig(0.016, motion)
	if is_title_mode:
		cam.snap_to(cliff_origin + Vector2(310.0, -35.0), 1.02)
	else:
		cam.snap_to(motion.pos + Vector2(210.0, -55.0), 1.04)
	AudioDirector.set_underwater(false)

func apply_weather(weather_id: String, show_toast: bool = true) -> void:
	current_weather = weather_id
	match weather_id:
		"sunset":
			# Makoto Shinkai Golden-Rose Twilight!
			if _sky_mat:
				_sky_mat.set_shader_parameter("tint_top", Color(0.95, 0.62, 0.68))
				_sky_mat.set_shader_parameter("tint_bottom", Color(1.06, 0.80, 0.56))
				_sky_mat.set_shader_parameter("sun_ray_color", Color(1.0, 0.78, 0.48))
				_sky_mat.set_shader_parameter("sun_ray_strength", 0.34)
				_sky_mat.set_shader_parameter("night_stars", 0.08)
			if _mood_modulate:
				_mood_modulate.color = Color(1.0, 0.86, 0.76)
			if _water_mat:
				_water_mat.set_shader_parameter("shallow_col", Color(0.24, 0.68, 0.72))
				_water_mat.set_shader_parameter("deep_col", Color(0.14, 0.24, 0.42))
				_water_mat.set_shader_parameter("sparkle_col", Color(1.0, 0.82, 0.56))
		"night":
			# Studio Ghibli / GRIS Starlit Indigo & Bioluminescent Aurora!
			if _sky_mat:
				_sky_mat.set_shader_parameter("tint_top", Color(0.14, 0.20, 0.42))
				_sky_mat.set_shader_parameter("tint_bottom", Color(0.24, 0.36, 0.58))
				_sky_mat.set_shader_parameter("sun_ray_color", Color(0.55, 0.86, 1.0))
				_sky_mat.set_shader_parameter("sun_ray_strength", 0.14)
				_sky_mat.set_shader_parameter("night_stars", 0.95)
			if _mood_modulate:
				_mood_modulate.color = Color(0.58, 0.68, 0.86)
			if _water_mat:
				_water_mat.set_shader_parameter("shallow_col", Color(0.08, 0.44, 0.58))
				_water_mat.set_shader_parameter("deep_col", Color(0.03, 0.12, 0.26))
				_water_mat.set_shader_parameter("sparkle_col", Color(0.72, 0.94, 1.0))
		_: # clear sunlit Ghibli summer sky!
			if _sky_mat:
				_sky_mat.set_shader_parameter("tint_top", Color(1.0, 1.0, 1.0))
				_sky_mat.set_shader_parameter("tint_bottom", Color(1.0, 0.99, 0.95))
				_sky_mat.set_shader_parameter("sun_ray_color", Color(1.0, 0.96, 0.80))
				_sky_mat.set_shader_parameter("sun_ray_strength", 0.22)
				_sky_mat.set_shader_parameter("night_stars", 0.0)
			if _mood_modulate:
				_mood_modulate.color = Color(1.0, 1.0, 1.0)
			if _water_mat:
				_water_mat.set_shader_parameter("shallow_col", Color(0.14, 0.78, 0.80))
				_water_mat.set_shader_parameter("deep_col", Color(0.05, 0.34, 0.52))
				_water_mat.set_shader_parameter("sparkle_col", Color(1.0, 0.97, 0.84))

	if show_toast:
		var labels: Dictionary = world_config.get("weather_labels", {"clear": "晴昼", "sunset": "金暮", "night": "星海"})
		hud_message.emit(str(labels.get(weather_id, weather_id)), "", 1.8)

func apply_route_scale(_route_id: String) -> void:
	reset_to_observation_deck()

func _unhandled_input(event: InputEvent) -> void:
	if is_title_mode or GameManager.is_paused:
		return
	if event is InputEventMouseButton and event.pressed:
		if GameManager.is_photo_mode and event.button_index == MOUSE_BUTTON_LEFT and _shutter_cooldown <= 0.0:
			_trigger_photo_shutter()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			motion.adjust_speed_multiplier(0.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			motion.adjust_speed_multiplier(-0.1)
	elif event.is_action_pressed("interact_depart"):
		if motion.state == Motion2D.State.CLIFF_WALK:
			motion.request_leap()
	elif event.is_action_pressed("toggle_paraglider"):
		if GameManager.is_photo_mode and _shutter_cooldown <= 0.0:
			_trigger_photo_shutter()
			return
		if motion.state == Motion2D.State.CLIFF_WALK:
			motion.request_leap()
		elif motion.state in [Motion2D.State.FREEFALL, Motion2D.State.PARAGLIDER, Motion2D.State.EDGE_LEAP, Motion2D.State.WATER_ENTRY_CUSHION]:
			motion.toggle_paraglider()
	elif event.is_action_pressed("cycle_weather"):
		var weathers: Array = world_config.get("weather_presets", ["clear", "sunset", "night"])
		var idx := weathers.find(current_weather)
		GameManager.change_weather(str(weathers[(idx + 1) % weathers.size()]))
	elif event.is_action_pressed("toggle_tour"):
		motion.sightseeing_auto = not motion.sightseeing_auto
		GameManager.set_play_mode(GameManager.PlayMode.SIGHTSEEING if motion.sightseeing_auto else GameManager.PlayMode.EXPLORE)
	elif event.is_action_pressed("photo_mode"):
		GameManager.set_photo_mode(not GameManager.is_photo_mode)
	elif event.is_action_pressed("return_deck"):
		reset_to_observation_deck()

func _trigger_photo_shutter() -> void:
	_shutter_cooldown = 0.7
	var entry := await PhotoManager.capture_photo(
		str(world_config.get("id", "glass_cove")),
		str(world_config.get("display_name", "琉璃海湾")),
		current_weather,
		"cloud_pass",
		motion.get_state_label()
	)
	if not entry.is_empty():
		AudioDirector.play_reveal_chime()
		hud_message.emit("已收入画册", "", 1.8)

func _process(delta: float) -> void:
	_time += delta
	if _shutter_cooldown > 0.0:
		_shutter_cooldown = maxf(0.0, _shutter_cooldown - delta)

	var move_vec := Vector2.ZERO
	var dive_held := false
	var brake_held := false
	var rise_held := false
	if not is_title_mode and not GameManager.is_paused:
		move_vec = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
		)
		dive_held = Input.is_action_pressed("dive_boost")
		brake_held = Input.is_action_pressed("air_brake")
		rise_held = Input.is_action_pressed("toggle_paraglider")

	# 1. Step 2D Motion -> Character Rig & Flowing Scarf -> Cinema Camera!
	motion.step(delta, move_vec, dive_held, brake_held, rise_held)
	char_rig.update_rig(delta, motion)
	cam.update_camera(delta, motion)

	# 2. Animate Living World Entities (Clouds, Seagulls, Sailing Ships, Jellyfish, Reef Fish, Lantern!)
	_animate_living_world(delta)

	# 3. Update Painterly VFX & Layered Audio
	_update_fx_and_audio(delta)

	if not is_title_mode:
		state_updated.emit(
			motion.state,
			motion.get_state_label(),
			motion.descent_progress,
			motion.speed_multiplier,
			motion.paraglider_open,
			motion.normalized_air_intensity
		)

func _animate_living_world(delta: float) -> void:
	# Drifting clouds
	for c in _drifting_clouds:
		var sp: Sprite2D = c["node"]
		sp.position.x += float(c["speed"]) * delta
		if sp.position.x > 3100.0:
			sp.position.x = -850.0

	# Soaring coastal seagulls with gentle wing-breath scale pulse
	for g in _seagulls:
		var sp: Sprite2D = g["node"]
		var ph: float = float(g["phase"])
		var bs: float = float(g["base_scale"])
		sp.position.x += float(g["speed"]) * delta
		if sp.position.x > 2900.0:
			sp.position.x = -550.0
		sp.position.y = float(g["base_y"]) + sin(_time * 1.4 + ph) * 28.0
		sp.scale = Vector2(bs, bs * (0.86 + 0.16 * sin(_time * 4.8 + ph)))
		sp.rotation = cos(_time * 1.4 + ph) * 0.08

	# Tall wooden sailing ships bobbing gently on the sparkling watercolor sea!
	for s in _galleons:
		var sp: Sprite2D = s["node"]
		var ph: float = float(s["phase"])
		sp.position.y = float(s["base_y"]) + sin(_time * 1.35 + ph) * 7.5
		sp.rotation = sin(_time * 1.05 + ph) * 0.035

	# Luminous jellyfish pulsing rhythmically through the sunken stone arches!
	for j in _jellyfish:
		var sp: Sprite2D = j["node"]
		var ph: float = float(j["phase"])
		var bs: float = float(j["base_scale"])
		var pulse := sin(_time * 2.1 + ph)
		sp.position.y = float(j["base_y"]) + sin(_time * 0.85 + ph) * 34.0
		sp.scale = Vector2(bs * (1.0 + pulse * 0.06), bs * (1.0 - pulse * 0.07))
		sp.rotation = sin(_time * 0.6 + ph) * 0.08

	# Schooling tropical reef fish gliding smoothly across underwater arches
	for f in _fish_school:
		var sp: Sprite2D = f["node"]
		var dir: float = float(f["dir"])
		var ph: float = float(f["phase"])
		var bs: float = float(f["base_scale"])
		sp.position.x += dir * float(f["speed"]) * delta
		if dir > 0.0 and sp.position.x > 2750.0:
			sp.position.x = -350.0
		elif dir < 0.0 and sp.position.x < -350.0:
			sp.position.x = 2750.0
		sp.position.y = float(f["base_y"]) + sin(_time * 2.0 + ph) * 18.0
		sp.scale = Vector2(bs * dir, bs * (0.94 + 0.07 * sin(_time * 7.0 + ph)))

	# Warm hanging brass lantern subtle flame flicker (glows richer at Golden Sunset & Starlit Night!)
	if _lantern_glow:
		var base_a := 0.92 if current_weather == "night" else (0.78 if current_weather == "sunset" else 0.45)
		var flick := 1.0 + sin(_time * 8.4) * 0.09 + cos(_time * 13.1) * 0.05
		_lantern_glow.scale = Vector2(1.45, 1.45) * flick
		_lantern_glow.modulate.a = base_a

	# Decay water surface splash ripple smoothly
	if _splash_strength > 0.002:
		_splash_strength = maxf(0.0, _splash_strength - delta * 0.42)
		if _water_mat:
			_water_mat.set_shader_parameter("splash_strength", _splash_strength)

func _update_fx_and_audio(delta: float) -> void:
	var reduced := bool(SettingsManager.get_setting("reduce_particles", false))
	var in_air := motion.state in [Motion2D.State.FREEFALL, Motion2D.State.PARAGLIDER]
	if _wind_particles:
		_wind_particles.global_position = cam.global_position + Vector2(0.0, 260.0)
		_wind_particles.emitting = in_air and (not reduced) and (motion.normalized_air_intensity > 0.25)

	if _bubble_particles:
		_bubble_particles.global_position = motion.pos
		_bubble_particles.emitting = motion.is_underwater and (not reduced)

	# Layered CC0 Audio dynamics
	AudioDirector.update_flight_intensity(motion.normalized_air_intensity if in_air else 0.0, motion.paraglider_open, delta)
	AudioDirector.set_underwater(motion.is_underwater)

	_uw_audio_blend = lerpf(_uw_audio_blend, 1.0 if motion.is_underwater else 0.0, 1.0 - exp(-5.0 * delta))
	if _underwater_audio and _underwater_audio.stream:
		_underwater_audio.volume_db = linear_to_db(clampf(_uw_audio_blend * 0.72, 0.0005, 0.80))

	if _seagull_audio and _seagull_audio.stream:
		var gull_lin := clampf((1.0 - _uw_audio_blend) * (1.0 - motion.descent_progress * 0.4) * 0.34, 0.0005, 0.45)
		_seagull_audio.volume_db = linear_to_db(gull_lin)

	if _canopy_audio and _canopy_audio.stream:
		if motion.canopy_inflate > 0.08:
			if not _canopy_audio.playing:
				_canopy_audio.play()
			_canopy_audio.volume_db = linear_to_db(clampf(motion.canopy_inflate * (0.3 + motion.normalized_air_intensity * 0.5), 0.001, 0.78))
		elif _canopy_audio.playing:
			_canopy_audio.stop()
