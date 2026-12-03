extends ChefStateBase
class_name ChefCooldownCurseState
## Hành vi: RỬA TAY VÔ NHÀ VỆ SINH / CHỬI RỦA — Khi tìm quá lâu không thấy chuột, đi vào nhà vệ sinh rửa tay & chửi rủa rồi quay về Lịch trình.


func get_state_label() -> String:
	return "COOLDOWN (Rửa tay / Chửi rủa)"


func enter(chef: ChefController) -> void:
	chef.on_enter_cooldown_curse()


func physics_update(chef: ChefController, delta: float) -> void:
	chef.step_cooldown_curse_behavior(delta)
