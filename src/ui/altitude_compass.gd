class_name AltitudeCompass
extends Control
## SKY DRIFT V5.0 — Bespoke Vector-Drawn Atelier Vertical Altitude Compass & Mode Emblem (GRIS / Monument Valley style)
## Replaces generic progress bars with an artistic champagne-gold vertical hairline instrument,
## delicate diamond altitude ticks (Summit / Horizon / Waterline / Deep Sanctuary),
## and a custom vector flight-posture emblem (Wing / Dive Chevron / Liquid Wave / Cloud Star).

var normalized_alt: float = 0.0 # 0.0 = Summit, 0.72 = Waterline, 1.0 = Deep Sanctuary
var current_state: int = 0
var speed_mult: float = 1.0
var _smooth_alt: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(76, 340)

func update_telemetry(state: int, progress: float, sm: float) -> void:
	current_state = state
	speed_mult = sm
	# Map summit(0) -> waterline(0.72) -> underwater(0.95)
	if state == Motion2D.State.UNDERWATER_SWIM:
		normalized_alt = 0.90
	elif state == Motion2D.State.SURFACE_FLOAT:
		normalized_alt = 0.74
	elif state == Motion2D.State.CLOUD_SURF:
		normalized_alt = 0.70
	else:
		normalized_alt = clampf(progress * 0.72, 0.0, 0.72)

func _process(delta: float) -> void:
	_time += delta
	_smooth_alt = lerpf(_smooth_alt, normalized_alt, 1.0 - exp(-8.0 * delta))
	queue_redraw()

func _draw() -> void:
	var cx := size.x * 0.56
	var top_y := 58.0
	var bot_y := size.y - 46.0
	var h := bot_y - top_y
	var gold := Color(0.95, 0.84, 0.58, 0.78)
	var ivory_soft := Color(0.98, 0.96, 0.92, 0.35)

	# 1. Delicate top Mode Emblem (custom geometric vector icon!)
	_draw_mode_emblem(Vector2(cx, 24.0), gold)

	# 2. Hairline vertical compass rail + soft drop shadow
	draw_line(Vector2(cx + 1.0, top_y), Vector2(cx + 1.0, bot_y), Color(0.02, 0.04, 0.08, 0.45), 2.0, true)
	draw_line(Vector2(cx, top_y), Vector2(cx, bot_y), ivory_soft, 1.4, true)

	# 3. Delicate milestone ticks (Summit, Mid-Sky, Waterline/Cloud-Sea, Deep Sanctuary)
	for t_mark in [0.0, 0.36, 0.72, 1.0]:
		var my := top_y + h * float(t_mark)
		var is_surface: bool = absf(float(t_mark) - 0.72) < 0.01
		var half_w := 9.0 if is_surface else 5.0
		var col := Color(0.56, 0.94, 0.98, 0.85) if is_surface else Color(0.95, 0.86, 0.66, 0.55)
		draw_line(Vector2(cx - half_w, my), Vector2(cx + half_w, my), col, 1.5 if is_surface else 1.1, true)

	# 4. Luminous filled champagne trail from Summit down to current altitude
	var cur_y := top_y + h * _smooth_alt
	draw_line(Vector2(cx, top_y), Vector2(cx, cur_y), Color(0.96, 0.84, 0.56, 0.88), 2.2, true)

	# 5. Live pulsing Diamond Marker at current altitude!
	var pulse := 1.0 + sin(_time * 4.2) * 0.14
	var r := 6.5 * pulse
	var pts := PackedVector2Array([
		Vector2(cx, cur_y - r),
		Vector2(cx + r, cur_y),
		Vector2(cx, cur_y + r),
		Vector2(cx - r, cur_y),
	])
	draw_colored_polygon(pts, Color(1.0, 0.96, 0.84, 0.96))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.92, 0.72, 0.38, 0.95), 1.4, true)

	# Outer halo diamond
	var r2 := r + 4.5
	var hpts := PackedVector2Array([
		Vector2(cx, cur_y - r2),
		Vector2(cx + r2, cur_y),
		Vector2(cx, cur_y + r2),
		Vector2(cx - r2, cur_y),
		Vector2(cx, cur_y - r2),
	])
	draw_polyline(hpts, Color(1.0, 0.92, 0.70, 0.35), 1.0, true)

	# 6. Delicate bottom speed-scale badge tick
	var font := ThemeDB.fallback_font
	if font:
		var spd_txt := "%.1f×" % speed_mult
		draw_string(font, Vector2(cx - 17.0, size.y - 14.0), spd_txt, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 12, Color(0.98, 0.92, 0.78, 0.90))

func _draw_mode_emblem(c: Vector2, col: Color) -> void:
	# Soft luminous circular filigree ring
	draw_arc(c, 15.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.42), 1.2, true)
	draw_circle(c, 14.0, Color(0.05, 0.09, 0.16, 0.55))

	match current_state:
		Motion2D.State.PARAGLIDER:
			# Graceful arched silk canopy wing + V suspension lines
			draw_arc(c + Vector2(0, 4), 10.0, PI * 1.12, PI * 1.88, 18, Color(1.0, 0.82, 0.54, 0.98), 2.2, true)
			draw_line(c + Vector2(-8, -1), c + Vector2(0, 8), Color(1.0, 0.95, 0.86, 0.75), 1.1, true)
			draw_line(c + Vector2(8, -1), c + Vector2(0, 8), Color(1.0, 0.95, 0.86, 0.75), 1.1, true)
		Motion2D.State.FREEFALL, Motion2D.State.EDGE_LEAP:
			# Sleek double aero-dive chevrons pointing down
			for dy in [-3.5, 2.5]:
				draw_polyline(PackedVector2Array([c + Vector2(-6, dy - 2), c + Vector2(0, dy + 4), c + Vector2(6, dy - 2)]), Color(1.0, 0.94, 0.80, 0.95), 1.8, true)
		Motion2D.State.UNDERWATER_SWIM, Motion2D.State.SURFACE_FLOAT:
			# Flowing aquatic wave curve
			var wpts := PackedVector2Array()
			for i in range(11):
				var t := float(i) / 10.0
				wpts.append(c + Vector2(lerpf(-9.0, 9.0, t), sin(t * TAU + _time * 3.0) * 3.2))
			draw_polyline(wpts, Color(0.52, 0.95, 1.0, 0.96), 2.0, true)
		Motion2D.State.CLOUD_SURF:
			# Four-point golden star
			var star := PackedVector2Array([
				c + Vector2(0, -8), c + Vector2(2.5, -2.5), c + Vector2(8, 0), c + Vector2(2.5, 2.5),
				c + Vector2(0, 8), c + Vector2(-2.5, 2.5), c + Vector2(-8, 0), c + Vector2(-2.5, -2.5),
			])
			draw_colored_polygon(star, Color(1.0, 0.88, 0.62, 0.96))
		_:
			# Poised cliff diamond
			var d := PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)])
			draw_colored_polygon(d, Color(0.98, 0.92, 0.78, 0.92))
