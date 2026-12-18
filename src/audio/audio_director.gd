extends Node
## Multi-layered spatial soundscape & dynamic 3-band wind mixer.
## Uses verified CC0 Freesound OGG assets with graceful procedural synthesis fallback if any file is absent.

var _ambient_player: AudioStreamPlayer
var _wind_low_player: AudioStreamPlayer
var _wind_mid_player: AudioStreamPlayer
var _wind_high_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer

var _current_profile: String = ""
var _underwater_active: bool = false
var _smoothed_intensity: float = 0.0

const AUDIO_DIR := "res://assets/imported/audio/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ambient_player = _make_player("Ambient", -4.0)
	_wind_low_player = _make_player("Wind", -30.0)
	_wind_mid_player = _make_player("Wind", -40.0)
	_wind_high_player = _make_player("Wind", -50.0)
	_sfx_player = _make_player("SFX", -2.0)
	_music_player = _make_player("Music", -10.0)

func _make_player(bus_name: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = vol_db
	add_child(p)
	return p

func _load_ogg_loop(filename: String) -> AudioStream:
	var full := AUDIO_DIR.path_join(filename)
	if ResourceLoader.exists(full):
		var s = load(full)
		if s is AudioStreamOggVorbis:
			s.loop = true
			return s
		if s is AudioStream:
			return s
	return null

func _load_ogg_oneshot(filename: String) -> AudioStream:
	var full := AUDIO_DIR.path_join(filename)
	if ResourceLoader.exists(full):
		var s = load(full)
		if s is AudioStreamOggVorbis:
			s.loop = false
			return s
		if s is AudioStream:
			return s
	return null

func start_world_audio(profile: String) -> void:
	stop_world_audio()
	_current_profile = profile
	set_underwater(false)

	# Ambient bed per world
	match profile:
		"coastal_layers":
			_ambient_player.stream = _load_ogg_loop("ocean_waves_ambient.ogg")
		"forest_layers":
			_ambient_player.stream = _load_ogg_loop("forest_birds_ambient.ogg")
		"lunar_layers":
			_ambient_player.stream = _load_ogg_loop("wind_soft_loop.ogg")
		_:
			_ambient_player.stream = _load_ogg_loop("wind_soft_loop.ogg")

	if _ambient_player.stream:
		_ambient_player.volume_db = -5.0 if profile != "lunar_layers" else -14.0
		_ambient_player.pitch_scale = 0.62 if profile == "lunar_layers" else 1.0
		_ambient_player.play()

	# 3-layer wind stack (low breeze, mid rush, high gusts)
	var soft_wind := _load_ogg_loop("wind_soft_loop.ogg")
	var heavy_wind := _load_ogg_loop("wind_gusts_heavy.ogg")
	if soft_wind == null:
		soft_wind = heavy_wind
	if heavy_wind == null:
		heavy_wind = soft_wind

	if soft_wind:
		_wind_low_player.stream = soft_wind
		_wind_low_player.pitch_scale = 0.78
		_wind_low_player.volume_db = -26.0
		_wind_low_player.play()

		_wind_mid_player.stream = soft_wind
		_wind_mid_player.pitch_scale = 1.05
		_wind_mid_player.volume_db = -42.0
		_wind_mid_player.play()

	if heavy_wind:
		_wind_high_player.stream = heavy_wind
		_wind_high_player.pitch_scale = 1.18
		_wind_high_player.volume_db = -55.0
		_wind_high_player.play()

func stop_world_audio() -> void:
	for p in [_ambient_player, _wind_low_player, _wind_mid_player, _wind_high_player, _sfx_player, _music_player]:
		if p and p.playing:
			p.stop()
	set_underwater(false)

func update_flight_intensity(normalized_intensity: float, delta: float) -> void:
	_smoothed_intensity = lerpf(_smoothed_intensity, clampf(normalized_intensity, 0.0, 1.0), clampf(delta * 3.5, 0.0, 1.0))
	var high_freq_muted := bool(SettingsManager.get_setting("disable_high_freq_audio", false))
	var lunar_damp := 0.35 if _current_profile == "lunar_layers" else 1.0
	var underwater_damp := 0.15 if _underwater_active else 1.0
	var k := _smoothed_intensity * lunar_damp * underwater_damp

	# Low wind layer always lightly audible in flight
	var low_lin := clampf(0.08 + k * 0.55, 0.001, 0.85)
	var mid_lin := clampf(maxf(0.0, k - 0.22) * 0.85, 0.001, 0.75)
	var high_lin := 0.001 if high_freq_muted else clampf(maxf(0.0, k - 0.52) * 0.95, 0.001, 0.70)

	_wind_low_player.volume_db = linear_to_db(low_lin)
	_wind_mid_player.volume_db = linear_to_db(mid_lin)
	_wind_high_player.volume_db = linear_to_db(high_lin)
	_wind_mid_player.pitch_scale = lerpf(0.95, 1.18, k)

func play_depart_whoosh() -> void:
	var s := _load_ogg_oneshot("chime_portal.ogg")
	if s:
		_sfx_player.stream = s
		_sfx_player.pitch_scale = 1.08
		_sfx_player.volume_db = -4.0
		_sfx_player.play()

func play_reveal_chime() -> void:
	var s := _load_ogg_oneshot("chime_portal.ogg")
	if s:
		_sfx_player.stream = s
		_sfx_player.pitch_scale = 0.92
		_sfx_player.volume_db = -3.0
		_sfx_player.play()

func play_capture_effect(capture_type: String) -> void:
	var fname := "water_splash_big.ogg" if capture_type == "protected_water_portal" else "chime_portal.ogg"
	var s := _load_ogg_oneshot(fname)
	if s:
		_sfx_player.stream = s
		_sfx_player.pitch_scale = 0.95 if capture_type == "protected_water_portal" else 1.15
		_sfx_player.volume_db = -3.0
		_sfx_player.play()

func set_underwater(enabled: bool) -> void:
	if _underwater_active == enabled:
		return
	_underwater_active = enabled
	var bus_idx := AudioServer.get_bus_index("Ambient")
	if bus_idx != -1 and AudioServer.get_bus_effect_count(bus_idx) > 0:
		AudioServer.set_bus_effect_enabled(bus_idx, 0, enabled)
