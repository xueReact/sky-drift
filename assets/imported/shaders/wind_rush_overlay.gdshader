shader_type canvas_item;

// Subtle cinematic radial airflow streamlines & peripheral air-pressure feel during high-speed freefall.
// Completely clean & zero-clutter; fades smoothly to 0 when standing still, gliding slowly, or in comfort mode.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 streak_color : source_color = vec3(0.86, 0.95, 1.0);

float hash(float n) {
	return fract(sin(n) * 43758.5453123);
}

void fragment() {
	if (intensity <= 0.01) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = UV - vec2(0.5);
		p.x *= 1.777; // 16:9 aspect balance
		float r = length(p);
		float angle = atan(p.y, p.x);

		// Fine angular wind rays around outer periphery only (center 60% completely crystal clear!)
		float rays = floor((angle + 3.14159) / 6.28318 * 88.0);
		float rnd = hash(rays * 13.7);
		float wave = sin(r * 18.0 - TIME * (18.0 + rnd * 14.0) + rnd * 25.0);
		float streak = smoothstep(0.65, 0.98, wave) * smoothstep(0.35, 0.85, hash(rays * 3.1 + floor(TIME * 6.0)));

		float edge_mask = smoothstep(0.42, 0.94, r);
		float alpha = streak * edge_mask * intensity * 0.28;

		// Soft subtle aerodynamic peripheral air-glow
		float vignette = smoothstep(0.55, 1.12, r) * intensity * 0.14;
		COLOR = vec4(streak_color, clamp(alpha + vignette, 0.0, 0.42));
	}
}
