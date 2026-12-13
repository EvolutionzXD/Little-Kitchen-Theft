extends CharacterBody3D
class_name MouseController
## Third-person 3D controller for the tiny mouse with stamina, wire climb, 3-pt loudness, and WASD struggle.

signal state_text_changed(state_text: String)
signal stamina_changed(current_stamina: float, max_stamina: float, is_exhausted: bool)
signal detection_changed(loudness_level: float, detection_percent: float, zone_name: String, zone_multiplier: float)
signal climb_prompt_changed(prompt_text: String)
signal struggle_key_pressed(action_name: String, is_alternating: bool)
signal struggle_grip_surged
signal death_sequence_started(duration: float)

@export_group("Movement")
@export var walk_speed: float = 2.4
@export var sprint_speed: float = 4.2
@export var crouch_speed: float = 0.72
@export var acceleration: float = 16.0
@export var jump_velocity: float = 4.6
@export var gravity: float = 12.5
@export var push_prop_force: float = 2.8

@export_group("Climbing")
@export var climb_speed: float = 1.8
@export var climb_reenter_cooldown: float = 0.35

@export_group("Stamina")
@export var sprint_stamina: float = 20.0
@export var stamina_drain_rate: float = 5.0
@export var stamina_regen_multiplier: float = 0.75
@export var stamina_resume_threshold: float = 4.0
@export var stamina_regen_delay: float = 0.0

@export_group("Stealth & Detection")
@export var loudness_idle: float = 0.0
@export var loudness_crouch: float = 0.0
@export var loudness_walk: float = 2.0
@export var loudness_sprint: float = 3.0
@export var loudness_climb: float = 1.5
@export var max_base_detection_percent: float = 75.0
@export var detection_curve_exponent: float = 1.5
@export var under_cover_detection_multiplier: float = 0.45

@export_group("Noise")
@export var sprint_noise_interval: float = 0.35
@export var sprint_noise_radius: float = 4.5
@export var walk_noise_interval: float = 0.55
@export var walk_noise_radius: float = 2.2
@export var crouch_noise_interval: float = 0.85
@export var crouch_noise_radius: float = 0.9
@export var climb_noise_interval: float = 0.65
@export var climb_noise_radius: float = 1.6
@export var weight_noise_radius_per_unit: float = 0.35

@export_group("Struggle")
@export var start_progress: float = 18.0
@export var base_struggle_duration: float = 2.6
@export var min_struggle_duration: float = 1.2
@export var base_mash_gain: float = 7.5
@export var repeat_key_multiplier: float = 0.45
@export var base_decay_per_sec: float = 18.0
@export var grab_count_decay_step: float = 0.28
@export var grab_count_duration_penalty: float = 0.35
@export var max_escapable_grabs: int = 3
@export var excess_grab_decay_bonus: float = 0.45
@export var weight_decay_per_unit: float = 2.0
@export var max_weight_decay_bonus: float = 14.0
@export var low_stamina_decay_bonus: float = 6.0
@export var grip_surge_time_ratio: float = 0.50
@export var grip_surge_penalty: float = 8.0
@export var escape_push_speed: float = 5.5
@export var escape_invuln_duration: float = 1.5
@export var escape_stamina_cost_ratio: float = 0.35
@export var death_sequence_delay: float = 0.65

@onready var standing_collision: CollisionShape3D = $StandingCollision
@onready var crouching_collision: CollisionShape3D = $CrouchingCollision
@onready var ceiling_check: RayCast3D = $CeilingCheck
@onready var floor_shadow_ray: RayCast3D = $FloorShadowRay
@onready var blob_shadow: Sprite3D = $BlobShadow
@onready var billboard_sprite: Billboard8Dir = $BillboardSprite
@onready var camera_rig: CameraRig = $CameraRig

var is_crouching: bool = false
var is_caught: bool = false
var is_climbing: bool = false
var is_in_hide_zone: bool = false
var is_struggling: bool = false
var is_dying_in_grip: bool = false
var escape_invuln_timer: float = 0.0
var struggle_progress: float = 0.0
var struggle_time_remaining: float = 0.0
var struggle_max_duration: float = 2.6
var struggle_grab_count: int = 0
var struggle_grip_surged_flag: bool = false

var current_stamina: float = 20.0
var is_exhausted: bool = false
var current_loudness: float = 0.0
var detection_percent: float = 0.0
var current_zone_name: String = "Sàn bếp"
var current_zone_multiplier: float = 1.0

var _spawn_position: Vector3 = Vector3.ZERO
var _spawn_facing_rad: float = -PI * 0.5
var _is_sprinting: bool = false
var _regen_delay_timer: float = 0.0
var _noise_timer: float = 0.0
var _last_state_text: String = ""
var _was_on_floor: bool = true
var _last_vertical_velocity: float = 0.0
var _nearby_wire: ClimbableWire = null
var _climb_cooldown_timer: float = 0.0
var _active_detection_zones: Array[Node] = []
var _active_hide_zones: Array[Node] = []
var _last_detection_sig: Array = []

var _holding_chef: Node3D = null
var _grip_base_world_pos: Vector3 = Vector3.ZERO
var _last_struggle_action: String = ""
var _struggle_jitter_impulse: float = 0.0
var _death_seq_timer: float = 0.0


func _ready() -> void:
	_spawn_position = global_position
	# Face West (-X), looking directly out the Janitor door into the Kitchen
	_spawn_facing_rad = -PI * 0.5
	current_stamina = maxf(sprint_stamina, 0.0)
	is_exhausted = current_stamina <= 0.0
	billboard_sprite.facing_angle_rad = _spawn_facing_rad
	camera_rig.snap_behind_mouse(billboard_sprite.facing_angle_rad)
	_apply_crouch_state(false)
	stamina_changed.emit(current_stamina, sprint_stamina, is_exhausted)
	_update_detection_state()


func _physics_process(delta: float) -> void:
	escape_invuln_timer = maxf(escape_invuln_timer - delta, 0.0)

	if is_struggling:
		step_struggle(delta)
		return

	if is_caught:
		velocity = Vector3.ZERO
		blob_shadow.visible = false
		return

	_climb_cooldown_timer = maxf(_climb_cooldown_timer - delta, 0.0)
	_handle_crouch()
	_handle_movement(delta)
	_update_detection_state()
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
	_grip_base_world_pos = hand_world_pos
	if is_caught and not is_struggling:
		global_position = hand_world_pos


func respawn_at_start() -> void:
	is_caught = false
	is_struggling = false
	is_dying_in_grip = false
	velocity = Vector3.ZERO
	billboard_sprite.set_caught(false)
	_apply_crouch_state(false)
	global_position = _spawn_position
	billboard_sprite.facing_angle_rad = _spawn_facing_rad
	camera_rig.snap_behind_mouse(_spawn_facing_rad)
	_was_on_floor = true
	_last_state_text = ""
	_emit_state_text()


func begin_struggle(chef_node: Node3D, hand_world_pos: Vector3, grab_count: int) -> void:
	is_struggling = true
	is_dying_in_grip = false
	is_climbing = false
	_is_sprinting = false
	_holding_chef = chef_node
	_grip_base_world_pos = hand_world_pos
	struggle_grab_count = maxi(grab_count, 1)
	struggle_progress = start_progress
	struggle_max_duration = get_effective_struggle_duration(struggle_grab_count)
	struggle_time_remaining = struggle_max_duration
	_last_struggle_action = ""
	struggle_grip_surged_flag = false
	_struggle_jitter_impulse = 0.0
	_death_seq_timer = 0.0

	begin_caught(hand_world_pos)
	if camera_rig and camera_rig.has_method("trigger_shake"):
		camera_rig.trigger_shake(0.10, 0.25)

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("notify_struggle_progress"):
		gm.notify_struggle_progress(struggle_progress, 1.0)


func get_effective_struggle_duration(grab_count: int) -> float:
	var extra_grabs := maxi(grab_count - 1, 0)
	return maxf(base_struggle_duration - float(extra_grabs) * grab_count_duration_penalty, min_struggle_duration)


func get_effective_struggle_decay(grab_count: int) -> float:
	var extra_grabs := maxi(grab_count - 1, 0)
	var grab_mult := 1.0 + float(extra_grabs) * grab_count_decay_step
	if grab_count >= max_escapable_grabs:
		grab_mult += excess_grab_decay_bonus

	var weight_bonus := 0.0
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		var weight_val := float(gm.get("carried_weight"))
		weight_bonus = minf(weight_val * weight_decay_per_unit, max_weight_decay_bonus)

	var stamina_ratio := clampf(current_stamina / maxf(sprint_stamina, 0.001), 0.0, 1.0)
	var stamina_bonus := (1.0 - stamina_ratio) * low_stamina_decay_bonus
	return base_decay_per_sec * grab_mult + weight_bonus + stamina_bonus


func submit_struggle_key(action_name: String) -> float:
	if not is_struggling or is_dying_in_grip:
		return 0.0

	var is_alternating := _last_struggle_action.is_empty() or action_name != _last_struggle_action
	var gain := base_mash_gain * (1.0 if is_alternating else repeat_key_multiplier)
	_last_struggle_action = action_name
	struggle_progress = minf(struggle_progress + gain, 100.0)
	_struggle_jitter_impulse = 1.0

	if camera_rig and camera_rig.has_method("trigger_shake"):
		camera_rig.trigger_shake(0.04, 0.08)
	if _holding_chef and is_instance_valid(_holding_chef) and _holding_chef.has_method("pulse_hold_shake"):
		_holding_chef.pulse_hold_shake()

	struggle_key_pressed.emit(action_name, is_alternating)

	if struggle_progress >= 100.0:
		_complete_struggle_escape()
	else:
		var gm := get_node_or_null("/root/GameManager")
		if gm and gm.has_method("notify_struggle_progress"):
			gm.notify_struggle_progress(struggle_progress, struggle_time_remaining / maxf(struggle_max_duration, 0.001))
	return gain


func step_struggle(delta: float) -> void:
	if not is_struggling:
		return

	_struggle_jitter_impulse = maxf(_struggle_jitter_impulse - delta * 6.0, 0.0)
	if _holding_chef and is_instance_valid(_holding_chef) and _holding_chef.has_method("get_raised_hand_world_pos"):
		_grip_base_world_pos = _holding_chef.get_raised_hand_world_pos()
	var jitter_mag := 0.015 + _struggle_jitter_impulse * 0.045
	global_position = _grip_base_world_pos + Vector3(
		randf_range(-jitter_mag, jitter_mag),
		randf_range(-jitter_mag * 0.5, jitter_mag * 0.5),
		randf_range(-jitter_mag, jitter_mag)
	)
	velocity = Vector3.ZERO
	blob_shadow.visible = false

	if is_dying_in_grip:
		_death_seq_timer += delta
		if _death_seq_timer >= death_sequence_delay:
			is_struggling = false
			is_dying_in_grip = false
			is_caught = false
			var gm := get_node_or_null("/root/GameManager")
			if gm and gm.has_method("trigger_player_death"):
				gm.trigger_player_death("Bị Lão Đầu Bếp tóm gọn!")
		return

	for action_name in ["move_forward", "move_back", "move_left", "move_right"]:
		if Input.is_action_just_pressed(action_name):
			submit_struggle_key(action_name)
			if not is_struggling:
				return

	struggle_time_remaining = maxf(struggle_time_remaining - delta, 0.0)
	var elapsed := struggle_max_duration - struggle_time_remaining
	if not struggle_grip_surged_flag and elapsed >= struggle_max_duration * grip_surge_time_ratio:
		struggle_grip_surged_flag = true
		struggle_progress = maxf(struggle_progress - grip_surge_penalty, 0.0)
		if camera_rig and camera_rig.has_method("trigger_shake"):
			camera_rig.trigger_shake(0.12, 0.25)
		struggle_grip_surged.emit()

	var decay := get_effective_struggle_decay(struggle_grab_count)
	struggle_progress = maxf(struggle_progress - decay * delta, 0.0)

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("notify_struggle_progress"):
		gm.notify_struggle_progress(struggle_progress, struggle_time_remaining / maxf(struggle_max_duration, 0.001))

	if struggle_time_remaining <= 0.0 or struggle_progress <= 0.0:
		_begin_death_sequence()


func _begin_death_sequence() -> void:
	if is_dying_in_grip:
		return
	is_dying_in_grip = true
	_death_seq_timer = 0.0
	if camera_rig and camera_rig.has_method("trigger_shake"):
		camera_rig.trigger_shake(0.16, death_sequence_delay)
	if _holding_chef and is_instance_valid(_holding_chef) and _holding_chef.has_method("enter_kill_crush"):
		_holding_chef.enter_kill_crush()
	death_sequence_started.emit(death_sequence_delay)


func _complete_struggle_escape() -> void:
	is_struggling = false
	is_dying_in_grip = false
	is_caught = false
	escape_invuln_timer = escape_invuln_duration

	billboard_sprite.set_caught(false)
	_apply_crouch_state(false)

	var stamina_cost := sprint_stamina * escape_stamina_cost_ratio
	current_stamina = maxf(current_stamina - stamina_cost, 0.0)
	if current_stamina <= 0.0:
		is_exhausted = true
	stamina_changed.emit(current_stamina, maxf(sprint_stamina, 0.0), is_exhausted)

	var away_dir := Vector3(0.0, 0.0, 1.0)
	if _holding_chef and is_instance_valid(_holding_chef):
		var chef_bb := _holding_chef.get_node_or_null("ChefBillboard")
		if chef_bb:
			var ang := float(chef_bb.get("facing_angle_rad"))
			away_dir = Vector3(sin(ang), 0.0, cos(ang)).normalized()
		global_position = Vector3(
			_holding_chef.global_position.x + away_dir.x * 1.15,
			0.05,
			_holding_chef.global_position.z + away_dir.z * 1.15
		)
	else:
		global_position.y = 0.05

	velocity = Vector3(away_dir.x * escape_push_speed, 1.8, away_dir.z * escape_push_speed)
	_was_on_floor = false
	_update_blob_shadow()
	_emit_state_text()

	if _holding_chef and is_instance_valid(_holding_chef) and _holding_chef.has_method("on_player_escaped_grip"):
		_holding_chef.on_player_escaped_grip()
	_holding_chef = null

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("finish_struggle_escaped"):
		gm.finish_struggle_escaped()


func _handle_crouch() -> void:
	if is_climbing:
		return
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
	standing_collision.set_deferred("disabled", crouching)
	crouching_collision.set_deferred("disabled", not crouching)
	camera_rig.set_crouch_offset(crouching)


func _handle_movement(delta: float) -> void:
	if not is_climbing and _nearby_wire != null and _climb_cooldown_timer <= 0.0:
		var wants_climb := Input.is_action_pressed("move_forward") or (is_on_floor() and Input.is_action_just_pressed("jump"))
		if wants_climb and start_climbing(_nearby_wire):
			_handle_wire_climbing(delta)
			return

	if is_climbing and _nearby_wire != null:
		_handle_wire_climbing(delta)
		return
	elif is_climbing:
		is_climbing = false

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

	var wants_sprint := Input.is_action_pressed("sprint") and not is_crouching and move_dir.length_squared() > 0.01
	var can_sprint := not is_exhausted and current_stamina > 0.0
	_is_sprinting = wants_sprint and can_sprint
	_update_stamina(delta, _is_sprinting)

	var target_speed := crouch_speed if is_crouching else (sprint_speed if _is_sprinting else walk_speed)

	if move_dir.length_squared() > 0.001:
		velocity.x = move_toward(velocity.x, move_dir.x * target_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * target_speed, acceleration * delta)
		billboard_sprite.facing_angle_rad = atan2(move_dir.x, move_dir.z)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	_last_vertical_velocity = velocity.y
	move_and_slide()
	_push_rigid_bodies()

	var on_floor_now := is_on_floor()
	if jumped_this_frame:
		billboard_sprite.trigger_jump()
	elif not _was_on_floor and on_floor_now and _last_vertical_velocity < -1.0:
		var impact_speed := absf(_last_vertical_velocity)
		billboard_sprite.trigger_land(impact_speed)
		if impact_speed >= 4.2 and camera_rig and camera_rig.has_method("add_trauma"):
			camera_rig.add_trauma(clampf((impact_speed - 3.0) * 0.055, 0.12, 0.30))
	_was_on_floor = on_floor_now

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var is_moving := move_dir.length_squared() > 0.001
	camera_rig.update_mouse_motion(billboard_sprite.facing_angle_rad, is_moving, input_dir)
	billboard_sprite.set_motion_state(horiz_speed, velocity.y, on_floor_now, _is_sprinting, is_crouching)

	if on_floor_now and horiz_speed > 0.15:
		if _is_sprinting:
			_emit_movement_noise(delta, loudness_sprint, sprint_noise_interval, sprint_noise_radius, "mouse_sprint")
		elif is_crouching:
			_emit_movement_noise(delta, loudness_crouch, crouch_noise_interval, crouch_noise_radius, "mouse_crouch")
		else:
			_emit_movement_noise(delta, loudness_walk, walk_noise_interval, walk_noise_radius, "mouse_walk")
	else:
		_noise_timer = 0.0


func _push_rigid_bodies() -> void:
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed < 0.12:
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is RigidBody3D:
			var normal := col.get_normal()
			# Don't push props when standing on top of them (so crates work as jump steps)
			if absf(normal.y) > 0.65:
				continue
			var push_dir := Vector3(-normal.x, 0.0, -normal.z)
			if push_dir.length_squared() < 0.001:
				continue
			push_dir = push_dir.normalized()
			var rb := collider as RigidBody3D
			var speed_factor := clampf(horiz_speed / maxf(walk_speed, 0.1), 0.5, 1.8)
			rb.apply_central_impulse(push_dir * push_prop_force * speed_factor * get_physics_process_delta_time() * 20.0)


func start_climbing(wire: ClimbableWire) -> bool:
	if wire == null:
		return false
	if is_crouching:
		ceiling_check.force_raycast_update()
		if ceiling_check.is_colliding():
			return false
		_apply_crouch_state(false)
	_nearby_wire = wire
	is_climbing = true
	_is_sprinting = false
	velocity = Vector3.ZERO
	climb_prompt_changed.emit("[W/S] Leo lên/xuống | [Space] Nhảy rời dây")
	return true


func dismount_wire_top() -> void:
	if _nearby_wire != null:
		global_position = _nearby_wire.get_top_dismount_global_position()
	velocity = Vector3.ZERO
	is_climbing = false
	_climb_cooldown_timer = climb_reenter_cooldown
	climb_prompt_changed.emit("")


func _handle_wire_climbing(delta: float) -> void:
	_is_sprinting = false
	_update_stamina(delta, false)

	var climb_input := Input.get_axis("move_back", "move_forward")
	var anchor := _nearby_wire.get_climb_anchor_xz()
	global_position.x = move_toward(global_position.x, anchor.x, 8.0 * delta)
	global_position.z = move_toward(global_position.z, anchor.y, 8.0 * delta)
	velocity = Vector3(0.0, climb_input * climb_speed, 0.0)

	if Input.is_action_just_pressed("jump"):
		if global_position.y >= _nearby_wire.get_top_y() - 0.25:
			dismount_wire_top()
		else:
			is_climbing = false
			_climb_cooldown_timer = climb_reenter_cooldown
			velocity = Vector3(0.0, jump_velocity * 0.75, 0.6)
			climb_prompt_changed.emit("[W] Leo dây điện lên kệ cao")
		return

	move_and_slide()
	billboard_sprite.set_motion_state(absf(climb_input) * climb_speed, velocity.y, true, false, false)

	if climb_input > 0.0 and global_position.y >= _nearby_wire.get_top_y():
		dismount_wire_top()
		return
	elif climb_input < 0.0 and (is_on_floor() or global_position.y <= _nearby_wire.get_bottom_y() + 0.02):
		is_climbing = false
		_climb_cooldown_timer = climb_reenter_cooldown
		velocity = Vector3.ZERO
		climb_prompt_changed.emit("[W] Leo dây điện lên kệ cao")
		return

	if absf(climb_input) > 0.1:
		_emit_movement_noise(delta, loudness_climb, climb_noise_interval, climb_noise_radius, "mouse_climb")
	else:
		_noise_timer = 0.0


func _emit_movement_noise(delta: float, loudness: float, interval: float, radius: float, source_tag: String) -> void:
	_noise_timer += delta
	if _noise_timer >= interval:
		_noise_timer = 0.0
		var effective_radius := radius
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			effective_radius += float(gm.get("carried_weight")) * weight_noise_radius_per_unit
		var sound_bus := get_node_or_null("/root/SoundEventBus")
		if sound_bus:
			sound_bus.emit_sound(global_position, effective_radius, loudness, source_tag)


func enter_climb_wire(wire: ClimbableWire) -> void:
	_nearby_wire = wire
	enter_detection_zone(wire)
	if not is_climbing:
		climb_prompt_changed.emit("[W] Leo dây điện lên kệ cao")


func exit_climb_wire(wire: ClimbableWire) -> void:
	exit_detection_zone(wire)
	if _nearby_wire == wire:
		_nearby_wire = null
		if is_climbing:
			is_climbing = false
		climb_prompt_changed.emit("")


func enter_detection_zone(zone: Node) -> void:
	if zone != null and not _active_detection_zones.has(zone):
		_active_detection_zones.append(zone)


func exit_detection_zone(zone: Node) -> void:
	_active_detection_zones.erase(zone)


func enter_hide_zone(zone: Node) -> void:
	if zone != null and not _active_hide_zones.has(zone):
		_active_hide_zones.append(zone)
	is_in_hide_zone = not _active_hide_zones.is_empty()


func exit_hide_zone(zone: Node) -> void:
	_active_hide_zones.erase(zone)
	is_in_hide_zone = not _active_hide_zones.is_empty()


func is_hidden_in_hide_zone() -> bool:
	if is_climbing:
		return false
	if is_in_hide_zone:
		return true
	if is_crouching and ceiling_check != null:
		ceiling_check.force_raycast_update()
		return ceiling_check.is_colliding()
	return false


func get_body_center_global_position() -> Vector3:
	return global_position + Vector3(0.0, 0.10 if is_crouching else 0.17, 0.0)


func calculate_detection_percent(loudness: float, zone_multiplier: float, zone_base_percent: float) -> float:
	var loud_ratio := clampf(loudness / 3.0, 0.0, 1.0)
	var base_from_loud := pow(loud_ratio, detection_curve_exponent) * max_base_detection_percent
	return clampf(zone_base_percent + base_from_loud * zone_multiplier, 0.0, 100.0)


func _update_detection_state() -> void:
	if is_climbing:
		current_loudness = loudness_climb if absf(velocity.y) > 0.1 else loudness_idle
	else:
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		if horiz_speed <= 0.15:
			current_loudness = loudness_idle
		elif _is_sprinting:
			current_loudness = loudness_sprint
		elif is_crouching:
			current_loudness = loudness_crouch
		else:
			current_loudness = loudness_walk

	var zone_name := "Sàn bếp"
	var zone_multiplier := 1.0
	var zone_base := 0.0

	for z in _active_detection_zones:
		if not is_instance_valid(z):
			continue
		var z_mult := float(z.get("detection_multiplier"))
		var z_base := float(z.get("base_detection_percent"))
		if z_mult >= zone_multiplier:
			zone_multiplier = z_mult
			zone_name = str(z.get("zone_name"))
		if z_base > zone_base:
			zone_base = z_base

	if not is_climbing and is_hidden_in_hide_zone():
		zone_multiplier *= under_cover_detection_multiplier
		if is_equal_approx(zone_base, 0.0):
			zone_name = "Gầm tủ (Ẩn nấp)"

	current_zone_name = zone_name
	current_zone_multiplier = zone_multiplier
	detection_percent = calculate_detection_percent(current_loudness, zone_multiplier, zone_base)

	var sig := [snappedf(current_loudness, 0.05), snappedf(detection_percent, 0.1), current_zone_name, snappedf(current_zone_multiplier, 0.05)]
	if sig != _last_detection_sig:
		_last_detection_sig = sig
		detection_changed.emit(current_loudness, detection_percent, current_zone_name, current_zone_multiplier)


func get_stamina_regen_rate() -> float:
	return maxf(stamina_drain_rate, 0.0) * maxf(stamina_regen_multiplier, 0.0)


func _update_stamina(delta: float, sprinting: bool) -> void:
	var max_stamina := maxf(sprint_stamina, 0.0)
	var drain_rate := maxf(stamina_drain_rate, 0.0)
	var regen_rate := get_stamina_regen_rate()
	var prev_stamina := current_stamina
	var prev_exhausted := is_exhausted

	if sprinting:
		current_stamina = maxf(current_stamina - drain_rate * delta, 0.0)
		_regen_delay_timer = maxf(stamina_regen_delay, 0.0)
		if current_stamina <= 0.0:
			is_exhausted = true
	else:
		if _regen_delay_timer > 0.0:
			_regen_delay_timer = maxf(_regen_delay_timer - delta, 0.0)
		elif current_stamina < max_stamina:
			current_stamina = minf(current_stamina + regen_rate * delta, max_stamina)
			if is_exhausted and current_stamina >= minf(maxf(stamina_resume_threshold, 0.0), max_stamina):
				is_exhausted = false

	if not is_equal_approx(prev_stamina, current_stamina) or prev_exhausted != is_exhausted:
		stamina_changed.emit(current_stamina, max_stamina, is_exhausted)


func _update_blob_shadow() -> void:
	floor_shadow_ray.force_raycast_update()
	if floor_shadow_ray.is_colliding():
		blob_shadow.visible = true
		var hit_point := floor_shadow_ray.get_collision_point()
		blob_shadow.global_position = hit_point + Vector3(0.0, 0.016, 0.0)
		var height_above := maxf(global_position.y - hit_point.y, 0.0)
		var s := clampf(1.0 - height_above * 0.35, 0.45, 1.0)
		blob_shadow.scale = Vector3(s, s, s)
	else:
		blob_shadow.visible = false


func _emit_state_text() -> void:
	var state := "Đứng"
	if is_struggling:
		state = "Đang vùng vẫy!"
	elif is_climbing:
		state = "Đang leo dây điện"
	elif not is_on_floor():
		state = "Đang nhảy" if velocity.y > 0.0 else "Đang rơi"
	elif is_crouching:
		ceiling_check.force_raycast_update()
		state = "Chui gầm" if ceiling_check.is_colliding() else "Cúi người"
	elif _is_sprinting and Vector2(velocity.x, velocity.z).length() > walk_speed + 0.2:
		state = "Chạy nhanh (Ồn)"
	elif Vector2(velocity.x, velocity.z).length() > 0.2:
		state = "Đi bộ"

	if state != _last_state_text:
		_last_state_text = state
		state_text_changed.emit(state)
