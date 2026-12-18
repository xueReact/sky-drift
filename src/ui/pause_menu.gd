class_name PauseMenu
extends Control
## Instant Esc Pause overlay with Resume, Return to Observation Deck, Live Weather/Route Switch,
## World Switch, Settings, and Return to World Atlas.

signal open_settings_requested

var _weather_row: HBoxContainer
var _route_row: HBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.68)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.08, 0.14, 0.92), Color(0.45, 0.80, 0.96, 0.35), 18, 28))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := UITheme.make_label("漫游已暂停", 26, Color(0.96, 0.99, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := UITheme.make_label("可随时返回观景舱、切换气候或调整舒适度", 14, Color(0.72, 0.85, 0.95))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	vb.add_child(HSeparator.new())
	vb.add_child(UITheme.make_label("当前世界气候变体", 14, Color(0.55, 0.88, 1.0)))
	_weather_row = HBoxContainer.new()
	_weather_row.add_theme_constant_override("separation", 8)
	vb.add_child(_weather_row)

	vb.add_child(UITheme.make_label("虚拟航线尺度", 14, Color(0.55, 0.88, 1.0)))
	_route_row = HBoxContainer.new()
	_route_row.add_theme_constant_override("separation", 8)
	vb.add_child(_route_row)

	vb.add_child(HSeparator.new())

	_add_btn(vb, "继续漫游", true, func(): GameManager.set_paused(false))
	_add_btn(vb, "立即返回观景舱", false, func(): GameManager.return_to_observation_deck())
	_add_btn(vb, "前往下一世界", false, func(): GameManager.travel_to_next_world())
	_add_btn(vb, "舒适度与画质设置", false, func(): open_settings_requested.emit())
	_add_btn(vb, "返回世界图册主界面", false, func(): GameManager.return_to_menu())

func _add_btn(parent: VBoxContainer, txt: String, accent: bool, cb: Callable) -> void:
	var b := Button.new()
	b.text = txt
	UITheme.style_button(b, accent)
	b.pressed.connect(cb)
	parent.add_child(b)

func refresh_world_options() -> void:
	for c in _weather_row.get_children():
		c.queue_free()
	for c in _route_row.get_children():
		c.queue_free()

	var cfg := WorldRegistry.get_world(GameManager.active_world_id)
	if cfg.is_empty():
		return
	var labels: Dictionary = cfg.get("weather_labels", {})
	for w in cfg.get("weather_presets", []):
		var wid := str(w)
		var b := Button.new()
		b.text = str(labels.get(wid, wid))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_pill(b, wid == GameManager.active_weather)
		b.pressed.connect(func():
			GameManager.change_weather(wid)
			refresh_world_options()
		)
		_weather_row.add_child(b)

	var route_labels := {"near_view": "近景巡游", "cloud_pass": "云层穿行", "distant_tour": "远端漫游"}
	for r in cfg.get("route_profiles", []):
		var rid := str(r)
		var b := Button.new()
		b.text = str(route_labels.get(rid, rid))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_pill(b, rid == GameManager.active_route_scale)
		b.pressed.connect(func():
			GameManager.change_route_scale(rid)
			refresh_world_options()
		)
		_route_row.add_child(b)
