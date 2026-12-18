class_name SettingsPanel
extends Control
## Complete Settings overlay: Graphics Tiers, Comfort & Motion Accessibility, and Multi-Bus Audio Mix.

signal closed

var _scroll_vb: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(760, 620)
	card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.08, 0.14, 0.94), Color(0.45, 0.78, 0.95, 0.38), 18, 26))
	center.add_child(card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 16)
	card.add_child(root_vb)

	var header := HBoxContainer.new()
	root_vb.add_child(header)
	var title := UITheme.make_label("系统与舒适度设置", 24, Color(0.96, 0.99, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "完成并返回"
	UITheme.style_button(close_btn, true)
	close_btn.pressed.connect(func(): closed.emit())
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(scroll)

	_scroll_vb = VBoxContainer.new()
	_scroll_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_vb.add_theme_constant_override("separation", 12)
	scroll.add_child(_scroll_vb)

	_add_section("舒适度与防眩晕选项（可随时独立开关）")
	_add_toggle("一键平缓舒适模式（固定视野、关闭晃动、柔和慢速）", "comfort_mode")
	_add_toggle("固定视野 FOV（关闭动态视野变化）", "fixed_fov")
	_add_toggle("关闭镜头微晃与倾斜反馈", "disable_camera_shake")
	_add_toggle("关闭运动模糊", "disable_motion_blur")
	_add_toggle("减少空中掠过粒子", "reduce_particles")
	_add_toggle("柔和低频风声（关闭高频呼啸）", "disable_high_freq_audio")
	_add_toggle("显示第一人称双手与前臂", "show_hands")
	_add_slider("鼠标观察灵敏度", "mouse_sensitivity", 0.08, 0.60, 0.02)

	_add_section("画面与性能档位")
	_add_option("画质档位", "graphics_quality", ["低画质（流畅优先）", "中画质（均衡）", "高画质（精细光影与倒影）"])
	_add_option("窗口分辨率", "resolution_index", ["1280 × 720", "1600 × 900", "1920 × 1080"])
	_add_toggle("全屏显示", "fullscreen")
	_add_fps_option()

	_add_section("空间音景分轨音量")
	_add_slider("总音量", "master_volume", 0.0, 1.0, 0.05)
	_add_slider("自然环境音（海浪 / 林鸟 / 星海）", "ambient_volume", 0.0, 1.0, 0.05)
	_add_slider("动态风声层", "wind_volume", 0.0, 1.0, 0.05)
	_add_slider("传送门与承接音效", "sfx_volume", 0.0, 1.0, 0.05)
	_add_slider("氛围音乐", "music_volume", 0.0, 1.0, 0.05)

func _add_section(text: String) -> void:
	var sep := HSeparator.new()
	_scroll_vb.add_child(sep)
	_scroll_vb.add_child(UITheme.make_label(text, 17, Color(0.52, 0.88, 1.0)))

func _add_toggle(label_txt: String, key: String) -> void:
	var row := HBoxContainer.new()
	var l := UITheme.make_label(label_txt, 15, Color(0.90, 0.94, 0.98))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var cb := CheckButton.new()
	cb.button_pressed = bool(SettingsManager.get_setting(key, false))
	cb.toggled.connect(func(v): SettingsManager.set_setting(key, v))
	row.add_child(cb)
	_scroll_vb.add_child(row)

func _add_slider(label_txt: String, key: String, min_v: float, max_v: float, step_v: float) -> void:
	var row := HBoxContainer.new()
	var l := UITheme.make_label(label_txt, 15, Color(0.90, 0.94, 0.98))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var val_lbl := UITheme.make_label("%.2f" % float(SettingsManager.get_setting(key, 0.5)), 14, Color(0.68, 0.88, 1.0))
	val_lbl.custom_minimum_size = Vector2(54, 0)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value = float(SettingsManager.get_setting(key, 0.5))
	s.custom_minimum_size = Vector2(210, 24)
	s.value_changed.connect(func(v):
		val_lbl.text = "%.2f" % v
		SettingsManager.set_setting(key, v)
	)
	row.add_child(s)
	row.add_child(val_lbl)
	_scroll_vb.add_child(row)

func _add_option(label_txt: String, key: String, items: Array[String]) -> void:
	var row := HBoxContainer.new()
	var l := UITheme.make_label(label_txt, 15, Color(0.90, 0.94, 0.98))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(240, 34)
	for it in items:
		ob.add_item(it)
	ob.selected = clampi(int(SettingsManager.get_setting(key, 0)), 0, items.size() - 1)
	ob.item_selected.connect(func(idx): SettingsManager.set_setting(key, idx))
	row.add_child(ob)
	_scroll_vb.add_child(row)

func _add_fps_option() -> void:
	var row := HBoxContainer.new()
	var l := UITheme.make_label("帧率上限", 15, Color(0.90, 0.94, 0.98))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(240, 34)
	var caps := [60, 120, 0]
	var labels := ["60 FPS（推荐稳定）", "120 FPS", "不限制"]
	for lb in labels:
		ob.add_item(lb)
	var cur := int(SettingsManager.get_setting("fps_cap", 60))
	var idx := caps.find(cur)
	ob.selected = idx if idx >= 0 else 0
	ob.item_selected.connect(func(i): SettingsManager.set_setting("fps_cap", caps[i]))
	row.add_child(ob)
	_scroll_vb.add_child(row)
