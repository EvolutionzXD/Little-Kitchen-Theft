extends Sprite3D
class_name Billboard8Dir
## 8-direction Y-billboard sprite with real frame-by-frame Paper 3D animations (Idle, Crouch, Walk, Run, Jump, Fall, Land).

@export var target_body: Node3D
@export var facing_angle_rad: float = 0.0

@export_group("Sprite Sheets")
@export var idle_texture: Texture2D
@export var walk_texture: Texture2D
@export var jump_texture: Texture2D
@export var caught_texture: Texture2D

@export_group("Animation FPS (Paper 3D)")
@export var walk_fps: float = 10.0
@export var run_fps: float = 15.0
@export var crouch_walk_fps: float = 6.5
@export var land_hold_seconds: float = 0.18
@export var crouch_height_scale: float = 0.72
@export var airborne_grace_seconds: float = 0.11
@export var walk_enter_speed: float = 0.28
@export var walk_exit_speed: float = 0.12
@export var sector_hysteresis_deg: float = 8.0

@export_group("Rendering & Environment Tint")
@export var frame_uv_inset_px: float = 2.0
@export var normal_tint: Color = Color(0.95, 0.90, 0.84, 1.0)
@export var hide_tint: Color = Color(0.68, 0.62, 0.56, 1.0)
@export var blackout_tint: Color = Color(0.55, 0.52, 0.50, 1.0)
@export var min_tint_brightness: float = 0.50

@export var panic_marks_path: NodePath = NodePath("../PanicMarks")

var _anim_time: float = 0.0
var _walk_frame: float = 0.0
var _land_timer: float = 0.0
var _panic_surge_timer: float = 0.0
var _airborne_time: float = 0.0
var _is_walking_anim: bool = false
var _current_sector: int = 0

var _horizontal_speed: float = 0.0
var _vertical_speed: float = 0.0
var _is_on_floor: bool = true
var _is_sprinting: bool = false
var _is_crouching: bool = false
var _is_caught: bool = false

var _squash_scale: Vector3 = Vector3.ONE
var _base_y: float = 0.0
var _base_offset: Vector2 = Vector2(0, 120)
var _env_tint: Color = Color(0.95, 0.90, 0.84, 1.0)
var _inward_outline_mat: ShaderMaterial = null

const INWARD_OUTLINE_SHADER := preload("res://shaders/sprite_ink_outline.gdshader")

@onready var _panic_marks: Label3D = get_node_or_null(panic_marks_path) as Label3D


func _ready() -> void:
	_base_y = position.y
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
	if _panic_marks:
		_panic_marks.visible = false
	if idle_texture != null:
		_set_sheet_frame(idle_texture, 4, 2, 0, false)


func _clamp_min_brightness(c: Color) -> Color:
	return Color(
		maxf(c.r, min_tint_brightness),
		maxf(c.g, min_tint_brightness),
		maxf(c.b, min_tint_brightness),
		1.0
	)


func set_environment_tint(hide_factor: float, blackout_factor: float) -> void:
	var blended := normal_tint.lerp(hide_tint, clampf(hide_factor, 0.0, 1.0))
	blended = blended.lerp(blackout_tint, clampf(blackout_factor, 0.0, 1.0))
	_env_tint = _clamp_min_brightness(blended)
	if not _is_caught:
		modulate = _env_tint


func set_caught(caught: bool) -> void:
	_is_caught = caught
	if caught:
		offset = Vector2.ZERO
		if _panic_marks:
			_panic_marks.visible = true
	else:
		offset = _base_offset
		position = Vector3(0.0, _base_y, 0.0)
		scale = Vector3.ONE
		modulate = _env_tint
		_panic_surge_timer = 0.0
		if _panic_marks:
			_panic_marks.visible = false


func trigger_panic_surge() -> void:
	_panic_surge_timer = 0.35


func set_motion_state(horiz_speed: float, vert_speed: float, on_floor: bool, sprinting: bool, crouching: bool) -> void:
	_horizontal_speed = horiz_speed
	_vertical_speed = vert_speed
	_is_on_floor = on_floor
	_is_sprinting = sprinting
	_is_crouching = crouching


func trigger_jump() -> void:
	_land_timer = 0.0
	_squash_scale = Vector3(0.86, 1.18, 1.0)


func trigger_land(impact_speed: float) -> void:
	_land_timer = land_hold_seconds
	var strength := clampf(impact_speed / 8.5, 0.2, 1.0)
	var sx := lerpf(1.08, 1.24, strength)
	var sy := lerpf(0.90, 0.74, strength)
	_squash_scale = Vector3(sx, sy, 1.0)


func _process(delta: float) -> void:
	_anim_time += delta
	if _land_timer > 0.0:
		_land_timer = maxf(_land_timer - delta, 0.0)
	_airborne_time = 0.0 if _is_on_floor else (_airborne_time + delta)
	if _is_walking_anim:
		if _horizontal_speed < walk_exit_speed:
			_is_walking_anim = false
	elif _horizontal_speed > walk_enter_speed:
		_is_walking_anim = true

	if _is_caught and caught_texture != null:
		var sector_caught := _compute_8dir_sector()
		_set_sheet_frame(caught_texture, 4, 2, sector_caught, false)

		if _panic_surge_timer > 0.0:
			_panic_surge_timer = maxf(_panic_surge_timer - delta, 0.0)

		# Frantic panic squash-pulse, tremble, and color flash
		var panic_pulse := sin(_anim_time * 24.0) * 0.08
		var base_s := 1.18 + (_panic_surge_timer * 0.35)
		scale = Vector3(base_s + panic_pulse, base_s - panic_pulse, 1.0)
		var jitter_mult := 1.0 + _panic_surge_timer * 2.0
		position = Vector3(
			sin(_anim_time * 46.0) * 0.035 * jitter_mult,
			_base_y + cos(_anim_time * 54.0) * 0.025 * jitter_mult,
			0.0
		)
		if _panic_surge_timer > 0.0:
			modulate = Color(1.0, 0.45, 0.45, 1.0) if sin(_anim_time * 40.0) > 0.0 else Color.WHITE
		else:
			modulate = Color(1.0, 0.85, 0.85, 1.0) if sin(_anim_time * 18.0) > 0.4 else Color.WHITE

		if _panic_marks:
			_panic_marks.visible = true
			var words := ["!!?", "AAAH!!", "!?!?", "CỨU!!"]
			_panic_marks.text = words[int(floor(_anim_time * 6.0)) % words.size()]
			_panic_marks.modulate = Color(1.0, 0.2, 0.15, 1.0) if sin(_anim_time * 22.0) > 0.0 else Color(1.0, 0.92, 0.25, 1.0)
			_panic_marks.position = Vector3(sin(_anim_time * 32.0) * 0.05, 0.56 + absf(sin(_anim_time * 16.0)) * 0.07, 0.0)
		return

	var sector := _compute_8dir_sector()
	_apply_sprite_frame(sector, delta)
	_apply_paper_squash(delta)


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
	# 0=Front, 1=Front-Right, 2=Right, 3=Back-Right, 4=Back, 5=Back-Left, 6=Left, 7=Front-Left
	var angle := atan2(char_fwd.dot(cam_right), char_fwd.dot(-cam_fwd))
	var raw_sector := posmod(int(round(angle / (PI / 4.0))), 8)
	if raw_sector != _current_sector:
		var cur_center := float(_current_sector) * (PI / 4.0)
		var diff := absf(wrapf(angle - cur_center, -PI, PI))
		if diff > deg_to_rad(22.5 + sector_hysteresis_deg):
			_current_sector = raw_sector
	return _current_sector


func _sector_to_5dir_row(sector: int) -> Vector2i:
	# Returns Vector2i(row_0_to_4, flip_h_0_or_1)
	match sector:
		0:
			return Vector2i(0, 0)
		1:
			return Vector2i(1, 0)
		2:
			return Vector2i(2, 0)
		3:
			return Vector2i(3, 0)
		4:
			return Vector2i(4, 0)
		5:
			return Vector2i(3, 1)
		6:
			return Vector2i(2, 1)
		7:
			return Vector2i(1, 1)
	return Vector2i(0, 0)


func _apply_sprite_frame(sector: int, delta: float) -> void:
	var dir5 := _sector_to_5dir_row(sector)
	var row5 := dir5.x
	var should_flip := dir5.y == 1

	# 1. Airborne: 8-dir 8-frame High Jump (cols 1..5) or legacy 5-dir 4-frame Jump
	if not _is_on_floor and (_airborne_time >= airborne_grace_seconds or _vertical_speed > 1.2) and jump_texture != null:
		if _is_8dir_sheet(jump_texture):
			var jcol := 2
			if _vertical_speed > 2.2:
				jcol = 1
			elif _vertical_speed > 0.4:
				jcol = 2
			elif _vertical_speed > -0.6:
				jcol = 3
			elif _vertical_speed > -2.2:
				jcol = 4
			else:
				jcol = 5
			_set_sheet_frame(jump_texture, 8, 8, sector * 8 + jcol, false)
		else:
			var col := 1 if _vertical_speed > 0.2 else 2
			_set_sheet_frame(jump_texture, 4, 5, row5 * 4 + col, should_flip)
		return

	# 2. Just landed: Landing Splat (col 6-7 on 8x8, col 3 on legacy 4x5)
	if _land_timer > 0.0 and jump_texture != null:
		if _is_8dir_sheet(jump_texture):
			var lcol := 6 if _land_timer > land_hold_seconds * 0.5 else 7
			_set_sheet_frame(jump_texture, 8, 8, sector * 8 + lcol, false)
		else:
			_set_sheet_frame(jump_texture, 4, 5, row5 * 4 + 3, should_flip)
		return

	# 3. Moving on floor: true 8-dir 8-frame (no satchel flip!) or legacy 5-dir Walk/Run cycle
	if _is_walking_anim and walk_texture != null:
		var fps := crouch_walk_fps if _is_crouching else (run_fps if _is_sprinting else walk_fps)
		if _is_8dir_sheet(walk_texture):
			_walk_frame = fmod(_walk_frame + delta * fps, 8.0)
			_set_sheet_frame(walk_texture, 8, 8, sector * 8 + int(floor(_walk_frame)), false)
		else:
			var cols := _detect_5dir_cols(walk_texture)
			_walk_frame = fmod(_walk_frame + delta * fps, float(cols))
			_set_sheet_frame(walk_texture, cols, 5, row5 * cols + int(floor(_walk_frame)), should_flip)
		return

	# 4. Crouching Idle: Crouch pose (col 0 of jump sheet)
	if _is_crouching and jump_texture != null:
		if _is_8dir_sheet(jump_texture):
			_set_sheet_frame(jump_texture, 8, 8, sector * 8 + 0, false)
		else:
			_set_sheet_frame(jump_texture, 4, 5, row5 * 4 + 0, should_flip)
		return

	# 5. Standing Idle: 8-direction idle sheet (4x2)
	if idle_texture != null:
		_set_sheet_frame(idle_texture, 4, 2, sector, false)


func _is_8dir_sheet(tex: Texture2D) -> bool:
	if tex == null:
		return false
	var sz := tex.get_size()
	return sz.x >= 512.0 and absf(sz.x - sz.y) <= 4.0


func _detect_5dir_cols(tex: Texture2D) -> int:
	if tex == null:
		return 4
	var sz := tex.get_size()
	if sz.y <= 1.0:
		return 4
	var est := int(roundf(sz.x / (sz.y / 5.0)))
	return clampi(est, 4, 8)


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


func _apply_paper_squash(delta: float) -> void:
	_squash_scale = _squash_scale.lerp(Vector3.ONE, minf(12.0 * delta, 1.0))
	var target_scale := Vector3.ONE

	if _is_on_floor and not _is_walking_anim and _land_timer <= 0.0:
		var breath := sin(_anim_time * 3.0) * 0.02
		target_scale = Vector3(1.0 - breath * 0.5, 1.0 + breath, 1.0)

	if _is_crouching and _is_on_floor:
		target_scale.y *= crouch_height_scale
		target_scale.x *= 1.08

	scale = target_scale * _squash_scale
	position.y = _base_y
