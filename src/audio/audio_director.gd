extends Node
## Multi-layered spatial soundscape & visceral velocity-coupled 3-band wind audio engine.
## Responds dynamically to freefall acceleration, Shift dive surge, Paraglider canopy pop, and underwater submersion.

var _ambient_player: AudioStreamPlayer
var _wind_low_player: AudioStreamPlayer
var _wind_mid_player: AudioStreamPlayer
var _wind_high_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer

var _current_profile: String = ""
var _underwater_active: bool = false
var _smoothed_intensity: float = 0.0

const AUDIO_DIR := "res://assets/imported/audio/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ambient_player = _make_player("Ambient", -5.0)
	_wind_low_player = _make_player("Wind", -32.0)
	_wind_mid_player = _make_player("Wind", -44.0)
	_wind_high_player = _make_player("Wind", -55.0)
	_sfx_player = _make_player("SFX", -2.0)

func _make_player(bus_name: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = vol_db
	add_child(p)
	return p

func _load_ogg(filename: String, loop_flag: bool) -> AudioStream:
	var full := AUDIO_DIR.path_join(filename)
	if ResourceLoader.exists(full):
		var s = load(full)
		if s is AudioStreamOggVorbis:
			s.loop = loop_flag
			return s
		if s is AudioStream:
			return s
	return null

func start_world_audio(profile: String) -> void:
	stop_world_audio()
	_current_profile = profile
	set_underwater(false)

	match profile:
		"coastal_layers", "bridge_river_layers":
			_ambient_player.stream = _load_ogg("ocean_waves_ambient.ogg", true)
		"forest_layers":
			_ambient_player.stream = _load_ogg("forest_birds_ambient.ogg", true)
		_:
			_ambient_player.stream = _load_ogg("wind_soft_loop.ogg", true)

	if _ambient_player.stream:
		_ambient_player.volume_db = -12.0 if profile in ["lunar_layers", "aurora_layers"] else -5.0
		_ambient_player.pitch_scale = 0.65 if profile == "lunar_layers" else 1.0
		_ambient_player.play()

	var soft_wind := _load_ogg("wind_soft_loop.ogg", true)
	var heavy_wind := _load_ogg("wind_gusts_heavy.ogg", true)
	if soft_wind == null:
		soft_wind = heavy_wind
	if heavy_wind == null:
		heavy_wind = soft_wind

	if soft_wind:
		_wind_low_player.stream = soft_wind
		_wind_low_player.pitch_scale = 0.72
		_wind_low_player.volume_db = -30.0
		_wind_low_player.play()

		_wind_mid_player.stream = soft_wind
		_wind_mid_player.pitch_scale = 1.05
		_wind_mid_player.volume_db = -46.0
		_wind_mid_player.play()

	if heavy_wind:
		_wind_high_player.stream = heavy_wind
		_wind_high_player.pitch_scale = 1.24
		_wind_high_player.volume_db = -58.0
		_wind_high_player.play()

func stop_world_audio() -> void:
	for p in [_ambient_player, _wind_low_player, _wind_mid_player, _wind_high_player, _sfx_player]:
		if p and p.playing:
			p.stop()
	set_underwater(false)

func update_flight_intensity(normalized_intensity: float, paraglider_open: bool, delta: float) -> void:
	_smoothed_intensity = lerpf(_smoothed_intensity, clampf(normalized_intensity, 0.0, 1.0), 1.0 - exp(-5.0 * delta))
	var high_freq_muted := bool(SettingsManager.get_setting("disable_high_freq_audio", false))
	var lunar_damp := 0.30 if _current_profile == "lunar_layers" else 1.0
	var glider_damp := 0.52 if paraglider_open else 1.0
	var uw_damp := 0.12 if _underwater_active else 1.0
	var k := _smoothed_intensity * lunar_damp * glider_damp * uw_damp

	var low_lin := clampf(0.06 + k * 0.78, 0.001, 0.95)
	var mid_lin := clampf(maxf(0.0, k - 0.14) * 1.05, 0.001, 0.92)
	var high_lin := 0.001 if high_freq_muted else clampf(maxf(0.0, k - 0.36) * 1.25, 0.001, 0.88)

	_wind_low_player.volume_db = linear_to_db(low_lin)
	_wind_low_player.pitch_scale = lerpf(0.68, 0.96, k)
	_wind_mid_player.volume_db = linear_to_db(mid_lin)
	_wind_mid_player.pitch_scale = lerpf(0.95, 1.38, k)
	_wind_high_player.volume_db = linear_to_db(high_lin)
	_wind_high_player.pitch_scale = lerpf(1.08, 1.48, k)

func play_depart_whoosh() -> void:
	var s := _load_ogg("chime_portal.ogg", false)
	if s:
		_sfx_player.stream = s
		_sfx_player.pitch_scale = 1.10
		_sfx_player.volume_db = -5.0
		_sfx_player.play()

func play_paraglider_open(deployed: bool) -> void:
	var s := _load_ogg("wind_gusts_heavy.ogg" if deployed else "chime_portal.ogg", false)
	if s:
		_sfx_player.stream = s
		_sfx_player.pitch_scale = 1.35 if deployed else 0.85
		_sfx_player.volume_db = -3.0
		_sfx_player.play()

func play_reveal_chime() -> void:
	var s := _load_ogg("chime_portal.ogg", false)
	if s:
		_sfx_player.stream = s
		_sfx_player.pitch_scale = 0.94
		_sfx_player.volume_db = -4.0
		_sfx_player.play()

func play_capture_effect(capture_type: String) -> void:
	var fname := "water_splash_big.ogg" if capture_type == "protected_water_portal" else "chime_portal.ogg"
	var s := _load_ogg(fname, false)
	if s:
		_sfx_player.stream = s
		_sfx_player.pitch_scale = 0.96 if capture_type == "protected_water_portal" else 1.12
		_sfx_player.volume_db = -2.0
		_sfx_player.play()

func set_underwater(enabled: bool) -> void:
	if _underwater_active == enabled:
		return
	_underwater_active = enabled
	var bus_idx := AudioServer.get_bus_index("Ambient")
	if bus_idx != -1 and AudioServer.get_bus_effect_count(bus_idx) > 0:
		AudioServer.set_bus_effect_enabled(bus_idx, 0, enabled)
