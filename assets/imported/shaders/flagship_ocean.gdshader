shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

// SKY DRIFT V3.0 Flagship Photorealistic Ocean Shader
// Features: 6-wave Gerstner displacement, analytical wave tangents, dual scrolling micro-ripples,
// real screen-space underwater refraction, Beer-Lambert depth absorption, sun-backlit emerald SSS,
// animated lagoon caustics, shore/reef foam, and true underwater Snell's Window when viewed from below!

uniform vec3 shallow_color : source_color = vec3(0.05, 0.72, 0.74);
uniform vec3 deep_color : source_color = vec3(0.015, 0.14, 0.30);
uniform vec3 sss_color : source_color = vec3(0.10, 0.86, 0.76);
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
uniform vec3 sun_direction = vec3(-0.42, 0.55, -0.72);
uniform vec3 sky_horizon_color : source_color = vec3(0.66, 0.84, 0.96);

uniform float wave_amp : hint_range(0.0, 2.0) = 0.42;
uniform float wave_speed : hint_range(0.0, 3.0) = 0.92;
uniform float beers_law : hint_range(0.02, 2.0) = 0.135;
uniform float foam_depth : hint_range(0.1, 4.5) = 1.95;
uniform float refraction_strength : hint_range(0.0, 0.1) = 0.026;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.58;
uniform float inner_cutout_radius = 0.0; // >0 on outer horizon ocean mesh to avoid overlap with high-res inner cove mesh!

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

varying vec3 world_pos;
varying float crest_factor;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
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

float fbm_ripple(vec2 p) {
	float v = 0.0;
	v += vnoise(p) * 0.52;
	v += vnoise(p * 2.13 + vec2(13.7, 7.1)) * 0.30;
	v += vnoise(p * 4.41 - vec2(5.2, 19.3)) * 0.18;
	return v;
}

vec3 gerstner_wave(vec2 pos, vec2 dir, float steepness, float wavelength, float t, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.2831853 / wavelength;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(dir);
	float f = k * (dot(d, pos) - c * t);
	float a = (steepness / k) * wave_amp;

	tangent += vec3(
		-d.x * d.x * (steepness * sin(f)),
		d.x * (steepness * cos(f)),
		-d.x * d.y * (steepness * sin(f))
	) * wave_amp;
	binormal += vec3(
		-d.x * d.y * (steepness * sin(f)),
		d.y * (steepness * cos(f)),
		-d.y * d.y * (steepness * sin(f))
	) * wave_amp;

	return vec3(d.x * (a * cos(f)), a * sin(f), d.y * (a * cos(f)));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;

	// Attenuate wave height smoothly at far distances to prevent horizon wave striping!
	float dist_atten = 1.0 - smoothstep(180.0, 620.0, length(wp.xz));

	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);

	disp += gerstner_wave(wp.xz, vec2(0.82, 0.56), 0.18, 46.0, t, tangent, binormal);
	disp += gerstner_wave(wp.xz, vec2(-0.46, 0.88), 0.14, 29.0, t * 1.08, tangent, binormal);
	disp += gerstner_wave(wp.xz, vec2(0.32, -0.94), 0.10, 17.5, t * 1.15, tangent, binormal);
	disp += gerstner_wave(wp.xz, vec2(-0.92, -0.38), 0.08, 11.2, t * 1.24, tangent, binormal);

	disp *= dist_atten;
	VERTEX += disp;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crest_factor = clamp((disp.y / max(wave_amp, 0.01) + 0.35) * 0.65, 0.0, 1.0);

	vec3 n = normalize(cross(binormal, tangent));
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), n, dist_atten));
}

void fragment() {
	if (inner_cutout_radius > 0.1) {
		vec2 rel_c = world_pos.xz - vec2(0.0, -60.0);
		if (abs(rel_c.x) < inner_cutout_radius && abs(rel_c.y) < inner_cutout_radius) {
			discard;
		}
	}
	float t = TIME * wave_speed;
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);
	float detail_fade = 1.0 - smoothstep(140.0, 750.0, cam_dist);

	// Dual counter-scrolling multi-octave surface ripples for realistic capillary waves
	vec2 uv1 = world_pos.xz * 0.18 + vec2(t * 0.22, t * 0.14);
	vec2 uv2 = world_pos.xz * 0.37 + vec2(-t * 0.18, t * 0.27);
	float e = 0.08;
	float r_c = fbm_ripple(uv1) * 0.6 + fbm_ripple(uv2) * 0.4;
	float r_x = fbm_ripple(uv1 + vec2(e, 0.0)) * 0.6 + fbm_ripple(uv2 + vec2(e, 0.0)) * 0.4;
	float r_z = fbm_ripple(uv1 + vec2(0.0, e)) * 0.6 + fbm_ripple(uv2 + vec2(0.0, e)) * 0.4;

	vec3 micro_n = normalize(vec3((r_c - r_x) * 3.2 * normal_strength * detail_fade, 1.0, (r_c - r_z) * 3.2 * normal_strength * detail_fade));
	vec3 view_n = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(micro_n, 0.0)).xyz, 0.55 * detail_fade));
	if (!FRONT_FACING) {
		view_n = -view_n;
	}
	NORMAL = view_n;

	vec3 V = normalize(VIEW);
	float ndotv = clamp(dot(NORMAL, V), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndotv, 4.4);

	if (!FRONT_FACING) {
		// UNDERWATER VIEW LOOKING UP: Smooth Snell's Window bright sky cone + silky total internal reflection ripples!
		float snell = smoothstep(0.28, 0.78, ndotv);
		float rip = smoothstep(0.25, 0.85, r_c);
		vec3 sky_cone = mix(sky_horizon_color * 0.88, vec3(0.76, 0.96, 1.0), rip * 0.45);
		vec3 tir_col = mix(vec3(0.02, 0.30, 0.44), vec3(0.14, 0.68, 0.78), rip);
		vec3 under_col = mix(tir_col, sky_cone, snell);
		ALBEDO = under_col;
		ROUGHNESS = 0.14;
		METALLIC = 0.05;
		ALPHA = mix(0.86, 0.46, snell);
	} else {
		// ABOVE-WATER VIEW: Real screen-space refraction + Beer-Lambert depth + emerald SSS + caustics + shore foam!
		float depth_raw = texture(depth_texture, SCREEN_UV).x;
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
		vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_p.xyz /= view_p.w;
		float scene_depth = -view_p.z;
		float surf_depth = -VERTEX.z;
		float water_depth = max(0.0, scene_depth - surf_depth);

		// Refracted underwater seabed / reef sample (attenuated near zero depth to prevent edge bleed!)
		float refr_scale = refraction_strength * clamp(water_depth * 0.35, 0.0, 1.0) * detail_fade;
		vec2 refr_uv = clamp(SCREEN_UV + micro_n.xz * refr_scale, vec2(0.002), vec2(0.998));
		float refr_depth_raw = texture(depth_texture, refr_uv).x;
		vec4 refr_vp = INV_PROJECTION_MATRIX * vec4(vec3(refr_uv * 2.0 - 1.0, refr_depth_raw), 1.0);
		refr_vp.xyz /= refr_vp.w;
		float refr_water_depth = max(0.0, -refr_vp.z - surf_depth);
		if (refr_water_depth <= 0.02) {
			refr_uv = SCREEN_UV;
			refr_water_depth = water_depth;
		}
		vec3 seabed_rgb = texture(screen_texture, refr_uv).rgb;

		// Beer-Lambert exponential absorption from turquoise shallows to sapphire depths
		float absorb = exp(-refr_water_depth * beers_law);
		float shallow_vis = exp(-refr_water_depth * 0.24);
		vec3 volume_col = mix(deep_color, shallow_color, clamp(absorb, 0.0, 1.0));

		// Animated sunlit Voronoi-style lagoon caustics dancing on shallow reefs
		float c1 = vnoise(world_pos.xz * 0.65 + vec2(t * 0.55, -t * 0.38));
		float c2 = vnoise(world_pos.xz * 0.92 + vec2(-t * 0.42, t * 0.61));
		float caustic = pow(clamp(1.0 - abs(c1 - c2) * 3.8, 0.0, 1.0), 3.0);
		vec3 refracted_bed = seabed_rgb * mix(vec3(0.42, 0.86, 0.90), vec3(1.0), shallow_vis);
		refracted_bed += vec3(0.24, 0.62, 0.66) * caustic * shallow_vis * detail_fade;

		vec3 base_water = mix(volume_col, refracted_bed, clamp(shallow_vis * 0.82, 0.0, 0.85));

		// Sun-backlit Subsurface Scattering (emerald glow through wave crests!)
		vec3 sun_v = normalize((VIEW_MATRIX * vec4(normalize(sun_direction), 0.0)).xyz);
		float backlit = pow(clamp(dot(V, -sun_v + NORMAL * 0.45), 0.0, 1.0), 3.2);
		float sss = (0.35 * crest_factor + 0.65 * backlit * crest_factor) * (1.0 - fresnel * 0.5);
		base_water += sss_color * sss * 0.34;

		// Crisp animated shore-break foam + subtle deep-water wind whitecaps
		float shore_band = 1.0 - smoothstep(0.0, foam_depth, water_depth);
		float wave_line = sin(water_depth * 5.2 - t * 2.8 + r_c * 4.0) * 0.5 + 0.5;
		float shore_foam = smoothstep(0.38, 0.82, shore_band * (0.52 + 0.55 * r_c + 0.28 * wave_line));
		float crest_foam = smoothstep(0.80, 0.97, crest_factor * 0.68 + r_c * 0.44) * 0.30 * detail_fade;
		float foam = clamp(shore_foam * 0.78 + crest_foam, 0.0, 0.88);

		float horizon_blend = smoothstep(320.0, 1600.0, cam_dist);
		vec3 reflected_sky = mix(base_water, sky_horizon_color * 0.90, clamp(fresnel * 0.62 + horizon_blend * 0.52, 0.0, 0.92));
		vec3 final_col = mix(reflected_sky, foam_color, foam * (1.0 - horizon_blend));

		ALBEDO = final_col;
		ROUGHNESS = mix(0.035, 0.62, foam);
		METALLIC = mix(0.08, 0.0, foam);
		SPECULAR = mix(0.88, 0.25, foam);
		ALPHA = clamp(mix(0.82, 0.99, 1.0 - shallow_vis * 0.45) + foam * 0.18, 0.0, 1.0);
	}
}
