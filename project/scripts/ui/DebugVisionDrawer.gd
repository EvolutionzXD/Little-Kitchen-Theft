extends MeshInstance3D
class_name DebugVisionDrawer
## Live 3D debug visualizer for Chef Vision Cone + Eye LOS Ray, Mouse Stealth/Noise Ring, and Virtual Mouse!

var _chef: ChefController = null
var _mouse: MouseController = null
var _suspicion: ChefSuspicion = null
var _imm: ImmediateMesh = ImmediateMesh.new()
var _mat: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	top_level = true
	visible = false
	mesh = _imm
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = false
	material_override = _mat


func bind_targets(chef: ChefController, mouse: MouseController, suspicion: ChefSuspicion) -> void:
	_chef = chef
	_mouse = mouse
	_suspicion = suspicion


func set_debug_visible(enabled: bool) -> void:
	visible = enabled
	if not enabled:
		_imm.clear_surfaces()
	if _chef != null and is_instance_valid(_chef):
		var data: Dictionary = _chef.get_debug_minimap_data()
		var vm: VirtualMouse = data.get("virtual_mouse") as VirtualMouse
		if vm != null and is_instance_valid(vm):
			vm.show_debug_marker = enabled


func _process(_delta: float) -> void:
	if not visible:
		return
	_imm.clear_surfaces()
	_imm.surface_begin(Mesh.PRIMITIVE_LINES)

	_draw_chef_vision()
	_draw_mouse_vision()
	_draw_virtual_mouse()
	_draw_world_features()

	_imm.surface_end()


func _add_line(a: Vector3, b: Vector3, col: Color) -> void:
	_imm.surface_set_color(col)
	_imm.surface_add_vertex(a)
	_imm.surface_set_color(col)
	_imm.surface_add_vertex(b)


func _add_ring(center: Vector3, radius: float, col: Color, segs: int = 24) -> void:
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var p0 := center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		_add_line(p0, p1, col)


func _draw_chef_vision() -> void:
	if _chef == null or not is_instance_valid(_chef):
		return
	var data: Dictionary = _chef.get_debug_minimap_data()
	var ang: float = float(data.get("chef_facing", 0.0))
	var eye_y: float = _chef.bend_eye_y if _chef.is_peeking_low else _chef.standing_eye_y
	var eye_pos := _chef.global_position + Vector3(0.0, eye_y, 0.0)
	var v_range: float = _chef.get_effective_vision_range() if _chef.has_method("get_effective_vision_range") else _chef.vision_range
	var half_fov := deg_to_rad(_chef.vision_fov_deg * 0.5)

	var sees_mouse := _suspicion != null and _suspicion.is_player_in_sight
	var cone_col := Color(1.0, 0.18, 0.15, 1.0) if sees_mouse else (Color(0.45, 0.55, 1.0, 1.0) if _chef.is_blackout_active else Color(1.0, 0.72, 0.15, 1.0))

	# Vision cone fan at eye height & projected on floor (y = 0.08)
	var steps := 12
	var prev_eye := Vector3.ZERO
	var prev_floor := Vector3.ZERO
	for i in range(steps + 1):
		var t := lerpf(-half_fov, half_fov, float(i) / float(steps))
		var dir := Vector3(sin(ang + t), 0.0, cos(ang + t))
		var p_eye := eye_pos + dir * v_range
		var p_floor := _chef.global_position + Vector3(0.0, 0.08, 0.0) + dir * v_range
		if i == 0 or i == steps:
			_add_line(eye_pos, p_eye, cone_col)
			_add_line(_chef.global_position + Vector3(0.0, 0.08, 0.0), p_floor, cone_col)
		if i > 0:
			_add_line(prev_eye, p_eye, cone_col)
			_add_line(prev_floor, p_floor, cone_col)
		prev_eye = p_eye
		prev_floor = p_floor

	# Direct line-of-sight ray from Chef's eye to Mouse
	if _mouse != null and is_instance_valid(_mouse):
		var m_center := _mouse.get_body_center_global_position()
		var los_col := Color(1.0, 0.1, 0.1, 1.0) if sees_mouse else Color(0.55, 0.55, 0.65, 1.0)
		_add_line(eye_pos, m_center, los_col)


func _draw_mouse_vision() -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		return
	var is_hidden := _mouse.is_hidden_in_hide_zone()
	var col := Color(0.2, 1.0, 0.35, 1.0) if is_hidden else (Color(1.0, 0.3, 0.2, 1.0) if _mouse.current_loudness >= 2.0 else Color(1.0, 0.9, 0.2, 1.0))
	var base := _mouse.global_position + Vector3(0.0, 0.06, 0.0)
	_add_ring(base, 0.35, col, 20)
	# Noise radius ring when making sound
	if _mouse.current_loudness >= 1.2:
		_add_ring(base, clampf(_mouse.current_loudness * 1.8, 0.8, 5.5), Color(1.0, 0.45, 0.15, 1.0), 28)


func _draw_virtual_mouse() -> void:
	if _chef == null or not is_instance_valid(_chef):
		return
	var data: Dictionary = _chef.get_debug_minimap_data()
	var vm: VirtualMouse = data.get("virtual_mouse") as VirtualMouse
	if vm == null or not is_instance_valid(vm) or not vm.is_active:
		return

	vm.show_debug_marker = true
	var vm_pos := vm.global_position + Vector3(0.0, 0.16, 0.0)
	var cyan := Color(0.1, 0.95, 1.0, 1.0)

	# 3D Cyan ring + vertical pillar at VirtualMouse
	_add_ring(vm_pos, 0.30, cyan, 16)
	_add_line(vm_pos, vm_pos + Vector3(0.0, 0.85, 0.0), cyan)

	# Velocity vector arrow of VirtualMouse
	if vm.simulated_velocity.length_squared() > 0.04:
		var vel_end := vm_pos + vm.simulated_velocity.normalized() * 1.4
		_add_line(vm_pos, vel_end, Color(0.3, 1.0, 1.0, 1.0))

	# Tracking line from Chef to VirtualMouse
	_add_line(_chef.global_position + Vector3(0.0, 1.2, 0.0), vm_pos, cyan)


func _draw_world_features() -> void:
	if not is_inside_tree() or get_tree() == null:
		return

	# Chef passive awareness & effective hearing rings
	if _chef != null and is_instance_valid(_chef) and _suspicion != null:
		var c_base := _chef.global_position + Vector3(0.0, 0.05, 0.0)
		var passive_r := _suspicion.passive_awareness_range * _suspicion.blackout_hearing_multiplier
		_add_ring(c_base, passive_r, Color(1.0, 0.78, 0.25, 0.55), 28)
		var hear_r := _suspicion.max_hearing_distance * _suspicion.blackout_hearing_multiplier
		var hear_col := Color(0.75, 0.45, 1.0, 0.85) if _chef.is_blackout_active else Color(0.95, 0.55, 0.2, 0.45)
		_add_ring(c_base, hear_r, hear_col, 32)
		if _suspicion.has_last_known_sound:
			var s_pos := _suspicion.last_known_sound_position + Vector3(0.0, 0.09, 0.0)
			var j_r := maxf(_suspicion.last_sound_jitter_radius, 0.35)
			_add_ring(s_pos, j_r, Color(1.0, 0.45, 0.15, 0.9), 20)
			_add_line(s_pos, s_pos + Vector3(0.0, 0.65, 0.0), Color(1.0, 0.45, 0.15, 0.9))

	# Ambient noise masking zones (teal rings)
	for az in get_tree().get_nodes_in_group("ambient_noise_zones"):
		if is_instance_valid(az) and az is Node3D:
			var r := float(az.get("masking_radius"))
			var p := (az as Node3D).global_position
			_add_ring(Vector3(p.x, 0.08, p.z), r, Color(0.2, 0.88, 0.82, 0.9), 28)

	# Mouse hole tunnels (magenta polylines)
	for tn in get_tree().get_nodes_in_group("mouse_hole_tunnels"):
		if is_instance_valid(tn) and tn.has_method("get_all_polylines_world"):
			for line in tn.get_all_polylines_world():
				for i in range(line.size() - 1):
					var a: Vector3 = line[i] + Vector3(0.0, 0.10, 0.0)
					var b: Vector3 = line[i + 1] + Vector3(0.0, 0.10, 0.0)
					_add_line(a, b, Color(0.95, 0.35, 0.95, 1.0))

	# Mouse traps (red-orange marker)
	for tr in get_tree().get_nodes_in_group("mouse_traps"):
		if is_instance_valid(tr) and tr is Node3D:
			var p := (tr as Node3D).global_position + Vector3(0.0, 0.08, 0.0)
			var armed := int(tr.get("current_state")) == 0
			var col := Color(1.0, 0.25, 0.15, 1.0) if armed else Color(0.55, 0.55, 0.55, 0.8)
			_add_ring(p, 0.26, col, 12)
			_add_line(p, p + Vector3(0.0, 0.55, 0.0), col)
