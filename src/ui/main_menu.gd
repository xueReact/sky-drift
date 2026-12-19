class_name MainMenu
extends Control
## Ultra-clean visual-first World Atlas UI:
## Full-bleed edge-to-edge 3D world hero photography with smooth Ken Burns drift,
## zero walls of text, instant 7-world visual filmstrip, and tactile glass controls.

signal open_settings_requested
signal open_album_requested

var _selected_world_id: String = "neon_city"
var _selected_weather: String = "night"
var _selected_route: String = "cloud_pass"

var _backdrop: TextureRect
var _world_title: Label
var _world_en: Label
var _cards_row: HBoxContainer
var _weather_row: HBoxContainer
var _route_row: HBoxContainer
var _comfort_btn: Button
var _ken_burns_t: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not WorldRegistry.worlds.is_empty():
		_select_world(str(WorldRegistry.worlds[0]["id"]))

func _build_ui() -> void:
	var base := ColorRect.new()
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.color = Color(0.03, 0.05, 0.10, 1.0)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)

	# Full-bleed crisp 3D photography backdrop with subtle animated Ken Burns motion
	_backdrop = TextureRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.pivot_offset = Vector2(960, 540)
	_backdrop.modulate = Color(0.95, 0.97, 1.0, 0.92)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	# Soft bottom-gradient scrim (keeps top 70% of hero artwork crystal-bright & unobstructed!)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.02, 0.04, 0.09, 0.18), Color(0.02, 0.04, 0.09, 0.05), Color(0.02, 0.04, 0.09, 0.78)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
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
	margin.add_theme_constant_override("margin_left", 52)
	margin.add_theme_constant_override("margin_right", 52)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 34)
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
	var logo := UITheme.make_label("S K Y   D R I F T", 26, Color(0.98, 0.99, 1.0))
	var cn := UITheme.make_label("云端漫游", 16, Color(0.62, 0.88, 1.0, 0.90))
	cn.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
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

	for pair in [["图鉴", func(): open_album_requested.emit()], ["设置", func(): open_settings_requested.emit()], ["退出", func(): get_tree().quit()]]:
		var b := Button.new()
		b.text = pair[0]
		UITheme.style_pill(b, false)
		b.pressed.connect(pair[1])
		nav_hb.add_child(b)

	# Open scenic middle space — lets the 3D world hero photography breathe!
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(spacer)

	# Clean floating hero title + compact pills + luminous FLY CTA (NO heavy opaque wall-of-text box!)
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 28)
	hero_row.alignment = BoxContainer.ALIGNMENT_END
	main_vb.add_child(hero_row)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 6)
	hero_row.add_child(title_vb)

	_world_en = UITheme.make_label("SKY METROPOLIS  ·  昼夜摩天", 13, Color(0.55, 0.90, 1.0))
	title_vb.add_child(_world_en)
	_world_title = UITheme.make_label("霓虹云城", 48, Color(0.99, 0.99, 1.0))
	_world_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_world_title.add_theme_constant_override("shadow_offset_y", 3)
	title_vb.add_child(_world_title)

	var pills_row := HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 18)
	title_vb.add_child(pills_row)

	_weather_row = HBoxContainer.new()
	_weather_row.add_theme_constant_override("separation", 6)
	pills_row.add_child(_weather_row)

	var vsep := VSeparator.new()
	vsep.name = "PillsSeparator"
	pills_row.add_child(vsep)

	_route_row = HBoxContainer.new()
	_route_row.add_theme_constant_override("separation", 6)
	pills_row.add_child(_route_row)

	# Sleek primary Launch button
	var enter_btn := Button.new()
	enter_btn.text = "   ▶  启 程  ·  F L Y   "
	enter_btn.custom_minimum_size = Vector2(248, 56)
	enter_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	UITheme.style_button(enter_btn, true)
	enter_btn.add_theme_font_size_override("font_size", 19)
	enter_btn.pressed.connect(func():
		GameManager.enter_world(_selected_world_id, _selected_weather, _selected_route)
	)
	hero_row.add_child(enter_btn)

	# Bottom 7-World Visual Filmstrip (pure art thumbnails + clean 4-char title!)
	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 12)
	main_vb.add_child(_cards_row)
	_build_world_cards()

func _refresh_comfort_btn() -> void:
	var on := bool(SettingsManager.get_setting("comfort_mode", false))
	_comfort_btn.text = "舒适模式: 开" if on else "舒适模式"
	UITheme.style_pill(_comfort_btn, on)

func _build_world_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()

	# Single-flagship showcase mode: keep full-bleed 3D cove photography unobstructed!
	_cards_row.visible = (WorldRegistry.worlds.size() > 1)
	if not _cards_row.visible:
		return

	for cfg in WorldRegistry.worlds:
		var wid := str(cfg["id"])
		var selected := (wid == _selected_world_id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 126)
		var border := Color(0.42, 0.94, 1.0, 0.98) if selected else Color(0.80, 0.90, 1.0, 0.22)
		var sb := UITheme.make_panel(Color(0.04, 0.06, 0.11, 0.72), border, 12, 3)
		if selected:
			sb.set_border_width_all(2)
		card.add_theme_stylebox_override("panel", sb)

		var box := Control.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.clip_contents = true
		card.add_child(box)

		var thumb := TextureRect.new()
		thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.texture = _load_preview_tex(str(cfg.get("preview_image", "")))
		thumb.modulate = Color(1.0, 1.0, 1.0, 1.0) if selected else Color(0.76, 0.80, 0.86, 0.88)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(thumb)

		# Subtle dark caption strip at bottom of thumbnail
		var cap_bg := ColorRect.new()
		cap_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		cap_bg.offset_top = -38
		cap_bg.color = Color(0.02, 0.04, 0.08, 0.68)
		cap_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cap_bg)

		var lbl := UITheme.make_label(str(cfg.get("display_name", "")), 16, Color(0.98, 0.99, 1.0))
		lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lbl.offset_top = -34
		lbl.offset_left = 10
		lbl.offset_bottom = -6
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)

		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_btn.pressed.connect(func(): _select_world(wid))
		box.add_child(click_btn)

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

	_world_en.text = "%s  ·  %s" % [str(cfg.get("english_name", "")), str(cfg.get("subtitle", ""))]
	_world_title.text = str(cfg.get("display_name", ""))
	_backdrop.texture = _load_preview_tex(str(cfg.get("preview_image", "")))
	_ken_burns_t = 0.0

	_refresh_option_pills(cfg)
	_build_world_cards()

func _load_preview_tex(res_path: String) -> Texture2D:
	if res_path == "":
		return null
	# Prefer direct disk read first so freshly captured hero artwork never renders a stale .import cache!
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img:
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var res = load(res_path)
		if res is Texture2D:
			return res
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

	var routes: Array = cfg.get("route_profiles", [])
	_route_row.visible = (routes.size() > 1)
	var sep := _route_row.get_parent().get_node_or_null("PillsSeparator")
	if sep:
		sep.visible = _route_row.visible
	var route_labels := {"near_view": "低空", "cloud_pass": "高空", "distant_tour": "云巅"}
	for r in routes:
		var rid := str(r)
		var b := Button.new()
		b.text = str(route_labels.get(rid, rid))
		UITheme.style_pill(b, rid == _selected_route)
		b.pressed.connect(func():
			_selected_route = rid
			_refresh_option_pills(cfg)
		)
		_route_row.add_child(b)

func _process(delta: float) -> void:
	if visible and _backdrop:
		_ken_burns_t += delta
		var s := 1.0 + 0.045 * (0.5 - 0.5 * cos(_ken_burns_t * 0.25))
		_backdrop.scale = Vector2(s, s)
