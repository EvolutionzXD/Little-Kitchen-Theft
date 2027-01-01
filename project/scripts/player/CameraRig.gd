extends Node3D
class_name CameraRig
## Third-person camera orbit (mouse-look default) with 3 optional behind-mouse follow modes, camera shake, and occlusion fading.

enum CameraMode {
	MOUSE_ORBIT,
	SMOOTH_TURN,
	FIXED_45_DELAY,
	AUTO_FIX,
	MOUSE_LOCK,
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

@export_group("Smoothing & Trauma Shake")
@export var follow_rate: float = 16.0
@export var trauma_decay: float = 1.6
@export var max_shake_offset: float = 0.14
@export var max_shake_roll: float = 0.055
@export var shake_strength: float = 1.0

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var current_mode: CameraMode = CameraMode.MOUSE_LOCK

var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-18.0)
var _target_height: float = 0.18
var _faded_geometries: Array[GeometryInstance3D] = []
var _is_panic_mode: bool = false
var _panic_time: float = 0.0
var _chase_fear: float = 0.0
var _base_fov: float = 82.0
var _is_right_dragging: bool = false
var _drag_start_mouse_pos: Vector2 = Vector2.ZERO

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

# Camera trauma² shake state (game-feel)
var _trauma: float = 0.0
var _shake_time: float = 0.0

# Smooth Auto-Focus toward a world target (e.g., hide spots!) with optional 2s lock
var _focus_active: bool = false
var _focus_locked: bool = false
var _focus_target_yaw: float = 0.0
var _focus_target_pitch: float = deg_to_rad(-16.0)
var _focus_timer: float = 0.0

# Mouse Lock free-cursor toggle (Alt)
var _alt_cursor_free: bool = false


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if spring_arm:
		spring_arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		spring_arm.collision_mask = 1
	if camera:
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target_height = standing_height
	_yaw = _facing_to_camera_yaw(_mouse_facing_rad)
	_pitch = deg_to_rad(fixed_pitch_deg)
	_locked_45_yaw = _snap_to_45(_yaw)
	_pending_45_yaw = _locked_45_yaw

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset"):
		gm.run_reset.connect(_on_run_reset)

	call_deferred("_emit_mode_name")


func _on_run_reset() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + maxf(amount, 0.0), 0.0, 1.0)


func trigger_gasp_punch() -> void:
	## Hello Neighbor "GASP!" camera zoom punch + sharp jolt when Chef spots Mouse red-handed!
	add_trauma(0.55)
	if camera:
		camera.fov = maxf(_base_fov - 16.0, 56.0)


func trigger_shake(intensity: float = 0.08, _duration: float = 0.2) -> void:
	# Backward-compatible wrapper mapping legacy linear shake into Trauma²
	add_trauma(clampf(intensity * 5.0, 0.15, 0.95))


func apply_mouse_look_delta(relative: Vector2) -> void:
	if _focus_active:
		if _focus_locked:
			return
		if relative.length_squared() > 9.0:
			_focus_active = false
	_yaw = wrapf(_yaw - relative.x * mouse_sensitivity, -PI, PI)
	_pitch = clampf(
		_pitch - relative.y * mouse_sensitivity,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func focus_toward_world_pos(world_target: Vector3, duration: float = 1.35, target_pitch_deg: float = -16.0, lock_camera: bool = false) -> void:
	var origin := global_position
	var parent_node := get_parent() as Node3D
	if parent_node != null:
		origin = parent_node.global_position + Vector3(0.0, _target_height, 0.0)
	var dir := world_target - origin
	if Vector2(dir.x, dir.z).length_squared() < 0.01:
		return
	# Camera looks along local -Z, so world direction (dx, dz) maps to yaw = atan2(-dx, -dz)
	_focus_target_yaw = wrapf(atan2(-dir.x, -dir.z), -PI, PI)
	_focus_target_pitch = deg_to_rad(clampf(target_pitch_deg, min_pitch_deg, max_pitch_deg))
	_focus_timer = maxf(duration, 0.25)
	_focus_locked = lock_camera
	_focus_active = true


func reset_input_locks() -> void:
	_alt_cursor_free = false
	_is_right_dragging = false


func _notification(what: int) -> void:
	if what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT or what == Window.NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_input_locks()
		if DisplayServer.get_name() != "headless" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN or what == Window.NOTIFICATION_WM_WINDOW_FOCUS_IN:
		reset_input_locks()
		call_deferred("sync_mouse_capture_state")


func _can_capture_mouse() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not DisplayServer.window_is_focused():
		return false
	# Prevent Alt-Tab from leaving _alt_cursor_free stuck true when KEY_ALT is released outside the window!
	if _alt_cursor_free and not Input.is_physical_key_pressed(KEY_ALT):
		_alt_cursor_free = false
	if get_tree() == null or get_tree().paused or _alt_cursor_free:
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm and int(gm.get("current_state")) != gm.GameState.PLAYING:
		return false
	if get_tree().current_scene != null:
		for ui_name in ["MainMenu", "PauseMenu", "NoteViewerUI", "DeathMenu", "EndingScreen"]:
			var ui := get_tree().current_scene.find_child(ui_name, true, false)
			if ui != null:
				if (ui is CanvasItem and (ui as CanvasItem).visible) or (ui is CanvasLayer and (ui as CanvasLayer).visible):
					return false
	for intro in get_tree().get_nodes_in_group("act0_intro"):
		if is_instance_valid(intro):
			return false
	return true


func sync_mouse_capture_state() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _alt_cursor_free and not Input.is_physical_key_pressed(KEY_ALT):
		_alt_cursor_free = false
	if current_mode == CameraMode.MOUSE_LOCK and _can_capture_mouse():
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not _is_right_dragging:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and int(gm.get("current_state")) == gm.GameState.DEAD:
		return

	# Mouse Lock mode: rotate directly on mouse move (NO holding left/right button!), Alt frees cursor
	if current_mode == CameraMode.MOUSE_LOCK:
		if event is InputEventKey and event.physical_keycode == KEY_ALT and not event.echo:
			_alt_cursor_free = event.pressed
			sync_mouse_capture_state()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not _alt_cursor_free and _can_capture_mouse() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			apply_mouse_look_delta(event.relative)
			return

	# Allow Right-Click Drag to orbit the camera in non-locked camera modes (Roblox-style)!
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and current_mode != CameraMode.MOUSE_LOCK:
		if event.pressed:
			_is_right_dragging = true
			var vp := get_viewport()
			if vp:
				_drag_start_mouse_pos = vp.get_mouse_position()
			if DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_stop_right_drag()
		return
	if event is InputEventMouseMotion and _is_right_dragging:
		apply_mouse_look_delta(event.relative)
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				set_camera_mode(CameraMode.MOUSE_ORBIT)
			KEY_2:
				set_camera_mode(CameraMode.SMOOTH_TURN)
			KEY_3:
				set_camera_mode(CameraMode.FIXED_45_DELAY)
			KEY_4:
				set_camera_mode(CameraMode.AUTO_FIX)
			KEY_5:
				set_camera_mode(CameraMode.MOUSE_LOCK)
			KEY_V:
				set_camera_mode(((current_mode + 1) % 5) as CameraMode)


func _stop_right_drag() -> void:
	if not _is_right_dragging:
		return
	_is_right_dragging = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var vp := get_viewport()
		if vp:
			vp.warp_mouse(_drag_start_mouse_pos)


func set_camera_mode(mode: CameraMode) -> void:
	current_mode = mode
	_stop_right_drag()
	_alt_cursor_free = false
	sync_mouse_capture_state()
	if mode != CameraMode.MOUSE_ORBIT and mode != CameraMode.MOUSE_LOCK:
		_pitch = deg_to_rad(fixed_pitch_deg)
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
			return "[1] Roblox Drag (Giữ Chuột Phải xoay)"
		CameraMode.SMOOTH_TURN:
			return "[2] Smooth Camera Turn (Lái xe mượt)"
		CameraMode.FIXED_45_DELAY:
			return "[3] Fixed 45° Angle Delay (Khóa góc 45° trễ)"
		CameraMode.AUTO_FIX:
			return "[4] Auto-Fix Mode (Tự căn sau lưng)"
		CameraMode.MOUSE_LOCK:
			return "[5] Mouse Lock (Khóa chuột xoay tự do)"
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


func set_panic_mode(active: bool) -> void:
	_is_panic_mode = active
	if not active:
		_panic_time = 0.0


func set_chase_fear(intensity: float) -> void:
	_chase_fear = clampf(intensity, 0.0, 1.0)


func _process(delta: float) -> void:
	var parent_node := get_parent() as Node3D
	if parent_node == null:
		return

	if current_mode == CameraMode.MOUSE_LOCK:
		sync_mouse_capture_state()

	if _focus_active and (_focus_locked or not _is_right_dragging):
		var ft := 1.0 - exp(-5.8 * delta)
		_yaw = lerp_angle(_yaw, _focus_target_yaw, ft)
		_pitch = lerpf(_pitch, _focus_target_pitch, ft)
		_locked_45_yaw = _snap_to_45(_yaw)
		_pending_45_yaw = _locked_45_yaw
		_focus_timer -= delta
		if _focus_timer <= 0.0:
			_focus_active = false
			_focus_locked = false
	elif current_mode != CameraMode.MOUSE_ORBIT and current_mode != CameraMode.MOUSE_LOCK and not _is_right_dragging:
		_update_camera_yaw(delta)

	var parent_origin := parent_node.get_global_transform_interpolated().origin
	var target_pos := parent_origin + Vector3(0.0, _target_height, 0.0)
	var follow_t := 1.0 - exp(-follow_rate * delta)
	global_position = global_position.lerp(target_pos, follow_t)
	var use_free_pitch := (current_mode == CameraMode.MOUSE_ORBIT or current_mode == CameraMode.MOUSE_LOCK or _is_right_dragging or _focus_active)
	var active_pitch := _pitch if use_free_pitch else deg_to_rad(fixed_pitch_deg)

	# Decay trauma in real time so screen shake stays smooth even during Hit-Stop
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	_trauma = maxf(_trauma - trauma_decay * real_dt, 0.0)
	var shake := _trauma * _trauma * shake_strength
	if shake > 0.0001:
		_shake_time += real_dt * 38.0

	var panic_roll := 0.0
	if _is_panic_mode:
		_panic_time += delta
		panic_roll = sin(_panic_time * 16.0) * 0.045
	elif _chase_fear > 0.05:
		_panic_time += delta
		panic_roll = sin(_panic_time * lerpf(6.0, 12.0, _chase_fear)) * 0.018 * _chase_fear
	var trauma_roll := sin(_shake_time * 0.89) * max_shake_roll * shake if shake > 0.0001 else 0.0
	rotation = Vector3(active_pitch, _yaw, panic_roll + trauma_roll)

	if camera:
		var target_fov := 66.0 if _is_panic_mode else (_base_fov + _chase_fear * 8.0)
		var fov_t := 1.0 - exp(-8.0 * delta)
		camera.fov = lerpf(camera.fov, target_fov, fov_t)

		var h_off := 0.0
		var v_off := 0.0
		if shake > 0.0001:
			h_off += (sin(_shake_time * 1.13) * 0.6 + randf_range(-0.4, 0.4)) * max_shake_offset * shake
			v_off += (cos(_shake_time * 1.47) * 0.6 + randf_range(-0.4, 0.4)) * max_shake_offset * shake
		if _is_panic_mode:
			h_off += randf_range(-0.018, 0.018)
			v_off += randf_range(-0.018, 0.018)
		elif _chase_fear > 0.15:
			var f_mag := 0.009 * _chase_fear
			h_off += randf_range(-f_mag, f_mag)
			v_off += randf_range(-f_mag, f_mag)
		camera.h_offset = h_off
		camera.v_offset = v_off


func _physics_process(_delta: float) -> void:
	var parent_node := get_parent() as Node3D
	if parent_node == null:
		return
	var target_pos := parent_node.global_position + Vector3(0.0, _target_height, 0.0)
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
					_yaw = lerp_angle(_yaw, desired_behind_yaw, 1.0 - exp(-smooth_turn_speed * delta))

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
			_yaw = lerp_angle(_yaw, _locked_45_yaw, 1.0 - exp(-snap_45_turn_speed * delta))

		CameraMode.AUTO_FIX:
			# Stay steady during quick strafes; auto-align behind mouse after holding forward/moving steadily
			var is_strafing_only := absf(_move_input.x) > 0.2 and absf(_move_input.y) < 0.2
			if _is_moving and not is_strafing_only and _move_input.y <= 0.2:
				_auto_fix_timer += delta
				if _auto_fix_timer >= auto_fix_delay_seconds:
					_yaw = lerp_angle(_yaw, desired_behind_yaw, 1.0 - exp(-auto_fix_turn_speed * delta))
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
	_faded_geometries.clear()

	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, target_pos, 1)
	query.collide_with_areas = false

	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return

	# Never fade floors, counters, or parkour stepping boxes right underneath the player's feet!
	var parent_node := get_parent() as Node3D
	var hit_pos: Vector3 = hit.get("position", target_pos)
	if parent_node != null and hit_pos.y <= parent_node.global_position.y + 0.10:
		return

	var collider: Object = hit.get("collider")
	if collider is Node:
		var cn := collider as Node
		if cn.is_in_group("no_occlusion_fade") or (cn.get_parent() != null and cn.get_parent().is_in_group("no_occlusion_fade")):
			return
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
