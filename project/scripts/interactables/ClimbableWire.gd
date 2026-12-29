extends Area3D
class_name ClimbableWire
## Thin vertical electrical wire that the mouse can climb to reach high shelves.

@export var wire_bottom_y: float = 0.05
@export var wire_top_y: float = 2.12
@export var surface_top_y: float = -1.0
@export var detection_multiplier: float = 1.5
@export var base_detection_percent: float = 10.0
@export var zone_name: String = "Dây điện (Lộ thiên x1.5)"
@export var prompt_label: String = "[F] Leo dây điện lên kệ cao"
@export var outward_normal: Vector3 = Vector3(0.0, 0.0, 1.0)
@export var build_hardware_visuals: bool = true
@export var top_dismount_marker_path: NodePath = NodePath("TopDismountPoint")

@onready var _top_dismount_marker: Marker3D = get_node_or_null(top_dismount_marker_path) as Marker3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if build_hardware_visuals:
		_build_outlet_and_junction_visuals()


func _build_outlet_and_junction_visuals() -> void:
	if get_node_or_null("WireHardwareVisuals") != null:
		return
	var hw := Node3D.new()
	hw.name = "WireHardwareVisuals"
	add_child(hw)

	var anchor_world := get_closest_shape_anchor_world(Vector3.INF)
	var anchor_local := to_local(anchor_world)
	var wall_dir := -get_outward_direction_xz()

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.84, 0.62, 0.22)
	brass_mat.metallic = 0.78
	brass_mat.roughness = 0.30

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.16, 0.11, 0.07)
	dark_mat.metallic = 0.35
	dark_mat.roughness = 0.60

	# Bottom WallOutlet (non-colliding visual plate near floor)
	var outlet := MeshInstance3D.new()
	outlet.name = "WallOutlet"
	var om := BoxMesh.new()
	om.size = Vector3(0.14, 0.16, 0.06)
	outlet.mesh = om
	outlet.material_override = brass_mat
	var bot_local_y := wire_bottom_y - global_position.y + 0.08
	outlet.position = Vector3(anchor_local.x, bot_local_y, anchor_local.z) + wall_dir * 0.04
	if absf(wall_dir.x) > absf(wall_dir.z):
		outlet.rotation_degrees.y = 90.0
	hw.add_child(outlet)

	# Top JunctionBox
	var jbox := MeshInstance3D.new()
	jbox.name = "JunctionBox"
	var jm := BoxMesh.new()
	jm.size = Vector3(0.16, 0.14, 0.10)
	jbox.mesh = jm
	jbox.material_override = dark_mat
	var top_local_y := wire_top_y - global_position.y
	jbox.position = Vector3(anchor_local.x, top_local_y, anchor_local.z) + wall_dir * 0.03
	if absf(wall_dir.x) > absf(wall_dir.z):
		jbox.rotation_degrees.y = 90.0
	hw.add_child(jbox)

	# TopWireHook (pure visual bend curving onto the shelf/fridge edge)
	var hook := MeshInstance3D.new()
	hook.name = "TopWireHook"
	var hm := CylinderMesh.new()
	hm.top_radius = 0.024
	hm.bottom_radius = 0.024
	hm.height = 0.16
	hook.mesh = hm
	hook.material_override = dark_mat
	hook.position = Vector3(anchor_local.x, top_local_y + 0.02, anchor_local.z) + wall_dir * 0.08
	if absf(wall_dir.x) > absf(wall_dir.z):
		hook.rotation_degrees.z = 90.0
	else:
		hook.rotation_degrees.x = 90.0
	hw.add_child(hook)

	# 3 subtle brass cable clips along wire height for readability
	for i in range(1, 4):
		var frac := float(i) / 4.0
		var clip := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.036
		cm.bottom_radius = 0.036
		cm.height = 0.028
		clip.mesh = cm
		clip.material_override = brass_mat
		clip.position = Vector3(anchor_local.x, lerpf(bot_local_y, top_local_y, frac), anchor_local.z)
		hw.add_child(clip)


func get_climb_prompt() -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair") and prompt_label == "[F] Leo dây điện lên kệ cao":
		return str(am.call("tr_pair", "[F] Leo dây điện lên kệ cao", "[F] Climb wire to high shelf"))
	return prompt_label


func get_closest_shape_anchor_world(from_world_pos: Vector3) -> Vector3:
	var best_pos := global_position
	var best_dist_sq := INF
	var found_any := false
	for child in get_children():
		if child is CollisionShape3D:
			var cs := child as CollisionShape3D
			var p := cs.global_position
			if not found_any:
				best_pos = p
				found_any = true
			if from_world_pos != Vector3.INF:
				var d_sq := Vector2(p.x - from_world_pos.x, p.z - from_world_pos.z).length_squared()
				if d_sq < best_dist_sq:
					best_dist_sq = d_sq
					best_pos = p
			else:
				break
	return best_pos


func get_climb_anchor_xz(from_world_pos: Vector3 = Vector3.INF) -> Vector2:
	var anchor := get_closest_shape_anchor_world(from_world_pos)
	return Vector2(anchor.x, anchor.z)


func get_outward_direction_xz() -> Vector3:
	var n := Vector3(outward_normal.x, 0.0, outward_normal.z)
	if n.length_squared() < 0.0001:
		return Vector3(0.0, 0.0, 1.0)
	return n.normalized()


func get_safe_climb_position(target_y: float, clearance: float = 0.24, ref_world_pos: Vector3 = Vector3.INF) -> Vector3:
	var anchor := get_closest_shape_anchor_world(ref_world_pos)
	var y := clampf(target_y, wire_bottom_y, wire_top_y)
	var out_dir := get_outward_direction_xz()
	var candidates: Array[Vector3] = [
		out_dir,
		Vector3(-out_dir.z, 0.0, out_dir.x),
		Vector3(out_dir.z, 0.0, -out_dir.x),
		-out_dir,
	]
	var chosen_dir := out_dir
	if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var space := get_world_3d().direct_space_state
		var ray_from := Vector3(anchor.x, y + 0.16, anchor.z)
		for cand in candidates:
			var ray_to := ray_from + cand * (clearance + 0.11)
			var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
			q.collide_with_areas = false
			if space.intersect_ray(q).is_empty():
				chosen_dir = cand
				break
	return Vector3(anchor.x + chosen_dir.x * clearance, y, anchor.z + chosen_dir.z * clearance)


func get_bottom_y() -> float:
	return wire_bottom_y


func get_top_y() -> float:
	return wire_top_y


func get_surface_top_y() -> float:
	return surface_top_y if surface_top_y > 0.0 else (wire_top_y - 0.08)


func get_top_dismount_global_position(ref_world_pos: Vector3 = Vector3.INF) -> Vector3:
	var anchor := get_closest_shape_anchor_world(ref_world_pos)
	if _top_dismount_marker:
		var mp := _top_dismount_marker.global_position
		if Vector2(mp.x - anchor.x, mp.z - anchor.z).length() <= 2.2:
			return mp
	return Vector3(anchor.x, wire_top_y + 0.08, anchor.z)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_climb_wire"):
		body.enter_climb_wire(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_climb_wire"):
		body.exit_climb_wire(self)
