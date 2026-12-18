class_name EnvironmentController
extends Node3D
## Drives photorealistic Poly Haven pure-sky HDRIs, deep-space starfields, dynamic Day/Sunset/Night/Aurora lighting,
## crisp volumetric haze, ACES Filmic tonemapping, and crystal underwater color transition.

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var fill_light: DirectionalLight3D

var _theme: String = "ocean"
var _weather: String = "clear"
var _underwater_blend: float = 0.0
var _target_underwater: float = 0.0
var _base_fog_color: Color = Color(0.64, 0.82, 0.95)
var _base_fog_density: float = 0.0007

func _ready() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.55
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0018
	env.volumetric_fog_albedo = Color(0.92, 0.96, 1.0)
	env.volumetric_fog_anisotropy = 0.55
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 520.0
	sun_light.directional_shadow_blend_splits = true
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFillLight"
	fill_light.shadow_enabled = false
	fill_light.light_energy = 0.25
	add_child(fill_light)

	SettingsManager.settings_changed.connect(_apply_quality_tier)
	_apply_quality_tier()

func _make_hdri_sky(path: String, energy: float = 1.05) -> Sky:
	var sky := Sky.new()
	if path != "" and ResourceLoader.exists(path):
		var pmat := PanoramaSkyMaterial.new()
		pmat.panorama = load(path)
		pmat.energy_multiplier = energy
		sky.sky_material = pmat
	else:
		sky.sky_material = ProceduralSkyMaterial.new()
	return sky

func _make_space_sky(zenith: Color, horizon: Color, nebula: Color) -> Sky:
	var sky := Sky.new()
	var sh := load("res://assets/imported/shaders/deep_space_sky.gdshader")
	if sh:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("zenith_color", zenith)
		sm.set_shader_parameter("horizon_color", horizon)
		sm.set_shader_parameter("nebula_color", nebula)
		sky.sky_material = sm
	return sky

func configure(theme: String, weather: String) -> void:
	_theme = theme
	_weather = weather
	var env := world_env.environment

	var sky := Sky.new()
	var sun_rot := Vector3(-32.0, 28.0, 0.0)
	var sun_col := Color(1.0, 0.96, 0.88)
	var sun_energy := 2.45
	var ambient_energy := 0.80
	var exposure := 1.04
	var fog_col := Color(0.62, 0.82, 0.96)
	var fog_dens := 0.00065
	var vol_dens := 0.0014

	match theme:
		"city":
			match weather:
				"night":
					sky = _make_space_sky(Color(0.01, 0.02, 0.05), Color(0.05, 0.09, 0.18), Color(0.14, 0.26, 0.48))
					sun_rot = Vector3(-42.0, 25.0, 0.0)
					sun_col = Color(0.55, 0.78, 1.0)
					sun_energy = 0.85
					ambient_energy = 0.42
					exposure = 1.12
					fog_col = Color(0.06, 0.10, 0.20)
					fog_dens = 0.0012
					vol_dens = 0.0026
				"sunset":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/belfast_sunset_puresky_2k.hdr", 1.15)
					sun_rot = Vector3(-12.0, -34.0, 0.0)
					sun_col = Color(1.0, 0.64, 0.36)
					sun_energy = 2.75
					ambient_energy = 0.78
					exposure = 1.06
					fog_col = Color(0.92, 0.58, 0.46)
					fog_dens = 0.00095
					vol_dens = 0.0024
				_: # day
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/drakensberg_solitary_mountain_puresky_2k.hdr", 1.08)
					sun_rot = Vector3(-38.0, 32.0, 0.0)
					sun_col = Color(1.0, 0.97, 0.90)
					sun_energy = 2.65
					ambient_energy = 0.88
					exposure = 1.02
					fog_col = Color(0.66, 0.84, 0.98)
					fog_dens = 0.00065
					vol_dens = 0.0014

		"bridge":
			match weather:
				"night":
					sky = _make_space_sky(Color(0.01, 0.02, 0.06), Color(0.04, 0.08, 0.16), Color(0.12, 0.22, 0.42))
					sun_rot = Vector3(-35.0, -28.0, 0.0)
					sun_col = Color(0.68, 0.84, 1.0)
					sun_energy = 0.95
					ambient_energy = 0.46
					exposure = 1.12
					fog_col = Color(0.06, 0.11, 0.22)
					fog_dens = 0.00085
					vol_dens = 0.0018
				"sunset":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/belfast_sunset_puresky_2k.hdr", 1.15)
					sun_rot = Vector3(-11.0, -40.0, 0.0)
					sun_col = Color(1.0, 0.66, 0.38)
					sun_energy = 2.8
					ambient_energy = 0.78
					exposure = 1.06
					fog_col = Color(0.94, 0.64, 0.48)
					fog_dens = 0.0008
					vol_dens = 0.0022
				_: # day
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/pizzo_pernice_puresky_2k.hdr", 1.08)
					sun_rot = Vector3(-34.0, 26.0, 0.0)
					sun_col = Color(1.0, 0.96, 0.86)
					sun_energy = 2.65
					ambient_energy = 0.86
					exposure = 1.02
					fog_col = Color(0.64, 0.84, 0.96)
					fog_dens = 0.00055
					vol_dens = 0.0012

		"sky_isles":
			match weather:
				"twilight":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/evening_road_01_puresky_2k.hdr", 1.15)
					sun_rot = Vector3(-14.0, 42.0, 0.0)
					sun_col = Color(1.0, 0.62, 0.56)
					sun_energy = 2.4
					ambient_energy = 0.75
					exposure = 1.08
					fog_col = Color(0.88, 0.60, 0.68)
					fog_dens = 0.00075
					vol_dens = 0.0022
				"clear":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/drakensberg_solitary_mountain_puresky_2k.hdr", 1.1)
					sun_rot = Vector3(-36.0, 28.0, 0.0)
					sun_col = Color(1.0, 0.97, 0.88)
					sun_energy = 2.6
					ambient_energy = 0.88
					exposure = 1.02
					fog_col = Color(0.68, 0.86, 0.98)
					fog_dens = 0.00055
					vol_dens = 0.0014
				_: # dawn (golden rose clouds)
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/belfast_sunset_puresky_2k.hdr", 1.15)
					sun_rot = Vector3(-16.0, -32.0, 0.0)
					sun_col = Color(1.0, 0.78, 0.52)
					sun_energy = 2.65
					ambient_energy = 0.82
					exposure = 1.06
					fog_col = Color(0.95, 0.76, 0.66)
					fog_dens = 0.00070
					vol_dens = 0.0020

		"aurora":
			match weather:
				"dawn":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/evening_road_01_puresky_2k.hdr", 1.0)
					sun_rot = Vector3(-10.0, 30.0, 0.0)
					sun_col = Color(0.98, 0.72, 0.84)
					sun_energy = 1.85
					ambient_energy = 0.72
					exposure = 1.06
					fog_col = Color(0.56, 0.58, 0.78)
					fog_dens = 0.00070
					vol_dens = 0.0016
				"violet":
					sky = _make_space_sky(Color(0.02, 0.01, 0.06), Color(0.08, 0.05, 0.18), Color(0.32, 0.14, 0.56))
					sun_rot = Vector3(-28.0, -35.0, 0.0)
					sun_col = Color(0.76, 0.62, 1.0)
					sun_energy = 1.15
					ambient_energy = 0.52
					exposure = 1.14
					fog_col = Color(0.10, 0.08, 0.22)
					fog_dens = 0.00065
					vol_dens = 0.0014
				_: # aurora (emerald polar night)
					sky = _make_space_sky(Color(0.01, 0.03, 0.06), Color(0.03, 0.12, 0.16), Color(0.08, 0.36, 0.32))
					sun_rot = Vector3(-26.0, 32.0, 0.0)
					sun_col = Color(0.56, 0.96, 0.88)
					sun_energy = 1.2
					ambient_energy = 0.54
					exposure = 1.15
					fog_col = Color(0.05, 0.16, 0.22)
					fog_dens = 0.00060
					vol_dens = 0.0014

		"ocean":
			match weather:
				"sunset":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/belfast_sunset_puresky_2k.hdr", 1.15)
					sun_rot = Vector3(-13.0, -34.0, 0.0)
					sun_col = Color(1.0, 0.66, 0.40)
					sun_energy = 2.7
					ambient_energy = 0.78
					exposure = 1.06
					fog_col = Color(0.92, 0.66, 0.54)
					fog_dens = 0.00085
					vol_dens = 0.0020
				"night":
					sky = _make_space_sky(Color(0.01, 0.02, 0.05), Color(0.04, 0.09, 0.16), Color(0.12, 0.24, 0.42))
					sun_rot = Vector3(-34.0, 22.0, 0.0)
					sun_col = Color(0.68, 0.84, 1.0)
					sun_energy = 1.0
					ambient_energy = 0.42
					exposure = 1.12
					fog_col = Color(0.05, 0.10, 0.20)
					fog_dens = 0.00075
					vol_dens = 0.0015
				_: # clear
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/pizzo_pernice_puresky_2k.hdr", 1.1)
					sun_rot = Vector3(-32.0, 28.0, 0.0)
					sun_col = Color(1.0, 0.96, 0.86)
					sun_energy = 2.65
					ambient_energy = 0.86
					exposure = 1.02
					fog_col = Color(0.64, 0.84, 0.96)
					fog_dens = 0.00060
					vol_dens = 0.0012

		"valley":
			match weather:
				"sunset":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/belfast_sunset_puresky_2k.hdr", 1.1)
					sun_rot = Vector3(-16.0, -28.0, 0.0)
					sun_col = Color(1.0, 0.72, 0.46)
					sun_energy = 2.65
					ambient_energy = 0.78
					exposure = 1.05
					fog_col = Color(0.88, 0.74, 0.62)
					fog_dens = 0.00075
					vol_dens = 0.0018
				"morning_mist":
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/evening_road_01_puresky_2k.hdr", 1.05)
					sun_rot = Vector3(-22.0, -26.0, 0.0)
					sun_col = Color(1.0, 0.88, 0.66)
					sun_energy = 2.45
					ambient_energy = 0.82
					exposure = 1.04
					fog_col = Color(0.82, 0.86, 0.80)
					fog_dens = 0.00105
					vol_dens = 0.0024
				_: # clear
					sky = _make_hdri_sky("res://assets/imported/shared/hdris/drakensberg_solitary_mountain_puresky_2k.hdr", 1.08)
					sun_rot = Vector3(-36.0, -34.0, 0.0)
					sun_col = Color(1.0, 0.96, 0.86)
					sun_energy = 2.65
					ambient_energy = 0.85
					exposure = 1.02
					fog_col = Color(0.66, 0.84, 0.88)
					fog_dens = 0.00055
					vol_dens = 0.0012

		"lunar":
			var hor := Color(0.02, 0.04, 0.09) if weather == "earthrise" else (Color(0.04, 0.02, 0.08) if weather == "lunar_twilight" else Color(0.01, 0.015, 0.035))
			var neb := Color(0.14, 0.24, 0.44) if weather == "earthrise" else (Color(0.24, 0.14, 0.40) if weather == "lunar_twilight" else Color(0.08, 0.14, 0.28))
			sky = _make_space_sky(Color(0.006, 0.01, 0.025), hor, neb)
			sun_rot = Vector3(-18.0, 46.0, 0.0)
			sun_col = Color(0.88, 0.94, 1.0)
			sun_energy = 2.6
			ambient_energy = 0.34
			exposure = 1.06
			fog_col = Color(0.015, 0.024, 0.05)
			fog_dens = 0.00014
			vol_dens = 0.00020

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
	fill_light.light_energy = 0.32 if theme != "lunar" else 0.22

	_apply_quality_tier()

func set_underwater(enabled: bool) -> void:
	_target_underwater = 1.0 if enabled else 0.0

func _process(delta: float) -> void:
	if absf(_underwater_blend - _target_underwater) > 0.002:
		_underwater_blend = lerpf(_underwater_blend, _target_underwater, 1.0 - exp(-4.5 * delta))
		var env := world_env.environment
		env.fog_light_color = _base_fog_color.lerp(Color(0.04, 0.56, 0.72), _underwater_blend)
		env.fog_density = lerpf(_base_fog_density, 0.014, _underwater_blend)
		env.volumetric_fog_albedo = Color(0.92, 0.96, 1.0).lerp(Color(0.22, 0.90, 0.96), _underwater_blend)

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
