extends Sprite3D
class_name ChefBillboard
## 8-direction Y-billboard for the giant 3.28m Chef villain with real 2D bend/armless/prone sprites + detached reaching hand.

enum AnimState {
	IDLE,
	WALK,
	RUN,
	HOLD_UP,
}

const DEFAULT_SLIP_SHEET := preload("res://assets/sprites/chef_slip_5dir.png")
const DEFAULT_BEND_REACH_SHEET := preload("res://assets/sprites/chef_bend_reach_5dir.png")

@export var facing_angle_rad: float = 0.0

@export_group("Sprite Sheets")
@export var idle_texture: Texture2D
@export var walk_texture: Texture2D
@export var run_texture: Texture2D
@export var hold_up_texture: Texture2D
@export var bend_texture: Texture2D
@export var bend_reach_texture: Texture2D
@export var armless_texture: Texture2D
@export var prone_texture: Texture2D
@export var reach_hand_texture: Texture2D
@export var slip_sheet_texture: Texture2D
@export var slip_fallback_texture: Texture2D

@export_group("Animation FPS")
@export var walk_fps: float = 11.0
@export var run_fps: float = 15.0
@export var bend_reach_fps: float = 10.0

@export_group("Rendering & Environment Tint")
@export var frame_uv_inset_px: float = 2.0
@export var normal_tint: Color = Color(0.76, 0.70, 0.63, 1.0)
@export var blackout_tint: Color = Color(0.38, 0.36, 0.35, 1.0)
@export var min_tint_brightness: float = 0.34

@export var reaching_hand_path: NodePath = NodePath("../ReachingHandSprite")

var current_state: AnimState = AnimState.IDLE
var _cycle_frame: float = 0.0
var _anim_time: float = 0.0
var _posture_pose: String = "NORMAL"
var _lunge_world_offset: Vector3 = Vector3.ZERO
var _hold_shake_impulse: float = 0.0
var _is_crushing: bool = false
var _reach_progress: float = 0.0
var _slip_anim_time: float = 0.0
var _env_tint: Color = Color(0.76, 0.70, 0.63, 1.0)

@onready var _reaching_hand: Sprite3D = get_node_or_null(reaching_hand_path) as Sprite3D

const INWARD_OUTLINE_SHADER := preload("res://shaders/sprite_ink_outline.gdshader")
var _inward_outline_mat: ShaderMaterial = null
var _base_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	_base_offset = offset
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaded = false
	alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	alpha_scissor_threshold = 0.45
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	region_enabled = true
	_env_tint = _clamp_min_brightness(normal_tint)
	modulate = _env_tint
	_inward_outline_mat = ShaderMaterial.new()
	_inward_outline_mat.shader = INWARD_OUTLINE_SHADER
	_inward_outline_mat.set_shader_parameter("inward_px", 1.85)
	_inward_outline_mat.set_shader_parameter("modulate_color", modulate)
	material_override = _inward_outline_mat
	if _reaching_hand:
		_reaching_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_reaching_hand.shaded = false
		_reaching_hand.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		_reaching_hand.alpha_scissor_threshold = 0.45
		_reaching_hand.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		_reaching_hand.modulate = _env_tint
	if slip_sheet_texture == null:
		slip_sheet_texture = DEFAULT_SLIP_SHEET
	if bend_reach_texture == null:
		bend_reach_texture = DEFAULT_BEND_REACH_SHEET
	if idle_texture != null:
		_set_sheet_frame(idle_texture, 4, 2, 0, false)


func _clamp_min_brightness(c: Color) -> Color:
	return Color(
		maxf(c.r, min_tint_brightness),
		maxf(c.g, min_tint_brightness),
		maxf(c.b, min_tint_brightness),
		1.0
	)


func set_blackout_tint(blackout_factor: float) -> void:
	_env_tint = _clamp_min_brightness(normal_tint.lerp(blackout_tint, clampf(blackout_factor, 0.0, 1.0)))
	modulate = _env_tint
	if _inward_outline_mat != null:
		_inward_outline_mat.set_shader_parameter("modulate_color", modulate)
	if _reaching_hand:
		_reaching_hand.modulate = _env_tint


func set_anim_state(new_state: AnimState) -> void:
	if current_state != new_state:
		current_state = new_state
		_cycle_frame = 0.0


func set_posture_pose(pose: String, lunge_world_dir: Vector3 = Vector3.ZERO) -> void:
	if _posture_pose != pose:
		_posture_pose = pose
		_reach_progress = 0.0
		if pose == "SLIP_FALL":
			_slip_anim_time = 0.0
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

	# Priority: specialized 2D Paper-3D posture sheets
	if _posture_pose == "SLIP_FALL" and (slip_sheet_texture != null or slip_fallback_texture != null):
		_slip_anim_time += delta
		if slip_sheet_texture != null:
			var frame_idx := mini(int(floor(_slip_anim_time * 11.0)), 4)
			var is_5dir := slip_sheet_texture.get_height() >= slip_sheet_texture.get_width() * 0.6
			if is_5dir:
				var dir5 := _sector_to_5dir_row(sector)
				_set_sheet_frame(slip_sheet_texture, 5, 5, dir5.x * 5 + frame_idx, dir5.y == 1)
			else:
				_set_sheet_frame(slip_sheet_texture, 5, 1, frame_idx, sector in [5, 6, 7])
		else:
			_set_sheet_frame(slip_fallback_texture, 1, 1, 0, sector in [5, 6, 7])
	elif _posture_pose in ["HIDE_PEEK", "HIDE_GRAB", "BEND_GRAB"] and bend_reach_texture != null:
		# Unified full-body 8-frame kneeling Keep-Bend-and-Reach loop (no detached floating hand!)
		var dir5 := _sector_to_5dir_row(sector)
		var cols := _detect_5dir_cols(bend_reach_texture)
		_cycle_frame = fmod(_cycle_frame + delta * bend_reach_fps, float(cols))
		_set_sheet_frame(bend_reach_texture, cols, 5, dir5.x * cols + int(floor(_cycle_frame)), dir5.y == 1)
	elif _posture_pose in ["HIDE_PEEK", "HIDE_GRAB"] and prone_texture != null:
		var dir4 := _sector_to_4dir_col(sector)
		_set_sheet_frame(prone_texture, 4, 1, dir4.x, dir4.y == 1)
	elif _posture_pose in ["HIDE_TELEGRAPH", "WINDUP"] and bend_texture != null:
		_set_sheet_frame(bend_texture, 4, 2, sector, false)
	elif (_posture_pose == "HOLD_SHAKE" or current_state == AnimState.HOLD_UP) and hold_up_texture != null:
		# 1 arm lowered/back + raised arm erased so caught-mouse fist sits cleanly on his raised side!
		_set_sheet_frame(hold_up_texture, 4, 2, 0, false)
	elif _posture_pose == "BEND_GRAB" and armless_texture != null:
		_set_sheet_frame(armless_texture, 4, 2, sector, false)
	else:
		match current_state:
			AnimState.HOLD_UP:
				if hold_up_texture != null:
					_set_sheet_frame(hold_up_texture, 4, 2, 0, false)
			AnimState.WALK:
				if walk_texture != null:
					var dir5 := _sector_to_5dir_row(sector)
					var cols := _detect_5dir_cols(walk_texture)
					_cycle_frame = fmod(_cycle_frame + delta * walk_fps, float(cols))
					_set_sheet_frame(walk_texture, cols, 5, dir5.x * cols + int(floor(_cycle_frame)), dir5.y == 1)
			AnimState.RUN:
				if run_texture != null:
					var dir5 := _sector_to_5dir_row(sector)
					var cols := _detect_5dir_cols(run_texture)
					_cycle_frame = fmod(_cycle_frame + delta * run_fps, float(cols))
					_set_sheet_frame(run_texture, cols, 5, dir5.x * cols + int(floor(_cycle_frame)), dir5.y == 1)
			AnimState.IDLE:
				if idle_texture != null:
					_set_sheet_frame(idle_texture, 4, 2, sector, false)

	_apply_posture_transform(delta)
	_update_detached_reaching_hand(delta, sector)


func _detect_5dir_cols(tex: Texture2D) -> int:
	if tex == null:
		return 4
	var sz := tex.get_size()
	if sz.y <= 1.0:
		return 4
	var est := int(roundf(sz.x / (sz.y / 5.0)))
	return clampi(est, 4, 8)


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
				# Real bent sprite: subtle anticipation squash without ugly distortion
				target_scale = Vector3(1.04, 0.94, 1.0)
				target_pos = Vector3(0.0, -0.04, 0.0)
			"BEND_GRAB":
				target_scale = Vector3(1.05, 0.96, 1.0)
				target_pos = _lunge_world_offset * 0.18
			"HIDE_TELEGRAPH":
				target_scale = Vector3(1.03, 0.94, 1.0)
				target_pos = Vector3(sin(_anim_time * 18.0) * 0.02, -0.05, 0.0)
			"HIDE_PEEK":
				# Unified bend_reach_texture is already kneeling-scaled; keep 1.0 scale
				target_scale = Vector3.ONE if bend_reach_texture != null else Vector3(0.82, 0.82, 1.0)
				target_pos = Vector3(sin(_anim_time * 3.0) * 0.03, 0.0, 0.0)
			"HIDE_GRAB":
				target_scale = Vector3(1.03, 0.98, 1.0) if bend_reach_texture != null else Vector3(0.84, 0.80, 1.0)
				target_pos = _lunge_world_offset * 0.14
			"HOLD_SHAKE":
				var j := sin(_anim_time * 32.0) * (0.012 + _hold_shake_impulse * 0.035)
				target_scale = Vector3(1.05, 0.96, 1.0) if _is_crushing else Vector3(1.0 + j * 0.35, 1.0 - j * 0.35, 1.0)
				target_pos = Vector3(j, -0.04 if _is_crushing else absf(j) * 0.4, 0.0)
			"STUNNED":
				var sway := sin(_anim_time * 14.0) * 0.05
				target_scale = Vector3(0.96, 1.04, 1.0)
				target_pos = Vector3(sway, 0.0, 0.0)
				target_rot_z = sway * 1.4
			"SLIP_FALL":
				target_scale = Vector3(1.06, 0.96, 1.0)
				target_pos = Vector3(0.0, -0.34, 0.0)
				target_rot_z = sin(_anim_time * 10.0) * 0.04

	scale = scale.lerp(target_scale, blend)
	position = position.lerp(target_pos, blend)
	rotation.z = lerpf(rotation.z, target_rot_z, blend)
	var target_off_y := _base_offset.y - 68.0 if _posture_pose == "SLIP_FALL" else _base_offset.y
	offset.y = lerpf(offset.y, target_off_y, blend)


func _update_detached_reaching_hand(delta: float, sector: int) -> void:
	if _reaching_hand == null:
		return

	# Hide detached floating hand when unified full-body bend_reach_texture is active
	if bend_reach_texture != null:
		_reaching_hand.visible = false
		return

	var show_hand := _posture_pose in ["HIDE_GRAB", "BEND_GRAB"] and reach_hand_texture != null
	_reaching_hand.visible = show_hand
	if not show_hand:
		return

	_reach_progress = minf(_reach_progress + delta * 5.2, 1.0)
	if _reaching_hand.texture != reach_hand_texture:
		_reaching_hand.texture = reach_hand_texture
		_reaching_hand.hframes = 4
		_reaching_hand.vframes = 1

	var reach_dir := _lunge_world_offset
	if reach_dir.length_squared() < 0.001:
		reach_dir = Vector3(sin(facing_angle_rad), 0.0, cos(facing_angle_rad))
	else:
		reach_dir = reach_dir.normalized()

	var is_low := (_posture_pose == "HIDE_GRAB")
	var reach_dist := lerpf(0.32, 1.60 if is_low else 1.25, _reach_progress)
	var hand_y := 0.22 if is_low else 1.05

	var chef_node := get_parent() as Node3D
	if chef_node != null:
		var world_target := chef_node.global_position + reach_dir * reach_dist + Vector3(0.0, hand_y, 0.0)
		_reaching_hand.global_position = world_target

	# Pick Front Claw (0) when facing camera, else Side Open (1) -> Side Snatch (2)
	if sector == 0 or sector == 4:
		_reaching_hand.frame = 0
		_reaching_hand.flip_h = false
	else:
		_reaching_hand.frame = 2 if _reach_progress > 0.65 else 1
		_reaching_hand.flip_h = sector in [5, 6, 7]


func _compute_8dir_sector() -> int:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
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


func _sector_to_4dir_col(sector: int) -> Vector2i:
	# Maps 8 sectors onto 4 prone views (0=Front, 1=Front-Right, 2=Right, 3=Back-Right) with flip_h for left
	match sector:
		0: return Vector2i(0, 0)
		1: return Vector2i(1, 0)
		2: return Vector2i(2, 0)
		3: return Vector2i(3, 0)
		4: return Vector2i(3, 0)
		5: return Vector2i(3, 1)
		6: return Vector2i(2, 1)
		7: return Vector2i(1, 1)
	return Vector2i(0, 0)


func _set_sheet_frame(tex: Texture2D, hf: int, vf: int, frame_idx: int, flip: bool) -> void:
	if texture != tex:
		texture = tex
	if _inward_outline_mat != null:
		_inward_outline_mat.set_shader_parameter("sprite_tex", tex)
		_inward_outline_mat.set_shader_parameter("modulate_color", modulate)
	if hframes != 1:
		hframes = 1
	if vframes != 1:
		vframes = 1
	if not region_enabled:
		region_enabled = true
	flip_h = flip
	var tex_size := tex.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var safe_hf := maxi(hf, 1)
	var safe_vf := maxi(vf, 1)
	var total := safe_hf * safe_vf
	var idx := clampi(frame_idx, 0, total - 1)
	var col := idx % safe_hf
	var row := idx / safe_hf
	var cell_w := tex_size.x / float(safe_hf)
	var cell_h := tex_size.y / float(safe_vf)
	var inset := clampf(frame_uv_inset_px, 0.0, minf(cell_w, cell_h) * 0.2)
	region_rect = Rect2(
		float(col) * cell_w + inset,
		float(row) * cell_h + inset,
		maxf(cell_w - inset * 2.0, 1.0),
		maxf(cell_h - inset * 2.0, 1.0)
	)
