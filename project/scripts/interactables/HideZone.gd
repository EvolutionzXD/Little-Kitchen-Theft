extends Area3D
class_name HideZone
## Marks a low-gap hiding zone (Layer 5) under counters, tables, or desks.

@export var hide_zone_name: String = "Gầm tủ"
@export var detection_multiplier: float = 0.45


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_hide_zone"):
		body.enter_hide_zone(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_hide_zone"):
		body.exit_hide_zone(self)
