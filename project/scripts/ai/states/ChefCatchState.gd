extends ChefStateBase
class_name ChefCatchState
## Hành vi: BẮT CHUỘT — Bao gồm vồ bắt (GRAB_ATTEMPT), mò gầm tủ (CHECK_HIDESPOT) và giữ chuột (HOLDING_PLAYER).


func get_state_label() -> String:
	return "CATCH (Bắt chuột)"


func physics_update(chef: ChefController, delta: float) -> void:
	match chef.current_state:
		ChefController.AIState.GRAB_ATTEMPT:
			chef.step_grab_attempt_behavior(delta)
		ChefController.AIState.CHECK_HIDESPOT:
			chef.step_check_hidespot_behavior(delta)
		ChefController.AIState.HOLDING_PLAYER:
			chef.step_holding_player_behavior(delta)
