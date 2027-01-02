extends "res://scripts/interactables/PushableProp.gd"
class_name PushableCanProp
## ============================================================================
## PushableCanProp — Pushable Alley Tin Can (consistent with PushableProp!)
## ============================================================================
## Mouse pushes this tin can along the alley floor ([E] Push). Once pushed
## near the Neighbor's Basement Vent (with Pen given + Mirror in place),
## pressing [E] at the vent kicks it up to knock down the upper Flowerpot!
## ============================================================================


func _ready() -> void:
	prop_display_name = "Lon đẩy"
	push_mass = 0.85
	push_interact_radius = 0.68
	push_impulse_strength = 5.6
	is_step_crate = true
	_build_visuals_and_collider()
	super._ready()
	add_to_group("alley_push_can")
	if _prompt_lbl:
		_prompt_lbl.text = "[E]"
		_prompt_lbl.position = Vector3(0.0, 0.28, 0.0)


func _build_visuals_and_collider() -> void:
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.095
	cyl.height = 0.20
	col.shape = cyl
	col.position = Vector3(0.0, 0.10, 0.0)
	add_child(col)

	var mat_can := StandardMaterial3D.new()
	mat_can.albedo_color = Color(0.76, 0.24, 0.18)
	mat_can.metallic = 0.45
	mat_can.roughness = 0.40

	var mat_rim := StandardMaterial3D.new()
	mat_rim.albedo_color = Color(0.74, 0.76, 0.80)
	mat_rim.metallic = 0.80
	mat_rim.roughness = 0.28

	var body := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.092; bc.bottom_radius = 0.092; bc.height = 0.19
	body.mesh = bc
	body.position = Vector3(0.0, 0.10, 0.0)
	body.material_override = mat_can
	add_child(body)

	for ry in [0.008, 0.192]:
		var rim := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.097; rc.bottom_radius = 0.097; rc.height = 0.014
		rim.mesh = rc
		rim.position = Vector3(0.0, ry, 0.0)
		rim.material_override = mat_rim
		add_child(rim)


func _process(delta: float) -> void:
	super._process(delta)
	if _prompt_lbl and _prompt_lbl.visible:
		_prompt_lbl.text = "[E]"
