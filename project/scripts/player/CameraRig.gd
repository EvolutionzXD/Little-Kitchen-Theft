extends Node3D
class_name CameraRig
## Fixed-pitch third-person camera (no mouse-look) with 3 debug follow modes + occlusion fading.

enum CameraMode {
	SMOOTH_TURN,
	FIXED_45_DELAY,
	AUTO_FIX,
}

signal camera_mode_changed(mode_name: String)

@export_group("Framing")
@export var fixed_pitch_deg: float = -18.0
@export var standing_height: float = 0.18
@export var crouch_height: float = 0.10
@export var occlusion_transparency: float = 0.65

@export_group("Mode 1: Smooth Turn (Driving)")
@export var smooth_turn_speed: float = 2.8

@export_group("Mode 2: Fixed 45° Delay")
@export var delay_45_seconds: float = 0.35
@export var snap_45_turn_speed: float = 6.0

@export_group("Mode 3: Auto-Fix Behind")
@export var auto_fix_delay_seconds: float = 0.45
@export var auto_fix_turn_speed: float = 4.2

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var current_mode: CameraMode = CameraMode.SMOOTH_TURN

var _yaw: float = 0.0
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


func _ready() -> void:
	top_level = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_target_height = standing_height
	_yaw = _facing_to_camera_yaw(_mouse_facing_rad)
	_locked_45_yaw = _snap_to_45(_yaw)
	_pending_45_yaw = _locked_45_yaw
	call_deferred("_emit_mode_name")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				set_camera_mode(CameraMode.SMOOTH_TURN)
			KEY_2:
				set_camera_mode(CameraMode.FIXED_45_DELAY)
			KEY_3:
				set_camera_mode(CameraMode.AUTO_FIX)
			KEY_V:
				set_camera_mode(((current_mode + 1) % 3) as CameraMode)


func set_camera_mode(mode: CameraMode) -> void:
	current_mode = mode
	if mode == CameraMode.FIXED_45_DELAY:
		_locked_45_yaw = _snap_to_45(_yaw)
		_pending_45_yaw = _locked_45_yaw
		_delay_45_timer = 0.0
	elif mode == CameraMode.AUTO_FIX:
		_auto_fix_timer = 0.0
	_emit_mode_name()


func get_mode_name() -> String:
	match current_mode:
		CameraMode.SMOOTH_TURN:
			return "[1] Smooth Camera Turn (Lái xe mượt)"
		CameraMode.FIXED_45_DELAY:
			return "[2] Fixed 45° Angle Delay (Khóa góc 45° trễ)"
		CameraMode.AUTO_FIX:
			return "[3] Auto-Fix Mode (Tự căn sau lưng)"
	return "Unknown"


func update_mouse_motion(facing_rad: float, is_moving: bool, move_input: Vector2) -> void:
	_mouse_facing_rad = facing_rad
	_is_moving = is_moving
	_move_input = move_input


func snap_behind_mouse(facing_rad: float) -> void:
	_mouse_facing_rad = facing_rad
	_yaw = _facing_to_camera_yaw(facing_rad)
	_locked_45_yaw = _snap_to_45(_yaw)
	_pending_45_yaw = _locked_45_yaw


func _physics_process(delta: float) -> void:
	var parent_node := get_parent() as Node3D
	if parent_node == null:
		return

	_update_camera_yaw(delta)

	var target_pos := parent_node.global_position + Vector3(0.0, _target_height, 0.0)
	global_position = global_position.lerp(target_pos, minf(18.0 * delta, 1.0))
	rotation = Vector3(deg_to_rad(fixed_pitch_deg), _yaw, 0.0)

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


func _emit_mode_name() -> void:
	camera_mode_changed.emit(get_mode_name())


func _update_occlusion_fade(target_pos: Vector3) -> void:
	for geo in _faded_geometries:
		if is_instance_valid(geo):
			geo.transparency = 0.0
	_faded_geometries.clear()

	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, target_pos, 1)
	query.collide_with_areas = false

	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return

	var collider: Object = hit.get("collider")
	if collider is GeometryInstance3D:
		var geo := collider as GeometryInstance3D
		geo.transparency = occlusion_transparency
		_faded_geometries.append(geo)
	elif collider is Node:
		for child in (collider as Node).get_children():
			if child is GeometryInstance3D:
				var geo := child as GeometryInstance3D
				geo.transparency = occlusion_transparency
				_faded_geometries.append(geo)
