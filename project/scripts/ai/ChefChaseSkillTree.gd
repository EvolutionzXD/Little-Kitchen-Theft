extends Node
class_name ChefChaseSkillTree
## [TEAM TASK 1] Cây kỹ năng TRUY ĐUỔI — Độ khó tăng theo mức độ phá hoại của chuột.
## Hiện tại chỉ cài đặt bản CƠ BẢN. Bạn phụ trách nhánh Truy đuổi hãy mở rộng các kỹ năng tại đây!

@export var base_run_speed: float = 3.5
@export var level2_speed_multiplier: float = 1.20
@export var level7_speed_multiplier: float = 1.56
@export var level11_step_per_level: float = 0.10
@export var max_speed_multiplier_cap: float = 2.40

## Mức độ phá hoại của chuột trong run hiện tại (lấy đồ, làm rơi đồ, gặm dây...)
var destruction_score: float = 0.0
var _annoyance: ChefAnnoyanceSystem = null


func bind_annoyance_system(sys: ChefAnnoyanceSystem) -> void:
	_annoyance = sys


func add_destruction(amount: float) -> void:
	destruction_score += maxf(amount, 0.0)


func get_annoyance_level() -> int:
	return _annoyance.annoyance_level if _annoyance != null else 0


func get_speed_multiplier_for_level(level: int) -> float:
	if level <= 1:
		return 1.0
	if level <= 6:
		return level2_speed_multiplier
	if level <= 10:
		return level7_speed_multiplier
	var over := float(level - 10)
	return minf(level7_speed_multiplier * (1.0 + level11_step_per_level * over), max_speed_multiplier_cap)


func get_current_speed_multiplier() -> float:
	return get_speed_multiplier_for_level(get_annoyance_level())


func get_walk_speed(base_walk: float) -> float:
	return base_walk * get_current_speed_multiplier()


func get_chase_speed(base_run_override: float = -1.0) -> float:
	var base := base_run_override if base_run_override > 0.0 else base_run_speed
	return base * get_current_speed_multiplier()


func get_chase_rage_tint() -> Color:
	var lvl := get_annoyance_level()
	if lvl >= 10:
		return Color(1.0, 0.62, 0.54, 1.0)
	if lvl >= 7:
		return Color(1.0, 0.76, 0.62, 1.0)
	if lvl >= 3:
		return Color(1.0, 0.88, 0.76, 1.0)
	return Color.WHITE
