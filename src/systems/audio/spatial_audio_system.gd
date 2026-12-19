class_name SpatialAudioSystem
extends Node3D
## Independent 3D Spatial & Velocity-Coupled Audio System (V3.0 Flagship Architecture).
## Replaces flat 2D ambient-only audio with:
## 1. Real world-anchored AudioStreamPlayer3D emitters (crashing rocky shores, cliff seagulls,
##    pier lapping water, anchored tall ship surf, and overhead paraglider canopy fabric flutter!)
## 2. Smooth 3-band velocity-coupled wind rush (low rumble / mid rush / high air whistle)
## 3. Dedicated underwater acoustic realm (water_submerge.ogg plunge + underwater_ambience.ogg + low-pass muffle!)

const AUDIO_DIR := "res://assets/imported/audio/"

var _spatial_emitters: Array[AudioStreamPlayer3D] = []
var _canopy_flap_player: AudioStreamPlayer3D
var _underwater_loop: AudioStreamPlayer
var _plunge_sfx: AudioStreamPlayer
var _wind_low: AudioStreamPlayer
var _wind_mid: AudioStreamPlayer
var _wind_high: AudioStreamPlayer

var _underwater_blend: float = 0.0
var _smooth_air: float = 0.0
var _initialized: bool = false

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

func setup_cove_soundscape(canopy_parent: Node3D) -> void:
	if _initialized:
		return
	_initialized = true
	# Ensure legacy 2D AudioDirector isn't doubling up with our spatial cove audio
	AudioDirector.stop_world_audio()

	# 1. World-anchored 3D spatial sound emitters across Glass Cove!
	_add_spatial_emitter("WestShoreSurf", "ocean_waves_ambient.ogg", Vector3(-68.0, 2.0, -78.0), -2.0, 240.0, 1.0)
	_add_spatial_emitter("EastShoreSurf", "ocean_waves_ambient.ogg", Vector3(74.0, 2.0, -72.0), -2.5, 240.0, 0.94)
	_add_spatial_emitter("NorthLagoonSurf", "ocean_waves_ambient.ogg", Vector3(0.0, 2.0, -150.0), -3.5, 260.0, 1.05)
	_add_spatial_emitter("CliffSeagulls", "coastal_seagulls.ogg", Vector3(8.0, 114.0, 74.0), -5.0, 190.0, 1.0)
	_add_spatial_emitter("ShipHullSurf", "ocean_waves_ambient.ogg", Vector3(32.0, 3.0, -68.0), -6.0, 140.0, 1.12)

	# 2. Overhead 3D Paraglider Canopy Fabric Flutter attached directly to glider pivot!
	_canopy_flap_player = AudioStreamPlayer3D.new()
	_canopy_flap_player.name = "ParagliderCanopyFlutter"
	_canopy_flap_player.bus = "Wind"
	_canopy_flap_player.position = Vector3(0.0, 4.2, 0.0)
	_canopy_flap_player.max_distance = 40.0
	_canopy_flap_player.volume_db = -60.0
	var flap_s := _load_ogg("paraglider_flap.ogg", true)
	if flap_s:
		_canopy_flap_player.stream = flap_s
	if canopy_parent:
		canopy_parent.add_child(_canopy_flap_player)
	else:
		add_child(_canopy_flap_player)

	# 3. Dedicated Underwater Ambience & Surface Plunge SFX
	_underwater_loop = _make_2d("Ambient", -60.0)
	_underwater_loop.stream = _load_ogg("underwater_ambience.ogg", true)
	if _underwater_loop.stream:
		_underwater_loop.play()

	_plunge_sfx = _make_2d("SFX", -2.0)

	# 4. Velocity-driven 3-band freefall wind layers
	var soft_w := _load_ogg("wind_soft_loop.ogg", true)
	var heavy_w := _load_ogg("wind_gusts_heavy.ogg", true)
	_wind_low = _make_2d("Wind", -40.0)
	_wind_mid = _make_2d("Wind", -55.0)
	_wind_high = _make_2d("Wind", -65.0)
	if soft_w:
		_wind_low.stream = soft_w
		_wind_low.play()
		_wind_mid.stream = soft_w
		_wind_mid.play()
	if heavy_w:
		_wind_high.stream = heavy_w
		_wind_high.play()

func _add_spatial_emitter(ename: String, filename: String, pos: Vector3, vol_db: float, max_dist: float, pitch: float) -> void:
	var s := _load_ogg(filename, true)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.name = ename
	p.bus = "Ambient"
	p.stream = s
	p.position = pos
	p.volume_db = vol_db
	p.unit_size = 24.0
	p.max_distance = max_dist
	p.pitch_scale = pitch
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(p)
	p.play()
	_spatial_emitters.append(p)

func _make_2d(bus_name: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = vol_db
	add_child(p)
	return p

func play_water_crossing(entered_water: bool) -> void:
	if _plunge_sfx == null:
		return
	var fname := "water_submerge.ogg" if entered_water else "water_splash_big.ogg"
	var s := _load_ogg(fname, false)
	if s == null:
		s = _load_ogg("water_splash_big.ogg", false)
	if s:
		_plunge_sfx.stream = s
		_plunge_sfx.pitch_scale = 0.96 if entered_water else 1.15
		_plunge_sfx.volume_db = -1.5 if entered_water else -5.5
		_plunge_sfx.play()

func play_paraglider_deploy(deployed: bool) -> void:
	if _plunge_sfx == null:
		return
	var s := _load_ogg("paraglider_flap.ogg" if deployed else "wind_soft_loop.ogg", false)
	if s:
		_plunge_sfx.stream = s
		_plunge_sfx.pitch_scale = 1.18 if deployed else 0.82
		_plunge_sfx.volume_db = -3.0
		_plunge_sfx.play()

func play_subtle_chime() -> void:
	AudioDirector.play_reveal_chime()

func update_audio(delta: float, motion: MotionSystem) -> void:
	if not _initialized:
		return
	var target_uw := 1.0 if motion.is_underwater else 0.0
	_underwater_blend = lerpf(_underwater_blend, target_uw, 1.0 - exp(-6.5 * delta))
	_smooth_air = lerpf(_smooth_air, motion.normalized_air_intensity, 1.0 - exp(-5.5 * delta))

	# Enable low-pass aquatic filter on Ambient bus when submerged
	var amb_idx := AudioServer.get_bus_index("Ambient")
	if amb_idx != -1 and AudioServer.get_bus_effect_count(amb_idx) > 0:
		AudioServer.set_bus_effect_enabled(amb_idx, 0, motion.is_underwater)

	# Crossfade dedicated underwater lagoon ambience vs surface spatial emitters
	if _underwater_loop and _underwater_loop.stream:
		var uw_lin := clampf(_underwater_blend * 0.78, 0.0005, 0.85)
		_underwater_loop.volume_db = linear_to_db(uw_lin)

	# Velocity-coupled 3-band freefall wind mix (fades smoothly to near silence underwater)
	var high_muted := bool(SettingsManager.get_setting("disable_high_freq_audio", false))
	var air_k := _smooth_air * (0.55 if motion.paraglider_open else 1.0) * (1.0 - _underwater_blend * 0.92)
	if _wind_low:
		_wind_low.volume_db = linear_to_db(clampf(0.04 + air_k * 0.72, 0.0005, 0.92))
		_wind_low.pitch_scale = lerpf(0.70, 0.98, air_k)
	if _wind_mid:
		_wind_mid.volume_db = linear_to_db(clampf(maxf(0.0, air_k - 0.14) * 0.96, 0.0005, 0.88))
		_wind_mid.pitch_scale = lerpf(0.95, 1.36, air_k)
	if _wind_high:
		var h_lin := 0.0005 if high_muted else clampf(maxf(0.0, air_k - 0.34) * 1.18, 0.0005, 0.82)
		_wind_high.volume_db = linear_to_db(h_lin)
		_wind_high.pitch_scale = lerpf(1.06, 1.44, air_k)

	# Overhead 3D Paraglider canopy fabric flutter
	if _canopy_flap_player and _canopy_flap_player.stream:
		if motion.canopy_inflate > 0.08:
			if not _canopy_flap_player.playing:
				_canopy_flap_player.play()
			var flap_lin := clampf(motion.canopy_inflate * (0.35 + _smooth_air * 0.65), 0.001, 0.88)
			_canopy_flap_player.volume_db = linear_to_db(flap_lin)
			_canopy_flap_player.pitch_scale = lerpf(0.88, 1.16, _smooth_air)
		else:
			if _canopy_flap_player.playing:
				_canopy_flap_player.stop()

func stop_all() -> void:
	for p in _spatial_emitters:
		if is_instance_valid(p) and p.playing:
			p.stop()
	for p2 in [_canopy_flap_player, _underwater_loop, _plunge_sfx, _wind_low, _wind_mid, _wind_high]:
		if is_instance_valid(p2) and p2.playing:
			p2.stop()
	var amb_idx := AudioServer.get_bus_index("Ambient")
	if amb_idx != -1 and AudioServer.get_bus_effect_count(amb_idx) > 0:
		AudioServer.set_bus_effect_enabled(amb_idx, 0, false)
