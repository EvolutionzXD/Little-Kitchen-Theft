extends CharacterBody3D
class_name ChefController
## Giant Chef patrolling the Boss Office and catching the mouse on hitbox contact.

signal mouse_caught_started
signal mouse_caught_finished

@export_group("Patrol")
@export var walk_speed: float = 1.65
@export var waypoint_tolerance: float = 0.25
@export var pause_at_waypoint: float = 1.1
@export var patrol_points: Array[Vector3] = [
	Vector3(-2.1, 0.0, 5.5),
	Vector3(2.1, 0.0, 5.5),
	Vector3(2.2, 0.0, 8.6),
	Vector3(-0.9, 0.0, 8.6),
]

@export_group("Catch")
@export var catch_duration: float = 1.8
@export var catch_cooldown: float = 1.2

@onready var billboard: ChefBillboard = $ChefBillboard
@onready var catch_area: Area3D = $CatchArea

var _current_wp_idx: int = 0
var _pause_timer: float = 0.0
var _is_catching: bool = false
var _catch_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _caught_mouse: MouseController = null


func _ready() -> void:
	if catch_area:
		catch_area.body_entered.connect(_on_catch_area_body_entered)


func _physics_process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)

	if _is_catching:
		_process_catching(delta)
		return

	_process_patrol(delta)


func _process_patrol(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 12.0 * delta

	if patrol_points.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		move_and_slide()
		return

	if _pause_timer > 0.0:
		_pause_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		move_and_slide()
		return

	var target := patrol_points[_current_wp_idx]
	var to_target := target - global_position
	to_target.y = 0.0

	if to_target.length() <= waypoint_tolerance:
		_current_wp_idx = (_current_wp_idx + 1) % patrol_points.size()
		_pause_timer = pause_at_waypoint
		velocity.x = 0.0
		velocity.z = 0.0
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
	else:
		var dir := to_target.normalized()
		velocity.x = dir.x * walk_speed
		velocity.z = dir.z * walk_speed
		billboard.facing_angle_rad = atan2(dir.x, dir.z)
		billboard.set_anim_state(ChefBillboard.AnimState.WALK)

	move_and_slide()


func _process_catching(delta: float) -> void:
	velocity = Vector3.ZERO
	billboard.set_anim_state(ChefBillboard.AnimState.HOLD_UP)

	# Keep the caught mouse floating right over the Chef's raised hand relative to the camera
	if is_instance_valid(_caught_mouse):
		_caught_mouse.update_caught_position(_get_raised_hand_world_pos())

	_catch_timer -= delta
	if _catch_timer <= 0.0:
		_is_catching = false
		_cooldown_timer = catch_cooldown
		if is_instance_valid(_caught_mouse):
			_caught_mouse.respawn_at_start()
		_caught_mouse = null
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		mouse_caught_finished.emit()


func _get_raised_hand_world_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return global_position + Vector3(-0.65, 1.92, 0.15)
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()
	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	# In Chef Hold-Up Front view, his raised hand is on the viewer's left (-cam_right) and high up (~1.92m)
	return global_position - cam_right * 0.68 + Vector3(0.0, 1.88, 0.0) - cam_fwd * 0.18


func _on_catch_area_body_entered(body: Node3D) -> void:
	if _is_catching or _cooldown_timer > 0.0:
		return
	if body is MouseController:
		var mouse := body as MouseController
		if mouse.is_caught:
			return
		_is_catching = true
		_catch_timer = catch_duration
		_caught_mouse = mouse
		mouse.begin_caught(_get_raised_hand_world_pos())
		mouse_caught_started.emit()
