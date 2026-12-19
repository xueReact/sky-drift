shader_type canvas_item;

// Organic screen-space underwater depth & subtle drifting caustic veil + smooth lens water-film shimmer
// (Zero uniform dot grids — pure natural optical immersion!)

uniform float underwater_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wet_lens : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float edge = length((uv - 0.5) * vec2(1.42, 1.0));
	float vig = smoothstep(0.30, 0.98, edge);

	// Soft aquatic teal peripheral depth + subtle organic moving light ribbons
	float w1 = sin(uv.x * 9.5 + TIME * 1.15 + sin(uv.y * 7.2 - TIME * 0.85)) * 0.5 + 0.5;
	float w2 = sin(uv.x * 14.0 - TIME * 0.9 + cos(uv.y * 11.0 + TIME * 1.1)) * 0.5 + 0.5;
	float caustic_veil = smoothstep(0.45, 0.95, w1 * w2 * 1.6);

	vec3 uw_col = mix(vec3(0.02, 0.36, 0.50), vec3(0.18, 0.84, 0.92), caustic_veil * 0.45);
	float uw_alpha = underwater_amount * (0.10 + vig * 0.24 + caustic_veil * 0.05);

	// Delicate translucent water-film sheen along edges right after breaching the surface
	float film = wet_lens * vig * (0.12 + 0.08 * w1);
	vec3 col = mix(uw_col, vec3(0.76, 0.93, 1.0), clamp(film * 2.0, 0.0, 1.0));
	COLOR = vec4(col, clamp(uw_alpha + film, 0.0, 0.42));
}
