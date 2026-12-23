extends Node3D
class_name OutOfBoundsDeadzone
## Perimeter + under-floor Deadzone triggers that immediately end the run (DEAD) if Mouse escapes map bounds.

@export var map_half_x: float = 18.0
@export var map_half_z: float = 18.5
@export var trigger_margin_xz: float = 0.6
@export var floor_fail_y: float = -0.8
@export var deadzone_reason: String = "Bạn đã rơi ra ngoài bản đồ!"

var _mouse: Node3D = null
var _chef: Node3D = null
var _triggered: bool = false


func _ready() -> void:
	_build_deadzone_areas()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_deadzone):
		gm.run_reset.connect(reset_deadzone)


func _physics_process(_delta: float) -> void:
	check_bounds_now()


func bind_targets(mouse_node: Node3D, chef_node: Node3D = null) -> void:
	_mouse = mouse_node
	_chef = chef_node
	_triggered = false


func reset_deadzone() -> void:
	_triggered = false


func check_bounds_now() -> bool:
	if _triggered or _mouse == null or not is_instance_valid(_mouse):
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	var st := int(gm.get("current_state"))
	if st != GameManager.GameState.PLAYING and st != GameManager.GameState.STRUGGLING:
		return false

	var p := _mouse.global_position
	if p.y < floor_fail_y or absf(p.x) > map_half_x + trigger_margin_xz or absf(p.z) > map_half_z + trigger_margin_xz:
		_trigger_oob()
		return true
	return false


func _build_deadzone_areas() -> void:
	var specs := [
		{ "name": "DeadzoneFloor", "pos": Vector3(0.0, -3.2, 0.0), "size": Vector3(72.0, 4.0, 65.0) },
		{ "name": "DeadzoneWallNorth", "pos": Vector3(0.0, 3.5, -(map_half_z + 0.8 + 3.0)), "size": Vector3(72.0, 17.0, 6.0) },
		{ "name": "DeadzoneWallSouth", "pos": Vector3(0.0, 3.5, map_half_z + 0.8 + 3.0), "size": Vector3(72.0, 17.0, 6.0) },
		{ "name": "DeadzoneWallWest", "pos": Vector3(-(map_half_x + 0.8 + 3.0), 3.5, 0.0), "size": Vector3(6.0, 17.0, 65.0) },
		{ "name": "DeadzoneWallEast", "pos": Vector3(map_half_x + 0.8 + 3.0, 3.5, 0.0), "size": Vector3(6.0, 17.0, 65.0) },
	]
	for spec in specs:
		var area := Area3D.new()
		area.name = spec["name"]
		area.position = spec["pos"]
		area.collision_layer = 0
		area.collision_mask = 2
		area.monitoring = true
		area.monitorable = false
		area.body_entered.connect(_on_deadzone_body_entered)

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["size"]
		col.shape = box
		area.add_child(col)
		add_child(area)


func _on_deadzone_body_entered(body: Node) -> void:
	if _triggered or body == null:
		return
	if body == _mouse or body.is_in_group("player"):
		_trigger_oob()


func _trigger_oob() -> void:
	if _triggered:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	var st := int(gm.get("current_state"))
	if st != GameManager.GameState.PLAYING and st != GameManager.GameState.STRUGGLING:
		return

	_triggered = true
	if _mouse and is_instance_valid(_mouse) and _mouse.has_method("force_cancel_interactions_for_death"):
		_mouse.force_cancel_interactions_for_death()
	if _chef and is_instance_valid(_chef) and _chef.has_method("cancel_hold_on_oob"):
		_chef.cancel_hold_on_oob()
	if gm.has_method("trigger_out_of_bounds_death"):
		gm.trigger_out_of_bounds_death(deadzone_reason)
	elif gm.has_method("trigger_player_death"):
		gm.trigger_player_death(deadzone_reason)
