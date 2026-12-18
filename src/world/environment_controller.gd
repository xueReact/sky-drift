class_name EnvironmentController
extends Node3D
## Drives pure atmospheric skies, Poly Haven HDRIs, directional sunlight, crisp volumetric/distance fog,
## ACES Filmic tonemapping, graphics quality scaling, and smooth underwater light transitions.

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var fill_light: DirectionalLight3D

var _theme: String = "ocean"
var _weather: String = "clear"
var _underwater_blend: float = 0.0
var _target_underwater: float = 0.0
var _base_fog_color: Color = Color(0.68, 0.80, 0.92)
var _base_fog_density: float = 0.0009

func _ready() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.36
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.25
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.15
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.55
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0022
	env.volumetric_fog_albedo = Color(0.92, 0.96, 1.0)
	env.volumetric_fog_anisotropy = 0.55
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 420.0
	sun_light.directional_shadow_blend_splits = true
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFillLight"
	fill_light.shadow_enabled = false
	fill_light.light_energy = 0.25
	add_child(fill_light)

	SettingsManager.settings_changed.connect(_apply_quality_tier)
	_apply_quality_tier()

func configure(theme: String, weather: String) -> void:
	_theme = theme
	_weather = weather
	var env := world_env.environment

	var sky := Sky.new()
	var sun_rot := Vector3(-34.0, 28.0, 0.0)
	var sun_col := Color(1.0, 0.96, 0.88)
	var sun_energy := 2.45
	var ambient_energy := 0.80
	var exposure := 1.02
	var fog_col := Color(0.64, 0.83, 0.96)
	var fog_dens := 0.0008
	var vol_dens := 0.0018

	match theme:
		"ocean":
			# Pure coastal atmospheric sky (zero distracting modern apartment buildings on horizon!)
			var proc := ProceduralSkyMaterial.new()
			proc.sun_angle_max = 18.0
			proc.sun_curve = 0.12
			match weather:
				"sunset":
					proc.sky_top_color = Color(0.14, 0.25, 0.50)
					proc.sky_horizon_color = Color(0.98, 0.62, 0.42)
					proc.ground_horizon_color = Color(0.86, 0.52, 0.40)
					proc.ground_bottom_color = Color(0.08, 0.16, 0.28)
					sun_rot = Vector3(-11.0, -32.0, 0.0)
					sun_col = Color(1.0, 0.68, 0.40)
					sun_energy = 2.7
					ambient_energy = 0.72
					exposure = 1.05
					fog_col = Color(0.92, 0.66, 0.54)
					fog_dens = 0.0011
					vol_dens = 0.0026
				"mist":
					proc.sky_top_color = Color(0.42, 0.58, 0.72)
					proc.sky_horizon_color = Color(0.82, 0.89, 0.94)
					proc.ground_horizon_color = Color(0.72, 0.82, 0.88)
					proc.ground_bottom_color = Color(0.16, 0.30, 0.38)
					sun_rot = Vector3(-26.0, 15.0, 0.0)
					sun_col = Color(0.92, 0.96, 1.0)
					sun_energy = 1.65
					ambient_energy = 0.88
					exposure = 1.00
					fog_col = Color(0.78, 0.87, 0.92)
					fog_dens = 0.0022
					vol_dens = 0.0046
				_: # clear crystal Mediterranean coastal morning
					proc.sky_top_color = Color(0.10, 0.38, 0.78)
					proc.sky_horizon_color = Color(0.68, 0.88, 0.98)
					proc.ground_horizon_color = Color(0.55, 0.82, 0.92)
					proc.ground_bottom_color = Color(0.04, 0.24, 0.42)
					sun_rot = Vector3(-30.0, 26.0, 0.0)
					sun_col = Color(1.0, 0.96, 0.86)
					sun_energy = 2.65
					ambient_energy = 0.84
					exposure = 1.00
					fog_col = Color(0.64, 0.84, 0.96)
					fog_dens = 0.00075
					vol_dens = 0.0014
			sky.sky_material = proc

		"valley":
			# Real Poly Haven CC0 alpine nature HDRIs + tuned balanced mist for crisp golden sunbeams
			var hdri_path := "res://assets/imported/valley/hdris/kloofendal_43d_clear_2k.hdr"
			match weather:
				"morning_mist":
					hdri_path = "res://assets/imported/valley/hdris/kloofendal_misty_morning_2k.hdr"
					sun_rot = Vector3(-22.0, -28.0, 0.0)
					sun_col = Color(1.0, 0.86, 0.62)
					sun_energy = 2.75
					ambient_energy = 0.78
					exposure = 1.02
					fog_col = Color(0.86, 0.86, 0.78)
					fog_dens = 0.00095
					vol_dens = 0.0024
				"deep_mist":
					hdri_path = "res://assets/imported/valley/hdris/kloofendal_28d_misty_2k.hdr"
					sun_rot = Vector3(-28.0, 22.0, 0.0)
					sun_col = Color(0.86, 0.94, 0.95)
					sun_energy = 1.75
					ambient_energy = 0.84
					exposure = 1.00
					fog_col = Color(0.72, 0.82, 0.84)
					fog_dens = 0.0019
					vol_dens = 0.0044
				_: # clear
					hdri_path = "res://assets/imported/valley/hdris/kloofendal_43d_clear_2k.hdr"
					sun_rot = Vector3(-36.0, -34.0, 0.0)
					sun_col = Color(1.0, 0.96, 0.86)
					sun_energy = 2.65
					ambient_energy = 0.82
					exposure = 1.00
					fog_col = Color(0.68, 0.84, 0.88)
					fog_dens = 0.0007
					vol_dens = 0.0016
			if ResourceLoader.exists(hdri_path):
				var pmat := PanoramaSkyMaterial.new()
				pmat.panorama = load(hdri_path)
				pmat.energy_multiplier = 0.95
				sky.sky_material = pmat
			else:
				sky.sky_material = ProceduralSkyMaterial.new()

		"lunar":
			# Authentic deep-space cosmos SkyShader with starfield & Milky Way (zero trees/headlights!)
			var space_sh := load("res://assets/imported/shaders/deep_space_sky.gdshader")
			if space_sh:
				var sm := ShaderMaterial.new()
				sm.shader = space_sh
				if weather == "earthrise":
					sm.set_shader_parameter("horizon_color", Color(0.02, 0.04, 0.09))
					sm.set_shader_parameter("nebula_color", Color(0.14, 0.24, 0.44))
				elif weather == "lunar_twilight":
					sm.set_shader_parameter("horizon_color", Color(0.04, 0.03, 0.08))
					sm.set_shader_parameter("nebula_color", Color(0.22, 0.16, 0.36))
				else:
					sm.set_shader_parameter("horizon_color", Color(0.01, 0.015, 0.035))
					sm.set_shader_parameter("nebula_color", Color(0.08, 0.14, 0.28))
				sky.sky_material = sm
			sun_rot = Vector3(-18.0, 46.0, 0.0)
			sun_col = Color(0.88, 0.94, 1.0)
			sun_energy = 2.6
			ambient_energy = 0.34
			exposure = 1.06
			fog_col = Color(0.015, 0.024, 0.05)
			fog_dens = 0.00018
			vol_dens = 0.00025

	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient_energy
	env.tonemap_exposure = exposure
	env.fog_light_color = fog_col
	env.fog_density = fog_dens
	env.volumetric_fog_density = vol_dens
	env.volumetric_fog_albedo = fog_col.lerp(Color.WHITE, 0.35)

	_base_fog_color = fog_col
	_base_fog_density = fog_dens

	sun_light.rotation_degrees = sun_rot
	sun_light.light_color = sun_col
	sun_light.light_energy = sun_energy

	fill_light.rotation_degrees = Vector3(-55.0, sun_rot.y + 180.0, 0.0)
	fill_light.light_color = fog_col.lerp(Color(0.55, 0.72, 1.0), 0.3)
	fill_light.light_energy = 0.30 if theme != "lunar" else 0.22

	_apply_quality_tier()

func set_underwater(enabled: bool) -> void:
	_target_underwater = 1.0 if enabled else 0.0

func _process(delta: float) -> void:
	if absf(_underwater_blend - _target_underwater) > 0.002:
		_underwater_blend = lerpf(_underwater_blend, _target_underwater, clampf(delta * 3.2, 0.0, 1.0))
		var env := world_env.environment
		env.fog_light_color = _base_fog_color.lerp(Color(0.05, 0.56, 0.68), _underwater_blend)
		env.fog_density = lerpf(_base_fog_density, 0.016, _underwater_blend)
		env.volumetric_fog_albedo = Color(0.92, 0.96, 1.0).lerp(Color(0.22, 0.90, 0.95), _underwater_blend)

func _apply_quality_tier() -> void:
	if world_env == null or world_env.environment == null:
		return
	var q: int = int(SettingsManager.get_setting("graphics_quality", 2))
	var env := world_env.environment
	env.ssao_enabled = (q >= 1)
	env.ssr_enabled = (q >= 2)
	env.volumetric_fog_enabled = (q >= 1)
	env.glow_enabled = (q >= 1)
	if sun_light:
		sun_light.shadow_enabled = (q >= 1)
