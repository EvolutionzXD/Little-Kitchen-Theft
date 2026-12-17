extends Node
class_name ChefPredictionSkillTree
## [TEAM TASK 2] Cây kỹ năng DỰ ĐOÁN — Độ khó tăng theo số lần bắt hụt chuột (+ nhánh Canh me / Đặt bẫy).
## Hiện tại chỉ cài đặt bản CƠ BẢN. Bạn phụ trách nhánh Dự đoán hãy mở rộng các kỹ năng tại đây!

enum TrapSpotCategory {
	DARK_CORNER,
	FOOD_SPOT,
	RECENT_DETECTION,
	PREDICTED,
}

@export var base_prediction_lead_time: float = 0.75
@export var base_max_prediction_distance: float = 3.0
@export var base_give_up_time: float = 10.0
@export var min_trap_spacing: float = 1.4

## Số lần bắt hụt chuột & độ khó chịu của Đầu bếp
var missed_catch_count: int = 0
var annoyance_level: int = 0

var _annoyance: ChefAnnoyanceSystem = null
var dark_corner_spots: Array[Vector3] = []
var food_spots: Array[Vector3] = []
var recent_detection_positions: Array[Vector3] = []
var previously_trapped_positions: Array[Vector3] = []
var _pending_trap_queue: Array[Dictionary] = []
var _triggered_milestones: Dictionary = {}


func bind_annoyance_system(sys: ChefAnnoyanceSystem) -> void:
	_annoyance = sys


func get_effective_annoyance_level() -> int:
	if _annoyance != null:
		return _annoyance.annoyance_level
	return annoyance_level


func record_missed_catch() -> void:
	missed_catch_count += 1
	annoyance_level += 1


func record_detection_position(pos: Vector3) -> void:
	var p := Vector3(pos.x, 0.0, pos.z)
	for existing in recent_detection_positions:
		if Vector2(existing.x - p.x, existing.z - p.z).length() < 1.2:
			return
	recent_detection_positions.push_front(p)
	if recent_detection_positions.size() > 8:
		recent_detection_positions.resize(8)


func record_trap_placed(pos: Vector3) -> void:
	var p := Vector3(pos.x, 0.0, pos.z)
	for existing in previously_trapped_positions:
		if Vector2(existing.x - p.x, existing.z - p.z).length() < 0.8:
			return
	previously_trapped_positions.append(p)
	if previously_trapped_positions.size() > 16:
		previously_trapped_positions.pop_front()


func reset_skill_tree() -> void:
	missed_catch_count = 0
	annoyance_level = 0
	recent_detection_positions.clear()
	previously_trapped_positions.clear()
	_pending_trap_queue.clear()
	_triggered_milestones.clear()


func collect_map_trap_spots(level_root: Node, pathfinder: ChefGridPathfinder, world_3d: World3D) -> void:
	dark_corner_spots.clear()
	food_spots.clear()
	if level_root == null:
		return

	var door_positions: Array[Vector3] = []
	for d in level_root.find_children("*", "RoomDoor", true, false):
		if d is Node3D:
			door_positions.append((d as Node3D).global_position)

	var breaker_stands: Array[Vector3] = []
	if level_root.get_tree() != null:
		for b in level_root.get_tree().get_nodes_in_group("breaker_stand_points"):
			if b is Node3D:
				breaker_stands.append((b as Node3D).global_position)

	var add_valid_spot := func(target_arr: Array[Vector3], raw_pos: Vector3) -> void:
		var cand := Vector3(raw_pos.x, 0.0, raw_pos.z)
		if pathfinder != null and pathfinder.is_built():
			cand = pathfinder.get_nearest_walkable_world_pos(cand, world_3d)
			cand.y = 0.0
		for dp in door_positions:
			if Vector2(cand.x - dp.x, cand.z - dp.z).length() < 1.35:
				return
		for bp in breaker_stands:
			if Vector2(cand.x - bp.x, cand.z - bp.z).length() < 2.20:
				return
		for ex in target_arr:
			if Vector2(cand.x - ex.x, cand.z - ex.z).length() < min_trap_spacing:
				return
		target_arr.append(cand)

	# DARK_CORNER: tunnel mouths, hide zones, and dark room corners
	var default_dark := [
		Vector3(-14.6, 0.0, -4.5),
		Vector3(9.4, 0.0, 2.2),
		Vector3(-6.5, 0.0, 2.0),
		Vector3(14.0, 0.0, 4.5),
		Vector3(-14.6, 0.0, 10.6),
		Vector3(14.5, 0.0, 10.8),
	]
	for p in default_dark:
		add_valid_spot.call(dark_corner_spots, p)
	if level_root.get_tree() != null:
		for t in level_root.get_tree().get_nodes_in_group("mouse_hole_tunnels"):
			if t is MouseHoleTunnel and (t as MouseHoleTunnel).waypoints.size() >= 1:
				var wp := (t as MouseHoleTunnel).waypoints[0]
				add_valid_spot.call(dark_corner_spots, wp + Vector3(0.0, 0.0, 0.65))
		for hz in level_root.get_tree().get_nodes_in_group("hide_zones"):
			if hz is Node3D:
				add_valid_spot.call(dark_corner_spots, (hz as Node3D).global_position)

	# FOOD_SPOT: around HighShelfLoot, StashZone, Fridge, Island, and Dining Buffet
	var default_food := [
		Vector3(-8.4, 0.0, -7.2),
		Vector3(-3.8, 0.0, -3.2),
		Vector3(13.2, 0.0, -1.5),
		Vector3(9.8, 0.0, -4.5),
		Vector3(13.8, 0.0, -5.8),
		Vector3(-14.2, 0.0, -8.5),
	]
	for p in default_food:
		add_valid_spot.call(food_spots, p)
	for loot in level_root.find_children("*", "HighShelfLoot", true, false):
		if loot is Node3D:
			add_valid_spot.call(food_spots, (loot as Node3D).global_position)
	if level_root.get_tree() != null:
		for sz in level_root.get_tree().get_nodes_in_group("stash_zones"):
			if sz is Node3D:
				add_valid_spot.call(food_spots, (sz as Node3D).global_position + Vector3(-0.9, 0.0, 0.0))


func get_max_active_traps_for_level(level: int) -> int:
	if level >= 8:
		return 12
	if level >= 5:
		return 8
	if level >= 4:
		return 6
	if level >= 3:
		return 3
	return 2


func get_unlocked_trap_categories(level: int) -> Array[int]:
	var cats: Array[int] = []
	if level >= 3:
		cats.append(TrapSpotCategory.DARK_CORNER)
	if level >= 4:
		cats.append(TrapSpotCategory.FOOD_SPOT)
	if level >= 5:
		cats.append(TrapSpotCategory.RECENT_DETECTION)
	if level >= 8:
		cats.append(TrapSpotCategory.PREDICTED)
	return cats


func should_spawn_bait_near_trap(level: int) -> bool:
	return level >= 9


func _append_unique_trap_job(pos: Vector3, cat: int, with_bait: bool, existing_positions: Array[Vector3]) -> bool:
	var p := Vector3(pos.x, 0.0, pos.z)
	for ex in existing_positions:
		if Vector2(p.x - ex.x, p.z - ex.z).length() < min_trap_spacing:
			return false
	for q in _pending_trap_queue:
		var qp: Vector3 = q["pos"]
		if Vector2(p.x - qp.x, p.z - qp.z).length() < min_trap_spacing:
			return false
	_pending_trap_queue.append({
		"pos": p,
		"category": cat,
		"with_bait": with_bait,
	})
	return true


func evaluate_milestone_trap_wave(level: int, space_state: PhysicsDirectSpaceState3D, last_pos: Vector3, last_vel: Vector3, existing_positions: Array[Vector3] = []) -> int:
	var added := 0
	var with_bait := should_spawn_bait_near_trap(level)

	if level >= 3 and not _triggered_milestones.has(3):
		_triggered_milestones[3] = true
		var count3 := 0
		for spot in dark_corner_spots:
			if count3 >= 3:
				break
			if _append_unique_trap_job(spot, TrapSpotCategory.DARK_CORNER, with_bait, existing_positions):
				count3 += 1
				added += 1

	if level >= 4 and not _triggered_milestones.has(4):
		_triggered_milestones[4] = true
		var count4 := 0
		for spot in food_spots:
			if count4 >= 3:
				break
			if _append_unique_trap_job(spot, TrapSpotCategory.FOOD_SPOT, with_bait, existing_positions):
				count4 += 1
				added += 1

	if level >= 5 and not _triggered_milestones.has(5):
		_triggered_milestones[5] = true
		var count5 := 0
		var pool5: Array[Vector3] = recent_detection_positions.duplicate()
		if pool5.is_empty() and last_pos != Vector3.ZERO:
			pool5.append(last_pos)
		for spot in pool5:
			if count5 >= 2:
				break
			if _append_unique_trap_job(spot, TrapSpotCategory.RECENT_DETECTION, with_bait, existing_positions):
				count5 += 1
				added += 1

	if level >= 8 and not _triggered_milestones.has(8):
		_triggered_milestones[8] = true
		var count8 := 0
		if last_pos != Vector3.ZERO:
			var pred := predict_target(last_pos, last_vel, space_state)
			if _append_unique_trap_job(pred, TrapSpotCategory.PREDICTED, with_bait, existing_positions):
				count8 += 1
				added += 1
		for spot in previously_trapped_positions + dark_corner_spots + food_spots:
			if count8 >= 4:
				break
			if _append_unique_trap_job(spot, TrapSpotCategory.PREDICTED, with_bait, existing_positions):
				count8 += 1
				added += 1

	if level >= 9 and not _triggered_milestones.has(9):
		_triggered_milestones[9] = true
		var count9 := 0
		for spot in food_spots + dark_corner_spots:
			if count9 >= 2:
				break
			if _append_unique_trap_job(spot, TrapSpotCategory.FOOD_SPOT, true, existing_positions):
				count9 += 1
				added += 1

	return added


func has_pending_trap_jobs() -> bool:
	return not _pending_trap_queue.is_empty()


func pop_next_trap_job() -> Dictionary:
	if _pending_trap_queue.is_empty():
		return {}
	return _pending_trap_queue.pop_front()


func predict_target(last_seen_pos: Vector3, last_seen_vel: Vector3, space_state: PhysicsDirectSpaceState3D) -> Vector3:
	# Bản cơ bản: dự đoán vị trí chuột = vị trí cuối + vận tốc * thời gian (chặn tường)
	var offset := last_seen_vel * base_prediction_lead_time
	offset.y = 0.0
	if offset.length() > base_max_prediction_distance:
		offset = offset.normalized() * base_max_prediction_distance
	var raw_pred := last_seen_pos + offset

	if space_state != null and offset.length_squared() > 0.04:
		var q := PhysicsRayQueryParameters3D.create(
			last_seen_pos + Vector3(0.0, 0.2, 0.0),
			raw_pred + Vector3(0.0, 0.2, 0.0),
			1
		)
		q.collide_with_areas = false
		var hit := space_state.intersect_ray(q)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			return hit_pos - offset.normalized() * 0.25
	return raw_pred


func get_give_up_time() -> float:
	return base_give_up_time + float(mini(get_effective_annoyance_level(), 6)) * 1.5


func should_enter_trap_ambush() -> bool:
	return has_pending_trap_jobs() or missed_catch_count >= 2 or get_effective_annoyance_level() >= 3
