shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Silky flowing Aurora Borealis silk-ribbon curtains sweeping organically across the polar cosmos.
uniform vec3 color_low : source_color = vec3(0.10, 0.98, 0.58);
uniform vec3 color_high : source_color = vec3(0.52, 0.24, 0.98);
uniform float intensity : hint_range(0.2, 3.0) = 1.45;

void vertex() {
	float wave = sin(VERTEX.x * 0.014 + TIME * 0.45) * 26.0 + cos(VERTEX.x * 0.028 - TIME * 0.30) * 12.0;
	VERTEX.z += wave;
}

void fragment() {
	// Sweeping curved lower horizon ribbon edge + delicate upward vertical drapery fade
	float fold = sin(UV.x * 11.0 + TIME * 0.35) * 0.14 + sin(UV.x * 23.0 - TIME * 0.55) * 0.06;
	float y_shift = UV.y + fold;
	float bottom_glow = smoothstep(0.08, 0.24, y_shift);
	float top_fade = smoothstep(0.95, 0.24, y_shift);
	float h_fade = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	float silky_rays = 0.58 + 0.42 * sin(UV.x * 28.0 + TIME * 0.65 + sin(UV.x * 9.0 - TIME * 0.3) * 2.5);
	vec3 col = mix(color_low, color_high, smoothstep(0.20, 0.78, y_shift));
	ALBEDO = col * intensity * silky_rays;
	ALPHA = clamp(bottom_glow * top_fade * h_fade * silky_rays * 0.72, 0.0, 0.84);
}
