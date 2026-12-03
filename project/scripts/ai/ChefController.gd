extends CharacterBody3D
class_name ChefController
## 3.28m Giant Chef AI preserving b4105a7 sprites/colliders/patrol with edge-stop, 3-phase grab, and HideZone checks.

enum AIState {
	PATROL,
	INVESTIGATE,
	CHASE,
	PREDICT_CHASE,
	CONFUSED,
	COOLDOWN_CURSE,
	TRAP_AMBUSH,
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
signal chase_fear_changed(intensity: float)
signal timetable_stop_changed(stop_name: String)
signal hunt_level_changed(level: int, total_chases: int)

@export_group("Manual Timetable (Chỉnh bằng tay trong Inspector)")
@export var use_manual_timetable: bool = true
@export var timetable: Array[ChefScheduleStop] = []

@export_group("Velocity Prediction, Confused & Cooldown Curse")
@export var prediction_lead_time: float = 0.75
@export var max_prediction_distance: float = 3.0
@export var predict_give_up_time: float = 10.0
@export var confused_duration: float = 3.4
@export var restroom_position: Vector3 = Vector3(7.4, 0.0, -2.1)
@export var cooldown_curse_duration: float = 4.5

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
@export var bend_eye_y: float = 0.15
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
@export var grab_trigger_distance: float = 1.95
@export var grab_max_height_diff: float = 1.15
@export var grab_windup_time: float = 0.24
@export var grab_active_time: float = 0.28
@export var grab_recovery_time: float = 0.48
@export var chef_stun_duration: float = 1.8

@export_group("Hide Spot & Incident Rule")
@export var hide_lose_sight_time: float = 0.75
@export var hide_spot_search_time: float = 3.2
@export var hide_check_min_incidents: int = 3
@export_range(0.0, 1.0, 0.05) var hide_check_bend_chance: float = 0.55
@export var hide_bend_telegraph_time: float = 0.55
@export var hide_peek_duration: float = 0.95
@export var hide_reach_depth: float = 1.55
@export var hide_grab_windup_time: float = 0.22
@export var hide_grab_active_time: float = 0.34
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

# Timetable, Velocity Prediction & Confused state
var _current_stop_idx: int = 0
var _last_seen_mouse_pos: Vector3 = Vector3.ZERO
var _last_seen_mouse_vel: Vector3 = Vector3.ZERO
var _predicted_target: Vector3 = Vector3.ZERO
var _predict_timer: float = 0.0
var _confused_timer: float = 0.0
var _confused_base_facing: float = 0.0
var _curse_timer: float = 0.0
var _arrived_at_restroom: bool = false
var _last_fear_intensity: float = -1.0
var _chase_skills: ChefChaseSkillTree = null
var _prediction_skills: ChefPredictionSkillTree = null
var _grid_pathfinder: ChefGridPathfinder = null
var _virtual_mouse: VirtualMouse = null
var _cached_2d_path: PackedVector3Array = PackedVector3Array()
var _cached_2d_path_idx: int = 0
var _path_recalc_timer: float = 0.0
var _last_path_goal: Vector3 = Vector3(9999, 0, 9999)
var _oop_states: Dictionary = {}
var _active_oop_state: ChefStateBase = null


func _ready() -> void:
	_init_default_timetable_if_empty()
	_init_oop_states()
	_grid_pathfinder = ChefGridPathfinder.new()
	_grid_pathfinder.name = "GridPathfinder2D"
	add_child(_grid_pathfinder)
	_grid_pathfinder.call_deferred("build_grid_when_ready", get_world_3d())
	_virtual_mouse = VirtualMouse.new()
	_virtual_mouse.name = "VirtualMouse"
	_virtual_mouse.top_level = true
	_virtual_mouse.max_simulation_seconds = predict_give_up_time
	add_child(_virtual_mouse)
	_chase_skills = get_node_or_null("ChaseSkillTree") as ChefChaseSkillTree
	if _chase_skills == null:
		_chase_skills = ChefChaseSkillTree.new()
		_chase_skills.name = "ChaseSkillTree"
		_chase_skills.base_run_speed = run_speed
		add_child(_chase_skills)
	_prediction_skills = get_node_or_null("PredictionSkillTree") as ChefPredictionSkillTree
	if _prediction_skills == null:
		_prediction_skills = ChefPredictionSkillTree.new()
		_prediction_skills.name = "PredictionSkillTree"
		_prediction_skills.base_prediction_lead_time = prediction_lead_time
		_prediction_skills.base_max_prediction_distance = max_prediction_distance
		_prediction_skills.base_give_up_time = predict_give_up_time
		add_child(_prediction_skills)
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
		AIState.PATROL: return "PATROL (Lịch trình)"
		AIState.INVESTIGATE: return "INVESTIGATE"
		AIState.CHASE: return "CHASE (Đuổi bắt!)"
		AIState.PREDICT_CHASE: return "PREDICT (Suy đoán vận tốc)"
		AIState.CONFUSED: return "CONFUSED (Khó hiểu ???)"
		AIState.COOLDOWN_CURSE: return "COOLDOWN (Rửa tay / Chửi rủa)"
		AIState.TRAP_AMBUSH: return "TRAP_AMBUSH (Canh me / Đặt bẫy)"
		AIState.SEARCH: return "SEARCH"
		AIState.GRAB_ATTEMPT: return "GRAB_ATTEMPT"
		AIState.CHECK_HIDESPOT: return "CHECK_HIDESPOT (Mò gầm)"
		AIState.HOLDING_PLAYER: return "HOLDING_PLAYER"
		AIState.STUNNED: return "STUNNED"
	return "UNKNOWN"


func transition_to(new_state: AIState) -> void:
	var prev_state := current_state
	var changed := prev_state != new_state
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
				_last_seen_mouse_pos = _mouse.global_position
				_last_seen_mouse_vel = Vector3(_mouse.velocity.x, 0.0, _mouse.velocity.z)
			elif _suspicion and _suspicion.has_last_known_player:
				_last_chase_target = _suspicion.last_known_player_position
				_last_seen_mouse_pos = _suspicion.last_known_player_position
				_last_seen_mouse_vel = Vector3.ZERO
		AIState.PREDICT_CHASE:
			_predict_timer = 0.0
			if _virtual_mouse != null:
				_virtual_mouse.max_simulation_seconds = get_effective_give_up_time()
				var entered_low := _mouse != null and _mouse.is_hidden_in_hide_zone()
				_virtual_mouse.detach_from_real_mouse(_last_seen_mouse_pos, _last_seen_mouse_vel, entered_low)
				_predicted_target = _virtual_mouse.global_position
			else:
				_predicted_target = _compute_predicted_position()
			_last_chase_target = _predicted_target
		AIState.CONFUSED:
			_confused_timer = 0.0
			_confused_base_facing = billboard.facing_angle_rad if billboard else 0.0
			if _virtual_mouse != null:
				_virtual_mouse.deactivate()
			set_alert_flash("CONFUSED", 0.0)
		AIState.COOLDOWN_CURSE:
			_curse_timer = 0.0
			_arrived_at_restroom = false
			if _suspicion:
				_suspicion.cool_down_to_patrol()
				_suspicion.clear_investigation_targets()
			set_alert_flash("CURSING", 0.0)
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

	if _active_oop_state != null and changed:
		_active_oop_state.exit(self)

	_active_oop_state = _oop_states.get(new_state, null)
	if _active_oop_state != null:
		_active_oop_state.enter(self)

	if changed:
		ai_state_changed.emit(get_state_name(current_state))


func _physics_process(delta: float) -> void:
	_sync_sensor_pivot()
	evaluate_vision(delta)
	tick_ai(delta)
	_update_chase_fear()


func tick_ai(delta: float) -> void:
	_sync_sensor_pivot()
	if _active_oop_state != null:
		_active_oop_state.physics_update(self, delta)
		return
	match current_state:
		AIState.INVESTIGATE:
			_process_investigate(delta)
		AIState.SEARCH:
			_process_search(delta)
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

	var max_vis_y := 0.45 if is_peeking_low else 3.4
	var in_frustum := dist <= vision_range and to_mouse.y >= -0.25 and to_mouse.y <= max_vis_y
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
	if _grid_pathfinder != null:
		var nearest_2d := _grid_pathfinder.get_nearest_walkable_world_pos(raw_target, world)
		var proj_xz := Vector2(nearest_2d.x - raw_target.x, nearest_2d.z - raw_target.z).length()
		if proj_xz > 0.35:
			projected_unreachable = true
		reachable = nearest_2d
	elif world != null and world.navigation_map.is_valid():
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
	# Primary: 2D A* shortest-path grid (finds shortest path around walls/desks/counters & through unlocked doors!)
	if _grid_pathfinder != null:
		_path_recalc_timer -= delta
		var goal_moved := Vector2(effective_target.x - _last_path_goal.x, effective_target.z - _last_path_goal.z).length() > 0.35
		if _path_recalc_timer <= 0.0 or goal_moved or _cached_2d_path.is_empty():
			_path_recalc_timer = 0.25
			_last_path_goal = effective_target
			_cached_2d_path = _grid_pathfinder.find_shortest_path(global_position, effective_target, get_world_3d())
			_cached_2d_path_idx = 1 if _cached_2d_path.size() > 1 else 0

		while _cached_2d_path_idx < _cached_2d_path.size() - 1:
			var wp := _cached_2d_path[_cached_2d_path_idx]
			if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() <= 0.38:
				_cached_2d_path_idx += 1
			else:
				break
		if _cached_2d_path_idx < _cached_2d_path.size():
			steer_target = _cached_2d_path[_cached_2d_path_idx]
	elif nav_agent != null:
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


func _init_default_timetable_if_empty() -> void:
	if not timetable.is_empty():
		return
	timetable = [
		ChefScheduleStop.create("Nấu bếp", Vector3(-1.2, 0.0, -2.4), 4.5, 180.0, ChefScheduleStop.Activity.COOK_STOVE),
		ChefScheduleStop.create("Kiểm tra đảo bếp", Vector3(3.1, 0.0, -1.8), 3.5, -90.0, ChefScheduleStop.Activity.STAND_IDLE),
		ChefScheduleStop.create("Đi ra cửa Phòng Sếp", Vector3(-0.1, 0.0, 3.4), 0.2, 0.0, ChefScheduleStop.Activity.STAND_IDLE),
		ChefScheduleStop.create("Ngồi vô bàn Phòng Sếp", Vector3(0.0, 0.0, 8.5), 5.5, 180.0, ChefScheduleStop.Activity.SIT_DESK),
		ChefScheduleStop.create("Ra khỏi Phòng Sếp", Vector3(-0.1, 0.0, 3.4), 0.2, 180.0, ChefScheduleStop.Activity.STAND_IDLE),
		ChefScheduleStop.create("Đi vệ sinh / Phòng Lao Công", Vector3(7.4, 0.0, -2.1), 4.5, 90.0, ChefScheduleStop.Activity.RESTROOM),
	]


func _process_patrol(delta: float) -> void:
	if _suspicion and _suspicion.suspicion >= 100.0:
		transition_to(AIState.CHASE)
		return
	if _suspicion and _suspicion.suspicion >= _suspicion.suspicious_threshold:
		transition_to(AIState.INVESTIGATE)
		return

	if use_manual_timetable and not timetable.is_empty():
		var stop := timetable[_current_stop_idx % timetable.size()]
		if stop == null:
			_current_stop_idx = (_current_stop_idx + 1) % timetable.size()
			return
		if _pause_timer > 0.0:
			_pause_timer -= delta
			stop_moving(delta)
			_set_facing_angle(lerp_angle(billboard.facing_angle_rad, deg_to_rad(stop.facing_angle_deg), minf(turn_speed * delta, 1.0)))
			return

		var dist_stop := move_toward_target(stop.target_position, walk_speed, delta, ChefBillboard.AnimState.WALK, false)
		if dist_stop <= waypoint_tolerance + 0.15:
			timetable_stop_changed.emit(stop.stop_name)
			_pause_timer = maxf(stop.stay_duration, 0.0)
			_current_stop_idx = (_current_stop_idx + 1) % timetable.size()
			stop_moving(delta)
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


func get_effective_run_speed() -> float:
	return _chase_skills.get_chase_speed() if _chase_skills else run_speed


func get_effective_give_up_time() -> float:
	return _prediction_skills.get_give_up_time() if _prediction_skills else predict_give_up_time


func _process_chase(delta: float) -> void:
	if _mouse != null and _suspicion != null and _suspicion.is_player_in_sight:
		# Real mouse is in sight -> VirtualMouse and RealMouse are ONE!
		if _virtual_mouse != null:
			_virtual_mouse.sync_with_real_mouse(_mouse)
		_last_chase_target = _mouse.global_position
		_last_seen_mouse_pos = _mouse.global_position
		_last_seen_mouse_vel = Vector3(_mouse.velocity.x, 0.0, _mouse.velocity.z)
		_lose_sight_timer = 0.0
	else:
		_lose_sight_timer += delta

	if _can_trigger_grab():
		transition_to(AIState.GRAB_ATTEMPT)
		return

	# Chef always chases VirtualMouse (which equals RealMouse while visible!)
	var chase_goal := _virtual_mouse.global_position if (_virtual_mouse != null and _virtual_mouse.is_active) else _last_chase_target
	move_toward_target(chase_goal, get_effective_run_speed(), delta, ChefBillboard.AnimState.RUN, true)

	# If mouse ducks under a low unreachable spot (height/hide zone) while being chased, VirtualMouse detaches into PREDICT_CHASE
	if _mouse != null and _mouse.is_hidden_in_hide_zone() and _lose_sight_timer >= 0.12:
		_last_seen_mouse_pos = _mouse.global_position
		transition_to(AIState.PREDICT_CHASE)
		return

	# As soon as line-of-sight from Chef's head to Mouse is blocked by an obstacle, detach VirtualMouse!
	if _lose_sight_timer >= 0.25:
		transition_to(AIState.PREDICT_CHASE)


func _compute_predicted_position() -> Vector3:
	if _prediction_skills:
		return _prediction_skills.predict_target(_last_seen_mouse_pos, _last_seen_mouse_vel, get_world_3d().direct_space_state)
	return _last_seen_mouse_pos


func _has_clear_los_to_point(world_point: Vector3) -> bool:
	if vision_raycast == null:
		return false
	var target := Vector3(world_point.x, 0.25, world_point.z)
	vision_raycast.position.y = standing_eye_y
	vision_raycast.target_position = vision_raycast.to_local(target)
	vision_raycast.force_raycast_update()
	if not vision_raycast.is_colliding():
		return true
	var hit_dist := vision_raycast.global_position.distance_to(vision_raycast.get_collision_point())
	var target_dist := vision_raycast.global_position.distance_to(target)
	return hit_dist >= target_dist - 0.35


func _process_predict_chase(delta: float) -> void:
	# Regained direct sight of the REAL mouse -> merge VirtualMouse back & resume CHASE!
	if _suspicion and _suspicion.is_player_in_sight:
		if _virtual_mouse != null and _mouse != null:
			_virtual_mouse.sync_with_real_mouse(_mouse)
		transition_to(AIState.CHASE)
		return

	if _can_trigger_grab():
		transition_to(AIState.GRAB_ATTEMPT)
		return

	_predict_timer += delta

	# Advance the detached VirtualMouse in a straight line along the last (vx, vz) velocity for up to 10s!
	if _virtual_mouse != null and _virtual_mouse.is_active:
		_virtual_mouse.step_simulation(delta, get_world_3d())
		_predicted_target = _virtual_mouse.global_position

	var dist := move_toward_target(_predicted_target, get_effective_run_speed() * 0.94, delta, ChefBillboard.AnimState.RUN, true)

	var reached_or_blocked := dist <= waypoint_tolerance + 0.55 or stopped_at_edge or is_stuck
	var sees_virtual_mouse_empty := _predict_timer >= 0.55 and dist <= vision_range * 0.75 and _has_clear_los_to_point(_predicted_target)

	if reached_or_blocked or sees_virtual_mouse_empty:
		# If the VirtualMouse went into a low hide spot -> crouch & grope for it under the cabinet!
		var vm_in_low := _virtual_mouse != null and _virtual_mouse.went_into_low_gap
		if (vm_in_low or _is_near_hide_spot(_predicted_target) or stopped_at_hide_edge) and dist <= 2.4:
			_hide_target_pos = _predicted_target
			transition_to(AIState.CHECK_HIDESPOT)
			return
		# Chef saw the VirtualMouse's spot clearly and confirmed the real mouse isn't there -> CONFUSED (???)!
		transition_to(AIState.CONFUSED)
		return

	if (_virtual_mouse != null and _virtual_mouse.is_expired()) or _predict_timer >= get_effective_give_up_time():
		transition_to(AIState.CONFUSED)


func _process_confused(delta: float) -> void:
	stop_moving(delta)
	_confused_timer += delta
	set_alert_flash("CONFUSED", _confused_timer)

	# Look left and right in confusion
	var look_offset := sin(_confused_timer * 3.4) * 0.95
	_set_facing_angle(lerp_angle(billboard.facing_angle_rad, _confused_base_facing + look_offset, minf(6.0 * delta, 1.0)))

	# If mouse pops into view while Chef is confused -> instant CHASE!
	if _suspicion and _suspicion.is_player_in_sight:
		transition_to(AIState.CHASE)
		return

	if _confused_timer >= confused_duration:
		if _prediction_skills:
			_prediction_skills.record_missed_catch()
			if _prediction_skills.should_enter_trap_ambush():
				transition_to(AIState.TRAP_AMBUSH)
				return
		# Searched too long & couldn't find the mouse -> storm off to restroom, wash hands & curse!
		transition_to(AIState.COOLDOWN_CURSE)


func _process_cooldown_curse(delta: float) -> void:
	# If Chef bumps straight into the mouse on his way to the restroom -> back to CHASE!
	if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
		transition_to(AIState.CHASE)
		return

	_curse_timer += delta
	set_alert_flash("CURSING", _curse_timer)

	if not _arrived_at_restroom:
		var dist := move_toward_target(restroom_position, walk_speed * 1.1, delta, ChefBillboard.AnimState.WALK, false)
		if dist <= waypoint_tolerance + 0.35 or is_stuck:
			_arrived_at_restroom = true
			_curse_timer = 0.0
			stop_moving(delta)
	else:
		stop_moving(delta)
		if _curse_timer >= cooldown_curse_duration:
			set_alert_flash("", 0.0)
			transition_to(AIState.PATROL)


func _update_chase_fear() -> void:
	var fear := 0.0
	var is_enraged := current_state in [AIState.CHASE, AIState.PREDICT_CHASE, AIState.GRAB_ATTEMPT, AIState.CHECK_HIDESPOT]
	if is_enraged:
		var dist := global_position.distance_to(_mouse.global_position) if _mouse else 10.0
		fear = clampf(1.0 - (dist / 12.0), 0.30, 1.0)
	elif current_state in [AIState.CONFUSED, AIState.SEARCH]:
		fear = 0.22

	if billboard:
		billboard.modulate = _chase_skills.get_chase_rage_tint() if (is_enraged and _chase_skills) else Color.WHITE

	if not is_equal_approx(fear, _last_fear_intensity):
		_last_fear_intensity = fear
		chase_fear_changed.emit(fear)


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
				# Even if Chef doesn't directly see the mouse, blindly reach out to grab the 'imaginary/predicted' mouse!
				current_hide_phase = HideCheckPhase.GRAB_WINDUP
				_hide_phase_timer = 0.0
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
				transition_to(AIState.CONFUSED)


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
		return global_position + Vector3(-1.32, 2.38, 0.24)
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()
	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	# Place caught-mouse fist clearly off to the side of his missing raised arm (not centered over his chest)
	return global_position - cam_right * 1.32 + Vector3(0.0, 2.38, 0.0) - cam_fwd * 0.24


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
	elif mode == "CONFUSED":
		alert_indicator.text = "???"
		alert_indicator.modulate = Color(1.0, 0.92, 0.25, 1.0) if pulse else Color(1.0, 0.72, 0.15, 1.0)
	elif mode == "CURSING":
		var curses := ["#@$%!! Đồ chuột ranh!", "Tức chết đi được!!", "Đi rửa tay cái đã...", "Để tao bắt được thì biết tay!"]
		alert_indicator.text = curses[int(floor(time_sec * 0.7)) % curses.size()]
		alert_indicator.modulate = Color(1.0, 0.45, 0.25, 1.0)
	elif mode == "AMBUSH":
		alert_indicator.text = "ĐẶT BẪY!! M CHẾT!"
		alert_indicator.modulate = Color(1.0, 0.12, 0.12, 1.0) if pulse else Color(0.75, 0.05, 0.05, 1.0)


func _init_oop_states() -> void:
	var patrol_state := ChefPatrolState.new()
	var chase_state := ChefChaseState.new()
	var predict_confused_state := ChefPredictConfusedState.new()
	var cooldown_curse_state := ChefCooldownCurseState.new()
	var trap_ambush_state := ChefTrapAmbushState.new()
	var catch_state := ChefCatchState.new()

	for st in [patrol_state, chase_state, predict_confused_state, cooldown_curse_state, trap_ambush_state, catch_state]:
		add_child(st)

	_oop_states = {
		AIState.PATROL: patrol_state,
		AIState.CHASE: chase_state,
		AIState.PREDICT_CHASE: predict_confused_state,
		AIState.CONFUSED: predict_confused_state,
		AIState.COOLDOWN_CURSE: cooldown_curse_state,
		AIState.TRAP_AMBUSH: trap_ambush_state,
		AIState.GRAB_ATTEMPT: catch_state,
		AIState.CHECK_HIDESPOT: catch_state,
		AIState.HOLDING_PLAYER: catch_state,
	}


func reset_patrol_pause() -> void:
	_pause_timer = 0.0
	_hide_check_rolled = false


func is_mouse_visible_now() -> bool:
	return _suspicion != null and _suspicion.is_player_in_sight


func on_enter_chase() -> void:
	_lose_sight_timer = 0.0


func on_enter_predict() -> void:
	_predict_timer = 0.0
	_predicted_target = _compute_predicted_position()
	_last_chase_target = _predicted_target


func on_enter_confused() -> void:
	_confused_timer = 0.0
	_confused_base_facing = billboard.facing_angle_rad if billboard else 0.0


func on_enter_cooldown_curse() -> void:
	_curse_timer = 0.0
	_arrived_at_restroom = false


func step_patrol_behavior(delta: float) -> void:
	_process_patrol(delta)


func step_chase_behavior(delta: float) -> void:
	_process_chase(delta)


func step_predict_behavior(delta: float) -> void:
	_process_predict_chase(delta)


func step_confused_behavior(delta: float) -> void:
	_process_confused(delta)


func step_cooldown_curse_behavior(delta: float) -> void:
	_process_cooldown_curse(delta)


func step_grab_attempt_behavior(delta: float) -> void:
	_process_grab_attempt(delta)


func step_check_hidespot_behavior(delta: float) -> void:
	_process_check_hidespot(delta)


func step_holding_player_behavior(delta: float) -> void:
	_process_holding_player(delta)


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
