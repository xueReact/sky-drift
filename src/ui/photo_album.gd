class_name PhotoAlbumPanel
extends Control
## Scenic Photo Atlas (风景图鉴): Displays player-captured real landscape photographs.

signal closed

var _grid: GridContainer
var _empty_label: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	refresh()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.78)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 80)
	margin.add_theme_constant_override("margin_right", 80)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 56)
	add_child(margin)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.08, 0.14, 0.94), Color(0.48, 0.80, 0.96, 0.35), 18, 26))
	margin.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	card.add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)
	var title := UITheme.make_label("风景图鉴 · 漫游影集", 24, Color(0.96, 0.99, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "返回"
	UITheme.style_button(close_btn, true)
	close_btn.pressed.connect(func(): closed.emit())
	header.add_child(close_btn)

	_empty_label = UITheme.make_label("尚未拍摄风景照片。在任意世界按 [C] 进入摄影模式，按 [空格 / 左键] 定格云端瞬间。", 16, Color(0.72, 0.82, 0.92))
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_empty_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(_grid)

func refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var photos := PhotoManager.get_photos()
	_empty_label.visible = photos.is_empty()

	for entry in photos:
		var item := PanelContainer.new()
		item.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.08, 0.12, 0.19, 0.9), Color(0.5, 0.78, 0.95, 0.25), 12, 12))
		var ivb := VBoxContainer.new()
		ivb.add_theme_constant_override("separation", 8)
		item.add_child(ivb)

		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(320, 180)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var img := Image.load_from_file(str(entry["path"]))
		if img:
			tex_rect.texture = ImageTexture.create_from_image(img)
		ivb.add_child(tex_rect)

		var row := HBoxContainer.new()
		var meta := UITheme.make_label("%s · %s" % [entry.get("world_name", ""), entry.get("note", "")], 14)
		meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(meta)
		var del := Button.new()
		del.text = "删除"
		UITheme.style_pill(del, false)
		var pid := str(entry["id"])
		del.pressed.connect(func():
			PhotoManager.delete_photo(pid)
			refresh()
		)
		row.add_child(del)
		ivb.add_child(row)
		_grid.add_child(item)
