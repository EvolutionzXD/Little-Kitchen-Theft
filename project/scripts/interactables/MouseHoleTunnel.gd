extends Node3D
class_name MouseHoleTunnel
## Low-height (y = 0.0-0.30m) baseboard/wall mouse crawl tunnel that blocks Chef movement & sight
## and cuts off VirtualMouse prediction when the mouse slips inside and branches.

signal mouse_entered_tunnel(tunnel: MouseHoleTunnel, entry_pos: Vector3)
signal mouse_exited_tunnel(tunnel: MouseHoleTunnel)

@export var tunnel_id: String = "tunnel_generic"
@export var display_name: String = "Đường hầm lỗ chuột"
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export var has_branch: bool = false
@export var branch_waypoints: PackedVector3Array = PackedVector3Array()
@export var tunnel_width: float = 0.36
@export var tunnel_height: float = 0.28
@export var build_physical_enclosure: bool = true

var _hide_zone: HideZone = null
var _mouse_inside: bool = false


func _ready() -> void:
	add_to_group("mouse_hole_tunnels")
	_build_tunnel_segments()


func _build_tunnel_segments() -> void:
	_hide_zone = HideZone.new()
	_hide_zone.name = "TunnelHideZone"
	_hide_zone.hide_zone_name = display_name
	_hide_zone.hide_type = HideZone.HideType.TUNNEL
	_hide_zone.is_mouse_hole = true
	_hide_zone.detection_multiplier = 0.25
	_hide_zone.speed_multiplier_inside = 0.90
	_hide_zone.collision_layer = 16
	_hide_zone.collision_mask = 2
	add_child(_hide_zone)

	_hide_zone.body_entered.connect(_on_tunnel_body_entered)
	_hide_zone.body_exited.connect(_on_tunnel_body_exited)

	_add_path_shapes(waypoints)
	if has_branch and branch_waypoints.size() >= 2:
		_add_path_shapes(branch_waypoints)


func _add_path_shapes(pts: PackedVector3Array) -> void:
	if pts.size() < 2:
		# Single-point fallback around global_position
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.55, tunnel_height, 0.55)
		col.shape = box
		col.position = Vector3(0.0, tunnel_height * 0.5, 0.0)
		_hide_zone.add_child(col)
		return

	var cover_body: StaticBody3D = null
	if build_physical_enclosure:
		cover_body = StaticBody3D.new()
		cover_body.name = "TunnelCoverBody"
		cover_body.collision_layer = 1
		cover_body.collision_mask = 0
		add_child(cover_body)

	var cover_mat := StandardMaterial3D.new()
	cover_mat.albedo_color = Color(0.22, 0.14, 0.07, 1.0)
	cover_mat.roughness = 0.78

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.86, 0.63, 0.18, 1.0)
	brass_mat.metallic = 0.85
	brass_mat.roughness = 0.28

	for i in range(pts.size() - 1):
		var a := to_local(pts[i])
		var b := to_local(pts[i + 1])
		var span := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var seg_len := maxf(span.length(), 0.25)
		var mid := Vector3((a.x + b.x) * 0.5, 0.0, (a.z + b.z) * 0.5)
		var yaw := atan2(span.x, span.z)

		# Layer 5 HideZone segment
		var hz_col := CollisionShape3D.new()
		var hz_box := BoxShape3D.new()
		hz_box.size = Vector3(tunnel_width + 0.14, tunnel_height + 0.06, seg_len + 0.22)
		hz_col.shape = hz_box
		hz_col.position = mid + Vector3(0.0, (tunnel_height + 0.04) * 0.5, 0.0)
		hz_col.rotation.y = yaw
		_hide_zone.add_child(hz_col)

		if build_physical_enclosure and cover_body != null:
			# Low ceiling slab at y = 0.28..0.38 so Mouse must crouch and Chef (3m) cannot walk/see through
			var roof_col := CollisionShape3D.new()
			var roof_box := BoxShape3D.new()
			roof_box.size = Vector3(tunnel_width + 0.12, 0.10, seg_len + 0.08)
			roof_col.shape = roof_box
			roof_col.position = mid + Vector3(0.0, tunnel_height + 0.05, 0.0)
			roof_col.rotation.y = yaw
			cover_body.add_child(roof_col)

			var roof_mi := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(tunnel_width + 0.10, 0.08, seg_len + 0.06)
			roof_mi.mesh = rm
			roof_mi.material_override = cover_mat
			roof_mi.position = mid + Vector3(0.0, tunnel_height + 0.04, 0.0)
			roof_mi.rotation.y = yaw
			cover_body.add_child(roof_mi)

			# Brass baseboard trim rail
			var trim_mi := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(tunnel_width + 0.13, 0.03, seg_len + 0.06)
			trim_mi.mesh = tm
			trim_mi.material_override = brass_mat
			trim_mi.position = mid + Vector3(0.0, tunnel_height + 0.085, 0.0)
			trim_mi.rotation.y = yaw
			cover_body.add_child(trim_mi)

			# Left & Right enclosing side walls (Layer 1) leaving open clearance at both ends
			var side_len := maxf(seg_len - 0.36, 0.15)
			var side_w := 0.06
			var side_h := tunnel_height + 0.08
			var side_offset := tunnel_width * 0.5 + side_w * 0.5
			var right_dir := Vector3(cos(yaw), 0.0, -sin(yaw))
			for sign_s: float in [-1.0, 1.0]:
				var s_pos: Vector3 = mid + right_dir * (side_offset * sign_s) + Vector3(0.0, side_h * 0.5, 0.0)
				var s_col := CollisionShape3D.new()
				var s_box := BoxShape3D.new()
				s_box.size = Vector3(side_w, side_h, side_len)
				s_col.shape = s_box
				s_col.position = s_pos
				s_col.rotation.y = yaw
				cover_body.add_child(s_col)

				var s_mi := MeshInstance3D.new()
				var s_bm := BoxMesh.new()
				s_bm.size = Vector3(side_w, side_h, side_len)
				s_mi.mesh = s_bm
				s_mi.material_override = cover_mat
				s_mi.position = s_pos
				s_mi.rotation.y = yaw
				cover_body.add_child(s_mi)


func get_all_polylines_world() -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	if waypoints.size() >= 2:
		lines.append(waypoints)
	if has_branch and branch_waypoints.size() >= 2:
		lines.append(branch_waypoints)
	return lines


func _on_tunnel_body_entered(body: Node3D) -> void:
	if body is MouseController:
		_mouse_inside = true
		if body.has_method("enter_mouse_tunnel"):
			body.enter_mouse_tunnel(self)
		mouse_entered_tunnel.emit(self, body.global_position)


func _on_tunnel_body_exited(body: Node3D) -> void:
	if body is MouseController:
		_mouse_inside = false
		if body.has_method("exit_mouse_tunnel"):
			body.exit_mouse_tunnel(self)
		mouse_exited_tunnel.emit(self)
