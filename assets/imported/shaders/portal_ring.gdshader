shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Fantasy luminous protection ring / departure portal energy shader.
uniform vec3 primary_color : source_color = vec3(0.32, 0.88, 1.0);
uniform vec3 accent_color : source_color = vec3(0.95, 0.85, 0.48);
uniform float intensity : hint_range(0.1, 4.0) = 1.6;
uniform float speed : hint_range(0.0, 4.0) = 1.2;

void fragment() {
	float sweep = sin(UV.x * 18.8495 - TIME * speed * 3.0) * 0.5 + 0.5;
	float pulse = 0.72 + 0.28 * sin(TIME * 2.1 + UV.y * 6.283);
	float edge = sin(UV.y * 3.14159);
	vec3 col = mix(primary_color, accent_color, sweep * 0.45) * intensity * pulse;
	ALBEDO = col;
	ALPHA = clamp(edge * (0.45 + 0.55 * sweep), 0.0, 1.0);
}
