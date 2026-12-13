extends Area3D
class_name HideZone
## Marks a low-gap hiding zone or mouse hole (Layer 5) under furniture, booths, tubs, or baseboards.

enum HideType {
	SHALLOW,
	DEEP_L_HIDE,
	TUNNEL,
}

signal player_entered_hide_zone(zone: HideZone)
signal player_exited_hide_zone(zone: HideZone)

@export var hide_zone_name: String = "Gầm tủ"
@export var hide_type: HideType = HideType.SHALLOW
@export var detection_multiplier: float = 0.45
@export var speed_multiplier_inside: float = 1.0
@export var requires_crouch: bool = true
@export var is_mouse_hole: bool = false


func _ready() -> void:
	collision_layer = 16
	collision_mask = 2
	add_to_group("hide_zones")
	if is_mouse_hole and hide_type == HideType.SHALLOW:
		hide_type = HideType.TUNNEL
	if hide_type == HideType.DEEP_L_HIDE and is_equal_approx(speed_multiplier_inside, 1.0):
		speed_multiplier_inside = 0.72
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func is_deep_or_tunnel() -> bool:
	return hide_type == HideType.DEEP_L_HIDE or hide_type == HideType.TUNNEL or is_mouse_hole


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_hide_zone"):
		body.enter_hide_zone(self)
		player_entered_hide_zone.emit(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_hide_zone"):
		body.exit_hide_zone(self)
		player_exited_hide_zone.emit(self)
