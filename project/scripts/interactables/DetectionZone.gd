extends Area3D
class_name DetectionZone
## Marks an exposed area (such as high open shelves) with elevated detection risk.

@export var zone_name: String = "Kệ cao (Lộ thiên x2.0)"
@export var detection_multiplier: float = 2.0
@export var base_detection_percent: float = 15.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_detection_zone"):
		body.enter_detection_zone(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_detection_zone"):
		body.exit_detection_zone(self)
