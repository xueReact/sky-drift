class_name World2DCove
extends Node2D
## SKY DRIFT V5.0 — Multi-World Hand-Painted 2D Animated Diorama Engine
## Powers all 4 bold, distinct hand-painted Studio Ghibli × Makoto Shinkai × GRIS realms:
##   1. glass_cove    (琉璃海湾): Mediterranean cliff arch, sunlit turquoise bay, tall ships, sunken coral sanctuary
##   2. neon_city     (霓虹雨城): Rain-soaked Neo-Tokyo shrine rooftop, diagonal anime rain, glowing lanterns, mirror neon canal
##   3. cloud_citadel (浮空云巅): Rose-gold Laputa floating sky archipelagos, swirling sakura petals, bouncy golden cloud-sea
##   4. aurora_fjord  (星海极光): Starlit midnight cliff, dancing 3-curtain Aurora Borealis, snowfall, bioluminescent star-lake

signal hud_message(title: String, subtitle: String, duration: float)
signal state_updated(state: int, label: String, progress: float, speed_mult: float, paraglider_open: bool, intensity: float)

const ART_DIR := "res://assets/art_2d/"
const AUDIO_DIR := "res://assets/imported/audio/"
const SKY_SHADER := "res://assets/art_2d/shaders/sky_atmosphere_2d.gdshader"
const WATER_SHADER := "res://assets/art_2d/shaders/water_2d_surface.gdshader"
const UW_SHADER := "res://assets/art_2d/shaders/underwater_2d_caustics.gdshader"
const CLOTH_SHADER := "res://assets/art_2d/shaders/cloth_flutter_2d.gdshader"
const VBLEND_SHADER := "res://assets/art_2d/shaders/vertical_blend_2d.gdshader"
const RAIN_SHADER := "res://assets/art_2d/shaders/rain_2d.gdshader"
const AURORA_SHADER := "res://assets/art_2d/shaders/aurora_2d.gdshader"
const MIRROR_SHADER := "res://assets/art_2d/shaders/neon_canal_mirror_2d.gdshader"

var world_config: Dictionary = {}
var world_id: String = "glass_cove"
var current_weather: String = "clear"
var is_title_mode: bool = false

# Core Independent 2D Subsystems
var motion: Motion2D
var char_rig: Character2DRig
var cam: Camera2DDirector

# Visual Layer References
var _sky_layer: CanvasLayer
var _sky_rect: TextureRect
var _aurora_rect: ColorRect
var _sky_mat: ShaderMaterial
var _mood_modulate: CanvasModulate
var _cove_parallax: Parallax2D
var _cloud_parallax: Parallax2D
var _water_surface_rect: ColorRect
var _water_mat: ShaderMaterial
var _uw_mat: ShaderMaterial
var _rain_layer: CanvasLayer
var _rain_rect: ColorRect
var _lantern_glow: Sprite2D

# Living Animated Entities
var _drifting_clouds: Array[Dictionary] = []
var _seagulls: Array[Dictionary] = []
var _galleons: Array[Dictionary] = []
var _jellyfish: Array[Dictionary] = []
var _fish_school: Array[Dictionary] = []
var _floating_isles: Array[Dictionary] = []

# Painterly VFX
var _wind_particles: GPUParticles2D
var _splash_particles: GPUParticles2D
var _bubble_particles: GPUParticles2D
var _ambient_particles: GPUParticles2D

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
	world_id = str(cfg.get("id", "glass_cove"))
	current_weather = weather
	if not _built:
		_built = true
		_setup_subsystems()
		_build_hand_painted_world()
		_setup_2d_audio()
	apply_weather(current_weather, false)
	reset_to_observation_deck()
	if not is_title_mode:
		hud_message.emit(str(cfg.get("display_name", "琉璃海湾")), "", 2.5)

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
	motion.landing_mode = "cloud_bounce" if world_id == "cloud_citadel" else "water"
	add_child(motion)
	motion.paraglider_toggled.connect(func(deployed: bool):
		_play_sfx("paraglider_flap.ogg" if deployed else "wind_soft_loop.ogg", 1.15 if deployed else 0.85, -3.5)
		hud_message.emit("丝翼展开" if deployed else "收伞 · 自由速降", "", 1.5)
	)
	motion.speed_scale_changed.connect(func(sm: float):
		hud_message.emit("速降倍率 %.1f×" % sm, "", 1.2)
	)
	motion.water_crossed.connect(_on_water_crossed)
	motion.cloud_bounced.connect(_on_cloud_bounced)

	cam = Camera2DDirector.new()
	cam.name = "Camera2DDirector"
	add_child(cam)

	_mood_modulate = CanvasModulate.new()
	_mood_modulate.name = "TimeOfDayMood"
	add_child(_mood_modulate)

func _build_hand_painted_world() -> void:
	# -----------------------------------------------------------------------
	# LAYER 0: Full-Screen Hand-Painted Sky Backdrop (or Live Dancing Aurora Sky!)
	# -----------------------------------------------------------------------
	_sky_layer = CanvasLayer.new()
	_sky_layer.name = "PaintedSkyBackdrop"
	_sky_layer.layer = -20
	add_child(_sky_layer)

	if world_id == "aurora_fjord" and ResourceLoader.exists(AURORA_SHADER):
		_aurora_rect = ColorRect.new()
		_aurora_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var amat := ShaderMaterial.new()
		amat.shader = load(AURORA_SHADER)
		amat.set_shader_parameter("strength", 1.18)
		_aurora_rect.material = amat
		_sky_layer.add_child(_aurora_rect)
	else:
		_sky_rect = TextureRect.new()
		_sky_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sky_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_sky_rect.texture = _load_art("bg_sky_clouds.png")
		if ResourceLoader.exists(SKY_SHADER):
			_sky_mat = ShaderMaterial.new()
			_sky_mat.shader = load(SKY_SHADER)
			_sky_rect.material = _sky_mat
		_sky_layer.add_child(_sky_rect)

	# -----------------------------------------------------------------------
	# LAYER 1: Mid-Distance Hand-Painted World Panorama (Unique per World!)
	# -----------------------------------------------------------------------
	_cove_parallax = Parallax2D.new()
	_cove_parallax.name = "WorldPanoramaParallax"
	_cove_parallax.scroll_scale = Vector2(0.14, 0.34)
	_cove_parallax.z_index = -15
	add_child(_cove_parallax)

	var vblend_mat: ShaderMaterial = null
	if ResourceLoader.exists(VBLEND_SHADER):
		vblend_mat = ShaderMaterial.new()
		vblend_mat.shader = load(VBLEND_SHADER)
		vblend_mat.set_shader_parameter("fade_top", 0.56 if world_id == "aurora_fjord" else 0.18)
		vblend_mat.set_shader_parameter("fade_bottom", 0.0)

	var bg_file := "bg_cove_panorama.png"
	if world_id == "neon_city":
		bg_file = "bg_neon_city.png"
	elif world_id == "cloud_citadel":
		bg_file = "bg_sky_clouds.png"

	var pano_tex := _load_art(bg_file)
	if pano_tex:
		for i in [-1, 0, 1]:
			var sp := Sprite2D.new()
			sp.texture = pano_tex
			sp.scale = Vector2(2.65, 2.55) if world_id == "aurora_fjord" else Vector2(2.90, 2.90)
			sp.flip_h = (i != 0)
			var w_px := pano_tex.get_width() * sp.scale.x
			var y_pos := -460.0 if world_id != "aurora_fjord" else 240.0
			sp.position = Vector2(1020.0 + float(i) * (w_px - 8.0), y_pos)
			if world_id == "aurora_fjord":
				sp.modulate = Color(0.20, 0.34, 0.54, 0.90)
			elif world_id == "cloud_citadel":
				sp.modulate = Color(1.06, 0.84, 0.80, 0.94)
			if vblend_mat:
				sp.material = vblend_mat
			_cove_parallax.add_child(sp)

	# Extra Dreamy Floating Sky-Islands + Shimmering Sky-Waterfalls in World 3 (Cloud Citadel)!
	if world_id == "cloud_citadel":
		_build_floating_sky_islands()

	# -----------------------------------------------------------------------
	# LAYER 2: Drifting Hand-Painted Watercolor Cloud Veils (Mid-Sky Parallax!)
	# -----------------------------------------------------------------------
	_cloud_parallax = Parallax2D.new()
	_cloud_parallax.name = "WatercolorCloudsParallax"
	_cloud_parallax.scroll_scale = Vector2(0.52, 0.60)
	_cloud_parallax.z_index = -8
	add_child(_cloud_parallax)

	var cloud_tex := _load_art("fx_cloud_wisp.png")
	if cloud_tex:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4042026 + world_id.hash()
		var n_clouds := 24 if world_id == "cloud_citadel" else 16
		for i in range(n_clouds):
			var sp := Sprite2D.new()
			sp.texture = cloud_tex
			var scl := rng.randf_range(0.85, 2.35)
			sp.scale = Vector2(scl, scl * rng.randf_range(0.72, 1.05))
			sp.position = Vector2(rng.randf_range(-650.0, 2900.0), rng.randf_range(-2150.0, -280.0))
			if world_id == "neon_city":
				sp.modulate = Color(0.55, 0.62, 0.86, rng.randf_range(0.18, 0.34))
			elif world_id == "cloud_citadel":
				sp.modulate = Color(1.0, 0.86, 0.84, rng.randf_range(0.52, 0.85))
			elif world_id == "aurora_fjord":
				sp.modulate = Color(0.36, 0.78, 0.82, rng.randf_range(0.22, 0.42))
			else:
				sp.modulate = Color(1.0, 0.99, 0.96, rng.randf_range(0.42, 0.76))
			_cloud_parallax.add_child(sp)
			_drifting_clouds.append({"node": sp, "speed": rng.randf_range(14.0, 38.0)})

	# -----------------------------------------------------------------------
	# LAYER 3: Lower Sanctuary Realm (Y = 0 .. +1400) — Bespoke per World!
	# -----------------------------------------------------------------------
	_build_lower_sanctuary()

	# -----------------------------------------------------------------------
	# LAYER 4: World Wildlife & Anchored Vessels
	# -----------------------------------------------------------------------
	_build_world_wildlife()

	# -----------------------------------------------------------------------
	# LAYER 5: Foreground Hand-Painted Launch Sanctuary Platform (Y = -2150)
	# -----------------------------------------------------------------------
	_build_launch_platform()

	# -----------------------------------------------------------------------
	# LAYER 6: True 26-Frame Hand-Drawn Animated Explorer Character Rig!
	# -----------------------------------------------------------------------
	char_rig = Character2DRig.new()
	char_rig.name = "Explorer2DRig"
	char_rig.z_index = 8
	add_child(char_rig)

	# -----------------------------------------------------------------------
	# LAYER 7: Animated Liquid Waterline / Golden Cloud-Sea Crest (Y = 0)
	# -----------------------------------------------------------------------
	_build_surface_boundary()

	# -----------------------------------------------------------------------
	# LAYER 8: Bespoke Screen-Space Weather Shader (Makoto Shinkai Anime Rain in Neon City!)
	# -----------------------------------------------------------------------
	if world_id == "neon_city" and ResourceLoader.exists(RAIN_SHADER):
		_rain_layer = CanvasLayer.new()
		_rain_layer.name = "AnimeRainLayer"
		_rain_layer.layer = 4
		add_child(_rain_layer)
		_rain_rect = ColorRect.new()
		_rain_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_rain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rmat := ShaderMaterial.new()
		rmat.shader = load(RAIN_SHADER)
		rmat.set_shader_parameter("intensity", 0.92)
		_rain_rect.material = rmat
		_rain_layer.add_child(_rain_rect)

	# -----------------------------------------------------------------------
	# LAYER 9: Painterly Particle Effects (Petals/Rain/Snow, Wind, Splash/Cloud-Burst, Bubbles)
	# -----------------------------------------------------------------------
	_build_particles()

func _build_floating_sky_islands() -> void:
	var isle_tex := _load_art("fg_cliff_platform.png")
	if isle_tex == null:
		return
	var specs := [
		[Vector2(1480.0, -1420.0), 0.72, true, 0.0],
		[Vector2(2150.0, -960.0), 0.56, false, 1.4],
		[Vector2(160.0, -1120.0), 0.62, false, 2.7],
		[Vector2(1040.0, -720.0), 0.48, true, 4.1],
	]
	for sp_d in specs:
		var holder := Node2D.new()
		holder.position = sp_d[0]
		holder.z_index = -5
		add_child(holder)

		# Shimmering soft-edged crystalline sky-waterfall ribbon pouring gracefully off the floating island!
		var gtex := GradientTexture2D.new()
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0.92, 0.96, 1.0, 0.0), Color(0.86, 0.96, 1.0, 0.56), Color(1.0, 0.88, 0.86, 0.24), Color(1.0, 0.90, 0.88, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 0.14, 0.58, 1.0])
		gtex.gradient = grad
		gtex.fill_from = Vector2(0.5, 0.0)
		gtex.fill_to = Vector2(0.5, 1.0)
		var wf_sp := Sprite2D.new()
		wf_sp.texture = gtex
		wf_sp.scale = Vector2(0.42, 7.6)
		wf_sp.position = Vector2(-12.0, 290.0)
		holder.add_child(wf_sp)

		var sp := Sprite2D.new()
		sp.texture = isle_tex
		sp.scale = Vector2(sp_d[1], sp_d[1])
		sp.flip_h = sp_d[2]
		sp.modulate = Color(1.04, 0.88, 0.86, 0.95)
		holder.add_child(sp)
		_floating_isles.append({"node": holder, "base_y": sp_d[0].y, "phase": sp_d[3]})

func _build_lower_sanctuary() -> void:
	var uw_root := Node2D.new()
	uw_root.name = "LowerSanctuaryLayer"
	uw_root.z_index = -6
	add_child(uw_root)

	if world_id == "neon_city":
		# Bold shimmering Liquid Neon Mirror Canal below Y = 0!
		var canal := ColorRect.new()
		canal.position = Vector2(-1200.0, -8.0)
		canal.size = Vector2(4800.0, 1450.0)
		canal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(MIRROR_SHADER):
			var mm := ShaderMaterial.new()
			mm.shader = load(MIRROR_SHADER)
			canal.material = mm
		uw_root.add_child(canal)
	elif world_id == "cloud_citadel":
		# Volumetric 3-Tier Pillowy Rose-Gold & Lavender Cloud-Sea Sanctuary below Y = 0!
		var cloud_tex := _load_art("fx_cloud_wisp.png")
		var cgrad := Gradient.new()
		cgrad.colors = PackedColorArray([Color(0.99, 0.87, 0.83, 0.98), Color(0.92, 0.72, 0.76, 0.99), Color(0.68, 0.56, 0.74, 1.0)])
		cgrad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var cgtex := GradientTexture2D.new()
		cgtex.gradient = cgrad
		cgtex.fill_from = Vector2(0.5, 0.0)
		cgtex.fill_to = Vector2(0.5, 1.0)
		var base_bg := Sprite2D.new()
		base_bg.texture = cgtex
		base_bg.centered = false
		base_bg.position = Vector2(-1200.0, -6.0)
		base_bg.scale = Vector2(75.0, 22.0)
		uw_root.add_child(base_bg)
		if cloud_tex:
			var tiers := [
				[18.0, 1.95, 1.35, Color(1.0, 0.95, 0.92, 0.95)],
				[145.0, 2.35, 1.55, Color(0.99, 0.84, 0.84, 0.92)],
				[315.0, 2.75, 1.75, Color(0.86, 0.72, 0.84, 0.90)],
			]
			for t_idx in range(tiers.size()):
				var td: Array = tiers[t_idx]
				for i in range(24):
					var sp := Sprite2D.new()
					sp.texture = cloud_tex
					sp.position = Vector2(-900.0 + float(i) * 190.0 + float(t_idx) * 70.0, float(td[0]) + sin(float(i) * 1.3 + float(t_idx) * 2.0) * 42.0)
					sp.scale = Vector2(float(td[1]), float(td[2]))
					sp.flip_h = ((i + t_idx) % 2 == 1)
					sp.modulate = td[3]
					uw_root.add_child(sp)
	else:
		# Hand-Painted Sunken Stone-Arch Underwater Coral Sanctuary (Glass Cove & Aurora Glacial Star-Lake!)
		var uw_tex := _load_art("bg_underwater_sanctuary.png")
		if ResourceLoader.exists(UW_SHADER):
			_uw_mat = ShaderMaterial.new()
			_uw_mat.shader = load(UW_SHADER)
			if world_id == "aurora_fjord":
				_uw_mat.set_shader_parameter("ray_tint", Color(0.28, 0.96, 0.82))
				_uw_mat.set_shader_parameter("ray_intensity", 0.38)
		if uw_tex:
			for i in [-1, 0, 1]:
				var sp := Sprite2D.new()
				sp.texture = uw_tex
				sp.scale = Vector2(2.15, 2.05)
				sp.flip_h = (i != 0)
				var w_px := uw_tex.get_width() * sp.scale.x
				var h_px := uw_tex.get_height() * sp.scale.y
				sp.position = Vector2(1180.0 + float(i) * (w_px - 6.0), h_px * 0.49 - 6.0)
				if world_id == "aurora_fjord":
					sp.modulate = Color(0.62, 0.84, 1.0)
				if _uw_mat:
					sp.material = _uw_mat
				uw_root.add_child(sp)

func _build_world_wildlife() -> void:
	# Sailing ships in Glass Cove & Aurora Fjord
	if world_id in ["glass_cove", "aurora_fjord"]:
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
				if world_id == "aurora_fjord":
					sp.modulate = Color(0.66, 0.82, 0.98)
				add_child(sp)
				_galleons.append({"node": sp, "base_y": spec[0].y, "phase": spec[3]})

	# Soaring seagulls / sky-birds in Glass Cove, Cloud Citadel & Aurora Fjord
	if world_id != "neon_city":
		var gull_tex := _load_art("prop_seagull.png")
		if gull_tex:
			var rng_g := RandomNumberGenerator.new()
			rng_g.seed = 9091 + world_id.hash()
			for i in range(7):
				var sp := Sprite2D.new()
				sp.texture = gull_tex
				var scl := rng_g.randf_range(0.18, 0.34)
				sp.scale = Vector2(scl, scl)
				var gp := Vector2(rng_g.randf_range(-200.0, 2400.0), rng_g.randf_range(-2200.0, -320.0))
				sp.position = gp
				sp.z_index = 2
				if world_id == "cloud_citadel":
					sp.modulate = Color(1.0, 0.92, 0.90)
				elif world_id == "aurora_fjord":
					sp.modulate = Color(0.84, 0.96, 1.0)
				add_child(sp)
				_seagulls.append({"node": sp, "base_y": gp.y, "speed": rng_g.randf_range(55.0, 105.0), "phase": rng_g.randf_range(0.0, TAU), "base_scale": scl})

	# Bioluminescent Jellyfish & Reef Fish in all water realms (including neon glowing jellyfish in Neon City & Aurora!)
	if world_id != "cloud_citadel":
		var cloth_sh := load(CLOTH_SHADER) if ResourceLoader.exists(CLOTH_SHADER) else null
		var jelly_tex := _load_art("prop_jellyfish.png")
		if jelly_tex:
			var rng_j := RandomNumberGenerator.new()
			rng_j.seed = 7771 + world_id.hash()
			var count_j := 14 if world_id == "aurora_fjord" else 9
			for i in range(count_j):
				var sp := Sprite2D.new()
				sp.texture = jelly_tex
				var scl := rng_j.randf_range(0.28, 0.54)
				sp.scale = Vector2(scl, scl)
				var jp := Vector2(rng_j.randf_range(120.0, 2350.0), rng_j.randf_range(160.0, 820.0))
				sp.position = jp
				sp.z_index = 1
				if world_id == "neon_city":
					sp.modulate = Color(1.0, 0.62, 0.92, 0.95) if (i % 2 == 0) else Color(0.42, 0.96, 1.0, 0.95)
				elif world_id == "aurora_fjord":
					sp.modulate = Color(0.55, 1.0, 0.92, 0.98)
				if cloth_sh:
					var jm := ShaderMaterial.new()
					jm.shader = cloth_sh
					jm.set_shader_parameter("flutter_speed", 2.4 + rng_j.randf() * 1.2)
					jm.set_shader_parameter("flutter_amp", 0.012)
					jm.set_shader_parameter("vertical_bias", -0.35)
					sp.material = jm
				add_child(sp)
				_jellyfish.append({"node": sp, "base_y": jp.y, "phase": rng_j.randf_range(0.0, TAU), "base_scale": scl})

		if world_id != "neon_city":
			var fish_tex := _load_art("prop_fish.png")
			if fish_tex:
				var rng_f := RandomNumberGenerator.new()
				rng_f.seed = 8882 + world_id.hash()
				for i in range(22):
					var sp := Sprite2D.new()
					sp.texture = fish_tex
					var scl := rng_f.randf_range(0.14, 0.28)
					var dir := 1.0 if (i % 2 == 0) else -1.0
					sp.scale = Vector2(scl * dir, scl)
					var fp := Vector2(rng_f.randf_range(-200.0, 2600.0), rng_f.randf_range(140.0, 880.0))
					sp.position = fp
					sp.z_index = 2
					add_child(sp)
					_fish_school.append({"node": sp, "base_y": fp.y, "dir": dir, "speed": rng_f.randf_range(42.0, 96.0), "phase": rng_f.randf_range(0.0, TAU), "base_scale": scl})

func _build_launch_platform() -> void:
	var plat_file := "fg_neon_rooftop.png" if world_id == "neon_city" else "fg_cliff_platform.png"
	var plat_tex := _load_art(plat_file)
	if plat_tex == null:
		return

	var sp := Sprite2D.new()
	sp.name = "LaunchSanctuaryPlatform"
	sp.texture = plat_tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if world_id == "neon_city":
		sp.scale = Vector2(0.88, 0.88)
		sp.position = cliff_origin + Vector2(-95.0, 12.0)
	else:
		sp.scale = Vector2(0.95, 0.95)
		sp.position = cliff_origin + Vector2(-95.0, -34.0)
		if world_id == "cloud_citadel":
			sp.modulate = Color(1.06, 0.92, 0.90)
		elif world_id == "aurora_fjord":
			sp.modulate = Color(0.70, 0.84, 1.0)
	sp.z_index = 4
	add_child(sp)

	# Warm glowing hanging lantern aura tuned to each platform's exact lantern coordinates!
	_lantern_glow = Sprite2D.new()
	_lantern_glow.name = "LanternAuraGlow"
	var gtex := GradientTexture2D.new()
	gtex.width = 128
	gtex.height = 128
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.82, 0.42, 0.82), Color(1.0, 0.62, 0.24, 0.28), Color(1.0, 0.50, 0.20, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gtex.gradient = g
	_lantern_glow.texture = gtex
	_lantern_glow.position = cliff_origin + (Vector2(-150.0, -142.0) if world_id == "neon_city" else Vector2(118.0, 114.0))
	_lantern_glow.scale = Vector2(1.6, 1.6)
	_lantern_glow.z_index = 5
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lantern_glow.material = add_mat
	add_child(_lantern_glow)

func _build_surface_boundary() -> void:
	_water_surface_rect = ColorRect.new()
	_water_surface_rect.name = "SurfaceWaterlineBand"
	_water_surface_rect.position = Vector2(-1200.0, -42.0)
	_water_surface_rect.size = Vector2(4800.0, 270.0)
	_water_surface_rect.z_index = 12
	_water_surface_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(WATER_SHADER):
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = load(WATER_SHADER)
		if world_id == "neon_city":
			_water_mat.set_shader_parameter("shallow_col", Color(0.08, 0.16, 0.34))
			_water_mat.set_shader_parameter("deep_col", Color(0.025, 0.04, 0.11))
			_water_mat.set_shader_parameter("foam_col", Color(0.72, 0.88, 1.0))
			_water_mat.set_shader_parameter("sparkle_col", Color(1.0, 0.48, 0.76))
		elif world_id == "cloud_citadel":
			_water_mat.set_shader_parameter("shallow_col", Color(1.0, 0.88, 0.82))
			_water_mat.set_shader_parameter("deep_col", Color(0.94, 0.72, 0.74))
			_water_mat.set_shader_parameter("foam_col", Color(1.0, 0.98, 0.94))
			_water_mat.set_shader_parameter("sparkle_col", Color(1.0, 0.92, 0.68))
		elif world_id == "aurora_fjord":
			_water_mat.set_shader_parameter("shallow_col", Color(0.10, 0.62, 0.66))
			_water_mat.set_shader_parameter("deep_col", Color(0.03, 0.14, 0.30))
			_water_mat.set_shader_parameter("foam_col", Color(0.74, 0.98, 0.96))
			_water_mat.set_shader_parameter("sparkle_col", Color(0.42, 0.98, 0.86))
		_water_surface_rect.material = _water_mat
	add_child(_water_surface_rect)

func _make_soft_dot_tex(sz: int = 20) -> ImageTexture:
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

	# 1. Bespoke World Ambient Particles (Sakura Petals / Rising Sky-Lanterns / Falling Snowflakes / Sunlit Pollen!)
	_ambient_particles = GPUParticles2D.new()
	_ambient_particles.name = "WorldAmbientParticles"
	_ambient_particles.amount = 78 if world_id in ["cloud_citadel", "aurora_fjord"] else 46
	_ambient_particles.lifetime = 6.0
	_ambient_particles.preprocess = 2.5
	_ambient_particles.texture = dot_tex
	_ambient_particles.z_index = 9
	var pm0 := ParticleProcessMaterial.new()
	pm0.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm0.emission_box_extents = Vector3(950.0, 520.0, 0.0)
	match world_id:
		"cloud_citadel":
			# Swirling pink sakura cherry-blossom petals!
			pm0.direction = Vector3(1.0, 0.35, 0.0)
			pm0.spread = 35.0
			pm0.initial_velocity_min = 45.0
			pm0.initial_velocity_max = 110.0
			pm0.gravity = Vector3(0.0, 18.0, 0.0)
			pm0.scale_min = 0.32
			pm0.scale_max = 0.72
			pm0.color = Color(1.0, 0.74, 0.84, 0.86)
		"aurora_fjord":
			# Gentle sparkling northern snowflakes!
			pm0.direction = Vector3(0.3, 1.0, 0.0)
			pm0.spread = 28.0
			pm0.initial_velocity_min = 32.0
			pm0.initial_velocity_max = 82.0
			pm0.gravity = Vector3(0.0, 16.0, 0.0)
			pm0.scale_min = 0.24
			pm0.scale_max = 0.62
			pm0.color = Color(0.88, 0.96, 1.0, 0.85)
		"neon_city":
			# Rising warm amber-gold floating sky lanterns & neon rain mist sparks!
			pm0.direction = Vector3(0.15, -1.0, 0.0)
			pm0.spread = 22.0
			pm0.initial_velocity_min = 24.0
			pm0.initial_velocity_max = 65.0
			pm0.gravity = Vector3(0.0, -8.0, 0.0)
			pm0.scale_min = 0.42
			pm0.scale_max = 0.95
			pm0.color = Color(1.0, 0.78, 0.40, 0.78)
		_:
			# Sunlit coastal golden meadow motes
			pm0.direction = Vector3(1.0, -0.15, 0.0)
			pm0.spread = 28.0
			pm0.initial_velocity_min = 24.0
			pm0.initial_velocity_max = 62.0
			pm0.gravity = Vector3(0.0, 6.0, 0.0)
			pm0.scale_min = 0.25
			pm0.scale_max = 0.58
			pm0.color = Color(1.0, 0.94, 0.72, 0.68)
	_ambient_particles.process_material = pm0
	add_child(_ambient_particles)

	# 2. Translucent Wind-Flow Filaments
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

	# 3. Water Splash Crown / Golden Cloud-Bounce Burst!
	_splash_particles = GPUParticles2D.new()
	_splash_particles.name = "SurfaceImpactBurst2D"
	_splash_particles.amount = 85
	_splash_particles.lifetime = 1.2
	_splash_particles.one_shot = true
	_splash_particles.explosiveness = 0.88
	_splash_particles.emitting = false
	_splash_particles.texture = dot_tex
	_splash_particles.z_index = 14
	var pm2 := ParticleProcessMaterial.new()
	pm2.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm2.emission_box_extents = Vector3(54.0, 6.0, 0.0)
	pm2.direction = Vector3(0.0, -1.0, 0.0)
	pm2.spread = 56.0
	pm2.initial_velocity_min = 190.0
	pm2.initial_velocity_max = 460.0
	pm2.gravity = Vector3(0.0, 520.0 if world_id != "cloud_citadel" else 160.0, 0.0)
	pm2.scale_min = 0.45
	pm2.scale_max = 1.45
	pm2.color = Color(1.0, 0.90, 0.84, 0.90) if world_id == "cloud_citadel" else Color(0.90, 0.98, 1.0, 0.88)
	_splash_particles.process_material = pm2
	add_child(_splash_particles)

	# 4. Underwater Rising Micro-Bubbles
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
	var profile := str(world_config.get("audio_profile", "coastal_layers"))
	AudioDirector.start_world_audio(profile)
	_seagull_audio = _make_audio_player("Ambient", -14.0 if world_id == "glass_cove" else -60.0, "coastal_seagulls.ogg", true)
	if _seagull_audio.stream and world_id == "glass_cove":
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
		hud_message.emit("水下潜游  ·  Space 上浮 · Ctrl 下潜", "", 2.4)

func _on_cloud_bounced(bounce_pos: Vector2) -> void:
	_splash_strength = 0.85
	if _splash_particles:
		_splash_particles.global_position = bounce_pos
		_splash_particles.restart()
		_splash_particles.emitting = true
	_play_sfx("chime_portal.ogg", 1.12, -3.0)
	if not is_title_mode:
		hud_message.emit("云海柔弹  ·  踏云漫游", "", 2.0)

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
	# World-aware mood presets + character rim-color harmony!
	var char_tint := Color.WHITE
	var trail_col := Color(1.0, 0.98, 0.92)

	if world_id == "neon_city":
		if weather_id == "day":
			_set_sky_params(Color(0.96, 0.98, 1.02), Color(0.92, 0.96, 1.0), Color(1.0, 0.95, 0.86), 0.24, 0.0)
			_mood_modulate.color = Color(0.98, 0.98, 1.0)
			char_tint = Color(0.98, 0.98, 1.0)
			trail_col = Color(0.84, 0.96, 1.0)
		else:
			_set_sky_params(Color(0.24, 0.26, 0.54), Color(0.72, 0.42, 0.62), Color(1.0, 0.64, 0.80), 0.28, 0.55)
			_mood_modulate.color = Color(0.86, 0.84, 0.96)
			char_tint = Color(0.88, 0.88, 1.0)
			trail_col = Color(0.45, 0.94, 1.0)
	elif world_id == "cloud_citadel":
		if weather_id == "clear":
			_set_sky_params(Color(1.0, 1.0, 1.0), Color(1.0, 0.96, 0.92), Color(1.0, 0.95, 0.82), 0.26, 0.0)
			_mood_modulate.color = Color(1.0, 0.98, 0.96)
			char_tint = Color(1.0, 0.98, 0.96)
			trail_col = Color(1.0, 0.94, 0.88)
		else: # dawn / rose-gold twilight
			_set_sky_params(Color(0.96, 0.64, 0.72), Color(1.06, 0.82, 0.62), Color(1.0, 0.82, 0.60), 0.36, 0.10)
			_mood_modulate.color = Color(1.02, 0.90, 0.86)
			char_tint = Color(1.02, 0.93, 0.88)
			trail_col = Color(1.0, 0.82, 0.88)
	elif world_id == "aurora_fjord":
		_mood_modulate.color = Color(0.76, 0.88, 1.0) if weather_id != "violet" else Color(0.86, 0.78, 1.0)
		char_tint = Color(0.82, 0.94, 1.0)
		trail_col = Color(0.36, 0.98, 0.84)
		if _aurora_rect and _aurora_rect.material is ShaderMaterial:
			var am := _aurora_rect.material as ShaderMaterial
			if weather_id == "violet":
				am.set_shader_parameter("aurora_a", Color(0.76, 0.36, 0.98))
				am.set_shader_parameter("aurora_b", Color(0.32, 0.78, 1.0))
			else:
				am.set_shader_parameter("aurora_a", Color(0.12, 0.94, 0.72))
				am.set_shader_parameter("aurora_b", Color(0.42, 0.36, 0.98))
	else: # glass_cove
		match weather_id:
			"sunset":
				_set_sky_params(Color(0.95, 0.62, 0.68), Color(1.06, 0.80, 0.56), Color(1.0, 0.78, 0.48), 0.34, 0.08)
				_mood_modulate.color = Color(1.0, 0.88, 0.78)
				char_tint = Color(1.02, 0.92, 0.84)
				trail_col = Color(1.0, 0.88, 0.70)
			"night":
				_set_sky_params(Color(0.14, 0.20, 0.42), Color(0.24, 0.36, 0.58), Color(0.55, 0.86, 1.0), 0.14, 0.95)
				_mood_modulate.color = Color(0.62, 0.72, 0.88)
				char_tint = Color(0.78, 0.88, 1.0)
				trail_col = Color(0.62, 0.92, 1.0)
			_:
				_set_sky_params(Color(1.0, 1.0, 1.0), Color(1.0, 0.99, 0.95), Color(1.0, 0.96, 0.80), 0.22, 0.0)
				_mood_modulate.color = Color(1.0, 1.0, 1.0)
				char_tint = Color.WHITE
				trail_col = Color(1.0, 0.98, 0.94)

	if char_rig:
		char_rig.set_world_atmosphere(char_tint, trail_col)

	if show_toast:
		var labels: Dictionary = world_config.get("weather_labels", {})
		hud_message.emit(str(labels.get(weather_id, weather_id)), "", 1.8)

func _set_sky_params(t_top: Color, t_bot: Color, ray_c: Color, ray_s: float, stars: float) -> void:
	if _sky_mat == null:
		return
	_sky_mat.set_shader_parameter("tint_top", t_top)
	_sky_mat.set_shader_parameter("tint_bottom", t_bot)
	_sky_mat.set_shader_parameter("sun_ray_color", ray_c)
	_sky_mat.set_shader_parameter("sun_ray_strength", ray_s)
	_sky_mat.set_shader_parameter("night_stars", stars)

func apply_route_scale(_route_id: String) -> void:
	reset_to_observation_deck()

func _unhandled_input(event: InputEvent) -> void:
	if is_title_mode or GameManager.is_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		# Instant 1-4 hotkeys to hop seamlessly between all 4 hand-painted worlds!
		var idx := -1
		if event.keycode == KEY_1: idx = 0
		elif event.keycode == KEY_2: idx = 1
		elif event.keycode == KEY_3: idx = 2
		elif event.keycode == KEY_4: idx = 3
		if idx >= 0 and idx < WorldRegistry.worlds.size():
			var next_id := str(WorldRegistry.worlds[idx]["id"])
			if next_id != world_id:
				GameManager.enter_world(next_id)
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
		elif motion.state in [Motion2D.State.FREEFALL, Motion2D.State.PARAGLIDER, Motion2D.State.EDGE_LEAP, Motion2D.State.WATER_ENTRY_CUSHION, Motion2D.State.CLOUD_SURF]:
			motion.toggle_paraglider()
	elif event.is_action_pressed("cycle_weather"):
		var weathers: Array = world_config.get("weather_presets", ["clear"])
		if weathers.size() > 1:
			var wi := weathers.find(current_weather)
			GameManager.change_weather(str(weathers[(wi + 1) % weathers.size()]))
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
		world_id,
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

	motion.step(delta, move_vec, dive_held, brake_held, rise_held)
	char_rig.update_rig(delta, motion)
	cam.update_camera(delta, motion)

	_animate_living_world(delta)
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
	for c in _drifting_clouds:
		var sp: Sprite2D = c["node"]
		sp.position.x += float(c["speed"]) * delta
		if sp.position.x > 3100.0:
			sp.position.x = -850.0

	for fi in _floating_isles:
		var n: Node2D = fi["node"]
		n.position.y = float(fi["base_y"]) + sin(_time * 0.75 + float(fi["phase"])) * 18.0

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

	for s in _galleons:
		var sp: Sprite2D = s["node"]
		var ph: float = float(s["phase"])
		sp.position.y = float(s["base_y"]) + sin(_time * 1.35 + ph) * 7.5
		sp.rotation = sin(_time * 1.05 + ph) * 0.035

	for j in _jellyfish:
		var sp: Sprite2D = j["node"]
		var ph: float = float(j["phase"])
		var bs: float = float(j["base_scale"])
		var pulse := sin(_time * 2.1 + ph)
		sp.position.y = float(j["base_y"]) + sin(_time * 0.85 + ph) * 34.0
		sp.scale = Vector2(bs * (1.0 + pulse * 0.06), bs * (1.0 - pulse * 0.07))
		sp.rotation = sin(_time * 0.6 + ph) * 0.08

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

	if _lantern_glow:
		var base_a := 0.92 if (world_id in ["neon_city", "aurora_fjord"] or current_weather == "night") else (0.76 if current_weather == "sunset" else 0.48)
		var flick := 1.0 + sin(_time * 8.4) * 0.09 + cos(_time * 13.1) * 0.05
		_lantern_glow.scale = Vector2(1.55, 1.55) * flick
		_lantern_glow.modulate.a = base_a

	if _splash_strength > 0.002:
		_splash_strength = maxf(0.0, _splash_strength - delta * 0.42)
		if _water_mat:
			_water_mat.set_shader_parameter("splash_strength", _splash_strength)

	# Keep ambient petals/snowflakes/sky-lanterns floating around the live camera viewport!
	if _ambient_particles:
		_ambient_particles.global_position = cam.global_position
		_ambient_particles.emitting = (not motion.is_underwater) and (not bool(SettingsManager.get_setting("reduce_particles", false)))

	if _rain_layer:
		_rain_layer.visible = not motion.is_underwater

func _update_fx_and_audio(delta: float) -> void:
	var reduced := bool(SettingsManager.get_setting("reduce_particles", false))
	var in_air := motion.state in [Motion2D.State.FREEFALL, Motion2D.State.PARAGLIDER, Motion2D.State.CLOUD_SURF]
	if _wind_particles:
		_wind_particles.global_position = cam.global_position + Vector2(0.0, 260.0)
		_wind_particles.emitting = in_air and (not reduced) and (motion.normalized_air_intensity > 0.25)

	if _bubble_particles:
		_bubble_particles.global_position = motion.pos
		_bubble_particles.emitting = motion.is_underwater and (not reduced)

	AudioDirector.update_flight_intensity(motion.normalized_air_intensity if in_air else 0.0, motion.paraglider_open, delta)
	AudioDirector.set_underwater(motion.is_underwater)

	_uw_audio_blend = lerpf(_uw_audio_blend, 1.0 if motion.is_underwater else 0.0, 1.0 - exp(-5.0 * delta))
	if _underwater_audio and _underwater_audio.stream:
		_underwater_audio.volume_db = linear_to_db(clampf(_uw_audio_blend * 0.72, 0.0005, 0.80))

	if _seagull_audio and _seagull_audio.stream and world_id == "glass_cove":
		var gull_lin := clampf((1.0 - _uw_audio_blend) * (1.0 - motion.descent_progress * 0.4) * 0.34, 0.0005, 0.45)
		_seagull_audio.volume_db = linear_to_db(gull_lin)

	if _canopy_audio and _canopy_audio.stream:
		if motion.canopy_inflate > 0.08:
			if not _canopy_audio.playing:
				_canopy_audio.play()
			_canopy_audio.volume_db = linear_to_db(clampf(motion.canopy_inflate * (0.3 + motion.normalized_air_intensity * 0.5), 0.001, 0.78))
		elif _canopy_audio.playing:
			_canopy_audio.stop()
