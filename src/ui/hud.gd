class_name GameHUD
extends Control
## Ultra-clean cinema HUD with dynamic peripheral wind-rush shader overlay, tactile shutter flash,
## minimal translucent posture pill, and compact keycap hints (zero verbose paragraphs!).

var _wind_overlay: ColorRect
var _wind_mat: ShaderMaterial
var _flash_rect: ColorRect
var _flash_alpha: float = 0.0

var _toast_label: Label
var _toast_timer: float = 0.0

var _center_prompt: PanelContainer
var _center_prompt_lbl: Label
var _status_pill: PanelContainer
var _status_lbl: Label
var _keycaps_row: HBoxContainer
var _progress_bar: ProgressBar

var _smooth_wind_fx: float = 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	GameManager.photo_mode_toggled.connect(_on_photo_mode)
	PhotoManager.photo_saved.connect(func(_e): _flash_alpha = 0.85)

func _build_ui() -> void:
	# 1. Screen-space subtle radial wind-rush overlay (makes high-speed dives feel electric!)
	_wind_overlay = ColorRect.new()
	_wind_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# 3. Clean floating center-top micro title toast (no box border, pure crisp cinema typography)
	_toast_label = UITheme.make_label("", 24, Color(0.98, 0.99, 1.0))
	_toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_label.offset_top = 42
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_toast_label.add_theme_constant_override("shadow_offset_y", 2)
	_toast_label.modulate.a = 0.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_label)

	# 4. Launch / Next-World sleek floating pill (only visible on deck or after capture!)
	_center_prompt = PanelContainer.new()
	_center_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_center_prompt.position = Vector2(-135, -104)
	_center_prompt.custom_minimum_size = Vector2(270, 0)
	_center_prompt.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.16, 0.24, 0.68), Color(0.45, 0.92, 1.0, 0.55), 22, 10))
	_center_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_prompt)
	_center_prompt_lbl = UITheme.make_label("[F / 前行]  跃入云端", 15, Color(0.96, 1.0, 1.0))
	_center_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_prompt.add_child(_center_prompt_lbl)

	# 5. Bottom-Right compact dynamic mode & speed multiplier badge (e.g. "自由速降 · 1.0×" / "滑翔伞")
	_status_pill = PanelContainer.new()
	_status_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_status_pill.offset_left = -220
	_status_pill.offset_top = -62
	_status_pill.offset_right = -28
	_status_pill.offset_bottom = -22
	_status_pill.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.04, 0.08, 0.14, 0.58), Color(0.55, 0.88, 1.0, 0.32), 18, 8))
	_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_pill)
	_status_lbl = UITheme.make_label("观景台 · 1.0×", 14, Color(0.92, 0.98, 1.0))
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_pill.add_child(_status_lbl)

	# 6. Bottom-Left ultra-compact visual keycap chips (minimal, never verbose!)
	_keycaps_row = HBoxContainer.new()
	_keycaps_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_keycaps_row.offset_left = 28
	_keycaps_row.offset_top = -54
	_keycaps_row.offset_right = 760
	_keycaps_row.offset_bottom = -22
	_keycaps_row.add_theme_constant_override("separation", 8)
	_keycaps_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_keycaps_row)

	for pair in [["A / D", "飞行转向"], ["Space", "滑翔伞 / 上浮"], ["Shift", "俯冲"], ["滚轮", "调速"], ["N", "晴暮星"], ["C", "留影"], ["R", "回崖顶"]]:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.04, 0.07, 0.12, 0.50), Color(0.7, 0.86, 1.0, 0.22), 8, 6))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var k := UITheme.make_label(pair[0], 12, Color(0.50, 0.90, 1.0))
		var v := UITheme.make_label(pair[1], 12, Color(0.88, 0.94, 0.98, 0.85))
		hb.add_child(k)
		hb.add_child(v)
		chip.add_child(hb)
		_keycaps_row.add_child(chip)

	# 7. Hairline artistic descent progress thread along very bottom
	_progress_bar = ProgressBar.new()
	_progress_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_progress_bar.offset_top = -4
	_progress_bar.offset_bottom = 0
	_progress_bar.max_value = 1.0
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1.0, 1.0, 1.0, 0.08)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.38, 0.92, 1.0, 0.78)
	_progress_bar.add_theme_stylebox_override("background", bg)
	_progress_bar.add_theme_stylebox_override("fill", fg)
	add_child(_progress_bar)

func show_message(title: String, _subtitle: String = "", duration: float = 2.0) -> void:
	_toast_label.text = title
	_toast_timer = duration

func update_flight_state(state: int, label: String, progress: float, speed_mult: float, paraglider_open: bool, intensity: float) -> void:
	_progress_bar.value = progress
	var is_air := state in [MotionSystem.State.FREEFALL, MotionSystem.State.PARAGLIDER, MotionSystem.State.WATER_ENTRY_CUSHION]
	_progress_bar.visible = (not GameManager.is_photo_mode) and is_air
	if state in [MotionSystem.State.UNDERWATER_SWIM, MotionSystem.State.SURFACE_FLOAT]:
		_status_lbl.text = label
	else:
		_status_lbl.text = "%s · %.1f×" % [label, speed_mult]

	var comfort := bool(SettingsManager.get_setting("comfort_mode", false)) or bool(SettingsManager.get_setting("reduce_particles", false))
	var target_wind := 0.0
	if not comfort and state in [MotionSystem.State.FREEFALL, MotionSystem.State.PARAGLIDER, MotionSystem.State.EDGE_LEAP]:
		target_wind = clampf((intensity - 0.25) * (0.42 if paraglider_open else 1.22), 0.0, 1.0)
	_smooth_wind_fx = lerpf(_smooth_wind_fx, target_wind, 0.14)
	if _wind_mat:
		_wind_mat.set_shader_parameter("intensity", _smooth_wind_fx)

	if GameManager.is_photo_mode:
		_center_prompt.visible = false
		return

	match state:
		Motion2D.State.CLIFF_WALK:
			_center_prompt.visible = true
			_center_prompt_lbl.text = "[D / Space]  跃出崖顶木台"
		Motion2D.State.UNDERWATER_SWIM:
			_center_prompt.visible = true
			_center_prompt_lbl.text = "[WASD] 潜游  ·  [Space] 上浮  ·  [R] 回崖顶"
		Motion2D.State.SURFACE_FLOAT:
			_center_prompt.visible = true
			_center_prompt_lbl.text = "[S / Ctrl] 潜入水下  ·  [R] 回崖顶"
		_:
			_center_prompt.visible = false

func _on_photo_mode(active: bool) -> void:
	_keycaps_row.visible = not active
	_status_pill.visible = not active
	if active:
		_center_prompt.visible = false
		_progress_bar.visible = false

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast_label.modulate.a = lerpf(_toast_label.modulate.a, 1.0 if not GameManager.is_photo_mode else 0.0, 1.0 - exp(-8.0 * delta))
	else:
		_toast_label.modulate.a = lerpf(_toast_label.modulate.a, 0.0, 1.0 - exp(-5.0 * delta))

	if _flash_alpha > 0.005:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 3.8)
		_flash_rect.color = Color(1.0, 1.0, 1.0, _flash_alpha)
