class_name MainMenu
extends Control
## World Atlas Main Interface (Spec 10.1):
## Full-bleed real in-game preview backdrop, 3 world cards, weather & virtual scale selectors,
## and 4 clean primary actions (Enter World, Photo Album, Settings, Quit).

signal open_settings_requested
signal open_album_requested

var _selected_world_id: String = "glass_cove"
var _selected_weather: String = "clear"
var _selected_route: String = "cloud_pass"

var _backdrop: TextureRect
var _world_title: Label
var _world_en: Label
var _world_desc: Label
var _cards_row: HBoxContainer
var _weather_row: HBoxContainer
var _route_row: HBoxContainer
var _comfort_dialog: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not WorldRegistry.worlds.is_empty():
		_select_world(str(WorldRegistry.worlds[0]["id"]))
	if not bool(SettingsManager.get_setting("comfort_notice_seen", false)):
		_show_comfort_notice()

func _build_ui() -> void:
	# Deep sky gradient base
	var base := ColorRect.new()
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.color = Color(0.04, 0.08, 0.15, 1.0)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)

	# Real in-game world preview image backdrop
	_backdrop = TextureRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.modulate = Color(0.88, 0.92, 0.98, 0.72)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	# Atmospheric left-side vignette for crisp gallery legibility
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.02, 0.05, 0.10, 0.44)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 68)
	margin.add_theme_constant_override("margin_right", 68)
	margin.add_theme_constant_override("margin_top", 50)
	margin.add_theme_constant_override("margin_bottom", 46)
	add_child(margin)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 22)
	margin.add_child(main_vb)

	# Header brand row
	var top_row := HBoxContainer.new()
	main_vb.add_child(top_row)
	var brand_vb := VBoxContainer.new()
	brand_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(brand_vb)
	brand_vb.add_child(UITheme.make_label("SKY DRIFT  ·  云端漫游", 36, Color(0.97, 0.99, 1.0)))
	brand_vb.add_child(UITheme.make_label("3D 立体高空景观馆 · 从云端启程，由奇幻气流温柔承接", 16, Color(0.75, 0.88, 0.98)))

	# Top-right secondary gallery buttons (Photo Album, Settings, Quit)
	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 12)
	nav_hb.alignment = BoxContainer.ALIGNMENT_END
	top_row.add_child(nav_hb)

	var album_btn := Button.new()
	album_btn.text = "风景图鉴"
	UITheme.style_button(album_btn, false)
	album_btn.pressed.connect(func(): open_album_requested.emit())
	nav_hb.add_child(album_btn)

	var settings_btn := Button.new()
	settings_btn.text = "设置"
	UITheme.style_button(settings_btn, false)
	settings_btn.pressed.connect(func(): open_settings_requested.emit())
	nav_hb.add_child(settings_btn)

	var quit_btn := Button.new()
	quit_btn.text = "退出"
	UITheme.style_button(quit_btn, false)
	quit_btn.pressed.connect(func(): get_tree().quit())
	nav_hb.add_child(quit_btn)

	# Middle info panel + launch CTA
	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vb.add_child(mid_spacer)

	var info_card := PanelContainer.new()
	info_card.custom_minimum_size = Vector2(640, 0)
	info_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	info_card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.04, 0.07, 0.13, 0.78), Color(0.55, 0.86, 1.0, 0.32), 18, 26))
	main_vb.add_child(info_card)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 12)
	info_card.add_child(ivb)

	_world_en = UITheme.make_label("GLASS COVE", 13, Color(0.48, 0.88, 1.0))
	ivb.add_child(_world_en)
	_world_title = UITheme.make_label("琉璃海湾", 34, Color(0.98, 0.99, 1.0))
	ivb.add_child(_world_title)
	_world_desc = UITheme.make_label("", 15, Color(0.84, 0.91, 0.97))
	_world_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ivb.add_child(_world_desc)

	var opt_grid := HBoxContainer.new()
	opt_grid.add_theme_constant_override("separation", 24)
	ivb.add_child(opt_grid)

	var w_vb := VBoxContainer.new()
	w_vb.add_theme_constant_override("separation", 6)
	w_vb.add_child(UITheme.make_label("气候变体", 13, Color(0.65, 0.84, 0.96)))
	_weather_row = HBoxContainer.new()
	_weather_row.add_theme_constant_override("separation", 8)
	w_vb.add_child(_weather_row)
	opt_grid.add_child(w_vb)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 6)
	r_vb.add_child(UITheme.make_label("虚拟航线尺度", 13, Color(0.65, 0.84, 0.96)))
	_route_row = HBoxContainer.new()
	_route_row.add_theme_constant_override("separation", 8)
	r_vb.add_child(_route_row)
	opt_grid.add_child(r_vb)

	var enter_btn := Button.new()
	enter_btn.text = "  进入世界 · 登临观景舱  "
	enter_btn.custom_minimum_size = Vector2(280, 50)
	enter_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UITheme.style_button(enter_btn, true)
	enter_btn.pressed.connect(func():
		GameManager.enter_world(_selected_world_id, _selected_weather, _selected_route)
	)
	ivb.add_child(enter_btn)

	# Bottom World Atlas Cards strip
	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 18)
	main_vb.add_child(_cards_row)
	_build_world_cards()

func _build_world_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()

	for cfg in WorldRegistry.worlds:
		var wid := str(cfg["id"])
		var selected := (wid == _selected_world_id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 146)
		var border := Color(0.45, 0.92, 1.0, 0.92) if selected else Color(0.55, 0.72, 0.88, 0.25)
		var bg := Color(0.08, 0.16, 0.26, 0.88) if selected else Color(0.05, 0.08, 0.13, 0.76)
		card.add_theme_stylebox_override("panel", UITheme.make_panel(bg, border, 14, 14))

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var thumb := TextureRect.new()
		thumb.custom_minimum_size = Vector2(180, 114)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var preview_path := str(cfg.get("preview_image", ""))
		thumb.texture = _load_preview_tex(preview_path)
		hb.add_child(thumb)

		var tvb := VBoxContainer.new()
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.add_theme_constant_override("separation", 4)
		tvb.add_child(UITheme.make_label("0%d  %s" % [int(cfg.get("order", 1)), str(cfg.get("english_name", ""))], 12, Color(0.52, 0.86, 1.0)))
		tvb.add_child(UITheme.make_label(str(cfg.get("display_name", "")), 21, Color(0.97, 0.99, 1.0)))
		var sub := UITheme.make_label(str(cfg.get("subtitle", "")), 13, Color(0.76, 0.86, 0.94))
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tvb.add_child(sub)
		hb.add_child(tvb)

		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_btn.pressed.connect(func(): _select_world(wid))
		card.add_child(click_btn)

		_cards_row.add_child(card)

func _select_world(world_id: String) -> void:
	var cfg := WorldRegistry.get_world(world_id)
	if cfg.is_empty():
		return
	_selected_world_id = world_id
	var weathers: Array = cfg.get("weather_presets", ["clear"])
	_selected_weather = str(weathers[0])
	var routes: Array = cfg.get("route_profiles", ["cloud_pass"])
	_selected_route = str(routes[min(1, routes.size() - 1)])

	_world_en.text = str(cfg.get("english_name", ""))
	_world_title.text = str(cfg.get("display_name", ""))
	_world_desc.text = str(cfg.get("description", ""))

	var preview_path := str(cfg.get("preview_image", ""))
	_backdrop.texture = _load_preview_tex(preview_path)

	_refresh_option_pills(cfg)
	_build_world_cards()

func _load_preview_tex(res_path: String) -> Texture2D:
	if res_path == "":
		return null
	if ResourceLoader.exists(res_path):
		var res = load(res_path)
		if res is Texture2D:
			return res
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img:
			return ImageTexture.create_from_image(img)
	return null

func _refresh_option_pills(cfg: Dictionary) -> void:
	for c in _weather_row.get_children():
		c.queue_free()
	for c in _route_row.get_children():
		c.queue_free()

	var labels: Dictionary = cfg.get("weather_labels", {})
	for w in cfg.get("weather_presets", []):
		var wid := str(w)
		var b := Button.new()
		b.text = str(labels.get(wid, wid))
		UITheme.style_pill(b, wid == _selected_weather)
		b.pressed.connect(func():
			_selected_weather = wid
			_refresh_option_pills(cfg)
		)
		_weather_row.add_child(b)

	var route_labels := {"near_view": "近景巡游", "cloud_pass": "云层穿行", "distant_tour": "远端漫游"}
	for r in cfg.get("route_profiles", []):
		var rid := str(r)
		var b := Button.new()
		b.text = str(route_labels.get(rid, rid))
		UITheme.style_pill(b, rid == _selected_route)
		b.pressed.connect(func():
			_selected_route = rid
			_refresh_option_pills(cfg)
		)
		_route_row.add_child(b)

func _show_comfort_notice() -> void:
	_comfort_dialog = Control.new()
	_comfort_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_comfort_dialog)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.78)
	_comfort_dialog.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_comfort_dialog.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.09, 0.15, 0.96), Color(0.48, 0.88, 1.0, 0.55), 18, 28))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	vb.add_child(UITheme.make_label("欢迎来到 SKY DRIFT · 云端漫游", 24, Color(0.96, 0.99, 1.0)))
	var msg := UITheme.make_label(
		"本作品为非暴力、无伤害的 3D 高空风景探索体验。所有航线均配备自动奇幻安全承接机制。\n\n" +
		"若您对高空视角或动态镜头较为敏感，可选择「平缓舒适模式」（固定视野、关闭微晃与粒子、柔和巡航），也可在任意时刻按 [Esc] 暂停或返回观景舱。",
		15, Color(0.84, 0.91, 0.97)
	)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(msg)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	vb.add_child(btns)

	var std_btn := Button.new()
	std_btn.text = "标准沉浸体验"
	std_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(std_btn, true)
	std_btn.pressed.connect(func():
		SettingsManager.set_setting("comfort_mode", false, false)
		SettingsManager.set_setting("comfort_notice_seen", true, true)
		_comfort_dialog.queue_free()
	)
	btns.add_child(std_btn)

	var cmf_btn := Button.new()
	cmf_btn.text = "开启平缓舒适模式"
	cmf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(cmf_btn, false)
	cmf_btn.pressed.connect(func():
		SettingsManager.set_setting("comfort_mode", true, false)
		SettingsManager.set_setting("comfort_notice_seen", true, true)
		_comfort_dialog.queue_free()
	)
	btns.add_child(cmf_btn)
