shader_type canvas_item;

// SKY DRIFT V5.0 — Organic Liquid Mirror Neon Canal Shader
// Renders rich, rain-rippled upside-down city neon reflections (electric cyan, sakura magenta, warm lantern gold)
// with organic FBM shimmer waves and zero geometric dots!

uniform vec3 base_water : source_color = vec3(0.025, 0.045, 0.12);
uniform vec3 neon_a : source_color = vec3(0.16, 0.86, 0.98);
uniform vec3 neon_b : source_color = vec3(0.98, 0.36, 0.66);
uniform vec3 neon_c : source_color = vec3(1.0, 0.76, 0.34);

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Layered organic liquid ripples
	float rip = (vnoise(vec2(uv.x * 16.0, uv.y * 46.0 - t * 2.1)) - 0.5) * 0.028
	          + (vnoise(vec2(uv.x * 32.0 + t * 0.5, uv.y * 92.0 + t * 1.4)) - 0.5) * 0.012;
	vec2 ruv = vec2(uv.x + rip, uv.y);

	vec3 col = mix(base_water * 1.65, base_water * 0.45, smoothstep(0.0, 0.85, uv.y));

	// Shimmering vertical reflected skyscraper neon columns (irregular natural spacing!)
	float col_a = pow(vnoise(vec2(ruv.x * 22.0 + 1.3, 0.4)), 2.8);
	float col_b = pow(vnoise(vec2(ruv.x * 28.0 + 7.1, 2.2)), 3.2);
	float col_c = pow(vnoise(vec2(ruv.x * 36.0 + 13.7, 5.1)), 3.0);

	float wave_band = 0.52 + 0.48 * vnoise(vec2(ruv.x * 18.0, uv.y * 74.0 - t * 3.4));
	float depth_fade = smoothstep(0.96, 0.04, uv.y);

	col += neon_a * col_a * wave_band * depth_fade * 0.95;
	col += neon_b * col_b * wave_band * depth_fade * 0.85;
	col += neon_c * col_c * wave_band * depth_fade * 0.90;

	// Delicate horizontal liquid highlight threads (never circular dots!)
	float streak = vnoise(vec2(uv.x * 24.0 + t * 0.35, uv.y * 120.0 - t * 1.8));
	col += vec3(0.70, 0.88, 1.0) * smoothstep(0.76, 0.92, streak) * 0.18 * depth_fade;

	COLOR = vec4(col, 0.97);
}
