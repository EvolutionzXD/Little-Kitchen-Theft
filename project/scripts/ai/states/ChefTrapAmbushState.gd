extends ChefStateBase
class_name ChefTrapAmbushState
## Hành vi [NHÁNH ĐỎ]: CANH ME / ĐẶT BẪY — Kích hoạt khi độ khó chịu đạt cấp hoặc bị ngắt cầu dao lần 2+.

var _ambush_timer: float = 0.0
@export var default_ambush_duration: float = 5.0
var _jobs_placed_this_visit: int = 0
@export var max_jobs_per_visit: int = 2


func get_state_label() -> String:
	return "TRAP_AMBUSH (Canh me / Đặt bẫy)"


func enter(chef: ChefController) -> void:
	_ambush_timer = 0.0
	_jobs_placed_this_visit = 0
	chef.on_enter_trap_ambush()


func physics_update(chef: ChefController, delta: float) -> void:
	_ambush_timer += delta
	chef.step_trap_ambush_behavior(delta, _ambush_timer, default_ambush_duration)
