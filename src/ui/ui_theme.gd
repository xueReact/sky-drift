class_name UITheme
extends RefCounted
## SKY DRIFT V5.0 — Atelier / GRIS / Monument Valley Art-Book UI Design System
## Replaces generic game boxes with warm ivory-and-burnished-gold filigree frosted watercolor panels,
## luminous hairline dividers, and tactile hover states.

const IVORY := Color(0.99, 0.97, 0.93)
const GOLD := Color(0.92, 0.78, 0.52)
const GOLD_SOFT := Color(0.92, 0.78, 0.52, 0.48)
const GLASS_DARK := Color(0.06, 0.09, 0.16, 0.66)
const GLASS_HOVER := Color(0.11, 0.17, 0.28, 0.80)
const GLASS_ACTIVE := Color(0.86, 0.70, 0.44, 0.24)

static func make_panel(bg: Color = GLASS_DARK, border: Color = GOLD_SOFT, radius: int = 12, pad: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.02, 0.04, 0.09, 0.34)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb

static func style_button(btn: Button, accent: bool = false) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base_bg := Color(0.84, 0.66, 0.38, 0.90) if accent else GLASS_DARK
	var hov_bg := Color(0.94, 0.76, 0.46, 0.98) if accent else GLASS_HOVER
	var prs_bg := Color(0.72, 0.54, 0.28, 0.95) if accent else Color(0.08, 0.12, 0.22, 0.90)
	var brd := Color(1.0, 0.93, 0.76, 0.90) if accent else GOLD_SOFT

	var sb_n := make_panel(base_bg, brd, 28 if accent else 10, 12)
	var sb_h := make_panel(hov_bg, Color(1.0, 0.95, 0.80, 0.95), 28 if accent else 10, 12)
	var sb_p := make_panel(prs_bg, brd, 28 if accent else 10, 12)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_color_override("font_color", Color(0.10, 0.08, 0.06) if accent else IVORY)
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.04) if accent else Color.WHITE)
	btn.add_theme_font_size_override("font_size", 16)

static func style_pill(btn: Button, selected: bool) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg := Color(0.92, 0.78, 0.52, 0.28) if selected else Color(0.06, 0.09, 0.16, 0.52)
	var brd := Color(0.98, 0.88, 0.66, 0.95) if selected else Color(0.95, 0.92, 0.86, 0.28)
	var sb := make_panel(bg, brd, 18, 7)
	sb.content_margin_left = 15
	sb.content_margin_right = 15
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", make_panel(Color(0.92, 0.78, 0.52, 0.36), Color(1.0, 0.93, 0.75, 0.95), 18, 7))
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86) if selected else Color(0.90, 0.92, 0.95))
	btn.add_theme_font_size_override("font_size", 13)

static func make_label(text: String, size: int = 16, col: Color = IVORY) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
