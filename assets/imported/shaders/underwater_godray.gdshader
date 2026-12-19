shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Volumetric Underwater Sun-Shafts (God Rays) piercing down into the turquoise Glass Cove reefs.

uniform vec3 ray_color : source_color = vec3(0.32, 0.92, 0.96);
uniform float intensity : hint_range(0.0, 2.0) = 0.52;

void fragment() {
	float v_fade = smoothstep(0.0, 0.28, UV.y) * smoothstep(1.0, 0.14, UV.y);
	float h_edge = sin(UV.x * 3.14159265);
	float fres = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.35);
	float shimmer = 0.70 + 0.30 * sin(UV.x * 16.0 + TIME * 0.95) * cos(UV.y * 5.0 - TIME * 0.6);
	float alpha = v_fade * h_edge * fres * shimmer * intensity;
	ALBEDO = ray_color;
	ALPHA = clamp(alpha, 0.0, 0.56);
}
