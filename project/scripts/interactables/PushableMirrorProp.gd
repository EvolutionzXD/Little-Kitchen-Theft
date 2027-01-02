extends "res://scripts/interactables/PushableProp.gd"
class_name PushableMirrorProp
## ============================================================================
## PushableMirrorProp — Heavy Diamond Mirror on Wooden Twig Tripod (Pushable!)
## ============================================================================
## Crafted by Ông Tí Già when Mouse drops the Broken Mirror into his tent.
## Tossed out with a golden afterimage trail, then Mouse pushes it like a box
## right up to the Neighbor's Basement Vent!
## ============================================================================

var _trail_pts: Array[Vector3] = []
var _trail_imm: ImmediateMesh = null
var _trail_inst: MeshInstance3D = null
var _trail_active: float = 0.0


func _ready() -> void:
	prop_display_name = "Gương khung que"
	push_mass = 1.15
	push_interact_radius = 0.72
	push_impulse_strength = 5.4
	is_step_crate = true  # Locks angular X & Z so the standing tripod NEVER tips over!
	_build_visuals_and_collider()
	super._ready()
	add_to_group("framed_mirror_pushable")
	if _prompt_lbl:
		_prompt_lbl.text = "[E]"
		_prompt_lbl.position = Vector3(0.0, 0.44, 0.0)
	_build_golden_trail()


func launch_with_golden_trail(world_start: Vector3, launch_vel: Vector3) -> void:
	global_position = world_start
	linear_velocity = launch_vel
	_trail_pts.clear()
	_trail_pts.append(world_start)
	_trail_active = 1.25
	if _trail_inst:
		_trail_inst.visible = true


func _build_visuals_and_collider() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.32, 0.36, 0.28)
	col.shape = box
	col.position = Vector3(0.0, 0.18, 0.0)
	add_child(col)

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.84, 0.94, 1.0)
	mat_glass.metallic = 0.92
	mat_glass.roughness = 0.08
	mat_glass.emission_enabled = true
	mat_glass.emission = Color(0.55, 0.75, 0.95)
	mat_glass.emission_energy_multiplier = 0.48

	var mat_twig := StandardMaterial3D.new()
	mat_twig.albedo_color = Color(0.38, 0.25, 0.14)
	mat_twig.roughness = 0.90

	# Diamond-shaped (45 deg) standing mirror tilted slightly up
	var pane := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.25, 0.25, 0.024)
	pane.mesh = pb
	pane.position = Vector3(0.0, 0.21, 0.0)
	pane.rotation_degrees = Vector3(-20.0, 0.0, 45.0)
	pane.material_override = mat_glass
	add_child(pane)

	# Rustic wooden stick tripod legs
	for fx in [-0.12, 0.12]:
		var post := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.013; pc.bottom_radius = 0.015; pc.height = 0.38
		post.mesh = pc
		post.position = Vector3(fx, 0.18, 0.0)
		post.rotation_degrees = Vector3(-20.0, 0.0, 0.0)
		post.material_override = mat_twig
		add_child(post)

	var prop_stick := MeshInstance3D.new()
	var psc := CylinderMesh.new()
	psc.top_radius = 0.012; psc.bottom_radius = 0.014; psc.height = 0.36
	prop_stick.mesh = psc
	prop_stick.position = Vector3(0.0, 0.15, -0.11)
	prop_stick.rotation_degrees = Vector3(32.0, 0.0, 0.0)
	prop_stick.material_override = mat_twig
	add_child(prop_stick)


func _build_golden_trail() -> void:
	_trail_imm = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 0.88, 0.34, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.80, 0.22)
	mat.emission_energy_multiplier = 1.4
	_trail_inst = MeshInstance3D.new()
	_trail_inst.top_level = true
	_trail_inst.mesh = _trail_imm
	_trail_inst.material_override = mat
	_trail_inst.visible = false
	add_child(_trail_inst)


func _process(delta: float) -> void:
	super._process(delta)
	if _prompt_lbl and _prompt_lbl.visible:
		_prompt_lbl.text = "[E]"
	if _trail_active > 0.0:
		_trail_active = maxf(_trail_active - delta, 0.0)
		_trail_pts.append(global_position + Vector3(0.0, 0.18, 0.0))
		if _trail_pts.size() > 16:
			_trail_pts.pop_front()
		_redraw_trail()
		if _trail_active <= 0.0 and _trail_inst:
			_trail_inst.visible = false


func _redraw_trail() -> void:
	_trail_imm.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	var fade := clampf(_trail_active / 0.5, 0.0, 1.0)
	_trail_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _trail_pts.size()
	for i in n:
		var u := float(i) / float(n - 1)
		var w := lerpf(0.01, 0.08, u) * fade
		var c := Color(1.0, 0.90, 0.36, u * 0.8 * fade)
		var p := _trail_pts[i]
		_trail_imm.surface_set_color(c)
		_trail_imm.surface_add_vertex(p + Vector3(0.0, w, 0.0))
		_trail_imm.surface_set_color(c)
		_trail_imm.surface_add_vertex(p - Vector3(0.0, w, 0.0))
	_trail_imm.surface_end()
