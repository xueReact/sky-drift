class_name EnvironmentSystem
extends Node3D
## Independent Photorealistic Environment, Atmosphere & Lighting System (V3.0 Flagship Architecture).
## Drives Poly Haven CC0 pure-sky HDRIs (Morning Clear / Golden Sunset / Starlit Night),
## 4-split soft directional shadows, SSIL/SSAO/SSR, ACES Filmic tonemapping, realistic marine horizon haze,
## and continuous above-water <-> underwater atmospheric lighting transitions.

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var sky_fill_light: DirectionalLight3D

var current_weather: String = "clear"
var current_sun_dir: Vector3 = Vector3(-0.42, 0.55, -0.72)
var current_sky_horizon: Color = Color(0.66, 0.84, 0.96)

var _base_fog_color: Color = Color(0.66, 0.84, 0.96)
var _base_fog_density: float = 0.00048
var _base_vol_density: float = 0.0010
var _base_vol_albedo: Color = Color(0.92, 0.96, 1.0)
var _base_exposure: float = 1.04
var _underwater_blend: float = 0.0
var _target_underwater: float = 0.0

func _ready() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "FlagshipWorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.36
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.20
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 1.15
	env.ssil_enabled = true
	env.ssil_intensity = 0.65
	env.ssr_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.62
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0010
	env.volumetric_fog_anisotropy = 0.58
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "CoastalSunLight"
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 580.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_blur = 1.4
	add_child(sun_light)

	sky_fill_light = DirectionalLight3D.new()
	sky_fill_light.name = "MarineSkyBounce"
	sky_fill_light.shadow_enabled = false
	add_child(sky_fill_light)

	SettingsManager.settings_changed.connect(_apply_quality_tier)
	_apply_quality_tier()

func _make_hdri_sky(path: String, energy: float = 1.08) -> Sky:
	var sky := Sky.new()
	if path != "" and ResourceLoader.exists(path):
		var pmat := PanoramaSkyMaterial.new()
		pmat.panorama = load(path)
		pmat.energy_multiplier = energy
		sky.sky_material = pmat
	else:
		sky.sky_material = ProceduralSkyMaterial.new()
	return sky

func _make_star_sky() -> Sky:
	var sky := Sky.new()
	var sh := load("res://assets/imported/shaders/deep_space_sky.gdshader")
	if sh:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("zenith_color", Color(0.012, 0.024, 0.06))
		sm.set_shader_parameter("horizon_color", Color(0.04, 0.10, 0.19))
		sm.set_shader_parameter("nebula_color", Color(0.10, 0.24, 0.44))
		sky.sky_material = sm
	return sky

func configure_cove_weather(weather: String) -> void:
	current_weather = weather
	var env := world_env.environment
	var sky: Sky
	var sun_rot := Vector3(-34.0, 28.0, 0.0)
	var sun_col := Color(1.0, 0.96, 0.88)
	var sun_energy := 2.75
	var ambient_energy := 0.88
	var fill_col := Color(0.55, 0.80, 0.96)
	var fill_energy := 0.34

	match weather:
		"sunset":
			sky = _make_hdri_sky("res://assets/imported/shared/hdris/belfast_sunset_puresky_2k.hdr", 1.15)
			sun_rot = Vector3(-13.0, -34.0, 0.0)
			sun_col = Color(1.0, 0.68, 0.42)
			sun_energy = 2.85
			ambient_energy = 0.78
			_base_exposure = 1.06
			_base_fog_color = Color(0.92, 0.66, 0.54)
			_base_fog_density = 0.00062
			_base_vol_density = 0.0014
			fill_col = Color(0.68, 0.56, 0.78)
			fill_energy = 0.36
		"night":
			sky = _make_star_sky()
			sun_rot = Vector3(-34.0, 22.0, 0.0)
			sun_col = Color(0.68, 0.84, 1.0)
			sun_energy = 1.12
			ambient_energy = 0.46
			_base_exposure = 1.14
			_base_fog_color = Color(0.05, 0.11, 0.21)
			_base_fog_density = 0.00058
			_base_vol_density = 0.0012
			fill_col = Color(0.24, 0.44, 0.72)
			fill_energy = 0.28
		_: # clear crisp Mediterranean coastal morning
			sky = _make_hdri_sky("res://assets/imported/shared/hdris/pizzo_pernice_puresky_2k.hdr", 1.10)
			sun_rot = Vector3(-34.0, 30.0, 0.0)
			sun_col = Color(1.0, 0.97, 0.89)
			sun_energy = 2.75
			ambient_energy = 0.88
			_base_exposure = 1.02
			_base_fog_color = Color(0.66, 0.85, 0.97)
			_base_fog_density = 0.00046
			_base_vol_density = 0.00095
			fill_col = Color(0.42, 0.80, 0.92)
			fill_energy = 0.36

	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient_energy
	env.tonemap_exposure = _base_exposure
	env.fog_light_color = _base_fog_color
	env.fog_density = _base_fog_density
	env.volumetric_fog_density = _base_vol_density
	_base_vol_albedo = _base_fog_color.lerp(Color.WHITE, 0.35)
	env.volumetric_fog_albedo = _base_vol_albedo
	current_sky_horizon = _base_fog_color

	sun_light.rotation_degrees = sun_rot
	sun_light.light_color = sun_col
	sun_light.light_energy = sun_energy
	current_sun_dir = -sun_light.global_transform.basis.z

	sky_fill_light.rotation_degrees = Vector3(-50.0, sun_rot.y + 180.0, 0.0)
	sky_fill_light.light_color = fill_col
	sky_fill_light.light_energy = fill_energy

	_apply_quality_tier()

func set_underwater(enabled: bool) -> void:
	_target_underwater = 1.0 if enabled else 0.0

func _process(delta: float) -> void:
	if absf(_underwater_blend - _target_underwater) > 0.0015:
		_underwater_blend = lerpf(_underwater_blend, _target_underwater, 1.0 - exp(-5.5 * delta))
		var env := world_env.environment
		var uw_fog := Color(0.025, 0.42, 0.56) if current_weather != "night" else Color(0.015, 0.16, 0.28)
		env.fog_light_color = _base_fog_color.lerp(uw_fog, _underwater_blend)
		env.fog_density = lerpf(_base_fog_density, 0.022, _underwater_blend)
		env.volumetric_fog_density = lerpf(_base_vol_density, 0.018, _underwater_blend)
		env.volumetric_fog_albedo = _base_vol_albedo.lerp(Color(0.14, 0.80, 0.88), _underwater_blend)
		env.tonemap_exposure = lerpf(_base_exposure, _base_exposure * 0.94, _underwater_blend)

func _apply_quality_tier() -> void:
	if world_env == null or world_env.environment == null:
		return
	var q: int = int(SettingsManager.get_setting("graphics_quality", 2))
	var env := world_env.environment
	env.ssao_enabled = (q >= 1)
	env.ssil_enabled = (q >= 2)
	env.ssr_enabled = (q >= 2)
	env.volumetric_fog_enabled = (q >= 1)
	env.glow_enabled = (q >= 1)
	if sun_light:
		sun_light.shadow_enabled = (q >= 1)
