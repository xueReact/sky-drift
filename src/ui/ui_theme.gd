class_name UITheme
extends RefCounted
## Refined translucent glassmorphic gallery aesthetic for SKY DRIFT UI.

static func make_panel(bg: Color = Color(0.05, 0.08, 0.13, 0.80), border: Color = Color(0.55, 0.78, 0.94, 0.28), radius: int = 14, pad: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 12
	return sb

static func style_button(btn: Button, accent: bool = false) -> void:
	var base_bg := Color(0.16, 0.56, 0.74, 0.92) if accent else Color(0.09, 0.13, 0.20, 0.78)
	var hover_bg := Color(0.22, 0.68, 0.86, 0.98) if accent else Color(0.15, 0.22, 0.32, 0.92)
	var pressed_bg := Color(0.12, 0.44, 0.60, 1.0) if accent else Color(0.06, 0.10, 0.16, 0.95)
	var border := Color(0.56, 0.90, 1.0, 0.75) if accent else Color(0.65, 0.80, 0.95, 0.28)

	btn.add_theme_stylebox_override("normal", make_panel(base_bg, border, 10, 12))
	btn.add_theme_stylebox_override("hover", make_panel(hover_bg, Color(0.75, 0.94, 1.0, 0.75), 10, 12))
	btn.add_theme_stylebox_override("pressed", make_panel(pressed_bg, border, 10, 12))
	btn.add_theme_stylebox_override("focus", make_panel(hover_bg, Color(0.75, 0.94, 1.0, 0.85), 10, 12))
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_font_size_override("font_size", 17 if accent else 15)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func style_pill(btn: Button, selected: bool) -> void:
	var bg := Color(0.20, 0.64, 0.80, 0.90) if selected else Color(0.08, 0.12, 0.18, 0.68)
	var border := Color(0.62, 0.94, 1.0, 0.85) if selected else Color(0.55, 0.72, 0.88, 0.25)
	btn.add_theme_stylebox_override("normal", make_panel(bg, border, 20, 8))
	btn.add_theme_stylebox_override("hover", make_panel(Color(0.24, 0.70, 0.86, 0.95), Color(0.75, 0.95, 1.0, 0.85), 20, 8))
	btn.add_theme_stylebox_override("pressed", make_panel(bg, border, 20, 8))
	btn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
	btn.add_theme_font_size_override("font_size", 14)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func make_label(text: String, size: int = 16, col: Color = Color(0.94, 0.97, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
