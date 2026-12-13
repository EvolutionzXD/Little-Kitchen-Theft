extends Area3D
class_name SurfaceZone
## Floor surface modifier (Carpet muffles footsteps, Creaky Wood emits loud creaks unless crouching,
## Puddle slows the mouse down and amplifies splashing footsteps).

enum SurfaceType {
	NORMAL,
	CARPET,
	CREAKY_WOOD,
	PUDDLE,
}

@export var surface_type: SurfaceType = SurfaceType.NORMAL
@export var surface_name: String = "Thảm trải sàn"
@export var noise_multiplier: float = 1.0
@export var speed_multiplier: float = 1.0
@export var creak_cooldown: float = 0.75
@export var creak_noise_radius: float = 11.5
@export var creak_loudness: float = 2.6
@export var debug_size: Vector2 = Vector2(2.0, 2.0)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	add_to_group("surface_zones")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func get_type_label() -> String:
	match surface_type:
		SurfaceType.CARPET:
			return "CARPET"
		SurfaceType.CREAKY_WOOD:
			return "CREAKY_WOOD"
		SurfaceType.PUDDLE:
			return "PUDDLE"
	return "NORMAL"


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_surface_zone"):
		body.enter_surface_zone(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_surface_zone"):
		body.exit_surface_zone(self)
