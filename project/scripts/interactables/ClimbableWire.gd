extends Area3D
class_name ClimbableWire
## Thin vertical electrical wire that the mouse can climb to reach high shelves.

@export var wire_bottom_y: float = 0.05
@export var wire_top_y: float = 2.12
@export var detection_multiplier: float = 1.5
@export var base_detection_percent: float = 10.0
@export var zone_name: String = "Dây điện (Lộ thiên x1.5)"
@export var top_dismount_marker_path: NodePath = NodePath("TopDismountPoint")

@onready var _top_dismount_marker: Marker3D = get_node_or_null(top_dismount_marker_path) as Marker3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_climb_anchor_xz() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func get_bottom_y() -> float:
	return wire_bottom_y


func get_top_y() -> float:
	return wire_top_y


func get_top_dismount_global_position() -> Vector3:
	if _top_dismount_marker:
		return _top_dismount_marker.global_position
	return Vector3(global_position.x - 0.45, wire_top_y + 0.05, global_position.z + 0.13)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_climb_wire"):
		body.enter_climb_wire(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_climb_wire"):
		body.exit_climb_wire(self)
