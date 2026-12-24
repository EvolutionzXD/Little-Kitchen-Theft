extends "res://scripts/interactables/CarryableItem.gd"
class_name ScrewdriverItem
## ============================================================================
## ScrewdriverItem — Real CarryableItem 3D Screwdriver
## ============================================================================
## Inherits CarryableItem so Mouse visibly carries the 3D Screwdriver sticking
## out in front of its mouth (just like trash/pebbles!) with [E] Grab & [Q] Drop.
## Used to plug into & unscrew the High Ceiling Vent in Storage!
## ============================================================================


func _ready() -> void:
	hud_icon = "🪛"
	display_name = "Tua Vít"
	item_weight = 0.5
	floor_rest_y = 0.05
	interact_radius = 1.25
	max_height_diff = 0.85
	super._ready()
	add_to_group("screwdriver_items")
	call_deferred("_auto_resolve_mouse")


func _auto_resolve_mouse() -> void:
	if _mouse != null and is_instance_valid(_mouse):
		return
	if not is_inside_tree() or get_tree() == null:
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p is MouseController:
			bind_mouse(p as MouseController)
			return
	if get_tree().root:
		var mp := get_tree().root.find_child("MousePlayer", true, false)
		if mp is MouseController:
			bind_mouse(mp as MouseController)


func _build_item_visual() -> void:
	var visual := build_screwdriver_mesh()
	visual.name = "ScrewdriverMesh"
	visual.scale = Vector3(1.85, 1.85, 1.85)
	add_child(visual)


var _pickup_joke_played: bool = false


func pickup_by_mouse() -> void:
	super.pickup_by_mouse()
	if carry_state == CarryState.CARRIED and not _pickup_joke_played:
		_pickup_joke_played = true
		var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
		if svs == null and is_inside_tree() and get_tree() != null and get_tree().root != null:
			svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
		if svs and svs.has_method("play_cue"):
			svs.call("play_cue", "screwdriver_pickup_joke", false)


func _process(delta: float) -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		_auto_resolve_mouse()
	super._process(delta)
	# Hold the Screwdriver HORIZONTALLY across Mouse's mouth & pushed cleanly forward (zero body clipping!)
	if carry_state == CarryState.CARRIED and _mouse and is_instance_valid(_mouse):
		var fwd := _get_mouse_forward_xz()
		if fwd.length_squared() > 0.001:
			var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
			rotation.y = atan2(fwd.x, fwd.z) + PI * 0.5
			global_position = _mouse.global_position + fwd * 0.40 + right * 0.10 + Vector3(0.0, 0.17, 0.0)


func consume_into_vent() -> void:
	if CarryableItem.get_carried_item() == self:
		CarryableItem.clear_carried_reference()
	carry_state = CarryState.CONSUMED
	visible = false
	set_tiny_prompt_visible(false)
	item_dropped.emit(display_name)


static func build_screwdriver_mesh() -> Node3D:
	var root := Node3D.new()
	var mat_handle := StandardMaterial3D.new()
	mat_handle.albedo_color = Color(0.86, 0.22, 0.14)
	mat_handle.roughness = 0.42
	mat_handle.metallic = 0.05

	var mat_collar := StandardMaterial3D.new()
	mat_collar.albedo_color = Color(0.16, 0.16, 0.18)
	mat_collar.roughness = 0.48
	mat_collar.metallic = 0.25

	var mat_shaft := StandardMaterial3D.new()
	mat_shaft.albedo_color = Color(0.76, 0.79, 0.84)
	mat_shaft.roughness = 0.22
	mat_shaft.metallic = 0.88

	var h := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.024
	hm.bottom_radius = 0.020
	hm.height = 0.14
	h.mesh = hm
	h.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	h.position = Vector3(0.0, 0.0, -0.15)
	h.material_override = mat_handle
	root.add_child(h)

	var c := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.018
	cm.height = 0.025
	c.mesh = cm
	c.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	c.position = Vector3(0.0, 0.0, -0.075)
	c.material_override = mat_collar
	root.add_child(c)

	var s := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.006
	sm.bottom_radius = 0.006
	sm.height = 0.14
	s.mesh = sm
	s.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	s.position = Vector3(0.0, 0.0, 0.005)
	s.material_override = mat_shaft
	root.add_child(s)

	var tip := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.014, 0.004, 0.022)
	tip.mesh = tm
	tip.position = Vector3(0.0, 0.0, 0.082)
	tip.material_override = mat_shaft
	root.add_child(tip)
	return root
