class_name ObservationPod
extends Node3D
## Architectural virtual sky observation pod with panoramic glass balustrade, safety handrail,
## and luminous departure portal arch. Clearly styled as a fantastical aerial station.

var portal_ring_mesh: MeshInstance3D
var portal_light: OmniLight3D
var _accent_color: Color = Color(0.28, 0.88, 1.0)
var _time: float = 0.0
var _gate_open_factor: float = 0.0
var _target_open: float = 0.0

func build(accent: Color = Color(0.28, 0.88, 1.0), is_orbital: bool = false) -> void:
	_accent_color = accent
	for c in get_children():
		c.queue_free()

	# Sleek metallic deck platform (hexagonal-circular floating sky deck)
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.14, 0.17, 0.22) if is_orbital else Color(0.22, 0.24, 0.28)
	deck_mat.metallic = 0.55
	deck_mat.roughness = 0.34

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.84, 0.88, 0.94)
	trim_mat.metallic = 0.82
	trim_mat.roughness = 0.22

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = accent
	glow_mat.emission_enabled = true
	glow_mat.emission = accent
	glow_mat.emission_energy_multiplier = 2.6

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.75, 0.92, 1.0, 0.18)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.06
	glass_mat.metallic = 0.15

	# Main floating deck floor
	var floor_mi := MeshInstance3D.new()
	var floor_cyl := CylinderMesh.new()
	floor_cyl.top_radius = 4.6
	floor_cyl.bottom_radius = 3.8
	floor_cyl.height = 0.45
	floor_cyl.radial_segments = 32
	floor_mi.mesh = floor_cyl
	floor_mi.material_override = deck_mat
	floor_mi.position = Vector3(0.0, -0.225, 0.4)
	add_child(floor_mi)

	# Luminous inlaid floor guidance ring
	var floor_ring := MeshInstance3D.new()
	var f_torus := TorusMesh.new()
	f_torus.inner_radius = 4.05
	f_torus.outer_radius = 4.22
	floor_ring.mesh = f_torus
	floor_ring.material_override = glow_mat
	floor_ring.position = Vector3(0.0, 0.01, 0.4)
	add_child(floor_ring)

	# Under-pod hover stabilizer ring
	var under_ring := MeshInstance3D.new()
	var u_torus := TorusMesh.new()
	u_torus.inner_radius = 2.4
	u_torus.outer_radius = 2.75
	under_ring.mesh = u_torus
	under_ring.material_override = glow_mat
	under_ring.position = Vector3(0.0, -0.95, 0.4)
	add_child(under_ring)

	# Panoramic glass curved railing segments around sides & back (leaving front departure portal open)
	for i in range(14):
		var ang_deg := -155.0 + i * (310.0 / 13.0) # leave -25..+25 deg front open for departure arch
		if absf(ang_deg) < 28.0:
			continue
		var rad := deg_to_rad(ang_deg)
		var pos := Vector3(sin(rad) * 4.25, 0.56, 0.4 - cos(rad) * 4.25)

		# Glass panel
		var panel := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(1.18, 1.05, 0.05)
		panel.mesh = pbox
		panel.material_override = glass_mat
		panel.position = pos
		panel.rotation.y = -rad
		add_child(panel)

		# Vertical brushed metal stanchion post
		var post := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.045
		pcyl.bottom_radius = 0.055
		pcyl.height = 1.12
		post.mesh = pcyl
		post.material_override = trim_mat
		post.position = Vector3(sin(rad) * 4.25, 0.56, 0.4 - cos(rad) * 4.25)
		add_child(post)

	# Sleek curved top safety handrail in front of departure view
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(1.25, 0.07, 0.09)
		rail.mesh = rbox
		rail.material_override = trim_mat
		rail.position = Vector3(side * 2.15, 1.08, -2.95)
		rail.rotation.y = side * 0.35
		add_child(rail)

	# Overhead panoramic canopy rib arch (gives authentic observation-pod enclosure feel)
	var canopy := MeshInstance3D.new()
	var c_torus := TorusMesh.new()
	c_torus.inner_radius = 4.15
	c_torus.outer_radius = 4.35
	canopy.mesh = c_torus
	canopy.material_override = trim_mat
	canopy.position = Vector3(0.0, 3.25, 0.4)
	add_child(canopy)

	# Four slender inclined support struts to the canopy ring
	for ang_deg in [-135.0, -55.0, 55.0, 135.0]:
		var rad := deg_to_rad(ang_deg)
		var strut := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.06
		scyl.bottom_radius = 0.08
		scyl.height = 3.3
		strut.mesh = scyl
		strut.material_override = trim_mat
		strut.position = Vector3(sin(rad) * 4.25, 1.65, 0.4 - cos(rad) * 4.25)
		add_child(strut)

	# Luminous Departure Portal Ring at front (-Z)
	portal_ring_mesh = MeshInstance3D.new()
	portal_ring_mesh.name = "DeparturePortalRing"
	var p_torus := TorusMesh.new()
	p_torus.inner_radius = 1.68
	p_torus.outer_radius = 1.92
	portal_ring_mesh.mesh = p_torus
	var pshader := load("res://assets/imported/shaders/portal_ring.gdshader")
	if pshader:
		var smat := ShaderMaterial.new()
		smat.shader = pshader
		smat.set_shader_parameter("primary_color", accent)
		smat.set_shader_parameter("accent_color", Color(1.0, 0.92, 0.65))
		smat.set_shader_parameter("intensity", 1.8)
		portal_ring_mesh.material_override = smat
	else:
		portal_ring_mesh.material_override = glow_mat
	portal_ring_mesh.position = Vector3(0.0, 1.95, -3.75)
	portal_ring_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(portal_ring_mesh)

	# Soft warm pod interior light so first-person hands & railing look crisp in all weather
	portal_light = OmniLight3D.new()
	portal_light.position = Vector3(0.0, 2.5, -1.2)
	portal_light.light_color = Color(0.95, 0.97, 1.0).lerp(accent, 0.25)
	portal_light.light_energy = 1.15
	portal_light.omni_range = 10.0
	add_child(portal_light)

func set_gate_open(open_state: bool) -> void:
	_target_open = 1.0 if open_state else 0.0

func _process(delta: float) -> void:
	_time += delta
	_gate_open_factor = lerpf(_gate_open_factor, _target_open, clampf(delta * 3.0, 0.0, 1.0))
	if portal_ring_mesh:
		portal_ring_mesh.rotation.y = _time * 0.45
		var s := lerpf(1.0, 1.42, _gate_open_factor)
		portal_ring_mesh.scale = Vector3(s, 1.0, s)
