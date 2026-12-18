class_name GameHUD
extends Control
## Minimalist in-world HUD: keeps frame clear for 3D scenery & rigged hands.
## Never shows speed numbers, altitude meters, health, or risk scores.

var _toast_box: PanelContainer
var _toast_title: Label
var _toast_sub: Label
var _toast_timer: float = 0.0

var _prompt_pill: PanelContainer
var _prompt_label: Label
var _controls_bar: Label
var _progress_bar: ProgressBar
var _photo_badge: PanelContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	GameManager.photo_mode_toggled.connect(_on_photo_mode)

func _build_ui() -> void:
	# Top-center poetic arrival / reveal / capture caption
	_toast_box = PanelContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_box.position = Vector2(-240, 34)
	_toast_box.custom_minimum_size = Vector2(480, 0)
	_toast_box.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.04, 0.07, 0.12, 0.68), Color(0.55, 0.88, 1.0, 0.35), 14, 14))
	_toast_box.modulate.a = 0.0
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

	var tvb := VBoxContainer.new()
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	_toast_box.add_child(tvb)
	_toast_title = UITheme.make_label("", 20, Color(0.96, 0.99, 1.0))
	_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_sub = UITheme.make_label("", 14, Color(0.76, 0.90, 0.98))
	_toast_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tvb.add_child(_toast_title)
	tvb.add_child(_toast_sub)

	# Contextual action pill (appears smoothly near Departure Portal or when completed)
	_prompt_pill = PanelContainer.new()
	_prompt_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_pill.position = Vector2(-210, -118)
	_prompt_pill.custom_minimum_size = Vector2(420, 0)
	_prompt_pill.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.08, 0.24, 0.36, 0.78), Color(0.45, 0.90, 1.0, 0.65), 24, 10))
	_prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_pill)
	_prompt_label = UITheme.make_label("按 [F] 开启云端漫游通道", 16, Color(0.96, 1.0, 1.0))
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_pill.add_child(_prompt_label)

	# Delicate artistic progress thread at very bottom (zero numbers/speedometers)
	_progress_bar = ProgressBar.new()
	_progress_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_progress_bar.offset_left = 480
	_progress_bar.offset_right = -480
	_progress_bar.offset_top = -54
	_progress_bar.offset_bottom = -49
	_progress_bar.max_value = 1.0
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.45, 0.92, 1.0, 0.78)
	fg.set_corner_radius_all(3)
	_progress_bar.add_theme_stylebox_override("background", bg)
	_progress_bar.add_theme_stylebox_override("fill", fg)
	add_child(_progress_bar)

	# Minimal bottom control hint line
	_controls_bar = UITheme.make_label("鼠标 环顾  ·  WASD 移动/微调  ·  [V] 视角  ·  [H] 双手  ·  [T] 观光模式  ·  [C] 摄影  ·  [R] 返回观景舱  ·  [Esc] 暂停", 13, Color(0.86, 0.92, 0.98, 0.72))
	_controls_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_controls_bar.offset_top = -34
	_controls_bar.offset_bottom = -10
	_controls_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_controls_bar)

	# Subtle Photo Mode shutter hint (top-left tiny badge)
	_photo_badge = PanelContainer.new()
	_photo_badge.position = Vector2(24, 24)
	_photo_badge.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.04, 0.07, 0.12, 0.55), Color(0.7, 0.92, 1.0, 0.4), 10, 8))
	_photo_badge.visible = false
	_photo_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo_badge)
	_photo_badge.add_child(UITheme.make_label("摄影模式 · [左键/空格] 快门保存 · [C] 退出", 13, Color(0.95, 0.98, 1.0)))

func show_message(title: String, subtitle: String, duration: float = 3.2) -> void:
	_toast_title.text = title
	_toast_sub.text = subtitle
	_toast_sub.visible = subtitle != ""
	_toast_timer = duration

func update_flight_state(state: int, _label: String, progress: float, _near_gate: bool) -> void:
	_progress_bar.value = progress
	_progress_bar.visible = (not GameManager.is_photo_mode) and state in [FlightController.State.CRUISING, FlightController.State.DECELERATING, FlightController.State.SAFE_CAPTURE]

	if GameManager.is_photo_mode:
		_prompt_pill.visible = false
		return

	match state:
		FlightController.State.IDLE_OBSERVE:
			_prompt_pill.visible = true
			_prompt_label.text = "观景舱自由观察 · 按 [F] 开启云端漫游通道"
		FlightController.State.COMPLETED:
			_prompt_pill.visible = true
			_prompt_label.text = "按 [F] 前往下一世界 · [R] 返回观景舱 · [C] 摄影留念"
		_:
			_prompt_pill.visible = false

func _on_photo_mode(active: bool) -> void:
	_controls_bar.visible = not active
	_photo_badge.visible = active
	if active:
		_prompt_pill.visible = false
		_progress_bar.visible = false

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast_box.modulate.a = lerpf(_toast_box.modulate.a, 1.0 if not GameManager.is_photo_mode else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	else:
		_toast_box.modulate.a = lerpf(_toast_box.modulate.a, 0.0, clampf(delta * 4.0, 0.0, 1.0))
