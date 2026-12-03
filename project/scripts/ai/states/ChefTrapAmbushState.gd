extends ChefStateBase
class_name ChefTrapAmbushState
## Hành vi [NHÁNH ĐỎ]: CANH ME / ĐẶT BẪY — Kích hoạt khi độ khó chịu đạt cấp X.
## TODO [Team]: Triển khai logic đặt bẫy chuột, đứng rình tại điểm nóng và chuyển thẳng sang Truy đuổi ("M CHẾT") khi chuột sập bẫy!

var _ambush_timer: float = 0.0
@export var default_ambush_duration: float = 5.0


func get_state_label() -> String:
	return "TRAP_AMBUSH (Canh me / Đặt bẫy)"


func enter(chef: ChefController) -> void:
	_ambush_timer = 0.0
	chef.set_alert_flash("AMBUSH", 0.0)


func physics_update(chef: ChefController, delta: float) -> void:
	chef.stop_moving(delta)
	_ambush_timer += delta
	chef.set_alert_flash("AMBUSH", _ambush_timer)

	# Nếu thấy chuột ló mặt khi đang canh me -> lao ra Truy đuổi ngay!
	if chef.is_mouse_visible_now():
		chef.transition_to(ChefController.AIState.CHASE)
		return

	# TODO [Team]: Sinh bẫy tại vị trí gầm tủ / lối đi, sau đó chuyển sang tuần tra canh me
	if _ambush_timer >= default_ambush_duration:
		chef.transition_to(ChefController.AIState.CONFUSED)
