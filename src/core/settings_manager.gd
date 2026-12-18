extends Node
## Manages persistent user settings, graphics tiers, audio volumes, and motion comfort options.

signal settings_changed

const SETTINGS_PATH := "user://sky_drift_settings.cfg"

enum QualityPreset { LOW = 0, MEDIUM = 1, HIGH = 2 }

var data := {
	"graphics_quality": QualityPreset.HIGH,
	"resolution_index": 1, # 0: 1280x720, 1: 1600x900, 2: 1920x1080
	"fullscreen": false,
	"fps_cap": 0, # 0 = native monitor smoothness (60/144/240Hz silky smooth!)
	"mouse_sensitivity": 0.22,
	"comfort_mode": false,
	"fixed_fov": false,
	"disable_camera_shake": false,
	"disable_motion_blur": true,
	"reduce_particles": false,
	"disable_high_freq_audio": false,
	"gentle_tour_speed": false,
	"show_hands": true,
	"comfort_notice_seen": false,
	"master_volume": 0.85,
	"ambient_volume": 0.80,
	"wind_volume": 0.75,
	"sfx_volume": 0.80,
	"music_volume": 0.65,
}

const RESOLUTIONS := [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

func _ready() -> void:
	load_settings()
	apply_all()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for key in data.keys():
		if cfg.has_section_key("settings", key):
			data[key] = cfg.get_value("settings", key, data[key])

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in data.keys():
		cfg.set_value("settings", key, data[key])
	cfg.save(SETTINGS_PATH)

func set_setting(key: String, value: Variant, save_now: bool = true) -> void:
	if not data.has(key):
		return
	data[key] = value
	if key == "comfort_mode" and bool(value):
		data["fixed_fov"] = true
		data["disable_camera_shake"] = true
		data["disable_motion_blur"] = true
		data["reduce_particles"] = true
		data["gentle_tour_speed"] = true
	apply_all()
	if save_now:
		save_settings()
	settings_changed.emit()

func get_setting(key: String, default_val: Variant = null) -> Variant:
	return data.get(key, default_val)

func apply_all() -> void:
	# FPS cap
	Engine.max_fps = int(data["fps_cap"])

	# Display mode & resolution (only when not headless)
	if DisplayServer.get_name() != "headless":
		if bool(data["fullscreen"]):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var idx: int = clampi(int(data["resolution_index"]), 0, RESOLUTIONS.size() - 1)
			var target_size: Vector2i = RESOLUTIONS[idx]
			if DisplayServer.window_get_size() != target_size and not OS.has_feature("qa_capture"):
				DisplayServer.window_set_size(target_size)

	# Graphics tier
	var vp := get_viewport()
	if vp:
		var q: int = int(data["graphics_quality"])
		match q:
			QualityPreset.LOW:
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.scaling_3d_scale = 0.85
				RenderingServer.directional_shadow_atlas_set_size(1024, true)
			QualityPreset.MEDIUM:
				vp.msaa_3d = Viewport.MSAA_2X
				vp.scaling_3d_scale = 1.0
				RenderingServer.directional_shadow_atlas_set_size(2048, true)
			QualityPreset.HIGH:
				vp.msaa_3d = Viewport.MSAA_4X
				vp.scaling_3d_scale = 1.0
				RenderingServer.directional_shadow_atlas_set_size(4096, true)

	# Audio volumes
	_set_bus_volume("Master", float(data["master_volume"]))
	_set_bus_volume("Ambient", float(data["ambient_volume"]))
	_set_bus_volume("Wind", float(data["wind_volume"]))
	_set_bus_volume("SFX", float(data["sfx_volume"]))
	_set_bus_volume("Music", float(data["music_volume"]))

func _set_bus_volume(bus_name: String, linear_val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))
