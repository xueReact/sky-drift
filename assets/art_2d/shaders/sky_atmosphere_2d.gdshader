shader_type canvas_item;

// SKY DRIFT V4.0 — Hand-Painted 2D Atmospheric Sky, Sunbeams & Starlit Aurora Overlay
// Smoothly grades the watercolor sky painting across Clear Day / Golden Sunset / Starlit Aurora Night!

uniform vec3 tint_top : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 tint_bottom : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 sun_ray_color : source_color = vec3(1.0, 0.94, 0.78);
uniform float sun_ray_strength : hint_range(0.0, 1.0) = 0.24;
uniform float night_stars : hint_range(0.0, 1.0) = 0.0;
uniform float saturation : hint_range(0.5, 1.5) = 1.04;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;

	// Vertical artistic color grading preserving watercolor paper luminosity
	vec3 grad_tint = mix(tint_top, tint_bottom, smoothstep(0.0, 1.0, UV.y));
	col *= grad_tint;

	// Subtle saturation boost
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);

	// Soft diagonal sunlit god-rays drifting across upper clouds
	float diag = UV.x * 0.85 - UV.y * 0.52;
	float r1 = sin(diag * 18.0 + TIME * 0.22) * 0.5 + 0.5;
	float r2 = sin(diag * 31.0 - TIME * 0.14 + 1.7) * 0.5 + 0.5;
	float ray = pow(r1 * 0.6 + r2 * 0.4, 2.6) * smoothstep(0.95, 0.15, UV.y);
	col += sun_ray_color * ray * sun_ray_strength;

	// Twinkling stars & soft emerald-sapphire aurora ribbon at night!
	if (night_stars > 0.01) {
		vec2 sg = floor(UV * vec2(150.0, 84.0));
		vec2 sf = fract(UV * vec2(150.0, 84.0)) - 0.5;
		float rnd = hash21(sg);
		float star = smoothstep(0.22, 0.02, length(sf)) * step(0.972, rnd);
		float twinkle = 0.55 + 0.45 * sin(TIME * (2.5 + rnd * 4.0) + rnd * 24.0);
		float upper_mask = smoothstep(0.75, 0.08, UV.y);
		col += vec3(0.86, 0.94, 1.0) * star * twinkle * upper_mask * night_stars * 0.95;

		// Ethereal aurora silk veil
		float aw = sin(UV.x * 5.2 + TIME * 0.28 + sin(UV.y * 4.0) * 0.6) * 0.5 + 0.5;
		float aband = smoothstep(0.58, 0.12, abs(UV.y - 0.28 + sin(UV.x * 3.1 + TIME * 0.15) * 0.06));
		vec3 aurora_col = mix(vec3(0.14, 0.86, 0.72), vec3(0.38, 0.46, 0.96), UV.x);
		col += aurora_col * aw * aband * night_stars * 0.26;
	}

	COLOR = vec4(col, tex.a);
}
