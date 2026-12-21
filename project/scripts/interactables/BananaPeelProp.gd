extends "res://scripts/interactables/CarryableItem.gd"
class_name BananaPeelProp
## ============================================================================
## BananaPeelProp — Comical Slip-Trap Item (Inherits CarryableItem)
## ============================================================================
## Found near trash cans. Mouse grabs ("[E] Grab") and drops ("[Q] Drop") on
## the floor. When Chef steps on a dropped peel, he plays his 8-dir 5-frame
## slip-and-fall animation and is stunned for 3.6 seconds.
## ============================================================================

signal peel_picked_up(icon: String, label: String)
signal peel_dropped(label_substring: String)

@export var chef_slip_radius: float = 1.15
@export var stun_duration: float = 3.6

var _chef: ChefController = null
var _voice_system: Node = null
var _armed_trap: bool = false


func bind_targets(mouse: MouseController, chef: ChefController) -> void:
	bind_mouse(mouse)
	_chef = chef


func bind_voice_system(voice_sys: Node) -> void:
	_voice_system = voice_sys


func _ready() -> void:
	hud_icon = "🍌"
	display_name = "Vỏ Chuối"
	item_weight = 0.15
	floor_rest_y = 0.02
	interact_radius = 1.0
	respawn_delay = 35.0
	super._ready()
	item_picked_up.connect(func(ic: String, lbl: String): peel_picked_up.emit(ic, lbl))
	item_dropped.connect(func(lbl: String): peel_dropped.emit(lbl))


func pickup_by_mouse() -> void:
	var prev_state := carry_state
	super.pickup_by_mouse()
	if prev_state == CarryState.ON_GROUND and carry_state == CarryState.CARRIED:
		if _voice_system and is_instance_valid(_voice_system) and _voice_system.has_method("play_cue"):
			_voice_system.call("play_cue", "banana_first_pickup", true)


func _build_item_visual() -> void:
	var peel_mat := make_ink_material(Color(0.98, 0.82, 0.14), 0.48, 0.0)
	var stem_mat := make_ink_material(Color(0.32, 0.20, 0.08), 0.85, 0.0)
	for i in 3:
		var ang := float(i) * TAU / 3.0
		var petal := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.025, 0.18)
		petal.mesh = bm
		petal.material_override = peel_mat
		petal.position = Vector3(sin(ang) * 0.09, 0.035, cos(ang) * 0.09)
		petal.rotation = Vector3(0.35, ang, 0.0)
		add_child(petal)
	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.022
	sm.bottom_radius = 0.032
	sm.height = 0.07
	stem.mesh = sm
	stem.position = Vector3(0.0, 0.07, 0.0)
	stem.material_override = stem_mat
	add_child(stem)


func _on_landed_on_surface(_pos: Vector3) -> void:
	_armed_trap = (carry_state == CarryState.ON_GROUND)


func _on_ground_tick(_delta: float) -> void:
	if not _armed_trap:
		return
	if _chef == null or not is_instance_valid(_chef) or not _chef.ai_active:
		return
	if _chef.current_state in [ChefController.AIState.STUNNED, ChefController.AIState.HOLDING_PLAYER]:
		return
	var dist := Vector2(_chef.global_position.x - global_position.x, _chef.global_position.z - global_position.z).length()
	if dist <= chef_slip_radius:
		_armed_trap = false
		consume_item()
		_chef.trigger_banana_slip(stun_duration)
		if _voice_system and is_instance_valid(_voice_system) and _voice_system.has_method("play_cue") and _is_chef_visible_to_mouse():
			_voice_system.call("play_cue", "chef_slip_witnessed", false)


func _is_chef_visible_to_mouse() -> bool:
	if _mouse == null or not is_instance_valid(_mouse) or _chef == null or not is_instance_valid(_chef):
		return false
	if _mouse.global_position.distance_to(_chef.global_position) > 12.0:
		return false
	if not is_inside_tree() or get_world_3d() == null or get_world_3d().direct_space_state == null:
		return false
	var from_pos := _mouse.global_position + Vector3(0.0, 0.25, 0.0)
	var to_pos := _chef.global_position + Vector3(0.0, 1.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()


func respawn_at_origin() -> void:
	_armed_trap = false
	super.respawn_at_origin()
