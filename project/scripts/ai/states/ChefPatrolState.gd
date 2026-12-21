extends ChefStateBase
class_name ChefPatrolState
## Hành vi: LỊCH TRÌNH (Patrol / Timetable) — Đi quanh bếp, ngồi vô bàn, đi vệ sinh theo lịch trình chỉnh tay.


func get_state_label() -> String:
	return "PATROL (Lịch trình)"


func enter(chef: ChefController) -> void:
	chef.reset_patrol_pause()


func get_patrol_cook_ratio(level: int) -> Vector2:
	# Returns Vector2(patrol_ratio, cook_ratio) summing to 1.0
	if level <= 0:
		return Vector2(0.10, 0.90)
	if level <= 5:
		return Vector2(0.20, 0.80)
	if level <= 9:
		return Vector2(0.50, 0.50)
	return Vector2(1.00, 0.00)


func is_cook_waypoint(wp: Vector3) -> bool:
	var cook_anchors := [
		Vector3(5.5, 0.0, -4.0),   # ChefPoint_KitchenStove
		Vector3(8.8, 0.0, 2.1),    # ChefPoint_KitchenIsland
		Vector3(13.6, 0.0, -0.6),  # ChefPoint_KitchenEast
		Vector3(12.6, 0.0, -8.8),  # ChefPoint_Storage
		Vector3(-5.0, 0.0, -7.0),  # Legacy unit-test stove anchor
	]
	for anchor in cook_anchors:
		if Vector2(wp.x - anchor.x, wp.z - anchor.z).length() <= 1.2:
			return true
	return false


func get_waypoint_pause_duration(wp: Vector3, level: int, base_pause: float) -> float:
	if level >= 10:
		# Level 10+: Chef abandons cooking and patrols full-time across all rooms
		return 0.30
	var is_cook := is_cook_waypoint(wp)
	if level <= 0:
		return 2.4 if is_cook else base_pause
	if level <= 5:
		# Level 1-5: brisk kitchen cooking pauses + active schedule patrol
		return 2.0 if is_cook else 0.55
	# Level 6-9: faster patrol
	return 1.4 if is_cook else 0.45


func physics_update(chef: ChefController, delta: float) -> void:
	if chef.should_trigger_proactive_trap_wave():
		chef.transition_to(ChefController.AIState.TRAP_AMBUSH)
		return
	chef.step_patrol_behavior(delta)
