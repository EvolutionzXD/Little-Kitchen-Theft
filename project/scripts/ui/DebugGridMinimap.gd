extends Control
class_name DebugGridMinimap
## Corner 2D Grid Debug Minimap showing:
## - 0.5m AStarGrid2D cells & solid obstacle cells (red/brown)
## - AI's current A* shortest path (bright yellow)
## - Chef position + forward FOV cone (orange/red)
## - Real Mouse (green) & Virtual Mouse + velocity arrow (cyan)

var _chef: ChefController = null
var _mouse: MouseController = null


func bind_targets(chef: ChefController, mouse: MouseController) -> void:
	_chef = chef
	_mouse = mouse


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.08, 0.09, 0.12, 0.84), true)
	draw_rect(rect, Color(0.45, 0.50, 0.58, 0.9), false, 1.5)

	if _chef == null or not is_instance_valid(_chef):
		return

	var data: Dictionary = _chef.get_debug_minimap_data()
	var pf: ChefGridPathfinder = data.get("pathfinder") as ChefGridPathfinder
	if pf == null or not pf.is_built():
		return

	var gsize: Vector2i = pf.get_grid_size()
	if gsize.x <= 0 or gsize.y <= 0:
		return

	var pad := 6.0
	var draw_w := size.x - pad * 2.0
	var draw_h := size.y - pad * 2.0 - 16.0
	var cell_px := minf(draw_w / float(gsize.x), draw_h / float(gsize.y))
	var map_w := cell_px * float(gsize.x)
	var map_h := cell_px * float(gsize.y)
	var origin := Vector2((size.x - map_w) * 0.5, pad + (draw_h - map_h) * 0.5)

	# 1. Draw grid cells (walkable vs solid obstacles)
	for gx in range(gsize.x):
		for gz in range(gsize.y):
			var c_rect := Rect2(origin.x + gx * cell_px, origin.y + gz * cell_px, cell_px, cell_px)
			if pf.is_cell_solid(Vector2i(gx, gz)):
				draw_rect(c_rect, Color(0.62, 0.22, 0.22, 0.85), true)
			else:
				draw_rect(c_rect, Color(0.22, 0.26, 0.30, 0.35), false, 0.5)

	# Helper to convert world XZ -> minimap pixel
	var bmin := pf.bounds_min
	var csize := pf.cell_size
	var to_px := func(wp: Vector3) -> Vector2:
		var gx := (wp.x - bmin.x) / csize
		var gz := (wp.z - bmin.y) / csize
		return Vector2(origin.x + gx * cell_px, origin.y + gz * cell_px)

	# 1b. Draw SurfaceZones, AmbientNoiseZones, Tunnels, Traps, Stash & Exits
	_draw_world_overlays(to_px, cell_px, csize)

	# 2. Draw AI's current A* 2D shortest path (bright yellow)
	var path: PackedVector3Array = data.get("path", PackedVector3Array())
	if path.size() >= 2:
		var pts := PackedVector2Array()
		for p in path:
			pts.append(to_px.call(p))
		draw_polyline(pts, Color(1.0, 0.9, 0.15, 0.95), 2.2, true)
		for pt in pts:
			draw_circle(pt, 2.0, Color(1.0, 0.95, 0.45, 0.95))

	# 3. Draw Virtual Mouse (glowing cyan + velocity arrow)
	var vm: VirtualMouse = data.get("virtual_mouse") as VirtualMouse
	if vm != null and is_instance_valid(vm) and vm.is_active:
		var vm_px: Vector2 = to_px.call(vm.global_position)
		draw_circle(vm_px, 4.5, Color(0.15, 0.95, 1.0, 0.95))
		draw_arc(vm_px, 6.5, 0.0, TAU, 16, Color(0.15, 0.95, 1.0, 0.7), 1.2)
		if not vm.is_synced_to_real and vm.simulated_velocity.length_squared() > 0.04:
			var vel_end: Vector2 = to_px.call(vm.global_position + vm.simulated_velocity.normalized() * 1.4)
			draw_line(vm_px, vel_end, Color(0.15, 0.95, 1.0, 0.9), 1.8)

	# 4. Draw Real Mouse (bright green)
	if _mouse != null and is_instance_valid(_mouse):
		var m_px: Vector2 = to_px.call(_mouse.global_position)
		draw_circle(m_px, 4.0, Color(0.25, 1.0, 0.4, 1.0))

	# 5. Draw Chef + forward facing/FOV direction (orange-red, scaled by effective blackout vision)
	var chef_pos: Vector3 = data.get("chef_pos", _chef.global_position)
	var chef_ang: float = float(data.get("chef_facing", 0.0))
	var c_px: Vector2 = to_px.call(chef_pos)
	var fwd := Vector3(sin(chef_ang), 0.0, cos(chef_ang))
	var fov_half := deg_to_rad(_chef.vision_fov_deg * 0.5)
	var vis_r: float = _chef.get_effective_vision_range() if _chef.has_method("get_effective_vision_range") else _chef.vision_range
	var cone_len := clampf(vis_r * 0.36, 1.2, 4.0)
	var left_dir := Vector3(sin(chef_ang - fov_half), 0.0, cos(chef_ang - fov_half))
	var right_dir := Vector3(sin(chef_ang + fov_half), 0.0, cos(chef_ang + fov_half))
	var cone_col := Color(0.45, 0.65, 1.0, 0.65) if _chef.is_blackout_active else Color(1.0, 0.55, 0.2, 0.5)
	draw_line(c_px, to_px.call(chef_pos + left_dir * cone_len), cone_col, 1.1)
	draw_line(c_px, to_px.call(chef_pos + right_dir * cone_len), cone_col, 1.1)
	draw_line(c_px, to_px.call(chef_pos + fwd * minf(cone_len, 2.2)), Color(1.0, 0.35, 0.15, 0.95), 2.0)
	draw_circle(c_px, 5.2, Color(1.0, 0.32, 0.15, 1.0))

	# Legend strip at bottom
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(6.0, size.y - 4.0), "Đỏ:Cản Vàng:Path Tím:Hầm Xanh:Chuột Cam:Chef", HORIZONTAL_ALIGNMENT_LEFT, size.x - 12.0, 10, Color(0.88, 0.9, 0.94, 0.92))


func _draw_world_overlays(to_px: Callable, cell_px: float, csize: float) -> void:
	if not is_inside_tree() or get_tree() == null:
		return

	for sz in get_tree().get_nodes_in_group("surface_zones"):
		if not is_instance_valid(sz) or not (sz is Node3D):
			continue
		var n3 := sz as Node3D
		var dsize: Vector2 = sz.get("debug_size") if sz.get("debug_size") != null else Vector2(2.0, 2.0)
		var top_left: Vector2 = to_px.call(n3.global_position - Vector3(dsize.x * 0.5, 0.0, dsize.y * 0.5))
		var r_px := Vector2((dsize.x / csize) * cell_px, (dsize.y / csize) * cell_px)
		var stype := int(sz.get("surface_type"))
		var col := Color(0.55, 0.16, 0.18, 0.32) if stype == 1 else (Color(0.75, 0.48, 0.20, 0.34) if stype == 2 else Color(0.24, 0.60, 0.85, 0.38))
		draw_rect(Rect2(top_left, r_px), col, true)

	for az in get_tree().get_nodes_in_group("ambient_noise_zones"):
		if is_instance_valid(az) and az is Node3D:
			var center_px: Vector2 = to_px.call((az as Node3D).global_position)
			var r_px := (float(az.get("masking_radius")) / csize) * cell_px
			draw_arc(center_px, r_px, 0.0, TAU, 24, Color(0.2, 0.88, 0.82, 0.55), 1.2)

	for tn in get_tree().get_nodes_in_group("mouse_hole_tunnels"):
		if is_instance_valid(tn) and tn.has_method("get_all_polylines_world"):
			for line in tn.get_all_polylines_world():
				if line.size() < 2:
					continue
				var pts := PackedVector2Array()
				for p in line:
					pts.append(to_px.call(p))
				draw_polyline(pts, Color(0.92, 0.38, 0.95, 0.85), 1.8, true)

	for st in get_tree().get_nodes_in_group("stash_zones"):
		if is_instance_valid(st) and st is Node3D:
			var spx: Vector2 = to_px.call((st as Node3D).global_position)
			draw_circle(spx, 4.2, Color(0.98, 0.82, 0.22, 0.9))

	for ex in get_tree().get_nodes_in_group("escape_zones"):
		if is_instance_valid(ex) and ex is Node3D:
			var epx: Vector2 = to_px.call((ex as Node3D).global_position)
			draw_circle(epx, 4.0, Color(0.35, 1.0, 0.55, 0.95))

	for tr in get_tree().get_nodes_in_group("mouse_traps"):
		if is_instance_valid(tr) and tr is Node3D:
			var tpx: Vector2 = to_px.call((tr as Node3D).global_position)
			draw_circle(tpx, 3.2, Color(1.0, 0.18, 0.18, 1.0))

	var search_root := get_tree().current_scene
	if search_root:
		for cw in search_root.find_children("*", "ClimbableWire", true, false):
			if cw is ClimbableWire:
				var wpx: Vector2 = to_px.call((cw as ClimbableWire).get_closest_shape_anchor_world(Vector3.INF))
				draw_circle(wpx, 3.0, Color(1.0, 0.72, 0.15, 0.95))
		for ew in search_root.find_children("*", "ElectricalWire", true, false):
			if ew is ElectricalWire:
				var eps: Dictionary = (ew as ElectricalWire).get_world_endpoints()
				draw_line(to_px.call(eps["start"]), to_px.call(eps["end"]), Color(0.95, 0.68, 0.18, 0.75), 1.4)
