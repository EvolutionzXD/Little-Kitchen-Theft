extends "res://scripts/interactables/InteractableBase.gd"
## ============================================================================
## PottedPlantProp — Low-Poly Potted Plant with Single BoxShape3D Collider
## ============================================================================
## Placed in Dining Hall corners & Service Hallway.
## - Single clean BoxShape3D collider (no jagged multi-collider snagging).
## - Pressing [E] Push tips & shatters the pot, annoying the Chef.
## - Plays Subconscious cue "plant_break_1" on the 1st break only; silent after.
## ============================================================================

signal plant_broken(world_pos: Vector3)

const OPTIONAL_GLB_PATH := "res://assets/models/plants/pottedPlant.glb"

static var _global_plants_broken: int = 0

@export var plant_name: String = "Chậu cây cảnh"
@export var annoyance_amount: float = 1.5

var is_broken: bool = false
var _visual_intact: Node3D = null
var _visual_broken: Node3D = null
var _solid_body: StaticBody3D = null
var _solid_col: CollisionShape3D = null


static func reset_global_counter() -> void:
	_global_plants_broken = 0


func _ready() -> void:
	interact_radius = 0.88
	max_height_diff = 0.65
	tiny_prompt_text = "[E] Push"
	tiny_prompt_offset = Vector3(0.0, 0.72, 0.0)
	super._ready()
	add_to_group("potted_plants")
	_build_visuals_and_collider()


func _build_visuals_and_collider() -> void:
	# Strictly ONE BoxShape3D collision box tightly matching ONLY the pot height (0.33m), NOT the soft leaves!
	_solid_body = StaticBody3D.new()
	_solid_body.name = "PlantCollider"
	_solid_body.collision_layer = 1
	_solid_body.collision_mask = 0
	_solid_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.32, 0.33, 0.32)
	_solid_col.shape = box
	_solid_col.position = Vector3(0.0, 0.165, 0.0)
	_solid_body.add_child(_solid_col)
	add_child(_solid_body)

	_visual_intact = Node3D.new()
	_visual_intact.name = "IntactPlant"
	add_child(_visual_intact)

	if ResourceLoader.exists(OPTIONAL_GLB_PATH):
		var packed := ResourceLoader.load(OPTIONAL_GLB_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			_visual_intact.add_child(inst)
		else:
			_build_procedural_lowpoly_plant(_visual_intact)
	else:
		_build_procedural_lowpoly_plant(_visual_intact)

	_visual_broken = Node3D.new()
	_visual_broken.name = "BrokenPotShards"
	_visual_broken.visible = false
	add_child(_visual_broken)
	_build_broken_shards(_visual_broken)


func _build_procedural_lowpoly_plant(parent: Node3D) -> void:
	var mat_pot := _make_mat(Color(0.68, 0.34, 0.20), 0.78, 0.05)
	var mat_rim := _make_mat(Color(0.74, 0.39, 0.24), 0.72, 0.05)
	var mat_soil := _make_mat(Color(0.22, 0.15, 0.10), 0.95, 0.0)
	var mat_leaf_a := _make_mat(Color(0.20, 0.48, 0.22), 0.65, 0.0)
	var mat_leaf_b := _make_mat(Color(0.28, 0.58, 0.26), 0.62, 0.0)

	# Faceted low-poly terracotta pot (8 radial segments)
	var pot := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.21
	pcyl.bottom_radius = 0.14
	pcyl.height = 0.34
	pcyl.radial_segments = 8
	pot.mesh = pcyl
	pot.position = Vector3(0.0, 0.17, 0.0)
	pot.material_override = mat_pot
	parent.add_child(pot)

	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.23
	rcyl.bottom_radius = 0.22
	rcyl.height = 0.06
	rcyl.radial_segments = 8
	rim.mesh = rcyl
	rim.position = Vector3(0.0, 0.33, 0.0)
	rim.material_override = mat_rim
	parent.add_child(rim)

	var soil := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.19
	scyl.bottom_radius = 0.19
	scyl.height = 0.04
	scyl.radial_segments = 8
	soil.mesh = scyl
	soil.position = Vector3(0.0, 0.34, 0.0)
	soil.material_override = mat_soil
	parent.add_child(soil)

	# Fanned low-poly monstera/fern fronds sprouting from soil
	var leaf_angles := [0.0, 52.0, 108.0, 165.0, 222.0, 285.0, 330.0]
	for i in leaf_angles.size():
		var ang_deg: float = leaf_angles[i]
		var tilt := 28.0 + float(i % 3) * 14.0
		var h_len := 0.32 + float(i % 2) * 0.12
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 0.35, 0.0)
		pivot.rotation_degrees = Vector3(tilt, ang_deg, 0.0)
		parent.add_child(pivot)

		var leaf := MeshInstance3D.new()
		var lbox := BoxMesh.new()
		lbox.size = Vector3(0.11, h_len, 0.025)
		leaf.mesh = lbox
		leaf.position = Vector3(0.0, h_len * 0.5, 0.0)
		leaf.material_override = mat_leaf_a if i % 2 == 0 else mat_leaf_b
		pivot.add_child(leaf)


func _build_broken_shards(parent: Node3D) -> void:
	var mat_pot := _make_mat(Color(0.64, 0.31, 0.18), 0.82, 0.05)
	var mat_soil := _make_mat(Color(0.20, 0.14, 0.09), 0.96, 0.0)
	var mat_leaf := _make_mat(Color(0.22, 0.48, 0.22), 0.68, 0.0)

	# Spilled dirt mound
	var dirt := MeshInstance3D.new()
	var dcyl := CylinderMesh.new()
	dcyl.top_radius = 0.18
	dcyl.bottom_radius = 0.34
	dcyl.height = 0.06
	dcyl.radial_segments = 8
	dirt.mesh = dcyl
	dirt.position = Vector3(0.08, 0.03, 0.04)
	dirt.material_override = mat_soil
	parent.add_child(dirt)

	# Broken terracotta shards
	var shard_offsets := [
		Vector3(-0.22, 0.04, 0.12),
		Vector3(0.26, 0.04, -0.14),
		Vector3(0.10, 0.05, 0.25),
		Vector3(-0.14, 0.03, -0.22),
	]
	for i in shard_offsets.size():
		var sh := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.14, 0.04, 0.11)
		sh.mesh = sb
		sh.position = shard_offsets[i]
		sh.rotation_degrees = Vector3(12.0 * float(i), 48.0 * float(i), -16.0)
		sh.material_override = mat_pot
		parent.add_child(sh)

	# Fallen leaves
	for j in 4:
		var lf := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.11, 0.02, 0.26)
		lf.mesh = lb
		lf.position = Vector3(0.15 + float(j - 1) * 0.12, 0.05, -0.05 + float(j % 2) * 0.18)
		lf.rotation_degrees = Vector3(6.0, float(j) * 55.0, 0.0)
		lf.material_override = mat_leaf
		parent.add_child(lf)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _shared_outline_mat != null:
		m.next_pass = _shared_outline_mat
	return m


func _process(_delta: float) -> void:
	if is_broken:
		_is_mouse_near = false
		set_tiny_prompt_visible(false)
		return
	if _mouse == null or not is_instance_valid(_mouse):
		if is_inside_tree() and get_tree() != null:
			_mouse = get_tree().get_first_node_in_group("player") as MouseController
	if _mouse == null or not is_instance_valid(_mouse):
		return
	var dist_xz := get_mouse_dist_xz()
	var dy := absf(_mouse.global_position.y - global_position.y)
	var in_rng := dist_xz <= interact_radius and dy <= max_height_diff
	var now_near := in_rng and InteractableBase.report_prompt_candidate(self, dist_xz)
	_is_mouse_near = now_near
	set_tiny_prompt_visible(now_near, "[E] Push")


func _unhandled_input(event: InputEvent) -> void:
	if is_broken or not _is_mouse_near:
		return
	if event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		shatter_plant()
		get_viewport().set_input_as_handled()


func shatter_plant() -> void:
	if is_broken:
		return
	is_broken = true
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	if _visual_intact:
		_visual_intact.visible = false
	if _visual_broken:
		_visual_broken.visible = true
	if _solid_col:
		_solid_col.disabled = true

	var sfx := get_node_or_null("/root/ProceduralAudio")
	if sfx and sfx.has_method("play_sfx"):
		sfx.play_sfx("prop_crash", global_position, -2.0)

	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 14.0, 2.6, "plant_broken")

	# Raise Chef Annoyance ONLY (per spec: breaking potted plants annoys the Chef!)
	if is_inside_tree() and get_tree() != null:
		var chef := get_tree().get_first_node_in_group("chef")
		if chef != null:
			if chef.has_method("add_annoyance_delta"):
				chef.add_annoyance_delta(annoyance_amount, "Chậu cây vỡ")
			elif "_annoyance" in chef and chef._annoyance != null and chef._annoyance.has_method("add_annoyance"):
				chef._annoyance.add_annoyance(annoyance_amount)

	_global_plants_broken += 1
	if _global_plants_broken == 1:
		var voice := get_node_or_null("/root/SubconsciousVoiceSystem")
		if voice == null and is_inside_tree() and get_tree() != null:
			voice = get_tree().get_first_node_in_group("subconscious_voice")
		if voice and voice.has_method("play_cue"):
			voice.call("play_cue", "plant_break_1", true)

	plant_broken.emit(global_position)


func reset_plant() -> void:
	is_broken = false
	if _visual_intact:
		_visual_intact.visible = true
	if _visual_broken:
		_visual_broken.visible = false
	if _solid_col:
		_solid_col.disabled = false
