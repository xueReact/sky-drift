class_name MainMenu
extends Control
## SKY DRIFT V5.0 — Atelier Art-Book Floating Main Menu over Live Animated 4-World 2D Diorama!
## Features:
## - Custom vector-drawn champagne-gold geometric corner filigree framing the living painting
## - Live 4-World Illuminated Gallery Filmstrip (clicking any world immediately loads that LIVE animated 2D world!)
## - Live Weather/Mood pills transforming sky, rain, petals, and aurora in real time
## - Zero walls of text, pure tactile museum-grade visual hierarchy

signal open_settings_requested
signal open_album_requested
signal weather_preview_changed(weather_id: String)
signal world_preview_changed(world_id: String, weather_id: String)

var _selected_world_id: String = "glass_cove"
var _selected_weather: String = "clear"

var _world_title: Label
var _world_en: Label
var _weather_row: HBoxContainer
var _cards_row: HBoxContainer
var _comfort_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not WorldRegistry.worlds.is_empty():
		_select_world(str(WorldRegistry.worlds[0]["id"]), false)

func _draw() -> void:
	# Delicate GRIS / Monument Valley champagne-gold hairline picture frame & corner diamond ornaments!
	var pad := 22.0
	var r := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
	var line_col := Color(0.96, 0.88, 0.70, 0.28)
	var accent := Color(0.98, 0.90, 0.68, 0.62)
	draw_rect(r, line_col, false, 1.0, true)

	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var d := 5.0
		var pts := PackedVector2Array([
			corner + Vector2(0, -d), corner + Vector2(d, 0),
			corner + Vector2(0, d), corner + Vector2(-d, 0),
		])
		draw_colored_polygon(pts, accent)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _build_ui() -> void:
	# Soft top/bottom watercolor scrim only — keeps center 66% of the live animated painting glowing bright!
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.04, 0.07, 0.14, 0.34),
		Color(0.04, 0.07, 0.14, 0.0),
		Color(0.04, 0.07, 0.14, 0.0),
		Color(0.04, 0.06, 0.12, 0.78),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.18, 0.58, 1.0])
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
	margin.add_theme_constant_override("margin_bottom", 38)
	add_child(margin)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 16)
	margin.add_child(main_vb)

	# Ultra-clean Atelier Top Header
	var top_row := HBoxContainer.new()
	main_vb.add_child(top_row)

	var brand := HBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation", 16)
	var logo := UITheme.make_label("S K Y   D R I F T", 27, UITheme.IVORY)
	logo.add_theme_color_override("font_shadow_color", Color(0.03, 0.06, 0.12, 0.55))
	logo.add_theme_constant_override("shadow_offset_y", 2)
	var cn := UITheme.make_label("云 端 漫 游", 16, UITheme.GOLD)
	cn.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cn.add_theme_color_override("font_shadow_color", Color(0.03, 0.06, 0.12, 0.55))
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

	# Open luminous living canvas space!
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(spacer)

	# Floating World Title + Live Weather Pills + Burnished-Gold FLY CTA
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 28)
	hero_row.alignment = BoxContainer.ALIGNMENT_END
	main_vb.add_child(hero_row)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 6)
	hero_row.add_child(title_vb)

	_world_en = UITheme.make_label("GLASS COVE  ·  崖顶古堡 · 碧海潜境", 13, UITheme.GOLD)
	_world_en.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.10, 0.68))
	_world_en.add_theme_constant_override("shadow_offset_y", 1)
	title_vb.add_child(_world_en)

	_world_title = UITheme.make_label("琉璃海湾", 48, UITheme.IVORY)
	_world_title.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.10, 0.72))
	_world_title.add_theme_constant_override("shadow_offset_y", 3)
	title_vb.add_child(_world_title)

	_weather_row = HBoxContainer.new()
	_weather_row.add_theme_constant_override("separation", 8)
	title_vb.add_child(_weather_row)

	var enter_btn := Button.new()
	enter_btn.text = "   ▶  启 程  ·  F L Y   "
	enter_btn.custom_minimum_size = Vector2(262, 56)
	enter_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	UITheme.style_button(enter_btn, true)
	enter_btn.add_theme_font_size_override("font_size", 19)
	enter_btn.pressed.connect(func():
		GameManager.enter_world(_selected_world_id, _selected_weather, "cloud_pass")
	)
	hero_row.add_child(enter_btn)

	# Illuminated 4-World Art-Gallery Filmstrip!
	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 14)
	main_vb.add_child(_cards_row)
	_build_world_cards()

func _refresh_comfort_btn() -> void:
	var on := bool(SettingsManager.get_setting("comfort_mode", false))
	_comfort_btn.text = "舒适模式: 开" if on else "舒适模式"
	UITheme.style_pill(_comfort_btn, on)

func _load_preview_tex(res_path: String) -> Texture2D:
	if res_path == "":
		return null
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

func _build_world_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()

	_cards_row.visible = (WorldRegistry.worlds.size() > 1)
	if not _cards_row.visible:
		return

	for i in range(WorldRegistry.worlds.size()):
		var cfg: Dictionary = WorldRegistry.worlds[i]
		var wid := str(cfg["id"])
		var selected := (wid == _selected_world_id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 114)
		var border := Color(0.98, 0.88, 0.64, 0.98) if selected else Color(0.95, 0.92, 0.86, 0.25)
		var sb := UITheme.make_panel(Color(0.05, 0.08, 0.14, 0.72), border, 12, 3)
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
		thumb.modulate = Color(1.0, 1.0, 1.0, 1.0) if selected else Color(0.76, 0.80, 0.86, 0.85)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(thumb)

		var cap_bg := ColorRect.new()
		cap_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		cap_bg.offset_top = -42
		cap_bg.color = Color(0.03, 0.05, 0.10, 0.72)
		cap_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cap_bg)

		var num_lbl := UITheme.make_label("0%d" % (i + 1), 11, UITheme.GOLD)
		num_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		num_lbl.offset_left = 10
		num_lbl.offset_top = 8
		num_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(num_lbl)

		var lbl := UITheme.make_label(str(cfg.get("display_name", "")), 16, UITheme.IVORY if selected else Color(0.88, 0.90, 0.94))
		lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lbl.offset_top = -38
		lbl.offset_left = 12
		lbl.offset_bottom = -16
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)

		var sub := UITheme.make_label(str(cfg.get("subtitle", "")), 11, Color(0.88, 0.82, 0.68, 0.88))
		sub.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		sub.offset_top = -19
		sub.offset_left = 12
		sub.offset_bottom = -3
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(sub)

		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_btn.pressed.connect(func(): _select_world(wid, true))
		box.add_child(click_btn)

		_cards_row.add_child(card)

func _select_world(world_id: String, emit_live_swap: bool) -> void:
	var cfg := WorldRegistry.get_world(world_id)
	if cfg.is_empty():
		return
	_selected_world_id = world_id
	var weathers: Array = cfg.get("weather_presets", ["clear"])
	_selected_weather = str(weathers[0])
	_world_en.text = "%s  ·  %s" % [str(cfg.get("english_name", "")), str(cfg.get("subtitle", ""))]
	_world_title.text = str(cfg.get("display_name", ""))
	_refresh_weather_pills(cfg)
	_build_world_cards()
	if emit_live_swap:
		world_preview_changed.emit(_selected_world_id, _selected_weather)

func select_world_external(world_id: String) -> void:
	_select_world(world_id, false)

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
