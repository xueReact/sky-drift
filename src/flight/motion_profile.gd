class_name MotionProfile
extends RefCounted
## Virtual stylized motion parameters per world & route scale.
## Uses abstract virtual units only (no real-world fall/impact calculations).

var route_duration: float = 42.0
var depart_duration: float = 3.2
var decel_start_t: float = 0.78
var capture_start_t: float = 0.90
var max_lateral_offset: float = 14.0
var max_vertical_offset: float = 6.5
var steer_responsiveness: float = 2.6
var air_drag: float = 3.2
var bank_strength: float = 0.22
var cruise_fov_boost: float = 8.5
var float_bob_amp: float = 0.35
var float_bob_freq: float = 0.85

static func create_for(profile_id: String, route_scale: String, gentle_mode: bool) -> MotionProfile:
	var p := MotionProfile.new()
	match profile_id:
		"coastal_virtual_tour":
			p.route_duration = 40.0
			p.max_lateral_offset = 16.0
			p.max_vertical_offset = 6.5
			p.cruise_fov_boost = 9.0
			p.bank_strength = 0.24
		"valley_glide_tour":
			p.route_duration = 44.0
			p.max_lateral_offset = 13.0
			p.max_vertical_offset = 5.5
			p.cruise_fov_boost = 8.0
			p.bank_strength = 0.20
		"lunar_low_gravity_drift":
			p.route_duration = 48.0
			p.max_lateral_offset = 18.0
			p.max_vertical_offset = 8.0
			p.steer_responsiveness = 1.65
			p.air_drag = 1.9
			p.cruise_fov_boost = 5.5
			p.bank_strength = 0.14
			p.float_bob_amp = 0.55
			p.float_bob_freq = 0.50

	match route_scale:
		"near_view":
			p.route_duration *= 0.80
			p.cruise_fov_boost *= 0.72
		"cloud_pass":
			p.route_duration *= 1.0
		"distant_tour":
			p.route_duration *= 1.25
			p.cruise_fov_boost *= 1.15

	if gentle_mode:
		p.route_duration *= 1.35
		p.cruise_fov_boost = 0.0
		p.bank_strength *= 0.35
		p.float_bob_amp *= 0.4

	return p
