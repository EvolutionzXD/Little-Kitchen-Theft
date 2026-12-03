extends CharacterBody3D
class_name ChefController
## 3.28m Giant Chef AI preserving b4105a7 sprites/colliders/patrol with edge-stop, 3-phase grab, and HideZone checks.

enum AIState {
	PATROL,
	INVESTIGATE,
	CHASE,
	SEARCH,
	GRAB_ATTEMPT,
	CHECK_HIDESPOT,
	HOLDING_PLAYER,
	STUNNED,
}

enum GrabPhase {
	WINDUP,
	ACTIVE,
	RECOVERY,
}

enum HideCheckPhase {
	TELEGRAPH,
	PEEK,
	GRAB_WINDUP,
	GRAB_ACTIVE,
	STANDUP,
}

signal mouse_caught_started
signal mouse_caught_finished
signal ai_state_changed(state_name: String)

@export_group("Patrol (b4105a7 Preserved)")
@export var walk_speed: float = 1.8
@export var waypoint_tolerance: float = 0.25
@export var pause_at_waypoint: float = 0.9
@export var patrol_points: Array[Vector3] = [
	Vector3(2.2, 0.0, 5.6),
	Vector3(2.2, 0.0, 8.6),
	Vector3(-1.5, 0.0, 8.6),
	Vector3(-1.9, 0.0, 7.2),
	Vector3(-1.9, 0.0, 5.6),
]

@export_group("AI Speeds & Vision")
@export var investigate_speed: float = 2.1
@export var alert_investigate_speed: float = 2.6
@export var run_speed: float = 3.5
@export var search_speed: float = 1.5
@export var vision_range: float = 9.0
@export var vision_fov_deg: float = 110.0
@export var standing_eye_y: float = 2.7
@export var bend_eye_y: float = 0.35
@export var turn_speed: float = 8.0

@export_group("Navigation & Edge Stop")
@export var edge_stop_distance: float = 0.75
@export var high_target_y_threshold: float = 0.6
@export var stuck_distance_threshold: float = 0.05
@export var stuck_time_threshold: float = 0.4
@export var min_walk_anim_speed: float = 0.15

@export_group("Durations & Grab Attempt")
@export var investigate_duration: float = 4.5
@export var search_duration: float = 4.0
@export var lose_sight_time: float = 2.5
@export var grab_trigger_distance: float = 1.6
@export var grab_max_height_diff: float = 1.15
@export var grab_windup_time: float = 0.26
@export var grab_active_time: float = 0.22
@export var grab_recovery_time: float = 0.50
@export var chef_stun_duration: float = 1.8

@export_group("Hide Spot & Incident Rule")
@export var hide_lose_sight_time: float = 0.75
@export var hide_spot_search_time: float = 3.2
@export var hide_check_min_incidents: int = 3
@export_range(0.0, 1.0, 0.05) var hide_check_bend_chance: float = 0.55
@export var hide_bend_telegraph_time: float = 0.65
@export var hide_peek_duration: float = 1.2
@export var hide_reach_depth: float = 0.95
@export var hide_grab_windup_time: float = 0.25
@export var hide_grab_active_time: float = 0.22
@export var hide_standup_time: float = 0.50

@export_group("Legacy Catch (Fallback)")
@export var catch_duration: float = 1.8
@export var catch_cooldown: float = 1.2

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var billboard: ChefBillboard = $ChefBillboard
@onready var catch_area: Area3D = $CatchArea
@onready var vision_raycast: RayCast3D = $VisionRayCast
@onready var grab_line_ray: RayCast3D = $GrabLineRay
@onready var sensor_pivot: Node3D = $SensorPivot
@onready var front_obstacle_ray_low: RayCast3D = $SensorPivot/FrontObstacleRayLow
@onready var front_obstacle_ray_high: RayCast3D = $SensorPivot/FrontObstacleRayHigh
@onready var hide_zone_front_ray: RayCast3D = $SensorPivot/HideZoneFrontRay
@onready var hide_zone_check_area: Area3D = $SensorPivot/HideZoneCheckArea
@onready var alert_indicator: Label3D = $AlertIndicator

var current_state: AIState = AIState.PATROL
var current_grab_phase: GrabPhase = GrabPhase.WINDUP
var current_hide_phase: HideCheckPhase = HideCheckPhase.TELEGRAPH
var stopped_at_edge: bool = false
var stopped_at_hide_edge: bool = false
var is_stuck: bool = false
var actual_horizontal_speed: float = 0.0
var is_peeking_low: bool = false
var saw_mouse_enter_hide: bool = false
var forced_hide_bend_roll: float = -1.0

var _mouse: MouseController = null
var _suspicion: ChefSuspicion = null
var _current_wp_idx: int = 0
var _pause_timer: float = 0.0
var _player_in_catch_area: bool = false

var _investigate_target: Vector3 = Vector3.ZERO
var _investigate_timer: float = 0.0
var _arrived_at_investigate: bool = false
var _last_chase_target: Vector3 = Vector3.ZERO
var _lose_sight_timer: float = 0.0
var _search_target: Vector3 = Vector3.ZERO
var _search_timer: float = 0.0
var _arrived_at_search: bool = false

var _grab_timer: float = 0.0
var _grab_locked_facing: float = 0.0
var _grab_hit_resolved: bool = false
var _hide_phase_timer: float = 0.0
var _hide_check_rolled: bool = false
var _hide_target_pos: Vector3 = Vector3.ZERO
var _hold_timer: float = 0.0
var _stun_timer: float = 0.0
var _alert_flash_mode: String = ""

var _stuck_anchor_pos: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0


func _ready() -> void:
	for ray in [vision_raycast, grab_line_ray, front_obstacle_ray_low, front_obstacle_ray_high]:
		if ray:
			ray.add_exception(self)
	if catch_area:
		catch_area.body_entered.connect(_on_catch_area_body_entered)
		catch_area.body_exited.connect(_on_catch_area_body_exited)
	_stuck_anchor_pos = global_position
	_sync_alert_indicator(0.0)


func bind_references(mouse: MouseController, suspicion: ChefSuspicion) -> void:
	_mouse = mouse
	_suspicion = suspicion
	if _suspicion:
		_suspicion.bind_chef(self)
		if not _suspicion.suspicion_changed.is_connected(_on_suspicion_changed):
			_suspicion.suspicion_changed.connect(_on_suspicion_changed)
		if not _suspicion.mouse_detected.is_connected(_on_mouse_detected):
			_suspicion.mouse_detected.connect(_on_mouse_detected)
		if not _suspicion.sound_heard.is_connected(_on_sound_heard):
			_suspicion.sound_heard.connect(_on_sound_heard)
		_sync_alert_indicator(_suspicion.suspicion)
	transition_to(AIState.PATROL)


func get_state_name(state: AIState = current_state) -> String:
	match state:
		AIState.PATROL: return "PATROL"
		AIState.INVESTIGATE: return "INVESTIGATE"
		AIState.CHASE: return "CHASE"
		AIState.SEARCH: return "SEARCH"
		AIState.GRAB_ATTEMPT: return "GRAB_ATTEMPT"
		AIState.CHECK_HIDESPOT: return "CHECK_HIDESPOT"
		AIState.HOLDING_PLAYER: return "HOLDING_PLAYER"
		AIState.STUNNED: return "STUNNED"
	return "UNKNOWN"


func transition_to(new_state: AIState) -> void:
	var changed := current_state != new_state
	current_state = new_state
	set_low_vision_mode(false)
	set_alert_flash("", 0.0)
	if billboard:
		billboard.set_posture_pose("NORMAL")
		billboard.set_crushing(false)

	match new_state:
		AIState.PATROL:
			_pause_timer = 0.0
			_hide_check_rolled = false
		AIState.INVESTIGATE:
			_arrived_at_investigate = false
			_investigate_timer = 0.0
			_hide_check_rolled = false
			if _suspicion and _suspicion.has_investigation_target():
				_investigate_target = _suspicion.get_investigation_target()
			elif _mouse:
				_investigate_target = _mouse.global_position
		AIState.CHASE:
			_lose_sight_timer = 0.0
			_hide_check_rolled = false
			if _mouse:
				_last_chase_target = _mouse.global_position
			elif _suspicion and _suspicion.has_last_known_player:
				_last_chase_target = _suspicion.last_known_player_position
		AIState.SEARCH:
			_arrived_at_search = false
			_search_timer = 0.0
			_hide_check_rolled = false
			if _suspicion and _suspicion.has_last_known_player:
				_search_target = _suspicion.last_known_player_position
			else:
				_search_target = _last_chase_target
		AIState.GRAB_ATTEMPT:
			current_grab_phase = GrabPhase.WINDUP
			_grab_timer = 0.0
			_grab_hit_resolved = false
			if _mouse:
				_grab_locked_facing = get_facing_to_position(_mouse.global_position)
				_set_facing_angle(_grab_locked_facing)
			if billboard:
				billboard.set_posture_pose("WINDUP")
		AIState.CHECK_HIDESPOT:
			current_hide_phase = HideCheckPhase.TELEGRAPH
			_hide_phase_timer = 0.0
			if _mouse:
				_hide_target_pos = _mouse.global_position
			elif _suspicion and _suspicion.has_investigation_target():
				_hide_target_pos = _suspicion.get_investigation_target()
			if billboard:
				billboard.set_posture_pose("HIDE_TELEGRAPH")
		AIState.HOLDING_PLAYER:
			_hold_timer = 0.0
			if billboard:
				billboard.set_anim_state(ChefBillboard.AnimState.HOLD_UP)
				billboard.set_posture_pose("HOLD_SHAKE")
		AIState.STUNNED:
			_stun_timer = 0.0
			if billboard:
				billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
				billboard.set_posture_pose("STUNNED")

	if changed:
		ai_state_changed.emit(get_state_name(current_state))


func _physics_process(delta: float) -> void:
	_sync_sensor_pivot()
	evaluate_vision(delta)
	tick_ai(delta)


func tick_ai(delta: float) -> void:
	_sync_sensor_pivot()
	match current_state:
		AIState.PATROL:
			_process_patrol(delta)
		AIState.INVESTIGATE:
			_process_investigate(delta)
		AIState.CHASE:
			_process_chase(delta)
		AIState.SEARCH:
			_process_search(delta)
		AIState.GRAB_ATTEMPT:
			_process_grab_attempt(delta)
		AIState.CHECK_HIDESPOT:
			_process_check_hidespot(delta)
		AIState.HOLDING_PLAYER:
			_process_holding_player(delta)
		AIState.STUNNED:
			_process_stunned(delta)


func _sync_sensor_pivot() -> void:
	if sensor_pivot and billboard:
		sensor_pivot.rotation.y = billboard.facing_angle_rad


func _set_facing_angle(angle_rad: float) -> void:
	if billboard:
		billboard.facing_angle_rad = angle_rad
	if sensor_pivot:
		sensor_pivot.rotation.y = angle_rad


func get_facing_to_position(world_pos: Vector3) -> float:
	var dir := Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z)
	if dir.length_squared() > 0.0004:
		return atan2(dir.x, dir.y)
	return billboard.facing_angle_rad if billboard else 0.0


func _face_position_xz(world_pos: Vector3, delta: float) -> void:
	var target_ang := get_facing_to_position(world_pos)
	if billboard:
		_set_facing_angle(lerp_angle(billboard.facing_angle_rad, target_ang, minf(turn_speed * delta, 1.0)))


func set_low_vision_mode(low: bool) -> void:
	is_peeking_low = low
	if vision_raycast:
		vision_raycast.position.y = bend_eye_y if low else standing_eye_y


func evaluate_vision(delta: float) -> bool:
	if _mouse == null or _suspicion == null:
		return false

	var mouse_in_hide := _mouse.is_hidden_in_hide_zone()
	if mouse_in_hide and not is_peeking_low and not saw_mouse_enter_hide:
		if _suspicion.is_player_in_sight:
			_suspicion.set_player_in_sight(false, _mouse.global_position)
		return false

	var mouse_center := _mouse.get_body_center_global_position()
	var to_mouse := mouse_center - global_position
	var dist := to_mouse.length()
	var dist_xz := Vector2(to_mouse.x, to_mouse.z).length()

	var in_frustum := dist <= vision_range and to_mouse.y >= -0.25 and to_mouse.y <= 3.4
	if in_frustum and dist_xz > 0.35:
		var ang := billboard.facing_angle_rad if billboard else 0.0
		var forward_xz := Vector3(sin(ang), 0.0, cos(ang))
		var to_mouse_xz := Vector3(to_mouse.x, 0.0, to_mouse.z)
		if to_mouse_xz.length_squared() > 0.0001:
			var angle_deg := rad_to_deg(forward_xz.angle_to(to_mouse_xz.normalized()))
			if angle_deg > vision_fov_deg * 0.5:
				in_frustum = false

	var can_see := false
	if in_frustum and vision_raycast != null:
		vision_raycast.target_position = vision_raycast.to_local(mouse_center)
		vision_raycast.force_raycast_update()
		if vision_raycast.is_colliding() and vision_raycast.get_collider() == _mouse:
			can_see = true

	if can_see:
		if not mouse_in_hide:
			saw_mouse_enter_hide = true
		_suspicion.apply_vision_suspicion(delta, dist, _mouse.current_zone_multiplier, _mouse.global_position)
		return true

	if mouse_in_hide and not is_peeking_low:
		saw_mouse_enter_hide = false
	elif not mouse_in_hide:
		saw_mouse_enter_hide = false

	if _suspicion.is_player_in_sight:
		_suspicion.set_player_in_sight(false, _mouse.global_position)
	return false


func evaluate_low_hide_vision(max_reach_depth: float) -> Dictionary:
	var result := {"seen": false, "in_reach": false, "depth": 999.0}
	if _mouse == null or vision_raycast == null:
		return result

	var mouse_center := _mouse.get_body_center_global_position()
	var to_mouse := mouse_center - global_position
	var dist_xz := Vector2(to_mouse.x, to_mouse.z).length()
	if to_mouse.length() > vision_range:
		return result

	var ang := billboard.facing_angle_rad if billboard else 0.0
	var forward_xz := Vector3(sin(ang), 0.0, cos(ang))
	if dist_xz > 0.25:
		var angle_deg := rad_to_deg(forward_xz.angle_to(Vector3(to_mouse.x, 0.0, to_mouse.z).normalized()))
		if angle_deg > vision_fov_deg * 0.5:
			return result

	vision_raycast.position.y = bend_eye_y
	vision_raycast.target_position = vision_raycast.to_local(mouse_center)
	vision_raycast.force_raycast_update()
	if vision_raycast.is_colliding() and vision_raycast.get_collider() == _mouse:
		var front_edge := global_position + forward_xz * 0.45
		var depth_from_edge := Vector2(_mouse.global_position.x - front_edge.x, _mouse.global_position.z - front_edge.z).length()
		result["seen"] = true
		result["depth"] = depth_from_edge
		result["in_reach"] = depth_from_edge <= max_reach_depth
	return result


func is_front_obstacle_blocked() -> bool:
	var blocked := false
	if front_obstacle_ray_low:
		front_obstacle_ray_low.force_raycast_update()
		blocked = blocked or front_obstacle_ray_low.is_colliding()
	if front_obstacle_ray_high:
		front_obstacle_ray_high.force_raycast_update()
		blocked = blocked or front_obstacle_ray_high.is_colliding()
	return blocked


func is_at_hide_zone_edge() -> bool:
	if hide_zone_front_ray:
		hide_zone_front_ray.force_raycast_update()
		if hide_zone_front_ray.is_colliding():
			return true
	if hide_zone_check_area and not hide_zone_check_area.get_overlapping_areas().is_empty():
		return true
	return false


func resolve_reachable_target(raw_target: Vector3) -> Dictionary:
	var is_high := raw_target.y > high_target_y_threshold
	var is_hide := false
	if _mouse != null and _mouse.is_hidden_in_hide_zone():
		var d_mouse := Vector2(_mouse.global_position.x - raw_target.x, _mouse.global_position.z - raw_target.z).length()
		if d_mouse <= 1.25:
			is_hide = true

	var reachable := Vector3(raw_target.x, 0.0, raw_target.z)
	var projected_unreachable := false
	var world := get_world_3d()
	if world != null and world.navigation_map.is_valid():
		var regions := NavigationServer3D.map_get_regions(world.navigation_map)
		if not regions.is_empty():
			var closest := NavigationServer3D.map_get_closest_point(world.navigation_map, raw_target)
			if closest != Vector3.ZERO or raw_target.length_squared() < 1.0:
				var proj_xz := Vector2(closest.x - raw_target.x, closest.z - raw_target.z).length()
				if proj_xz > 0.35 or absf(closest.y - raw_target.y) > 0.55:
					projected_unreachable = true
				reachable = closest

	return {
		"target": reachable,
		"is_high": is_high,
		"is_hide": is_hide,
		"is_unreachable": is_high or is_hide or projected_unreachable,
	}


func move_toward_target(target_pos: Vector3, speed: float, delta: float, anim_when_moving: ChefBillboard.AnimState, check_edges: bool = false) -> float:
	stopped_at_edge = false
	stopped_at_hide_edge = false
	is_stuck = false

	if not is_on_floor():
		velocity.y -= 12.0 * delta
	else:
		velocity.y = 0.0

	var reach := resolve_reachable_target(target_pos)
	var effective_target: Vector3 = reach["target"]
	var dist_to_reachable := Vector2(effective_target.x - global_position.x, effective_target.z - global_position.z).length()
	var dist_to_raw := Vector2(target_pos.x - global_position.x, target_pos.z - global_position.z).length()

	var hide_edge_hit := is_at_hide_zone_edge()
	var front_blocked := is_front_obstacle_blocked()

	if check_edges:
		var nav_finished := false
		if nav_agent != null:
			nav_agent.target_position = effective_target
			var path := nav_agent.get_current_navigation_path()
			if path.size() >= 2 and nav_agent.is_navigation_finished():
				nav_finished = true

		var reach_stop: bool = (bool(reach["is_unreachable"]) and dist_to_reachable <= edge_stop_distance) or nav_finished
		var obstacle_edge_stop: bool = (bool(reach["is_high"]) or bool(reach["is_hide"])) and (front_blocked or hide_edge_hit)
		if reach_stop or obstacle_edge_stop:
			velocity.x = 0.0
			velocity.z = 0.0
			actual_horizontal_speed = 0.0
			stopped_at_edge = true
			stopped_at_hide_edge = hide_edge_hit or bool(reach["is_hide"])
			_reset_stuck_tracker()
			_face_position_xz(target_pos, delta)
			billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
			move_and_slide()
			return dist_to_raw

	var steer_target := effective_target
	if nav_agent != null:
		nav_agent.target_position = effective_target
		var next_pt := nav_agent.get_next_path_position()
		var path := nav_agent.get_current_navigation_path()
		if path.size() >= 2:
			var next_delta := Vector2(next_pt.x - global_position.x, next_pt.z - global_position.z)
			if next_delta.length() > 0.05:
				steer_target = next_pt

	var to_steer := Vector2(steer_target.x - global_position.x, steer_target.z - global_position.z)
	if to_steer.length() > 0.02:
		var dir_xz := to_steer.normalized()
		velocity.x = dir_xz.x * speed
		velocity.z = dir_xz.y * speed
		_set_facing_angle(lerp_angle(billboard.facing_angle_rad, atan2(dir_xz.x, dir_xz.y), minf(turn_speed * delta, 1.0)))
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	var pos_before := global_position
	move_and_slide()
	var moved_xz := Vector2(global_position.x - pos_before.x, global_position.z - pos_before.z).length()
	actual_horizontal_speed = Vector2(velocity.x, velocity.z).length()
	if moved_xz < 0.0005:
		actual_horizontal_speed = 0.0

	if check_edges and to_steer.length() > 0.2:
		var progress_from_anchor := Vector2(global_position.x - _stuck_anchor_pos.x, global_position.z - _stuck_anchor_pos.z).length()
		if progress_from_anchor < stuck_distance_threshold:
			_stuck_timer += delta
			if _stuck_timer >= stuck_time_threshold:
				is_stuck = true
				stopped_at_edge = true
				stopped_at_hide_edge = hide_edge_hit or bool(reach["is_hide"])
				velocity.x = 0.0
				velocity.z = 0.0
				actual_horizontal_speed = 0.0
				_face_position_xz(target_pos, delta)
		else:
			_reset_stuck_tracker()
	else:
		_reset_stuck_tracker()

	if actual_horizontal_speed < min_walk_anim_speed:
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
	else:
		billboard.set_anim_state(anim_when_moving)

	return Vector2(target_pos.x - global_position.x, target_pos.z - global_position.z).length()


func stop_moving(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	else:
		velocity.y = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	actual_horizontal_speed = 0.0
	_reset_stuck_tracker()
	billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
	move_and_slide()


func _reset_stuck_tracker() -> void:
	_stuck_anchor_pos = global_position
	_stuck_timer = 0.0


func _process_patrol(delta: float) -> void:
	if _suspicion and _suspicion.suspicion >= 100.0:
		transition_to(AIState.CHASE)
		return
	if _suspicion and _suspicion.suspicion >= _suspicion.suspicious_threshold:
		transition_to(AIState.INVESTIGATE)
		return

	if patrol_points.is_empty():
		stop_moving(delta)
		return

	if _pause_timer > 0.0:
		_pause_timer -= delta
		stop_moving(delta)
		return

	var target := patrol_points[_current_wp_idx]
	var to_target := target - global_position
	to_target.y = 0.0

	if to_target.length() <= waypoint_tolerance:
		_current_wp_idx = (_current_wp_idx + 1) % patrol_points.size()
		_pause_timer = pause_at_waypoint
		stop_moving(delta)
	else:
		var dist := move_toward_target(target, walk_speed, delta, ChefBillboard.AnimState.WALK, false)
		if dist <= waypoint_tolerance:
			_current_wp_idx = (_current_wp_idx + 1) % patrol_points.size()
			_pause_timer = pause_at_waypoint
			stop_moving(delta)


func _process_investigate(delta: float) -> void:
	if _suspicion and _suspicion.suspicion >= 100.0:
		transition_to(AIState.CHASE)
		return

	if _suspicion and _suspicion.is_player_in_sight and _mouse != null:
		_investigate_target = _mouse.global_position
		_arrived_at_investigate = false
		_investigate_timer = 0.0

	var move_speed := alert_investigate_speed if (_suspicion and _suspicion.suspicion >= _suspicion.alert_threshold) else investigate_speed

	if not _arrived_at_investigate:
		var dist := move_toward_target(_investigate_target, move_speed, delta, ChefBillboard.AnimState.WALK, true)
		if dist <= waypoint_tolerance + 0.3 or stopped_at_edge or is_stuck:
			_arrived_at_investigate = true
			_investigate_timer = 0.0
			stop_moving(delta)
	else:
		stop_moving(delta)
		_face_position_xz(_investigate_target, delta)
		var at_hide := _is_near_hide_spot(_investigate_target)
		if at_hide and not _hide_check_rolled:
			_hide_check_rolled = true
			if _should_trigger_hide_check():
				_hide_target_pos = _investigate_target
				transition_to(AIState.CHECK_HIDESPOT)
				return

		var dur := hide_spot_search_time if at_hide else investigate_duration
		_investigate_timer += delta
		if _investigate_timer >= dur:
			if _suspicion:
				_suspicion.cool_down_to_patrol()
				_suspicion.clear_investigation_targets()
			transition_to(AIState.PATROL)


func _process_chase(delta: float) -> void:
	if _mouse != null and _suspicion != null and _suspicion.is_player_in_sight:
		_last_chase_target = _mouse.global_position
		_lose_sight_timer = 0.0
	else:
		_lose_sight_timer += delta

	if _can_trigger_grab():
		transition_to(AIState.GRAB_ATTEMPT)
		return

	move_toward_target(_last_chase_target, run_speed, delta, ChefBillboard.AnimState.RUN, true)

	var max_lose_time := hide_lose_sight_time if (_mouse != null and _mouse.is_hidden_in_hide_zone()) else lose_sight_time
	if _lose_sight_timer >= max_lose_time:
		if _suspicion:
			_suspicion.notify_lost_sight(85.0)
		transition_to(AIState.SEARCH)


func _process_search(delta: float) -> void:
	if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
		transition_to(AIState.CHASE)
		return

	if not _arrived_at_search:
		var dist := move_toward_target(_search_target, search_speed, delta, ChefBillboard.AnimState.WALK, true)
		if dist <= waypoint_tolerance + 0.3 or stopped_at_edge or is_stuck:
			_arrived_at_search = true
			_search_timer = 0.0
			stop_moving(delta)
	else:
		stop_moving(delta)
		_face_position_xz(_search_target, delta)
		var at_hide := _is_near_hide_spot(_search_target)
		if at_hide and not _hide_check_rolled:
			_hide_check_rolled = true
			if _should_trigger_hide_check():
				_hide_target_pos = _search_target
				transition_to(AIState.CHECK_HIDESPOT)
				return

		var dur := hide_spot_search_time if at_hide else search_duration
		_search_timer += delta
		if _search_timer >= dur:
			if _suspicion:
				_suspicion.cool_down_to_patrol()
				_suspicion.clear_investigation_targets()
			transition_to(AIState.PATROL)


func _process_grab_attempt(delta: float) -> void:
	stop_moving(delta)
	_grab_timer += delta
	var lunge_dir := Vector3(sin(_grab_locked_facing), 0.0, cos(_grab_locked_facing))

	match current_grab_phase:
		GrabPhase.WINDUP:
			_set_facing_angle(lerp_angle(billboard.facing_angle_rad, _grab_locked_facing, minf(16.0 * delta, 1.0)))
			billboard.set_posture_pose("WINDUP")
			set_alert_flash("GRAB_WINDUP", _grab_timer)
			if _grab_timer >= grab_windup_time:
				current_grab_phase = GrabPhase.ACTIVE
				_grab_timer = 0.0
				_set_facing_angle(_grab_locked_facing)
				billboard.set_posture_pose("BEND_GRAB", lunge_dir)
		GrabPhase.ACTIVE:
			billboard.set_posture_pose("BEND_GRAB", lunge_dir)
			set_alert_flash("GRAB_WINDUP", _grab_timer)
			if not _grab_hit_resolved and check_catch_hitbox(false):
				_grab_hit_resolved = true
				_trigger_grab_hit()
				return
			if _grab_timer >= grab_active_time:
				set_alert_flash("", 0.0)
				billboard.set_posture_pose("NORMAL")
				current_grab_phase = GrabPhase.RECOVERY
				_grab_timer = 0.0
		GrabPhase.RECOVERY:
			billboard.set_posture_pose("NORMAL")
			if _grab_timer >= grab_recovery_time:
				if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
					transition_to(AIState.CHASE)
				else:
					if _suspicion:
						_suspicion.notify_lost_sight(85.0)
					transition_to(AIState.SEARCH)


func _process_check_hidespot(delta: float) -> void:
	stop_moving(delta)
	_face_position_xz(_hide_target_pos, delta)
	_hide_phase_timer += delta
	var ang := billboard.facing_angle_rad if billboard else 0.0
	var lunge_dir := Vector3(sin(ang), 0.0, cos(ang))

	match current_hide_phase:
		HideCheckPhase.TELEGRAPH:
			billboard.set_posture_pose("HIDE_TELEGRAPH")
			set_alert_flash("HIDE_TELEGRAPH", _hide_phase_timer)
			if _hide_phase_timer >= hide_bend_telegraph_time:
				current_hide_phase = HideCheckPhase.PEEK
				_hide_phase_timer = 0.0
				set_low_vision_mode(true)
				billboard.set_posture_pose("HIDE_PEEK")
		HideCheckPhase.PEEK:
			billboard.set_posture_pose("HIDE_PEEK")
			set_alert_flash("HIDE_TELEGRAPH", _hide_phase_timer)
			var peek_res := evaluate_low_hide_vision(hide_reach_depth)
			if bool(peek_res["seen"]) and bool(peek_res["in_reach"]):
				current_hide_phase = HideCheckPhase.GRAB_WINDUP
				_hide_phase_timer = 0.0
				return
			if _hide_phase_timer >= hide_peek_duration:
				current_hide_phase = HideCheckPhase.STANDUP
				_hide_phase_timer = 0.0
				set_low_vision_mode(false)
				set_alert_flash("", 0.0)
				billboard.set_posture_pose("NORMAL")
		HideCheckPhase.GRAB_WINDUP:
			billboard.set_posture_pose("HIDE_PEEK")
			set_alert_flash("GRAB_WINDUP", _hide_phase_timer)
			if _hide_phase_timer >= hide_grab_windup_time:
				current_hide_phase = HideCheckPhase.GRAB_ACTIVE
				_hide_phase_timer = 0.0
				billboard.set_posture_pose("HIDE_GRAB", lunge_dir)
		HideCheckPhase.GRAB_ACTIVE:
			billboard.set_posture_pose("HIDE_GRAB", lunge_dir)
			set_alert_flash("GRAB_WINDUP", _hide_phase_timer)
			if check_catch_hitbox(true, hide_reach_depth):
				_trigger_grab_hit()
				return
			if _hide_phase_timer >= hide_grab_active_time:
				set_low_vision_mode(false)
				set_alert_flash("", 0.0)
				billboard.set_posture_pose("NORMAL")
				current_hide_phase = HideCheckPhase.STANDUP
				_hide_phase_timer = 0.0
		HideCheckPhase.STANDUP:
			billboard.set_posture_pose("NORMAL")
			if _hide_phase_timer >= hide_standup_time:
				if _suspicion:
					_suspicion.cool_down_to_patrol()
					_suspicion.clear_investigation_targets()
				transition_to(AIState.PATROL)


func _process_holding_player(delta: float) -> void:
	velocity = Vector3.ZERO
	actual_horizontal_speed = 0.0
	_hold_timer += delta
	billboard.set_anim_state(ChefBillboard.AnimState.HOLD_UP)
	billboard.set_posture_pose("HOLD_SHAKE")
	set_alert_flash("HOLDING", _hold_timer)
	if is_instance_valid(_mouse) and _mouse.is_struggling:
		_mouse.update_caught_position(get_raised_hand_world_pos())


func _process_stunned(delta: float) -> void:
	stop_moving(delta)
	_stun_timer += delta
	billboard.set_posture_pose("STUNNED")
	set_alert_flash("", 0.0)
	if _stun_timer >= chef_stun_duration:
		if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
			transition_to(AIState.CHASE)
		else:
			if _suspicion:
				_suspicion.notify_lost_sight(85.0)
			transition_to(AIState.SEARCH)


func check_catch_hitbox(use_hide_reach: bool = false, max_reach_depth: float = 0.95) -> bool:
	if _mouse == null or _mouse.escape_invuln_timer > 0.0 or _mouse.is_struggling:
		return false

	var in_catch := _player_in_catch_area
	if not in_catch and catch_area != null:
		var col := catch_area.get_node_or_null("CatchCollision") as CollisionShape3D
		var radius := 0.85
		var half_h := 0.6
		if col and col.shape is CylinderShape3D:
			var cyl := col.shape as CylinderShape3D
			radius = cyl.radius
			half_h = cyl.height * 0.5
		var m_pos := _mouse.get_body_center_global_position()
		var c_pos := catch_area.global_position + Vector3(0.0, 0.6, 0.0)
		var horiz := Vector2(m_pos.x - c_pos.x, m_pos.z - c_pos.z).length()
		if horiz <= radius + 0.12 and absf(m_pos.y - c_pos.y) <= half_h + 0.25:
			in_catch = true

	if use_hide_reach:
		var ang := billboard.facing_angle_rad if billboard else 0.0
		var fwd := Vector3(sin(ang), 0.0, cos(ang))
		var front_edge := global_position + fwd * 0.45
		var depth := Vector2(_mouse.global_position.x - front_edge.x, _mouse.global_position.z - front_edge.z).length()
		if depth > max_reach_depth:
			return false
		in_catch = true
	elif not in_catch:
		return false

	if grab_line_ray:
		grab_line_ray.position.y = 0.30 if use_hide_reach else 1.4
		var aim := _mouse.get_body_center_global_position()
		grab_line_ray.target_position = grab_line_ray.to_local(aim)
		grab_line_ray.force_raycast_update()
		if grab_line_ray.is_colliding() and grab_line_ray.get_collider() != _mouse:
			return false

	return true


func _trigger_grab_hit() -> void:
	if _mouse == null or _mouse.escape_invuln_timer > 0.0 or _mouse.is_struggling:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("start_struggle"):
		if gm.start_struggle():
			transition_to(AIState.HOLDING_PLAYER)
			_mouse.begin_struggle(self, get_raised_hand_world_pos(), int(gm.get("grab_count_in_run")))
			mouse_caught_started.emit()


func pulse_hold_shake() -> void:
	if billboard:
		billboard.pulse_hold_shake()


func enter_kill_crush() -> void:
	if billboard:
		billboard.set_crushing(true)


func on_player_escaped_grip() -> void:
	transition_to(AIState.STUNNED)
	mouse_caught_finished.emit()


func get_raised_hand_world_pos() -> Vector3:
	return _get_raised_hand_world_pos()


func _get_raised_hand_world_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return global_position + Vector3(-1.12, 2.55, 0.12)
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()
	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	# Align directly onto the cut wrist of the 3.28m-tall Chef's raised right arm
	return global_position - cam_right * 1.12 + Vector3(0.0, 2.55, 0.0) - cam_fwd * 0.12


func _can_trigger_grab() -> bool:
	if _mouse == null or _mouse.is_struggling or _mouse.escape_invuln_timer > 0.0:
		return false
	if _mouse.is_hidden_in_hide_zone():
		return false
	if _mouse.global_position.y > grab_max_height_diff:
		return false
	var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	if dist_xz > grab_trigger_distance:
		return false
	return (_suspicion != null and _suspicion.is_player_in_sight) or _player_in_catch_area


func _is_near_hide_spot(target_pos: Vector3) -> bool:
	if stopped_at_hide_edge or is_at_hide_zone_edge():
		return true
	if _mouse != null and _mouse.is_hidden_in_hide_zone():
		var d := Vector2(_mouse.global_position.x - target_pos.x, _mouse.global_position.z - target_pos.z).length()
		if d <= 1.6:
			return true
	return false


func _should_trigger_hide_check() -> bool:
	if _suspicion == null or _suspicion.suspicion_incident_count <= hide_check_min_incidents:
		return false
	var roll := forced_hide_bend_roll if forced_hide_bend_roll >= 0.0 else randf()
	return roll < hide_check_bend_chance


func set_alert_flash(mode: String, time_sec: float = 0.0) -> void:
	_alert_flash_mode = mode
	if alert_indicator == null:
		return
	if mode.is_empty():
		var susp_val := _suspicion.suspicion if _suspicion else 0.0
		_sync_alert_indicator(susp_val)
		return

	var pulse := sin(time_sec * 24.0) > 0.0
	if mode == "GRAB_WINDUP" or mode == "HOLDING":
		alert_indicator.text = "!"
		alert_indicator.modulate = Color(1.0, 0.1, 0.1, 1.0) if pulse else Color(1.0, 0.75, 0.25, 1.0)
	elif mode == "HIDE_TELEGRAPH":
		alert_indicator.text = "?!"
		alert_indicator.modulate = Color(1.0, 0.25, 0.15, 1.0) if pulse else Color(1.0, 0.65, 0.15, 1.0)


func _on_suspicion_changed(suspicion: float, _state_text: String) -> void:
	if _alert_flash_mode.is_empty():
		_sync_alert_indicator(suspicion)


func _sync_alert_indicator(suspicion: float) -> void:
	if alert_indicator == null:
		return
	var susp_thresh := _suspicion.suspicious_threshold if _suspicion else 30.0
	var alert_thresh := _suspicion.alert_threshold if _suspicion else 75.0

	if suspicion >= 100.0:
		alert_indicator.text = "!"
		alert_indicator.modulate = Color(1.0, 0.22, 0.22, 1.0)
	elif suspicion >= alert_thresh:
		alert_indicator.text = "?!"
		alert_indicator.modulate = Color(1.0, 0.55, 0.15, 1.0)
	elif suspicion >= susp_thresh:
		alert_indicator.text = "?"
		alert_indicator.modulate = Color(1.0, 0.9, 0.2, 1.0)
	else:
		alert_indicator.text = ""


func _on_mouse_detected() -> void:
	if current_state in [AIState.CHASE, AIState.GRAB_ATTEMPT, AIState.CHECK_HIDESPOT, AIState.HOLDING_PLAYER, AIState.STUNNED]:
		return
	transition_to(AIState.CHASE)


func _on_sound_heard(origin: Vector3, loudness: float, _source_tag: String) -> void:
	if current_state in [AIState.CHASE, AIState.GRAB_ATTEMPT, AIState.CHECK_HIDESPOT, AIState.HOLDING_PLAYER, AIState.STUNNED]:
		return
	if _suspicion == null:
		return
	if _suspicion.suspicion >= _suspicion.suspicious_threshold or loudness >= 3.0:
		_investigate_target = origin
		_arrived_at_investigate = false
		_investigate_timer = 0.0
		_hide_check_rolled = false
		if current_state != AIState.INVESTIGATE:
			transition_to(AIState.INVESTIGATE)


func _on_catch_area_body_entered(body: Node3D) -> void:
	if body == _mouse or body is MouseController:
		_player_in_catch_area = true


func _on_catch_area_body_exited(body: Node3D) -> void:
	if body == _mouse or body is MouseController:
		_player_in_catch_area = false
