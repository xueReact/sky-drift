class_name GameHUD
extends Control
## SKY DRIFT V5.0 — Exquisite Atelier Diegetic Flight HUD
## Features:
## - Custom vector-drawn AltitudeCompass & animated flight-mode emblem along the right margin
## - Poetic ink-rule expanding World Banner when entering or switching between the 4 worlds
## - Ultra-clean bottom atelier keycap chips & subtle peripheral wind-rush vignette (zero text clutter!)

var _wind_overlay: ColorRect
var _wind_mat: ShaderMaterial
var _flash_rect: ColorRect
var _flash_alpha: float = 0.0

var _banner_vb: VBoxContainer
var _toast_label: Label
var _toast_rule: ColorRect
var _toast_timer: float = 0.0

var _center_prompt: PanelContainer
var _center_prompt_lbl: Label
var _status_pill: PanelContainer
var _status_lbl: Label
var _keycaps_row: HBoxContainer
var _compass: AltitudeCompass

var _smooth_wind_fx: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	GameManager.photo_mode_toggled.connect(_on_photo_mode)
	PhotoManager.photo_saved.connect(func(_e): _flash_alpha = 0.85)

func _build_ui() -> void:
	# 1. Subtle radial wind-rush overlay during high-speed dives
	_wind_overlay = ColorRect.new()
	_wind_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wind_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wsh := load("res://assets/imported/shaders/wind_rush_overlay.gdshader")
	if wsh:
		_wind_mat = ShaderMaterial.new()
		_wind_mat.shader = wsh
		_wind_mat.set_shader_parameter("intensity", 0.0)
		_wind_overlay.material = _wind_mat
	else:
		_wind_overlay.color = Color(0, 0, 0, 0)
	add_child(_wind_overlay)

	# 2. Camera shutter flash overlay
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# 3. Poetic Atelier Center-Top Banner with fine champagne-gold horizontal rule!
	_banner_vb = VBoxContainer.new()
	_banner_vb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner_vb.offset_top = 34
	_banner_vb.offset_bottom = 96
	_banner_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_vb.add_theme_constant_override("separation", 6)
	_banner_vb.modulate.a = 0.0
	_banner_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_vb)

	_toast_label = UITheme.make_label("", 26, UITheme.IVORY)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.10, 0.65))
	_toast_label.add_theme_constant_override("shadow_offset_y", 2)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_vb.add_child(_toast_label)

	var rule_center := CenterContainer.new()
	rule_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_vb.add_child(rule_center)
	_toast_rule = ColorRect.new()
	_toast_rule.custom_minimum_size = Vector2(140, 1.5)
	_toast_rule.color = Color(0.95, 0.84, 0.58, 0.82)
	_toast_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_center.add_child(_toast_rule)

	# 4. Bespoke Vector-Drawn Vertical Altitude Compass along the Right Margin!
	_compass = AltitudeCompass.new()
	_compass.anchor_left = 1.0
	_compass.anchor_right = 1.0
	_compass.anchor_top = 0.5
	_compass.anchor_bottom = 0.5
	_compass.offset_left = -88
	_compass.offset_right = -12
	_compass.offset_top = -170
	_compass.offset_bottom = 170
	add_child(_compass)

	# 5. Subtle floating launch / realm action prompt pill
	_center_prompt = PanelContainer.new()
	_center_prompt.anchor_left = 0.5
	_center_prompt.anchor_right = 0.5
	_center_prompt.anchor_top = 1.0
	_center_prompt.anchor_bottom = 1.0
	_center_prompt.offset_left = -165
	_center_prompt.offset_right = 165
	_center_prompt.offset_top = -104
	_center_prompt.offset_bottom = -64
	_center_prompt.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.09, 0.16, 0.64), Color(0.95, 0.84, 0.58, 0.62), 24, 10))
	_center_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_prompt)
	_center_prompt_lbl = UITheme.make_label("[D / Space]  纵身跃出", 14, UITheme.IVORY)
	_center_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_prompt.add_child(_center_prompt_lbl)

	# 6. Bottom-Right sleek posture pill
	_status_pill = PanelContainer.new()
	_status_pill.anchor_left = 1.0
	_status_pill.anchor_right = 1.0
	_status_pill.anchor_top = 1.0
	_status_pill.anchor_bottom = 1.0
	_status_pill.offset_left = -212
	_status_pill.offset_top = -60
	_status_pill.offset_right = -26
	_status_pill.offset_bottom = -22
	_status_pill.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.09, 0.16, 0.62), Color(0.95, 0.84, 0.58, 0.42), 19, 8))
	_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_pill)
	_status_lbl = UITheme.make_label("云崖启程 · 1.0×", 13, UITheme.IVORY)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_pill.add_child(_status_lbl)

	# 7. Bottom-Left crisp atelier keycap strip (includes instant 1-4 world switching!)
	_keycaps_row = HBoxContainer.new()
	_keycaps_row.anchor_left = 0.0
	_keycaps_row.anchor_right = 0.0
	_keycaps_row.anchor_top = 1.0
	_keycaps_row.anchor_bottom = 1.0
	_keycaps_row.offset_left = 26
	_keycaps_row.offset_top = -54
	_keycaps_row.offset_right = 880
	_keycaps_row.offset_bottom = -22
	_keycaps_row.add_theme_constant_override("separation", 7)
	_keycaps_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_keycaps_row)

	for pair in [["1-4", "切境"], ["A/D", "转向"], ["Space", "滑翔伞"], ["Shift", "俯冲"], ["滚轮", "调速"], ["N", "天色"], ["C", "留影"], ["R", "回顶"]]:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.09, 0.16, 0.56), Color(0.95, 0.86, 0.66, 0.28), 9, 6))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var k := UITheme.make_label(pair[0], 12, UITheme.GOLD)
		var v := UITheme.make_label(pair[1], 12, Color(0.94, 0.94, 0.92, 0.88))
		hb.add_child(k)
		hb.add_child(v)
		chip.add_child(hb)
		_keycaps_row.add_child(chip)

func show_message(title: String, _subtitle: String = "", duration: float = 2.2) -> void:
	_toast_label.text = title
	_toast_timer = duration

func update_flight_state(state: int, label: String, progress: float, speed_mult: float, paraglider_open: bool, intensity: float) -> void:
	if _compass:
		_compass.update_telemetry(state, progress, speed_mult)
	if state in [Motion2D.State.UNDERWATER_SWIM, Motion2D.State.SURFACE_FLOAT, Motion2D.State.CLOUD_SURF]:
		_status_lbl.text = label
	else:
		_status_lbl.text = "%s · %.1f×" % [label, speed_mult]

	var comfort := bool(SettingsManager.get_setting("comfort_mode", false)) or bool(SettingsManager.get_setting("reduce_particles", false))
	var target_wind := 0.0
	if not comfort and state in [Motion2D.State.FREEFALL, Motion2D.State.PARAGLIDER, Motion2D.State.EDGE_LEAP]:
		target_wind = clampf((intensity - 0.25) * (0.40 if paraglider_open else 1.15), 0.0, 1.0)
	_smooth_wind_fx = lerpf(_smooth_wind_fx, target_wind, 0.14)
	if _wind_mat:
		_wind_mat.set_shader_parameter("intensity", _smooth_wind_fx)

	if GameManager.is_photo_mode:
		_center_prompt.visible = false
		return

	match state:
		Motion2D.State.CLIFF_WALK:
			_center_prompt.visible = true
			_center_prompt_lbl.text = "[D / Space]  跃入画境  ·  [1-4] 切换世界"
		Motion2D.State.UNDERWATER_SWIM:
			_center_prompt.visible = true
			_center_prompt_lbl.text = "[WASD] 潜游  ·  [Space] 上浮  ·  [R] 返回高台"
		Motion2D.State.SURFACE_FLOAT:
			_center_prompt.visible = true
			_center_prompt_lbl.text = "[S / Ctrl] 潜入深处  ·  [R] 返回高台"
		Motion2D.State.CLOUD_SURF:
			_center_prompt.visible = true
			_center_prompt_lbl.text = "[Space] 踏云跃升  ·  [R] 返回浮岛"
		_:
			_center_prompt.visible = false

func _on_photo_mode(active: bool) -> void:
	_keycaps_row.visible = not active
	_status_pill.visible = not active
	if _compass:
		_compass.visible = not active
	if active:
		_center_prompt.visible = false

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		_banner_vb.modulate.a = lerpf(_banner_vb.modulate.a, 1.0 if not GameManager.is_photo_mode else 0.0, 1.0 - exp(-8.0 * delta))
		_toast_rule.custom_minimum_size.x = lerpf(_toast_rule.custom_minimum_size.x, 180.0, 1.0 - exp(-6.0 * delta))
	else:
		_banner_vb.modulate.a = lerpf(_banner_vb.modulate.a, 0.0, 1.0 - exp(-5.0 * delta))
		_toast_rule.custom_minimum_size.x = lerpf(_toast_rule.custom_minimum_size.x, 40.0, 1.0 - exp(-5.0 * delta))

	if _flash_alpha > 0.005:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 3.8)
		_flash_rect.color = Color(1.0, 1.0, 1.0, _flash_alpha)
