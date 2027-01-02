extends CharacterBody3D
class_name MouseController
## ============================================================================
## MouseController — Third-Person 3D Mouse Player Controller
## ============================================================================
## Responsibilities:
##   - Movement: Walk, Ctrl Sprint (stamina), Shift/C Silent Crouch, Jump, PushableProp pushing.
##   - Stealth: 3-point loudness emission via SoundEventBus, HideZone under-cover detection,
##     surface creak/water detection, high-fall impact noise.
##   - Interactions: Wire climbing & mantling, HeavyFoodItem dragging (Royal Cheese),
##     and WASD alternating Struggle escape mini-game when grabbed by ChefAI.
## Dependencies: CameraRig, Billboard8Dir, GameManager, SoundEventBus, AudioManager.
## ============================================================================

const SAFE_INNER_MIN_X: float = -15.55
const SAFE_INNER_MAX_X: float = 15.55
const SAFE_INNER_MIN_Z: float = -12.05
const SAFE_INNER_MAX_Z: float = 12.05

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
@export var jump_velocity: float = 3.55
@export var coyote_time_seconds: float = 0.12
@export var gravity: float = 12.5
@export var push_prop_force: float = 1.45
## Optional Act 2 treadmill belt push along +Z (0.0 in Act 0 & Act 1 — zero effect on normal gameplay)
@export var treadmill_drift_z: float = 0.0

@export_group("Climbing")
@export var climb_speed: float = 1.8
@export var climb_reenter_cooldown: float = 0.35
@export var climb_attach_grace_seconds: float = 0.15
@export var climb_wire_clearance: float = 0.24

@export_group("Stamina")
@export var sprint_stamina: float = 20.0
@export var infinite_sprint_stamina: bool = true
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

@export_group("Heavy Dragging")
@export var drag_speed_multiplier: float = 0.60
@export var drag_noise_interval: float = 0.50
@export var drag_noise_radius: float = 7.5
@export var drag_loudness: float = 2.2

@export_group("High Fall & Surfaces")
@export var high_fall_height_threshold: float = 1.5
@export var high_fall_noise_radius: float = 14.0
@export var high_fall_loudness: float = 3.0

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
var is_dragging_heavy: bool = false
var dragged_item: HeavyFoodItem = null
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
var _active_wire: ClimbableWire = null
var _active_wire_anchor: Vector3 = Vector3.ZERO
var _climb_cooldown_timer: float = 0.0
var _climb_input_lock_timer: float = 0.0
var _drag_toggle_lock_timer: float = 0.0
var _drag_trail: Array[Vector3] = []
const DRAG_TRAIL_MIN_STEP: float = 0.08
const DRAG_TRAIL_MAX_POINTS: int = 20
var _is_mantling: bool = false
var _mantle_timer: float = 0.0
var _mantle_duration: float = 0.20
var _mantle_start: Vector3 = Vector3.ZERO
var _mantle_target: Vector3 = Vector3.ZERO
var _climb_f_key_was_down: bool = false
var _active_detection_zones: Array[Node] = []
var _active_hide_zones: Array[Node] = []
var _active_surface_zones: Array[Node] = []
var _active_tunnels: Array[Node] = []
var _creak_timer: float = 0.0
var _coyote_timer: float = 0.0
var _fall_start_y: float = 0.0
var _snare_hold_timer: float = 0.0
var _snare_slow_timer: float = 0.0
var _drag_noise_timer: float = 0.0
var _last_detection_sig: Array = []

var _holding_chef: Node3D = null
var _grip_base_world_pos: Vector3 = Vector3.ZERO
var _last_struggle_action: String = ""
var _struggle_jitter_impulse: float = 0.0
var _death_seq_timer: float = 0.0


func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	collision_mask |= 1
	floor_snap_length = 0.12
	floor_max_angle = deg_to_rad(46.0)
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
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_game_run_reset):
		gm.run_reset.connect(_on_game_run_reset)


func _on_game_run_reset() -> void:
	# Always guarantee Mouse is visible, unfrozen, and physics-active on respawn!
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	set_physics_process(true)
	stop_dragging_heavy(true)
	_snare_hold_timer = 0.0
	_snare_slow_timer = 0.0
	escape_invuln_timer = 0.0
	struggle_grab_count = 0
	current_stamina = maxf(sprint_stamina, 0.0)
	is_exhausted = current_stamina <= 0.0
	current_loudness = 0.0
	detection_percent = 0.0
	_creak_timer = 0.0
	_noise_timer = 0.0
	_active_detection_zones.clear()
	_active_hide_zones.clear()
	_active_surface_zones.clear()
	_active_tunnels.clear()
	is_caught = false
	is_struggling = false
	is_dying_in_grip = false
	is_climbing = false
	_is_mantling = false
	_holding_chef = null
	_active_wire = null
	velocity = Vector3.ZERO
	collision_mask |= 1
	if standing_collision:
		standing_collision.disabled = false
	if crouching_collision:
		crouching_collision.disabled = true
	_apply_crouch_state(false)
	if camera_rig and camera_rig.has_method("sync_mouse_capture_state"):
		camera_rig.call_deferred("sync_mouse_capture_state")
	if billboard_sprite:
		billboard_sprite.set_caught(false)
	if blob_shadow:
		blob_shadow.visible = true
	_was_on_floor = true
	_last_state_text = ""
	stamina_changed.emit(current_stamina, sprint_stamina, is_exhausted)
	_update_detection_state()
	_emit_state_text()


func _physics_process(delta: float) -> void:
	var gm_phys := get_node_or_null("/root/GameManager")
	if gm_phys != null:
		var gm_st := int(gm_phys.get("current_state"))
		if gm_st == GameManager.GameState.DEAD or gm_st == GameManager.GameState.ESCAPED or gm_st == GameManager.GameState.PAUSED:
			velocity = Vector3.ZERO
			return

	escape_invuln_timer = maxf(escape_invuln_timer - delta, 0.0)

	if is_struggling:
		step_struggle(delta)
		return

	if is_caught:
		velocity = Vector3.ZERO
		blob_shadow.visible = false
		return

	_climb_cooldown_timer = maxf(_climb_cooldown_timer - delta, 0.0)
	_climb_input_lock_timer = maxf(_climb_input_lock_timer - delta, 0.0)
	_drag_toggle_lock_timer = maxf(_drag_toggle_lock_timer - delta, 0.0)
	_snare_hold_timer = maxf(_snare_hold_timer - delta, 0.0)
	_snare_slow_timer = maxf(_snare_slow_timer - delta, 0.0)
	if _is_mantling:
		_process_wire_mantle(delta)
		_update_detection_state()
		_update_blob_shadow()
		_emit_state_text()
		return
	_handle_crouch()
	_handle_movement(delta)
	if is_dragging_heavy:
		_record_drag_trail()
	_update_detection_state()
	_update_blob_shadow()
	_emit_state_text()


func begin_caught(hand_world_pos: Vector3) -> void:
	if is_dragging_heavy:
		stop_dragging_heavy(true)
	is_climbing = false
	_is_mantling = false
	_active_wire = null
	_climb_input_lock_timer = 0.0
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
	if is_dragging_heavy:
		stop_dragging_heavy(true)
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
	_active_wire = null
	_climb_input_lock_timer = 0.0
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
			velocity = Vector3.ZERO
			collision_mask |= 1
			if standing_collision:
				standing_collision.disabled = false
			if crouching_collision:
				crouching_collision.disabled = true
			_apply_crouch_state(false)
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
	var release_origin := global_position
	if _holding_chef and is_instance_valid(_holding_chef):
		release_origin = _holding_chef.global_position
		var chef_bb := _holding_chef.get_node_or_null("ChefBillboard")
		if chef_bb:
			var ang := float(chef_bb.get("facing_angle_rad"))
			away_dir = Vector3(sin(ang), 0.0, cos(ang)).normalized()
	global_position = find_safe_release_position(release_origin, away_dir, 1.15)
	collision_mask = collision_mask | 1

	var escape_push := Vector3(away_dir.x * escape_push_speed, 0.0, away_dir.z * escape_push_speed)
	if test_move(global_transform, escape_push * 0.08):
		velocity = Vector3(0.0, 1.4, 0.0)
	else:
		velocity = Vector3(escape_push.x, 1.8, escape_push.z)
	_was_on_floor = false
	_update_blob_shadow()
	_emit_state_text()

	if _holding_chef and is_instance_valid(_holding_chef) and _holding_chef.has_method("on_player_escaped_grip"):
		_holding_chef.on_player_escaped_grip()
	_holding_chef = null

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("finish_struggle_escaped"):
		gm.finish_struggle_escaped()


func find_safe_release_position(origin_pos: Vector3, preferred_dir: Vector3, desired_dist: float = 1.15) -> Vector3:
	var base_dir := Vector3(preferred_dir.x, 0.0, preferred_dir.z)
	if base_dir.length_squared() < 0.0001:
		base_dir = Vector3(0.0, 0.0, 1.0)
	else:
		base_dir = base_dir.normalized()

	var angles_deg: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]
	var dists: Array[float] = [desired_dist, 0.75, 0.45]
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null

	for d: float in dists:
		for ang_deg: float in angles_deg:
			var dir: Vector3 = base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			var cand_x: float = origin_pos.x + dir.x * d
			var cand_z: float = origin_pos.z + dir.z * d
			if cand_x < SAFE_INNER_MIN_X or cand_x > SAFE_INNER_MAX_X:
				continue
			if cand_z < SAFE_INNER_MIN_Z or cand_z > SAFE_INNER_MAX_Z:
				continue
			if space == null:
				return Vector3(cand_x, 0.05, cand_z)

			var ray_from := Vector3(
				clampf(origin_pos.x, SAFE_INNER_MIN_X, SAFE_INNER_MAX_X),
				0.25,
				clampf(origin_pos.z, SAFE_INNER_MIN_Z, SAFE_INNER_MAX_Z)
			)
			var ray_to := Vector3(cand_x, 0.25, cand_z)
			if ray_from.distance_squared_to(ray_to) > 0.0025:
				var wall_q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1, [get_rid()])
				wall_q.hit_from_inside = true
				var wall_hit: Dictionary = space.intersect_ray(wall_q)
				if not wall_hit.is_empty():
					continue

			var floor_q := PhysicsRayQueryParameters3D.create(
				Vector3(cand_x, 1.0, cand_z),
				Vector3(cand_x, -0.5, cand_z),
				1,
				[get_rid()]
			)
			var floor_hit: Dictionary = space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				continue
			var floor_y := (floor_hit["position"] as Vector3).y
			if floor_y < -0.05 or floor_y > 0.65:
				continue

			var shape_q := PhysicsShapeQueryParameters3D.new()
			var sphere := SphereShape3D.new()
			sphere.radius = 0.105
			shape_q.shape = sphere
			shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(cand_x, floor_y + 0.16, cand_z))
			shape_q.collision_mask = 1
			shape_q.exclude = [get_rid()]
			if not space.intersect_shape(shape_q, 1).is_empty():
				continue

			return Vector3(cand_x, maxf(floor_y + 0.04, 0.05), cand_z)

	return Vector3(
		clampf(origin_pos.x, SAFE_INNER_MIN_X, SAFE_INNER_MAX_X),
		maxf(origin_pos.y, 0.08),
		clampf(origin_pos.z, SAFE_INNER_MIN_Z, SAFE_INNER_MAX_Z)
	)


func force_cancel_interactions_for_death() -> void:
	is_struggling = false
	is_dying_in_grip = false
	is_caught = false
	is_climbing = false
	_is_mantling = false
	_holding_chef = null
	_active_wire = null
	if is_dragging_heavy and dragged_item != null:
		stop_dragging_heavy(true)
	else:
		is_dragging_heavy = false
		dragged_item = null
	velocity = Vector3.ZERO
	collision_mask = collision_mask | 1
	if standing_collision:
		standing_collision.disabled = false
	if crouching_collision:
		crouching_collision.disabled = true
	_apply_crouch_state(false)
	if billboard_sprite:
		billboard_sprite.set_caught(false)
	if blob_shadow:
		blob_shadow.visible = true
	_emit_state_text()


func teleport_safely(target_pos: Vector3, facing_rad: float = NAN) -> void:
	force_cancel_interactions_for_death()
	var safe_pos := target_pos
	safe_pos.y = maxf(safe_pos.y, 0.16)
	if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(safe_pos.x, safe_pos.y + 1.2, safe_pos.z),
			Vector3(safe_pos.x, -1.0, safe_pos.z),
			1,
			[get_rid()]
		)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var floor_y := float((hit["position"] as Vector3).y)
			safe_pos.y = maxf(safe_pos.y, floor_y + 0.14)
	global_position = safe_pos
	velocity = Vector3.ZERO
	_was_on_floor = true
	reset_physics_interpolation()
	if not is_nan(facing_rad):
		if billboard_sprite:
			billboard_sprite.facing_angle_rad = facing_rad
		if camera_rig and camera_rig.has_method("snap_behind_mouse"):
			camera_rig.snap_behind_mouse(facing_rad)


func _handle_crouch() -> void:
	if is_climbing:
		return
	var wants_crouch := Input.is_action_pressed("crouch")
	var must_crouch := false
	if is_dragging_heavy:
		if is_in_mouse_tunnel() or is_in_hide_zone:
			must_crouch = true
		elif ceiling_check != null:
			ceiling_check.force_raycast_update()
			if ceiling_check.is_colliding():
				must_crouch = true
	if wants_crouch or must_crouch:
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


func _consume_climb_wire_confirm() -> bool:
	if InputMap.has_action("climb_wire"):
		return Input.is_action_just_pressed("climb_wire")
	var key_down := Input.is_physical_key_pressed(KEY_F)
	var key_just_pressed := key_down and not _climb_f_key_was_down
	_climb_f_key_was_down = key_down
	return key_just_pressed


@export var enable_landing_brake: bool = true
var _landing_brake_timer: float = 0.0
var _stuck_input_timer: float = 0.0
var _stuck_hint_cooldown: float = 0.0
var _stuck_last_pos: Vector3 = Vector3.ZERO


func _handle_movement(delta: float) -> void:
	var pressed_f := _consume_climb_wire_confirm()

	if is_dragging_heavy and _nearby_wire != null:
		var am_dr := get_node_or_null("/root/AudioManager")
		climb_prompt_changed.emit(str(am_dr.call("tr_pair", "Thả đồ nặng trước khi leo dây", "Drop heavy item before climbing")) if (am_dr and am_dr.has_method("tr_pair")) else "Thả đồ nặng trước khi leo dây")

	if not is_climbing and not is_dragging_heavy and _nearby_wire != null and _climb_cooldown_timer <= 0.0 and pressed_f:
		if start_climbing(_nearby_wire):
			return

	if is_climbing and _active_wire != null:
		_handle_wire_climbing(delta, pressed_f)
		return
	elif is_climbing:
		is_climbing = false
		_active_wire = null

	if _snare_hold_timer > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		billboard_sprite.set_motion_state(0.0, velocity.y, is_on_floor(), false, is_crouching)
		return

	var jumped_this_frame := false
	if is_on_floor():
		_coyote_timer = coyote_time_seconds
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= gravity * delta

	var can_jump := is_on_floor() or _coyote_timer > 0.0
	if can_jump and Input.is_action_just_pressed("jump") and not is_crouching and not is_dragging_heavy:
		velocity.y = jump_velocity
		_coyote_timer = 0.0
		jumped_this_frame = true
		var am_j := get_node_or_null("/root/AudioManager")
		if am_j and am_j.has_method("play_sfx_2d"):
			am_j.play_sfx_2d("mouse_squeak", -12.0, randf_range(0.92, 1.15))

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_yaw := camera_rig.get_yaw()
	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var move_dir := (cam_basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var wants_sprint := Input.is_action_pressed("sprint") and not is_crouching and not is_dragging_heavy and move_dir.length_squared() > 0.01
	var can_sprint := not is_exhausted and current_stamina > 0.0
	_is_sprinting = wants_sprint and can_sprint
	_update_stamina(delta, _is_sprinting)

	var target_speed := crouch_speed if is_crouching else (sprint_speed if _is_sprinting else walk_speed)
	target_speed *= get_surface_speed_multiplier() * get_hide_zone_speed_multiplier()
	if is_dragging_heavy:
		target_speed *= drag_speed_multiplier
	if _snare_slow_timer > 0.0:
		target_speed *= 0.45

	if _landing_brake_timer > 0.0:
		_landing_brake_timer = maxf(_landing_brake_timer - delta, 0.0)
	if _stuck_hint_cooldown > 0.0:
		_stuck_hint_cooldown = maxf(_stuck_hint_cooldown - delta, 0.0)

	var desired_vx := 0.0
	var desired_vz := treadmill_drift_z
	var eff_speed := target_speed * (0.35 if _landing_brake_timer > 0.0 else 1.0)
	var eff_accel := acceleration * (2.5 if _landing_brake_timer > 0.0 else 1.0)
	if move_dir.length_squared() > 0.001:
		desired_vx = move_dir.x * eff_speed
		desired_vz = move_dir.z * eff_speed + treadmill_drift_z
		var target_facing := atan2(move_dir.x, move_dir.z)
		billboard_sprite.facing_angle_rad = lerp_angle(billboard_sprite.facing_angle_rad, target_facing, minf(16.0 * delta, 1.0))
	velocity.x = move_toward(velocity.x, desired_vx, eff_accel * delta)
	velocity.z = move_toward(velocity.z, desired_vz, eff_accel * delta)

	var prev_pos := global_position
	_last_vertical_velocity = velocity.y
	move_and_slide()
	_push_rigid_bodies(move_dir, target_speed, jumped_this_frame)

	# Detect player holding movement keys while Mouse coordinates stay frozen -> Suggest crouching [Shift]!
	if move_dir.length_squared() > 0.05 and not is_crouching and not is_climbing and not is_caught and not is_struggling and treadmill_drift_z == 0.0:
		var moved_xz := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length()
		if moved_xz < 0.03 * delta:
			_stuck_input_timer += delta
			if _stuck_input_timer >= 1.6 and _stuck_hint_cooldown <= 0.0:
				_stuck_input_timer = 0.0
				_stuck_hint_cooldown = 25.0
				var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
				if svs == null and is_inside_tree() and get_tree() != null and get_tree().root != null:
					svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
				if svs and svs.has_method("play_cue"):
					svs.call("play_cue", "mouse_stuck_crouch_hint", false)
		else:
			_stuck_input_timer = maxf(_stuck_input_timer - delta * 2.0, 0.0)
	else:
		_stuck_input_timer = 0.0

	var on_floor_now := is_on_floor()
	if _was_on_floor and not on_floor_now:
		_fall_start_y = global_position.y
	if jumped_this_frame:
		_fall_start_y = global_position.y
		_landing_brake_timer = 0.0
		billboard_sprite.trigger_jump()
	elif not _was_on_floor and on_floor_now:
		# Parkour Landing Brake: damp horizontal momentum immediately so Mouse sticks cleanly to boxes/shelves (disabled in Act 2)!
		if enable_landing_brake and treadmill_drift_z == 0.0:
			velocity.x *= 0.25
			velocity.z *= 0.25
			_landing_brake_timer = 0.22
		if _last_vertical_velocity < -2.0:
			var impact_speed := absf(_last_vertical_velocity)
			var fall_drop := maxf(_fall_start_y - global_position.y, 0.0)
			billboard_sprite.trigger_land(impact_speed)
			if fall_drop >= maxf(high_fall_height_threshold, 1.55) or impact_speed >= 6.8:
				var mask_mult := get_ambient_noise_mask_multiplier()
				var sound_bus := get_node_or_null("/root/SoundEventBus")
				if sound_bus and sound_bus.has_method("emit_sound"):
					sound_bus.emit_sound(global_position, high_fall_noise_radius * mask_mult, high_fall_loudness * mask_mult, "mouse_high_fall")
				if camera_rig and camera_rig.has_method("add_trauma"):
					camera_rig.add_trauma(0.35)
			elif impact_speed >= 4.2 and camera_rig and camera_rig.has_method("add_trauma"):
				camera_rig.add_trauma(clampf((impact_speed - 3.0) * 0.055, 0.12, 0.30))
	_was_on_floor = on_floor_now

	var horiz_speed := Vector2(velocity.x, velocity.z - treadmill_drift_z).length()
	var is_moving := move_dir.length_squared() > 0.001
	camera_rig.update_mouse_motion(billboard_sprite.facing_angle_rad, is_moving, input_dir)
	billboard_sprite.set_motion_state(horiz_speed, velocity.y, on_floor_now, _is_sprinting, is_crouching)

	if on_floor_now and horiz_speed > 0.15:
		_step_creaky_surface(delta)
		if is_dragging_heavy:
			_emit_drag_noise(delta)
		elif _is_sprinting:
			_emit_movement_noise(delta, loudness_sprint, sprint_noise_interval, sprint_noise_radius, "mouse_sprint")
		elif is_crouching:
			_emit_movement_noise(delta, loudness_crouch, crouch_noise_interval, crouch_noise_radius, "mouse_crouch")
		else:
			_emit_movement_noise(delta, loudness_walk, walk_noise_interval, walk_noise_radius, "mouse_walk")
	else:
		_noise_timer = 0.0
		_drag_noise_timer = 0.0
		_creak_timer = 0.0


func _push_rigid_bodies(_move_dir: Vector3 = Vector3.ZERO, _target_speed: float = 0.0, _jumped_this_frame: bool = false) -> void:
	# Disabled automatic body-bump pushing: PushableProp boxes now use deliberate [E] Push (mouse->prop vector)!
	return


func start_climbing(wire: ClimbableWire) -> bool:
	if wire == null:
		return false
	if is_dragging_heavy:
		climb_prompt_changed.emit("Thả đồ nặng trước khi leo dây")
		return false
	if is_crouching:
		ceiling_check.force_raycast_update()
		if ceiling_check.is_colliding():
			return false
		_apply_crouch_state(false)
	_active_wire = wire
	_nearby_wire = wire
	is_climbing = true
	_is_sprinting = false
	velocity = Vector3.ZERO
	_climb_input_lock_timer = climb_attach_grace_seconds
	_active_wire_anchor = wire.get_closest_shape_anchor_world(global_position)
	var start_y := clampf(global_position.y, wire.get_bottom_y() + 0.08, wire.get_top_y() - 0.12)
	global_position = wire.get_safe_climb_position(start_y, climb_wire_clearance, _active_wire_anchor)
	var am_cl := get_node_or_null("/root/AudioManager")
	climb_prompt_changed.emit(str(am_cl.call("tr_pair", "[W/S] Leo lên/xuống | [Space / F] Rời dây", "[W/S] Climb up/down | [Space / F] Dismount")) if (am_cl and am_cl.has_method("tr_pair")) else "[W/S] Leo lên/xuống | [Space / F] Rời dây")
	return true


func _start_wire_mantle(wire: ClimbableWire) -> void:
	_is_mantling = true
	_mantle_timer = 0.0
	_mantle_start = global_position
	_mantle_target = wire.get_top_dismount_global_position(_active_wire_anchor)
	is_climbing = false
	_active_wire = null
	_climb_input_lock_timer = 0.0
	_climb_cooldown_timer = climb_reenter_cooldown
	velocity = Vector3.ZERO
	climb_prompt_changed.emit("")


func _process_wire_mantle(delta: float) -> void:
	_mantle_timer += delta
	var t := clampf(_mantle_timer / maxf(_mantle_duration, 0.01), 0.0, 1.0)
	var y_t := smoothstep(0.0, 0.65, t)
	var xz_t := smoothstep(0.25, 1.0, t)
	var next_x := lerpf(_mantle_start.x, _mantle_target.x, xz_t)
	var next_z := lerpf(_mantle_start.z, _mantle_target.z, xz_t)
	var next_y := lerpf(_mantle_start.y, _mantle_target.y, y_t) + sin(t * PI) * 0.08
	global_position = Vector3(next_x, next_y, next_z)
	velocity = Vector3.ZERO
	billboard_sprite.set_motion_state(walk_speed, 0.0, true, false, false)
	if t >= 1.0:
		global_position = _mantle_target
		velocity = Vector3.ZERO
		_is_mantling = false
		collision_mask |= 1


func dismount_wire_top() -> void:
	var wire_ref := _active_wire if _active_wire != null else _nearby_wire
	if wire_ref != null:
		global_position = wire_ref.get_top_dismount_global_position(_active_wire_anchor)
	velocity = Vector3.ZERO
	is_climbing = false
	_is_mantling = false
	_active_wire = null
	_climb_input_lock_timer = 0.0
	_climb_cooldown_timer = climb_reenter_cooldown
	collision_mask |= 1
	climb_prompt_changed.emit("")


func _handle_wire_climbing(delta: float, pressed_f: bool = false) -> void:
	if _active_wire == null:
		is_climbing = false
		return
	_is_sprinting = false
	_update_stamina(delta, false)

	var out_dir := _active_wire.get_outward_direction_xz()
	if pressed_f and _climb_input_lock_timer <= 0.0:
		var release_pos := global_position + out_dir * 0.08
		if not _is_position_blocked_layer1(release_pos):
			global_position = release_pos
		is_climbing = false
		_active_wire = null
		_climb_cooldown_timer = climb_reenter_cooldown
		velocity = Vector3.ZERO
		collision_mask |= 1
		climb_prompt_changed.emit(_nearby_wire.get_climb_prompt() if _nearby_wire != null else "")
		return

	var climb_input := Input.get_axis("move_back", "move_forward")
	if global_position.y >= _active_wire.get_top_y() - 0.22 and (climb_input > 0.1 or (_climb_input_lock_timer <= 0.0 and Input.is_action_just_pressed("jump"))):
		_start_wire_mantle(_active_wire)
		return

	var safe_pos := _active_wire.get_safe_climb_position(global_position.y, climb_wire_clearance, _active_wire_anchor)
	global_position.x = move_toward(global_position.x, safe_pos.x, 12.0 * delta)
	global_position.z = move_toward(global_position.z, safe_pos.z, 12.0 * delta)
	velocity = Vector3(0.0, climb_input * climb_speed, 0.0)

	if _climb_input_lock_timer <= 0.0 and Input.is_action_just_pressed("jump"):
		is_climbing = false
		_active_wire = null
		_climb_cooldown_timer = climb_reenter_cooldown
		velocity = out_dir * 0.8 + Vector3(0.0, jump_velocity * 0.72, 0.0)
		collision_mask |= 1
		climb_prompt_changed.emit(_nearby_wire.get_climb_prompt() if _nearby_wire != null else "")
		return

	move_and_slide()
	billboard_sprite.set_motion_state(absf(climb_input) * climb_speed, velocity.y, true, false, false)

	if climb_input > 0.0 and global_position.y >= _active_wire.get_top_y() - 0.22:
		_start_wire_mantle(_active_wire)
		return
	elif _climb_input_lock_timer <= 0.0 and climb_input < -0.1 and (is_on_floor() or global_position.y <= _active_wire.get_bottom_y() + 0.02):
		is_climbing = false
		_active_wire = null
		_climb_cooldown_timer = climb_reenter_cooldown
		velocity = Vector3.ZERO
		collision_mask |= 1
		climb_prompt_changed.emit(_nearby_wire.get_climb_prompt() if _nearby_wire != null else "")
		return

	if absf(climb_input) > 0.1:
		_emit_movement_noise(delta, loudness_climb, climb_noise_interval, climb_noise_radius, "mouse_climb")
	else:
		_noise_timer = 0.0


func _is_position_blocked_layer1(world_pos: Vector3) -> bool:
	if not is_inside_tree() or get_world_3d() == null or get_world_3d().direct_space_state == null:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.07
	cap.height = 0.18
	q.shape = cap
	q.collision_mask = 1
	q.collide_with_areas = false
	q.exclude = [get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, world_pos + Vector3(0.0, 0.12, 0.0))
	return not space.intersect_shape(q, 1).is_empty()


func _emit_movement_noise(delta: float, loudness: float, interval: float, radius: float, source_tag: String) -> void:
	_noise_timer += delta
	if _noise_timer >= interval:
		_noise_timer = 0.0
		var surface_mult := get_surface_noise_multiplier()
		var ambient_mask := get_ambient_noise_mask_multiplier()
		var effective_radius := radius * surface_mult * ambient_mask
		var effective_loudness := loudness * surface_mult * ambient_mask
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			effective_radius += float(gm.get("carried_weight")) * weight_noise_radius_per_unit
		var sound_bus := get_node_or_null("/root/SoundEventBus")
		if sound_bus:
			sound_bus.emit_sound(global_position, effective_radius, effective_loudness, source_tag)


func _step_creaky_surface(delta: float) -> void:
	if is_crouching:
		_creak_timer = 0.0
		return
	var creak_zone: SurfaceZone = null
	for sz in _active_surface_zones:
		if is_instance_valid(sz) and sz is SurfaceZone and (sz as SurfaceZone).surface_type == SurfaceZone.SurfaceType.CREAKY_WOOD:
			creak_zone = sz as SurfaceZone
			break
	if creak_zone == null:
		_creak_timer = 0.0
		return
	_creak_timer += delta
	if _creak_timer >= creak_zone.creak_cooldown:
		_creak_timer = 0.0
		var ambient_mask := get_ambient_noise_mask_multiplier()
		var sound_bus := get_node_or_null("/root/SoundEventBus")
		if sound_bus and sound_bus.has_method("emit_sound"):
			sound_bus.emit_sound(global_position, creak_zone.creak_noise_radius * ambient_mask, creak_zone.creak_loudness * ambient_mask, "creaky_wood")


func enter_climb_wire(wire: ClimbableWire) -> void:
	_nearby_wire = wire
	enter_detection_zone(wire)
	if is_dragging_heavy:
		climb_prompt_changed.emit("Thả đồ nặng trước khi leo dây")
	elif not is_climbing:
		climb_prompt_changed.emit(wire.get_climb_prompt())


func exit_climb_wire(wire: ClimbableWire) -> void:
	exit_detection_zone(wire)
	if _nearby_wire == wire:
		_nearby_wire = null
		if not is_climbing:
			climb_prompt_changed.emit("")


func enter_detection_zone(zone: Node) -> void:
	if zone != null and not _active_detection_zones.has(zone):
		_active_detection_zones.append(zone)


func exit_detection_zone(zone: Node) -> void:
	_active_detection_zones.erase(zone)


func start_dragging_heavy(item: HeavyFoodItem) -> void:
	if item == null:
		return
	is_dragging_heavy = true
	dragged_item = item
	_is_sprinting = false
	_drag_toggle_lock_timer = 0.15
	_drag_noise_timer = drag_noise_interval * 0.5
	_drag_trail.clear()
	_drag_trail.append(item.global_position)
	_drag_trail.append(global_position)


func stop_dragging_heavy(notify_item: bool = true) -> void:
	var item := dragged_item
	is_dragging_heavy = false
	dragged_item = null
	_drag_noise_timer = 0.0
	_drag_toggle_lock_timer = 0.15
	_drag_trail.clear()
	if notify_item and item != null and is_instance_valid(item):
		item.end_drag()


func _record_drag_trail() -> void:
	if _drag_trail.is_empty():
		_drag_trail.append(global_position)
		return
	var last_pt := _drag_trail[_drag_trail.size() - 1]
	if Vector2(global_position.x - last_pt.x, global_position.z - last_pt.z).length() >= DRAG_TRAIL_MIN_STEP:
		_drag_trail.append(global_position)
		if _drag_trail.size() > DRAG_TRAIL_MAX_POINTS:
			_drag_trail.remove_at(0)


func get_drag_trail_target(follow_dist: float = 0.36) -> Vector3:
	if _drag_trail.is_empty():
		return global_position
	var prev_pt := global_position
	var accum := 0.0
	for i in range(_drag_trail.size() - 1, -1, -1):
		var pt := _drag_trail[i]
		var seg_len := Vector2(prev_pt.x - pt.x, prev_pt.z - pt.z).length()
		if seg_len > 0.0001 and accum + seg_len >= follow_dist:
			var remain := follow_dist - accum
			var t := clampf(remain / seg_len, 0.0, 1.0)
			return prev_pt.lerp(pt, t)
		accum += seg_len
		prev_pt = pt
	return _drag_trail[0]


func _emit_drag_noise(delta: float) -> void:
	_drag_noise_timer += delta
	if _drag_noise_timer >= drag_noise_interval:
		_drag_noise_timer = 0.0
		var surface_mult := get_surface_noise_multiplier()
		var ambient_mask := get_ambient_noise_mask_multiplier()
		var sound_bus := get_node_or_null("/root/SoundEventBus")
		if sound_bus and sound_bus.has_method("emit_sound"):
			sound_bus.emit_sound(global_position, drag_noise_radius * surface_mult * ambient_mask, drag_loudness * surface_mult * ambient_mask, "heavy_drag")


func apply_trap_snare(hold_sec: float = 1.1, slow_sec: float = 2.5) -> void:
	_snare_hold_timer = maxf(_snare_hold_timer, hold_sec)
	_snare_slow_timer = maxf(_snare_slow_timer, hold_sec + slow_sec)
	_is_sprinting = false
	velocity.x = 0.0
	velocity.z = 0.0


func enter_hide_zone(zone: Node) -> void:
	if zone != null and not _active_hide_zones.has(zone):
		_active_hide_zones.append(zone)
	is_in_hide_zone = not _active_hide_zones.is_empty()


func exit_hide_zone(zone: Node) -> void:
	_active_hide_zones.erase(zone)
	is_in_hide_zone = not _active_hide_zones.is_empty()


func enter_surface_zone(zone: Node) -> void:
	if zone != null and not _active_surface_zones.has(zone):
		_active_surface_zones.append(zone)


func exit_surface_zone(zone: Node) -> void:
	_active_surface_zones.erase(zone)


func enter_mouse_tunnel(tunnel: Node) -> void:
	if tunnel != null and not _active_tunnels.has(tunnel):
		_active_tunnels.append(tunnel)


func exit_mouse_tunnel(tunnel: Node) -> void:
	_active_tunnels.erase(tunnel)


func is_in_mouse_tunnel() -> bool:
	for t in _active_tunnels:
		if is_instance_valid(t):
			return true
	for hz in _active_hide_zones:
		if is_instance_valid(hz) and hz is HideZone and ((hz as HideZone).is_mouse_hole or (hz as HideZone).hide_type == HideZone.HideType.TUNNEL):
			return true
	return false


func get_active_tunnel() -> MouseHoleTunnel:
	for t in _active_tunnels:
		if is_instance_valid(t) and t is MouseHoleTunnel:
			return t as MouseHoleTunnel
	return null


func get_surface_speed_multiplier() -> float:
	var mult := 1.0
	for sz in _active_surface_zones:
		if is_instance_valid(sz) and sz is SurfaceZone:
			mult = minf(mult, (sz as SurfaceZone).speed_multiplier)
	return mult


func get_surface_noise_multiplier() -> float:
	var mult := 1.0
	for sz in _active_surface_zones:
		if is_instance_valid(sz) and sz is SurfaceZone:
			var nm := (sz as SurfaceZone).noise_multiplier
			if nm < 1.0:
				mult = minf(mult, nm)
			else:
				mult = maxf(mult, nm)
	return mult


func get_hide_zone_speed_multiplier() -> float:
	var mult := 1.0
	for hz in _active_hide_zones:
		if is_instance_valid(hz) and hz is HideZone:
			mult = minf(mult, (hz as HideZone).speed_multiplier_inside)
	return mult


func get_ambient_noise_mask_multiplier() -> float:
	if not is_inside_tree() or get_tree() == null:
		return 1.0
	var mult := 1.0
	for node in get_tree().get_nodes_in_group("ambient_noise_zones"):
		if is_instance_valid(node) and node.has_method("contains_world_point") and node.contains_world_point(global_position):
			mult = minf(mult, float(node.get("noise_mask_multiplier")))
	return mult


func is_hidden_in_hide_zone() -> bool:
	if is_climbing:
		return false
	if is_in_hide_zone or is_in_mouse_tunnel():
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
			zone_name = "Đường hầm chuột (Ẩn)" if is_in_mouse_tunnel() else "Gầm tủ (Ẩn nấp)"
	elif is_equal_approx(zone_base, 0.0):
		for sz in _active_surface_zones:
			if is_instance_valid(sz) and sz is SurfaceZone:
				zone_name = (sz as SurfaceZone).surface_name
				break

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
	if infinite_sprint_stamina:
		current_stamina = max_stamina
		is_exhausted = false
		return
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
	elif is_dragging_heavy:
		state = "Đang kéo đồ nặng"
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
