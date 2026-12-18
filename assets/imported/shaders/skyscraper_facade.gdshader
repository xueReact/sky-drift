shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Architectural glass curtain-wall skyscraper shader:
// Shimmering sky-reflective metallic glass in daylight; warm gold & cyber-cyan glowing windows at night!

uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 glass_day_color : source_color = vec3(0.24, 0.36, 0.48);
uniform vec3 frame_color : source_color = vec3(0.10, 0.13, 0.18);
uniform vec3 neon_accent : source_color = vec3(0.15, 0.85, 1.0);
uniform float tile_x = 8.0;
uniform float tile_y = 26.0;
uniform float seed = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345) + seed * 17.13);
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 grid = vec2(UV.x * tile_x, UV.y * tile_y);
	vec2 id = floor(grid);
	vec2 f = fract(grid);

	// Crisp high-density architectural curtain-wall glass & mullions
	float is_window = step(0.14, f.x) * step(f.x, 0.86) * step(0.22, f.y) * step(f.y, 0.84);
	float rnd = hash21(id);
	float floor_band = hash21(vec2(id.y, seed));
	float lit_mask = step(0.56, rnd * 0.72 + floor_band * 0.28) * is_window;

	// Mix warm golden office glow, cool white, and cyber neon accents
	vec3 warm_win = vec3(1.0, 0.78, 0.45);
	vec3 cool_win = vec3(0.68, 0.90, 1.0);
	vec3 win_glow = mix(warm_win, cool_win, step(0.66, rnd));
	if (rnd > 0.93) {
		win_glow = neon_accent;
	}

	vec3 day_col = mix(frame_color, glass_day_color * (0.78 + 0.35 * rnd), is_window);
	vec3 night_col = mix(frame_color * 0.35, vec3(0.03, 0.05, 0.10), is_window);
	ALBEDO = mix(day_col, night_col, night_factor);
	METALLIC = mix(0.45, 0.88, is_window);
	ROUGHNESS = mix(0.48, 0.08, is_window);

	float em_strength = mix(0.04, 1.95, night_factor) * lit_mask * (0.45 + 0.55 * hash21(id + 9.2));
	float crown = smoothstep(0.98, 0.996, UV.y) * mix(0.2, 2.8, night_factor);
	EMISSION = win_glow * em_strength + neon_accent * crown;
}
