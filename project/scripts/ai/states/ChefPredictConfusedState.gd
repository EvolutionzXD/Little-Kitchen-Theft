extends ChefStateBase
class_name ChefPredictConfusedState
## Hành vi: KHÓ HIỂU / TÌM CHUỘT THEO DỰ ĐOÁN — Độ khó tăng theo số lần bắt hụt chuột (ChefPredictionSkillTree).
## Khi mất dấu -> chạy tới điểm dự đoán (vị trí + vận tốc) -> nếu không thấy thì ngó nghiêng (???)
## -> hết giờ sẽ sang Rửa tay/Chửi rủa (hoặc Canh me/Đặt bẫy nếu độ khó chịu đạt cấp X!).

var is_searching_prediction: bool = true


func get_state_label() -> String:
	return "PREDICT (Dự đoán)" if is_searching_prediction else "CONFUSED (Khó hiểu ???)"


func enter(chef: ChefController) -> void:
	is_searching_prediction = (chef.current_state == ChefController.AIState.PREDICT_CHASE)
	if is_searching_prediction:
		chef.on_enter_predict()
	else:
		chef.on_enter_confused()


func physics_update(chef: ChefController, delta: float) -> void:
	if chef.current_state == ChefController.AIState.PREDICT_CHASE:
		is_searching_prediction = true
		chef.step_predict_behavior(delta)
	else:
		is_searching_prediction = false
		chef.step_confused_behavior(delta)
