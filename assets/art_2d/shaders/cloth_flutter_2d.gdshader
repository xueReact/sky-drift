shader_type canvas_item;

// SKY DRIFT V4.0 — Organic Painterly Wind Flutter & Underwater Cloth/Tentacle Sway
// Gives hand-painted sprites subtle living motion (billowing paraglider silk, wind-blown hair, pulsing jellyfish)!

uniform float flutter_speed = 6.0;
uniform float flutter_amp = 0.008;
uniform float vertical_bias = 0.0;

void vertex() {
	float mask = clamp(1.0 - UV.y * 0.6 + vertical_bias, 0.0, 1.0);
	float w = sin(TIME * flutter_speed + UV.x * 8.0 + UV.y * 5.0);
	VERTEX.x += w * flutter_amp * 120.0 * mask;
	VERTEX.y += cos(TIME * (flutter_speed * 0.8) + UV.x * 6.0) * flutter_amp * 65.0 * mask;
}
