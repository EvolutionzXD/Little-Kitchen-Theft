extends ChefStateBase
class_name ChefPatrolState
## Hành vi: LỊCH TRÌNH (Patrol / Timetable) — Đi quanh bếp, ngồi vô bàn, đi vệ sinh theo lịch trình chỉnh tay.


func get_state_label() -> String:
	return "PATROL (Lịch trình)"


func enter(chef: ChefController) -> void:
	chef.reset_patrol_pause()


func physics_update(chef: ChefController, delta: float) -> void:
	chef.step_patrol_behavior(delta)
