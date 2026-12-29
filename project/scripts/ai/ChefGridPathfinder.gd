extends Node
class_name ChefGridPathfinder
## Simple 2D A* shortest-path finder (AStarGrid2D on the XZ floor plane) for Chef AI.
## Automatically scans World obstacles while treating RoomDoors as passable — no NavMesh bake required!

@export var bounds_min: Vector2 = Vector2(-16.5, -13.0)
@export var bounds_max: Vector2 = Vector2(16.5, 13.0)
@export var cell_size: float = 0.5
@export var chef_clearance_radius: float = 0.44
@export var sample_height_y: float = 1.48

var _astar: AStarGrid2D = AStarGrid2D.new()
var _grid_size: Vector2i = Vector2i.ZERO
var _is_built: bool = false
var _blocked_count: int = 0
var _last_world_3d: World3D = null


func is_built() -> bool:
	return _is_built


func get_grid_size() -> Vector2i:
	return _grid_size


func is_cell_solid(cell: Vector2i) -> bool:
	if not _is_built:
		return false
	if cell.x < 0 or cell.y < 0 or cell.x >= _grid_size.x or cell.y >= _grid_size.y:
		return true
	return _astar.is_point_solid(cell)


func build_grid_when_ready(world_3d: World3D) -> void:
	# CSGBox3D shapes register their physics colliders after the first 1-2 physics frames!
	if get_tree() != null:
		await get_tree().physics_frame
		await get_tree().physics_frame
	build_grid(world_3d)
	if _blocked_count == 0 and get_tree() != null:
		await get_tree().physics_frame
		build_grid(world_3d)


func build_grid(world_3d: World3D) -> void:
	if world_3d == null:
		return
	_last_world_3d = world_3d
	var space_state := world_3d.direct_space_state
	if space_state == null:
		return

	var cols := int(ceil((bounds_max.x - bounds_min.x) / cell_size))
	var rows := int(ceil((bounds_max.y - bounds_min.y) / cell_size))
	_grid_size = Vector2i(cols, rows)

	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(Vector2i.ZERO, _grid_size)
	_astar.cell_size = Vector2(cell_size, cell_size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.update()

	# Probe covers Chef's full 3.0m capsule height (Y=0.07..2.89) while staying clear of the floor (Y=0)
	var probe_shape := CylinderShape3D.new()
	probe_shape.radius = chef_clearance_radius
	probe_shape.height = 2.82

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe_shape
	query.collision_mask = 1 # World layer only
	query.collide_with_areas = false
	query.collide_with_bodies = true

	_blocked_count = 0
	for gx in range(cols):
		for gz in range(rows):
			var world_pos := grid_to_world(Vector2i(gx, gz))
			query.transform = Transform3D(Basis.IDENTITY, Vector3(world_pos.x, sample_height_y, world_pos.z))
			var hits := space_state.intersect_shape(query, 8)
			var blocked := false
			for h in hits:
				var col: Object = h.get("collider")
				if _is_unlocked_door_collider(col) or col is PushableProp:
					continue
				blocked = true
				break
			if blocked:
				_astar.set_point_solid(Vector2i(gx, gz), true)
				_blocked_count += 1

	# Explicitly carve clean walkable corridors through every RoomDoor and BreakerStandPoint
	_carve_unlocked_doors(space_state)
	_carve_breaker_stand_points(space_state)
	_is_built = true


func _is_cell_free_of_solid_walls(space_state: PhysicsDirectSpaceState3D, cell: Vector2i, radius: float = 0.36) -> bool:
	if space_state == null:
		return true
	var wp := grid_to_world(cell)
	var probe := CylinderShape3D.new()
	probe.radius = radius
	probe.height = 2.80
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = 1
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.transform = Transform3D(Basis.IDENTITY, Vector3(wp.x, sample_height_y, wp.z))
	for h in space_state.intersect_shape(q, 8):
		var col: Object = h.get("collider")
		if col == null or _is_unlocked_door_collider(col) or col is PushableProp:
			continue
		if col is Node and (col as Node).name.to_lower().contains("floor"):
			continue
		return false
	return true


func _carve_unlocked_doors(space_state: PhysicsDirectSpaceState3D = null) -> void:
	if get_tree() == null:
		return
	var ss := space_state if space_state != null else (_last_world_3d.direct_space_state if _last_world_3d != null else null)
	# Use "room_doors" group (Godot 4 find_children() does NOT match GDScript class_name!)
	for node in get_tree().get_nodes_in_group("room_doors"):
		var door := node as RoomDoor
		if door == null or not is_instance_valid(door):
			continue
		if door.is_jammed:
			continue
		carve_door(door, ss)


func carve_door(door: RoomDoor, space_state: PhysicsDirectSpaceState3D = null) -> void:
	if door == null or not is_instance_valid(door):
		return
	var ss := space_state if space_state != null else (_last_world_3d.direct_space_state if _last_world_3d != null else null)
	var pos := door.global_position
	# basis.z points through the doorway; basis.x runs along the doorway width
	var through_dir := Vector3(door.global_transform.basis.z.x, 0.0, door.global_transform.basis.z.z).normalized()
	var width_dir := Vector3(door.global_transform.basis.x.x, 0.0, door.global_transform.basis.x.z).normalized()
	if through_dir.length_squared() < 0.01:
		through_dir = Vector3(0.0, 0.0, 1.0)
	if width_dir.length_squared() < 0.01:
		width_dir = Vector3(1.0, 0.0, 0.0)
	# Only carve inside the genuine doorway opening — NEVER overwrite solid wall jambs!
	var half_w := clampf(door.door_width * 0.22, 0.18, 0.34)
	for t_off: float in [-1.10, -0.80, -0.50, -0.25, 0.0, 0.25, 0.50, 0.80, 1.10]:
		for w_off: float in [-half_w, 0.0, half_w]:
			var sample_p: Vector3 = pos + through_dir * t_off + width_dir * w_off
			var c := world_to_grid(sample_p)
			if c.x >= 0 and c.y >= 0 and c.x < _grid_size.x and c.y < _grid_size.y:
				if _is_cell_free_of_solid_walls(ss, c, 0.35):
					_astar.set_point_solid(c, false)


func _carve_breaker_stand_points(space_state: PhysicsDirectSpaceState3D = null) -> void:
	if get_tree() == null:
		return
	var ss := space_state if space_state != null else (_last_world_3d.direct_space_state if _last_world_3d != null else null)
	for node in get_tree().get_nodes_in_group("breaker_stand_points"):
		if node is Node3D and is_instance_valid(node):
			var center_cell := world_to_grid((node as Node3D).global_position)
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var c := Vector2i(center_cell.x + dx, center_cell.y + dz)
					if c.x >= 0 and c.y >= 0 and c.x < _grid_size.x and c.y < _grid_size.y:
						if _is_cell_free_of_solid_walls(ss, c, 0.36):
							_astar.set_point_solid(c, false)


func is_segment_walkable(from_world: Vector3, to_world: Vector3) -> bool:
	if not _is_built:
		return true
	var delta := Vector2(to_world.x - from_world.x, to_world.z - from_world.z)
	var dist := delta.length()
	if dist < 0.05:
		return not is_cell_solid(world_to_grid(to_world))
	var steps := maxi(2, int(ceil(dist / 0.18)))
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var p := Vector3(lerpf(from_world.x, to_world.x, t), 0.0, lerpf(from_world.z, to_world.z, t))
		if is_cell_solid(world_to_grid(p)):
			return false
	return true


func get_nearest_walkable_world_pos(world_pos: Vector3, world_3d: World3D = null) -> Vector3:
	if not _is_built and world_3d != null:
		build_grid(world_3d)
	if not _is_built:
		return world_pos
	var raw_cell := world_to_grid(world_pos)
	if not _astar.is_point_solid(raw_cell):
		return Vector3(world_pos.x, 0.0, world_pos.z)
	var nearest := _find_nearest_walkable(raw_cell)
	if nearest.x >= 0:
		return grid_to_world(nearest)
	return world_pos


func find_shortest_path(from_world: Vector3, to_world: Vector3, world_3d: World3D = null) -> PackedVector3Array:
	if not _is_built and world_3d != null:
		build_grid(world_3d)
	if not _is_built:
		return PackedVector3Array([to_world])

	var raw_end_cell := world_to_grid(to_world)
	var end_is_solid := _astar.is_point_solid(raw_end_cell)
	var start_cell := _find_nearest_walkable(world_to_grid(from_world))
	var end_cell := _find_nearest_walkable(raw_end_cell)
	if start_cell.x < 0 or end_cell.x < 0:
		return PackedVector3Array([to_world])

	var id_path := _astar.get_id_path(start_cell, end_cell)
	if id_path.is_empty():
		return PackedVector3Array([grid_to_world(end_cell)])

	var out := PackedVector3Array()
	for i in range(id_path.size()):
		var pt := grid_to_world(id_path[i])
		pt.y = from_world.y
		out.append(pt)
	# Only snap final point to exact to_world if that cell is actually walkable (never walk into a table/wall!)
	if out.size() > 0 and not end_is_solid:
		out[out.size() - 1] = Vector3(to_world.x, from_world.y, to_world.z)
	return out


func world_to_grid(pos: Vector3) -> Vector2i:
	var gx := int(floor((pos.x - bounds_min.x) / cell_size))
	var gz := int(floor((pos.z - bounds_min.y) / cell_size))
	return Vector2i(clampi(gx, 0, _grid_size.x - 1), clampi(gz, 0, _grid_size.y - 1))


func grid_to_world(cell: Vector2i) -> Vector3:
	return Vector3(
		bounds_min.x + (float(cell.x) + 0.5) * cell_size,
		0.0,
		bounds_min.y + (float(cell.y) + 0.5) * cell_size
	)


func _find_nearest_walkable(cell: Vector2i) -> Vector2i:
	if not _astar.is_point_solid(cell):
		return cell
	for radius in range(1, 13):
		var best := Vector2i(-1, -1)
		var best_dist := 999999.0
		for dx in range(-radius, radius + 1):
			for dz in range(-radius, radius + 1):
				if abs(dx) != radius and abs(dz) != radius:
					continue
				var c := Vector2i(cell.x + dx, cell.y + dz)
				if c.x < 0 or c.y < 0 or c.x >= _grid_size.x or c.y >= _grid_size.y:
					continue
				if not _astar.is_point_solid(c):
					var d := float(dx * dx + dz * dz)
					if d < best_dist:
						best_dist = d
						best = c
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func _is_unlocked_door_collider(col: Object) -> bool:
	if not (col is Node):
		return false
	var cur := col as Node
	for _i in range(5):
		if cur == null:
			break
		if cur is RoomDoor:
			return not (cur as RoomDoor).is_jammed
		cur = cur.get_parent()
	return false
