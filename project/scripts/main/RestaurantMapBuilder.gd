@tool
extends Node3D
class_name RestaurantMapBuilder
## Full 32m x 25m vintage amber-wood Restaurant Map matching the architectural floor plan:
## - NE: STORAGE (X: +2..+16, Z: -12.5..-6.8)
## - E:  KITCHEN (X: +2..+16, Z: -6.8..+3.0) with stove, copper pots, prep island, sink, fridge, partitions
## - SE: RESTROOMS (2 stalls), MNG OFFICE (L-desk), EMPLOYEE BREAK AREA, service corridor
## - NW: PATIO / DINING NORTH with semicircular fountains & angled 4-seat tables
## - W:  FOYER / ENTRY LOBBY with double entrance doors & host stand
## - SW: MAIN DINING & U-BAR HALL with U-shaped bar counter, center island, dining tables, & central FOUNTAIN.

const DOOR_SCENE := preload("res://scenes/props/RoomDoor.tscn")
const HIDE_SCENE := preload("res://scenes/props/HideZone.tscn")
const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

var _outline_pass: ShaderMaterial
var _mat_wall_cream: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_wood_warm: StandardMaterial3D
var _mat_wood_honey: StandardMaterial3D
var _mat_floor_tile_a: StandardMaterial3D
var _mat_floor_tile_b: StandardMaterial3D
var _mat_floor_foyer: StandardMaterial3D
var _mat_floor_kitchen: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_copper: StandardMaterial3D
var _mat_cast_iron: StandardMaterial3D
var _mat_ceramic: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_bulb_glow: StandardMaterial3D
var _mat_flame_glow: StandardMaterial3D
var _mat_blade: StandardMaterial3D
var _mat_glass_amber: StandardMaterial3D


func _ready() -> void:
	_rebuild_restaurant()


func _rebuild_restaurant() -> void:
	for c in get_children():
		c.queue_free()

	_init_materials()
	_build_floors_and_outer_shell()
	_build_interior_walls_and_doors()
	_build_storage_room()
	_build_kitchen_room()
	_build_restrooms_office_and_break()
	_build_dining_north_patio()
	_build_foyer_lobby()
	_build_main_dining_and_ubar()
	_build_outdoor_trash_alley()
	_build_lighting_and_beams()


func _init_materials() -> void:
	_outline_pass = ShaderMaterial.new()
	_outline_pass.shader = INK_OUTLINE_SHADER
	_outline_pass.set_shader_parameter("outline_color", Color(0.05, 0.03, 0.015, 1.0))
	_outline_pass.set_shader_parameter("outline_width", 0.018)
	_mat_wall_cream = _make_mat(Color(0.76, 0.59, 0.32), 0.78, 0.0)
	_mat_wood_dark = _make_mat(Color(0.22, 0.13, 0.06), 0.78, 0.0)
	_mat_wood_warm = _make_mat(Color(0.45, 0.27, 0.11), 0.64, 0.0)
	_mat_wood_honey = _make_mat(Color(0.68, 0.48, 0.22), 0.56, 0.0)
	_mat_floor_tile_a = _make_mat(Color(0.72, 0.55, 0.28), 0.52, 0.0)
	_mat_floor_tile_b = _make_mat(Color(0.30, 0.19, 0.08), 0.54, 0.0)
	_mat_floor_foyer = _make_mat(Color(0.56, 0.36, 0.15), 0.58, 0.0)
	_mat_floor_kitchen = _make_mat(Color(0.60, 0.44, 0.21), 0.48, 0.0)
	_mat_brass = _make_mat(Color(0.90, 0.65, 0.20), 0.26, 0.85)
	_mat_copper = _make_mat(Color(0.82, 0.44, 0.18), 0.28, 0.82)
	_mat_cast_iron = _make_mat(Color(0.12, 0.08, 0.05), 0.72, 0.45)
	_mat_ceramic = _make_mat(Color(0.84, 0.72, 0.46), 0.30, 0.0)
	_mat_blade = _make_mat(Color(0.78, 0.70, 0.54), 0.20, 0.88)

	_mat_water = _make_mat(Color(0.42, 0.34, 0.18, 0.78), 0.10, 0.22)
	_mat_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_glass_amber = _make_mat(Color(0.85, 0.58, 0.18, 0.72), 0.15, 0.10)
	_mat_glass_amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_bulb_glow = _make_mat(Color(1.0, 0.86, 0.45), 0.2, 0.0)
	_mat_bulb_glow.emission_enabled = true
	_mat_bulb_glow.emission = Color(1.0, 0.78, 0.30)
	_mat_bulb_glow.emission_energy_multiplier = 3.0

	_mat_flame_glow = _make_mat(Color(1.0, 0.55, 0.12), 0.3, 0.0)
	_mat_flame_glow.emission_enabled = true
	_mat_flame_glow.emission = Color(1.0, 0.48, 0.08)
	_mat_flame_glow.emission_energy_multiplier = 2.6


func _make_mat(col: Color, rough: float, metal: float, add_outline: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if add_outline and _outline_pass != null:
		m.next_pass = _outline_pass
	return m


func _add_solid_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, occludable: bool = false) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.position = pos
	box.size = sz
	box.rotation_degrees = rot_deg
	box.material = mat
	box.use_collision = true
	box.add_to_group("nav_walkable")
	if occludable:
		box.add_to_group("occludable")
	parent.add_child(box)
	return box


func _add_visual_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_visual_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = 16
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_solid_cyl(parent: Node3D, pos: Vector3, radius: float, h: float, mat: Material) -> CSGCylinder3D:
	var c := CSGCylinder3D.new()
	c.position = pos
	c.radius = radius
	c.height = h
	c.sides = 18
	c.material = mat
	c.use_collision = true
	c.add_to_group("nav_walkable")
	parent.add_child(c)
	return c


func _spawn_kaykit_model(parent: Node3D, gltf_name: String, pos: Vector3, rot_y_deg: float = 0.0, scale_val: float = 0.85) -> void:
	var path := "res://assets/models/kaykit_restaurant/" + gltf_name
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	inst.scale = Vector3(scale_val, scale_val, scale_val)
	_apply_ink_outline_recursive(inst)
	parent.add_child(inst)


func _apply_ink_outline_recursive(node: Node) -> void:
	if node is MeshInstance3D and _outline_pass != null:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var smat := mi.get_active_material(s)
				if smat != null:
					var dup := smat.duplicate()
					dup.next_pass = _outline_pass
					mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_apply_ink_outline_recursive(c)


func _add_hide_zone(parent: Node3D, pos: Vector3, zone_name: String) -> void:
	if Engine.is_editor_hint():
		return
	var hz := HIDE_SCENE.instantiate()
	hz.position = pos
	hz.set("hide_zone_name", zone_name)
	parent.add_child(hz)


func _add_door(parent: Node3D, pos: Vector3, rot_y_deg: float, door_name: String) -> void:
	var d := DOOR_SCENE.instantiate()
	d.name = door_name
	d.position = pos
	d.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(d)


func _add_wall_with_door_gap(parent: Node3D, is_x_axis: bool, fixed_coord: float, start_c: float, end_c: float, gap_center: float, gap_width: float, mat: Material, height: float = 4.0) -> void:
	var gap_min := gap_center - gap_width * 0.5
	var gap_max := gap_center + gap_width * 0.5
	var seg1_len := gap_min - start_c
	var seg2_len := end_c - gap_max
	if seg1_len > 0.05:
		var c1 := (start_c + gap_min) * 0.5
		if is_x_axis:
			_add_solid_box(parent, Vector3(c1, height * 0.5, fixed_coord), Vector3(seg1_len, height, 0.3), mat, Vector3.ZERO, true)
		else:
			_add_solid_box(parent, Vector3(fixed_coord, height * 0.5, c1), Vector3(0.3, height, seg1_len), mat, Vector3.ZERO, true)
	if seg2_len > 0.05:
		var c2 := (gap_max + end_c) * 0.5
		if is_x_axis:
			_add_solid_box(parent, Vector3(c2, height * 0.5, fixed_coord), Vector3(seg2_len, height, 0.3), mat, Vector3.ZERO, true)
		else:
			_add_solid_box(parent, Vector3(fixed_coord, height * 0.5, c2), Vector3(0.3, height, seg2_len), mat, Vector3.ZERO, true)
	# Lintel above doorway (y: 3.15 .. 4.0)
	var lintel_h := maxf(height - 3.15, 0.4)
	if is_x_axis:
		_add_solid_box(parent, Vector3(gap_center, height - lintel_h * 0.5, fixed_coord), Vector3(gap_width, lintel_h, 0.3), mat, Vector3.ZERO, true)
	else:
		_add_solid_box(parent, Vector3(fixed_coord, height - lintel_h * 0.5, gap_center), Vector3(0.3, lintel_h, gap_width), mat, Vector3.ZERO, true)


func _build_floors_and_outer_shell() -> void:
	var root := Node3D.new()
	root.name = "OuterShellAndFloors"
	add_child(root)

	# Unified solid floor slab (32.4m x 25.4m) so mouse/props never fall through seams
	_add_solid_box(root, Vector3(0.0, -0.15, 0.0), Vector3(32.6, 0.30, 25.6), _mat_floor_tile_a)

	# Visual zone floor inlays matching the restaurant diagram
	_add_visual_box(root, Vector3(-7.0, 0.005, -1.5), Vector3(17.8, 0.01, 5.0), _mat_floor_foyer)      # Foyer wood floor
	_add_visual_box(root, Vector3(9.0, 0.005, -1.9), Vector3(13.8, 0.01, 9.8), _mat_floor_kitchen)     # Kitchen floor
	_add_visual_box(root, Vector3(9.0, 0.005, -9.65), Vector3(13.8, 0.01, 5.6), _mat_wood_honey)       # Storage floor
	_add_visual_box(root, Vector3(7.4, 0.005, 7.6), Vector3(6.4, 0.01, 4.8), _mat_floor_tile_b)        # Restrooms floor
	_add_visual_box(root, Vector3(13.8, 0.005, 7.3), Vector3(4.3, 0.01, 4.2), _mat_floor_foyer)        # Mng Office floor
	_add_visual_box(root, Vector3(11.9, 0.005, 10.95), Vector3(8.1, 0.01, 3.0), _mat_wood_honey)       # Employee Break floor

	# Checkered vintage amber tiles in Kitchen for classic Ratatouille x Bendy feel
	for gx in range(3, 16, 2):
		for gz in range(-6, 3, 2):
			_add_visual_box(root, Vector3(float(gx), 0.011, float(gz)), Vector3(0.96, 0.004, 0.96), _mat_floor_tile_b)
			_add_visual_box(root, Vector3(float(gx) + 1.0, 0.011, float(gz) + 1.0), Vector3(0.96, 0.004, 0.96), _mat_floor_tile_b)

	# Outer Perimeter Walls (X: -16..+16, Z: -12.5..+12.5, H: 4.0m)
	_add_solid_box(root, Vector3(0.0, 2.0, -12.65), Vector3(32.6, 4.0, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(0.0, 2.0, 12.65), Vector3(32.6, 4.0, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	# West Outer Wall split with a glowing Mouse Hole at Z = -1.5 (height 0.44m) connecting Trash Alley -> Foyer!
	_add_solid_box(root, Vector3(-16.15, 2.0, -7.25), Vector3(0.3, 4.0, 10.9), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-16.15, 2.0, 5.75), Vector3(0.3, 4.0, 13.9), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-16.15, 2.22, -1.5), Vector3(0.3, 3.56, 0.60), _mat_wood_dark, Vector3.ZERO, true)
	# Brass frame around Alley Mouse Hole
	_add_visual_box(root, Vector3(-16.15, 0.46, -1.5), Vector3(0.36, 0.05, 0.68), _mat_brass)
	_add_solid_box(root, Vector3(16.15, 2.0, 0.0), Vector3(0.3, 4.0, 25.6), _mat_wood_dark, Vector3.ZERO, true)

	# Subtle brass crown molding along outer walls + Interior Restaurant Roof (leaves Outdoor Alley OPEN to the starry night sky!)
	_add_visual_box(root, Vector3(0.0, 3.85, -12.46), Vector3(32.0, 0.14, 0.08), _mat_brass)
	_add_visual_box(root, Vector3(0.0, 3.85, 12.46), Vector3(32.0, 0.14, 0.08), _mat_brass)
	_add_solid_box(root, Vector3(0.0, 4.10, 0.0), Vector3(32.6, 0.22, 25.6), _mat_wood_dark)


func _build_interior_walls_and_doors() -> void:
	var walls := Node3D.new()
	walls.name = "InteriorWalls"
	add_child(walls)

	# 1. Main Spine Wall separating West (Dining/Foyer) and East (Storage/Kitchen) at X = +2.0, Z: -12.5..+3.0
	#    Doorway at Z = -3.4 (Dining North <-> Kitchen) and mouse-hole gap near Z = -10.5
	_add_wall_with_door_gap(walls, false, 2.0, -12.5, 3.0, -3.4, 1.5, _mat_wood_warm)
	_add_door(walls, Vector3(2.0, 0.0, -3.4), 90.0, "Door_Kitchen_DiningNorth")

	# 2. Wall between STORAGE (North) and KITCHEN (South) at Z = -6.8, X: +2.0..+16.0
	#    Wide open service pass at X = +12.5 (width 2.8m) matching the floor plan
	_add_wall_with_door_gap(walls, true, -6.8, 2.0, 16.0, 12.5, 2.8, _mat_wood_warm)

	# 3. South Wall of KITCHEN separating Kitchen from Service Corridor at Z = +3.0, X: +2.0..+16.0
	#    Wide service passage at X = +14.2 (width 2.6m) AND doorway at X = +4.6 (width 1.6m)
	_add_solid_box(walls, Vector3(2.9, 2.0, 3.0), Vector3(1.8, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(9.1, 2.0, 3.0), Vector3(7.4, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(4.6, 3.58, 3.0), Vector3(1.6, 0.84, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_door(walls, Vector3(4.6, 0.0, 3.0), 0.0, "Door_Kitchen_Corridor")

	# 4. Wall between PATIO / DINING NORTH and FOYER at Z = -4.0, X: -16.0..+2.0
	#    Matches the 3 arched/double openings in the diagram!
	_add_solid_box(walls, Vector3(-13.8, 2.0, -4.0), Vector3(4.4, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(-8.2, 2.0, -4.0), Vector3(2.8, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(-3.0, 2.0, -4.0), Vector3(3.2, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(1.1, 2.0, -4.0), Vector3(1.8, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	# Overhead arch lintel across the openings
	_add_solid_box(walls, Vector3(-7.0, 3.58, -4.0), Vector3(18.0, 0.84, 0.3), _mat_wood_warm, Vector3.ZERO, true)

	# 5. Vestibule / Main Entrance Box on Far West of Foyer (X: -16..-13, Z: -4..+1)
	_add_wall_with_door_gap(walls, false, -13.0, -4.0, 1.0, -1.5, 1.8, _mat_wood_dark)
	_add_solid_box(walls, Vector3(-14.5, 2.0, 1.0), Vector3(3.0, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)

	# 6. RESTROOMS block (X: +4.2..+9.8, Z: +5.2..+10.0) — 2 side-by-side stalls leaving a wide 2.4m hallway to MNG Office!
	_add_solid_box(walls, Vector3(4.2, 2.0, 7.6), Vector3(0.3, 4.0, 4.8), _mat_wood_dark, Vector3.ZERO, true)   # West wall
	_add_solid_box(walls, Vector3(7.0, 2.0, 7.6), Vector3(0.24, 4.0, 4.8), _mat_wood_dark, Vector3.ZERO, true)  # Center divider
	_add_solid_box(walls, Vector3(9.8, 2.0, 7.6), Vector3(0.3, 4.0, 4.8), _mat_wood_dark, Vector3.ZERO, true)   # East wall
	_add_solid_box(walls, Vector3(7.0, 2.0, 10.0), Vector3(5.8, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)  # South wall
	# North wall of Restrooms with 2 cleanly fitted 1.48m doorways (no wall clipping into door frames!)
	_add_solid_box(walls, Vector3(4.53, 2.0, 5.2), Vector3(0.66, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(7.00, 2.0, 5.2), Vector3(1.32, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(9.47, 2.0, 5.2), Vector3(0.66, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(7.0, 3.58, 5.2), Vector3(5.8, 0.84, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_door(walls, Vector3(5.6, 0.0, 5.2), 0.0, "Door_Restroom_Left")
	_add_door(walls, Vector3(8.4, 0.0, 5.2), 0.0, "Door_Restroom_Right")

	# 7. MNG OFFICE (Manager's Office, X: +12.2..+16.0, Z: +5.2..+9.4) — clean 1.52m doorway at X=12.2, Z=6.6
	_add_solid_box(walls, Vector3(14.1, 2.0, 5.2), Vector3(3.8, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)  # North wall
	_add_solid_box(walls, Vector3(14.1, 2.0, 9.4), Vector3(3.8, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)  # South wall
	_add_wall_with_door_gap(walls, false, 12.2, 5.2, 9.4, 6.6, 1.52, _mat_wood_warm)
	_add_door(walls, Vector3(12.2, 0.0, 6.6), 90.0, "Door_MngOffice")

	# 8. EMPLOYEE BREAK AREA (SE corner, X: +7.6..+16.0, Z: +9.4..+12.5)
	_add_solid_box(walls, Vector3(7.6, 2.0, 11.25), Vector3(0.3, 4.0, 2.5), _mat_wood_warm, Vector3.ZERO, true)


func _build_storage_room() -> void:
	var root := Node3D.new()
	root.name = "Room_Storage"
	add_child(root)

	# Partition bays along North Storage wall matching the diagram's 3 storage alcoves
	_add_solid_box(root, Vector3(5.8, 1.8, -10.4), Vector3(0.24, 3.6, 4.0), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(10.8, 1.8, -10.8), Vector3(0.24, 3.6, 3.2), _mat_wood_warm, Vector3.ZERO, true)

	# Heavy wooden pantry shelves with hide space underneath (y: 0.35..0.95)
	var shelves := [
		{ "pos": Vector3(3.8, 0.72, -11.95), "sz": Vector3(3.0, 0.76, 0.85) },
		{ "pos": Vector3(8.3, 0.72, -11.95), "sz": Vector3(4.2, 0.76, 0.85) },
		{ "pos": Vector3(15.45, 0.72, -9.2), "sz": Vector3(0.9, 0.76, 3.6) },
	]
	for sp in shelves:
		var p: Vector3 = sp["pos"]
		var sz: Vector3 = sp["sz"]
		_add_solid_box(root, p, sz, _mat_wood_warm, Vector3.ZERO, true)
		_add_hide_zone(root, Vector3(p.x, 0.14, p.z), "Gầm kệ Kho nguyên liệu")
		# Upper shelf plank
		_add_solid_box(root, Vector3(p.x, 2.0, p.z), Vector3(sz.x, 0.08, sz.z * 0.85), _mat_wood_honey)

	# Stacked supply crates & flour sacks in storage alcoves
	_add_solid_box(root, Vector3(3.2, 1.35, -11.95), Vector3(0.6, 0.5, 0.6), _mat_wood_honey)
	_add_solid_box(root, Vector3(4.1, 1.32, -11.95), Vector3(0.55, 0.44, 0.55), _mat_wood_dark)
	_add_solid_box(root, Vector3(8.0, 1.38, -11.95), Vector3(0.7, 0.56, 0.6), _mat_wood_honey)
	_add_visual_cyl(root, Vector3(9.2, 1.32, -11.95), 0.24, 0.26, 0.45, _mat_ceramic)


func _build_kitchen_room() -> void:
	var root := Node3D.new()
	root.name = "Room_Kitchen"
	add_child(root)

	# Internal kitchen prep partition matching the L-shaped divider inside KITCHEN on the floor plan
	_add_solid_box(root, Vector3(11.6, 1.6, -4.4), Vector3(0.24, 3.2, 4.4), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(8.5, 1.6, -2.2), Vector3(3.4, 3.2, 0.24), _mat_wood_warm, Vector3.ZERO, true)

	# North Kitchen Counter along Z = -6.2 (X: 3.5..10.5) — Stove + Range Hood + Sink
	_add_solid_box(root, Vector3(7.0, 0.65, -6.15), Vector3(7.0, 0.70, 1.0), _mat_wood_honey, Vector3.ZERO, true)
	_add_visual_box(root, Vector3(7.0, 0.98, -5.64), Vector3(7.02, 0.07, 0.04), _mat_brass)
	for lx in [3.6, 7.0, 10.4]:
		_add_solid_box(root, Vector3(lx, 0.15, -6.15), Vector3(0.2, 0.3, 1.0), _mat_cast_iron)
	_add_hide_zone(root, Vector3(7.0, 0.14, -6.15), "Gầm quầy bếp Bắc")

	# Gas Stove (X: 5.5, Z: -6.15) with 4 knobs, iron grates, giant Copper Soup Pot & Cast-Iron Skillet
	_add_solid_box(root, Vector3(5.5, 1.05, -6.15), Vector3(1.4, 0.10, 0.85), _mat_cast_iron)
	for i in 4:
		_add_visual_cyl(root, Vector3(5.02 + float(i) * 0.32, 1.04, -5.71), 0.04, 0.04, 0.05, _mat_brass, Vector3(90, 0, 0))
	# Copper Soup Pot (left burner) + burner flame glow
	_add_visual_cyl(root, Vector3(5.15, 1.32, -6.15), 0.24, 0.22, 0.36, _mat_copper)
	_add_visual_cyl(root, Vector3(5.17, 1.52, -6.15), 0.25, 0.25, 0.03, _mat_brass, Vector3(0, 0, -7))
	_add_visual_cyl(root, Vector3(5.15, 1.12, -6.15), 0.16, 0.16, 0.02, _mat_flame_glow)
	# Cast-Iron Skillet (right burner)
	_add_visual_cyl(root, Vector3(5.85, 1.17, -6.15), 0.22, 0.19, 0.08, _mat_cast_iron)
	_add_visual_box(root, Vector3(5.85, 1.20, -5.82), Vector3(0.055, 0.025, 0.36), _mat_cast_iron, Vector3(-8, 0, 0))
	# Range Hood above Stove
	_add_visual_box(root, Vector3(5.5, 2.75, -6.15), Vector3(1.7, 0.35, 0.95), _mat_brass)
	_add_visual_box(root, Vector3(5.5, 3.45, -6.25), Vector3(0.55, 1.1, 0.50), _mat_copper)

	# Kitchen Sink & Gooseneck Faucet (X: 8.8, Z: -6.15)
	_add_solid_box(root, Vector3(8.8, 1.03, -6.15), Vector3(1.2, 0.06, 0.78), _mat_brass)
	_add_visual_cyl(root, Vector3(8.8, 1.26, -6.50), 0.038, 0.042, 0.44, _mat_brass)
	_add_visual_box(root, Vector3(8.8, 1.46, -6.36), Vector3(0.05, 0.05, 0.28), _mat_brass)
	for i in 5:
		_add_visual_cyl(root, Vector3(7.85, 1.02 + float(i) * 0.032, -6.12), 0.19, 0.14, 0.026, _mat_ceramic)

	# Retro Giant Fridge on East Kitchen Wall (X: 15.1, Z: -4.8)
	_add_solid_box(root, Vector3(15.1, 1.10, -4.8), Vector3(1.2, 2.20, 1.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_visual_box(root, Vector3(14.48, 1.35, -4.45), Vector3(0.06, 0.65, 0.06), _mat_brass)

	# East Counter (X: 15.35, Z: -1.2)
	_add_solid_box(root, Vector3(15.35, 0.65, -1.2), Vector3(1.0, 0.70, 4.4), _mat_wood_honey, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(15.35, 0.15, -3.2), Vector3(1.0, 0.30, 0.2), _mat_cast_iron)
	_add_solid_box(root, Vector3(15.35, 0.15, 0.8), Vector3(1.0, 0.30, 0.2), _mat_cast_iron)
	_add_hide_zone(root, Vector3(15.35, 0.14, -1.2), "Gầm quầy bếp Đông")
	# Spice rack & jars on East Wall
	_add_visual_box(root, Vector3(15.78, 1.75, -1.2), Vector3(0.32, 0.06, 3.2), _mat_wood_warm)
	for j in 7:
		_add_visual_cyl(root, Vector3(15.74, 1.90, -2.5 + float(j) * 0.42), 0.065, 0.075, 0.22, _mat_glass_amber)

	# Central Kitchen Prep Island (X: 8.4, Z: 0.5) — holds Royal Cheese Vault + Cleaver + Hanging Pot Rack!
	_add_solid_box(root, Vector3(8.4, 0.65, 0.5), Vector3(3.2, 0.70, 1.45), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(7.3, 1.03, 0.5), Vector3(0.90, 0.06, 0.72), _mat_wood_honey) # Cutting board
	_add_solid_box(root, Vector3(6.9, 0.15, 0.5), Vector3(0.2, 0.3, 1.45), _mat_brass)
	_add_solid_box(root, Vector3(9.9, 0.15, 0.5), Vector3(0.2, 0.3, 1.45), _mat_brass)
	_add_hide_zone(root, Vector3(8.4, 0.14, 0.5), "Gầm đảo bếp trung tâm")

	# Giant Cleaver embedded in Cutting Board + KayKit Low-Poly Knife, Cutting Board & Dishrack!
	_add_visual_box(root, Vector3(7.15, 1.19, 0.48), Vector3(0.015, 0.24, 0.36), _mat_blade, Vector3(0, 14, -10))
	_add_visual_cyl(root, Vector3(7.11, 1.30, 0.72), 0.026, 0.026, 0.22, _mat_wood_dark, Vector3(82, 14, 0))
	_spawn_kaykit_model(root, "cuttingboard.gltf", Vector3(7.55, 1.01, 0.45), 15.0, 0.90)
	_spawn_kaykit_model(root, "knife.gltf", Vector3(7.65, 1.07, 0.55), -35.0, 0.95)
	_spawn_kaykit_model(root, "dishrack_plates.gltf", Vector3(9.65, 1.00, -6.10), 0.0, 0.72)
	_spawn_kaykit_model(root, "crate.gltf", Vector3(3.6, 0.0, -4.8), 12.0, 0.65)
	_spawn_kaykit_model(root, "chair_stool.gltf", Vector3(6.2, 0.0, 1.45), 0.0, 0.80)

	# Overhead Brass Hanging Pot Rack above Prep Island (y = 2.55)
	_add_visual_box(root, Vector3(8.4, 2.55, 0.5), Vector3(2.5, 0.06, 0.90), _mat_cast_iron)
	for cx in [7.2, 9.6]:
		for cz in [0.1, 0.9]:
			_add_visual_cyl(root, Vector3(cx, 3.28, cz), 0.015, 0.015, 1.45, _mat_brass)
	for idx in 4:
		var px := 7.5 + float(idx) * 0.60
		var pz := 0.18 if idx % 2 == 0 else 0.82
		_add_visual_cyl(root, Vector3(px, 2.38, pz), 0.014, 0.014, 0.30, _mat_brass)
		_add_visual_cyl(root, Vector3(px, 2.15, pz), 0.18, 0.18, 0.05, _mat_copper if idx % 2 == 0 else _mat_cast_iron, Vector3(90, 0, 0))

	# Step Stool next to Prep Island so mouse can hop up easily
	_add_solid_box(root, Vector3(6.2, 0.24, 0.5), Vector3(0.58, 0.48, 0.58), _mat_wood_dark)


func _build_restrooms_office_and_break() -> void:
	var root := Node3D.new()
	root.name = "Room_StaffAndRestrooms"
	add_child(root)

	# Two Restrooms (Left X=5.6, Right X=8.4; Z: 5.2..10.0)
	for rx in [5.6, 8.4]:
		# Sink vanity on North wall (z = 5.65)
		_add_solid_box(root, Vector3(rx + 0.7, 0.68, 5.68), Vector3(1.1, 0.64, 0.58), _mat_wood_warm)
		_add_visual_cyl(root, Vector3(rx + 0.7, 1.04, 5.68), 0.22, 0.18, 0.08, _mat_ceramic)
		# Toilet stall on South wall (z = 9.25)
		_add_solid_box(root, Vector3(rx, 0.24, 9.25), Vector3(0.46, 0.48, 0.64), _mat_ceramic)
		_add_solid_box(root, Vector3(rx, 0.62, 9.52), Vector3(0.46, 0.46, 0.24), _mat_ceramic)
		_add_hide_zone(root, Vector3(rx + 0.7, 0.14, 5.68), "Gầm bồn rửa Nhà vệ sinh")

	# MNG OFFICE (X: 11.8..16.0, Z: 5.2..9.4) — L-shaped Manager Desk + Chair
	_add_solid_box(root, Vector3(14.5, 0.65, 8.2), Vector3(2.4, 0.70, 0.95), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(15.25, 0.65, 6.8), Vector3(0.95, 0.70, 1.9), _mat_wood_dark, Vector3.ZERO, true)
	_add_hide_zone(root, Vector3(14.3, 0.14, 8.2), "Gầm bàn Quản lý (MNG Office)")
	# Office step crate & chair
	_add_solid_box(root, Vector3(13.1, 0.24, 7.6), Vector3(0.55, 0.48, 0.55), _mat_wood_warm)

	# EMPLOYEE BREAK AREA (X: 7.6..16.0, Z: 9.4..12.5) — Angled Break Table + 4 Chairs
	_build_dining_table_set(root, Vector3(13.6, 0.0, 11.1), 45.0, "Gầm bàn Khu nghỉ nhân viên")
	# Staff Locker against North Break Wall
	_add_solid_box(root, Vector3(9.4, 1.05, 10.45), Vector3(1.8, 2.1, 0.6), _mat_wood_dark, Vector3.ZERO, true)


func _build_dining_north_patio() -> void:
	var root := Node3D.new()
	root.name = "Room_DiningNorth"
	add_child(root)

	# Two semicircular Fountains along North-West Patio wall matching the floor plan
	for fx in [-12.2, -5.8]:
		_add_solid_cyl(root, Vector3(fx, 0.35, -11.5), 1.25, 0.70, _mat_ceramic)
		_add_visual_cyl(root, Vector3(fx, 0.68, -11.5), 1.05, 1.05, 0.08, _mat_water)
		_add_visual_cyl(root, Vector3(fx, 0.85, -11.5), 0.22, 0.28, 0.55, _mat_brass)

	# Angled 4-seat Dining Tables matching the North Dining diagram
	var tables := [
		Vector3(-12.6, 0.0, -7.2),
		Vector3(-8.4, 0.0, -7.2),
		Vector3(-4.2, 0.0, -7.2),
		Vector3(-1.2, 0.0, -9.2),
		Vector3(-9.2, 0.0, -10.2),
	]
	for tp in tables:
		_build_dining_table_set(root, tp, 45.0, "Gầm bàn Sảnh Bắc")


func _build_foyer_lobby() -> void:
	var root := Node3D.new()
	root.name = "Room_Foyer"
	add_child(root)

	# Host Reception Desk (J) in center of Foyer
	_add_solid_box(root, Vector3(-8.5, 0.58, -1.5), Vector3(0.85, 1.16, 1.95), _mat_wood_dark, Vector3.ZERO, true)
	_add_visual_box(root, Vector3(-8.5, 1.18, -1.5), Vector3(0.92, 0.06, 2.02), _mat_brass)

	# Waiting Lounge chairs on East side of Foyer
	_add_solid_box(root, Vector3(-3.8, 0.28, -2.5), Vector3(0.75, 0.56, 0.75), _mat_wood_warm)
	_add_solid_box(root, Vector3(-3.8, 0.28, -0.5), Vector3(0.75, 0.56, 0.75), _mat_wood_warm)
	_add_solid_box(root, Vector3(-1.4, 0.28, -1.5), Vector3(0.95, 0.56, 1.55), _mat_wood_warm)
	_add_hide_zone(root, Vector3(-1.4, 0.14, -1.5), "Gầm ghế chờ Sảnh lễ tân")


func _build_main_dining_and_ubar() -> void:
	var root := Node3D.new()
	root.name = "Room_MainDiningBar"
	add_child(root)

	# Iconic U-SHAPED BAR (G) at (-9.0, 0, +6.6) with center island (G) & barstools!
	# North bar wing, West bar wing, South bar wing, and partial East curve
	_add_solid_box(root, Vector3(-9.0, 0.62, 4.4), Vector3(4.8, 0.92, 0.72), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-11.05, 0.62, 6.6), Vector3(0.72, 0.92, 4.4), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-9.0, 0.62, 8.8), Vector3(4.8, 0.92, 0.72), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-6.95, 0.62, 7.6), Vector3(0.72, 0.92, 2.4), _mat_wood_dark, Vector3.ZERO, true)
	# Brass bar top rails
	_add_visual_box(root, Vector3(-9.0, 1.09, 4.4), Vector3(4.88, 0.05, 0.78), _mat_brass)
	_add_visual_box(root, Vector3(-9.0, 1.09, 8.8), Vector3(4.88, 0.05, 0.78), _mat_brass)
	# Inner Bar Island (G)
	_add_solid_box(root, Vector3(-9.0, 0.56, 6.6), Vector3(1.8, 0.80, 1.15), _mat_wood_warm, Vector3.ZERO, true)
	_add_hide_zone(root, Vector3(-9.0, 0.14, 6.6), "Gầm đảo Quầy Bar chữ U")
	_add_hide_zone(root, Vector3(-9.0, 0.14, 4.4), "Gầm Quầy Bar Bắc")
	# Barstools along South & East side of U-Bar (SOLID collision + KayKit low-poly barstools!)
	for bx in [-10.4, -9.2, -8.0]:
		_add_solid_cyl(root, Vector3(bx, 0.36, 9.65), 0.22, 0.72, _mat_wood_honey)
		_spawn_kaykit_model(root, "chair_stool.gltf", Vector3(bx, 0.0, 9.65), 0.0, 0.85)
	# Bar bottles & brass glassware on U-Bar top + central bar bottle tier so the bar looks lively!
	for i in 5:
		_add_visual_cyl(root, Vector3(-10.4 + float(i) * 0.70, 1.24, 4.4), 0.055, 0.06, 0.26, _mat_glass_amber)
	_add_solid_box(root, Vector3(-9.0, 1.08, 6.6), Vector3(1.1, 0.24, 0.55), _mat_wood_dark)
	for i in 4:
		_add_visual_cyl(root, Vector3(-9.36 + float(i) * 0.24, 1.32, 6.6), 0.05, 0.055, 0.24, _mat_copper if i % 2 == 0 else _mat_glass_amber)

	# Central Circular FOUNTAIN + elongated North-South water channel at (-1.0, 0, +8.2)
	_add_solid_cyl(root, Vector3(-1.0, 0.36, 8.2), 1.35, 0.72, _mat_ceramic)
	_add_visual_cyl(root, Vector3(-1.0, 0.70, 8.2), 1.12, 1.12, 0.08, _mat_water)
	_add_visual_cyl(root, Vector3(-1.0, 1.05, 8.2), 0.20, 0.32, 0.80, _mat_brass)
	_add_solid_box(root, Vector3(-1.0, 0.20, 5.8), Vector3(0.90, 0.40, 2.2), _mat_ceramic)
	_add_solid_box(root, Vector3(-1.0, 0.20, 10.6), Vector3(0.90, 0.40, 2.2), _mat_ceramic)
	_add_visual_box(root, Vector3(-1.0, 0.41, 5.8), Vector3(0.68, 0.04, 2.0), _mat_water)
	_add_visual_box(root, Vector3(-1.0, 0.41, 10.6), Vector3(0.68, 0.04, 2.0), _mat_water)

	# Angled Dining Tables (R) along West Wall & South of Bar
	var dining_tables := [
		Vector3(-13.8, 0.0, 4.6),
		Vector3(-13.8, 0.0, 9.2),
		Vector3(-10.2, 0.0, 11.0),
		Vector3(-6.2, 0.0, 11.0),
	]
	for tp in dining_tables:
		_build_dining_table_set(root, tp, 45.0, "Gầm bàn Phòng Ăn Chính")


func _build_dining_table_set(parent: Node3D, center: Vector3, rot_y: float, hide_label: String) -> void:
	var holder := Node3D.new()
	holder.position = center
	holder.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	parent.add_child(holder)

	# Table top elevated at y=0.78 with clearance underneath for mouse hiding!
	_add_solid_box(holder, Vector3(0.0, 0.78, 0.0), Vector3(1.35, 0.12, 1.35), _mat_wood_honey, Vector3.ZERO, true)
	_add_solid_box(holder, Vector3(0.0, 0.36, 0.0), Vector3(0.22, 0.72, 0.22), _mat_wood_dark)
	_add_hide_zone(holder, Vector3(0.0, 0.14, 0.0), hide_label)

	# 4 SOLID vintage wooden chairs around the table (fixes noclip!)
	for offset in [Vector3(0.92, 0.24, 0.0), Vector3(-0.92, 0.24, 0.0), Vector3(0.0, 0.24, 0.92), Vector3(0.0, 0.24, -0.92)]:
		_add_solid_box(holder, offset, Vector3(0.42, 0.48, 0.42), _mat_wood_warm)

	# Tableware dressing (ceramic plates + warm brass candle centerpiece so tables never feel empty!)
	_add_visual_cyl(holder, Vector3(0.0, 0.92, 0.0), 0.055, 0.065, 0.16, _mat_brass)
	_add_visual_cyl(holder, Vector3(0.0, 1.03, 0.0), 0.03, 0.03, 0.07, _mat_bulb_glow)
	for p_off in [Vector3(0.40, 0.855, 0.0), Vector3(-0.40, 0.855, 0.0), Vector3(0.0, 0.855, 0.40), Vector3(0.0, 0.855, -0.40)]:
		_add_visual_cyl(holder, p_off, 0.14, 0.11, 0.025, _mat_ceramic)


func _build_outdoor_trash_alley() -> void:
	# Outdoor Trash Alley Tutorial Area outside the West Wall (X: -22.5..-16.0, Z: -9.5..+4.5)
	var alley := Node3D.new()
	alley.name = "Outdoor_TrashAlley"
	add_child(alley)

	var mat_asphalt := _make_mat(Color(0.16, 0.14, 0.12), 0.92, 0.0, false)
	var mat_dumpster := _make_mat(Color(0.24, 0.28, 0.18), 0.68, 0.35, true)
	var mat_trash_bag := _make_mat(Color(0.10, 0.09, 0.08), 0.55, 0.05, true)
	var mat_cardboard := _make_mat(Color(0.58, 0.42, 0.22), 0.88, 0.0, true)

	# Alley ground slab extending outside West Wall + Night City Street beyond the alley!
	_add_solid_box(alley, Vector3(-19.4, -0.15, -2.5), Vector3(6.8, 0.30, 14.4), mat_asphalt)
	# Sidewalk curb & wide Night Street along X: -29.5 .. -22.5 (open to starry sky, cars drive past!)
	var mat_road := _make_mat(Color(0.09, 0.09, 0.11), 0.90, 0.0, false)
	var mat_stripe := _make_mat(Color(0.88, 0.68, 0.22), 0.70, 0.0, false)
	_add_visual_box(alley, Vector3(-26.2, -0.22, -2.5), Vector3(7.4, 0.20, 46.0), mat_road)
	_add_solid_box(alley, Vector3(-22.55, 0.04, -2.5), Vector3(0.45, 0.14, 14.4), _mat_ceramic) # Sidewalk curb
	for sz in range(-20, 20, 4):
		_add_visual_box(alley, Vector3(-26.2, -0.11, float(sz)), Vector3(0.22, 0.02, 2.0), mat_stripe)

	# Low iron railing on West edge of alley (lets mouse see the night street & passing cars without falling out!)
	_add_solid_box(alley, Vector3(-22.65, 0.32, -2.5), Vector3(0.16, 0.64, 14.4), _mat_cast_iron)
	# Invisible high boundary above railing so mouse cannot jump onto the road
	var rail_block := CSGBox3D.new()
	rail_block.position = Vector3(-22.65, 1.8, -2.5)
	rail_block.size = Vector3(0.2, 3.0, 14.4)
	rail_block.use_collision = true
	rail_block.visible = false
	alley.add_child(rail_block)

	# North & South alley brick/wood walls framing the alley opening toward the street
	_add_solid_box(alley, Vector3(-19.4, 1.8, -9.65), Vector3(6.8, 3.6, 0.28), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(alley, Vector3(-19.4, 1.8, 4.65), Vector3(6.8, 3.6, 0.28), _mat_wood_dark, Vector3.ZERO, true)

	# Giant Alley Dumpster (North-East of alley)
	_add_solid_box(alley, Vector3(-17.8, 0.72, -6.2), Vector3(1.8, 1.44, 2.6), mat_dumpster, Vector3.ZERO, true)
	_add_solid_box(alley, Vector3(-17.8, 1.48, -6.2), Vector3(1.9, 0.12, 2.7), _mat_cast_iron, Vector3(0, 0, -5))
	_add_hide_zone(alley, Vector3(-19.2, 0.14, -6.2), "Khe cạnh Thùng Rác Lớn")

	# Trash bags & stacked cardboard boxes in the alley
	_add_solid_cyl(alley, Vector3(-17.4, 0.34, -3.9), 0.42, 0.68, mat_trash_bag)
	_add_solid_cyl(alley, Vector3(-18.2, 0.28, -3.4), 0.34, 0.56, mat_trash_bag)
	_add_solid_box(alley, Vector3(-17.5, 0.32, 1.6), Vector3(0.95, 0.64, 0.95), mat_cardboard)
	_add_solid_box(alley, Vector3(-17.5, 0.86, 1.8), Vector3(0.68, 0.44, 0.68), mat_cardboard, Vector3(0, 14, 0))
	_add_solid_box(alley, Vector3(-21.2, 0.38, 1.2), Vector3(1.1, 0.76, 1.4), _mat_wood_warm)

	# Warm alley streetlamp mounted above the Alley Mouse Hole guiding the mouse inside!
	_add_visual_box(alley, Vector3(-16.45, 3.10, -1.5), Vector3(0.55, 0.08, 0.08), _mat_cast_iron)
	_add_visual_cyl(alley, Vector3(-16.70, 2.98, -1.5), 0.08, 0.26, 0.18, _mat_brass)
	_add_visual_cyl(alley, Vector3(-16.70, 2.88, -1.5), 0.06, 0.06, 0.10, _mat_bulb_glow)

	var alley_spot := SpotLight3D.new()
	alley_spot.position = Vector3(-16.70, 2.84, -1.5)
	alley_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	alley_spot.light_color = Color(1.0, 0.78, 0.32)
	alley_spot.light_energy = 3.4
	alley_spot.spot_range = 9.5
	alley_spot.spot_angle = 68.0
	alley.add_child(alley_spot)

	# Soft golden beacon right at the Mouse Hole entrance so player immediately knows where to go!
	var hole_glow := OmniLight3D.new()
	hole_glow.position = Vector3(-16.35, 0.32, -1.5)
	hole_glow.light_color = Color(1.0, 0.80, 0.32)
	hole_glow.light_energy = 0.85
	hole_glow.omni_range = 2.4
	alley.add_child(hole_glow)


func _build_lighting_and_beams() -> void:
	var root := Node3D.new()
	root.name = "RestaurantLightingAndBeams"
	add_child(root)

	# Overhead dark oak ceiling rafters spanning the entire restaurant
	for bz in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		_add_visual_box(root, Vector3(0.0, 3.88, bz), Vector3(31.8, 0.22, 0.26), _mat_wood_dark)

	# Warm vintage amber pendant SpotLights creating dramatic dark-wood pools of light
	var lamps := [
		{ "pos": Vector3(8.4, 2.75, 0.5),   "energy": 3.0, "range": 7.5 }, # Kitchen Prep Island
		{ "pos": Vector3(6.8, 2.75, -5.5),  "energy": 2.4, "range": 6.5 }, # Kitchen Stove/Sink
		{ "pos": Vector3(9.5, 2.85, -9.5),  "energy": 2.0, "range": 7.0 }, # Storage
		{ "pos": Vector3(13.8, 2.75, 7.3),  "energy": 2.2, "range": 5.5 }, # Mng Office
		{ "pos": Vector3(7.4, 2.85, 7.2),   "energy": 1.6, "range": 5.5 }, # Restrooms
		{ "pos": Vector3(12.8, 2.85, 11.0), "energy": 1.9, "range": 5.5 }, # Employee Break
		{ "pos": Vector3(-9.0, 2.85, 6.6),  "energy": 2.8, "range": 8.5 }, # U-Bar
		{ "pos": Vector3(-1.0, 2.85, 8.0),  "energy": 2.2, "range": 7.5 }, # Central Fountain
		{ "pos": Vector3(-6.5, 2.85, -1.5), "energy": 2.2, "range": 7.5 }, # Foyer
		{ "pos": Vector3(-8.5, 2.85, -8.0), "energy": 2.4, "range": 8.5 }, # Dining North Patio
	]
	for i in lamps.size():
		var spec: Dictionary = lamps[i]
		var p: Vector3 = spec["pos"]
		var h := Node3D.new()
		h.name = "Pendant_%d" % i
		h.position = p
		root.add_child(h)

		var cord_len := maxf(4.0 - p.y, 0.4)
		_add_visual_cyl(h, Vector3(0.0, cord_len * 0.5, 0.0), 0.015, 0.015, cord_len, _mat_cast_iron)
		_add_visual_cyl(h, Vector3(0.0, 0.04, 0.0), 0.08, 0.30, 0.20, _mat_brass)
		_add_visual_cyl(h, Vector3(0.0, -0.05, 0.0), 0.06, 0.06, 0.10, _mat_bulb_glow)

		var spot := SpotLight3D.new()
		spot.position = Vector3(0.0, -0.08, 0.0)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		spot.light_color = Color(1.0, 0.72, 0.22)
		spot.light_energy = float(spec["energy"])
		spot.spot_range = float(spec["range"])
		spot.spot_angle = 58.0
		spot.spot_attenuation = 1.35
		h.add_child(spot)
