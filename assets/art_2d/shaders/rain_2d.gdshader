shader_type canvas_item;

// SKY DRIFT V5.0 — Makoto Shinkai Multi-Layer Diagonal Anime Rain & Neon Bokeh Glints

uniform vec3 rain_color : source_color = vec3(0.76, 0.90, 1.0);
uniform float intensity : hint_range(0.0, 1.5) = 0.85;
uniform float wind_slant = 0.22;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float rain_layer(vec2 uv, float cols, float speed, float seed) {
	vec2 p = uv;
	p.x += p.y * wind_slant;
	p.y -= TIME * speed;
	vec2 id = floor(vec2(p.x * cols, p.y * (cols * 0.28)));
	vec2 gv = fract(vec2(p.x * cols, p.y * (cols * 0.28)));
	float rnd = hash21(id + seed);
	if (rnd < 0.72) {
		return 0.0;
	}
	float x_off = (hash21(id + seed + 17.3) - 0.5) * 0.5;
	float dx = abs(gv.x - 0.5 - x_off);
	float streak = smoothstep(0.055, 0.008, dx) * smoothstep(0.0, 0.28, gv.y) * smoothstep(1.0, 0.65, gv.y);
	return streak * (0.45 + 0.55 * rnd);
}

void fragment() {
	float r1 = rain_layer(UV, 46.0, 1.85, 1.1);
	float r2 = rain_layer(UV, 78.0, 1.35, 7.4) * 0.65;
	float r3 = rain_layer(UV, 118.0, 0.95, 19.2) * 0.40;
	float total = clamp((r1 + r2 + r3) * intensity, 0.0, 0.78);
	// Subtle warm sakura-cyan neon iridescence catching the rain streaks!
	vec3 col = mix(rain_color, vec3(1.0, 0.68, 0.86), sin(UV.x * 6.0 + TIME * 0.5) * 0.25 + 0.25);
	COLOR = vec4(col, total * 0.58);
}
