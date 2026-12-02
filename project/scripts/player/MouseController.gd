extends CharacterBody3D
class_name MouseController
## Third-person 3D controller for the tiny mouse with crouch/crawl, sprint noise, and 8-dir Paper 3D billboard animation.

signal state_text_changed(state_text: String)

@export_group("Movement")
@export var walk_speed: float = 2.4
@export var sprint_speed: float = 4.2
@export var crouch_speed: float = 1.6
@export var acceleration: float = 16.0
@export var jump_velocity: float = 4.6
@export var gravity: float = 12.5

@export_group("Noise")
@export var sprint_noise_interval: float = 0.35
@export var sprint_noise_radius: float = 4.5

@onready var standing_collision: CollisionShape3D = $StandingCollision
@onready var crouching_collision: CollisionShape3D = $CrouchingCollision
@onready var ceiling_check: RayCast3D = $CeilingCheck
@onready var floor_shadow_ray: RayCast3D = $FloorShadowRay
@onready var blob_shadow: Sprite3D = $BlobShadow
@onready var billboard_sprite: Billboard8Dir = $BillboardSprite
@onready var camera_rig: CameraRig = $CameraRig

var is_crouching: bool = false
var is_caught: bool = false
var _spawn_position: Vector3 = Vector3.ZERO
var _spawn_facing_rad: float = -PI * 0.5
var _noise_timer: float = 0.0
var _last_state_text: String = ""
var _was_on_floor: bool = true
var _last_vertical_velocity: float = 0.0


func _ready() -> void:
	_spawn_position = global_position
	# Face West (-X), looking directly out the Janitor door into the Kitchen
	_spawn_facing_rad = -PI * 0.5
	billboard_sprite.facing_angle_rad = _spawn_facing_rad
	camera_rig.snap_behind_mouse(billboard_sprite.facing_angle_rad)
	_apply_crouch_state(false)


func _physics_process(delta: float) -> void:
	if is_caught:
		velocity = Vector3.ZERO
		blob_shadow.visible = false
		return

	_handle_crouch()
	_handle_movement(delta)
	_update_blob_shadow()
	_emit_state_text()


func begin_caught(hand_world_pos: Vector3) -> void:
	is_caught = true
	velocity = Vector3.ZERO
	standing_collision.set_deferred("disabled", true)
	crouching_collision.set_deferred("disabled", true)
	blob_shadow.visible = false
	billboard_sprite.set_caught(true)
	global_position = hand_world_pos
	camera_rig.update_mouse_motion(billboard_sprite.facing_angle_rad, false, Vector2.ZERO)
	_last_state_text = "BỊ ĐẦU BẾP TÓM!!"
	state_text_changed.emit(_last_state_text)


func update_caught_position(hand_world_pos: Vector3) -> void:
	if is_caught:
		global_position = hand_world_pos


func respawn_at_start() -> void:
	is_caught = false
	velocity = Vector3.ZERO
	billboard_sprite.set_caught(false)
	_apply_crouch_state(false)
	global_position = _spawn_position
	billboard_sprite.facing_angle_rad = _spawn_facing_rad
	camera_rig.snap_behind_mouse(_spawn_facing_rad)
	_was_on_floor = true
	_last_state_text = ""
	_emit_state_text()


func _handle_crouch() -> void:
	var wants_crouch := Input.is_action_pressed("crouch")
	if wants_crouch:
		if not is_crouching:
			_apply_crouch_state(true)
	elif is_crouching:
		ceiling_check.force_raycast_update()
		if not ceiling_check.is_colliding():
			_apply_crouch_state(false)


func _apply_crouch_state(crouching: bool) -> void:
	is_crouching = crouching
	standing_collision.disabled = crouching
	crouching_collision.disabled = not crouching
	camera_rig.set_crouch_offset(crouching)


func _handle_movement(delta: float) -> void:
	var jumped_this_frame := false
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching:
		velocity.y = jump_velocity
		jumped_this_frame = true

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_yaw := camera_rig.get_yaw()
	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var move_dir := (cam_basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var is_sprinting := Input.is_action_pressed("sprint") and not is_crouching and move_dir.length_squared() > 0.01
	var target_speed := crouch_speed if is_crouching else (sprint_speed if is_sprinting else walk_speed)

	if move_dir.length_squared() > 0.001:
		velocity.x = move_toward(velocity.x, move_dir.x * target_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * target_speed, acceleration * delta)
		billboard_sprite.facing_angle_rad = atan2(move_dir.x, move_dir.z)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	_last_vertical_velocity = velocity.y
	move_and_slide()

	var on_floor_now := is_on_floor()
	if jumped_this_frame:
		billboard_sprite.trigger_jump()
	elif not _was_on_floor and on_floor_now and _last_vertical_velocity < -1.0:
		billboard_sprite.trigger_land(absf(_last_vertical_velocity))
	_was_on_floor = on_floor_now

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var is_moving := move_dir.length_squared() > 0.001
	camera_rig.update_mouse_motion(billboard_sprite.facing_angle_rad, is_moving, input_dir)
	billboard_sprite.set_motion_state(horiz_speed, velocity.y, on_floor_now, is_sprinting, is_crouching)

	if is_sprinting and on_floor_now:
		_noise_timer += delta
		if _noise_timer >= sprint_noise_interval:
			_noise_timer = 0.0
			var sound_bus := get_node_or_null("/root/SoundEventBus")
			if sound_bus:
				sound_bus.emit_sound(global_position, sprint_noise_radius, 0.8, "mouse_sprint")
	else:
		_noise_timer = 0.0


func _update_blob_shadow() -> void:
	floor_shadow_ray.force_raycast_update()
	if floor_shadow_ray.is_colliding():
		blob_shadow.visible = true
		var hit_point := floor_shadow_ray.get_collision_point()
		blob_shadow.global_position = hit_point + Vector3(0.0, 0.006, 0.0)
		var height_above := maxf(global_position.y - hit_point.y, 0.0)
		var s := clampf(1.0 - height_above * 0.35, 0.45, 1.0)
		blob_shadow.scale = Vector3(s, s, s)
	else:
		blob_shadow.visible = false


func _emit_state_text() -> void:
	var state := "Đứng"
	if not is_on_floor():
		state = "Đang nhảy" if velocity.y > 0.0 else "Đang rơi"
	elif is_crouching:
		ceiling_check.force_raycast_update()
		state = "Chui gầm" if ceiling_check.is_colliding() else "Cúi người"
	elif Input.is_action_pressed("sprint") and Vector2(velocity.x, velocity.z).length() > walk_speed + 0.2:
		state = "Chạy nhanh (Ồn)"
	elif Vector2(velocity.x, velocity.z).length() > 0.2:
		state = "Đi bộ"

	if state != _last_state_text:
		_last_state_text = state
		state_text_changed.emit(state)
