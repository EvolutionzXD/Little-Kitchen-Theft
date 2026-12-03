extends Node
class_name ChefChaseSkillTree
## [TEAM TASK 1] Cây kỹ năng TRUY ĐUỔI — Độ khó tăng theo mức độ phá hoại của chuột.
## Hiện tại chỉ cài đặt bản CƠ BẢN. Bạn phụ trách nhánh Truy đuổi hãy mở rộng các kỹ năng tại đây!

@export var base_run_speed: float = 3.5

## Mức độ phá hoại của chuột trong run hiện tại (lấy đồ, làm rơi đồ, gặm dây...)
var destruction_score: float = 0.0


func add_destruction(amount: float) -> void:
	destruction_score += maxf(amount, 0.0)


func get_chase_speed() -> float:
	# TODO [Team Task 1]: Mở khóa tốc độ / kỹ năng truy đuổi theo destruction_score
	return base_run_speed


func get_chase_rage_tint() -> Color:
	# TODO [Team Task 1]: Đổi màu / hiệu ứng độ điên khi destruction_score tăng cao
	return Color.WHITE
