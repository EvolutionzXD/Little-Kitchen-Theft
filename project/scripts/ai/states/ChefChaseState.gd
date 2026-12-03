extends ChefStateBase
class_name ChefChaseState
## Hành vi: TRUY ĐUỔI — Độ khó tăng theo mức độ phá hoại của chuột (thông qua ChefChaseSkillTree).


func get_state_label() -> String:
	return "CHASE (Truy đuổi!)"


func enter(chef: ChefController) -> void:
	chef.on_enter_chase()


func physics_update(chef: ChefController, delta: float) -> void:
	chef.step_chase_behavior(delta)
