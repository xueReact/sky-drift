shader_type canvas_item;

// SKY DRIFT V4.0 — Silky Hand-Painted Liquid Ocean Waterline Shader
// Organic painterly wave crest, flowing watercolor foam ribbon, elongated silky sunlit sparkles,
// and seamless alpha fade all the way to 0.0 into the underwater sanctuary below (ZERO hard edge, ZERO dots!).

uniform vec3 shallow_col : source_color = vec3(0.14, 0.76, 0.80);
uniform vec3 deep_col : source_color = vec3(0.04, 0.36, 0.56);
uniform vec3 foam_col : source_color = vec3(0.97, 0.99, 1.0);
uniform vec3 sparkle_col : source_color = vec3(1.0, 0.96, 0.84);
uniform float wave_speed = 1.05;
uniform float splash_ripple_x = 0.5;
uniform float splash_strength : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * wave_speed;

	// Undulating organic hand-painted wave swell at the waterline
	float wave = sin(uv.x * 28.0 + t * 1.65) * 0.026
		+ sin(uv.x * 64.0 - t * 2.2) * 0.014
		+ cos(uv.x * 112.0 + t * 2.9) * 0.006;

	// Concentric splash ripple where traveler slices through the water surface!
	float dist_s = abs(uv.x - splash_ripple_x);
	float ripple = sin(dist_s * 150.0 - t * 9.5) * exp(-dist_s * 16.0) * 0.05 * splash_strength;

	float crest_y = 0.14 + wave + ripple;
	if (uv.y < crest_y) {
		discard;
	}

	float depth_t = clamp((uv.y - crest_y) / max(1.0 - crest_y, 0.01), 0.0, 1.0);
	vec3 col = mix(shallow_col, deep_col, smoothstep(0.0, 0.78, depth_t));

	// Organic elongated watercolor brushstroke shimmer (zero repeating polka dots!)
	float n1 = vnoise(vec2(uv.x * 46.0 + t * 0.7, uv.y * 14.0));
	float n2 = vnoise(vec2(uv.x * 92.0 - t * 0.9, uv.y * 28.0 + 4.2));
	float glint = smoothstep(0.68, 0.94, n1 * 0.55 + n2 * 0.45) * (1.0 - depth_t);
	col = mix(col, sparkle_col, glint * 0.42);

	// Crisp hand-painted white foam ribbon hugging the undulating crest
	float foam_band = smoothstep(0.062, 0.0, uv.y - crest_y);
	float foam_soft = smoothstep(0.32, 0.76, n1 * 0.65 + n2 * 0.35 + foam_band * 0.55);
	col = mix(col, foam_col, foam_band * foam_soft * 0.94);

	// Silky fade all the way to 0.0 alpha at bottom edge so it melts invisibly into the underwater sanctuary!
	float alpha = mix(0.76, 0.0, smoothstep(0.04, 0.94, depth_t));
	alpha = max(alpha, foam_band * 0.94);
	COLOR = vec4(col, alpha);
}
