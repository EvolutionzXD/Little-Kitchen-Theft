extends "res://scripts/interactables/CarryableItem.gd"
class_name KeyCarryableItem
## ============================================================================
## KeyCarryableItem — Single-Slot Mouth-Carried Key (Distinct Color per Key!)
## ============================================================================
## Inherits CarryableItem so Mouse holds ONE key in its mouth at a time
## (same 1-slot rule as pebbles, trash, screwdriver & lighter!).
## - key_id == "breaker_key": Bright Industrial Steel-Blue (on Boss Desk)
## - key_id == "safe_key":    Bright Royal Gold-Brass (in random Dining Trash)
## ============================================================================

@export var key_id: String = "safe_key"
@export var key_color: Color = Color(1.0, 0.78, 0.12)
@export var key_emission_color: Color = Color(1.0, 0.68, 0.08)

var _visual_root: Node3D = null


func _ready() -> void:
	if key_id == "breaker_key":
		hud_icon = "🗝️"
		display_name = "Chìa Xanh (Cầu Dao)"
		key_color = Color(0.22, 0.76, 1.0)
		key_emission_color = Color(0.16, 0.65, 1.0)
	else:
		hud_icon = "🔑"
		display_name = "Chìa Vàng (Két Sắt)"
		key_color = Color(1.0, 0.80, 0.14)
		key_emission_color = Color(1.0, 0.68, 0.08)
	item_weight = 0.25
	floor_rest_y = 0.05
	interact_radius = 1.15
	max_height_diff = 0.75
	super._ready()
	add_to_group("carryable_keys")
	call_deferred("_auto_resolve_mouse")


func _auto_resolve_mouse() -> void:
	if _mouse != null and is_instance_valid(_mouse):
		return
	if not is_inside_tree() or get_tree() == null:
		return
	var mp := get_tree().get_first_node_in_group("player")
	if mp is MouseController:
		bind_mouse(mp as MouseController)


func _build_item_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "KeyVisualRoot"
	add_child(_visual_root)

	var kmat := StandardMaterial3D.new()
	kmat.albedo_color = key_color
	kmat.metallic = 0.90
	kmat.roughness = 0.20
	kmat.emission_enabled = true
	kmat.emission = key_emission_color
	kmat.emission_energy_multiplier = 1.45
	if _shared_outline_mat != null:
		kmat.next_pass = _shared_outline_mat

	# Distinctive color-coded tag ring on bow so the two keys are unmistakable at a glance!
	var bow := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 0.042
	bm.outer_radius = 0.078
	bow.mesh = bm
	bow.position = Vector3(0.0, 0.0, -0.09)
	bow.material_override = kmat
	_visual_root.add_child(bow)

	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.028, 0.028, 0.21)
	shaft.mesh = sm
	shaft.position = Vector3(0.0, 0.0, 0.045)
	shaft.material_override = kmat
	_visual_root.add_child(shaft)

	var tooth_a := MeshInstance3D.new()
	var tma := BoxMesh.new()
	tma.size = Vector3(0.068, 0.028, 0.045)
	tooth_a.mesh = tma
	tooth_a.position = Vector3(0.038, 0.0, 0.115)
	tooth_a.material_override = kmat
	_visual_root.add_child(tooth_a)

	if key_id == "safe_key":
		# Second ornate tooth for Royal Safe Key
		var tooth_b := MeshInstance3D.new()
		var tmb := BoxMesh.new()
		tmb.size = Vector3(0.050, 0.028, 0.032)
		tooth_b.mesh = tmb
		tooth_b.position = Vector3(0.030, 0.0, 0.065)
		tooth_b.material_override = kmat
		_visual_root.add_child(tooth_b)

	var glow := OmniLight3D.new()
	glow.light_color = key_color
	glow.light_energy = 0.85
	glow.omni_range = 2.0
	_visual_root.add_child(glow)


func _process(delta: float) -> void:
	if not visible and carry_state != CarryState.CONSUMED:
		set_tiny_prompt_visible(false)
		_is_mouse_near = false
		return
	if _mouse == null or not is_instance_valid(_mouse):
		_auto_resolve_mouse()
	super._process(delta)
	if carry_state == CarryState.ON_GROUND and _visual_root:
		_visual_root.rotation.y += delta * 1.4
	elif carry_state == CarryState.CARRIED and _mouse and is_instance_valid(_mouse):
		var fwd := _get_mouse_forward_xz()
		if fwd.length_squared() > 0.001:
			rotation.y = atan2(fwd.x, fwd.z)
			if _visual_root:
				_visual_root.rotation = Vector3.ZERO
			global_position = _mouse.global_position + fwd * 0.26 + Vector3(0.0, 0.14, 0.0)


func reveal_at_world_pos(world_pos: Vector3) -> void:
	visible = true
	carry_state = CarryState.ON_GROUND
	global_position = world_pos
	_spawn_pos = world_pos


func consume_key() -> void:
	if CarryableItem.get_carried_item() == self:
		CarryableItem.clear_carried_reference()
	carry_state = CarryState.CONSUMED
	visible = false
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	item_dropped.emit(display_name)
