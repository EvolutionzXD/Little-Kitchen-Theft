extends Node
class_name ChefStateBase
## Abstract OOP base class for every Chef AI behavior state.
## Each behavior (Patrol, Chase, Predict/Confused, CooldownCurse, TrapAmbush, Catch) inherits from this class.


func get_state_label() -> String:
	return "BASE"


func enter(_chef: ChefController) -> void:
	pass


func exit(_chef: ChefController) -> void:
	pass


func physics_update(_chef: ChefController, _delta: float) -> void:
	pass
