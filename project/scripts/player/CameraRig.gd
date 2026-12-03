extends Node3D
class_name CameraRig
## Third-person camera orbit (mouse-look default) with 3 optional behind-mouse follow modes, camera shake, and occlusion fading.

enum CameraMode {
	MOUSE_ORBIT,
	SMOOTH_TURN,
	FIXED_45_DELAY,
	AUTO_FIX,
}

signal camera_mode_changed(mode_name: String)

@export_group("Mouse Orbit")
@export var mouse_sensitivity: float = 0.0025
@export var min_pitch_deg: float = -45.0
@export var max_pitch_deg: float = 40.0

@export_group("Framing")
@export var fixed_pitch_deg: float = -18.0
@export var standing_height: float = 0.18
@export var crouch_height: float = 0.10
@export var occlusion_transparency: float = 0.65

@export_group("Mode 2: Smooth Turn (Driving)")
@export var smooth_turn_speed: float = 2.8

@export_group("Mode 3: Fixed 45° Delay")
@export var delay_45_seconds: float = 0.35
@export var snap_45_turn_speed: float = 6.0

@export_group("Mode 4: Auto-Fix Behind")
@export var auto_fix_delay_seconds: float = 0.45
@export var auto_fix_turn_speed: float = 4.2

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var current_mode: CameraMode = CameraMode.MOUSE_ORBIT

var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-18.0)
var _target_height: float = 0.18
var _faded_geometries: Array[GeometryInstance3D] = []

# Motion info fed by MouseController
var _mouse_facing_rad: float = PI
var _is_moving: bool = false
var _move_input: Vector2 = Vector2.ZERO

# Mode 2 (45° delay) state
var _pending_45_yaw: float = 0.0
var _locked_45_yaw: float = 0.0
var _delay_45_timer: float = 0.0

# Mode 3 (Auto-Fix) state
var _auto_fix_timer: float = 0.0

# Camera shake state
var _shake_timer: float = 0.0
var _shake_duration: float = 0.0
var _shake_intensity: float = 0.0


func _ready() -> void:
	top_level = true
	_target_height = standing_height
	_yaw = _facing_to_camera_yaw(_mouse_facing_rad)
	_pitch = deg_to_rad(fixed_pitch_deg)
	_locked_45_yaw = _snap_to_45(_yaw)
	_pending_45_yaw = _locked_45_yaw

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if current_mode == CameraMode.MOUSE_ORBIT else Input.MOUSE_MODE_VISIBLE

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset"):
		gm.run_reset.connect(_on_run_reset)

	call_deferred("_emit_mode_name")
	call_deferred("_register_camera_ignore_colliders")


func _register_camera_ignore_colliders() -> void:
	if spring_arm == null or not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("camera_ignore"):
		if node is CollisionObject3D:
			spring_arm.add_excluded_object((node as CollisionObject3D).get_rid())


func _on_run_reset() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if current_mode == CameraMode.MOUSE_ORBIT else Input.MOUSE_MODE_VISIBLE


func trigger_shake(intensity: float = 0.08, duration: float = 0.2) -> void:
	_shake_intensity = maxf(intensity, _shake_intensity)
	_shake_duration = maxf(duration, 0.01)
	_shake_timer = maxf(_shake_timer, duration)


func apply_mouse_look_delta(relative: Vector2) -> void:
	_yaw = wrapf(_yaw - relative.x * mouse_sensitivity, -PI, PI)
	_pitch = clampf(
		_pitch - relative.y * mouse_sensitivity,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and int(gm.get("current_state")) == gm.GameState.DEAD:
		return

	if current_mode == CameraMode.MOUSE_ORBIT and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_mouse_look_delta(event.relative)
	elif current_mode == CameraMode.MOUSE_ORBIT and event.is_action_pressed("pause"):
		if DisplayServer.get_name() != "headless":
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif current_mode == CameraMode.MOUSE_ORBIT and event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				set_camera_mode(CameraMode.MOUSE_ORBIT)
			KEY_2:
				set_camera_mode(CameraMode.SMOOTH_TURN)
			KEY_3:
				set_camera_mode(CameraMode.FIXED_45_DELAY)
			KEY_4:
				set_camera_mode(CameraMode.AUTO_FIX)
			KEY_V:
				set_camera_mode(((current_mode + 1) % 4) as CameraMode)


func set_camera_mode(mode: CameraMode) -> void:
	current_mode = mode
	if mode == CameraMode.MOUSE_ORBIT:
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_pitch = deg_to_rad(fixed_pitch_deg)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if mode == CameraMode.FIXED_45_DELAY:
			_locked_45_yaw = _snap_to_45(_yaw)
			_pending_45_yaw = _locked_45_yaw
			_delay_45_timer = 0.0
		elif mode == CameraMode.AUTO_FIX:
			_auto_fix_timer = 0.0
	_emit_mode_name()


func get_mode_name() -> String:
	match current_mode:
		CameraMode.MOUSE_ORBIT:
			return "[1] Mouse Orbit (Xoay theo chuột)"
		CameraMode.SMOOTH_TURN:
			return "[2] Smooth Camera Turn (Lái xe mượt)"
		CameraMode.FIXED_45_DELAY:
			return "[3] Fixed 45° Angle Delay (Khóa góc 45° trễ)"
		CameraMode.AUTO_FIX:
			return "[4] Auto-Fix Mode (Tự căn sau lưng)"
	return "Unknown"


func update_mouse_motion(facing_rad: float, is_moving: bool, move_input: Vector2) -> void:
	_mouse_facing_rad = facing_rad
	_is_moving = is_moving
	_move_input = move_input


func snap_behind_mouse(facing_rad: float) -> void:
	_mouse_facing_rad = facing_rad
	_yaw = _facing_to_camera_yaw(facing_rad)
	_pitch = deg_to_rad(fixed_pitch_deg)
	_locked_45_yaw = _snap_to_45(_yaw)
	_pending_45_yaw = _locked_45_yaw


func _physics_process(delta: float) -> void:
	var parent_node := get_parent() as Node3D
	if parent_node == null:
		return

	if current_mode != CameraMode.MOUSE_ORBIT:
		_update_camera_yaw(delta)

	var target_pos := parent_node.global_position + Vector3(0.0, _target_height, 0.0)
	global_position = global_position.lerp(target_pos, minf(18.0 * delta, 1.0))
	var active_pitch := _pitch if current_mode == CameraMode.MOUSE_ORBIT else deg_to_rad(fixed_pitch_deg)
	rotation = Vector3(active_pitch, _yaw, 0.0)

	if camera:
		if _shake_timer > 0.0:
			_shake_timer = maxf(_shake_timer - delta, 0.0)
			var ratio := _shake_timer / maxf(_shake_duration, 0.001)
			var mag := _shake_intensity * ratio
			camera.h_offset = randf_range(-mag, mag)
			camera.v_offset = randf_range(-mag, mag)
			if _shake_timer <= 0.0:
				_shake_intensity = 0.0
				camera.h_offset = 0.0
				camera.v_offset = 0.0
		else:
			camera.h_offset = 0.0
			camera.v_offset = 0.0

	_update_occlusion_fade(target_pos)


func _update_camera_yaw(delta: float) -> void:
	var desired_behind_yaw := _facing_to_camera_yaw(_mouse_facing_rad)

	match current_mode:
		CameraMode.SMOOTH_TURN:
			# Driving-style: smoothly swing behind the mouse whenever moving
			if _is_moving:
				# Don't flip 180 immediately when walking straight backwards toward camera (S only)
				var backing_up := _move_input.y > 0.5 and absf(_move_input.x) < 0.2
				if not backing_up:
					_yaw = lerp_angle(_yaw, desired_behind_yaw, minf(smooth_turn_speed * delta, 1.0))

		CameraMode.FIXED_45_DELAY:
			# Snap desired angle to nearest 45-degree step; wait delay before rotating
			if _is_moving:
				var snapped := _snap_to_45(desired_behind_yaw)
				if absf(angle_difference(snapped, _pending_45_yaw)) > 0.05:
					_pending_45_yaw = snapped
					_delay_45_timer = 0.0
				else:
					_delay_45_timer += delta
					if _delay_45_timer >= delay_45_seconds:
						_locked_45_yaw = _pending_45_yaw
			_yaw = lerp_angle(_yaw, _locked_45_yaw, minf(snap_45_turn_speed * delta, 1.0))

		CameraMode.AUTO_FIX:
			# Stay steady during quick strafes; auto-align behind mouse after holding forward/moving steadily
			var is_strafing_only := absf(_move_input.x) > 0.2 and absf(_move_input.y) < 0.2
			if _is_moving and not is_strafing_only and _move_input.y <= 0.2:
				_auto_fix_timer += delta
				if _auto_fix_timer >= auto_fix_delay_seconds:
					_yaw = lerp_angle(_yaw, desired_behind_yaw, minf(auto_fix_turn_speed * delta, 1.0))
			else:
				_auto_fix_timer = 0.0


func _facing_to_camera_yaw(facing_rad: float) -> float:
	# Camera looks along -Z in its local space; facing_rad=0 is +Z, so behind mouse is facing_rad + PI
	return wrapf(facing_rad + PI, -PI, PI)


func _snap_to_45(angle_rad: float) -> float:
	var step := PI / 4.0
	return wrapf(roundf(angle_rad / step) * step, -PI, PI)


func set_crouch_offset(crouching: bool) -> void:
	_target_height = crouch_height if crouching else standing_height


func get_yaw() -> float:
	return _yaw


func get_pitch() -> float:
	return _pitch


func _emit_mode_name() -> void:
	camera_mode_changed.emit(get_mode_name())


func _update_occlusion_fade(target_pos: Vector3) -> void:
	for geo in _faded_geometries:
		if is_instance_valid(geo):
			geo.transparency = 0.0
			_set_dither_fade(geo, 1.0)
	_faded_geometries.clear()

	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, target_pos, 1)
	query.collide_with_areas = false

	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return

	var collider: Object = hit.get("collider")
	if collider is Node and (collider as Node).is_in_group("camera_ignore"):
		return
	if collider is GeometryInstance3D:
		var geo := collider as GeometryInstance3D
		geo.transparency = occlusion_transparency
		_set_dither_fade(geo, 1.0 - occlusion_transparency)
		_faded_geometries.append(geo)
	elif collider is Node:
		for child in (collider as Node).get_children():
			if child is GeometryInstance3D:
				var geo := child as GeometryInstance3D
				geo.transparency = occlusion_transparency
				_set_dither_fade(geo, 1.0 - occlusion_transparency)
				_faded_geometries.append(geo)


func _set_dither_fade(geo: GeometryInstance3D, alpha_val: float) -> void:
	if geo.material_override is ShaderMaterial:
		(geo.material_override as ShaderMaterial).set_shader_parameter("fade_alpha", alpha_val)
	elif geo is CSGShape3D and (geo as CSGShape3D).material is ShaderMaterial:
		((geo as CSGShape3D).material as ShaderMaterial).set_shader_parameter("fade_alpha", alpha_val)
