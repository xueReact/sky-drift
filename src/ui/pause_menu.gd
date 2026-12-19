class_name PauseMenu
extends Control
## SKY DRIFT V5.0 — Atelier Frosted Watercolor Pause Menu with Instant 4-World Switching & Live Weather Pills.

signal open_settings_requested

var _world_row: HBoxContainer
var _weather_row: HBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.06, 0.11, 0.62)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(500, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.07, 0.09, 0.15, 0.92), Color(0.95, 0.84, 0.58, 0.45), 18, 28))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := UITheme.make_label("S K Y   D R I F T", 24, UITheme.IVORY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := UITheme.make_label("云 端 漫 游  ·  暂 停", 13, UITheme.GOLD)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	vb.add_child(HSeparator.new())
	vb.add_child(UITheme.make_label("切换境域", 13, UITheme.GOLD))
	_world_row = HBoxContainer.new()
	_world_row.add_theme_constant_override("separation", 8)
	vb.add_child(_world_row)

	vb.add_child(UITheme.make_label("天色与时段", 13, UITheme.GOLD))
	_weather_row = HBoxContainer.new()
	_weather_row.add_theme_constant_override("separation", 8)
	vb.add_child(_weather_row)

	vb.add_child(HSeparator.new())

	_add_btn(vb, "继续漫游", true, func(): GameManager.set_paused(false))
	_add_btn(vb, "返回出发观景台", false, func(): GameManager.return_to_observation_deck())
	_add_btn(vb, "舒适度与画质", false, func(): open_settings_requested.emit())
	_add_btn(vb, "返回画卷主界面", false, func(): GameManager.return_to_menu())

func _add_btn(parent: VBoxContainer, txt: String, accent: bool, cb: Callable) -> void:
	var b := Button.new()
	b.text = txt
	UITheme.style_button(b, accent)
	b.pressed.connect(cb)
	parent.add_child(b)

func refresh_world_options() -> void:
	for c in _world_row.get_children():
		c.queue_free()
	for c in _weather_row.get_children():
		c.queue_free()

	for wcfg in WorldRegistry.worlds:
		var wid := str(wcfg["id"])
		var b := Button.new()
		b.text = str(wcfg["display_name"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_pill(b, wid == GameManager.active_world_id)
		b.pressed.connect(func():
			GameManager.enter_world(wid)
		)
		_world_row.add_child(b)

	var cfg := WorldRegistry.get_world(GameManager.active_world_id)
	if cfg.is_empty():
		return
	var labels: Dictionary = cfg.get("weather_labels", {})
	for w in cfg.get("weather_presets", []):
		var weather_id := str(w)
		var b := Button.new()
		b.text = str(labels.get(weather_id, weather_id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_pill(b, weather_id == GameManager.active_weather)
		b.pressed.connect(func():
			GameManager.change_weather(weather_id)
			refresh_world_options()
		)
		_weather_row.add_child(b)
