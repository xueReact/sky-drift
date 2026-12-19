shader_type canvas_item;

// SKY DRIFT V5.0 — Sweeping Silk-Curtain Aurora Borealis & Crisp Starlit Sky Shader

uniform vec3 aurora_a : source_color = vec3(0.10, 0.96, 0.72);
uniform vec3 aurora_b : source_color = vec3(0.36, 0.42, 0.98);
uniform vec3 aurora_c : source_color = vec3(0.90, 0.34, 0.76);
uniform float strength : hint_range(0.0, 1.5) = 1.15;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.28;

	// Deep starlit midnight indigo-to-fjord-teal sky gradient
	vec3 sky = mix(vec3(0.015, 0.032, 0.09), vec3(0.045, 0.11, 0.22), smoothstep(0.0, 0.95, uv.y));

	// Twinkling crisp northern starfield (2 scales for natural depth)
	vec2 sg1 = floor(uv * vec2(210.0, 118.0));
	vec2 sf1 = fract(uv * vec2(210.0, 118.0)) - 0.5;
	float r1 = hash21(sg1);
	float star1 = smoothstep(0.22, 0.02, length(sf1)) * step(0.972, r1);
	float twk1 = 0.55 + 0.45 * sin(TIME * (1.8 + r1 * 4.5) + r1 * 28.0);
	sky += vec3(0.88, 0.95, 1.0) * star1 * twk1 * smoothstep(0.82, 0.04, uv.y);

	// 3 continuous sweeping silk curtains of Northern Lights with fine vertical solar-wind striations!
	vec3 aur = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float sweep = 0.18 + fi * 0.13
			+ sin(uv.x * (2.6 + fi * 0.9) + t * (0.7 + fi * 0.25) + fi * 1.9) * 0.095
			+ cos(uv.x * (5.4 - fi * 0.8) - t * 0.55) * 0.035;
		float dy = uv.y - sweep;

		// Luminous crisp lower rim fanning gracefully upward into sheer velvet sky
		float band = smoothstep(-0.28, -0.01, dy) * smoothstep(0.045, -0.012, dy);
		// Fine vertical silk folds using layered organic noise instead of chunky sine blobs!
		float folds = 0.45 + 0.55 * vnoise(vec2(uv.x * (24.0 + fi * 10.0) + t * 0.9, fi * 7.3 + dy * 1.6));
		float micro_rays = 0.65 + 0.35 * vnoise(vec2(uv.x * (68.0 + fi * 18.0) - t * 1.3, fi * 3.1));
		float shimmer = folds * micro_rays;

		// Color transitions naturally from bright emerald at lower edge -> cobalt -> rose-violet at top!
		float alt = clamp((-dy) / 0.26, 0.0, 1.0);
		vec3 c_col = mix(aurora_a, mix(aurora_b, aurora_c, smoothstep(0.35, 0.95, alt)), smoothstep(0.08, 0.72, alt));
		aur += c_col * band * shimmer * (0.62 - fi * 0.10);
	}

	COLOR = vec4(sky + aur * strength, 1.0);
}
