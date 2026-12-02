extends Sprite3D
class_name ChefBillboard
## 8-direction Y-billboard for the giant Chef villain (Idle, Walk, Run, Hold Up).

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


func set_anim_state(new_state: AnimState) -> void:
	if current_state != new_state:
		current_state = new_state
		_cycle_frame = 0.0


func _process(delta: float) -> void:
	_anim_time += delta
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

	# Subtle heavy breathing when idle
	if current_state == AnimState.IDLE:
		var breath := sin(_anim_time * 2.2) * 0.015
		scale = Vector3(1.0 - breath * 0.4, 1.0 + breath, 1.0)
	else:
		scale = Vector3.ONE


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
