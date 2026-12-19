shader_type canvas_item;

// Smooth painterly vertical edge feather so scenic parallax layers melt organically into the sky & sea!

uniform float fade_top : hint_range(0.0, 0.45) = 0.16;
uniform float fade_bottom : hint_range(0.0, 0.45) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float a_top = fade_top > 0.001 ? smoothstep(0.0, fade_top, UV.y) : 1.0;
	float a_bot = fade_bottom > 0.001 ? smoothstep(1.0, 1.0 - fade_bottom, UV.y) : 1.0;
	COLOR = vec4(tex.rgb, tex.a * a_top * a_bot);
}
