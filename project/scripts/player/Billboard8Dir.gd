extends Sprite3D
class_name Billboard8Dir
## 8-direction Y-billboard sprite with Paper 3D procedural animation (Idle, Walk, Run, Jump, Fall, Land, Crouch).

@export var target_body: Node3D
@export var facing_angle_rad: float = 0.0

@export_group("Paper 3D Motion")
@export var walk_hop_height: float = 0.025
@export var run_hop_height: float = 0.048
@export var walk_hop_freq: float = 11.0
@export var run_hop_freq: float = 17.0
@export var crouch_height_scale: float = 0.62

var _anim_time: float = 0.0
var _horizontal_speed: float = 0.0
var _vertical_speed: float = 0.0
var _is_on_floor: bool = true
var _is_sprinting: bool = false
var _is_crouching: bool = false

var _squash_scale: Vector3 = Vector3.ONE
var _base_y: float = 0.0


func _ready() -> void:
	_base_y = position.y


func set_motion_state(horiz_speed: float, vert_speed: float, on_floor: bool, sprinting: bool, crouching: bool) -> void:
	_horizontal_speed = horiz_speed
	_vertical_speed = vert_speed
	_is_on_floor = on_floor
	_is_sprinting = sprinting
	_is_crouching = crouching


func trigger_jump() -> void:
	_squash_scale = Vector3(0.78, 1.30, 1.0)


func trigger_land(impact_speed: float) -> void:
	var strength := clampf(impact_speed / 8.5, 0.2, 1.0)
	var sx := lerpf(1.12, 1.36, strength)
	var sy := lerpf(0.86, 0.62, strength)
	_squash_scale = Vector3(sx, sy, 1.0)


func _process(delta: float) -> void:
	_update_8dir_frame()
	_update_paper_animation(delta)


func _update_8dir_frame() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return

	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.0001:
		return
	cam_fwd = cam_fwd.normalized()

	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var char_fwd := Vector3(sin(facing_angle_rad), 0.0, cos(facing_angle_rad))
	# 0=Front, 1=Front-Right, 2=Right, 3=Back-Right, 4=Back, 5=Back-Left, 6=Left, 7=Front-Left
	var angle := atan2(char_fwd.dot(cam_right), char_fwd.dot(-cam_fwd))
	var sector := int(round(angle / (PI / 4.0)))
	frame = posmod(sector, 8)


func _update_paper_animation(delta: float) -> void:
	_anim_time += delta
	_squash_scale = _squash_scale.lerp(Vector3.ONE, minf(12.0 * delta, 1.0))

	var target_scale := Vector3.ONE
	var hop_offset := 0.0

	if not _is_on_floor:
		# Airborne: stretch slightly when rising, elongate subtly when falling fast
		if _vertical_speed > 0.2:
			target_scale = Vector3(0.88, 1.15, 1.0)
		else:
			var fall_stretch := clampf(-_vertical_speed * 0.02, 0.0, 0.14)
			target_scale = Vector3(1.0 - fall_stretch * 0.6, 1.0 + fall_stretch, 1.0)
	elif _horizontal_speed > 0.2:
		# Walking or Running: lively 4-paw scurry hop
		var freq := run_hop_freq if _is_sprinting else walk_hop_freq
		var amp := run_hop_height if _is_sprinting else walk_hop_height
		if _is_crouching:
			amp *= 0.35
			freq *= 0.75
		var wave := absf(sin(_anim_time * freq))
		hop_offset = wave * amp
		var stretch := (wave - 0.5) * (0.14 if _is_sprinting else 0.08)
		target_scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0)
	else:
		# Idle: gentle breathing
		var breath := sin(_anim_time * 3.0) * 0.025
		target_scale = Vector3(1.0 - breath * 0.5, 1.0 + breath, 1.0)

	if _is_crouching:
		target_scale.y *= crouch_height_scale
		target_scale.x *= 1.12

	scale = target_scale * _squash_scale
	position.y = _base_y + hop_offset
