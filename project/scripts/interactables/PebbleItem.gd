extends "res://scripts/interactables/CarryableItem.gd"
class_name PebbleItem
## ============================================================================
## PebbleItem — Heavy Alley Pebble (Inherits CarryableItem)
## ============================================================================
## Mouse grabs Pebbles ("[E] Grab"), parkours onto the Upper Shelf above the
## empty Paint Can, and drops them ("[Q] Drop") into the open top of the can
## to weigh it down enough to shatter the Loose Vent.
## ============================================================================

var _alley_intro: Node = null


func bind_alley_intro(intro_node: Node) -> void:
	_alley_intro = intro_node


func _ready() -> void:
	hud_icon = "🪨"
	display_name = "Sỏi"
	item_weight = 1.0
	floor_rest_y = 0.055
	interact_radius = 1.0
	respawn_delay = 0.0
	super._ready()


func _build_item_visual() -> void:
	var pebble_mat := make_ink_material(Color(0.46, 0.43, 0.39), 0.85, 0.05)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.11
	sm.radial_segments = 8
	sm.rings = 5
	mi.mesh = sm
	mi.scale = Vector3(1.15, 0.78, 0.95)
	mi.material_override = pebble_mat
	add_child(mi)


func _on_falling_tick(_delta: float) -> bool:
	if _alley_intro != null and is_instance_valid(_alley_intro) and _alley_intro.has_method("try_receive_pebble"):
		if bool(_alley_intro.call("try_receive_pebble", self)):
			return true
	return false


func _on_landed_on_surface(pos: Vector3) -> void:
	if _alley_intro != null and is_instance_valid(_alley_intro):
		if _alley_intro.has_method("try_receive_pebble") and bool(_alley_intro.call("try_receive_pebble", self)):
			return
		if _alley_intro.has_method("on_pebble_dropped_on_ground"):
			_alley_intro.call("on_pebble_dropped_on_ground", pos)


func scatter_to_alley_floor(start_pos: Vector3, launch_vel: Vector3) -> void:
	visible = true
	global_position = start_pos
	carry_state = CarryState.FALLING
	_fall_vel = launch_vel
