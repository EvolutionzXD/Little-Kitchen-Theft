extends Sprite3D
class_name ChefBillboard
## 8-direction Y-billboard for the giant 3.28m Chef villain with 2D-compatible bend/grab postures.

enum AnimState {
	IDLE,
	WALK,
	RUN,
	HOLD_UP,
}

@export var facing_angle_rad: float = 0.0

@export_group("Sprite Sheets")
@export var idle_texture: Texture2D
@export var walk_texture: Texture2D
@export var run_texture: Texture2D
@export var hold_up_texture: Texture2D

@export_group("Animation FPS")
@export var walk_fps: float = 5.0
@export var run_fps: float = 8.0

var current_state: AnimState = AnimState.IDLE
var _cycle_frame: float = 0.0
var _anim_time: float = 0.0
var _posture_pose: String = "NORMAL"
var _lunge_world_offset: Vector3 = Vector3.ZERO
var _hold_shake_impulse: float = 0.0
var _is_crushing: bool = false


func set_anim_state(new_state: AnimState) -> void:
	if current_state != new_state:
		current_state = new_state
		_cycle_frame = 0.0


func set_posture_pose(pose: String, lunge_world_dir: Vector3 = Vector3.ZERO) -> void:
	_posture_pose = pose
	_lunge_world_offset = lunge_world_dir
	if pose != "HOLD_SHAKE":
		_is_crushing = false


func pulse_hold_shake() -> void:
	_hold_shake_impulse = 1.0


func set_crushing(crushing: bool) -> void:
	_is_crushing = crushing


func _process(delta: float) -> void:
	_anim_time += delta
	_hold_shake_impulse = maxf(_hold_shake_impulse - delta * 4.5, 0.0)
	var sector := _compute_8dir_sector()

	match current_state:
		AnimState.HOLD_UP:
			if hold_up_texture != null:
				_set_sheet(hold_up_texture, 4, 2, false)
				# Lock to Front view during the dramatic caught pose
				frame = 0
		AnimState.WALK:
			if walk_texture != null:
				var dir5 := _sector_to_5dir_row(sector)
				_set_sheet(walk_texture, 4, 5, dir5.y == 1)
				_cycle_frame = fmod(_cycle_frame + delta * walk_fps, 4.0)
				frame = dir5.x * 4 + int(floor(_cycle_frame))
		AnimState.RUN:
			if run_texture != null:
				var dir5 := _sector_to_5dir_row(sector)
				_set_sheet(run_texture, 4, 5, dir5.y == 1)
				_cycle_frame = fmod(_cycle_frame + delta * run_fps, 4.0)
				frame = dir5.x * 4 + int(floor(_cycle_frame))
		AnimState.IDLE:
			if idle_texture != null:
				_set_sheet(idle_texture, 4, 2, false)
				frame = sector

	_apply_posture_transform(delta)
	_face_camera_y()


func _face_camera_y() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var to_cam := cam.global_position - global_position
	to_cam.y = 0.0
	if to_cam.length_squared() < 0.0001:
		return
	var world_yaw := atan2(to_cam.x, to_cam.z)
	var parent_3d := get_parent() as Node3D
	var parent_yaw := parent_3d.global_rotation.y if parent_3d else 0.0
	rotation.y = world_yaw - parent_yaw


func _apply_posture_transform(delta: float) -> void:
	var blend := minf(16.0 * delta, 1.0)
	var target_scale := Vector3.ONE
	var target_pos := Vector3.ZERO
	var target_rot_z := 0.0

	if _posture_pose == "NORMAL":
		if current_state == AnimState.IDLE:
			var breath := sin(_anim_time * 2.2) * 0.015
			target_scale = Vector3(1.0 - breath * 0.4, 1.0 + breath, 1.0)
	else:
		match _posture_pose:
			"WINDUP":
				target_scale = Vector3(1.08, 0.90, 1.0)
				target_pos = Vector3(0.0, -0.06, 0.0)
			"BEND_GRAB":
				target_scale = Vector3(1.16, 0.72, 1.0)
				target_pos = _lunge_world_offset * 0.25 + Vector3(0.0, -0.34, 0.0)
				target_rot_z = -0.10
			"HIGH_WINDUP":
				target_scale = Vector3(0.96, 1.07, 1.0)
				target_pos = Vector3(0.0, 0.08, 0.0)
				target_rot_z = 0.04
			"HIGH_GRAB":
				target_scale = Vector3(0.92, 1.18, 1.0)
				target_pos = _lunge_world_offset * 0.22 + Vector3(0.0, 0.28, 0.0)
				target_rot_z = -0.06
			"HIDE_TELEGRAPH":
				target_scale = Vector3(1.10, 0.80, 1.0)
				target_pos = Vector3(0.0, -0.22, 0.0)
			"HIDE_PEEK":
				target_scale = Vector3(1.18, 0.62, 1.0)
				target_pos = Vector3(sin(_anim_time * 3.0) * 0.04, -0.45, 0.0)
			"HIDE_GRAB":
				target_scale = Vector3(1.22, 0.58, 1.0)
				target_pos = _lunge_world_offset * 0.28 + Vector3(0.0, -0.50, 0.0)
				target_rot_z = -0.12
			"HOLD_SHAKE":
				var j := sin(_anim_time * 32.0) * (0.012 + _hold_shake_impulse * 0.035)
				target_scale = Vector3(1.05, 0.96, 1.0) if _is_crushing else Vector3(1.0 + j * 0.4, 1.0 - j * 0.4, 1.0)
				target_pos = Vector3(j, -0.04 if _is_crushing else absf(j) * 0.5, 0.0)
			"STUNNED":
				var sway := sin(_anim_time * 14.0) * 0.05
				target_scale = Vector3(0.96, 1.04, 1.0)
				target_pos = Vector3(sway, 0.0, 0.0)
				target_rot_z = sway * 1.4

	scale = scale.lerp(target_scale, blend)
	position = position.lerp(target_pos, blend)
	rotation.z = lerpf(rotation.z, target_rot_z, blend)


func _compute_8dir_sector() -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0

	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.0001:
		return 0
	cam_fwd = cam_fwd.normalized()

	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var char_fwd := Vector3(sin(facing_angle_rad), 0.0, cos(facing_angle_rad))
	var angle := atan2(char_fwd.dot(cam_right), char_fwd.dot(-cam_fwd))
	return posmod(int(round(angle / (PI / 4.0))), 8)


func _sector_to_5dir_row(sector: int) -> Vector2i:
	match sector:
		0: return Vector2i(0, 0)
		1: return Vector2i(1, 0)
		2: return Vector2i(2, 0)
		3: return Vector2i(3, 0)
		4: return Vector2i(4, 0)
		5: return Vector2i(3, 1)
		6: return Vector2i(2, 1)
		7: return Vector2i(1, 1)
	return Vector2i(0, 0)


func _set_sheet(tex: Texture2D, hf: int, vf: int, flip: bool) -> void:
	if texture != tex:
		texture = tex
	if hframes != hf:
		hframes = hf
	if vframes != vf:
		vframes = vf
	flip_h = flip
