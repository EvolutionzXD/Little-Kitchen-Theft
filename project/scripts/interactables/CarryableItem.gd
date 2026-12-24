extends "res://scripts/interactables/InteractableBase.gd"
class_name CarryableItem
## ============================================================================
## CarryableItem — Shared OOP Base Class for Grabbable/Droppable Mouse Items
## ============================================================================
## Inherited by PebbleItem (Sỏi) and BananaPeelProp (Vỏ Chuối).
## Features:
##   - Minimalist tiny prompts: "[E] Grab" on ground, "[Q] Drop" while carried.
##   - Only 1 CarryableItem can be held in the mouse's mouth at a time.
##   - Dropping releases the item with gravity so it can fall into receivers
##     (e.g. dropping Pebbles from an upper shelf into the open Paint Can).
## ============================================================================

signal item_picked_up(icon: String, label: String)
signal item_dropped(label_substring: String)

enum CarryState {
	ON_GROUND,
	CARRIED,
	FALLING,
	IN_CONTAINER,
	CONSUMED,
}

static var _currently_carried: Node = null

@export var hud_icon: String = "🪨"
@export var display_name: String = "Item"
@export var item_weight: float = 1.0
@export var floor_rest_y: float = 0.04
@export var respawn_delay: float = 0.0

var carry_state: CarryState = CarryState.ON_GROUND
var _spawn_pos: Vector3 = Vector3.ZERO
var _fall_vel: Vector3 = Vector3.ZERO
var _respawn_timer: float = 0.0
var _original_parent: Node = null
var _paint_can_receiver: Node = null


func bind_paint_can_receiver(receiver: Node) -> void:
	_paint_can_receiver = receiver


func _ready() -> void:
	tiny_prompt_text = "[E] Grab"
	super._ready()
	add_to_group("carryable_items")
	_original_parent = get_parent()
	_spawn_pos = global_position
	_build_item_visual()


func _build_item_visual() -> void:
	# Overridden by child classes (PebbleItem, BananaPeelProp)
	pass


func _process(delta: float) -> void:
	match carry_state:
		CarryState.ON_GROUND:
			var can_grab := (_currently_carried == null or not is_instance_valid(_currently_carried))
			var in_rng := can_grab and is_mouse_in_range()
			var now_near := in_rng and InteractableBase.report_prompt_candidate(self, get_mouse_dist_xz())
			var am_g := get_node_or_null("/root/AudioManager")
			var grab_k: String = am_g.get_action_key_label("interact") if (am_g and am_g.has_method("get_action_key_label")) else "E"
			set_tiny_prompt_visible(now_near, "[%s] Grab" % grab_k)
			_is_mouse_near = now_near
			_on_ground_tick(delta)
		CarryState.CARRIED:
			if _mouse and is_instance_valid(_mouse):
				var fwd := _get_mouse_forward_xz()
				global_position = _mouse.global_position + fwd * 0.24 + Vector3(0.0, 0.14, 0.0)
				var am_d := get_node_or_null("/root/AudioManager")
				var drop_k: String = am_d.get_action_key_label("env_interact") if (am_d and am_d.has_method("get_action_key_label")) else "Q"
				set_tiny_prompt_visible(true, "[%s] Drop" % drop_k)
			else:
				drop_from_mouse()
		CarryState.FALLING:
			set_tiny_prompt_visible(false)
			_step_falling(delta)
		CarryState.IN_CONTAINER:
			set_tiny_prompt_visible(false)
		CarryState.CONSUMED:
			set_tiny_prompt_visible(false)
			if respawn_delay > 0.0:
				_respawn_timer -= delta
				if _respawn_timer <= 0.0:
					respawn_at_origin()


func _unhandled_input(event: InputEvent) -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		return
	if not (event is InputEventKey):
		return
	if carry_state == CarryState.CARRIED:
		var pressed_drop: bool = (InputMap.has_action("env_interact") and event.is_action_pressed("env_interact")) or (event.pressed and not event.echo and event.physical_keycode == KEY_Q and not InputMap.has_action("env_interact"))
		if pressed_drop:
			var vp := get_viewport()
			if vp:
				vp.set_input_as_handled()
			drop_from_mouse()
	elif carry_state == CarryState.ON_GROUND and _is_mouse_near:
		if InputMap.has_action("interact") and event.is_action_pressed("interact"):
			var vp := get_viewport()
			if vp:
				vp.set_input_as_handled()
			pickup_by_mouse()


func pickup_by_mouse() -> void:
	if _currently_carried != null and is_instance_valid(_currently_carried) and _currently_carried != self:
		return
	_currently_carried = self
	carry_state = CarryState.CARRIED
	_is_mouse_near = false
	item_picked_up.emit(hud_icon, display_name)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("cheese_pickup", -8.0, randf_range(1.15, 1.32))


func drop_from_mouse() -> void:
	if _currently_carried == self:
		_currently_carried = null
	carry_state = CarryState.FALLING
	set_tiny_prompt_visible(false)
	var fwd := _get_mouse_forward_xz()
	if _mouse and is_instance_valid(_mouse):
		global_position = _mouse.global_position + fwd * 0.24 + Vector3(0.0, 0.12, 0.0)
	_fall_vel = fwd * 0.48 + Vector3(0.0, 0.28, 0.0)
	item_dropped.emit(display_name)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_push", global_position, 6.0, -8.0, 0.05, 1.35)


static func clear_carried_reference() -> void:
	_currently_carried = null


static func has_carried_item() -> bool:
	return _currently_carried != null and is_instance_valid(_currently_carried)


static func get_carried_item() -> Node:
	if _currently_carried != null and is_instance_valid(_currently_carried):
		return _currently_carried
	return null


func _step_falling(delta: float) -> void:
	_fall_vel.y -= 11.5 * delta
	var horiz_step := Vector3(_fall_vel.x * delta, 0.0, _fall_vel.z * delta)
	if horiz_step.length_squared() > 0.000001 and is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var hq := PhysicsRayQueryParameters3D.create(global_position, global_position + horiz_step)
		hq.collision_mask = 1
		var hhit := get_world_3d().direct_space_state.intersect_ray(hq)
		if not hhit.is_empty():
			var hpos: Vector3 = hhit["position"] as Vector3
			var hnorm: Vector3 = hhit["normal"] as Vector3
			global_position.x = hpos.x + hnorm.x * 0.08
			global_position.z = hpos.z + hnorm.z * 0.08
			_fall_vel.x = 0.0
			_fall_vel.z = 0.0
			horiz_step = Vector3.ZERO
	global_position += Vector3(horiz_step.x, _fall_vel.y * delta, horiz_step.z)
	if _try_enter_paint_can_receiver():
		return
	if _on_falling_tick(delta):
		return
	# Raycast down to land cleanly on any solid surface or floor
	var land_y := _find_surface_y_below(global_position)
	if global_position.y <= land_y:
		global_position.y = land_y
		_fall_vel = Vector3.ZERO
		if _try_enter_paint_can_receiver():
			return
		carry_state = CarryState.ON_GROUND
		_on_landed_on_surface(global_position)


func _try_enter_paint_can_receiver() -> bool:
	if _paint_can_receiver != null and is_instance_valid(_paint_can_receiver) and _paint_can_receiver.has_method("try_receive_item"):
		return bool(_paint_can_receiver.call("try_receive_item", self))
	return false


func place_in_container(container_root: Node3D, local_pos: Vector3, local_rot: Vector3) -> void:
	var was_carried := (_currently_carried == self) or (carry_state == CarryState.CARRIED)
	if _currently_carried == self:
		_currently_carried = null
	carry_state = CarryState.IN_CONTAINER
	_is_mouse_near = false
	_fall_vel = Vector3.ZERO
	set_tiny_prompt_visible(false)
	visible = true
	if container_root != null and is_instance_valid(container_root) and get_parent() != container_root:
		reparent(container_root, false)
	position = local_pos
	rotation = local_rot
	if was_carried:
		item_dropped.emit(display_name)


func eject_from_container(world_start_pos: Vector3, launch_vel: Vector3) -> void:
	if _original_parent != null and is_instance_valid(_original_parent) and get_parent() != _original_parent:
		reparent(_original_parent, false)
	visible = true
	rotation = Vector3.ZERO
	global_position = world_start_pos
	carry_state = CarryState.FALLING
	_fall_vel = launch_vel


func _find_surface_y_below(pos: Vector3) -> float:
	var w3d := get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return floor_rest_y
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.18, 0.0), pos + Vector3(0.0, -0.35, 0.0))
	q.collision_mask = 1
	var hit := w3d.direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return float((hit["position"] as Vector3).y) + floor_rest_y
	return floor_rest_y


func consume_item() -> void:
	if _currently_carried == self:
		_currently_carried = null
	carry_state = CarryState.CONSUMED
	visible = false
	set_tiny_prompt_visible(false)
	_respawn_timer = respawn_delay


func respawn_at_origin() -> void:
	if _currently_carried == self:
		_currently_carried = null
	if _original_parent != null and is_instance_valid(_original_parent) and get_parent() != _original_parent:
		reparent(_original_parent, false)
	carry_state = CarryState.ON_GROUND
	global_position = _spawn_pos
	rotation = Vector3.ZERO
	_fall_vel = Vector3.ZERO
	visible = true
	reset_physics_interpolation()


func _get_mouse_forward_xz() -> Vector3:
	if _mouse == null or not is_instance_valid(_mouse):
		return Vector3.FORWARD
	if _mouse.billboard_sprite:
		var ang := _mouse.billboard_sprite.facing_angle_rad
		return Vector3(sin(ang), 0.0, cos(ang))
	return Vector3(sin(_mouse.rotation.y), 0.0, cos(_mouse.rotation.y))


func _on_ground_tick(_delta: float) -> void:
	pass


func _on_falling_tick(_delta: float) -> bool:
	return false


func _on_landed_on_surface(_pos: Vector3) -> void:
	pass
