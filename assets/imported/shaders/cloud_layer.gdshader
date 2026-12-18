shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Soft luminous volumetric-style cloud puff billboarding with sun rim-light and reveal dissolve.
uniform vec3 cloud_color : source_color = vec3(0.98, 0.97, 0.95);
uniform vec3 shadow_color : source_color = vec3(0.64, 0.72, 0.84);
uniform float opacity : hint_range(0.0, 1.0) = 0.72;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float drift_speed : hint_range(0.0, 1.0) = 0.04;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float r = length(centered);
	float n = fbm(UV * 3.8 + vec2(TIME * drift_speed, TIME * drift_speed * 0.4));
	float mask = smoothstep(0.95, 0.22, r + (n - 0.48) * 0.55);
	float fade = mask * (1.0 - dissolve) * opacity;
	float light_grad = clamp(1.0 - UV.y * 0.65 + n * 0.28, 0.0, 1.0);
	ALBEDO = mix(shadow_color, cloud_color, light_grad);
	ALPHA = clamp(fade, 0.0, 1.0);
}
