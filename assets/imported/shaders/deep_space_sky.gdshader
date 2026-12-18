shader_type sky;

// Deep space cosmic starfield + subtle Milky Way band for Lunar Tranquility (zero earthly trees/lights!)
uniform vec3 zenith_color : source_color = vec3(0.008, 0.014, 0.032);
uniform vec3 horizon_color : source_color = vec3(0.016, 0.026, 0.058);
uniform vec3 nebula_color : source_color = vec3(0.10, 0.18, 0.34);
uniform float star_density : hint_range(50.0, 400.0) = 210.0;

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = clamp(d.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 bg = mix(horizon_color, zenith_color, pow(up, 0.7));

	// Subtle inclined Milky Way band across the cosmos
	float gal_plane = abs(dot(d, normalize(vec3(0.35, 0.62, -0.70))));
	float mw = exp(-gal_plane * gal_plane * 14.0);
	bg += nebula_color * mw * 0.38;

	// Multi-scale crisp stars with warm/cool color tint
	vec3 cell1 = floor(d * star_density);
	float r1 = hash31(cell1);
	if (r1 > 0.992) {
		vec3 f1 = fract(d * star_density) - 0.5;
		float star = smoothstep(0.24, 0.02, length(f1));
		float bright = (r1 - 0.992) / 0.008;
		vec3 scol = mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.92, 0.78), hash31(cell1 + 7.1));
		bg += scol * star * (0.65 + 1.8 * bright);
	}
	vec3 cell2 = floor(d * (star_density * 2.1));
	float r2 = hash31(cell2 + 31.4);
	if (r2 > 0.994) {
		vec3 f2 = fract(d * (star_density * 2.1)) - 0.5;
		float star2 = smoothstep(0.20, 0.02, length(f2));
		bg += vec3(0.85, 0.92, 1.0) * star2 * 0.55;
	}

	COLOR = bg;
}
