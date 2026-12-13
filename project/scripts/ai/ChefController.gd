extends CharacterBody3D
class_name ChefController
## 3.28m Giant Chef AI preserving b4105a7 sprites/colliders/patrol with edge-stop, 3-phase grab, and HideZone checks.

enum AIState {
	PATROL,
	INVESTIGATE,
	CHASE,
	SEARCH,
	CROSS_ROOM_SEARCH,
	GRAB_ATTEMPT,
	HIGH_GRAB_ATTEMPT,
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
signal chef_footstep(world_pos: Vector3, intensity: float)

@export_group("Patrol (b4105a7 Preserved)")
@export var walk_speed: float = 2.45
@export var waypoint_tolerance: float = 0.25
@export var pause_at_waypoint: float = 0.75
@export var patrol_points: Array[Vector3] = [
	Vector3(2.2, 0.0, 5.6),
	Vector3(2.2, 0.0, 8.6),
	Vector3(-1.5, 0.0, 8.6),
	Vector3(-1.9, 0.0, 7.2),
	Vector3(-1.9, 0.0, 5.6),
]

@export_group("AI Speeds & Vision")
@export var investigate_speed: float = 2.95
@export var alert_investigate_speed: float = 3.65
@export var run_speed: float = 4.65
@export var search_speed: float = 2.25
@export var vision_range: float = 10.5
@export var vision_fov_deg: float = 115.0
@export var standing_eye_y: float = 2.7
@export var bend_eye_y: float = 0.35
@export var turn_speed: float = 11.5

@export_group("Navigation & Edge Stop")
@export var edge_stop_distance: float = 0.75
@export var high_target_y_threshold: float = 0.6
@export var stuck_distance_threshold: float = 0.05
@export var stuck_time_threshold: float = 0.4
@export var min_walk_anim_speed: float = 0.15

@export_group("Smart Nav & Cross-Room Search")
@export var dynamic_repath_interval: float = 0.20
@export var prediction_lookahead_distance: float = 2.6
@export var anti_stuck_min_move: float = 0.10
@export var anti_stuck_time: float = 0.80
@export var anti_stuck_nudge_strength: float = 1.4
@export var cross_room_suspicion_threshold: float = 60.0
@export var cross_room_search_speed: float = 3.05
@export var search_point_scan_time: float = 1.5
@export var search_scan_sweep_deg: float = 55.0
@export var max_search_duration: float = 20.0
@export var max_search_rooms: int = 2
@export var points_per_room: int = 3

@export_group("Durations & Grab Attempt")
@export var investigate_duration: float = 4.5
@export var search_duration: float = 4.0
@export var lose_sight_time: float = 2.8
@export var grab_trigger_distance: float = 1.75
@export var grab_effective_reach: float = 1.95
@export var grab_max_height_diff: float = 1.45
@export var grab_windup_time: float = 0.18
@export var grab_active_time: float = 0.26
@export var grab_recovery_time: float = 0.40
@export var grab_miss_cooldown: float = 0.85
@export var grab_lunge_speed: float = 2.5
@export var grab_lunge_duration: float = 0.18
@export var grab_wall_reach_bonus: float = 0.35
@export var chef_stun_duration: float = 1.6

@export_group("High Grab (Reach Up)")
@export var high_grab_min_height: float = 0.75
@export var high_grab_max_height: float = 2.45
@export var high_grab_horizontal_range: float = 2.25
@export var high_grab_windup_time: float = 0.38
@export var high_grab_active_time: float = 0.35
@export var high_grab_recovery_time: float = 0.50
@export var high_grab_miss_cooldown: float = 1.0
@export var too_high_frustration_time: float = 3.8

@export_group("Hide Spot & Incident Rule")
@export var hide_lose_sight_time: float = 0.75
@export var hide_spot_search_time: float = 3.2
@export var hide_check_min_incidents: int = 3
@export_range(0.0, 1.0, 0.05) var hide_check_bend_chance: float = 0.55
@export var hide_bend_telegraph_time: float = 0.52
@export var hide_peek_duration: float = 1.2
@export var hide_reach_depth: float = 1.55
@export var hide_grab_windup_time: float = 0.25
@export var hide_grab_active_time: float = 0.22
@export var hide_standup_time: float = 0.50

@export_group("Legacy Catch (Fallback)")
@export var catch_duration: float = 1.8
@export var catch_cooldown: float = 1.2

@export_group("Grid Pathfinding")
@export var use_grid_pathfinder: bool = true
@export var grid_path_recalc_interval: float = 0.25
@export var grid_waypoint_reach_dist: float = 0.38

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
var _grab_miss_cooldown_timer: float = 0.0
var _high_grab_miss_cooldown_timer: float = 0.0
var _consecutive_grab_misses: int = 0
var _last_miss_spot: Vector3 = Vector3.ZERO
var _high_grab_target_height: float = 1.0
var _too_high_timer: float = 0.0
var _too_high_pace_phase: float = 0.0
var _hide_phase_timer: float = 0.0
var _hide_check_rolled: bool = false
var _hide_target_pos: Vector3 = Vector3.ZERO
var _hold_timer: float = 0.0
var _stun_timer: float = 0.0
var _alert_flash_mode: String = ""

var _stuck_anchor_pos: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _stuck_recovery_attempts: int = 0
var _nudge_timer: float = 0.0
var _nudge_sign: float = 1.0

var _repath_timer: float = 0.0
var _last_nav_target: Vector3 = Vector3(INF, INF, INF)
var _grid_pathfinder: ChefGridPathfinder = null
var _virtual_mouse: VirtualMouse = null
var _cached_2d_path: PackedVector3Array = PackedVector3Array()
var _cached_2d_path_idx: int = 0
var _path_recalc_timer: float = 0.0
var _last_path_goal: Vector3 = Vector3(INF, INF, INF)
var _last_fear_intensity: float = -1.0
var _footstep_timer: float = 0.0
var is_blackout_mode: bool = false
var _pending_breaker_restore: bool = false
var _breaker_restore_pos: Vector3 = Vector3.ZERO
var _grope_sway_time: float = 0.0

var last_known_player_pos: Vector3 = Vector3.ZERO
var last_known_move_dir: Vector3 = Vector3.ZERO
var _chase_prediction_applied: bool = false
var _investigate_from_other_room: bool = false

var _room_zones: Array[RoomZone] = []
var search_queue: Array[Vector3] = []
var current_search_rooms: Array[String] = []
var _cross_arrived_at_point: bool = false
var _cross_point_scan_timer: float = 0.0
var _cross_room_total_timer: float = 0.0
var _cross_scan_base_facing: float = 0.0
var _cross_point_hide_rolled: bool = false


func _ready() -> void:
	_grid_pathfinder = ChefGridPathfinder.new()
	_grid_pathfinder.name = "GridPathfinder2D"
	add_child(_grid_pathfinder)
	_grid_pathfinder.call_deferred("build_grid_when_ready", get_world_3d())
	_virtual_mouse = VirtualMouse.new()
	_virtual_mouse.name = "VirtualMouse"
	_virtual_mouse.top_level = true
	add_child(_virtual_mouse)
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


func set_patrol_markers(markers: Array[Node]) -> void:
	var loaded: Array[Vector3] = []
	for node in markers:
		if node is Marker3D:
			var p := (node as Marker3D).global_position
			loaded.append(Vector3(p.x, 0.0, p.z))
	if not loaded.is_empty():
		patrol_points = loaded
		_current_wp_idx = 0
		_pause_timer = 0.0


func register_room_zones(zones: Array[Node]) -> void:
	_room_zones.clear()
	for node in zones:
		if node is RoomZone:
			_room_zones.append(node as RoomZone)


func get_room_at_position(world_pos: Vector3) -> RoomZone:
	for rz in _room_zones:
		if is_instance_valid(rz) and rz.contains_point(world_pos):
			return rz
	return null


func _find_room_by_id(room_id: String) -> RoomZone:
	for rz in _room_zones:
		if is_instance_valid(rz) and rz.room_id == room_id:
			return rz
	return null


func build_cross_room_search_queue(origin_pos: Vector3, move_dir: Vector3 = Vector3.ZERO) -> Array[Vector3]:
	search_queue.clear()
	current_search_rooms.clear()
	if _room_zones.is_empty():
		return search_queue

	var origin_room := get_room_at_position(origin_pos)
	if origin_room == null:
		origin_room = get_room_at_position(global_position)
	if origin_room == null:
		origin_room = _room_zones[0]

	_append_sorted_room_points(origin_room, origin_pos, points_per_room)
	current_search_rooms.append(origin_room.room_id)

	if max_search_rooms >= 2 and not origin_room.adjacent_rooms.is_empty():
		var best_adj: RoomZone = null
		var best_score: float = -99999.0
		var dir_xz := Vector2(move_dir.x, move_dir.z)
		var has_dir := dir_xz.length_squared() > 0.01
		if has_dir:
			dir_xz = dir_xz.normalized()

		for adj_id in origin_room.adjacent_rooms:
			var cand := _find_room_by_id(adj_id)
			if cand == null or cand == origin_room:
				continue
			var cand_center := cand.get_room_center()
			var to_adj := Vector2(cand_center.x - origin_pos.x, cand_center.z - origin_pos.z)
			var dist := maxf(to_adj.length(), 0.1)
			var score := 10.0 - dist * 0.25
			if has_dir:
				score = to_adj.normalized().dot(dir_xz) * 10.0 - dist * 0.1
			if score > best_score:
				best_score = score
				best_adj = cand

		if best_adj != null:
			_append_sorted_room_points(best_adj, origin_pos, points_per_room)
			current_search_rooms.append(best_adj.room_id)

	return search_queue


func _append_sorted_room_points(room: RoomZone, ref_pos: Vector3, limit: int) -> void:
	var pts := room.get_search_points()
	pts.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(Vector3(ref_pos.x, 0.0, ref_pos.z)) < b.distance_squared_to(Vector3(ref_pos.x, 0.0, ref_pos.z))
	)
	var take := mini(maxi(limit, 1), pts.size())
	for i in take:
		search_queue.append(pts[i])


func start_cross_room_search(origin_pos: Vector3, move_dir: Vector3 = Vector3.ZERO) -> void:
	build_cross_room_search_queue(origin_pos, move_dir)
	if search_queue.is_empty():
		transition_to(AIState.SEARCH)
		return
	_cross_arrived_at_point = false
	_cross_point_scan_timer = 0.0
	_cross_room_total_timer = 0.0
	_cross_point_hide_rolled = false
	transition_to(AIState.CROSS_ROOM_SEARCH)


func get_state_name(state: AIState = current_state) -> String:
	match state:
		AIState.PATROL: return "PATROL"
		AIState.INVESTIGATE: return "INVESTIGATE"
		AIState.CHASE: return "CHASE"
		AIState.SEARCH: return "SEARCH"
		AIState.CROSS_ROOM_SEARCH: return "CROSS_ROOM_SEARCH"
		AIState.GRAB_ATTEMPT: return "GRAB_ATTEMPT"
		AIState.HIGH_GRAB_ATTEMPT: return "HIGH_GRAB_ATTEMPT"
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

	_repath_timer = 0.0
	_last_nav_target = Vector3(INF, INF, INF)
	_cached_2d_path = PackedVector3Array()
	_cached_2d_path_idx = 0
	_path_recalc_timer = 0.0
	_last_path_goal = Vector3(INF, INF, INF)
	_stuck_recovery_attempts = 0
	_nudge_timer = 0.0

	match new_state:
		AIState.PATROL:
			_pause_timer = 0.0
			_hide_check_rolled = false
			_investigate_from_other_room = false
			_consecutive_grab_misses = 0
			_grab_miss_cooldown_timer = 0.0
			_high_grab_miss_cooldown_timer = 0.0
			_too_high_timer = 0.0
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
			_chase_prediction_applied = false
			_too_high_timer = 0.0
			_too_high_pace_phase = 0.0
			if _mouse:
				_last_chase_target = _mouse.global_position
				last_known_player_pos = _mouse.global_position
			elif _suspicion and _suspicion.has_last_known_player:
				_last_chase_target = _suspicion.last_known_player_position
				last_known_player_pos = _last_chase_target
		AIState.SEARCH:
			_arrived_at_search = false
			_search_timer = 0.0
			_hide_check_rolled = false
			if _suspicion and _suspicion.has_last_known_player:
				_search_target = _suspicion.last_known_player_position
			else:
				_search_target = _last_chase_target
		AIState.CROSS_ROOM_SEARCH:
			_cross_arrived_at_point = false
			_cross_point_scan_timer = 0.0
			_cross_room_total_timer = 0.0
			_cross_point_hide_rolled = false
			_hide_check_rolled = false
		AIState.GRAB_ATTEMPT:
			current_grab_phase = GrabPhase.WINDUP
			_grab_timer = 0.0
			_grab_hit_resolved = false
			if _mouse:
				_grab_locked_facing = get_facing_to_position(_mouse.global_position)
				_set_facing_angle(_grab_locked_facing)
			if billboard:
				billboard.set_posture_pose("WINDUP")
		AIState.HIGH_GRAB_ATTEMPT:
			current_grab_phase = GrabPhase.WINDUP
			_grab_timer = 0.0
			_grab_hit_resolved = false
			_too_high_timer = 0.0
			if _mouse:
				_grab_locked_facing = get_facing_to_position(_mouse.global_position)
				_set_facing_angle(_grab_locked_facing)
				_high_grab_target_height = clampf(_mouse.global_position.y - global_position.y, high_grab_min_height, high_grab_max_height)
			else:
				_high_grab_target_height = high_grab_min_height
			if billboard:
				billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
				billboard.set_posture_pose("HIGH_WINDUP")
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
	_update_footstep_rumble(delta)
	_update_chase_fear()


func _update_footstep_rumble(delta: float) -> void:
	if actual_horizontal_speed < min_walk_anim_speed or is_peeking_low:
		_footstep_timer = 0.0
		return
	var is_running := current_state == AIState.CHASE or actual_horizontal_speed >= run_speed * 0.78
	var step_interval := 0.28 if is_running else 0.48
	_footstep_timer += delta
	if _footstep_timer >= step_interval:
		_footstep_timer -= step_interval
		chef_footstep.emit(global_position, 1.0 if is_running else 0.55)


func _update_chase_fear() -> void:
	var fear := 0.0
	if current_state in [AIState.CHASE, AIState.GRAB_ATTEMPT, AIState.HIGH_GRAB_ATTEMPT, AIState.CHECK_HIDESPOT]:
		var dist := global_position.distance_to(_mouse.global_position) if _mouse else 10.0
		fear = clampf(1.0 - (dist / 12.0), 0.30, 1.0)
	elif current_state in [AIState.SEARCH, AIState.CROSS_ROOM_SEARCH]:
		fear = 0.20

	if not is_equal_approx(fear, _last_fear_intensity):
		_last_fear_intensity = fear
		chase_fear_changed.emit(fear)


func tick_ai(delta: float) -> void:
	_sync_sensor_pivot()
	_grab_miss_cooldown_timer = maxf(_grab_miss_cooldown_timer - delta, 0.0)
	_high_grab_miss_cooldown_timer = maxf(_high_grab_miss_cooldown_timer - delta, 0.0)
	match current_state:
		AIState.PATROL:
			_process_patrol(delta)
		AIState.INVESTIGATE:
			_process_investigate(delta)
		AIState.CHASE:
			_process_chase(delta)
		AIState.SEARCH:
			_process_search(delta)
		AIState.CROSS_ROOM_SEARCH:
			_process_cross_room_search(delta)
		AIState.GRAB_ATTEMPT:
			_process_grab_attempt(delta)
		AIState.HIGH_GRAB_ATTEMPT:
			_process_high_grab_attempt(delta)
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

	# During full room blackout, Chef is virtually blind — can only bump into mouse at point-blank (<= 0.95m)
	if is_blackout_mode and dist > 0.95:
		if _suspicion.is_player_in_sight:
			_suspicion.set_player_in_sight(false, _mouse.global_position)
		return false

	var effective_vision_range := 0.95 if is_blackout_mode else vision_range
	var in_frustum := dist <= effective_vision_range and to_mouse.y >= -0.25 and to_mouse.y <= 3.4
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
	var delta_y := raw_target.y - global_position.y
	var is_high := delta_y >= high_grab_min_height or raw_target.y > high_target_y_threshold
	var is_hide := false
	if _mouse != null and _mouse.is_hidden_in_hide_zone():
		var d_mouse := Vector2(_mouse.global_position.x - raw_target.x, _mouse.global_position.z - raw_target.z).length()
		if d_mouse <= 1.25:
			is_hide = true

	var reachable := Vector3(raw_target.x, 0.0, raw_target.z)
	var projected_unreachable := false
	var wall_adjacent := false
	var world := get_world_3d()
	if use_grid_pathfinder and _grid_pathfinder != null and _grid_pathfinder.is_built():
		var nearest_2d := _grid_pathfinder.get_nearest_walkable_world_pos(raw_target, world)
		var proj_xz := Vector2(nearest_2d.x - raw_target.x, nearest_2d.z - raw_target.z).length()
		if proj_xz > 0.35:
			if not is_high and not is_hide and proj_xz <= 0.72:
				wall_adjacent = true
			else:
				projected_unreachable = true
		elif is_high:
			projected_unreachable = true
		reachable = Vector3(nearest_2d.x, global_position.y, nearest_2d.z)
	elif world != null and world.navigation_map.is_valid() and NavigationServer3D.map_get_iteration_id(world.navigation_map) > 0:
		var regions := NavigationServer3D.map_get_regions(world.navigation_map)
		if not regions.is_empty():
			# Query at floor height and avoid snapping onto elevated tabletop NavMesh islands
			var floor_y := global_position.y
			var floor_query := Vector3(raw_target.x, floor_y, raw_target.z)
			var closest := NavigationServer3D.map_get_closest_point(world.navigation_map, floor_query)
			if closest.y - floor_y > 0.35:
				var best_floor := closest
				var best_d2 := INF
				for r in [1.0, 1.6, 2.2, 3.0]:
					for k in 8:
						var ang := float(k) * (TAU / 8.0)
						var probe := Vector3(raw_target.x + cos(ang) * r, floor_y, raw_target.z + sin(ang) * r)
						var cand := NavigationServer3D.map_get_closest_point(world.navigation_map, probe)
						if cand.y - floor_y <= 0.35:
							var d2 := Vector2(cand.x - raw_target.x, cand.z - raw_target.z).length_squared()
							if d2 < best_d2:
								best_d2 = d2
								best_floor = cand
					if best_d2 < INF:
						break
				if best_d2 < INF:
					closest = best_floor

			if closest != Vector3.ZERO or raw_target.length_squared() < 1.0:
				var proj_xz := Vector2(closest.x - raw_target.x, closest.z - raw_target.z).length()
				if proj_xz > 0.35:
					if not is_high and not is_hide and proj_xz <= 0.72:
						wall_adjacent = true
					else:
						projected_unreachable = true
				elif is_high:
					projected_unreachable = true
				reachable = closest

	return {
		"target": reachable,
		"is_high": is_high,
		"is_hide": is_hide,
		"is_wall_adjacent": wall_adjacent,
		"is_unreachable": is_high or is_hide or projected_unreachable,
	}


func _sync_nav_target(effective_target: Vector3, force: bool = false) -> void:
	if nav_agent == null:
		return
	if force or _repath_timer <= 0.0 or _last_nav_target.distance_squared_to(effective_target) > 0.5625:
		nav_agent.target_position = effective_target
		_last_nav_target = effective_target
		_repath_timer = dynamic_repath_interval


func force_repath_and_nudge() -> void:
	_repath_timer = 0.0
	_last_nav_target = Vector3(INF, INF, INF)
	_cached_2d_path = PackedVector3Array()
	_cached_2d_path_idx = 0
	_path_recalc_timer = 0.0
	_last_path_goal = Vector3(INF, INF, INF)
	_nudge_timer = 0.35
	_nudge_sign = -_nudge_sign
	_stuck_timer = 0.0
	_stuck_anchor_pos = global_position


func move_toward_target(target_pos: Vector3, speed: float, delta: float, anim_when_moving: ChefBillboard.AnimState, check_edges: bool = false) -> float:
	stopped_at_edge = false
	stopped_at_hide_edge = false
	is_stuck = false
	_repath_timer = maxf(_repath_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y -= 12.0 * delta
	else:
		velocity.y = 0.0

	var reach := resolve_reachable_target(target_pos)
	var effective_target: Vector3 = reach["target"]
	var dist_to_reachable := Vector2(effective_target.x - global_position.x, effective_target.z - global_position.z).length()
	var dist_to_raw := Vector2(target_pos.x - global_position.x, target_pos.z - global_position.z).length()
	var same_floor_exposed := not bool(reach["is_high"]) and not bool(reach["is_hide"])

	var hide_edge_hit := is_at_hide_zone_edge()
	var front_blocked := is_front_obstacle_blocked()
	var nav_finished := false
	if check_edges:
		if not (use_grid_pathfinder and _grid_pathfinder != null and _grid_pathfinder.is_built()) and nav_agent != null:
			_sync_nav_target(effective_target, false)
			var path := nav_agent.get_current_navigation_path()
			if path.size() >= 2 and nav_agent.is_navigation_finished():
				nav_finished = true

		var reach_stop: bool = (bool(reach["is_unreachable"]) and dist_to_reachable <= edge_stop_distance) or (nav_finished and (not same_floor_exposed or dist_to_raw <= 0.85))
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
	if same_floor_exposed and ((bool(reach["is_wall_adjacent"]) and dist_to_reachable <= edge_stop_distance) or (nav_finished and dist_to_raw > 0.85 and dist_to_raw <= 2.1)):
		steer_target = Vector3(target_pos.x, global_position.y, target_pos.z)
	elif use_grid_pathfinder and _grid_pathfinder != null and _grid_pathfinder.is_built():
		_path_recalc_timer -= delta
		var goal_moved := Vector2(effective_target.x - _last_path_goal.x, effective_target.z - _last_path_goal.z).length() > 0.35
		if _path_recalc_timer <= 0.0 or goal_moved or _cached_2d_path.is_empty():
			_path_recalc_timer = grid_path_recalc_interval
			_last_path_goal = effective_target
			_cached_2d_path = _grid_pathfinder.find_shortest_path(global_position, effective_target, get_world_3d())
			_cached_2d_path_idx = 1 if _cached_2d_path.size() > 1 else 0

		while _cached_2d_path_idx < _cached_2d_path.size() - 1:
			var wp := _cached_2d_path[_cached_2d_path_idx]
			if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() <= grid_waypoint_reach_dist:
				_cached_2d_path_idx += 1
			else:
				break
		if _cached_2d_path_idx < _cached_2d_path.size():
			steer_target = _cached_2d_path[_cached_2d_path_idx]
	elif nav_agent != null:
		_sync_nav_target(effective_target, false)
		var next_pt := nav_agent.get_next_path_position()
		var path := nav_agent.get_current_navigation_path()
		if path.size() >= 2:
			var next_delta := Vector2(next_pt.x - global_position.x, next_pt.z - global_position.z)
			if next_delta.length() > 0.05:
				steer_target = next_pt

	var to_steer := Vector2(steer_target.x - global_position.x, steer_target.z - global_position.z)
	if to_steer.length() > 0.02:
		var dir_xz := to_steer.normalized()
		var effective_speed := speed * (0.55 if is_blackout_mode else 1.0)
		var move_vec := Vector3(dir_xz.x, 0.0, dir_xz.y) * effective_speed
		if _nudge_timer > 0.0:
			_nudge_timer = maxf(_nudge_timer - delta, 0.0)
			var side := Vector3(-dir_xz.y, 0.0, dir_xz.x) * (_nudge_sign * anti_stuck_nudge_strength)
			move_vec += side
		velocity.x = move_vec.x
		velocity.z = move_vec.z
		var target_face := atan2(dir_xz.x, dir_xz.y)
		if is_blackout_mode:
			_grope_sway_time += delta
			target_face += sin(_grope_sway_time * 2.4) * 0.42
		_set_facing_angle(lerp_angle(billboard.facing_angle_rad, target_face, minf(turn_speed * delta, 1.0)))
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	var pos_before := global_position
	move_and_slide()
	var moved_xz := Vector2(global_position.x - pos_before.x, global_position.z - pos_before.z).length()
	actual_horizontal_speed = Vector2(velocity.x, velocity.z).length()
	if moved_xz < 0.0005:
		actual_horizontal_speed = 0.0

	if to_steer.length() > 0.2:
		var progress_from_anchor := Vector2(global_position.x - _stuck_anchor_pos.x, global_position.z - _stuck_anchor_pos.z).length()
		if progress_from_anchor < anti_stuck_min_move:
			_stuck_timer += delta
			if _stuck_timer >= anti_stuck_time:
				if _stuck_recovery_attempts == 0:
					_stuck_recovery_attempts = 1
					force_repath_and_nudge()
				else:
					is_stuck = true
					stopped_at_edge = check_edges
					stopped_at_hide_edge = hide_edge_hit or bool(reach["is_hide"])
					velocity.x = 0.0
					velocity.z = 0.0
					actual_horizontal_speed = 0.0
					_face_position_xz(target_pos, delta)
		else:
			_stuck_recovery_attempts = 0
			_reset_stuck_tracker()
	else:
		_stuck_recovery_attempts = 0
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
	if _suspicion and _suspicion.suspicion >= _suspicion.suspicious_threshold and not _pending_breaker_restore:
		transition_to(AIState.INVESTIGATE)
		return

	# Priority Schedule Task: if power is out, Chef ALWAYS walks to the Breaker to flip it back on!
	if _pending_breaker_restore:
		var breaker_stand := Vector3(_breaker_restore_pos.x, 0.0, _breaker_restore_pos.z + 0.95)
		var dist_breaker := _move_toward_target(breaker_stand, walk_speed, delta, ChefBillboard.AnimState.WALK, false)
		if dist_breaker <= 0.75 or is_stuck:
			stop_moving(delta)
			_face_position_xz(_breaker_restore_pos, delta)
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
		if dist <= waypoint_tolerance or is_stuck:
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
			var high_susp := _suspicion != null and _suspicion.suspicion >= cross_room_suspicion_threshold
			if not _room_zones.is_empty() and (_investigate_from_other_room or high_susp):
				start_cross_room_search(_investigate_target, last_known_move_dir)
				return
			if _suspicion:
				_suspicion.cool_down_to_patrol()
				_suspicion.clear_investigation_targets()
			transition_to(AIState.PATROL)


func _process_chase(delta: float) -> void:
	if _mouse != null and _suspicion != null and _suspicion.is_player_in_sight:
		if _virtual_mouse != null:
			_virtual_mouse.sync_with_real_mouse(_mouse)
		var prev_pos := last_known_player_pos
		last_known_player_pos = _mouse.global_position
		_last_chase_target = last_known_player_pos
		_chase_prediction_applied = false
		_lose_sight_timer = 0.0
		var v_xz := Vector3(_mouse.velocity.x, 0.0, _mouse.velocity.z)
		if v_xz.length_squared() > 0.04:
			last_known_move_dir = v_xz.normalized()
		elif prev_pos != Vector3.ZERO:
			var delta_xz := Vector3(last_known_player_pos.x - prev_pos.x, 0.0, last_known_player_pos.z - prev_pos.z)
			if delta_xz.length_squared() > 0.0025:
				last_known_move_dir = delta_xz.normalized()
	else:
		_lose_sight_timer += delta
		if not _chase_prediction_applied:
			_chase_prediction_applied = true
			if _virtual_mouse != null:
				var last_vel := Vector3(_mouse.velocity.x, 0.0, _mouse.velocity.z) if _mouse != null else (last_known_move_dir * 2.4)
				if last_vel.length_squared() < 0.04 and last_known_move_dir.length_squared() > 0.01:
					last_vel = last_known_move_dir * 2.4
				_virtual_mouse.detach_from_real_mouse(last_known_player_pos, last_vel, _mouse != null and _mouse.is_hidden_in_hide_zone())
		if _virtual_mouse != null and _virtual_mouse.is_active:
			_virtual_mouse.step_simulation(delta, get_world_3d())
			_last_chase_target = _virtual_mouse.global_position
		elif last_known_move_dir.length_squared() > 0.01:
			_last_chase_target = last_known_player_pos + last_known_move_dir * prediction_lookahead_distance

	var mouse_too_high := false
	if _mouse != null:
		var delta_y := _mouse.global_position.y - global_position.y
		var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
		if delta_y > high_grab_max_height:
			mouse_too_high = true
		elif delta_y >= high_grab_min_height:
			_too_high_timer = 0.0
			if _can_trigger_high_grab():
				transition_to(AIState.HIGH_GRAB_ATTEMPT)
				return
		else:
			_too_high_timer = 0.0
			if _can_trigger_grab():
				transition_to(AIState.GRAB_ATTEMPT)
				return

	move_toward_target(_last_chase_target, run_speed, delta, ChefBillboard.AnimState.RUN, true)

	if mouse_too_high and _mouse != null:
		var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
		if dist_xz <= high_grab_horizontal_range + 1.15 or stopped_at_edge or is_stuck:
			_too_high_timer += delta
			_too_high_pace_phase += delta
			var glare_ang := get_facing_to_position(_mouse.global_position) + sin(_too_high_pace_phase * 2.8) * 0.35
			_set_facing_angle(lerp_angle(billboard.facing_angle_rad, glare_ang, minf(turn_speed * delta, 1.0)))
			set_alert_flash("HIDE_TELEGRAPH", _too_high_timer)
			if _too_high_timer >= too_high_frustration_time:
				_too_high_timer = 0.0
				set_alert_flash("", 0.0)
				if _suspicion:
					_suspicion.notify_lost_sight(75.0)
				if not _room_zones.is_empty():
					start_cross_room_search(_last_chase_target, last_known_move_dir)
				else:
					transition_to(AIState.PATROL)
				return
	else:
		_too_high_timer = 0.0

	var vm_in_low := (_virtual_mouse != null and _virtual_mouse.went_into_low_gap) or stopped_at_hide_edge or _is_near_hide_spot(_last_chase_target)
	if vm_in_low and (stopped_at_edge or stopped_at_hide_edge or is_stuck or _lose_sight_timer >= 0.45):
		var d_hide := Vector2(_last_chase_target.x - global_position.x, _last_chase_target.z - global_position.z).length()
		if d_hide <= 2.8 or stopped_at_edge or stopped_at_hide_edge or is_stuck:
			_hide_target_pos = _last_chase_target
			transition_to(AIState.CHECK_HIDESPOT)
			return

	var max_lose_time := hide_lose_sight_time if (_mouse != null and _mouse.is_hidden_in_hide_zone()) else lose_sight_time
	if _lose_sight_timer >= max_lose_time:
		if _suspicion:
			_suspicion.notify_lost_sight(85.0)
		if vm_in_low:
			_hide_target_pos = _last_chase_target
			transition_to(AIState.CHECK_HIDESPOT)
		elif not _room_zones.is_empty():
			start_cross_room_search(_last_chase_target, last_known_move_dir)
		else:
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


func _process_cross_room_search(delta: float) -> void:
	if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
		transition_to(AIState.CHASE)
		return

	_cross_room_total_timer += delta
	if search_queue.is_empty() or _cross_room_total_timer >= max_search_duration:
		search_queue.clear()
		if _suspicion:
			_suspicion.cool_down_to_patrol()
			_suspicion.clear_investigation_targets()
		transition_to(AIState.PATROL)
		return

	var target_pt := search_queue[0]
	if not _cross_arrived_at_point:
		var dist := move_toward_target(target_pt, cross_room_search_speed, delta, ChefBillboard.AnimState.WALK, true)
		if dist <= waypoint_tolerance + 0.35 or stopped_at_edge or is_stuck:
			_cross_arrived_at_point = true
			_cross_point_scan_timer = 0.0
			_cross_point_hide_rolled = false
			_cross_scan_base_facing = get_facing_to_position(target_pt)
			stop_moving(delta)
	else:
		stop_moving(delta)
		_cross_point_scan_timer += delta
		var sweep := sin(_cross_point_scan_timer * 2.6) * deg_to_rad(search_scan_sweep_deg)
		_set_facing_angle(lerp_angle(billboard.facing_angle_rad, _cross_scan_base_facing + sweep, minf(turn_speed * delta, 1.0)))

		var high_susp := _suspicion != null and _suspicion.suspicion >= cross_room_suspicion_threshold
		if high_susp and not _cross_point_hide_rolled and _is_near_hide_spot(target_pt):
			_cross_point_hide_rolled = true
			if _should_trigger_hide_check():
				_hide_target_pos = target_pt
				transition_to(AIState.CHECK_HIDESPOT)
				return

		if _cross_point_scan_timer >= search_point_scan_time:
			search_queue.remove_at(0)
			_cross_arrived_at_point = false
			_cross_point_scan_timer = 0.0
			_cross_point_hide_rolled = false


func _process_grab_attempt(delta: float) -> void:
	_grab_timer += delta
	var lunge_dir := Vector3(sin(_grab_locked_facing), 0.0, cos(_grab_locked_facing))

	match current_grab_phase:
		GrabPhase.WINDUP:
			stop_moving(delta)
			_set_facing_angle(lerp_angle(billboard.facing_angle_rad, _grab_locked_facing, minf(16.0 * delta, 1.0)))
			billboard.set_posture_pose("WINDUP")
			set_alert_flash("GRAB_WINDUP", _grab_timer)
			if _grab_timer >= grab_windup_time:
				current_grab_phase = GrabPhase.ACTIVE
				_grab_timer = 0.0
				_set_facing_angle(_grab_locked_facing)
				billboard.set_posture_pose("BEND_GRAB", lunge_dir)
		GrabPhase.ACTIVE:
			if _grab_timer <= grab_lunge_duration:
				if not is_on_floor():
					velocity.y -= 12.0 * delta
				else:
					velocity.y = 0.0
				velocity.x = lunge_dir.x * grab_lunge_speed
				velocity.z = lunge_dir.z * grab_lunge_speed
				move_and_slide()
				actual_horizontal_speed = Vector2(velocity.x, velocity.z).length()
			else:
				stop_moving(delta)
			billboard.set_posture_pose("BEND_GRAB", lunge_dir)
			set_alert_flash("GRAB_WINDUP", _grab_timer)
			if not _grab_hit_resolved and check_catch_hitbox(false):
				_grab_hit_resolved = true
				_consecutive_grab_misses = 0
				_grab_miss_cooldown_timer = 0.0
				_trigger_grab_hit()
				return
			if _grab_timer >= grab_active_time:
				_grab_miss_cooldown_timer = grab_miss_cooldown
				if _mouse != null:
					if _consecutive_grab_misses > 0 and _mouse.global_position.distance_to(_last_miss_spot) <= 0.85:
						_consecutive_grab_misses += 1
					else:
						_consecutive_grab_misses = 1
					_last_miss_spot = _mouse.global_position
				set_alert_flash("", 0.0)
				billboard.set_posture_pose("NORMAL")
				current_grab_phase = GrabPhase.RECOVERY
				_grab_timer = 0.0
		GrabPhase.RECOVERY:
			stop_moving(delta)
			billboard.set_posture_pose("NORMAL")
			if _grab_timer >= grab_recovery_time:
				if _consecutive_grab_misses >= 2:
					if _mouse != null and (_mouse.is_hidden_in_hide_zone() or _is_near_hide_spot(_mouse.global_position)):
						_consecutive_grab_misses = 0
						if _should_trigger_hide_check():
							_hide_target_pos = _mouse.global_position
							transition_to(AIState.CHECK_HIDESPOT)
							return
						if _suspicion:
							_suspicion.notify_lost_sight(85.0)
						transition_to(AIState.SEARCH)
						return
					force_repath_and_nudge()
				if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
					transition_to(AIState.CHASE)
				else:
					if _suspicion:
						_suspicion.notify_lost_sight(85.0)
					transition_to(AIState.SEARCH)


func _process_high_grab_attempt(delta: float) -> void:
	stop_moving(delta)
	_grab_timer += delta
	var lunge_dir := Vector3(sin(_grab_locked_facing), 0.0, cos(_grab_locked_facing))

	match current_grab_phase:
		GrabPhase.WINDUP:
			if _mouse != null and _grab_timer < high_grab_windup_time * 0.5:
				_grab_locked_facing = get_facing_to_position(_mouse.global_position)
				_high_grab_target_height = clampf(_mouse.global_position.y - global_position.y, high_grab_min_height, high_grab_max_height)
			_set_facing_angle(lerp_angle(billboard.facing_angle_rad, _grab_locked_facing, minf(14.0 * delta, 1.0)))
			billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
			billboard.set_posture_pose("HIGH_WINDUP", lunge_dir)
			set_alert_flash("GRAB_WINDUP", _grab_timer)
			if _grab_timer >= high_grab_windup_time:
				current_grab_phase = GrabPhase.ACTIVE
				_grab_timer = 0.0
				_set_facing_angle(_grab_locked_facing)
				billboard.set_anim_state(ChefBillboard.AnimState.HOLD_UP)
				billboard.set_posture_pose("HIGH_GRAB", lunge_dir)
		GrabPhase.ACTIVE:
			billboard.set_anim_state(ChefBillboard.AnimState.HOLD_UP)
			billboard.set_posture_pose("HIGH_GRAB", lunge_dir)
			set_alert_flash("GRAB_WINDUP", _grab_timer)
			if not _grab_hit_resolved and check_high_grab_hitbox():
				_grab_hit_resolved = true
				_high_grab_miss_cooldown_timer = 0.0
				_consecutive_grab_misses = 0
				_trigger_grab_hit()
				return
			if _grab_timer >= high_grab_active_time:
				_high_grab_miss_cooldown_timer = high_grab_miss_cooldown
				set_alert_flash("", 0.0)
				billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
				billboard.set_posture_pose("NORMAL")
				current_grab_phase = GrabPhase.RECOVERY
				_grab_timer = 0.0
		GrabPhase.RECOVERY:
			billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
			billboard.set_posture_pose("NORMAL")
			if _grab_timer >= high_grab_recovery_time:
				if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
					transition_to(AIState.CHASE)
				else:
					if _suspicion:
						_suspicion.notify_lost_sight(85.0)
					if not _room_zones.is_empty():
						start_cross_room_search(_last_chase_target, last_known_move_dir)
					else:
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
	if not use_hide_reach:
		var radius := 0.85
		var half_h := 0.6
		if catch_area != null:
			var col := catch_area.get_node_or_null("CatchCollision") as CollisionShape3D
			if col and col.shape is CylinderShape3D:
				var cyl := col.shape as CylinderShape3D
				radius = cyl.radius
				half_h = cyl.height * 0.5
		var wall_bonus := 0.0
		if _consecutive_grab_misses >= 2:
			wall_bonus = grab_wall_reach_bonus
		elif is_front_obstacle_blocked() and not _mouse.is_hidden_in_hide_zone():
			wall_bonus = grab_wall_reach_bonus * 0.5
		var effective_reach := maxf(radius + 0.12, grab_effective_reach) + wall_bonus
		var m_pos := _mouse.get_body_center_global_position()
		var c_pos := (catch_area.global_position if catch_area else global_position) + Vector3(0.0, 0.6, 0.0)
		var horiz := Vector2(m_pos.x - c_pos.x, m_pos.z - c_pos.z).length()
		var delta_y := _mouse.global_position.y - global_position.y
		if horiz <= effective_reach and delta_y < high_grab_min_height + 0.25 and absf(m_pos.y - c_pos.y) <= half_h + 0.45:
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
		grab_line_ray.position.y = 0.30 if use_hide_reach else 0.55
		var aim := _mouse.get_body_center_global_position()
		grab_line_ray.target_position = grab_line_ray.to_local(aim)
		grab_line_ray.force_raycast_update()
		if grab_line_ray.is_colliding() and grab_line_ray.get_collider() != _mouse:
			return false

	return true


func check_high_grab_hitbox() -> bool:
	if _mouse == null or _mouse.escape_invuln_timer > 0.0 or _mouse.is_struggling:
		return false
	if _mouse.is_hidden_in_hide_zone():
		return false

	var delta_y := _mouse.global_position.y - global_position.y
	if delta_y < high_grab_min_height - 0.15 or delta_y > high_grab_max_height + 0.15:
		return false

	var to_mouse_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z)
	var dist_xz := to_mouse_xz.length()
	if dist_xz > high_grab_horizontal_range + 0.15:
		return false

	if dist_xz > 0.35:
		var fwd_xz := Vector2(sin(_grab_locked_facing), cos(_grab_locked_facing))
		if fwd_xz.dot(to_mouse_xz.normalized()) < 0.25:
			return false

	var m_center := _mouse.get_body_center_global_position()
	var center_rel_y := m_center.y - global_position.y
	if absf(center_rel_y - _high_grab_target_height) > 0.65:
		return false

	if grab_line_ray:
		grab_line_ray.position.y = clampf(_high_grab_target_height + 0.35, 1.6, 2.75)
		grab_line_ray.target_position = grab_line_ray.to_local(m_center)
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
	if _grab_miss_cooldown_timer > 0.0:
		return false
	var delta_y := _mouse.global_position.y - global_position.y
	if delta_y >= high_grab_min_height or delta_y > grab_max_height_diff:
		return false
	var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	var trigger_dist := minf(grab_trigger_distance, grab_effective_reach)
	if _consecutive_grab_misses >= 2:
		trigger_dist = minf(grab_trigger_distance + grab_wall_reach_bonus * 0.5, grab_effective_reach + grab_wall_reach_bonus)
	if dist_xz > trigger_dist and not _player_in_catch_area:
		return false
	return (_suspicion != null and _suspicion.is_player_in_sight) or _player_in_catch_area


func _can_trigger_high_grab() -> bool:
	if _mouse == null or _mouse.is_struggling or _mouse.escape_invuln_timer > 0.0:
		return false
	if _mouse.is_hidden_in_hide_zone():
		return false
	if _high_grab_miss_cooldown_timer > 0.0:
		return false
	var delta_y := _mouse.global_position.y - global_position.y
	if delta_y < high_grab_min_height or delta_y > high_grab_max_height:
		return false
	var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	if dist_xz > high_grab_horizontal_range:
		return false
	return (_suspicion != null and _suspicion.is_player_in_sight) or _player_in_catch_area


func is_spot_under_low_overhang(world_pos: Vector3) -> bool:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var from_pt := Vector3(world_pos.x, 0.12, world_pos.z)
	var to_pt := Vector3(world_pos.x, 1.15, world_pos.z)
	var q := PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1)
	q.collide_with_areas = false
	var hit := world.direct_space_state.intersect_ray(q)
	return not hit.is_empty()


func _is_near_hide_spot(target_pos: Vector3) -> bool:
	if stopped_at_hide_edge or is_at_hide_zone_edge():
		return true
	if is_spot_under_low_overhang(target_pos):
		return true
	if _mouse != null and _mouse.is_hidden_in_hide_zone():
		var d := Vector2(_mouse.global_position.x - target_pos.x, _mouse.global_position.z - target_pos.z).length()
		if d <= 2.4:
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
	if current_state in [AIState.CHASE, AIState.GRAB_ATTEMPT, AIState.HIGH_GRAB_ATTEMPT, AIState.CHECK_HIDESPOT, AIState.HOLDING_PLAYER, AIState.STUNNED]:
		return
	transition_to(AIState.CHASE)


func _estimate_sound_direction_target(exact_origin: Vector3) -> Vector3:
	# Chef only hears the general DIRECTION of a sound, not pinpoint GPS coordinates!
	var delta_xz := Vector2(exact_origin.x - global_position.x, exact_origin.z - global_position.z)
	var dist := delta_xz.length()
	if dist < 0.6:
		return Vector3(exact_origin.x, 0.0, exact_origin.z)
	var dir_xz := delta_xz / dist
	var angle_jitter := deg_to_rad(randf_range(-18.0, 18.0))
	var jittered_dir := dir_xz.rotated(angle_jitter)
	var approx_dist := clampf(dist + randf_range(-1.4, 1.1), 0.9, maxf(dist, 1.5))
	var approx_xz := Vector2(global_position.x, global_position.z) + jittered_dir * approx_dist
	return Vector3(approx_xz.x, 0.0, approx_xz.y)


func _on_sound_heard(origin: Vector3, loudness: float, source_tag: String) -> void:
	if current_state in [AIState.GRAB_ATTEMPT, AIState.HIGH_GRAB_ATTEMPT, AIState.CHECK_HIDESPOT, AIState.HOLDING_PLAYER, AIState.STUNNED]:
		return
	if _suspicion == null:
		return

	var is_breaker := source_tag == "breaker_clack"
	var is_distraction := source_tag == "prop_crash" or is_breaker

	# Chef knows his own breaker box location, but for all other sounds he only knows the rough DIRECTION!
	var heard_target := Vector3(origin.x, 0.0, origin.z + 0.95) if is_breaker else _estimate_sound_direction_target(origin)

	# If Chef is chasing but currently lost sight of the real mouse, a loud prop crash redirects VirtualMouse toward that direction!
	if current_state == AIState.CHASE:
		if is_distraction and not _suspicion.is_player_in_sight:
			if _virtual_mouse:
				_virtual_mouse.place_at_sound_origin(heard_target)
			_last_chase_target = heard_target
			last_known_player_pos = heard_target
			_cached_2d_path = PackedVector3Array()
		return

	# During blackout, prioritize restoring the breaker unless the sound is the breaker itself
	if _pending_breaker_restore and not is_breaker:
		return

	var sound_room := get_room_at_position(origin)
	var chef_room := get_room_at_position(global_position)
	var from_other_room := sound_room != null and chef_room != null and sound_room != chef_room
	if is_distraction or _suspicion.suspicion >= _suspicion.suspicious_threshold or loudness >= 2.0:
		if _virtual_mouse:
			_virtual_mouse.place_at_sound_origin(heard_target)
		_investigate_target = heard_target
		_investigate_from_other_room = from_other_room
		last_known_player_pos = heard_target
		_arrived_at_investigate = false
		_investigate_timer = 0.0
		_hide_check_rolled = false
		_cached_2d_path = PackedVector3Array()
		if current_state != AIState.INVESTIGATE:
			transition_to(AIState.INVESTIGATE)


func set_blackout_mode(active: bool, breaker_pos: Vector3 = Vector3.ZERO) -> void:
	is_blackout_mode = active
	_pending_breaker_restore = active
	if active:
		_breaker_restore_pos = breaker_pos
		_grope_sway_time = 0.0
		if _suspicion and _mouse and global_position.distance_to(_mouse.global_position) > 1.2:
			_suspicion.notify_lost_sight(40.0)
		if current_state == AIState.CHASE:
			transition_to(AIState.PATROL)
	else:
		_breaker_restore_pos = Vector3.ZERO


func send_to_breaker(breaker_pos: Vector3) -> void:
	_pending_breaker_restore = true
	_breaker_restore_pos = breaker_pos
	if current_state in [AIState.GRAB_ATTEMPT, AIState.HIGH_GRAB_ATTEMPT, AIState.CHECK_HIDESPOT, AIState.HOLDING_PLAYER, AIState.STUNNED]:
		return
	var stand_spot := Vector3(breaker_pos.x, 0.0, breaker_pos.z + 0.95)
	if _virtual_mouse:
		_virtual_mouse.place_at_sound_origin(breaker_pos)
	_investigate_target = stand_spot
	_investigate_from_other_room = true
	last_known_player_pos = stand_spot
	_arrived_at_investigate = false
	_investigate_timer = 0.0
	_hide_check_rolled = false
	_cached_2d_path = PackedVector3Array()
	if current_state != AIState.PATROL:
		transition_to(AIState.PATROL)


func _on_catch_area_body_entered(body: Node3D) -> void:
	if body == _mouse or body is MouseController:
		_player_in_catch_area = true


func _on_catch_area_body_exited(body: Node3D) -> void:
	if body == _mouse or body is MouseController:
		_player_in_catch_area = false


func get_debug_minimap_data() -> Dictionary:
	return {
		"pathfinder": _grid_pathfinder,
		"path": _cached_2d_path,
		"chef_pos": global_position,
		"chef_facing": billboard.facing_angle_rad if billboard else 0.0,
		"virtual_mouse": _virtual_mouse,
	}
