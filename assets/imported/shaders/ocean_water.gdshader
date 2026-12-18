shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Vibrant Glass Cove ocean shader: Gerstner swells, luminous turquoise shallows,
// deep sapphire bay, crisp shoreline foam, Fresnel sky mirror, and sunlit sparkles.

uniform vec3 shallow_color : source_color = vec3(0.06, 0.78, 0.80);
uniform vec3 deep_color : source_color = vec3(0.02, 0.22, 0.44);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.0);
uniform float wave_amp : hint_range(0.0, 2.0) = 0.36;
uniform float wave_speed : hint_range(0.0, 3.0) = 0.90;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.14;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.06;
uniform float beers_law : hint_range(0.02, 2.0) = 0.12;
uniform float foam_depth : hint_range(0.1, 4.0) = 1.8;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.48;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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

float wave_height(vec2 xz, float t) {
	float h = 0.0;
	h += sin(dot(xz, vec2(0.075, 0.052)) + t * 1.15) * 0.46;
	h += sin(dot(xz, vec2(-0.048, 0.092)) + t * 1.42) * 0.30;
	h += sin(dot(xz, vec2(0.145, -0.11)) + t * 1.85) * 0.15;
	h += (vnoise(xz * 0.12 + vec2(t * 0.35, -t * 0.25)) - 0.5) * 0.32;
	return h * wave_amp;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float h = wave_height(wp.xz, t);
	VERTEX.y += h;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	float e = 0.45;
	float hx = wave_height(wp.xz + vec2(e, 0.0), t);
	float hz = wave_height(wp.xz + vec2(0.0, e), t);
	NORMAL = normalize(vec3(h - hx, e, h - hz));
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 uv1 = world_pos.xz * 0.14 + vec2(t * 0.18, t * 0.11);
	vec2 uv2 = world_pos.xz * 0.28 + vec2(-t * 0.14, t * 0.22);

	float n1 = vnoise(uv1 * 2.2);
	float n2 = vnoise(uv2 * 3.1);
	float n3 = vnoise(world_pos.xz * 0.55 - vec2(t * 0.4, -t * 0.3));
	vec3 detail_n = normalize(vec3((n1 - n2) * normal_strength, 1.0, (n2 - n3) * normal_strength));
	NORMAL = normalize(mix(NORMAL, detail_n, 0.45));

	float depth_raw = texture(depth_texture, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_p.xyz /= view_p.w;
	float linear_depth = -view_p.z;
	float water_depth = max(0.0, linear_depth - (-VERTEX.z));

	float absorption = exp(-water_depth * beers_law);
	vec3 water_col = mix(deep_color, shallow_color, clamp(absorption, 0.0, 1.0));
	// Subtle sunlit caustic brightness shimmer in the lagoon
	float caustic = smoothstep(0.55, 0.92, n1 * n2 * 1.9);
	water_col += vec3(0.08, 0.24, 0.26) * caustic * clamp(absorption, 0.15, 1.0);

	float foam_edge = 1.0 - smoothstep(0.0, foam_depth, water_depth);
	float foam_pattern = smoothstep(0.35, 0.75, n1 * 0.55 + n3 * 0.45 + foam_edge * 0.58);
	float foam_mask = clamp(foam_edge * foam_pattern * 1.25, 0.0, 1.0);

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.5);
	vec3 final_col = mix(water_col, foam_color, foam_mask);
	final_col = mix(final_col, vec3(0.58, 0.88, 0.98), fresnel * 0.42);

	ALBEDO = final_col;
	ROUGHNESS = mix(roughness_val, 0.52, foam_mask);
	METALLIC = metallic_val * (1.0 - foam_mask);
	SPECULAR = 0.78;
	ALPHA = clamp(mix(0.84, 0.97, 1.0 - absorption * 0.55) + foam_mask * 0.16, 0.0, 1.0);
}
