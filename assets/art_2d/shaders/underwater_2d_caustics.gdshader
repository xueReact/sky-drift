shader_type canvas_item;

// SKY DRIFT V4.0 — Living Underwater Caustics, Sunbeams & Gentle Liquid Wave Distortion
// Brings the hand-painted underwater sanctuary alive with dancing turquoise light rays & rippling kelp!

uniform vec3 ray_tint : source_color = vec3(0.45, 0.96, 1.0);
uniform float ray_intensity : hint_range(0.0, 1.0) = 0.28;
uniform float sway_amount : hint_range(0.0, 0.015) = 0.0028;

void fragment() {
	float t = TIME;
	// Gentle underwater fluid refraction shimmer
	vec2 wuv = UV;
	wuv.x += sin(UV.y * 16.0 + t * 1.35) * sway_amount;
	wuv.y += cos(UV.x * 12.0 - t * 1.1) * sway_amount * 0.6;

	vec4 tex = texture(TEXTURE, clamp(wuv, vec2(0.002), vec2(0.998)));
	vec3 col = tex.rgb;

	// Diagonal shimmering sun-shafts pouring down from the top surface!
	float tilt = UV.x * 1.15 - UV.y * 0.36;
	float b1 = sin(tilt * 16.0 + t * 0.65) * 0.5 + 0.5;
	float b2 = sin(tilt * 27.0 - t * 0.48 + 2.1) * 0.5 + 0.5;
	float rays = pow(b1 * 0.55 + b2 * 0.45, 2.8) * smoothstep(0.95, 0.05, UV.y);

	// Subtle dancing seabed caustic highlights near the sandy bottom
	float c1 = sin(UV.x * 42.0 + t * 1.4 + sin(UV.y * 22.0 - t)) * 0.5 + 0.5;
	float c2 = cos(UV.x * 31.0 - t * 1.2 + cos(UV.y * 19.0 + t * 0.8)) * 0.5 + 0.5;
	float caustic = smoothstep(0.62, 0.96, c1 * c2 * 1.7) * smoothstep(0.42, 0.88, UV.y);

	col += ray_tint * (rays * ray_intensity + caustic * 0.16);
	COLOR = vec4(col, tex.a);
}
