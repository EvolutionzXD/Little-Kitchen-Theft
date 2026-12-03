extends Area3D
class_name RoomZone
## Defines a room region, adjacent rooms, and strategic SearchPoints (Marker3D) for cross-room Chef AI search.

@export var room_id: String = "Room_Kitchen"
@export var display_name: String = "Nhà bếp"
@export var room_bounds_size: Vector3 = Vector3(12.0, 4.0, 10.0)
@export var adjacent_rooms: Array[String] = []

@onready var search_points_root: Node3D = get_node_or_null("SearchPoints") as Node3D


func contains_point(world_pos: Vector3) -> bool:
	var half := room_bounds_size * 0.5
	var rel := world_pos - global_position
	return absf(rel.x) <= half.x and absf(rel.z) <= half.z and absf(rel.y) <= half.y + 0.5


func get_room_center() -> Vector3:
	return Vector3(global_position.x, 0.0, global_position.z)


func get_search_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var root_node := search_points_root if search_points_root != null else get_node_or_null("SearchPoints") as Node3D
	if root_node == null:
		return pts
	for child in root_node.get_children():
		if child is Marker3D:
			var p := (child as Marker3D).global_position
			pts.append(Vector3(p.x, 0.0, p.z))
	return pts
