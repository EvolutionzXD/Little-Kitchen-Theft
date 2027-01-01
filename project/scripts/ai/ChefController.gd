extends CharacterBody3D
class_name ChefController
## 3.28m Giant Chef AI preserving b4105a7 sprites/colliders/patrol with edge-stop, 3-phase grab, and HideZone checks.

const SAFE_INNER_MIN_X: float = -15.55
const SAFE_INNER_MAX_X: float = 15.55
const SAFE_INNER_MIN_Z: float = -12.05
const SAFE_INNER_MAX_Z: float = 12.05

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
	COOLDOWN_CURSE,
	TRAP_AMBUSH,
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
signal chef_mutter_line(line_text: String, world_pos: Vector3, radius: float)
signal trap_placed(trap: MouseTrapProp)
signal bait_placed(bait: BaitFoodProp)
signal annoyance_level_changed(new_level: int, raw_value: float)

@export_group("Patrol (b4105a7 Preserved)")
@export var walk_speed: float = 2.45
@export var waypoint_tolerance: float = 0.25
@export var pause_at_waypoint: float = 0.75
@export var patrol_points: Array[Vector3] = [
	Vector3(5.5, 0.0, -4.0),
	Vector3(8.8, 0.0, 2.1),
	Vector3(12.6, 0.0, -8.8),
	Vector3(13.6, 0.0, -0.6),
	Vector3(11.2, 0.0, 4.75),
	Vector3(12.2, 0.0, 9.0),
	Vector3(-1.6, 0.0, 0.5),
	Vector3(-3.5, 0.0, 4.75),
	Vector3(-9.6, 0.0, -7.4),
	Vector3(-9.6, 0.0, 7.8),
	Vector3(5.25, 0.0, 4.75),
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
@export var anti_stuck_min_move: float = 0.08
@export var anti_stuck_time: float = 0.60
@export var anti_stuck_nudge_strength: float = 1.4
@export var breaker_interact_reach: float = 2.0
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
@export var too_high_frustration_time: float = 2.6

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
@export var grid_waypoint_reach_dist: float = 0.24

@export_group("Chase Anti-Loop Safeguard")
@export var max_chase_loop_count: int = 3
@export var max_continuous_unreachable_chase_time: float = 7.5
@export var chase_loop_window_sec: float = 12.0
@export var chase_disengage_cooldown_sec: float = 5.5

@export_group("Blackout & Escalation")
@export var blackout_vision_range: float = 3.8
@export var blackout_lit_vision_range: float = 8.5
@export var blackout_hearing_multiplier: float = 1.3
@export var blackout_escalation_threshold: int = 2
@export var max_active_traps: int = 2
@export var cooldown_curse_duration: float = 4.5
@export var eavesdrop_radius: float = 6.5
@export var sound_reaction_delay: float = 0.35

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
var chase_loop_count: int = 0
var chase_loop_timer: float = 0.0
var _chase_loop_window_timer: float = 0.0
var _chase_disengage_timer: float = 0.0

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
var _is_banana_slip_stun: bool = false
var _banana_slip_duration: float = 3.5
var _wifi_knockout_active: bool = false
var _wifi_knockout_duration: float = 180.0
var _dizzy_stars_root: Node3D = null
var _dizzy_star_t: float = 0.0
var _stun_timer: float = 0.0
var _alert_flash_mode: String = ""

var _stuck_anchor_pos: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _stuck_recovery_attempts: int = 0
var _nudge_timer: float = 0.0
var _nudge_sign: float = 1.0
var _wall_slide_normal: Vector2 = Vector2.ZERO
var _wall_slide_timer: float = 0.0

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
var ai_active: bool = true
var cutscene_anim_override: bool = false
var is_blackout_active: bool = false
var _pending_breaker_restore: bool = false
var _breaker_restore_pos: Vector3 = Vector3.ZERO
var _grope_sway_time: float = 0.0

var _chase_skill_tree: ChefChaseSkillTree = null
var _prediction_skill_tree: ChefPredictionSkillTree = null
var _annoyance_system: ChefAnnoyanceSystem = null
var _active_bait_props: Array[BaitFoodProp] = []
var _state_patrol: ChefPatrolState = null
var _state_chase: ChefChaseState = null
var _state_predict_confused: ChefPredictConfusedState = null
var _state_cooldown_curse: ChefCooldownCurseState = null
var _state_trap_ambush: ChefTrapAmbushState = null
var _state_catch: ChefCatchState = null
var _active_traps: Array[MouseTrapProp] = []
var _last_breaker_pos: Vector3 = Vector3(13.4, 1.05, -12.35)
var _ambush_target_pos: Vector3 = Vector3.ZERO
var _ambush_arrived: bool = false
var _ambush_trap_placed: bool = false
var _ambush_reason: String = ""
var _ambush_scan_phase: float = 0.0
var _curse_timer: float = 0.0
var _curse_context: String = "search_fail"
var _curse_muttered: bool = false
var _angry_mutter_cooldown: float = 3.5
var _calm_mutter_cooldown: float = 12.0
var _chef_mutters_cache: Dictionary = {}
var _curse_scan_phase: float = 0.0
var _sound_reaction_timer: float = 0.0
var _pending_sound_origin: Vector3 = Vector3.ZERO
var _has_pending_sound: bool = false
var _pending_sound_from_other_room: bool = false
var _breaker_stand_pos: Vector3 = Vector3.ZERO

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

# Hello Neighbor "GASP!" sting, Hotpot Nausea (40s toilet vomit), Vision-Based Mess Cleanup & Blackout Flashlight
var _gasp_cooldown: float = 0.0
var _gasp_player: AudioStreamPlayer = null
var _nausea_active: bool = false
var _nausea_stage: int = 0
var _nausea_timer: float = 0.0
var _nausea_stage_elapsed: float = 0.0
var _nausea_bang_count: int = 0
var _nausea_hotpot_ref: Node3D = null
const NAUSEA_TASTE_DURATION: float = 2.4
const NAUSEA_DOOR_BANG_DURATION: float = 2.2
const NAUSEA_WC_DURATION: float = 30.0
var _vomit_sprite: Sprite3D = null
var _broom_sprite: Sprite3D = null
var _broom_anim_t: float = 0.0
var _carried_gas_visual: Node3D = null
var _flashlight: SpotLight3D = null

# Mess cleanup chore state (type: "", "plant_broom", "trash_bend", "gas_return", "gas_restock")
var _cleanup_type: String = ""
var _cleanup_stage: int = 0
var _cleanup_timer: float = 0.0
var _cleanup_stage_elapsed: float = 0.0
var _cleanup_total_timer: float = 0.0
var _cleanup_stuck_timer: float = 0.0
var _cleanup_last_pos: Vector3 = Vector3.ZERO
var _cleanup_target_node: Node3D = null
const CHEF_INWARD_OUTLINE_SHADER := preload("res://shaders/sprite_ink_outline.gdshader")


func _ready() -> void:
	_grid_pathfinder = ChefGridPathfinder.new()
	_grid_pathfinder.name = "GridPathfinder2D"
	add_child(_grid_pathfinder)
	_grid_pathfinder.call_deferred("build_grid_when_ready", get_world_3d())
	_virtual_mouse = VirtualMouse.new()
	_virtual_mouse.name = "VirtualMouse"
	_virtual_mouse.top_level = true
	add_child(_virtual_mouse)
	_init_oop_ai_modules()
	for ray in [vision_raycast, grab_line_ray, front_obstacle_ray_low, front_obstacle_ray_high]:
		if ray:
			ray.add_exception(self)
	if catch_area:
		catch_area.body_entered.connect(_on_catch_area_body_entered)
		catch_area.body_exited.connect(_on_catch_area_body_exited)
	_stuck_anchor_pos = global_position
	_sync_alert_indicator(0.0)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_game_run_reset):
		gm.run_reset.connect(_on_game_run_reset)


func _init_oop_ai_modules() -> void:
	_annoyance_system = ChefAnnoyanceSystem.new()
	_annoyance_system.name = "AnnoyanceSystem"
	add_child(_annoyance_system)
	_annoyance_system.annoyance_level_changed.connect(func(new_lvl: int, raw_val: float):
		annoyance_level_changed.emit(new_lvl, raw_val)
	)

	_chase_skill_tree = ChefChaseSkillTree.new()
	_chase_skill_tree.name = "ChaseSkillTree"
	_chase_skill_tree.base_run_speed = run_speed
	_chase_skill_tree.bind_annoyance_system(_annoyance_system)
	add_child(_chase_skill_tree)

	_prediction_skill_tree = ChefPredictionSkillTree.new()
	_prediction_skill_tree.name = "PredictionSkillTree"
	_prediction_skill_tree.bind_annoyance_system(_annoyance_system)
	add_child(_prediction_skill_tree)

	_state_patrol = ChefPatrolState.new()
	_state_patrol.name = "State_Patrol"
	add_child(_state_patrol)

	_state_chase = ChefChaseState.new()
	_state_chase.name = "State_Chase"
	add_child(_state_chase)

	_state_predict_confused = ChefPredictConfusedState.new()
	_state_predict_confused.name = "State_PredictConfused"
	add_child(_state_predict_confused)

	_state_cooldown_curse = ChefCooldownCurseState.new()
	_state_cooldown_curse.name = "State_CooldownCurse"
	add_child(_state_cooldown_curse)

	_state_trap_ambush = ChefTrapAmbushState.new()
	_state_trap_ambush.name = "State_TrapAmbush"
	add_child(_state_trap_ambush)

	_state_catch = ChefCatchState.new()
	_state_catch.name = "State_Catch"
	add_child(_state_catch)


func _on_game_run_reset() -> void:
	cutscene_anim_override = false
	_player_in_catch_area = false
	_hold_timer = 0.0
	_stun_timer = 0.0
	_pause_timer = 0.0
	_grab_miss_cooldown_timer = 0.0
	_high_grab_miss_cooldown_timer = 0.0
	_reset_chase_loop_state()
	_chase_disengage_timer = 0.0
	saw_mouse_enter_hide = false
	velocity = Vector3.ZERO
	actual_horizontal_speed = 0.0
	_nausea_active = false
	_nausea_stage = 0
	_nausea_timer = 0.0
	_nausea_stage_elapsed = 0.0
	_nausea_bang_count = 0
	_nausea_hotpot_ref = null
	_wall_slide_normal = Vector2.ZERO
	_wall_slide_timer = 0.0
	_wifi_knockout_active = false
	_is_banana_slip_stun = false
	_set_dizzy_stars_visible(false)
	_cleanup_type = ""
	_cleanup_stage = 0
	_cleanup_timer = 0.0
	_cleanup_stage_elapsed = 0.0
	_cleanup_stuck_timer = 0.0
	_cleanup_target_node = null
	_broom_seen_count = 0
	_broom_seen_this_trip = false
	_adaptive_timer_lures = 0
	_adaptive_mess_lures = 0
	_adaptive_last_timer_ref = null
	_adaptive_timer_cooldown = 0.0
	_adaptive_last_mess_pos = Vector3.ZERO
	if _vomit_sprite and is_instance_valid(_vomit_sprite):
		_vomit_sprite.visible = false
	if _broom_sprite and is_instance_valid(_broom_sprite):
		_broom_sprite.visible = false
	_set_carried_gas_visual(false)
	if billboard:
		billboard.visible = true
		billboard.set_crushing(false)
		billboard.set_posture_pose("NORMAL")
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
	is_blackout_active = false
	is_blackout_mode = false
	_pending_breaker_restore = false
	_breaker_restore_pos = Vector3.ZERO
	_has_pending_sound = false
	_sound_reaction_timer = 0.0
	clear_all_traps()
	if _annoyance_system:
		_annoyance_system.reset()
	if _prediction_skill_tree:
		_prediction_skill_tree.reset_skill_tree()
	if _chase_skill_tree:
		_chase_skill_tree.destruction_score = 0.0
	if billboard:
		billboard.modulate = Color.WHITE
	if _virtual_mouse:
		_virtual_mouse.deactivate()
	global_position = Vector3(6.2, 0.05, -4.4)
	reset_physics_interpolation()
	if _grid_pathfinder != null and is_inside_tree() and get_world_3d() != null:
		_grid_pathfinder.call_deferred("build_grid", get_world_3d())
	transition_to(AIState.PATROL)
	mouse_caught_finished.emit()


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
		AIState.COOLDOWN_CURSE: return "COOLDOWN_CURSE"
		AIState.TRAP_AMBUSH: return "TRAP_AMBUSH"
	return "UNKNOWN"


func _reset_chase_loop_state() -> void:
	chase_loop_count = 0
	chase_loop_timer = 0.0
	_chase_loop_window_timer = 0.0
	_too_high_timer = 0.0
	_consecutive_grab_misses = 0
	_grab_miss_cooldown_timer = 0.0
	_high_grab_miss_cooldown_timer = 0.0


func _advance_patrol_away_from_mouse() -> void:
	if patrol_points.is_empty() or _mouse == null or not is_instance_valid(_mouse):
		return
	var best_idx := _current_wp_idx
	var best_dist_sq := -1.0
	var mp := Vector3(_mouse.global_position.x, 0.0, _mouse.global_position.z)
	for i in patrol_points.size():
		var d_sq := Vector3(patrol_points[i].x, 0.0, patrol_points[i].z).distance_squared_to(mp)
		if d_sq > best_dist_sq:
			best_dist_sq = d_sq
			best_idx = i
	_current_wp_idx = best_idx


func _disengage_from_chase_loop() -> void:
	## Cleanly exits an unreachable chase loop (Mouse up high or under a hide spot),
	## resets ALL loop counters & combat states immediately, and applies a brief
	## self-expiring cooldown so Chef walks away and then resumes normal chasing!
	_reset_chase_loop_state()
	_chase_disengage_timer = chase_disengage_cooldown_sec
	saw_mouse_enter_hide = false
	is_peeking_low = false
	_player_in_catch_area = false
	_has_pending_sound = false
	_lose_sight_timer = 0.0
	set_low_vision_mode(false)
	set_alert_flash("", 0.0)
	if billboard:
		billboard.set_posture_pose("NORMAL")
		billboard.set_crushing(false)
	if _suspicion:
		_suspicion.cool_down_to_patrol()
		_suspicion.suspicion = 0.0
		_suspicion.clear_investigation_targets()
	if _virtual_mouse:
		_virtual_mouse.deactivate()
	_advance_patrol_away_from_mouse()
	transition_to(AIState.PATROL)


func transition_to(new_state: AIState) -> void:
	if new_state == AIState.CHASE and _chase_disengage_timer > 0.0:
		new_state = AIState.PATROL
	var prev_state := current_state
	var changed := current_state != new_state
	if changed and new_state == AIState.CHASE and prev_state != AIState.HOLDING_PLAYER:
		if _chase_loop_window_timer > 0.0:
			chase_loop_count += 1
		else:
			chase_loop_count = 1
		_chase_loop_window_timer = chase_loop_window_sec
		if chase_loop_count > max_chase_loop_count:
			_disengage_from_chase_loop()
			return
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
			_has_pending_sound = false
			_arrived_at_investigate = false
			_investigate_timer = 0.0
			_hide_check_rolled = false
			if _investigate_target == Vector3.ZERO:
				if _suspicion and _suspicion.has_investigation_target():
					_investigate_target = _suspicion.get_investigation_target()
				elif _mouse:
					_investigate_target = _mouse.global_position
		AIState.CHASE:
			_has_pending_sound = false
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
			if changed:
				if _annoyance_system:
					_annoyance_system.record_detection(false)
				if _prediction_skill_tree and _mouse != null:
					_prediction_skill_tree.record_detection_position(_mouse.global_position)
				last_known_player_pos = _last_chase_target
				_trigger_hello_neighbor_gasp()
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
		AIState.COOLDOWN_CURSE:
			if _state_cooldown_curse:
				_state_cooldown_curse.enter(self)
			else:
				on_enter_cooldown_curse()
		AIState.TRAP_AMBUSH:
			if _state_trap_ambush:
				_state_trap_ambush.enter(self)
			else:
				on_enter_trap_ambush()

	if changed:
		ai_state_changed.emit(get_state_name(current_state))


func set_ai_active(active: bool) -> void:
	ai_active = active
	if active:
		cutscene_anim_override = false
	if not active:
		velocity = Vector3.ZERO
		actual_horizontal_speed = 0.0
		if billboard:
			billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		_sync_alert_indicator(0.0)


func _physics_process(delta: float) -> void:
	if _gasp_cooldown > 0.0:
		_gasp_cooldown = maxf(_gasp_cooldown - delta, 0.0)
	var gm_ai := get_node_or_null("/root/GameManager")
	if gm_ai != null:
		var gm_st := int(gm_ai.get("current_state"))
		if gm_st == GameManager.GameState.DEAD or gm_st == GameManager.GameState.ESCAPED or gm_st == GameManager.GameState.PAUSED:
			velocity = Vector3.ZERO
			actual_horizontal_speed = 0.0
			return
	if _chase_disengage_timer > 0.0:
		_chase_disengage_timer = maxf(_chase_disengage_timer - delta, 0.0)
	elif current_state in [AIState.PATROL, AIState.COOLDOWN_CURSE, AIState.TRAP_AMBUSH]:
		if _chase_loop_window_timer > 0.0:
			_chase_loop_window_timer = maxf(_chase_loop_window_timer - delta, 0.0)
			if _chase_loop_window_timer <= 0.0:
				_reset_chase_loop_state()
	if not ai_active:
		velocity = Vector3.ZERO
		actual_horizontal_speed = 0.0
		if billboard and not cutscene_anim_override:
			billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		return
	_sync_sensor_pivot()
	_sync_blackout_flashlight()
	if _update_hotpot_nausea(delta):
		_update_footstep_rumble(delta)
		return
	if not _wifi_knockout_active:
		evaluate_vision(delta)
	if _update_mess_cleanup(delta):
		_update_footstep_rumble(delta)
		return
	_step_annoyance_tracking(delta)
	tick_ai(delta)
	_update_footstep_rumble(delta)
	_update_chase_fear()
	_update_ambient_chef_mutters(delta)


func add_annoyance_delta(amount: float, _reason: String = "") -> void:
	if _annoyance_system == null:
		return
	if _annoyance_system.has_method("add_annoyance"):
		_annoyance_system.call("add_annoyance", amount)
	elif "raw_annoyance" in _annoyance_system:
		_annoyance_system.raw_annoyance += amount


func _trigger_hello_neighbor_gasp() -> void:
	if _gasp_cooldown > 0.0:
		return
	_gasp_cooldown = 4.0
	if _gasp_player == null:
		_gasp_player = AudioStreamPlayer.new()
		_gasp_player.name = "ChefGaspStingPlayer"
		_gasp_player.volume_db = -1.5
		add_child(_gasp_player)
		var abs_path := ProjectSettings.globalize_path("res://assets/audio/sfx/chef_caught_gasp.wav")
		if FileAccess.file_exists(abs_path):
			_gasp_player.stream = AudioStreamWAV.load_from_file(abs_path)
	if _gasp_player != null and _gasp_player.stream != null:
		_gasp_player.play()
	if _mouse != null and is_instance_valid(_mouse) and _mouse.camera_rig != null and _mouse.camera_rig.has_method("trigger_gasp_punch"):
		_mouse.camera_rig.trigger_gasp_punch()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("hit_stop"):
		gm.hit_stop(0.05, 0.08)


func _update_hotpot_nausea(delta: float) -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	if not _nausea_active:
		# Only taste hotpot when calmly patrolling/standing near Kitchen stove
		if current_state != AIState.PATROL:
			return false
		var hotpot := get_tree().get_first_node_in_group("kitchen_hotpot") as Node3D
		if hotpot == null or not is_instance_valid(hotpot):
			return false
		if not hotpot.has_method("is_sabotaged") or not bool(hotpot.call("is_sabotaged")):
			return false
		var dist_xz := Vector2(global_position.x - hotpot.global_position.x, global_position.z - hotpot.global_position.z).length()
		if dist_xz <= 2.35:
			_nausea_active = true
			_nausea_hotpot_ref = hotpot
			_nausea_stage = -1 # Stage -1: Stand & savor/taste the hotpot first!
			_nausea_timer = 0.0
			_nausea_stage_elapsed = 0.0
			_nausea_bang_count = 0
			return true
		return false

	_nausea_stage_elapsed += delta

	# Stage -1: Pause beside the hotpot and taste/savor for 2.4s before realizing it's sabotaged!
	if _nausea_stage == -1:
		velocity = Vector3.ZERO
		actual_horizontal_speed = 0.0
		if _nausea_hotpot_ref and is_instance_valid(_nausea_hotpot_ref):
			_face_position_xz(_nausea_hotpot_ref.global_position, delta)
		if billboard:
			billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
			billboard.set_posture_pose("HIDE_TELEGRAPH")
		if _nausea_timer == 0.0:
			var am_taste := get_node_or_null("/root/AudioManager")
			if am_taste and am_taste.has_method("play_sfx_3d"):
				am_taste.play_sfx_3d("chef_mutter", global_position, 10.0, -4.0, 0.2, 1.05)
		_nausea_timer += delta
		if _nausea_timer >= NAUSEA_TASTE_DURATION:
			if billboard:
				billboard.set_posture_pose("NORMAL")
			if _nausea_hotpot_ref and is_instance_valid(_nausea_hotpot_ref) and _nausea_hotpot_ref.has_method("consume_sabotage_after_taste"):
				_nausea_hotpot_ref.call("consume_sabotage_after_taste")
			add_annoyance_delta(2.0, "Nồi lẩu bị bỏ rác")
			var am_n := get_node_or_null("/root/AudioManager")
			var fallback_n: String = str(am_n.call("tr_pair", "ỌE!! Cái nồi lẩu có vị gì thế này?! Nhà vệ sinh đâu?!", "UGH!! What is in this hotpot?! Where's the restroom?!")) if (am_n and am_n.has_method("tr_pair")) else "ỌE!! Cái nồi lẩu có vị gì thế này?! Nhà vệ sinh đâu?!"
			var nausea_line := _get_json_dialogue_str("chef_hotpot_nausea", fallback_n)
			nausea_line = nausea_line.replace("Đầu bếp: ", "").replace("Chef: ", "")
			var voice := get_tree().get_first_node_in_group("subconscious_voice")
			if voice and voice.has_method("show_transient_line"):
				voice.call("show_transient_line", "ĐẦU BẾP", nausea_line, 3.8, 3)
			else:
				var hud := get_tree().get_first_node_in_group("hud")
				if hud and hud.has_method("show_notification"):
					var pref: String = str(am_n.call("tr_pair", "Đầu bếp: ", "Chef: ")) if (am_n and am_n.has_method("tr_pair")) else "Đầu bếp: "
					hud.call("show_notification", pref + nausea_line, 3.5)
			_nausea_stage = 0
			_nausea_timer = 0.0
			_nausea_stage_elapsed = 0.0
		return true

	# Stage 0: Sprint to jammed Men's WC door (6.9, 0.0, 5.15)
	if _nausea_stage == 0:
		var wc_front := Vector3(6.9, 0.0, 5.15)
		var d_front := Vector2(global_position.x - wc_front.x, global_position.z - wc_front.z).length()
		move_toward_target(wc_front, run_speed * 1.15, delta, ChefBillboard.AnimState.RUN, false)
		if d_front <= 1.25 or _nausea_stage_elapsed >= 10.0:
			if d_front > 1.35:
				global_position = wc_front
			_nausea_stage = 1
			_nausea_timer = 0.0
			_nausea_stage_elapsed = 0.0
			_nausea_bang_count = 0
		return true

	# Stage 1: Stand at jammed Men's WC door & bang it 3 loud times over 2.2s before smashing open!
	if _nausea_stage == 1:
		velocity = Vector3.ZERO
		actual_horizontal_speed = 0.0
		_face_position_xz(Vector3(6.9, 0.0, 6.2), delta)
		if billboard:
			billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		var right_door: Node = null
		for d in get_tree().get_nodes_in_group("room_doors"):
			if is_instance_valid(d) and d.name == "Door_Restroom_Right":
				right_door = d
				break
		# If door is already smashed from an earlier cycle, skip straight inside!
		if right_door != null and bool(right_door.get("is_smashed")):
			_nausea_stage = 2
			_nausea_timer = 0.0
			_nausea_stage_elapsed = 0.0
			return true
		var bang_times: Array[float] = [0.05, 0.75, 1.45]
		if _nausea_bang_count < bang_times.size() and _nausea_timer >= bang_times[_nausea_bang_count]:
			_nausea_bang_count += 1
			if right_door != null and right_door.has_method("play_door_bang_hit"):
				right_door.call("play_door_bang_hit")
			if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.22)
		_nausea_timer += delta
		if _nausea_timer >= NAUSEA_DOOR_BANG_DURATION:
			if right_door != null and right_door.has_method("smash_door_open"):
				right_door.call("smash_door_open")
			_cached_2d_path.clear()
			_cached_2d_path_idx = 0
			if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.52)
			_nausea_stage = 2
			_nausea_timer = 0.0
			_nausea_stage_elapsed = 0.0
		return true

	# Stage 2: Rush STRAIGHT through smashed Door_Restroom_Right (X=6.9) to Men's WC toilet & vomit for 30s
	if _nausea_stage == 2:
		var wc_toilet := Vector3(6.85, 0.0, 10.35)
		var d_in := Vector2(global_position.x - wc_toilet.x, global_position.z - wc_toilet.z).length()
		var in_right_wc_lane := global_position.x >= 5.55 and global_position.x <= 8.20
		var reached_vomit_spot := (d_in <= 0.85 and in_right_wc_lane) or (in_right_wc_lane and global_position.z >= 7.6 and _nausea_stage_elapsed >= 4.0) or (_nausea_stage_elapsed >= 7.0)
		if not reached_vomit_spot:
			if in_right_wc_lane and global_position.z >= 4.4:
				var waypoint := Vector3(6.9, 0.0, 6.9) if global_position.z < 6.6 else wc_toilet
				_move_direct_wc_corridor(waypoint, run_speed * 0.95, delta, ChefBillboard.AnimState.RUN)
			else:
				move_toward_target(Vector3(6.9, 0.0, 5.15), run_speed * 1.05, delta, ChefBillboard.AnimState.RUN, false)
		else:
			if not in_right_wc_lane:
				global_position = wc_toilet
			velocity = Vector3.ZERO
			actual_horizontal_speed = 0.0
			_ensure_vomit_sprite()
			if billboard:
				billboard.visible = false
			if _vomit_sprite:
				_vomit_sprite.visible = true
				_vomit_sprite.position.y = 1.02 + sin(_nausea_timer * 7.5) * 0.05
			if _nausea_timer <= 0.001:
				var svs_v := get_node_or_null("/root/SubconsciousVoiceSystem")
				if svs_v == null and is_inside_tree() and get_tree() != null and get_tree().root != null:
					svs_v = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
				if svs_v and svs_v.has_method("play_cue"):
					svs_v.call("play_cue", "chef_vomit_joke", false)
			_nausea_timer += delta
			if _nausea_timer >= NAUSEA_WC_DURATION:
				if _vomit_sprite:
					_vomit_sprite.visible = false
				if billboard:
					billboard.visible = true
				_nausea_stage = 3
				_nausea_stage_elapsed = 0.0
		return true

	# Stage 3: Explicitly walk STRAIGHT back OUT through Door_Restroom_Right (X=6.9) into the hallway!
	if _nausea_stage == 3:
		var wc_exit := Vector3(6.9, 0.0, 4.9)
		if global_position.z > 5.45 and _nausea_stage_elapsed < 4.5:
			if global_position.x >= 5.55 and global_position.x <= 8.20:
				_move_direct_wc_corridor(wc_exit, walk_speed * 1.15, delta, ChefBillboard.AnimState.WALK)
			else:
				move_toward_target(wc_exit, walk_speed * 1.15, delta, ChefBillboard.AnimState.WALK, false)
		else:
			if global_position.z > 5.45:
				global_position = wc_exit
			velocity = Vector3.ZERO
			actual_horizontal_speed = 0.0
			_nausea_active = false
			_nausea_stage = 0
			_nausea_timer = 0.0
			_nausea_stage_elapsed = 0.0
			_nausea_hotpot_ref = null
			if _vomit_sprite:
				_vomit_sprite.visible = false
			if billboard:
				billboard.visible = true
			transition_to(AIState.PATROL)
		return true
	return false


func _move_direct_wc_corridor(target_pos: Vector3, speed: float, delta: float, anim_state: ChefBillboard.AnimState) -> void:
	var to_t := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	if to_t.length_squared() < 0.0025:
		velocity = Vector3.ZERO
		actual_horizontal_speed = 0.0
		return
	var dir := to_t.normalized()
	if billboard:
		var target_ang := get_facing_to_position(target_pos)
		_set_facing_angle(lerp_angle(billboard.facing_angle_rad, target_ang, minf(turn_speed * delta, 1.0)))
		billboard.set_anim_state(anim_state)
	velocity = Vector3(dir.x * speed, 0.0, dir.z * speed)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	move_and_slide()
	actual_horizontal_speed = Vector2(velocity.x, velocity.z).length()


func _get_json_dialogue_str(key: String, fallback: String) -> String:
	if FileAccess.file_exists("res://data/dialogues.json"):
		var f := FileAccess.open("res://data/dialogues.json", FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has(key):
				var val: Variant = (parsed as Dictionary)[key]
				if typeof(val) == TYPE_DICTIONARY:
					var am := get_node_or_null("/root/AudioManager")
					var is_en: bool = bool(am.call("is_english")) if (am and am.has_method("is_english")) else false
					var d := val as Dictionary
					return str(d.get("en", d.get("vi", fallback))) if is_en else str(d.get("vi", d.get("en", fallback)))
				return str(val)
	return fallback


func _ensure_vomit_sprite() -> void:
	if _vomit_sprite != null:
		return
	_vomit_sprite = Sprite3D.new()
	_vomit_sprite.name = "ChefVomitBackSprite"
	_vomit_sprite.position = Vector3(0.0, 1.02, 0.0)
	_vomit_sprite.pixel_size = 0.0024
	_vomit_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_vomit_sprite.visible = false
	var abs_p := ProjectSettings.globalize_path("res://assets/sprites/chef_vomit_toilet_back.png")
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			_vomit_sprite.texture = ImageTexture.create_from_image(img)
	add_child(_vomit_sprite)


func _ensure_broom_sprite() -> void:
	if _broom_sprite != null:
		return
	_broom_sprite = Sprite3D.new()
	_broom_sprite.name = "ChefBroomWalkSprite"
	# Exact ground contact calculation for chef_broom_walk_5dir.png (cell 216x230, bottom_pad=9px -> offset.y=106, pixel_size=0.0138 -> shoes flush at Y=0.0!)
	_broom_sprite.position = Vector3.ZERO
	_broom_sprite.offset = Vector2(0.0, 106.0)
	_broom_sprite.pixel_size = 0.0138
	_broom_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_broom_sprite.shaded = false
	_broom_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_broom_sprite.hframes = 4
	_broom_sprite.vframes = 5
	_broom_sprite.visible = false
	var broom_res := "res://assets/sprites/chef_broom_walk_5dir.png"
	var btex: Texture2D = null
	if ResourceLoader.exists(broom_res):
		btex = load(broom_res) as Texture2D
	if btex == null:
		var abs_p := ProjectSettings.globalize_path(broom_res)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				btex = ImageTexture.create_from_image(img)
	if btex != null:
		_broom_sprite.texture = btex
		var bmat := ShaderMaterial.new()
		bmat.shader = CHEF_INWARD_OUTLINE_SHADER
		bmat.set_shader_parameter("sprite_tex", btex)
		bmat.set_shader_parameter("inward_px", 1.85)
		bmat.set_shader_parameter("modulate_color", Color(0.95, 0.90, 0.84, 1.0))
		_broom_sprite.material_override = bmat
	add_child(_broom_sprite)


var _broom_seen_count: int = 0
var _broom_seen_this_trip: bool = false
var _adaptive_timer_lures: int = 0
var _adaptive_mess_lures: int = 0
var _adaptive_last_timer_ref: Node3D = null
var _adaptive_timer_cooldown: float = 0.0
var _adaptive_last_mess_pos: Vector3 = Vector3.ZERO


func _check_mouse_spotted_broom() -> void:
	if _broom_seen_this_trip or _broom_seen_count >= 2:
		return
	if _mouse == null or not is_instance_valid(_mouse) or not is_inside_tree() or get_tree() == null:
		return
	var dist := global_position.distance_to(_mouse.global_position)
	if dist > 11.0:
		return
	var space := get_world_3d().direct_space_state if get_world_3d() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(
			_mouse.global_position + Vector3(0.0, 0.28, 0.0),
			global_position + Vector3(0.0, 1.15, 0.0),
			1
		)
		q.exclude = [get_rid(), _mouse.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			return
	_broom_seen_this_trip = true
	_broom_seen_count += 1
	var cue_id := "chef_broom_seen_first" if _broom_seen_count == 1 else "chef_broom_seen_second"
	var svs := get_tree().get_first_node_in_group("subconscious_voice")
	if svs and svs.has_method("play_cue"):
		svs.call("play_cue", cue_id, true)


func _update_broom_8dir_anim(delta: float) -> void:
	_ensure_broom_sprite()
	if _broom_sprite == null:
		return
	if billboard:
		billboard.visible = false
	_broom_sprite.visible = true
	_check_mouse_spotted_broom()
	_broom_anim_t += delta * 7.0
	var col := int(_broom_anim_t) % 4
	var facing := billboard.facing_angle_rad if billboard else 0.0
	var row := 0
	var flip := false
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam != null:
		var cam_fwd := -cam.global_transform.basis.z
		cam_fwd.y = 0.0
		var cam_right := cam.global_transform.basis.x
		cam_right.y = 0.0
		if cam_fwd.length_squared() > 0.001 and cam_right.length_squared() > 0.001:
			var cf := Vector3(sin(facing), 0.0, cos(facing))
			var ang := atan2(cf.dot(cam_right.normalized()), cf.dot(-cam_fwd.normalized()))
			var sector := int(round(ang / (PI / 4.0)))
			var abs_s := absi(sector)
			row = clampi(abs_s, 0, 4)
			flip = sector < 0 and abs_s > 0 and abs_s < 4
	_broom_sprite.frame_coords = Vector2i(col, row)
	_broom_sprite.flip_h = flip


func _clear_broom_visual() -> void:
	_broom_seen_this_trip = false
	if _broom_sprite:
		_broom_sprite.visible = false
	if billboard and not _nausea_active:
		billboard.visible = true


func _set_carried_gas_visual(show_can: bool) -> void:
	if not show_can:
		if _carried_gas_visual and is_instance_valid(_carried_gas_visual):
			_carried_gas_visual.visible = false
		return
	if _carried_gas_visual == null or not is_instance_valid(_carried_gas_visual):
		_carried_gas_visual = Node3D.new()
		_carried_gas_visual.name = "ChefCarriedGasCanister"
		_carried_gas_visual.position = Vector3(0.0, 1.05, 0.48)
		var body := MeshInstance3D.new()
		var bcyl := CylinderMesh.new()
		bcyl.top_radius = 0.19
		bcyl.bottom_radius = 0.19
		bcyl.height = 0.56
		bcyl.radial_segments = 12
		body.mesh = bcyl
		var mat_red := StandardMaterial3D.new()
		mat_red.albedo_color = Color(0.84, 0.16, 0.14)
		mat_red.roughness = 0.36
		mat_red.metallic = 0.35
		body.material_override = mat_red
		_carried_gas_visual.add_child(body)
		var collar := MeshInstance3D.new()
		var ccyl := CylinderMesh.new()
		ccyl.top_radius = 0.14
		ccyl.bottom_radius = 0.16
		ccyl.height = 0.10
		ccyl.radial_segments = 10
		collar.mesh = ccyl
		collar.position = Vector3(0.0, 0.31, 0.0)
		var mat_metal := StandardMaterial3D.new()
		mat_metal.albedo_color = Color(0.75, 0.72, 0.65)
		mat_metal.roughness = 0.30
		mat_metal.metallic = 0.80
		collar.material_override = mat_metal
		_carried_gas_visual.add_child(collar)
		if sensor_pivot != null:
			sensor_pivot.add_child(_carried_gas_visual)
		else:
			add_child(_carried_gas_visual)
	_carried_gas_visual.visible = true


func _sync_blackout_flashlight() -> void:
	if _flashlight == null:
		_flashlight = SpotLight3D.new()
		_flashlight.name = "ChefBlackoutFlashlight"
		_flashlight.position = Vector3(0.0, 1.35, 0.35)
		_flashlight.light_color = Color(1.0, 0.94, 0.78)
		_flashlight.light_energy = 4.2
		_flashlight.spot_range = 9.5
		_flashlight.spot_angle = 34.0
		_flashlight.shadow_enabled = false
		_flashlight.visible = false
		if sensor_pivot != null:
			sensor_pivot.add_child(_flashlight)
		else:
			add_child(_flashlight)
	_flashlight.visible = is_blackout_mode or is_blackout_active


func _find_next_broken_plant() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var best: Node3D = null
	var best_d := 999.0
	for p in get_tree().get_nodes_in_group("potted_plants"):
		if is_instance_valid(p) and p is Node3D and bool(p.get("is_broken")):
			var pn := p as Node3D
			var d := Vector2(global_position.x - pn.global_position.x, global_position.z - pn.global_position.z).length()
			if d < best_d:
				best_d = d
				best = pn
	if best != null:
		best.set("chef_noticed", true)
	return best


func _sweep_nearby_trash_on_contact() -> void:
	## While Chef is in broom-sweeping mode, ANY loose trash, tipped bin, or broken plant touching Chef vanishes immediately!
	if not is_inside_tree() or get_tree() == null:
		return
	var sweep_r := 1.32
	for item in get_tree().get_nodes_in_group("carryable_items"):
		if not is_instance_valid(item) or not (item is Node3D):
			continue
		# Never sweep mission-critical tools/keys!
		if item.is_in_group("carryable_keys") or item.is_in_group("screwdriver_items") or item.is_in_group("lighter_items"):
			continue
		if "carry_state" in item and int(item.get("carry_state")) != CarryableItem.CarryState.ON_GROUND:
			continue
		var ip := (item as Node3D).global_position
		if Vector2(global_position.x - ip.x, global_position.z - ip.z).length() <= sweep_r and ip.y <= 0.55:
			item.set("carry_state", CarryableItem.CarryState.CONSUMED)
			(item as Node3D).visible = false
	for b in get_tree().get_nodes_in_group("tipping_trash_bins"):
		if is_instance_valid(b) and b is Node3D and bool(b.get("is_tipped")):
			var bp := (b as Node3D).global_position
			if Vector2(global_position.x - bp.x, global_position.z - bp.z).length() <= sweep_r:
				if b.has_method("clean_up_by_chef"):
					b.call("clean_up_by_chef")
	for p in get_tree().get_nodes_in_group("potted_plants"):
		if is_instance_valid(p) and p is Node3D and bool(p.get("is_broken")):
			var pp := (p as Node3D).global_position
			if Vector2(global_position.x - pp.x, global_position.z - pp.z).length() <= sweep_r:
				if p.has_method("clean_up_by_chef"):
					p.call("clean_up_by_chef")


func _update_mess_cleanup(delta: float) -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	# Interrupt cleanup immediately if Chef spots the Mouse (CHASE / GRAB)!
	if current_state in [AIState.CHASE, AIState.GRAB_ATTEMPT, AIState.HIGH_GRAB_ATTEMPT, AIState.HOLDING_PLAYER, AIState.STUNNED]:
		if not _cleanup_type.is_empty():
			_cleanup_type = ""
			_cleanup_target_node = null
			_clear_broom_visual()
			_set_carried_gas_visual(false)
		return false

	if _cleanup_type.is_empty():
		if current_state != AIState.PATROL or is_blackout_mode:
			return false
		# 1. Spot broken potted plant within 5.5m -> annoyed (+1.2) & go grab broom from Janitor Closet!
		for p in get_tree().get_nodes_in_group("potted_plants"):
			if is_instance_valid(p) and p is Node3D and bool(p.get("is_broken")) and not bool(p.get("chef_noticed")):
				var d := Vector2(global_position.x - (p as Node3D).global_position.x, global_position.z - (p as Node3D).global_position.z).length()
				if d <= 5.5:
					p.set("chef_noticed", true)
					add_annoyance_delta(1.2, "Thấy chậu cây vỡ")
					_adaptive_mess_lures += 1
					_adaptive_last_mess_pos = (p as Node3D).global_position
					_cleanup_type = "plant_broom"
					_cleanup_stage = 0
					_cleanup_timer = 0.0
					_cleanup_stage_elapsed = 0.0
					_cleanup_stuck_timer = 0.0
					_cleanup_target_node = p as Node3D
					return true
		# 2. Spot tipped trash bin within 5.5m -> annoyed (+0.8) & fetch cleaning gear from Storage before cleaning!
		for b in get_tree().get_nodes_in_group("tipping_trash_bins"):
			if is_instance_valid(b) and b is Node3D and bool(b.get("is_tipped")) and not bool(b.get("chef_noticed")):
				var d := Vector2(global_position.x - (b as Node3D).global_position.x, global_position.z - (b as Node3D).global_position.z).length()
				if d <= 5.5:
					b.set("chef_noticed", true)
					add_annoyance_delta(0.8, "Thấy thùng rác đổ")
					_adaptive_mess_lures += 1
					_adaptive_last_mess_pos = (b as Node3D).global_position
					_cleanup_type = "trash_bend"
					_cleanup_stage = 0
					_cleanup_timer = 0.0
					_cleanup_stage_elapsed = 0.0
					_cleanup_stuck_timer = 0.0
					_cleanup_target_node = b as Node3D
					return true
		# 2b. Spot overflowing Sink Faucet within 6.5m -> fetch mop/broom from Storage, mop up water & shut off faucet!
		for f in get_tree().get_nodes_in_group("sink_faucets"):
			if is_instance_valid(f) and f is Node3D and bool(f.get("is_overflowing")) and not bool(f.get("chef_noticed")):
				var fpos: Vector3 = f.call("get_puddle_world_pos") if f.has_method("get_puddle_world_pos") else (f as Node3D).global_position
				var d := Vector2(global_position.x - fpos.x, global_position.z - fpos.z).length()
				if d <= 6.5:
					f.set("chef_noticed", true)
					add_annoyance_delta(1.0, "Thấy bồn rửa tràn nước")
					_adaptive_mess_lures += 1
					_adaptive_last_mess_pos = fpos
					_cleanup_type = "faucet_mop"
					_cleanup_stage = 0
					_cleanup_timer = 0.0
					_cleanup_stage_elapsed = 0.0
					_cleanup_stuck_timer = 0.0
					_cleanup_target_node = f as Node3D
					return true
		# 3. Spot displaced Gas Canister when lights are ON -> put it back beside the Stove!
		for g in get_tree().get_nodes_in_group("gas_canisters"):
			if is_instance_valid(g) and g is Node3D and g.has_method("is_displaced") and bool(g.call("is_displaced")):
				var d := Vector2(global_position.x - (g as Node3D).global_position.x, global_position.z - (g as Node3D).global_position.z).length()
				if d <= 5.5:
					_cleanup_type = "gas_return"
					_cleanup_stage = 0
					_cleanup_timer = 0.0
					_cleanup_stage_elapsed = 0.0
					_cleanup_stuck_timer = 0.0
					_cleanup_target_node = g as Node3D
					return true
		# 4. Restock exploded Gas Canister after 30s -> fetch a spare from Storage & place beside Stove!
		for g in get_tree().get_nodes_in_group("gas_canisters"):
			if is_instance_valid(g) and g is Node3D and g.has_method("needs_chef_restock") and bool(g.call("needs_chef_restock")):
				_cleanup_type = "gas_restock"
				_cleanup_stage = 0
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
				_cleanup_target_node = g as Node3D
				return true
		return false

	# Active cleanup chore execution (Stage 3/4 of plant_broom & Stage 3 of trash_bend/faucet_mop don't require a target node!)
	var target_optional := (_cleanup_type == "plant_broom" and _cleanup_stage >= 3) or (_cleanup_type in ["trash_bend", "faucet_mop"] and _cleanup_stage >= 3)
	if not target_optional:
		if _cleanup_target_node == null or not is_instance_valid(_cleanup_target_node):
			_abort_cleanup_chore()
			return false

	_cleanup_stage_elapsed += delta
	_cleanup_total_timer += delta
	# Hard failsafe: never allow ANY broom/cleanup chore to exceed 22s total!
	if _cleanup_total_timer >= 22.0:
		if _cleanup_target_node != null and is_instance_valid(_cleanup_target_node) and _cleanup_target_node.has_method("clean_up_by_chef"):
			_cleanup_target_node.call("clean_up_by_chef")
		_cleanup_total_timer = 0.0
		_abort_cleanup_chore()
		return false
	var is_walking_cleanup := not (_cleanup_type in ["plant_broom", "trash_bend", "faucet_mop"] and _cleanup_stage == 2)
	if is_walking_cleanup:
		var moved_xz := Vector2(global_position.x - _cleanup_last_pos.x, global_position.z - _cleanup_last_pos.z).length()
		if moved_xz < 0.16 * delta:
			_cleanup_stuck_timer += delta
			if _cleanup_stuck_timer >= 2.0:
				# Gentle nudge back toward open floor & advance stage immediately so Chef never stays wedged!
				if _cleanup_target_node != null and is_instance_valid(_cleanup_target_node) and _cleanup_target_node.has_method("clean_up_by_chef"):
					_cleanup_target_node.call("clean_up_by_chef")
				_cleanup_total_timer = 0.0
				_abort_cleanup_chore()
				return false
		else:
			_cleanup_stuck_timer = maxf(_cleanup_stuck_timer - delta * 2.5, 0.0)
	else:
		_cleanup_stuck_timer = 0.0
	_cleanup_last_pos = global_position

	# Auto-sweep ANY loose trash, broken plant, or tipped trash bin touching Chef while in broom mode!
	if _broom_sprite != null and is_instance_valid(_broom_sprite) and _broom_sprite.visible:
		_sweep_nearby_trash_on_contact()

	# Unified walkable Storage tool pickup point right outside Janitor Closet (never gets wedged in doorway!)
	var storage_tool_pt := Vector3(3.2, 0.0, -10.8)

	if _cleanup_type == "plant_broom":
		if _cleanup_stage == 0:
			# Walk into Storage/Janitor corner to fetch broom (gives observant player a chance to sneak!)
			move_toward_target(storage_tool_pt, walk_speed * 1.1, delta, ChefBillboard.AnimState.WALK, false)
			var dist_j := Vector2(global_position.x - storage_tool_pt.x, global_position.z - storage_tool_pt.z).length()
			if dist_j <= 1.65 or _cleanup_stage_elapsed >= 11.0 or _cleanup_stuck_timer >= 2.5:
				_cleanup_stage = 1
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 1:
			# Walk to broken plant carrying 8-dir broom
			var tpos := _cleanup_target_node.global_position
			move_toward_target(tpos, walk_speed * 1.05, delta, ChefBillboard.AnimState.WALK, false)
			_update_broom_8dir_anim(delta)
			var dist_p := Vector2(global_position.x - tpos.x, global_position.z - tpos.z).length()
			if dist_p <= 1.70 or (_cleanup_stage_elapsed >= 10.0 and dist_p <= 3.5) or _cleanup_stuck_timer >= 2.5:
				_cleanup_stage = 2
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
			elif _cleanup_stage_elapsed >= 13.0:
				if _cleanup_target_node.has_method("clean_up_by_chef"):
					_cleanup_target_node.call("clean_up_by_chef")
				_abort_cleanup_chore()
				return false
		elif _cleanup_stage == 2:
			velocity = Vector3.ZERO
			actual_horizontal_speed = 0.0
			_update_broom_8dir_anim(delta)
			_cleanup_timer += delta
			if _cleanup_timer >= 2.4:
				if _cleanup_target_node and is_instance_valid(_cleanup_target_node) and _cleanup_target_node.has_method("clean_up_by_chef"):
					_cleanup_target_node.call("clean_up_by_chef")
				var cleaned_plant_pos := _adaptive_last_mess_pos
				var next_broken := _find_next_broken_plant()
				if next_broken != null:
					_cleanup_target_node = next_broken
					_cleanup_stage = 1
					_cleanup_timer = 0.0
					_cleanup_stage_elapsed = 0.0
					_cleanup_stuck_timer = 0.0
				else:
					_cleanup_target_node = null
					if _adaptive_mess_lures >= 3 and _trigger_adaptive_nearby_hidespot_check(cleaned_plant_pos):
						return true
					_cleanup_stage = 3
					_cleanup_timer = 0.0
					_cleanup_stage_elapsed = 0.0
					_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 3:
			# Brief sweep check then return broom to Storage (timeout-guarded!)
			var inspect_pt := Vector3(8.5, 0.0, -2.5)
			move_toward_target(inspect_pt, walk_speed * 0.95, delta, ChefBillboard.AnimState.WALK, false)
			_update_broom_8dir_anim(delta)
			var spotted := _find_next_broken_plant()
			if spotted != null:
				_cleanup_target_node = spotted
				_cleanup_stage = 1
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
				return true
			if Vector2(global_position.x - inspect_pt.x, global_position.z - inspect_pt.z).length() <= 1.65 or _cleanup_stage_elapsed >= 8.5 or _cleanup_stuck_timer >= 2.5:
				_cleanup_stage = 4
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 4:
			# Return broom to Storage/Janitor corner -> finish cleanly!
			move_toward_target(storage_tool_pt, walk_speed * 1.0, delta, ChefBillboard.AnimState.WALK, false)
			_update_broom_8dir_anim(delta)
			if Vector2(global_position.x - storage_tool_pt.x, global_position.z - storage_tool_pt.z).length() <= 1.75 or _cleanup_stage_elapsed >= 11.0 or _cleanup_stuck_timer >= 2.5:
				_abort_cleanup_chore()
		return true

	if _cleanup_type == "trash_bend":
		if _cleanup_stage == 0:
			# Habit: Chef walks into Storage first to fetch trash bag/broom before cleaning tipped bin!
			move_toward_target(storage_tool_pt, walk_speed * 1.08, delta, ChefBillboard.AnimState.WALK, false)
			if Vector2(global_position.x - storage_tool_pt.x, global_position.z - storage_tool_pt.z).length() <= 1.65 or _cleanup_stage_elapsed >= 11.0 or _cleanup_stuck_timer >= 2.5:
				_cleanup_stage = 1
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 1:
			var tpos := _cleanup_target_node.global_position
			move_toward_target(tpos, walk_speed * 1.05, delta, ChefBillboard.AnimState.WALK, false)
			_update_broom_8dir_anim(delta)
			var dist_b := Vector2(global_position.x - tpos.x, global_position.z - tpos.z).length()
			if dist_b <= 1.70 or (_cleanup_stage_elapsed >= 10.0 and dist_b <= 3.5) or _cleanup_stuck_timer >= 2.5:
				_cleanup_stage = 2
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
			elif _cleanup_stage_elapsed >= 13.0:
				if _cleanup_target_node.has_method("clean_up_by_chef"):
					_cleanup_target_node.call("clean_up_by_chef")
				_abort_cleanup_chore()
				return false
		elif _cleanup_stage == 2:
			velocity = Vector3.ZERO
			actual_horizontal_speed = 0.0
			_update_broom_8dir_anim(delta)
			_cleanup_timer += delta
			if _cleanup_timer >= 1.8:
				if _cleanup_target_node.has_method("clean_up_by_chef"):
					_cleanup_target_node.call("clean_up_by_chef")
				var cleaned_pos := _adaptive_last_mess_pos
				_cleanup_target_node = null
				if _adaptive_mess_lures >= 3 and _trigger_adaptive_nearby_hidespot_check(cleaned_pos):
					return true
				_cleanup_stage = 3
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 3:
			# Walk back to Storage to put cleaning tools away (timeout-guarded!)
			move_toward_target(storage_tool_pt, walk_speed * 1.0, delta, ChefBillboard.AnimState.WALK, false)
			_update_broom_8dir_anim(delta)
			if Vector2(global_position.x - storage_tool_pt.x, global_position.z - storage_tool_pt.z).length() <= 1.75 or _cleanup_stage_elapsed >= 11.0 or _cleanup_stuck_timer >= 2.5:
				_abort_cleanup_chore()
		return true

	if _cleanup_type == "faucet_mop":
		if _cleanup_stage == 0:
			# Walk into Storage to grab mop/broom for overflowing sink!
			move_toward_target(storage_tool_pt, walk_speed * 1.1, delta, ChefBillboard.AnimState.WALK, false)
			if Vector2(global_position.x - storage_tool_pt.x, global_position.z - storage_tool_pt.z).length() <= 1.65 or _cleanup_stage_elapsed >= 11.0 or _cleanup_stuck_timer >= 2.5:
				_cleanup_stage = 1
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 1:
			var tpos: Vector3 = _cleanup_target_node.call("get_puddle_world_pos") if _cleanup_target_node.has_method("get_puddle_world_pos") else _cleanup_target_node.global_position
			move_toward_target(tpos, walk_speed * 1.05, delta, ChefBillboard.AnimState.WALK, false)
			_update_broom_8dir_anim(delta)
			var dist_f := Vector2(global_position.x - tpos.x, global_position.z - tpos.z).length()
			if dist_f <= 1.75 or (_cleanup_stage_elapsed >= 10.0 and dist_f <= 3.5) or _cleanup_stuck_timer >= 2.5:
				_cleanup_stage = 2
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
			elif _cleanup_stage_elapsed >= 13.0:
				if _cleanup_target_node.has_method("clean_up_by_chef"):
					_cleanup_target_node.call("clean_up_by_chef")
				_abort_cleanup_chore()
				return false
		elif _cleanup_stage == 2:
			velocity = Vector3.ZERO
			actual_horizontal_speed = 0.0
			_update_broom_8dir_anim(delta)
			_cleanup_timer += delta
			if _cleanup_timer >= 2.2:
				if _cleanup_target_node and is_instance_valid(_cleanup_target_node) and _cleanup_target_node.has_method("clean_up_by_chef"):
					_cleanup_target_node.call("clean_up_by_chef")
				var cleaned_pos := _adaptive_last_mess_pos
				_cleanup_target_node = null
				if _adaptive_mess_lures >= 3 and _trigger_adaptive_nearby_hidespot_check(cleaned_pos):
					return true
				_cleanup_stage = 3
				_cleanup_timer = 0.0
				_cleanup_stage_elapsed = 0.0
				_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 3:
			move_toward_target(storage_tool_pt, walk_speed * 1.0, delta, ChefBillboard.AnimState.WALK, false)
			_update_broom_8dir_anim(delta)
			if Vector2(global_position.x - storage_tool_pt.x, global_position.z - storage_tool_pt.z).length() <= 1.75 or _cleanup_stage_elapsed >= 11.0 or _cleanup_stuck_timer >= 2.5:
				_abort_cleanup_chore()
		return true

	if _cleanup_type == "gas_return":
		var tpos := _cleanup_target_node.global_position
		move_toward_target(tpos, walk_speed * 1.1, delta, ChefBillboard.AnimState.WALK, false)
		if Vector2(global_position.x - tpos.x, global_position.z - tpos.z).length() <= 1.50 or _cleanup_stage_elapsed >= 14.0 or _cleanup_stuck_timer >= 4.0:
			if _cleanup_target_node.has_method("return_to_stove_by_chef"):
				_cleanup_target_node.call("return_to_stove_by_chef")
			_abort_cleanup_chore()
		return true

	if _cleanup_type == "gas_restock":
		if _cleanup_stage == 0:
			var storage_pt := Vector3(12.6, 0.0, -8.8)
			var d_st := Vector2(global_position.x - storage_pt.x, global_position.z - storage_pt.z).length()
			if d_st > 1.50 and _cleanup_stage_elapsed < 14.0 and _cleanup_stuck_timer < 4.0:
				move_toward_target(storage_pt, walk_speed * 1.1, delta, ChefBillboard.AnimState.WALK, false)
			else:
				velocity = Vector3.ZERO
				actual_horizontal_speed = 0.0
				_cleanup_timer += delta
				if _cleanup_timer >= 0.6:
					_set_carried_gas_visual(true)
					_cleanup_stage = 1
					_cleanup_timer = 0.0
					_cleanup_stage_elapsed = 0.0
					_cleanup_stuck_timer = 0.0
		elif _cleanup_stage == 1:
			var origin_pt: Vector3 = Vector3(10.85, 0.0, -5.85)
			if _cleanup_target_node.has_method("get_origin_pos"):
				origin_pt = _cleanup_target_node.call("get_origin_pos") as Vector3
			_set_carried_gas_visual(true)
			var d_or := Vector2(global_position.x - origin_pt.x, global_position.z - origin_pt.z).length()
			if d_or > 1.55 and _cleanup_stage_elapsed < 14.0 and _cleanup_stuck_timer < 4.0:
				move_toward_target(origin_pt, walk_speed * 1.0, delta, ChefBillboard.AnimState.WALK, false)
			else:
				velocity = Vector3.ZERO
				actual_horizontal_speed = 0.0
				_cleanup_timer += delta
				if _cleanup_timer >= 0.4:
					if _cleanup_target_node.has_method("restock_by_chef"):
						_cleanup_target_node.call("restock_by_chef")
					_abort_cleanup_chore()
		return true
	return false


func _abort_cleanup_chore() -> void:
	_cleanup_type = ""
	_cleanup_stage = 0
	_cleanup_timer = 0.0
	_cleanup_stage_elapsed = 0.0
	_cleanup_stuck_timer = 0.0
	_cleanup_target_node = null
	_broom_seen_this_trip = false
	_clear_broom_visual()
	_set_carried_gas_visual(false)
	if billboard:
		billboard.set_posture_pose("NORMAL")


func _trigger_adaptive_nearby_hidespot_check(around_pos: Vector3) -> bool:
	## Adaptive AI: after being lured by > 2 messes/spills, Chef grows suspicious and sweeps the closest nearby HideZone!
	if not is_inside_tree() or get_tree() == null:
		return false
	var best_hide: Node3D = null
	var best_dist := 6.5
	for hz in get_tree().get_nodes_in_group("hide_zones"):
		if is_instance_valid(hz) and hz is Node3D:
			var d := Vector2((hz as Node3D).global_position.x - around_pos.x, (hz as Node3D).global_position.z - around_pos.z).length()
			if d < best_dist:
				best_dist = d
				best_hide = hz as Node3D
	if best_hide == null:
		return false
	_abort_cleanup_chore()
	_hide_target_pos = best_hide.global_position
	var svs := get_tree().get_first_node_in_group("subconscious_voice")
	if svs and svs.has_method("play_cue"):
		svs.call("play_cue", "chef_adapt_hidecheck", false)
	transition_to(AIState.CHECK_HIDESPOT)
	return true


func _check_adaptive_timer_unplug(delta: float) -> void:
	if _adaptive_timer_cooldown > 0.0:
		_adaptive_timer_cooldown = maxf(_adaptive_timer_cooldown - delta, 0.0)
	if _adaptive_timer_lures < 3 or _adaptive_last_timer_ref == null or not is_instance_valid(_adaptive_last_timer_ref):
		return
	if _adaptive_last_timer_ref.has_method("is_disabled_by_chef") and bool(_adaptive_last_timer_ref.call("is_disabled_by_chef")):
		_adaptive_last_timer_ref = null
		return
	var d := Vector2(global_position.x - _adaptive_last_timer_ref.global_position.x, global_position.z - _adaptive_last_timer_ref.global_position.z).length()
	if d <= 2.4:
		if _adaptive_last_timer_ref.has_method("disable_by_chef"):
			_adaptive_last_timer_ref.call("disable_by_chef")
		_adaptive_last_timer_ref = null
		var svs := get_tree().get_first_node_in_group("subconscious_voice") if (is_inside_tree() and get_tree() != null) else null
		if svs and svs.has_method("play_cue"):
			svs.call("play_cue", "chef_adapt_timer", false)
		var hud := get_tree().get_first_node_in_group("hud") if (is_inside_tree() and get_tree() != null) else null
		var am := get_node_or_null("/root/AudioManager")
		if hud and hud.has_method("show_notification"):
			var msg: String = str(am.call("tr_pair",
				"⚡ Đầu bếp đã rút điện đồng hồ hẹn giờ vì bị lừa quá nhiều lần!",
				"⚡ The Chef unplugged the kitchen timer after being tricked too many times!"
			)) if (am and am.has_method("tr_pair")) else "⚡ Đầu bếp đã rút điện đồng hồ hẹn giờ!"
			hud.call("show_notification", msg, 4.0)


func _step_annoyance_tracking(delta: float) -> void:
	_check_adaptive_timer_unplug(delta)
	if _annoyance_system == null:
		return
	_annoyance_system.step_cooldown(delta)
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		_annoyance_system.sync_from_game_manager(gm)
	if current_state == AIState.CHASE:
		_annoyance_system.add_chase_time(delta)
		if billboard and _chase_skill_tree:
			billboard.modulate = _chase_skill_tree.get_chase_rage_tint()
	elif billboard and billboard.modulate != Color.WHITE:
		billboard.modulate = Color.WHITE
	if _prediction_skill_tree != null:
		var lvl := _annoyance_system.annoyance_level
		var trap_positions: Array[Vector3] = []
		for t in _active_traps:
			if is_instance_valid(t):
				trap_positions.append(t.global_position)
		_prediction_skill_tree.evaluate_milestone_trap_wave(lvl, get_world_3d().direct_space_state if get_world_3d() else null, last_known_player_pos, last_known_move_dir * 2.4, trap_positions)


func _update_footstep_rumble(delta: float) -> void:
	if actual_horizontal_speed < min_walk_anim_speed or is_peeking_low:
		_footstep_timer = 0.0
		return
	var spd_mult := _chase_skill_tree.get_current_speed_multiplier() if _chase_skill_tree else 1.0
	var is_running := current_state == AIState.CHASE or actual_horizontal_speed >= run_speed * spd_mult * 0.78
	var step_interval := (0.28 if is_running else 0.48) / clampf(spd_mult, 1.0, 2.0)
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
			if _state_patrol:
				_state_patrol.physics_update(self, delta)
			else:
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
		AIState.COOLDOWN_CURSE:
			if _state_cooldown_curse:
				_state_cooldown_curse.physics_update(self, delta)
			else:
				step_cooldown_curse_behavior(delta)
		AIState.TRAP_AMBUSH:
			if _state_trap_ambush:
				_state_trap_ambush.physics_update(self, delta)
			else:
				step_trap_ambush_behavior(delta, 0.0, 5.0)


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


func set_blackout_active(active: bool) -> void:
	is_blackout_active = active
	is_blackout_mode = active
	if _suspicion:
		_suspicion.set_blackout_hearing_multiplier(blackout_hearing_multiplier if active else 1.0)


func get_effective_vision_range() -> float:
	if not is_blackout_active and not is_blackout_mode:
		return vision_range
	if _mouse != null and is_instance_valid(_mouse) and is_inside_tree() and get_tree() != null:
		for light_node in get_tree().get_nodes_in_group("residual_light_source"):
			if not is_instance_valid(light_node) or not (light_node is Node3D):
				continue
			var n3 := light_node as Node3D
			var r := float(n3.get_meta("residual_light_radius", 2.2))
			if Vector2(_mouse.global_position.x - n3.global_position.x, _mouse.global_position.z - n3.global_position.z).length() <= r:
				return blackout_lit_vision_range
	return blackout_vision_range


func is_mouse_visible_now() -> bool:
	return _suspicion != null and _suspicion.is_player_in_sight


func on_power_restored_at_breaker(breaker_pos: Vector3, total_blackouts: int) -> void:
	_last_breaker_pos = breaker_pos
	_pending_breaker_restore = false
	if total_blackouts >= blackout_escalation_threshold:
		_ambush_target_pos = Vector3(breaker_pos.x, 0.0, breaker_pos.z + 1.05)
		_ambush_reason = "breaker"
		transition_to(AIState.TRAP_AMBUSH)
	else:
		_curse_context = "breaker"
		transition_to(AIState.COOLDOWN_CURSE)


func evaluate_vision(delta: float) -> bool:
	if _mouse == null or _suspicion == null:
		return false
	if _chase_disengage_timer > 0.0:
		if _suspicion.is_player_in_sight:
			_suspicion.set_player_in_sight(false, _mouse.global_position)
		return false

	if _mouse.is_in_mouse_tunnel():
		if _virtual_mouse != null and _virtual_mouse.is_synced_to_real:
			_virtual_mouse.stop_at_tunnel_entrance(_mouse.global_position)
		saw_mouse_enter_hide = false
		if _suspicion.is_player_in_sight:
			_suspicion.set_player_in_sight(false, _mouse.global_position)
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

	var effective_vision_range := get_effective_vision_range()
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
	if _mouse.is_in_mouse_tunnel():
		return result

	var mouse_center := _mouse.get_body_center_global_position()
	var to_mouse := mouse_center - global_position
	var dist_xz := Vector2(to_mouse.x, to_mouse.z).length()
	if to_mouse.length() > get_effective_vision_range():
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


func force_repath_and_nudge(target_pos: Vector3 = Vector3.INF) -> void:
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
	_push_nearby_props_away()
	if use_grid_pathfinder and _grid_pathfinder != null and _grid_pathfinder.is_built() and target_pos != Vector3.INF:
		var safe_start := _grid_pathfinder.get_nearest_walkable_world_pos(global_position, get_world_3d())
		_cached_2d_path = _grid_pathfinder.find_shortest_path(safe_start, target_pos, get_world_3d())
		_cached_2d_path_idx = _pick_safe_path_start_index(_cached_2d_path)


func _pick_safe_path_start_index(path: PackedVector3Array) -> int:
	if path.size() <= 1:
		return 0
	var d0 := Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length()
	if d0 <= 0.20:
		return 1
	if _grid_pathfinder != null and _grid_pathfinder.is_built():
		# Never skip path[0] when Chef is pressed against a table/wall corner!
		if _grid_pathfinder.is_segment_walkable(global_position, path[1]):
			return 1
	return 0


func _shove_blocking_props() -> void:
	var count := get_slide_collision_count()
	for i in range(count):
		var col_info := get_slide_collision(i)
		if col_info == null:
			continue
		var collider := col_info.get_collider()
		if collider is PushableProp:
			var prop := collider as PushableProp
			var away := Vector3(prop.global_position.x - global_position.x, 0.0, prop.global_position.z - global_position.z)
			if away.length_squared() < 0.0001:
				away = Vector3(sin(billboard.facing_angle_rad), 0.0, cos(billboard.facing_angle_rad)) if billboard else Vector3.RIGHT
			else:
				away = away.normalized()
			var tangent := Vector3(-away.z, 0.0, away.x) * _nudge_sign
			var impulse_dir := (away * 0.65 + tangent * 0.75).normalized()
			prop.apply_central_impulse(impulse_dir * minf(prop.mass * 2.2, 3.0))


func _push_nearby_props_away() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var root := get_tree().current_scene
	if root == null:
		return
	for node in root.find_children("*", "PushableProp", true, false):
		if node is PushableProp and is_instance_valid(node):
			var prop := node as PushableProp
			var d_vec := Vector3(prop.global_position.x - global_position.x, 0.0, prop.global_position.z - global_position.z)
			var dist := d_vec.length()
			if dist <= 1.25:
				var dir := d_vec.normalized() if dist > 0.01 else Vector3.RIGHT
				var side := Vector3(-dir.z, 0.0, dir.x) * _nudge_sign
				prop.apply_central_impulse((dir * 0.55 + side * 0.85).normalized() * minf(prop.mass * 2.4, 3.2))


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

		var is_chase_state := (current_state == AIState.CHASE)
		var reach_stop: bool = (bool(reach["is_unreachable"]) and dist_to_reachable <= edge_stop_distance) or (nav_finished and (not same_floor_exposed or dist_to_raw <= 0.85))
		var obstacle_edge_stop: bool = (bool(reach["is_high"]) or bool(reach["is_hide"])) and (front_blocked or hide_edge_hit)
		var inspect_wall_stop: bool = (not is_chase_state) and ((bool(reach["is_wall_adjacent"]) and dist_to_reachable <= edge_stop_distance + 0.15) or (front_blocked and dist_to_raw <= 1.85))
		if reach_stop or obstacle_edge_stop or inspect_wall_stop:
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
	if current_state == AIState.CHASE and same_floor_exposed and ((bool(reach["is_wall_adjacent"]) and dist_to_reachable <= edge_stop_distance) or (nav_finished and dist_to_raw > 0.85 and dist_to_raw <= 2.1)):
		steer_target = Vector3(target_pos.x, global_position.y, target_pos.z)
	elif use_grid_pathfinder and _grid_pathfinder != null and _grid_pathfinder.is_built():
		_path_recalc_timer -= delta
		var goal_moved := Vector2(effective_target.x - _last_path_goal.x, effective_target.z - _last_path_goal.z).length() > 0.35
		var off_current_wp := false
		if not _cached_2d_path.is_empty() and _cached_2d_path_idx < _cached_2d_path.size():
			var cur_wp_pt := _cached_2d_path[_cached_2d_path_idx]
			off_current_wp = Vector2(cur_wp_pt.x - global_position.x, cur_wp_pt.z - global_position.z).length() > 1.35
		var recalc_period := grid_path_recalc_interval if current_state == AIState.CHASE else 1.15
		if _cached_2d_path.is_empty() or goal_moved or off_current_wp or (_path_recalc_timer <= 0.0 and _nudge_timer <= 0.0):
			_path_recalc_timer = recalc_period
			_last_path_goal = effective_target
			_cached_2d_path = _grid_pathfinder.find_shortest_path(global_position, effective_target, get_world_3d())
			_cached_2d_path_idx = _pick_safe_path_start_index(_cached_2d_path)

		while _cached_2d_path_idx < _cached_2d_path.size() - 1:
			var wp := _cached_2d_path[_cached_2d_path_idx]
			var next_wp := _cached_2d_path[_cached_2d_path_idx + 1]
			var reach_r := grid_waypoint_reach_dist
			# Require tighter arrival on corners/turns so Chef never cuts across table edges!
			var to_wp := Vector2(wp.x - global_position.x, wp.z - global_position.z)
			var seg_next := Vector2(next_wp.x - wp.x, next_wp.z - wp.z)
			if to_wp.length_squared() > 0.002 and seg_next.length_squared() > 0.002:
				if to_wp.normalized().dot(seg_next.normalized()) < 0.85:
					reach_r = 0.16
			if to_wp.length() <= reach_r:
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
	if _wall_slide_timer > 0.0:
		_wall_slide_timer = maxf(_wall_slide_timer - delta, 0.0)
	if to_steer.length() > 0.02:
		var dir_xz := to_steer.normalized()
		# Static table/wall edge glide assist: if pushing into a recent wall normal, peel off cleanly along tangent!
		if _wall_slide_timer > 0.0 and _wall_slide_normal.length_squared() > 0.5:
			var into_wall := dir_xz.dot(_wall_slide_normal)
			if into_wall < -0.10:
				var tangent := dir_xz - _wall_slide_normal * into_wall
				var glide := tangent + _wall_slide_normal * 0.42
				if glide.length_squared() > 0.01:
					dir_xz = glide.normalized()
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
	_shove_blocking_props()
	# Detect static table/wall side contact so next frame glides off the edge instead of snagging
	for sc_i in range(get_slide_collision_count()):
		var sc_info := get_slide_collision(sc_i)
		if sc_info == null:
			continue
		var sc_n := sc_info.get_normal()
		if absf(sc_n.y) < 0.65:
			var sc_col := sc_info.get_collider()
			if not (sc_col is PushableProp) and not (_grid_pathfinder != null and _grid_pathfinder._is_unlocked_door_collider(sc_col)):
				var n_xz := Vector2(sc_n.x, sc_n.z)
				if n_xz.length_squared() > 0.05:
					_wall_slide_normal = n_xz.normalized()
					_wall_slide_timer = 0.22
					break
	var moved_xz := Vector2(global_position.x - pos_before.x, global_position.z - pos_before.z).length()
	actual_horizontal_speed = moved_xz / maxf(delta, 0.0001)
	if moved_xz < 0.0005:
		actual_horizontal_speed = 0.0

	if to_steer.length() > 0.2:
		var progress_from_anchor := Vector2(global_position.x - _stuck_anchor_pos.x, global_position.z - _stuck_anchor_pos.z).length()
		if progress_from_anchor < anti_stuck_min_move:
			_stuck_timer += delta
			if _stuck_timer >= anti_stuck_time:
				if _stuck_recovery_attempts < 3:
					_stuck_recovery_attempts += 1
					force_repath_and_nudge(effective_target)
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
	if _has_pending_sound and not _pending_breaker_restore:
		stop_moving(delta)
		_face_position_xz(_pending_sound_origin, delta)
		_sound_reaction_timer -= delta
		if _sound_reaction_timer <= 0.0:
			var target_pt := _pending_sound_origin
			var other_room := _pending_sound_from_other_room
			_has_pending_sound = false
			_investigate_target = target_pt
			_investigate_from_other_room = other_room
			last_known_player_pos = target_pt
			_arrived_at_investigate = false
			_investigate_timer = 0.0
			_hide_check_rolled = false
			_cached_2d_path = PackedVector3Array()
			transition_to(AIState.INVESTIGATE)
		return
	if _suspicion and _suspicion.suspicion >= _suspicion.suspicious_threshold and not _pending_breaker_restore:
		transition_to(AIState.INVESTIGATE)
		return

	# Priority Schedule Task: if power is out, Chef ALWAYS walks to the BreakerStandPoint to flip it back on!
	var cur_walk_speed := _chase_skill_tree.get_walk_speed(walk_speed) if _chase_skill_tree else walk_speed
	if _pending_breaker_restore:
		var breaker_stand := _breaker_stand_pos if _breaker_stand_pos != Vector3.ZERO else Vector3(_breaker_restore_pos.x, 0.0, _breaker_restore_pos.z + 1.25)
		var dist_stand := move_toward_target(breaker_stand, cur_walk_speed, delta, ChefBillboard.AnimState.WALK, false)
		var dist_breaker_raw := Vector2(global_position.x - _breaker_restore_pos.x, global_position.z - _breaker_restore_pos.z).length()
		if dist_stand <= 1.05 or dist_breaker_raw <= breaker_interact_reach:
			stop_moving(delta)
			_face_position_xz(_breaker_restore_pos, delta)
		elif is_stuck:
			_stuck_recovery_attempts = 0
			force_repath_and_nudge(breaker_stand)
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
	var annoyance_lvl := _annoyance_system.annoyance_level if _annoyance_system else 0
	var wp_pause := _state_patrol.get_waypoint_pause_duration(target, annoyance_lvl, pause_at_waypoint) if _state_patrol else pause_at_waypoint

	if to_target.length() <= waypoint_tolerance:
		_current_wp_idx = (_current_wp_idx + 1) % patrol_points.size()
		_pause_timer = wp_pause
		stop_moving(delta)
	else:
		var dist := move_toward_target(target, cur_walk_speed, delta, ChefBillboard.AnimState.WALK, false)
		if dist <= waypoint_tolerance or is_stuck:
			_current_wp_idx = (_current_wp_idx + 1) % patrol_points.size()
			_pause_timer = wp_pause
			stop_moving(delta)


func _process_investigate(delta: float) -> void:
	if _suspicion and _suspicion.suspicion >= 100.0:
		transition_to(AIState.CHASE)
		return
	if _pending_breaker_restore:
		transition_to(AIState.PATROL)
		return

	if _suspicion and _suspicion.is_player_in_sight and _mouse != null:
		_investigate_target = _mouse.global_position
		_arrived_at_investigate = false
		_investigate_timer = 0.0

	var move_speed := alert_investigate_speed if (_suspicion and _suspicion.suspicion >= _suspicion.alert_threshold) else investigate_speed

	if not _arrived_at_investigate:
		var dist := move_toward_target(_investigate_target, move_speed, delta, ChefBillboard.AnimState.WALK, true)
		if _pending_breaker_restore and is_stuck and dist > breaker_interact_reach:
			_stuck_recovery_attempts = 0
			force_repath_and_nudge(_investigate_target)
		elif dist <= waypoint_tolerance + 0.3 or stopped_at_edge or is_stuck:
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

	var cur_run_speed := _chase_skill_tree.get_chase_speed(run_speed) if _chase_skill_tree else run_speed
	move_toward_target(_last_chase_target, cur_run_speed, delta, ChefBillboard.AnimState.RUN, true)

	if mouse_too_high and _mouse != null:
		var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
		if dist_xz <= high_grab_horizontal_range + 1.15 or stopped_at_edge or is_stuck:
			_too_high_timer += delta
			_too_high_pace_phase += delta
			var glare_ang := get_facing_to_position(_mouse.global_position) + sin(_too_high_pace_phase * 2.8) * 0.35
			_set_facing_angle(lerp_angle(billboard.facing_angle_rad, glare_ang, minf(turn_speed * delta, 1.0)))
			set_alert_flash("HIDE_TELEGRAPH", _too_high_timer)
			if _too_high_timer >= too_high_frustration_time:
				_disengage_from_chase_loop()
				return
	else:
		_too_high_timer = 0.0

	var is_unreachable_chase := mouse_too_high or (_mouse != null and (_mouse.global_position.y - global_position.y >= high_grab_min_height or _mouse.is_hidden_in_hide_zone())) or stopped_at_edge or stopped_at_hide_edge or is_stuck
	if is_unreachable_chase:
		chase_loop_timer += delta
		_chase_loop_window_timer = chase_loop_window_sec
		if chase_loop_timer >= max_continuous_unreachable_chase_time:
			_disengage_from_chase_loop()
			return
	else:
		chase_loop_timer = maxf(chase_loop_timer - delta * 1.5, 0.0)

	var vm_in_low := (_virtual_mouse != null and _virtual_mouse.went_into_low_gap) or stopped_at_hide_edge or _is_near_hide_spot(_last_chase_target)
	if vm_in_low and (stopped_at_edge or stopped_at_hide_edge or is_stuck or _lose_sight_timer >= 0.45):
		var d_hide := Vector2(_last_chase_target.x - global_position.x, _last_chase_target.z - global_position.z).length()
		if d_hide <= 2.8 or stopped_at_edge or stopped_at_hide_edge or is_stuck:
			_hide_target_pos = _last_chase_target
			transition_to(AIState.CHECK_HIDESPOT)
			return

	var max_lose_time := hide_lose_sight_time if (_mouse != null and _mouse.is_hidden_in_hide_zone()) else lose_sight_time
	if _lose_sight_timer >= max_lose_time:
		if mouse_too_high:
			_disengage_from_chase_loop()
			return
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
			_handle_search_failed()


func _process_cross_room_search(delta: float) -> void:
	if _suspicion and _suspicion.is_player_in_sight and _suspicion.suspicion >= _suspicion.alert_threshold:
		transition_to(AIState.CHASE)
		return

	_cross_room_total_timer += delta
	if search_queue.is_empty() or _cross_room_total_timer >= max_search_duration:
		search_queue.clear()
		_handle_search_failed()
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
				chase_loop_count += 1
				_chase_loop_window_timer = chase_loop_window_sec
				if chase_loop_count >= max_chase_loop_count or chase_loop_timer >= max_continuous_unreachable_chase_time:
					_disengage_from_chase_loop()
					return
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
				chase_loop_count += 1
				_chase_loop_window_timer = chase_loop_window_sec
				if chase_loop_count >= max_chase_loop_count or chase_loop_timer >= max_continuous_unreachable_chase_time:
					_disengage_from_chase_loop()
					return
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
				saw_mouse_enter_hide = false
				chase_loop_count += 1
				_chase_loop_window_timer = chase_loop_window_sec
				if chase_loop_count >= max_chase_loop_count or chase_loop_timer >= max_continuous_unreachable_chase_time:
					_disengage_from_chase_loop()
					return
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


func trigger_banana_slip(duration: float = 3.5) -> void:
	if not ai_active or current_state == AIState.HOLDING_PLAYER:
		return
	_is_banana_slip_stun = true
	_banana_slip_duration = maxf(duration, 1.5)
	_stun_timer = 0.0
	velocity = Vector3.ZERO
	transition_to(AIState.STUNNED)
	if billboard:
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		billboard.set_posture_pose("SLIP_FALL")
	var slip_line := _pick_chef_mutter("banana_slip")
	if not slip_line.is_empty():
		chef_mutter_line.emit(slip_line, global_position, eavesdrop_radius)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", global_position, 14.0, 2.0, 0.05, 0.85)
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.45)


func knockout_by_wifi_robot(duration_sec: float = 180.0) -> void:
	## WiFi Vacuum Robot slams into Chef -> knocked out flat with spinning dizzy stars for 3 minutes (180s)!
	_abort_cleanup_chore()
	_nausea_active = false
	_wifi_knockout_active = true
	_wifi_knockout_duration = maxf(duration_sec, 10.0)
	_is_banana_slip_stun = false
	_stun_timer = 0.0
	velocity = Vector3.ZERO
	actual_horizontal_speed = 0.0
	if _suspicion:
		_suspicion.cool_down_to_patrol()
		_suspicion.clear_investigation_targets()
	transition_to(AIState.STUNNED)
	if billboard:
		billboard.visible = true
		billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
		billboard.set_posture_pose("SLIP_FALL")
	_set_dizzy_stars_visible(true)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", global_position, 22.0, 4.0, 0.05, 0.72)
	if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.65)


func _set_dizzy_stars_visible(show_stars: bool) -> void:
	if not show_stars:
		if _dizzy_stars_root and is_instance_valid(_dizzy_stars_root):
			_dizzy_stars_root.visible = false
		return
	if _dizzy_stars_root == null or not is_instance_valid(_dizzy_stars_root):
		_dizzy_stars_root = Node3D.new()
		_dizzy_stars_root.name = "ChefDizzyStars"
		_dizzy_stars_root.position = Vector3(0.0, 1.35, 0.0)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(1.0, 0.88, 0.20)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.80, 0.12)
		smat.emission_energy_multiplier = 2.4
		for i in 4:
			var star := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.11, 0.11, 0.11)
			star.mesh = bm
			var ang := float(i) * TAU / 4.0
			star.position = Vector3(cos(ang) * 0.42, 0.0, sin(ang) * 0.42)
			star.rotation_degrees = Vector3(45.0, float(i) * 45.0, 45.0)
			star.material_override = smat
			_dizzy_stars_root.add_child(star)
		add_child(_dizzy_stars_root)
	_dizzy_stars_root.visible = true


func _process_stunned(delta: float) -> void:
	stop_moving(delta)
	_stun_timer += delta
	if _wifi_knockout_active:
		if billboard:
			billboard.set_posture_pose("SLIP_FALL")
		_dizzy_star_t += delta
		if _dizzy_stars_root and is_instance_valid(_dizzy_stars_root):
			_dizzy_stars_root.visible = true
			_dizzy_stars_root.rotation.y += delta * 3.8
			_dizzy_stars_root.position.y = 1.30 + sin(_dizzy_star_t * 3.2) * 0.08
		set_alert_flash("", 0.0)
		if _stun_timer >= _wifi_knockout_duration:
			_wifi_knockout_active = false
			_set_dizzy_stars_visible(false)
			if billboard:
				billboard.set_posture_pose("NORMAL")
			transition_to(AIState.PATROL)
		return
	if billboard:
		billboard.set_posture_pose("SLIP_FALL" if _is_banana_slip_stun else "STUNNED")
	set_alert_flash("🍌 TRƯỢT NGÃ!" if _is_banana_slip_stun else "", 0.2 if _is_banana_slip_stun else 0.0)
	var limit := _banana_slip_duration if _is_banana_slip_stun else chef_stun_duration
	if _stun_timer >= limit:
		_is_banana_slip_stun = false
		if billboard:
			billboard.set_posture_pose("NORMAL")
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
			_reset_chase_loop_state()
			_chase_disengage_timer = 0.0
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


func cancel_hold_on_oob() -> void:
	if billboard:
		billboard.set_crushing(false)
	transition_to(AIState.PATROL)
	mouse_caught_finished.emit()


func get_raised_hand_world_pos() -> Vector3:
	return _get_raised_hand_world_pos()


func _get_raised_hand_world_pos() -> Vector3:
	var desired_pos: Vector3
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		desired_pos = global_position + Vector3(-1.12, 2.55, 0.12)
	else:
		var cam_right := cam.global_transform.basis.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized()
		var cam_fwd := -cam.global_transform.basis.z
		cam_fwd.y = 0.0
		cam_fwd = cam_fwd.normalized()
		# Align directly onto the cut wrist of the 3.28m-tall Chef's raised right arm
		desired_pos = global_position - cam_right * 1.12 + Vector3(0.0, 2.55, 0.0) - cam_fwd * 0.12

	desired_pos.x = clampf(desired_pos.x, SAFE_INNER_MIN_X, SAFE_INNER_MAX_X)
	desired_pos.z = clampf(desired_pos.z, SAFE_INNER_MIN_Z, SAFE_INNER_MAX_Z)
	desired_pos.y = clampf(desired_pos.y, 0.35, 3.65)

	if get_world_3d() != null:
		var space := get_world_3d().direct_space_state
		var torso_origin := Vector3(
			clampf(global_position.x, SAFE_INNER_MIN_X, SAFE_INNER_MAX_X),
			global_position.y + 1.35,
			clampf(global_position.z, SAFE_INNER_MIN_Z, SAFE_INNER_MAX_Z)
		)
		var q1 := PhysicsRayQueryParameters3D.create(torso_origin, desired_pos, 1, [get_rid()])
		q1.hit_from_inside = true
		var hit1: Dictionary = space.intersect_ray(q1)
		if not hit1.is_empty():
			var back_dir := (torso_origin - desired_pos)
			if back_dir.length_squared() > 0.0001:
				desired_pos = (hit1["position"] as Vector3) + back_dir.normalized() * 0.28

		var horiz_origin := Vector3(torso_origin.x, desired_pos.y, torso_origin.z)
		if horiz_origin.distance_squared_to(desired_pos) > 0.0025:
			var q2 := PhysicsRayQueryParameters3D.create(horiz_origin, desired_pos, 1, [get_rid()])
			q2.hit_from_inside = true
			var hit2: Dictionary = space.intersect_ray(q2)
			if not hit2.is_empty():
				var h_back := (horiz_origin - desired_pos)
				if h_back.length_squared() > 0.0001:
					desired_pos = (hit2["position"] as Vector3) + h_back.normalized() * 0.28

	desired_pos.x = clampf(desired_pos.x, SAFE_INNER_MIN_X, SAFE_INNER_MAX_X)
	desired_pos.z = clampf(desired_pos.z, SAFE_INNER_MIN_Z, SAFE_INNER_MAX_Z)
	desired_pos.y = clampf(desired_pos.y, 0.35, 3.65)
	return desired_pos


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
	elif mode == "AMBUSH":
		alert_indicator.text = "!!"
		alert_indicator.modulate = Color(0.95, 0.15, 0.15, 1.0) if pulse else Color(1.0, 0.45, 0.10, 1.0)
	elif mode == "CURSE":
		alert_indicator.text = "#@!"
		alert_indicator.modulate = Color(1.0, 0.72, 0.20, 1.0)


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
	if _chase_disengage_timer > 0.0:
		return
	if _annoyance_system:
		_annoyance_system.record_detection(false)
	if _prediction_skill_tree and _mouse != null:
		_prediction_skill_tree.record_detection_position(_mouse.global_position)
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
	var is_distraction := source_tag in ["prop_crash", "breaker_clack", "kitchen_timer", "mouse_trap_snap", "mouse_trap_disarm", "mouse_trap_lure_snap", "faucet_overflow", "mouse_high_fall"]

	# Adaptive AI tracking: remember repeated KitchenTimer lures (> 2 times -> Chef unplugs the timer on arrival!)
	if source_tag == "kitchen_timer" and _adaptive_timer_cooldown <= 0.0:
		_adaptive_timer_cooldown = 8.0
		_adaptive_timer_lures += 1
		if is_inside_tree() and get_tree() != null:
			var best_t: Node3D = null
			var best_td := 4.5
			for kt in get_tree().get_nodes_in_group("kitchen_timers"):
				if is_instance_valid(kt) and kt is Node3D:
					var td := (kt as Node3D).global_position.distance_to(origin)
					if td < best_td:
						best_td = td
						best_t = kt as Node3D
			_adaptive_last_timer_ref = best_t

	# ChefSuspicion._on_sound_emitted() already applies XZ jitter once; route directly to the heard position
	var heard_target := Vector3(origin.x, 0.0, origin.z + 0.95) if is_breaker else Vector3(origin.x, 0.0, origin.z)

	# If Chef is chasing but currently lost sight of the real mouse, a loud distraction redirects VirtualMouse!
	if current_state == AIState.CHASE:
		if is_distraction and not _suspicion.is_player_in_sight:
			if _virtual_mouse:
				_virtual_mouse.redirect_to_sound(heard_target, true)
			_last_chase_target = heard_target
			last_known_player_pos = heard_target
			_cached_2d_path = PackedVector3Array()
		return

	var dist := global_position.distance_to(origin)
	# During blackout, prioritize restoring the breaker unless the sound is a major lure or very close footsteps.
	# If the sound is the breaker itself, keep heading straight to _breaker_stand_pos instead of entering INVESTIGATE/SEARCH.
	if _pending_breaker_restore:
		if is_breaker:
			return
		if not is_distraction and dist > _suspicion.close_sound_detect_distance:
			return

	var sound_room := get_room_at_position(origin)
	var chef_room := get_room_at_position(global_position)
	var from_other_room := sound_room != null and chef_room != null and sound_room != chef_room

	# Never let distant footsteps interrupt SEARCH / CROSS_ROOM_SEARCH; only distractions or very close sounds redirect.
	if current_state in [AIState.SEARCH, AIState.CROSS_ROOM_SEARCH]:
		if is_distraction or dist <= _suspicion.close_sound_detect_distance:
			if _virtual_mouse:
				_virtual_mouse.redirect_to_sound(heard_target, is_distraction)
			_search_target = heard_target
			_investigate_target = heard_target
			_investigate_from_other_room = from_other_room
			last_known_player_pos = heard_target
			_cached_2d_path = PackedVector3Array()
			if is_distraction:
				transition_to(AIState.INVESTIGATE)
		return

	if is_distraction or _suspicion.suspicion >= _suspicion.suspicious_threshold or loudness >= 2.0:
		if _virtual_mouse:
			_virtual_mouse.redirect_to_sound(heard_target, is_distraction)
		if current_state == AIState.PATROL and dist > 3.5 and not is_distraction and sound_reaction_delay > 0.0:
			_has_pending_sound = true
			_sound_reaction_timer = sound_reaction_delay
			_pending_sound_origin = heard_target
			_pending_sound_from_other_room = from_other_room
			return
		_investigate_target = heard_target
		_investigate_from_other_room = from_other_room
		last_known_player_pos = heard_target
		_arrived_at_investigate = false
		_investigate_timer = 0.0
		_hide_check_rolled = false
		_cached_2d_path = PackedVector3Array()
		if current_state != AIState.INVESTIGATE:
			transition_to(AIState.INVESTIGATE)


func set_blackout_mode(active: bool, breaker_pos: Vector3 = Vector3.ZERO, stand_pos: Vector3 = Vector3.ZERO) -> void:
	set_blackout_active(active)
	_pending_breaker_restore = active
	if active:
		_breaker_restore_pos = breaker_pos
		_breaker_stand_pos = stand_pos if stand_pos != Vector3.ZERO else Vector3(breaker_pos.x, 0.0, breaker_pos.z + 1.25)
		_grope_sway_time = 0.0
		if _suspicion and _mouse and global_position.distance_to(_mouse.global_position) > 1.2:
			_suspicion.notify_lost_sight(40.0)
		if current_state == AIState.CHASE:
			transition_to(AIState.PATROL)
	else:
		_breaker_restore_pos = Vector3.ZERO
		_breaker_stand_pos = Vector3.ZERO


func send_to_breaker(breaker_pos: Vector3, stand_pos: Vector3 = Vector3.ZERO) -> void:
	_pending_breaker_restore = true
	_breaker_restore_pos = breaker_pos
	_breaker_stand_pos = stand_pos if stand_pos != Vector3.ZERO else Vector3(breaker_pos.x, 0.0, breaker_pos.z + 1.25)
	if current_state in [AIState.GRAB_ATTEMPT, AIState.HIGH_GRAB_ATTEMPT, AIState.CHECK_HIDESPOT, AIState.HOLDING_PLAYER, AIState.STUNNED]:
		return
	var stand_spot := _breaker_stand_pos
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


# --- OOP State Helpers & Escalation / Eavesdrop / Trap Ambush ---

func reset_patrol_pause() -> void:
	_pause_timer = 0.0


func step_patrol_behavior(delta: float) -> void:
	_process_patrol(delta)


func on_enter_chase() -> void:
	_lose_sight_timer = 0.0


func step_chase_behavior(delta: float) -> void:
	_process_chase(delta)


func on_enter_predict() -> void:
	_arrived_at_search = false
	_search_timer = 0.0


func on_enter_confused() -> void:
	_arrived_at_search = true
	_search_timer = 0.0


func step_predict_behavior(delta: float) -> void:
	_process_search(delta)


func step_confused_behavior(delta: float) -> void:
	_process_search(delta)


func step_grab_attempt_behavior(delta: float) -> void:
	_process_grab_attempt(delta)


func step_check_hidespot_behavior(delta: float) -> void:
	_process_check_hidespot(delta)


func step_holding_player_behavior(delta: float) -> void:
	_process_holding_player(delta)


func _handle_search_failed() -> void:
	if _prediction_skill_tree:
		_prediction_skill_tree.record_missed_catch()
	if _prediction_skill_tree != null and _prediction_skill_tree.should_enter_trap_ambush():
		_ambush_target_pos = _find_best_trap_spot()
		_ambush_reason = "frustrated"
		transition_to(AIState.TRAP_AMBUSH)
	else:
		_curse_context = "search_fail"
		transition_to(AIState.COOLDOWN_CURSE)


func on_enter_cooldown_curse() -> void:
	_curse_timer = 0.0
	_curse_muttered = false
	_curse_scan_phase = 0.0
	set_alert_flash("CURSE", 0.0)


func step_cooldown_curse_behavior(delta: float) -> void:
	stop_moving(delta)
	_curse_timer += delta
	_curse_scan_phase += delta
	set_alert_flash("CURSE", _curse_timer)

	if billboard:
		var look_off := sin(_curse_scan_phase * 2.2) * 0.45
		_set_facing_angle(lerp_angle(billboard.facing_angle_rad, billboard.facing_angle_rad + look_off * delta * 3.0, 0.5))

	if not _curse_muttered and _curse_timer >= 0.45:
		_curse_muttered = true
		_emit_contextual_mutter()

	if is_mouse_visible_now() and _suspicion != null and _suspicion.suspicion >= _suspicion.alert_threshold:
		transition_to(AIState.CHASE)
		return

	if _curse_timer >= cooldown_curse_duration:
		set_alert_flash("", 0.0)
		if _suspicion:
			_suspicion.cool_down_to_patrol()
			_suspicion.clear_investigation_targets()
		transition_to(AIState.PATROL)


func _ensure_chef_mutters_loaded() -> void:
	if not _chef_mutters_cache.is_empty():
		return
	var path := "res://data/dialogues.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		var root := parsed as Dictionary
		if root.has("chef_mutters") and typeof(root["chef_mutters"]) == TYPE_DICTIONARY:
			_chef_mutters_cache = root["chef_mutters"] as Dictionary


func _pick_chef_mutter(category: String) -> String:
	_ensure_chef_mutters_loaded()
	if not _chef_mutters_cache.has(category):
		return ""
	var pool: Variant = _chef_mutters_cache[category]
	if typeof(pool) != TYPE_ARRAY or (pool as Array).is_empty():
		return ""
	var arr := pool as Array
	var entry: Variant = arr[randi() % arr.size()]
	if typeof(entry) == TYPE_DICTIONARY:
		var d := entry as Dictionary
		var am := get_node_or_null("/root/AudioManager")
		var is_en: bool = bool(am.call("is_english")) if (am and am.has_method("is_english")) else false
		return str(d.get("en", d.get("vi", ""))) if is_en else str(d.get("vi", d.get("en", "")))
	return str(entry)


func _emit_contextual_mutter() -> void:
	var cat := "breaker" if _curse_context == "breaker" else "search"
	var line := _pick_chef_mutter(cat)
	if not line.is_empty():
		chef_mutter_line.emit(line, global_position, eavesdrop_radius)


func emit_mutter_now(custom_line: String = "") -> void:
	if custom_line.is_empty():
		_emit_contextual_mutter()
	else:
		chef_mutter_line.emit(custom_line, global_position, eavesdrop_radius)


func _update_ambient_chef_mutters(delta: float) -> void:
	if _mouse == null or not is_instance_valid(_mouse) or not ai_active:
		return
	var dist := global_position.distance_to(_mouse.global_position)
	if dist > eavesdrop_radius:
		return

	if _angry_mutter_cooldown > 0.0:
		_angry_mutter_cooldown = maxf(_angry_mutter_cooldown - delta, 0.0)
	if _calm_mutter_cooldown > 0.0:
		_calm_mutter_cooldown = maxf(_calm_mutter_cooldown - delta, 0.0)

	# Chef ONLY mutters calmly while relaxed in PATROL (NEVER chatters during CHASE / GRAB / SEARCH!)
	if current_state != AIState.PATROL:
		return
	if _calm_mutter_cooldown <= 0.0:
		var line := _pick_chef_mutter("calm")
		if not line.is_empty():
			chef_mutter_line.emit(line, global_position, eavesdrop_radius)
		_calm_mutter_cooldown = randf_range(16.0, 26.0)


func should_trigger_proactive_trap_wave() -> bool:
	if _pending_breaker_restore or _prediction_skill_tree == null:
		return false
	return _prediction_skill_tree.has_pending_trap_jobs()


func on_enter_trap_ambush() -> void:
	_ambush_arrived = false
	_ambush_trap_placed = false
	_ambush_scan_phase = 0.0
	if _ambush_reason != "breaker" and _prediction_skill_tree != null and _prediction_skill_tree.has_pending_trap_jobs():
		var job := _prediction_skill_tree.pop_next_trap_job()
		if job.has("pos"):
			_ambush_target_pos = job["pos"]
			_ambush_reason = "annoyance_wave"
	if _ambush_target_pos == Vector3.ZERO:
		_ambush_target_pos = _find_best_trap_spot()
	set_alert_flash("AMBUSH", 0.0)


func step_trap_ambush_behavior(delta: float, elapsed: float, duration: float) -> void:
	set_alert_flash("AMBUSH", elapsed)
	if is_mouse_visible_now() and _suspicion != null and _suspicion.suspicion >= _suspicion.alert_threshold:
		transition_to(AIState.CHASE)
		return

	var lvl := _annoyance_system.annoyance_level if _annoyance_system else 0
	var spawn_bait := _prediction_skill_tree.should_spawn_bait_near_trap(lvl) if _prediction_skill_tree else false
	var ambush_spd := _chase_skill_tree.get_walk_speed(alert_investigate_speed) if _chase_skill_tree else alert_investigate_speed

	if not _ambush_arrived:
		var dist := move_toward_target(_ambush_target_pos, ambush_spd, delta, ChefBillboard.AnimState.WALK, true)
		if dist <= 1.05 or stopped_at_edge or is_stuck:
			_ambush_arrived = true
			stop_moving(delta)
			if not _ambush_trap_placed:
				_ambush_trap_placed = true
				place_ambush_trap(_ambush_target_pos, spawn_bait)
	else:
		stop_moving(delta)
		_ambush_scan_phase += delta
		var base_ang := get_facing_to_position(_ambush_target_pos)
		var sweep := sin(_ambush_scan_phase * 2.2) * 0.55
		_set_facing_angle(lerp_angle(billboard.facing_angle_rad, base_ang + sweep, minf(turn_speed * delta, 1.0)))

	if elapsed >= duration:
		if not _ambush_trap_placed:
			_ambush_trap_placed = true
			place_ambush_trap(_ambush_target_pos, spawn_bait)
		_ambush_reason = ""
		_ambush_target_pos = Vector3.ZERO
		set_alert_flash("", 0.0)
		if _suspicion:
			_suspicion.cool_down_to_patrol()
			_suspicion.clear_investigation_targets()
		transition_to(AIState.PATROL)


func _find_best_trap_spot() -> Vector3:
	var ref_pos := last_known_player_pos if last_known_player_pos != Vector3.ZERO else global_position
	var best_pos := Vector3(ref_pos.x, 0.0, ref_pos.z)
	var best_d2 := INF
	if is_inside_tree() and get_tree() != null:
		for node in get_tree().get_nodes_in_group("hide_zones"):
			if not is_instance_valid(node) or not (node is Node3D):
				continue
			var p := (node as Node3D).global_position
			var d2 := Vector2(p.x - ref_pos.x, p.z - ref_pos.z).length_squared()
			if d2 < best_d2:
				best_d2 = d2
				best_pos = Vector3(p.x, 0.0, p.z)
	if _grid_pathfinder != null and _grid_pathfinder.is_built():
		best_pos = _grid_pathfinder.get_nearest_walkable_world_pos(best_pos, get_world_3d())
	return Vector3(best_pos.x, 0.0, best_pos.z)


func place_ambush_trap(spot: Vector3, with_bait: bool = false) -> MouseTrapProp:
	for i in range(_active_traps.size() - 1, -1, -1):
		if not is_instance_valid(_active_traps[i]):
			_active_traps.remove_at(i)
	var lvl := _annoyance_system.annoyance_level if _annoyance_system else 0
	var dynamic_max := _prediction_skill_tree.get_max_active_traps_for_level(lvl) if _prediction_skill_tree else max_active_traps
	var effective_max := maxi(max_active_traps, dynamic_max)
	while _active_traps.size() >= effective_max:
		var oldest := _active_traps.pop_front() as MouseTrapProp
		if is_instance_valid(oldest):
			oldest.queue_free()

	var trap := MouseTrapProp.new()
	trap.name = "ChefMouseTrap_%d_%d" % [Time.get_ticks_msec(), _active_traps.size()]
	var spawn_pos := Vector3(spot.x, 0.01, spot.z)
	if _grid_pathfinder != null and _grid_pathfinder.is_built():
		var walkable := _grid_pathfinder.get_nearest_walkable_world_pos(spot, get_world_3d())
		spawn_pos = Vector3(walkable.x, 0.01, walkable.z)
	trap.position = spawn_pos

	var parent_target := get_parent() if get_parent() != null else self
	parent_target.add_child(trap)
	_active_traps.append(trap)
	if _prediction_skill_tree:
		_prediction_skill_tree.record_trap_placed(spawn_pos)
	trap_placed.emit(trap)

	var should_bait := with_bait or (_prediction_skill_tree != null and _prediction_skill_tree.should_spawn_bait_near_trap(lvl))
	if should_bait:
		spawn_bait_near_trap(trap)
	return trap


func spawn_bait_near_trap(trap: MouseTrapProp) -> BaitFoodProp:
	if trap == null or not is_instance_valid(trap):
		return null
	var bait := BaitFoodProp.new()
	bait.name = "ChefBaitFood_%d_%d" % [Time.get_ticks_msec(), _active_bait_props.size()]
	var offset_dir := Vector3(0.45, 0.0, 0.0)
	var candidate := Vector3(trap.global_position.x + offset_dir.x, 0.01, trap.global_position.z + offset_dir.z)
	if _grid_pathfinder != null and _grid_pathfinder.is_built():
		var w := _grid_pathfinder.get_nearest_walkable_world_pos(candidate, get_world_3d())
		if Vector2(w.x - trap.global_position.x, w.z - trap.global_position.z).length() <= 0.85:
			candidate = Vector3(w.x, 0.01, w.z)
	bait.position = candidate
	if _mouse != null:
		bait.bind_mouse(_mouse)
	var parent_target := get_parent() if get_parent() != null else self
	parent_target.add_child(bait)
	_active_bait_props.append(bait)
	bait_placed.emit(bait)
	return bait


func get_annoyance_system() -> ChefAnnoyanceSystem:
	return _annoyance_system


func get_annoyance_debug_info() -> Dictionary:
	var snap := _annoyance_system.get_debug_snapshot() if _annoyance_system else {
		"level": 0, "raw": 0.0, "detections": 0, "chase_seconds": 0.0, "food_grams": 0.0, "play_seconds": 0.0
	}
	var lvl := int(snap["level"])
	var ratio := _state_patrol.get_patrol_cook_ratio(lvl) if _state_patrol else Vector2(0.10, 0.90)
	var spd := _chase_skill_tree.get_speed_multiplier_for_level(lvl) if _chase_skill_tree else 1.0
	var max_t := _prediction_skill_tree.get_max_active_traps_for_level(lvl) if _prediction_skill_tree else max_active_traps
	snap["patrol_ratio"] = ratio.x
	snap["cook_ratio"] = ratio.y
	snap["speed_mult"] = spd
	snap["active_traps"] = get_active_trap_count()
	snap["max_traps"] = maxi(max_active_traps, max_t)
	return snap


func get_active_trap_count() -> int:
	var count := 0
	for t in _active_traps:
		if is_instance_valid(t):
			count += 1
	return count


func clear_all_traps() -> void:
	for t in _active_traps:
		if is_instance_valid(t):
			t.queue_free()
	_active_traps.clear()
	for b in _active_bait_props:
		if is_instance_valid(b):
			b.queue_free()
	_active_bait_props.clear()
	if is_inside_tree() and get_tree() != null:
		for node in get_tree().get_nodes_in_group("mouse_traps"):
			if is_instance_valid(node):
				if bool(node.get("persist_across_runs")):
					if node.has_method("reset_trap"):
						node.call("reset_trap")
				else:
					node.queue_free()
		for node in get_tree().get_nodes_in_group("bait_food_props"):
			if is_instance_valid(node):
				node.queue_free()
