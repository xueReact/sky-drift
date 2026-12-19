class_name MainMenu
extends Control
## SKY DRIFT V4.0 — Minimalist Gallery-Grade Floating Title Overlay
## Floats transparently over the LIVE animated hand-painted 2D Studio Ghibli Glass Cove diorama!
## Switching weather pills transforms the live sky, clouds, sunbeams, aurora & lantern glow in real time!

signal open_settings_requested
signal open_album_requested
signal weather_preview_changed(weather_id: String)

var _selected_world_id: String = "glass_cove"
var _selected_weather: String = "clear"

var _world_title: Label
var _world_en: Label
var _weather_row: HBoxContainer
var _comfort_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not WorldRegistry.worlds.is_empty():
		_select_world(str(WorldRegistry.worlds[0]["id"]))

func _build_ui() -> void:
	# Soft poetic watercolor bottom vignette ONLY — leaves top 78% of the live animated 2D painting completely unobstructed!
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.05, 0.10, 0.18, 0.24),
		Color(0.05, 0.10, 0.18, 0.0),
		Color(0.04, 0.08, 0.16, 0.0),
		Color(0.04, 0.08, 0.15, 0.68),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.18, 0.68, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	var scrim := TextureRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.texture = gtex
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 58)
	margin.add_theme_constant_override("margin_right", 58)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 46)
	add_child(margin)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 18)
	margin.add_child(main_vb)

	# Ultra-minimal floating top bar
	var top_row := HBoxContainer.new()
	main_vb.add_child(top_row)

	var brand := HBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation", 14)
	var logo := UITheme.make_label("S K Y   D R I F T", 26, Color(1.0, 0.99, 0.96))
	logo.add_theme_color_override("font_shadow_color", Color(0.06, 0.14, 0.24, 0.45))
	logo.add_theme_constant_override("shadow_offset_y", 2)
	var cn := UITheme.make_label("云端漫游", 16, Color(0.96, 0.94, 0.88, 0.92))
	cn.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cn.add_theme_color_override("font_shadow_color", Color(0.06, 0.14, 0.24, 0.45))
	cn.add_theme_constant_override("shadow_offset_y", 1)
	brand.add_child(logo)
	brand.add_child(cn)
	top_row.add_child(brand)

	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 10)
	top_row.add_child(nav_hb)

	_comfort_btn = Button.new()
	_refresh_comfort_btn()
	_comfort_btn.pressed.connect(func():
		var cur := bool(SettingsManager.get_setting("comfort_mode", false))
		SettingsManager.set_setting("comfort_mode", not cur)
		_refresh_comfort_btn()
	)
	nav_hb.add_child(_comfort_btn)

	for pair in [["画册", func(): open_album_requested.emit()], ["设置", func(): open_settings_requested.emit()], ["退出", func(): get_tree().quit()]]:
		var b := Button.new()
		b.text = pair[0]
		UITheme.style_pill(b, false)
		b.pressed.connect(pair[1])
		nav_hb.add_child(b)

	# Open luminous middle space — showcases the live hand-painted Ghibli cliff sanctuary & ocean!
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(spacer)

	# Bottom floating gallery typography + live weather pills + tactile Launch CTA
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 28)
	hero_row.alignment = BoxContainer.ALIGNMENT_END
	main_vb.add_child(hero_row)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 8)
	hero_row.add_child(title_vb)

	_world_en = UITheme.make_label("GLASS COVE  ·  绘本风海湾", 13, Color(0.95, 0.92, 0.80))
	_world_en.add_theme_color_override("font_shadow_color", Color(0.02, 0.06, 0.12, 0.65))
	_world_en.add_theme_constant_override("shadow_offset_y", 1)
	title_vb.add_child(_world_en)

	_world_title = UITheme.make_label("琉璃海湾", 52, Color(1.0, 0.99, 0.96))
	_world_title.add_theme_color_override("font_shadow_color", Color(0.03, 0.08, 0.14, 0.65))
	_world_title.add_theme_constant_override("shadow_offset_y", 3)
	title_vb.add_child(_world_title)

	_weather_row = HBoxContainer.new()
	_weather_row.add_theme_constant_override("separation", 8)
	title_vb.add_child(_weather_row)

	var enter_btn := Button.new()
	enter_btn.text = "   ▶  启 程  ·  F L Y   "
	enter_btn.custom_minimum_size = Vector2(256, 58)
	enter_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	UITheme.style_button(enter_btn, true)
	enter_btn.add_theme_font_size_override("font_size", 19)
	enter_btn.pressed.connect(func():
		GameManager.enter_world(_selected_world_id, _selected_weather, "cloud_pass")
	)
	hero_row.add_child(enter_btn)

func _refresh_comfort_btn() -> void:
	var on := bool(SettingsManager.get_setting("comfort_mode", false))
	_comfort_btn.text = "舒适模式: 开" if on else "舒适模式"
	UITheme.style_pill(_comfort_btn, on)

func _select_world(world_id: String) -> void:
	var cfg := WorldRegistry.get_world(world_id)
	if cfg.is_empty():
		return
	_selected_world_id = world_id
	var weathers: Array = cfg.get("weather_presets", ["clear"])
	_selected_weather = str(weathers[0])
	_world_en.text = "%s  ·  %s" % [str(cfg.get("english_name", "")), str(cfg.get("subtitle", ""))]
	_world_title.text = str(cfg.get("display_name", ""))
	_refresh_weather_pills(cfg)

func _refresh_weather_pills(cfg: Dictionary) -> void:
	for c in _weather_row.get_children():
		c.queue_free()
	var labels: Dictionary = cfg.get("weather_labels", {})
	for w in cfg.get("weather_presets", []):
		var wid := str(w)
		var b := Button.new()
		b.text = str(labels.get(wid, wid))
		UITheme.style_pill(b, wid == _selected_weather)
		b.pressed.connect(func():
			_selected_weather = wid
			_refresh_weather_pills(cfg)
			weather_preview_changed.emit(wid)
		)
		_weather_row.add_child(b)
