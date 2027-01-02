@tool
extends Node3D
class_name RestaurantMapBuilder
## Clean 32m x 25m Fast-Food Restaurant Map + Outdoor Trash Alley Tutorial (vintage amber-wood + black ink outlines):
## - N-OUT: OUTDOOR TRASH ALLEY (X: -10.5..+16.2, Z: -17.0..-12.65) entering via North Loose Vent at X = -2.0
## - NE: STORAGE (X: +2..+16, Z: -12.5..-6.5) with Pantry Racks, Crates & Power Breaker
## - E:  FAST-FOOD KITCHEN (X: +2..+16, Z: -6.5..+3.5) with Burger Grill, Fryers, Prep Island, Fridge
## - S-HALL: SERVICE CORRIDOR (X: +2..+16, Z: +3.5..+6.0) connecting Dining, Kitchen, Restrooms & Office
## - SE-W: RESTROOMS (X: +2.0..+8.5, Z: +6.0..+12.5) — 2 clean stalls ONLY (sink + toilet, zero tables!)
## - SE-E: MNG OFFICE & BREAK ROOM (X: +8.5..+16.0, Z: +6.0..+12.5) — Manager L-Desk, Lockers, Coffee Counter
## - W:  ORDER COUNTER, DRINK ISLAND & FAST-FOOD DINING HALL (X: -16..+2, Z: -12.5..+12.5)

const DOOR_SCENE := preload("res://scenes/props/RoomDoor.tscn")
const HIDE_SCENE := preload("res://scenes/props/HideZone.tscn")

@export var rebuild_in_editor: bool = false:
	set(v):
		rebuild_in_editor = false
		if is_node_ready():
			_rebuild_restaurant()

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
var _mat_carpet_red: StandardMaterial3D
var _mat_storage_wall: StandardMaterial3D
var _mat_storage_floor: StandardMaterial3D
var _mat_storage_shelf: StandardMaterial3D
var _mat_bulb_cool: StandardMaterial3D
var _mat_alley_brick: StandardMaterial3D
var _mat_outline: ShaderMaterial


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
	_build_restrooms_and_office()
	_build_fastfood_dining_and_counter()
	_build_outdoor_trash_alley()
	_build_lighting_and_beams()


func _init_materials() -> void:
	var outline_shader := load("res://shaders/ink_outline.gdshader") as Shader
	if outline_shader:
		_mat_outline = ShaderMaterial.new()
		_mat_outline.shader = outline_shader
		_mat_outline.set_shader_parameter("outline_color", Color(0.06, 0.04, 0.03, 1.0))
		_mat_outline.set_shader_parameter("outline_width", 0.015)

	_mat_wall_cream = _make_tex_mat("res://assets/textures/wall_cream_vintage.png", Color(0.96, 0.90, 0.78), 0.80, 0.0, 0.42, true)
	_mat_wood_dark = _make_tex_mat("res://assets/textures/wood_plank_amber.png", Color(0.42, 0.30, 0.20), 0.78, 0.0, 0.65, true)
	_mat_wood_warm = _make_tex_mat("res://assets/textures/wood_plank_amber.png", Color(0.84, 0.72, 0.58), 0.66, 0.0, 0.65, true)
	_mat_wood_honey = _make_tex_mat("res://assets/textures/wood_plank_amber.png", Color(1.0, 0.92, 0.80), 0.58, 0.0, 0.65, true)
	_mat_floor_tile_a = _make_tex_mat("res://assets/textures/dining_parquet_warm.png", Color(0.95, 0.88, 0.78), 0.55, 0.0, 0.45, false)
	_mat_floor_tile_b = _make_mat(Color(0.30, 0.19, 0.08), 0.54, 0.0, false)
	_mat_floor_foyer = _make_tex_mat("res://assets/textures/dining_parquet_warm.png", Color(0.84, 0.76, 0.66), 0.58, 0.0, 0.48, false)
	_mat_floor_kitchen = _make_tex_mat("res://assets/textures/kitchen_checker_warm.png", Color(0.96, 0.92, 0.86), 0.50, 0.0, 0.48, false)
	_mat_brass = _make_mat(Color(0.90, 0.65, 0.20), 0.26, 0.85)
	_mat_copper = _make_mat(Color(0.82, 0.44, 0.18), 0.28, 0.82)
	_mat_cast_iron = _make_mat(Color(0.12, 0.08, 0.05), 0.72, 0.45)
	_mat_ceramic = _make_mat(Color(0.84, 0.72, 0.46), 0.30, 0.0)
	_mat_blade = _make_mat(Color(0.78, 0.70, 0.54), 0.20, 0.88)
	_mat_carpet_red = _make_mat(Color(0.46, 0.14, 0.09), 0.88, 0.0, false)

	_mat_water = _make_mat(Color(0.42, 0.34, 0.18, 0.78), 0.10, 0.22, false)
	_mat_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_glass_amber = _make_mat(Color(0.85, 0.58, 0.18, 0.72), 0.15, 0.10, false)
	_mat_glass_amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_bulb_glow = _make_mat(Color(1.0, 0.86, 0.45), 0.2, 0.0, false)
	_mat_bulb_glow.emission_enabled = true
	_mat_bulb_glow.emission = Color(1.0, 0.78, 0.30)
	_mat_bulb_glow.emission_energy_multiplier = 3.0

	_mat_flame_glow = _make_mat(Color(1.0, 0.55, 0.12), 0.3, 0.0, false)
	_mat_flame_glow.emission_enabled = true
	_mat_flame_glow.emission = Color(1.0, 0.48, 0.08)
	_mat_flame_glow.emission_energy_multiplier = 2.6

	# Zone 2: Cool Industrial White-Grey materials for Storage & Janitor Closet
	_mat_storage_wall = _make_tex_mat("res://assets/textures/storage_plaster_grey.png", Color(0.95, 0.96, 0.98), 0.82, 0.0, 0.50, true)
	_mat_storage_floor = _make_tex_mat("res://assets/textures/storage_concrete_grey.png", Color(0.92, 0.94, 0.96), 0.68, 0.0, 0.55, false)
	_mat_storage_shelf = _make_mat(Color(0.64, 0.67, 0.72), 0.55, 0.25)
	_mat_bulb_cool = _make_mat(Color(0.90, 0.95, 1.0), 0.2, 0.0, false)
	_mat_bulb_cool.emission_enabled = true
	_mat_bulb_cool.emission = Color(0.84, 0.92, 1.0)
	_mat_bulb_cool.emission_energy_multiplier = 2.6

	# Zone 1: Noir Charcoal exterior cladding for North Alley
	_mat_alley_brick = _make_tex_mat("res://assets/textures/alley_brick_noir.png", Color(0.92, 0.93, 0.96), 0.88, 0.0, 0.52, true)


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as Texture2D
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _make_tex_mat(res_path: String, col: Color, rough: float, metal: float, triplanar_scale: float = 0.5, with_outline: bool = true) -> StandardMaterial3D:
	var m := _make_mat(col, rough, metal, with_outline)
	var tex := _load_texture_safe(res_path)
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _make_mat(col: Color, rough: float, metal: float, with_outline: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if with_outline and _mat_outline != null:
		m.next_pass = _mat_outline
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if maxf(sz.x, maxf(sz.y, sz.z)) <= 2.2:
		mi.visibility_range_end = 18.0
	parent.add_child(mi)
	return mi


func _add_visual_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if maxf(h, maxf(r_top, r_bot) * 2.0) <= 2.2:
		mi.visibility_range_end = 18.0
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


func _spawn_kaykit_model(parent: Node3D, gltf_name: String, pos: Vector3, rot_y_deg: float = 0.0, scale_val: float = 0.85, add_collision: bool = true) -> void:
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
	# Only tag pure non-collision decorative props so Low Graphics NEVER hides parkour crates/boxes!
	if not add_collision:
		_tag_optional_detail_meshes(inst)
	if add_collision:
		var local_aabb := _compute_local_mesh_aabb(inst, Transform3D.IDENTITY)
		if local_aabb.size.x > 0.02 and local_aabb.size.y > 0.02 and local_aabb.size.z > 0.02:
			if gltf_name == "crate.gltf":
				_build_hollow_crate_collider(inst, local_aabb)
			else:
				var sb := StaticBody3D.new()
				sb.name = "ModelCollider"
				sb.collision_layer = 1
				sb.collision_mask = 0
				var col := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = local_aabb.size
				col.shape = box
				col.position = local_aabb.get_center()
				sb.add_child(col)
				inst.add_child(sb)
	parent.add_child(inst)


func _tag_optional_detail_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		node.add_to_group("optional_detail_mesh")
	for child in node.get_children():
		_tag_optional_detail_meshes(child)


func _build_hollow_crate_collider(inst: Node3D, local_aabb: AABB) -> void:
	# 5-sided hollow open-top collider matching KayKit crate.gltf (Bottom + 4 thin side walls, NO top lid!)
	var sb := StaticBody3D.new()
	sb.name = "HollowCrateCollider"
	sb.collision_layer = 1
	sb.collision_mask = 0
	var sz := local_aabb.size
	var ctr := local_aabb.get_center()
	var min_p := local_aabb.position
	var wall_t := clampf(minf(sz.x, sz.z) * 0.12, 0.04, 0.14)
	var floor_t := clampf(sz.y * 0.14, 0.04, 0.14)
	var specs := [
		# Bottom slab
		{ "pos": Vector3(ctr.x, min_p.y + floor_t * 0.5, ctr.z), "size": Vector3(sz.x, floor_t, sz.z) },
		# North wall (-Z)
		{ "pos": Vector3(ctr.x, ctr.y, min_p.z + wall_t * 0.5), "size": Vector3(sz.x, sz.y, wall_t) },
		# South wall (+Z)
		{ "pos": Vector3(ctr.x, ctr.y, min_p.z + sz.z - wall_t * 0.5), "size": Vector3(sz.x, sz.y, wall_t) },
		# West wall (-X)
		{ "pos": Vector3(min_p.x + wall_t * 0.5, ctr.y, ctr.z), "size": Vector3(wall_t, sz.y, sz.z) },
		# East wall (+X)
		{ "pos": Vector3(min_p.x + sz.x - wall_t * 0.5, ctr.y, ctr.z), "size": Vector3(wall_t, sz.y, sz.z) },
	]
	for sp in specs:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = sp["size"] as Vector3
		col.shape = box
		col.position = sp["pos"] as Vector3
		sb.add_child(col)
	inst.add_child(sb)


func _compute_local_mesh_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	var result := AABB()
	var has_aabb := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var mesh_aabb := xform * mi.mesh.get_aabb()
			result = mesh_aabb
			has_aabb = true
	for c in node.get_children():
		var child_xform := xform
		if c is Node3D:
			child_xform = xform * (c as Node3D).transform
		var child_aabb := _compute_local_mesh_aabb(c, child_xform)
		if child_aabb.size != Vector3.ZERO:
			if has_aabb:
				result = result.merge(child_aabb)
			else:
				result = child_aabb
				has_aabb = true
	return result if has_aabb else AABB()


func _apply_ink_outline_recursive(node: Node) -> void:
	if node is MeshInstance3D and _mat_outline != null:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var smat := mi.get_active_material(s)
				if smat != null:
					var dup := smat.duplicate()
					dup.next_pass = _mat_outline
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
	# Lintel strictly above RoomDoor frame height (y: 3.20 .. 4.00) so door jambs never clip walls
	var lintel_h := maxf(height - 3.20, 0.4)
	if is_x_axis:
		_add_solid_box(parent, Vector3(gap_center, height - lintel_h * 0.5, fixed_coord), Vector3(gap_width, lintel_h, 0.3), mat, Vector3.ZERO, true)
	else:
		_add_solid_box(parent, Vector3(fixed_coord, height - lintel_h * 0.5, gap_center), Vector3(0.3, lintel_h, gap_width), mat, Vector3.ZERO, true)


func _build_floors_and_outer_shell() -> void:
	var root := Node3D.new()
	root.name = "OuterShellAndFloors"
	add_child(root)

	# Unified solid floor slab (32.6m x 25.6m)
	_add_solid_box(root, Vector3(0.0, -0.15, 0.0), Vector3(32.6, 0.30, 25.6), _mat_floor_tile_a)

	# Zone floor inlays (3 distinct zone palettes: Storage/Janitor = Cool White-Grey, Kitchen/Dining = Warm Amber)
	_add_visual_box(root, Vector3(9.0, 0.005, -9.5), Vector3(13.8, 0.01, 5.8), _mat_storage_floor)    # Storage (Trắng Xám)
	_add_visual_box(root, Vector3(-1.4, 0.005, -11.0), Vector3(6.6, 0.01, 2.8), _mat_storage_floor)   # Janitor Closet (Trắng Xám)
	_add_visual_box(root, Vector3(9.0, 0.005, -1.5), Vector3(13.8, 0.01, 9.8), _mat_floor_kitchen)    # Fast-Food Kitchen (Ấm cúng)
	_add_visual_box(root, Vector3(9.0, 0.005, 4.75), Vector3(13.8, 0.01, 2.4), _mat_floor_foyer)      # Service Hallway
	_add_visual_box(root, Vector3(5.25, 0.005, 9.25), Vector3(6.3, 0.01, 6.2), _mat_storage_floor)    # Restrooms
	_add_visual_box(root, Vector3(12.25, 0.005, 9.25), Vector3(7.3, 0.01, 6.2), _mat_floor_foyer)     # Mng Office & Break

	# Framed "LE FROMAGE ROYAL" Vintage Chalkboard Menu above the Order Window facing Dining Hall!
	var order_menu_tex := _load_texture_safe("res://assets/decals/chalkboard_alley_menu.png")
	if order_menu_tex != null:
		var om_mi := MeshInstance3D.new()
		var om_q := QuadMesh.new()
		om_q.size = Vector2(1.45, 1.12)
		om_mi.mesh = om_q
		om_mi.position = Vector3(1.83, 2.75, 0.5)
		om_mi.rotation_degrees = Vector3(0.0, -90.0, 0.0)
		var om_mat := StandardMaterial3D.new()
		om_mat.albedo_texture = order_menu_tex
		om_mat.roughness = 0.78
		om_mi.material_override = om_mat
		root.add_child(om_mi)

	# Outer Perimeter Walls (X: -16..+16, Z: -12.5..+12.5, H: 4.0m)
	# North Outer Wall split cleanly around BOTH:
	#   1) Real Back Kitchen Doorway at X = -9.2 (width 1.18m, Y = 1.10..3.22)
	#   2) Alley Vent Hole at X = -2.0 (width 0.72m, Y = 0.0..0.50)
	_add_solid_box(root, Vector3(-13.05, 2.0, -12.65), Vector3(6.52, 4.0, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-9.20, 0.55, -12.65), Vector3(1.18, 1.10, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-9.20, 3.61, -12.65), Vector3(1.18, 0.78, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-5.48, 2.0, -12.65), Vector3(6.26, 4.0, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(7.33, 2.0, -12.65), Vector3(17.94, 4.0, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-2.0, 2.25, -12.65), Vector3(0.72, 3.50, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_visual_box(root, Vector3(-2.0, 0.52, -12.65), Vector3(0.82, 0.06, 0.36), _mat_brass)
	_add_solid_box(root, Vector3(0.0, 2.0, 12.65), Vector3(32.6, 4.0, 0.3), _mat_wall_cream, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-16.15, 2.0, 0.0), Vector3(0.3, 4.0, 25.6), _mat_wood_dark, Vector3.ZERO, true)
	# East Outer Wall split cleanly around the physical Back Door at Z = 4.75 (Z: +4.00..+5.50) leading onto the East Sidewalk!
	_add_solid_box(root, Vector3(16.15, 2.0, -4.40), Vector3(0.3, 4.0, 16.80), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(16.15, 2.0, 9.15), Vector3(0.3, 4.0, 7.30), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(16.15, 3.25, 4.75), Vector3(0.3, 1.50, 1.50), _mat_wood_dark, Vector3.ZERO, true)
	var back_door_blocker := _add_solid_box(root, Vector3(16.15, 1.25, 4.75), Vector3(0.24, 2.50, 1.48), _mat_cast_iron, Vector3.ZERO, true)
	back_door_blocker.name = "BackDoorPhysicalBlocker"
	back_door_blocker.add_to_group("back_door_blockers")

	# Natural architectural wall details: wooden wainscoting baseboards (split around North Vent at X = -2.0) + vertical timber pillars every 4m!
	_add_visual_box(root, Vector3(-9.2, 0.52, -12.46), Vector3(13.6, 1.04, 0.07), _mat_wood_dark)
	_add_visual_box(root, Vector3(7.2, 0.52, -12.46), Vector3(17.6, 1.04, 0.07), _mat_wood_dark)
	_add_visual_box(root, Vector3(0.0, 0.52, 12.46), Vector3(32.0, 1.04, 0.07), _mat_wood_dark)
	_add_visual_box(root, Vector3(15.96, 0.52, -4.25), Vector3(0.07, 1.04, 16.5), _mat_wood_dark)
	_add_visual_box(root, Vector3(15.96, 0.52, 9.0), Vector3(0.07, 1.04, 7.0), _mat_wood_dark)
	for px in range(-14, 16, 4):
		if px == -2:
			continue
		_add_visual_box(root, Vector3(float(px), 2.0, -12.44), Vector3(0.24, 4.0, 0.14), _mat_wood_warm)
		_add_visual_box(root, Vector3(float(px), 2.0, 12.44), Vector3(0.24, 4.0, 0.14), _mat_wood_warm)
	for pz in range(-10, 12, 4):
		_add_visual_box(root, Vector3(15.94, 2.0, float(pz)), Vector3(0.14, 4.0, 0.24), _mat_wood_warm)
		_add_visual_box(root, Vector3(-15.94, 2.0, float(pz)), Vector3(0.14, 4.0, 0.24), _mat_wood_warm)

	# Subtle brass crown molding along outer walls + Interior Restaurant Roof (leaves Outdoor Alley OPEN to the starry night sky!)
	_add_visual_box(root, Vector3(0.0, 3.85, -12.46), Vector3(32.0, 0.14, 0.08), _mat_brass)
	_add_visual_box(root, Vector3(0.0, 3.85, 12.46), Vector3(32.0, 0.14, 0.08), _mat_brass)
	_add_solid_box(root, Vector3(0.0, 4.10, 0.0), Vector3(32.6, 0.22, 25.6), _mat_wood_dark)


func _build_interior_walls_and_doors() -> void:
	var walls := Node3D.new()
	walls.name = "InteriorWalls"
	add_child(walls)

	# 1. Spine Wall (X = +2.0) separating West Dining/Janitor from East Storage/Kitchen/Service
	#    - Janitor Closet <-> Storage section (Z: -12.5 .. -9.5):
	#      * Door_Janitor_Storage at Z = -11.0 (gap 1.48m: Z -11.74 .. -10.26)
	#      * High Parkour Vent Opening at Z = -9.88 (Z: -10.26 .. -9.50, Y: 2.25 .. 2.75)
	_add_solid_box(walls, Vector3(2.0, 2.0, -12.12), Vector3(0.3, 4.0, 0.76), _mat_storage_wall, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(2.0, 3.60, -11.0), Vector3(0.3, 0.80, 1.48), _mat_storage_wall, Vector3.ZERO, true)
	_add_door(walls, Vector3(2.0, 0.0, -11.0), 90.0, "Door_Janitor_Storage")
	_add_solid_box(walls, Vector3(2.0, 1.125, -9.88), Vector3(0.3, 2.25, 0.76), _mat_storage_wall, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(2.0, 3.375, -9.88), Vector3(0.3, 1.25, 0.76), _mat_storage_wall, Vector3.ZERO, true)
	_add_visual_box(walls, Vector3(2.0, 2.26, -9.88), Vector3(0.38, 0.05, 0.78), _mat_cast_iron)
	_add_visual_box(walls, Vector3(2.0, 2.76, -9.88), Vector3(0.38, 0.05, 0.78), _mat_cast_iron)
	#    - Janitor Closet West Wall (X = -4.8, Z: -12.5..-9.5) & South Wall (Z = -9.5, X: -4.8..+2.0)
	_add_solid_box(walls, Vector3(-4.8, 2.0, -11.0), Vector3(0.28, 4.0, 3.0), _mat_storage_wall, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(-1.4, 2.0, -9.5), Vector3(6.8, 4.0, 0.28), _mat_storage_wall, Vector3.ZERO, true)
	#    - Dining <-> Kitchen section (Z: -9.5 .. -1.5) with Door_Kitchen_Dining at Z = -4.2
	_add_wall_with_door_gap(walls, false, 2.0, -9.5, -1.5, -4.2, 1.48, _mat_wood_warm)
	_add_door(walls, Vector3(2.0, 0.0, -4.2), 90.0, "Door_Kitchen_Dining")
	#    - Pass-through Order Window above Order Counter (X = 2.0, Z: -1.5 .. +2.5):
	#      Lower wall split around Tunnel_Foyer_Kitchen mouse hole at Z = 0.5 (width 0.44m, height 0.34m) + upper header
	_add_solid_box(walls, Vector3(2.0, 0.52, -0.61), Vector3(0.3, 1.04, 1.78), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(2.0, 0.52, 1.61), Vector3(0.3, 1.04, 1.78), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(2.0, 0.69, 0.5), Vector3(0.3, 0.70, 0.44), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(2.0, 3.12, 0.5), Vector3(0.3, 1.76, 4.0), _mat_wood_warm, Vector3.ZERO, true)
	#    - Pillar between Order Window and Dining->Hallway Arch (X = 2.0, Z: +2.5 .. +3.5)
	_add_solid_box(walls, Vector3(2.0, 2.0, 3.0), Vector3(0.3, 4.0, 1.0), _mat_wood_warm, Vector3.ZERO, true)
	#    - Wide 2.5m open arch from Dining Hall into Service Hallway (X = 2.0, Z: +3.5 .. +6.0)
	_add_solid_box(walls, Vector3(2.0, 3.60, 4.75), Vector3(0.3, 0.80, 2.5), _mat_wood_warm, Vector3.ZERO, true)

	# 2. Storage <-> Kitchen Wall at Z = -6.5 (X: +2.0..+16.0)
	#    - REAL RoomDoor at X = 12.0 (width 1.48m: X=11.26..12.74)
	#    - NEW HIGH CEILING VENT above enlarged Kitchen Fridge at X = 14.85 (width 0.80m: X=14.45..15.25, Y=3.05..3.70)!
	_add_solid_box(walls, Vector3(6.63, 2.0, -6.5), Vector3(9.26, 4.0, 0.30), _mat_storage_wall, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(12.0, 3.60, -6.5), Vector3(1.48, 0.80, 0.30), _mat_storage_wall, Vector3.ZERO, true)
	_add_door(walls, Vector3(12.0, 0.0, -6.5), 0.0, "Door_Storage_Kitchen")
	_add_solid_box(walls, Vector3(13.595, 2.0, -6.5), Vector3(1.71, 4.0, 0.30), _mat_storage_wall, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(14.85, 1.525, -6.5), Vector3(0.80, 3.05, 0.30), _mat_storage_wall, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(14.85, 3.85, -6.5), Vector3(0.80, 0.30, 0.30), _mat_storage_wall, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(15.625, 2.0, -6.5), Vector3(0.75, 4.0, 0.30), _mat_storage_wall, Vector3.ZERO, true)
	# Brass frame & walkable sill for NEW High Ceiling Vent (Kitchen <-> Storage, unlocked via Screwdriver!)
	_add_parkour_platform(walls, Vector3(14.85, 3.01, -6.50), Vector3(0.84, 0.10, 0.44), _mat_brass)
	_add_visual_box(walls, Vector3(14.85, 3.71, -6.50), Vector3(0.86, 0.05, 0.36), _mat_brass)
	_add_visual_box(walls, Vector3(14.44, 3.38, -6.50), Vector3(0.05, 0.68, 0.36), _mat_brass)
	_add_visual_box(walls, Vector3(15.26, 3.38, -6.50), Vector3(0.05, 0.68, 0.36), _mat_brass)
	var parkour_vent_glow := OmniLight3D.new()
	parkour_vent_glow.name = "FridgeParkourVentGlow"
	parkour_vent_glow.position = Vector3(14.85, 3.38, -6.50)
	parkour_vent_glow.light_color = Color(1.0, 0.88, 0.68)
	parkour_vent_glow.light_energy = 0.45
	parkour_vent_glow.omni_range = 2.6
	walls.add_child(parkour_vent_glow)

	# 3. Kitchen <-> Service Hallway Wall at Z = +3.5 (X: +2.0..+16.0)
	_add_solid_box(walls, Vector3(3.13, 2.0, 3.5), Vector3(2.26, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(5.0, 3.60, 3.5), Vector3(1.48, 0.80, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_door(walls, Vector3(5.0, 0.0, 3.5), 0.0, "Door_Kitchen_Hallway")
	_add_solid_box(walls, Vector3(9.27, 2.0, 3.5), Vector3(7.06, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(14.0, 3.60, 3.5), Vector3(2.40, 0.80, 0.3), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(15.6, 2.0, 3.5), Vector3(0.80, 4.0, 0.3), _mat_wood_warm, Vector3.ZERO, true)

	# 4. RESTROOMS Block (X: +2.0..+8.5, Z: +6.0..+12.5) — 2 clean stalls, 1.48m doors clear of all walls!
	_add_solid_box(walls, Vector3(2.0, 2.0, 9.25), Vector3(0.3, 4.0, 6.5), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(5.25, 2.0, 9.25), Vector3(0.26, 4.0, 6.5), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(8.5, 2.0, 6.39), Vector3(0.3, 4.0, 0.78), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(8.5, 2.0, 9.86), Vector3(0.3, 4.0, 5.28), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(8.5, 2.17, 7.0), Vector3(0.3, 3.66, 0.44), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(2.43, 2.0, 6.0), Vector3(0.86, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(3.60, 3.60, 6.0), Vector3(1.48, 0.80, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_door(walls, Vector3(3.60, 0.0, 6.0), 0.0, "Door_Restroom_Left")
	_add_solid_box(walls, Vector3(5.25, 2.0, 6.0), Vector3(1.82, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(walls, Vector3(6.90, 3.60, 6.0), Vector3(1.48, 0.80, 0.3), _mat_wood_dark, Vector3.ZERO, true)
	_add_door(walls, Vector3(6.90, 0.0, 6.0), 0.0, "Door_Restroom_Right")
	_add_solid_box(walls, Vector3(8.07, 2.0, 6.0), Vector3(0.86, 4.0, 0.3), _mat_wood_dark, Vector3.ZERO, true)

	# 5. MNG OFFICE & STAFF BREAK ROOM (X: +8.5..+16.0, Z: +6.0..+12.5)
	_add_wall_with_door_gap(walls, true, 6.0, 8.5, 16.0, 11.5, 1.48, _mat_wood_warm)
	_add_door(walls, Vector3(11.5, 0.0, 6.0), 0.0, "Door_MngOffice")


func _build_storage_room() -> void:
	var root := Node3D.new()
	root.name = "Room_Storage"
	add_child(root)

	# White-Grey industrial interior wall liners on ALL 4 sides of Storage (X: +2..+16, Z: -12.5..-6.5)!
	_add_visual_box(root, Vector3(9.0, 2.0, -12.47), Vector3(13.8, 3.9, 0.05), _mat_storage_wall)
	_add_visual_box(root, Vector3(15.97, 2.0, -9.5), Vector3(0.05, 3.9, 5.9), _mat_storage_wall)
	# South Storage wall liner (Z = -6.68, split around Door_Storage_Kitchen at X = 12.0 AND NEW High Ceiling Vent at X = 14.85, Y = 3.05..3.70!)
	_add_visual_box(root, Vector3(6.65, 2.0, -6.68), Vector3(9.10, 3.9, 0.05), _mat_storage_wall)
	_add_visual_box(root, Vector3(12.0, 3.25, -6.68), Vector3(1.56, 1.40, 0.05), _mat_storage_wall)
	_add_visual_box(root, Vector3(13.615, 2.0, -6.68), Vector3(1.67, 3.9, 0.05), _mat_storage_wall)
	_add_visual_box(root, Vector3(14.85, 1.525, -6.68), Vector3(0.80, 3.05, 0.05), _mat_storage_wall)
	_add_visual_box(root, Vector3(14.85, 3.85, -6.68), Vector3(0.80, 0.30, 0.05), _mat_storage_wall)
	_add_visual_box(root, Vector3(15.60, 2.0, -6.68), Vector3(0.70, 3.9, 0.05), _mat_storage_wall)

	# === NEW STORAGE PARKOUR ROUTE PER SKETCH (Bucket -> Counter + Tools + Screwdriver -> Left Wall Step -> Shelf 2 + 3 Boxes -> Upper Shelf w/ Hole -> High Ceiling Vent!) ===
	# 1) Bucket ("Cái xô") at South-Right corner of East Storage Counter (top Y = 0.56m)
	_build_lowpoly_mop_bucket(root, Vector3(15.45, 0.0, -7.12), 0.56)
	# 2) Decorative supplies on East Storage Counter (Y = 1.10m)
	_build_lowpoly_detergent_bottle(root, Vector3(15.48, 1.10, -8.30), Color(0.76, 0.34, 0.16))
	_build_lowpoly_towel_stack(root, Vector3(15.42, 1.10, -9.20))
	# 3) Left Wall Step ("bậc nhỏ tường trái") bridging Counter (1.10m) -> Shelf 2 (2.00m)
	_add_parkour_platform(root, Vector3(15.45, 1.56, -11.24), Vector3(0.74, 0.08, 0.56), _mat_storage_shelf)
	# 4) 3 Boxes/Crates stacked along Shelf 2 (Y = 2.04m) per sketch!
	_build_lowpoly_cardboard_box(root, Vector3(15.45, 2.25, -9.98), Vector3(0.56, 0.42, 0.54), 5.0)
	_spawn_kaykit_model(root, "crate.gltf", Vector3(15.45, 2.04, -9.15), -4.0, 0.56, true)
	_build_lowpoly_cardboard_box(root, Vector3(15.45, 2.26, -8.32), Vector3(0.54, 0.44, 0.52), -6.0)
	# 5) Upper Ceiling Catwalk Shelf ("Kệ tầng 2 có lỗ") at Y = 2.94m running right to the High Ceiling Vent!
	_add_parkour_platform(root, Vector3(15.45, 2.94, -9.75), Vector3(0.76, 0.08, 1.35), _mat_storage_shelf)
	_add_parkour_platform(root, Vector3(15.20, 2.94, -7.45), Vector3(0.92, 0.08, 1.48), _mat_storage_shelf)
	# 6) Interactive Carryable Screwdriver (placed in bright open space on Right North Storage Table beside detergent!) + 3-Step Screwed High Ceiling Vent!
	var screw_puzzle := ScrewdriverVentPuzzle.new()
	screw_puzzle.screwdriver_pickup_pos = Vector3(11.05, 1.14, -11.78)
	screw_puzzle.vent_center_pos = Vector3(14.85, 3.38, -6.50)
	root.add_child(screw_puzzle)
	# West Storage wall liner (X = +2.18, split around Door_Janitor_Storage at Z = -11.0 & High Vent at Z = -9.88!)
	_add_visual_box(root, Vector3(2.18, 2.0, -7.95), Vector3(0.05, 3.9, 2.55), _mat_storage_wall)
	_add_visual_box(root, Vector3(2.18, 1.10, -9.80), Vector3(0.05, 2.20, 1.15), _mat_storage_wall)
	_add_visual_box(root, Vector3(2.18, 3.35, -10.45), Vector3(0.05, 1.25, 2.40), _mat_storage_wall)

	# Shifted 2 North Storage Racks to the RIGHT so Door_Janitor_Storage (X=2.0, Z=-11.0) is wide open!
	# (Fridge REMOVED from Storage per blueprint!)
	var shelves := [
		{ "pos": Vector3(5.6, 0.72, -11.95), "sz": Vector3(2.8, 0.76, 0.85) },
		{ "pos": Vector3(9.8, 0.72, -11.95), "sz": Vector3(3.4, 0.76, 0.85) },
		{ "pos": Vector3(15.45, 0.72, -9.2), "sz": Vector3(0.9, 0.76, 3.6) },
	]
	for sp in shelves:
		var p: Vector3 = sp["pos"]
		var sz: Vector3 = sp["sz"]
		_add_solid_box(root, p, sz, _mat_storage_shelf, Vector3.ZERO, true)
		_add_hide_zone(root, Vector3(p.x, 0.14, p.z), "Gầm kệ Kho nguyên liệu")
		_add_solid_box(root, Vector3(p.x, 2.0, p.z), Vector3(sz.x, 0.08, sz.z * 0.85), _mat_storage_shelf)
		# Sturdy cast-iron vertical rack posts at all 4 corners (floor Y=0 -> Y=2.12, keeping under-shelf hide zone open!)
		var hx := sz.x * 0.5 - 0.05
		var hz := sz.z * 0.42 - 0.05
		for sx in [-hx, hx]:
			for sz_o in [-hz, hz]:
				_add_visual_box(root, Vector3(p.x + sx, 1.06, p.z + sz_o), Vector3(0.06, 2.12, 0.06), _mat_cast_iron)

	# Stylized low-poly storage cardboard boxes, KayKit crates & barrels in Storage (100% solid collision — clear of Chef A* paths!)
	_build_lowpoly_cardboard_box(root, Vector3(4.9, 1.35, -11.95), Vector3(0.62, 0.50, 0.58), 6.0)
	_build_lowpoly_cardboard_box(root, Vector3(6.1, 1.32, -11.95), Vector3(0.56, 0.44, 0.54), -8.0)
	_build_lowpoly_cardboard_box(root, Vector3(5.3, 2.28, -11.95), Vector3(0.58, 0.48, 0.54), 4.0)
	_spawn_kaykit_model(root, "crate.gltf", Vector3(6.35, 2.04, -11.95), -8.0, 0.55, true)
	_build_lowpoly_cardboard_box(root, Vector3(9.3, 1.38, -11.95), Vector3(0.70, 0.56, 0.58), 4.0)
	_build_lowpoly_cardboard_box(root, Vector3(8.6, 2.30, -11.95), Vector3(0.62, 0.52, 0.54), -5.0)
	_spawn_kaykit_model(root, "crate.gltf", Vector3(10.15, 2.04, -11.95), 10.0, 0.58, true)
	_build_lowpoly_detergent_bottle(root, Vector3(10.55, 1.10, -11.95), Color(0.28, 0.56, 0.78))
	# Small step crate beside Right North Storage Table so Mouse can easily hop up to grab the Screwdriver
	_build_lowpoly_cardboard_box(root, Vector3(11.45, 0.27, -11.15), Vector3(0.58, 0.54, 0.54), 4.0)
	_build_lowpoly_cardboard_box(root, Vector3(4.65, 0.34, -7.25), Vector3(0.72, 0.68, 0.68), 8.0)
	_build_lowpoly_cardboard_box(root, Vector3(5.55, 0.28, -7.25), Vector3(0.62, 0.56, 0.60), -6.0)
	_build_lowpoly_cardboard_box(root, Vector3(4.85, 0.90, -7.25), Vector3(0.52, 0.44, 0.50), -12.0)
	_spawn_kaykit_model(root, "crate.gltf", Vector3(6.45, 0.0, -7.25), 5.0, 0.62, true)
	_build_lowpoly_chemical_drum(root, Vector3(15.25, 0.0, -11.90), 0.34, 0.84)
	_build_lowpoly_chemical_drum(root, Vector3(14.50, 0.0, -11.95), 0.32, 0.76)
	_build_lowpoly_broom(root, Vector3(13.95, 0.0, -12.18), Vector3(6.0, 12.0, -7.0))
	# Landing shelf & industrial grey steel crate on Storage side below High Parkour Vent (X=2.0, Z=-9.88, Y=2.25)
	_add_solid_box(root, Vector3(2.60, 2.08, -9.88), Vector3(0.92, 0.08, 0.72), _mat_storage_shelf)
	_add_solid_box(root, Vector3(2.85, 0.50, -8.70), Vector3(0.76, 1.00, 0.76), _mat_storage_shelf)
	_add_solid_box(root, Vector3(2.85, 1.02, -8.70), Vector3(0.80, 0.06, 0.80), _mat_cast_iron)

	# =========================================================================
	# NEW ROOM: JANITOR CLOSET ("Kho chứa đồ lau nhà", X: -4.8..+2.0, Z: -12.5..-9.5, White-Grey!)
	# =========================================================================
	var janitor := Node3D.new()
	janitor.name = "Room_JanitorCloset"
	add_child(janitor)
	# White-grey North interior liner split around North Vent (X = -2.0, width 0.72m, Y = 0..0.52)
	_add_visual_box(janitor, Vector3(-3.58, 2.0, -12.47), Vector3(2.40, 3.9, 0.05), _mat_storage_wall)
	_add_visual_box(janitor, Vector3(0.18, 2.0, -12.47), Vector3(3.60, 3.9, 0.05), _mat_storage_wall)
	_add_visual_box(janitor, Vector3(-2.0, 2.28, -12.47), Vector3(0.76, 3.44, 0.05), _mat_storage_wall)

	# NW Hide Spot ("Chỗ trốn" — raised Janitor Supply Cabinet at X = -4.05, Z = -11.75)
	_add_solid_box(janitor, Vector3(-4.05, 0.96, -11.75), Vector3(1.12, 1.18, 0.92), _mat_storage_shelf, Vector3.ZERO, true)
	for lx in [-4.52, -3.58]:
		for lz in [-12.14, -11.36]:
			_add_solid_box(janitor, Vector3(lx, 0.18, lz), Vector3(0.10, 0.36, 0.10), _mat_cast_iron)
	_add_hide_zone(janitor, Vector3(-4.05, 0.14, -11.75), "Gầm tủ đồ lau nhà")
	# Stylized Low-Poly Broom & Mop leaning beside the cabinet (100% SOLID COLLISION — ZERO NOCLIP!)
	_build_lowpoly_broom(janitor, Vector3(-3.18, 0.0, -12.22), Vector3(6.0, 0.0, 9.0))
	_build_lowpoly_mop(janitor, Vector3(-2.82, 0.0, -12.22), Vector3(7.0, 15.0, -6.0))
	# SW Taller Cardboard Box ("Cao hơn", top Y = 1.16m — jump here from Chemical Drum, then onto NW Hide Cabinet!)
	_build_lowpoly_cardboard_box(janitor, Vector3(-3.85, 0.58, -10.10), Vector3(0.72, 1.16, 0.72), 6.0)

	# Zig-Zag Ceiling Parkour Route (matching sketch!) -> High Vent Opening at (X=2.0, Z=-9.88, Y=2.25..2.75):
	# 1) Mop Bucket (top Y = 0.42m) -> 2) Chemical Drum (top Y = 0.84m) -> 3) Taller Cardboard Box (top Y = 1.16m)
	# -> 4) Top of NW Hide Cabinet (top Y = 1.55m) -> 5) North Shelf #1 (top Y = 1.70m) -> 6) North Shelf #2 (top Y = 1.92m)
	# -> 7) Existing Hanging Janitor Lamp at (0.45, 2.00, -10.95) -> 8) SE High Shelf (top Y = 2.12m) -> High Vent!
	_build_lowpoly_mop_bucket(janitor, Vector3(-2.40, 0.0, -10.05), 0.42)
	_build_lowpoly_chemical_drum(janitor, Vector3(-1.62, 0.0, -10.00), 0.32, 0.84)
	# 4 North Wall Shelves (clear headroom above Shelf #1 -> Shelf #3 shifted left, Shelf #4 high right!)
	_add_solid_box(janitor, Vector3(-2.15, 1.66, -12.08), Vector3(1.05, 0.08, 0.56), _mat_storage_shelf)
	_build_lowpoly_detergent_bottle(janitor, Vector3(-2.45, 1.70, -12.18), Color(0.24, 0.58, 0.84))
	_add_solid_box(janitor, Vector3(-0.45, 1.88, -12.08), Vector3(1.00, 0.08, 0.56), _mat_storage_shelf)
	_build_lowpoly_towel_stack(janitor, Vector3(-0.68, 1.92, -12.18))
	# Upper North Shelf #3 shifted LEFT so Mouse NEVER bumps head jumping off Shelf #1!
	_add_solid_box(janitor, Vector3(-3.05, 2.38, -12.08), Vector3(1.15, 0.08, 0.56), _mat_storage_shelf)
	# Upper North Shelf #4 on the RIGHT leading straight to the High Ceiling Lamp!
	_add_solid_box(janitor, Vector3(-0.05, 2.66, -12.08), Vector3(1.45, 0.08, 0.56), _mat_storage_shelf)
	# Final SE High Shelf directly feeding the High Vent at Y = 2.25!
	_add_solid_box(janitor, Vector3(1.32, 2.08, -9.92), Vector3(1.06, 0.08, 0.64), _mat_storage_shelf)


func _build_lowpoly_mop_bucket(parent: Node3D, base_pos: Vector3, height: float = 0.42) -> void:
	var root := Node3D.new()
	root.position = base_pos
	parent.add_child(root)
	var mat_bucket := _make_mat(Color(0.32, 0.46, 0.62), 0.42, 0.35, true)
	var mat_rim := _make_mat(Color(0.68, 0.72, 0.76), 0.32, 0.78, true)
	var mat_soap := _make_mat(Color(0.66, 0.84, 0.92, 0.85), 0.15, 0.05, false)
	_add_visual_cyl(root, Vector3(0.0, height * 0.5, 0.0), 0.25, 0.19, height, mat_bucket)
	_add_visual_cyl(root, Vector3(0.0, height - 0.02, 0.0), 0.265, 0.255, 0.045, mat_rim)
	_add_visual_cyl(root, Vector3(0.0, height - 0.045, 0.0), 0.23, 0.23, 0.02, mat_soap)
	# Curved bail handle resting on rim
	var handle := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.23
	tm.outer_radius = 0.255
	tm.rings = 14
	tm.ring_segments = 8
	handle.mesh = tm
	handle.position = Vector3(0.0, height - 0.02, 0.0)
	handle.rotation_degrees = Vector3(28.0, 0.0, 0.0)
	handle.material_override = mat_rim
	root.add_child(handle)
	# Solid cylinder hitbox (ZERO noclip + clean parkour top at base_pos.y + height!)
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.25
	cs.height = height
	col.shape = cs
	col.position = Vector3(0.0, height * 0.5, 0.0)
	sb.add_child(col)
	root.add_child(sb)


func _build_lowpoly_broom(parent: Node3D, base_pos: Vector3, rot_deg: Vector3) -> void:
	var root := Node3D.new()
	root.position = base_pos
	root.rotation_degrees = rot_deg
	parent.add_child(root)
	var mat_straw := _make_mat(Color(0.76, 0.64, 0.36), 0.88, 0.0, true)
	var mat_clamp := _make_mat(Color(0.28, 0.30, 0.34), 0.45, 0.72, true)
	# Flared broom bristle head + metal collar + wooden handle
	_add_visual_box(root, Vector3(0.0, 0.13, 0.0), Vector3(0.30, 0.26, 0.09), mat_straw)
	_add_visual_box(root, Vector3(0.0, 0.28, 0.0), Vector3(0.22, 0.07, 0.08), mat_clamp)
	_add_visual_cyl(root, Vector3(0.0, 0.92, 0.0), 0.022, 0.025, 1.32, _mat_wood_honey)
	# Solid collider so Mouse NEVER clips through the broom!
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col_head := CollisionShape3D.new()
	var bs_h := BoxShape3D.new()
	bs_h.size = Vector3(0.30, 0.32, 0.11)
	col_head.shape = bs_h
	col_head.position = Vector3(0.0, 0.16, 0.0)
	sb.add_child(col_head)
	var col_stick := CollisionShape3D.new()
	var cs_s := CylinderShape3D.new()
	cs_s.radius = 0.035
	cs_s.height = 1.32
	col_stick.shape = cs_s
	col_stick.position = Vector3(0.0, 0.92, 0.0)
	sb.add_child(col_stick)
	root.add_child(sb)


func _build_lowpoly_mop(parent: Node3D, base_pos: Vector3, rot_deg: Vector3) -> void:
	var root := Node3D.new()
	root.position = base_pos
	root.rotation_degrees = rot_deg
	parent.add_child(root)
	var mat_cotton := _make_mat(Color(0.84, 0.85, 0.84), 0.92, 0.0, true)
	var mat_clip := _make_mat(Color(0.24, 0.50, 0.72), 0.45, 0.30, true)
	# Fluffy low-poly cotton mop head + plastic clip + wooden pole
	_add_visual_cyl(root, Vector3(0.0, 0.10, 0.0), 0.08, 0.18, 0.20, mat_cotton)
	_add_visual_cyl(root, Vector3(0.0, 0.23, 0.0), 0.055, 0.065, 0.08, mat_clip)
	_add_visual_cyl(root, Vector3(0.0, 0.88, 0.0), 0.022, 0.024, 1.30, _mat_wood_warm)
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.16
	cs.height = 0.26
	col.shape = cs
	col.position = Vector3(0.0, 0.13, 0.0)
	sb.add_child(col)
	var col_pole := CollisionShape3D.new()
	var cp := CylinderShape3D.new()
	cp.radius = 0.035
	cp.height = 1.28
	col_pole.shape = cp
	col_pole.position = Vector3(0.0, 0.88, 0.0)
	sb.add_child(col_pole)
	root.add_child(sb)


func _build_lowpoly_chemical_drum(parent: Node3D, base_pos: Vector3, radius: float = 0.32, height: float = 0.84) -> void:
	var root := Node3D.new()
	root.position = base_pos
	parent.add_child(root)
	var mat_drum := _make_mat(Color(0.26, 0.36, 0.48), 0.52, 0.35, true)
	var mat_band := _make_mat(Color(0.88, 0.72, 0.18), 0.55, 0.10, true)
	var mat_cap := _make_mat(Color(0.76, 0.22, 0.16), 0.45, 0.15, true)
	_add_visual_cyl(root, Vector3(0.0, height * 0.5, 0.0), radius, radius, height, mat_drum)
	_add_visual_cyl(root, Vector3(0.0, height * 0.5, 0.0), radius + 0.012, radius + 0.012, height * 0.22, mat_band)
	_add_visual_cyl(root, Vector3(0.0, height - 0.02, 0.0), radius + 0.015, radius + 0.015, 0.04, _mat_cast_iron)
	_add_visual_cyl(root, Vector3(radius * 0.45, height + 0.03, 0.0), 0.045, 0.045, 0.06, mat_cap)
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius + 0.01
	cs.height = height
	col.shape = cs
	col.position = Vector3(0.0, height * 0.5, 0.0)
	sb.add_child(col)
	root.add_child(sb)


func _build_lowpoly_detergent_bottle(parent: Node3D, base_pos: Vector3, tint: Color) -> void:
	var root := Node3D.new()
	root.position = base_pos
	parent.add_child(root)
	var mat_jug := _make_mat(tint, 0.42, 0.05, true)
	var mat_cap := _make_mat(Color(0.92, 0.88, 0.78), 0.45, 0.05, true)
	_add_visual_box(root, Vector3(0.0, 0.13, 0.0), Vector3(0.16, 0.26, 0.11), mat_jug)
	_add_visual_cyl(root, Vector3(0.03, 0.28, 0.0), 0.032, 0.038, 0.06, mat_cap)
	_add_visual_box(root, Vector3(-0.085, 0.17, 0.0), Vector3(0.035, 0.12, 0.04), mat_jug) # Jug handle
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.20, 0.30, 0.12)
	col.shape = bs
	col.position = Vector3(0.0, 0.15, 0.0)
	sb.add_child(col)
	root.add_child(sb)


func _build_lowpoly_towel_stack(parent: Node3D, base_pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = base_pos
	parent.add_child(root)
	var cols := [Color(0.84, 0.86, 0.88), Color(0.70, 0.74, 0.78), Color(0.88, 0.88, 0.84)]
	for i in 3:
		var tmat := _make_mat(cols[i], 0.90, 0.0, true)
		_add_visual_box(root, Vector3(0.0, 0.035 + float(i) * 0.068, 0.0), Vector3(0.26, 0.062, 0.20), tmat, Vector3(0.0, float(i - 1) * 5.0, 0.0))
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.27, 0.21, 0.21)
	col.shape = bs
	col.position = Vector3(0.0, 0.105, 0.0)
	sb.add_child(col)
	root.add_child(sb)


func _build_lowpoly_cardboard_box(parent: Node3D, center_pos: Vector3, sz: Vector3, rot_y_deg: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = center_pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(root)
	var mat_card := _make_mat(Color(0.62, 0.50, 0.34), 0.86, 0.0, true)
	var mat_tape := _make_mat(Color(0.78, 0.68, 0.46), 0.60, 0.0, false)
	_add_visual_box(root, Vector3.ZERO, sz, mat_card)
	_add_visual_box(root, Vector3(0.0, sz.y * 0.5 + 0.004, 0.0), Vector3(sz.x * 0.96, 0.008, 0.08), mat_tape)
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	root.add_child(sb)


func _build_kitchen_room() -> void:
	var root := Node3D.new()
	root.name = "Room_Kitchen"
	add_child(root)

	_add_solid_box(root, Vector3(7.0, 0.65, -5.85), Vector3(7.0, 0.70, 1.0), _mat_wood_honey, Vector3.ZERO, true)
	_add_visual_box(root, Vector3(7.0, 0.98, -5.34), Vector3(7.02, 0.07, 0.04), _mat_brass)
	for lx in [3.6, 7.0, 10.4]:
		_add_solid_box(root, Vector3(lx, 0.15, -5.85), Vector3(0.2, 0.3, 1.0), _mat_cast_iron)
	_add_hide_zone(root, Vector3(7.0, 0.14, -5.85), "Gầm bếp Chiên & Nướng")

	_add_solid_box(root, Vector3(5.5, 1.05, -5.85), Vector3(1.6, 0.10, 0.85), _mat_cast_iron)
	for i in 4:
		_add_visual_cyl(root, Vector3(4.95 + float(i) * 0.36, 1.04, -5.41), 0.04, 0.04, 0.05, _mat_brass, Vector3(90, 0, 0))
	# Decorative copper pot replaced by the single functional HotpotProp at (5.15, 1.10, -5.85)!
	_add_visual_cyl(root, Vector3(5.15, 1.11, -5.85), 0.16, 0.16, 0.02, _mat_flame_glow)
	_add_solid_box(root, Vector3(5.85, 1.15, -5.85), Vector3(0.55, 0.12, 0.48), _mat_brass)
	_add_visual_box(root, Vector3(5.5, 2.75, -5.85), Vector3(1.9, 0.35, 0.95), _mat_brass)
	_add_visual_box(root, Vector3(5.5, 3.45, -5.95), Vector3(0.55, 1.1, 0.50), _mat_copper)

	_add_visual_box(root, Vector3(7.0, 2.05, -6.28), Vector3(2.4, 0.08, 0.06), _mat_brass)
	for ux in [6.1, 6.7, 7.3, 7.9]:
		_add_visual_cyl(root, Vector3(ux, 1.90, -6.22), 0.015, 0.015, 0.24, _mat_cast_iron)
		_add_visual_cyl(root, Vector3(ux, 1.70, -6.22), 0.14, 0.14, 0.04, _mat_copper, Vector3(90, 0, 0))

	_add_solid_box(root, Vector3(8.8, 1.03, -5.85), Vector3(1.2, 0.06, 0.78), _mat_brass)
	_add_visual_cyl(root, Vector3(8.8, 1.26, -6.20), 0.038, 0.042, 0.44, _mat_brass)
	_add_visual_box(root, Vector3(8.8, 1.46, -6.06), Vector3(0.05, 0.05, 0.28), _mat_brass)
	for i in 5:
		_add_visual_cyl(root, Vector3(7.85, 1.02 + float(i) * 0.032, -5.82), 0.19, 0.14, 0.026, _mat_ceramic)

	# Enlarged Full-Size Vintage Retro Fridge on Kitchen East Wall (unscaled 2.50m * 1.12 = 2.80m tall right under High Ceiling Vent!)
	_spawn_kaykit_model(root, "fridge_A.gltf", Vector3(14.96, 0.0, -4.15), -90.0, 1.12, true)
	# Eye-level Diegetic "PLAN TODAY" Note pinned cleanly onto the Upper Fridge Door (subtle, non-spoiler!)
	_add_eye_level_note(root, Vector3(13.84, 1.88, -3.92), Vector3(0.0, -90.0, 0.0), "LỊCH CA TỐI:\n1. Kiểm tra Kho\n2. Nếm nồi lẩu\n3. Dọn dẹp sảnh\n4. Báo cáo Sếp")
	# Framed Diffusion Portrait Painting of the Proud Chef on Kitchen West-North Wall!
	_add_framed_decal(root, "res://assets/decals/chef_portrait_frame.jpg", Vector3(2.22, 2.25, -5.2), Vector3(0.0, 90.0, 0.0), Vector2(0.88, 1.15))

	_add_solid_box(root, Vector3(15.35, 0.65, -0.6), Vector3(1.0, 0.70, 4.2), _mat_wood_honey, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(15.35, 0.15, -2.5), Vector3(1.0, 0.30, 0.2), _mat_cast_iron)
	_add_solid_box(root, Vector3(15.35, 0.15, 1.3), Vector3(1.0, 0.30, 0.2), _mat_cast_iron)
	_add_hide_zone(root, Vector3(15.35, 0.14, -0.6), "Gầm quầy chuẩn bị Đông")
	# Widened East Kitchen Spice Shelf (Top Y = 1.78m) + Diegetic Stepping Boxes to Parkour onto Fridge Top (Y = 2.80m) & High Vent!
	var spice_shelf := _add_solid_box(root, Vector3(15.70, 1.75, -0.6), Vector3(0.48, 0.06, 3.0), _mat_wood_warm)
	if spice_shelf:
		spice_shelf.add_to_group("no_occlusion_fade")
	# Place spice jars strictly on the South half (Z: -1.06..+0.62) so they NEVER clip into the North cardboard box (Z: -2.03..-1.53)!
	for j in range(2, 7):
		_add_visual_cyl(root, Vector3(15.84, 1.90, -1.9 + float(j) * 0.42), 0.065, 0.075, 0.22, _mat_glass_amber)
	# Floor -> East Counter stepping crates (Y=0.0 -> 0.38 -> 0.74 -> Counter 1.00)
	var floor_step := _add_solid_box(root, Vector3(14.48, 0.19, 1.32), Vector3(0.56, 0.38, 0.56), _mat_wood_dark, Vector3.ZERO, true)
	if floor_step:
		floor_step.add_to_group("no_occlusion_fade")
	_build_lowpoly_cardboard_box(root, Vector3(14.48, 0.37, 0.72), Vector3(0.58, 0.74, 0.58), 3.0)
	# Counter (Y=1.00) -> Cardboard Supply Box on Counter (Top Y=1.40) -> Spice Shelf (Top Y=1.78)
	_build_lowpoly_cardboard_box(root, Vector3(15.24, 1.20, 0.32), Vector3(0.58, 0.40, 0.60), -4.0)
	# Spice Shelf (Y=1.78) -> Cardboard Box on North End (Top Y=2.14) -> High Wall Shelf beside Fridge (Top Y=2.475, tucked flush to East Wall!) -> Fridge Top (Y=2.80)
	_build_lowpoly_cardboard_box(root, Vector3(15.62, 1.96, -1.78), Vector3(0.48, 0.36, 0.50), 5.0)
	_add_parkour_platform(root, Vector3(15.64, 2.44, -2.42), Vector3(0.56, 0.07, 0.64), _mat_wood_warm)
	for bz in [-2.22, -2.62]:
		_add_visual_box(root, Vector3(15.90, 2.30, bz), Vector3(0.12, 0.22, 0.06), _mat_cast_iron)
	# Fridge Top (Y=2.80, Z=-5.27) -> Vent Bridge Ledge (Top Y=2.86, Z=-5.88) -> High Ceiling Vent Sill (Top Y=3.06, Z=-6.50)
	_add_parkour_platform(root, Vector3(14.85, 2.82, -5.88), Vector3(0.84, 0.08, 0.74), _mat_wood_warm)
	for bx in [14.55, 15.15]:
		_add_visual_box(root, Vector3(bx, 2.68, -6.22), Vector3(0.06, 0.22, 0.14), _mat_cast_iron)

	# Centered Prep Island ("Đảo Bếp" at X = 8.5, Z = -0.8 — wide balanced walkways on all 4 sides!)
	_add_solid_box(root, Vector3(8.5, 0.65, -0.8), Vector3(3.4, 0.70, 1.45), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(7.4, 1.03, -0.8), Vector3(0.90, 0.06, 0.72), _mat_wood_honey)
	_add_solid_box(root, Vector3(7.0, 0.15, -0.8), Vector3(0.2, 0.3, 1.45), _mat_brass)
	_add_solid_box(root, Vector3(10.0, 0.15, -0.8), Vector3(0.2, 0.3, 1.45), _mat_brass)
	_add_hide_zone(root, Vector3(8.5, 0.14, -0.8), "Gầm đảo bếp trung tâm")

	# Giant Cleaver embedded in Cutting Board + KayKit Low-Poly Knife, Cutting Board & Dishrack!
	_add_visual_box(root, Vector3(7.05, 1.19, -0.82), Vector3(0.015, 0.24, 0.36), _mat_blade, Vector3(0, 14, -10))
	_add_visual_cyl(root, Vector3(7.01, 1.30, -0.58), 0.026, 0.026, 0.22, _mat_wood_dark, Vector3(82, 14, 0))
	_spawn_kaykit_model(root, "cuttingboard.gltf", Vector3(7.45, 1.01, -0.85), 15.0, 0.90, false)
	_spawn_kaykit_model(root, "knife.gltf", Vector3(7.55, 1.07, -0.75), -35.0, 0.95, false)
	_spawn_kaykit_model(root, "dishrack_plates.gltf", Vector3(9.65, 1.00, -6.10), 0.0, 0.72, true)
	_spawn_kaykit_model(root, "chair_stool.gltf", Vector3(6.0, 0.0, 0.25), 0.0, 0.80, true)

	# Raised Hanging Pot Rack (+0.37m) so hanging pans never cut across the Chef's face at Kitchen Island!
	_add_visual_box(root, Vector3(8.5, 2.92, -0.8), Vector3(2.5, 0.06, 0.90), _mat_cast_iron)
	for cx in [7.3, 9.7]:
		for cz in [-1.2, -0.4]:
			_add_visual_cyl(root, Vector3(cx, 3.46, cz), 0.015, 0.015, 1.08, _mat_brass)
	for idx in 4:
		var px := 7.6 + float(idx) * 0.60
		var pz := -1.12 if idx % 2 == 0 else -0.48
		_add_visual_cyl(root, Vector3(px, 2.75, pz), 0.014, 0.014, 0.30, _mat_brass)
		_add_visual_cyl(root, Vector3(px, 2.52, pz), 0.18, 0.18, 0.05, _mat_copper if idx % 2 == 0 else _mat_cast_iron, Vector3(90, 0, 0))

	_add_solid_box(root, Vector3(6.2, 0.24, -0.8), Vector3(0.58, 0.48, 0.58), _mat_wood_dark)


func _build_restrooms_and_office() -> void:
	var root := Node3D.new()
	root.name = "Room_StaffAndRestrooms"
	add_child(root)

	var stall_specs := [
		{ "door_x": 3.60, "sink_x": 2.48, "toilet_x": 3.60 },
		{ "door_x": 6.90, "sink_x": 8.02, "toilet_x": 6.90 },
	]
	for st in stall_specs:
		var sx: float = st["sink_x"]
		var tx: float = st["toilet_x"]
		_add_solid_box(root, Vector3(sx, 0.68, 8.4), Vector3(0.58, 0.64, 1.35), _mat_wood_warm)
		_add_solid_cyl(root, Vector3(sx, 1.04, 8.4), 0.20, 0.08, _mat_ceramic)
		_add_hide_zone(root, Vector3(sx, 0.14, 8.4), "Gầm bồn rửa Nhà vệ sinh")
		# Detailed low-poly vintage ceramic toilet with solid collision box
		_add_solid_box(root, Vector3(tx, 0.22, 11.55), Vector3(0.42, 0.44, 0.56), _mat_ceramic)
		_add_visual_cyl(root, Vector3(tx, 0.44, 11.46), 0.22, 0.16, 0.14, _mat_ceramic)
		_add_visual_cyl(root, Vector3(tx, 0.50, 11.46), 0.23, 0.23, 0.03, _mat_wood_warm)
		_add_solid_box(root, Vector3(tx, 0.72, 11.92), Vector3(0.46, 0.54, 0.22), _mat_ceramic)
		_add_visual_box(root, Vector3(tx, 1.00, 11.92), Vector3(0.50, 0.04, 0.25), _mat_ceramic)
		_add_visual_box(root, Vector3(tx + 0.25, 0.86, 11.88), Vector3(0.08, 0.03, 0.03), _mat_brass)

	# Redesigned Manager Office (MNG Office, X: +8.5..+16.0, Z: +6.0..+12.5) — grand 3.2m executive desk + Leather Chair!
	# 1) Enlarged Executive Manager Desk (3.2m x 1.25m) facing North doorway at (11.8, 0.68, 10.6)
	_add_solid_box(root, Vector3(11.8, 0.68, 10.6), Vector3(3.2, 0.68, 1.20), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(11.8, 1.04, 10.6), Vector3(3.3, 0.06, 1.28), _mat_wood_warm)
	_add_hide_zone(root, Vector3(11.8, 0.14, 10.6), "Gầm bàn Giám đốc (MNG Office)")
	_add_visual_cyl(root, Vector3(13.05, 1.22, 10.45), 0.05, 0.12, 0.30, _mat_brass)
	_add_visual_cyl(root, Vector3(13.05, 1.40, 10.45), 0.14, 0.18, 0.16, _mat_bulb_glow)
	_add_solid_box(root, Vector3(10.6, 1.10, 10.6), Vector3(0.34, 0.08, 0.24), _mat_carpet_red)
	_add_solid_box(root, Vector3(10.6, 1.16, 10.62), Vector3(0.28, 0.05, 0.20), _mat_ceramic)
	# 2) Low-Poly Executive Leather Swivel Chair behind Manager Desk at (11.8, 0.0, 11.65) + climbable steps (all jumps <= 0.36m)!
	_add_solid_cyl(root, Vector3(11.8, 0.06, 11.65), 0.34, 0.08, _mat_cast_iron)
	_add_solid_cyl(root, Vector3(11.8, 0.22, 11.65), 0.06, 0.28, _mat_cast_iron)
	_add_solid_box(root, Vector3(11.8, 0.36, 11.65), Vector3(0.68, 0.12, 0.66), _mat_carpet_red) # Seat top Y = 0.42m (jumpable from floor!)
	_add_solid_box(root, Vector3(11.8, 0.88, 11.94), Vector3(0.66, 0.90, 0.12), _mat_carpet_red)
	_add_solid_box(root, Vector3(11.46, 0.60, 11.62), Vector3(0.14, 0.32, 0.56), _mat_wood_dark) # Left armrest top Y = 0.76m
	_add_solid_box(root, Vector3(12.14, 0.60, 11.62), Vector3(0.14, 0.32, 0.56), _mat_wood_dark) # Right armrest top Y = 0.76m
	# Side wooden footstool & low side stand beside East end of Desk (0.0 -> 0.36m -> 0.72m -> 1.07m Desk!)
	_add_solid_box(root, Vector3(13.85, 0.18, 10.60), Vector3(0.54, 0.36, 0.54), _mat_wood_warm)
	_add_solid_box(root, Vector3(13.68, 0.36, 11.20), Vector3(0.56, 0.72, 0.56), _mat_wood_dark)
	# 3) Tall Filing Cabinet in SW corner (X=9.3, Z=11.6 — strictly CLEAR of Mouse Hole at Z=9.8!)
	_add_solid_box(root, Vector3(9.25, 1.05, 11.65), Vector3(0.75, 2.1, 1.15), _mat_wood_dark, Vector3.ZERO, true)
	# 4) Framed Chef Portrait on MNG Office South Wall behind Manager Desk
	_add_framed_decal(root, "res://assets/decals/chef_portrait_frame.jpg", Vector3(12.2, 2.25, 12.38), Vector3(0.0, 180.0, 0.0), Vector2(0.95, 1.25))
	# 5) Staff Coffee Bar in NE corner of MNG Office (X=15.2, Z=7.4)
	_add_solid_box(root, Vector3(15.2, 0.65, 7.4), Vector3(0.90, 0.70, 1.6), _mat_wood_honey, Vector3.ZERO, true)
	_add_hide_zone(root, Vector3(15.2, 0.14, 7.4), "Gầm quầy cà phê Nhân viên")
	_add_solid_cyl(root, Vector3(15.2, 1.11, 7.4), 0.12, 0.22, _mat_copper)


func _build_fastfood_dining_and_counter() -> void:
	var root := Node3D.new()
	root.name = "Room_FastFoodDining"
	add_child(root)

	_add_solid_box(root, Vector3(0.8, 0.62, 0.5), Vector3(1.05, 0.68, 5.0), _mat_wood_dark, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(0.8, 0.99, 0.5), Vector3(1.14, 0.06, 5.10), _mat_brass)
	_add_solid_box(root, Vector3(0.8, 0.14, -1.85), Vector3(1.05, 0.28, 0.22), _mat_cast_iron)
	_add_solid_box(root, Vector3(0.8, 0.14, 2.85), Vector3(1.05, 0.28, 0.22), _mat_cast_iron)
	_add_hide_zone(root, Vector3(0.8, 0.14, 0.5), "Gầm quầy Order thu ngân")

	for rz in [-0.9, 0.5, 1.9]:
		_add_solid_box(root, Vector3(0.78, 1.14, rz), Vector3(0.36, 0.24, 0.42), _mat_cast_iron)
		_add_visual_box(root, Vector3(0.62, 1.28, rz), Vector3(0.06, 0.18, 0.34), _mat_bulb_glow)

	for mz in [-0.7, 0.5, 1.7]:
		_add_visual_box(root, Vector3(1.82, 2.75, mz), Vector3(0.08, 0.72, 1.05), _mat_brass)
		_add_visual_box(root, Vector3(1.77, 2.75, mz), Vector3(0.04, 0.58, 0.92), _mat_bulb_glow)

	# Moved Water Dispenser / Drink Barrel to SW Corner of Dining Hall (X = -14.8, Z = +11.4 per blueprint!)
	_add_solid_box(root, Vector3(-14.8, 0.62, 11.4), Vector3(1.50, 0.68, 1.35), _mat_wood_warm, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(-14.8, 0.99, 11.4), Vector3(1.56, 0.06, 1.42), _mat_ceramic)
	_add_hide_zone(root, Vector3(-14.8, 0.14, 11.4), "Gầm thùng nước góc Tây-Nam")
	_add_solid_cyl(root, Vector3(-14.8, 1.32, 11.4), 0.34, 0.62, _mat_brass)
	_add_visual_cyl(root, Vector3(-14.8, 1.66, 11.4), 0.30, 0.30, 0.08, _mat_wood_dark)

	# Main Restaurant Guest Entrance Double Glass Door on West Wall (X = -15.92, Z = 0.5)
	_add_visual_box(root, Vector3(-15.92, 1.35, 0.5), Vector3(0.14, 2.70, 2.40), _mat_wood_dark)
	_add_visual_box(root, Vector3(-15.86, 1.45, -0.05), Vector3(0.06, 1.95, 0.92), _mat_glass_amber)
	_add_visual_box(root, Vector3(-15.86, 1.45, 1.05), Vector3(0.06, 1.95, 0.92), _mat_glass_amber)
	_add_visual_box(root, Vector3(-15.80, 1.15, 0.38), Vector3(0.08, 0.42, 0.06), _mat_brass)
	_add_visual_box(root, Vector3(-15.80, 1.15, 0.62), Vector3(0.08, 0.42, 0.06), _mat_brass)

	_add_visual_box(root, Vector3(-2.5, 0.012, 0.5), Vector3(3.2, 0.008, 4.6), _mat_carpet_red)
	_add_visual_box(root, Vector3(-11.5, 0.012, 0.5), Vector3(7.6, 0.008, 2.2), _mat_carpet_red)

	var dining_tables := [
		Vector3(-12.2, 0.0, -9.6),
		Vector3(-7.0, 0.0, -9.6),
		Vector3(-12.2, 0.0, -5.2),
		Vector3(-7.0, 0.0, -5.2),
		Vector3(-12.2, 0.0, 5.8),
		Vector3(-7.0, 0.0, 5.8),
		Vector3(-12.2, 0.0, 9.8),
		Vector3(-7.0, 0.0, 9.8),
	]
	for tp in dining_tables:
		_build_dining_table_set(root, tp, 0.0, "Gầm bàn Ăn nhanh")

	# Waiting benches strictly clear of the Alley Mouse Hole at Z = -1.5
	_add_solid_box(root, Vector3(-15.3, 0.28, -3.4), Vector3(0.75, 0.56, 1.8), _mat_wood_warm)
	_add_solid_box(root, Vector3(-15.3, 0.28, 3.5), Vector3(0.75, 0.56, 2.0), _mat_wood_warm)
	for fx in [-11.5, -4.5]:
		_add_visual_box(root, Vector3(fx, 2.15, -12.44), Vector3(1.35, 0.95, 0.05), _mat_brass)
		_add_visual_box(root, Vector3(fx, 2.15, -12.41), Vector3(1.12, 0.74, 0.04), _mat_wood_honey)
		_add_visual_box(root, Vector3(fx, 2.15, 12.44), Vector3(1.35, 0.95, 0.05), _mat_brass)
		_add_visual_box(root, Vector3(fx, 2.15, 12.41), Vector3(1.12, 0.74, 0.04), _mat_wood_honey)


func _build_dining_table_set(parent: Node3D, center: Vector3, rot_y: float, hide_label: String) -> void:
	var holder := Node3D.new()
	holder.position = center
	holder.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	parent.add_child(holder)

	_add_solid_box(holder, Vector3(0.0, 0.78, 0.0), Vector3(1.35, 0.12, 1.35), _mat_wood_honey, Vector3.ZERO, true)
	_add_solid_box(holder, Vector3(0.0, 0.36, 0.0), Vector3(0.22, 0.72, 0.22), _mat_wood_dark)
	_add_hide_zone(holder, Vector3(0.0, 0.14, 0.0), hide_label)

	_add_visual_box(holder, Vector3(0.0, 0.848, 0.0), Vector3(0.45, 0.014, 1.28), _mat_ceramic)
	_add_visual_cyl(holder, Vector3(0.32, 0.86, 0.24), 0.16, 0.12, 0.03, _mat_ceramic)
	_add_visual_cyl(holder, Vector3(0.0, 0.93, 0.0), 0.04, 0.07, 0.16, _mat_brass)
	_add_visual_cyl(holder, Vector3(0.0, 1.03, 0.0), 0.035, 0.035, 0.05, _mat_bulb_glow)

	for offset in [Vector3(0.92, 0.24, 0.0), Vector3(-0.92, 0.24, 0.0), Vector3(0.0, 0.24, 0.92), Vector3(0.0, 0.24, -0.92)]:
		_add_solid_box(holder, offset, Vector3(0.42, 0.48, 0.42), _mat_wood_warm)


func _build_outdoor_trash_alley() -> void:
	# Horizontal Narrow Alley along NORTH wall of Restaurant (X: -10.4..+16.0, Z: -17.0..-12.65)
	# Opposite building with windows on North (Z = -17.15), Back Kitchen Stairs on West dead-end (X = -10.4),
	# Sidewalk + Streetlamp + Night Street with passing cars on East (X > +16.0), open to starry night sky overhead!
	var alley := Node3D.new()
	alley.name = "Outdoor_TrashAlley"
	add_child(alley)

	# Zone 1: Noir Charcoal / Black-Grey Diffusion textures for North Alley & Night Street!
	var mat_asphalt := _make_tex_mat("res://assets/textures/alley_asphalt_noir.png", Color(0.92, 0.93, 0.96), 0.90, 0.0, 0.36, false)
	var mat_neighbor := _make_tex_mat("res://assets/textures/alley_brick_noir.png", Color(0.92, 0.93, 0.96), 0.88, 0.0, 0.52, true)
	var mat_dumpster := _make_mat(Color(0.18, 0.21, 0.20), 0.68, 0.38, true)
	var mat_trash_can := _make_mat(Color(0.32, 0.34, 0.37), 0.45, 0.72, true)
	var mat_trash_bag := _make_mat(Color(0.08, 0.08, 0.10), 0.55, 0.05, true)
	var mat_road := _make_tex_mat("res://assets/textures/alley_asphalt_noir.png", Color(0.75, 0.78, 0.82), 0.90, 0.0, 0.28, false)
	var mat_sidewalk := _make_tex_mat("res://assets/textures/sidewalk_stone_grey.png", Color(0.92, 0.94, 0.96), 0.86, 0.0, 0.55, false)
	var mat_stripe := _make_mat(Color(0.76, 0.74, 0.62), 0.70, 0.0, false)
	var mat_win_glow := _make_mat(Color(0.90, 0.78, 0.52), 0.25, 0.0, false)
	mat_win_glow.emission_enabled = true
	mat_win_glow.emission = Color(0.88, 0.74, 0.44)
	mat_win_glow.emission_energy_multiplier = 0.72
	var mat_win_dark := _make_mat(Color(0.08, 0.09, 0.12), 0.20, 0.15, false)

	# Dark Noir exterior cladding on Restaurant North wall facing the Alley (leaves Vent & Back Door open!)
	_add_visual_box(alley, Vector3(-13.05, 2.0, -12.81), Vector3(6.52, 4.0, 0.04), _mat_alley_brick)
	_add_visual_box(alley, Vector3(-9.20, 0.55, -12.81), Vector3(1.18, 1.10, 0.04), _mat_alley_brick)
	_add_visual_box(alley, Vector3(-9.20, 3.61, -12.81), Vector3(1.18, 0.78, 0.04), _mat_alley_brick)
	_add_visual_box(alley, Vector3(-5.48, 2.0, -12.81), Vector3(6.26, 4.0, 0.04), _mat_alley_brick)
	_add_visual_box(alley, Vector3(7.33, 2.0, -12.81), Vector3(17.94, 4.0, 0.04), _mat_alley_brick)
	_add_visual_box(alley, Vector3(-2.0, 2.25, -12.81), Vector3(0.72, 3.50, 0.04), _mat_alley_brick)

	# Alley floor (X: -10.5..+16.2, Z: -17.0..-12.65) — OPEN TO STARRY NIGHT SKY ABOVE!
	_add_solid_box(alley, Vector3(2.85, -0.15, -14.85), Vector3(26.8, 0.30, 4.5), mat_asphalt)

	# Opposite Neighbor Building ("Nhà đối diện") along Z = -17.15 (X: -10.6..+16.2) with vintage windows!
	_add_solid_box(alley, Vector3(2.8, 2.8, -17.20), Vector3(26.8, 5.6, 0.40), mat_neighbor, Vector3.ZERO, true)
	# Timber pilasters along opposite building
	for px in [-9.5, -5.5, -1.5, 2.5, 6.5, 10.5, 14.5]:
		_add_visual_box(alley, Vector3(float(px), 2.8, -16.95), Vector3(0.24, 5.6, 0.12), _mat_wood_dark)
	# Vintage framed windows on "Nhà đối diện" (all 6 columns kept! Parkour uses the real decorative window sills at X = -7.5 & -3.5!)
	var win_xs := [-7.5, -3.5, 0.5, 4.5, 8.5, 12.5]
	for idx in win_xs.size():
		var wx: float = win_xs[idx]
		var wmat := mat_win_glow if idx % 2 == 0 else mat_win_dark
		var lower_y := 2.54 if wx == -3.5 else 2.35
		for wy in [lower_y, 4.25]:
			_add_visual_box(alley, Vector3(wx, wy, -16.96), Vector3(1.18, 1.32, 0.08), _mat_wood_dark)
			_add_visual_box(alley, Vector3(wx, wy, -16.93), Vector3(0.98, 1.12, 0.06), wmat)
			_add_visual_box(alley, Vector3(wx, wy, -16.89), Vector3(0.06, 1.14, 0.04), _mat_wood_dark)
			_add_visual_box(alley, Vector3(wx, wy, -16.89), Vector3(1.00, 0.06, 0.04), _mat_wood_dark)
			# Decorative sills at X = -7.5 & -3.5 (lower row) are built as wider SOLID parkour sills below!
			if wy == lower_y and (wx == -7.5 or wx == -3.5):
				_add_solid_box(alley, Vector3(wx, wy - 0.68, -16.64), Vector3(1.36, 0.11, 0.68), _mat_wood_warm)
			else:
				_add_visual_box(alley, Vector3(wx, wy - 0.68, -16.88), Vector3(1.30, 0.09, 0.18), _mat_wood_warm)
		# Real warm window spill lights illuminating the North Alley parkour route (Barrel, Sills, Shelves, Paint Can)!
		if idx % 2 == 0 and wx <= 1.0:
			var win_spot := SpotLight3D.new()
			win_spot.position = Vector3(wx, lower_y + 0.12, -16.62)
			win_spot.rotation_degrees = Vector3(-42.0, 180.0, 0.0)
			win_spot.light_color = Color(1.0, 0.82, 0.48)
			win_spot.light_energy = 3.2
			win_spot.spot_range = 7.8
			win_spot.spot_angle = 68.0
			win_spot.spot_attenuation = 1.25
			win_spot.shadow_enabled = false
			alley.add_child(win_spot)
	# Extra soft warm window spill right above the Barrel & Paint Can parkour ledges so every jump is crystal clear!
	for spill_pos in [Vector3(-8.8, 2.15, -15.85), Vector3(-5.5, 2.25, -15.95), Vector3(-2.0, 2.35, -15.65)]:
		var sp_light := OmniLight3D.new()
		sp_light.position = spill_pos
		sp_light.light_color = Color(1.0, 0.84, 0.52)
		sp_light.light_energy = 1.35
		sp_light.omni_range = 4.6
		sp_light.omni_attenuation = 1.4
		sp_light.shadow_enabled = false
		alley.add_child(sp_light)

	# West Dead-End Wall (X = -10.5) + Back Kitchen Service Stairs ("Cầu thang vào bếp")
	_add_solid_box(alley, Vector3(-10.55, 2.5, -14.85), Vector3(0.35, 5.0, 4.7), mat_neighbor, Vector3.ZERO, true)
	# Clean Parisian Stone/Concrete Service Stairs along South-West corner of alley (no clunky wood slab!)
	var mat_stair_stone := _make_mat(Color(0.28, 0.27, 0.26), 0.90, 0.04, true)
	var mat_stair_tread := _make_mat(Color(0.36, 0.34, 0.32), 0.86, 0.05, true)
	# Upper concrete landing with thin stone cap
	_add_solid_box(alley, Vector3(-8.8, 0.51, -13.45), Vector3(3.1, 1.02, 1.42), mat_stair_stone, Vector3.ZERO, true)
	_add_visual_box(alley, Vector3(-8.8, 1.06, -13.45), Vector3(3.16, 0.08, 1.48), mat_stair_tread)
	# 4 clean descending stone steps with overhanging tread lips
	for s_i in 4:
		var step_top := 0.88 - float(s_i) * 0.22
		var sx := -7.0 + float(s_i) * 0.28
		_add_solid_box(alley, Vector3(sx, step_top * 0.5, -13.45), Vector3(0.28, step_top, 1.38), mat_stair_stone)
		_add_visual_box(alley, Vector3(sx + 0.01, step_top + 0.02, -13.45), Vector3(0.31, 0.045, 1.44), mat_stair_tread)
	# Clean wrought-iron side stringer & handrail along the stairs and upper landing
	for rx in [-10.1, -8.8, -7.35]:
		_add_solid_cyl(alley, Vector3(rx, 1.52, -14.14), 0.028, 0.84, _mat_cast_iron)
	_add_visual_box(alley, Vector3(-8.72, 1.92, -14.14), Vector3(2.85, 0.05, 0.06), _mat_cast_iron)
	_add_solid_cyl(alley, Vector3(-6.15, 0.56, -14.14), 0.028, 0.96, _mat_cast_iron)
	_add_visual_box(alley, Vector3(-6.75, 1.44, -14.14), Vector3(1.52, 0.05, 0.06), _mat_cast_iron, Vector3(0.0, 0.0, -34.0))
	# Real Hinged Back Kitchen Service Door — recess kept strictly INSIDE the North wall thickness (Z: -12.75..-12.52, ZERO protrusion into Dining Hall!)
	var mat_recess := _make_mat(Color(0.05, 0.03, 0.02), 0.95, 0.0, false)
	_add_visual_box(alley, Vector3(-9.80, 2.16, -12.64), Vector3(0.08, 2.14, 0.24), mat_recess)
	_add_visual_box(alley, Vector3(-8.60, 2.16, -12.64), Vector3(0.08, 2.14, 0.24), mat_recess)
	_add_visual_box(alley, Vector3(-9.20, 3.22, -12.64), Vector3(1.24, 0.08, 0.24), mat_recess)
	_add_visual_box(alley, Vector3(-9.20, 1.10, -12.64), Vector3(1.24, 0.08, 0.24), _mat_wood_dark)
	_add_solid_box(alley, Vector3(-9.20, 2.16, -12.56), Vector3(1.20, 2.14, 0.08), mat_recess)
	var door_pivot := Node3D.new()
	door_pivot.name = "BackStairsDoorPivot"
	door_pivot.position = Vector3(-9.78, 1.10, -12.74)
	door_pivot.add_to_group("alley_back_door_pivot")
	alley.add_child(door_pivot)
	_add_solid_box(door_pivot, Vector3(0.58, 1.05, 0.0), Vector3(1.18, 2.12, 0.14), _mat_wood_dark, Vector3.ZERO, true)
	_add_visual_box(door_pivot, Vector3(0.58, 1.05, 0.05), Vector3(0.96, 1.98, 0.08), _mat_wood_warm)
	_add_visual_cyl(door_pivot, Vector3(0.96, 0.95, 0.10), 0.04, 0.04, 0.08, _mat_brass, Vector3(90, 0, 0))
	# Warm lamp above Back Stairs ("Gần cầu thang có đèn")
	_add_visual_box(alley, Vector3(-9.2, 3.35, -12.95), Vector3(0.08, 0.08, 0.45), _mat_cast_iron)
	_add_visual_cyl(alley, Vector3(-9.2, 3.24, -13.15), 0.07, 0.22, 0.16, _mat_brass)
	_add_visual_cyl(alley, Vector3(-9.2, 3.14, -13.15), 0.055, 0.055, 0.09, _mat_bulb_glow)
	var stairs_lamp := SpotLight3D.new()
	stairs_lamp.position = Vector3(-9.2, 3.10, -13.15)
	stairs_lamp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	stairs_lamp.light_color = Color(1.0, 0.78, 0.34)
	stairs_lamp.light_energy = 2.8
	stairs_lamp.spot_range = 8.5
	stairs_lamp.spot_angle = 65.0
	alley.add_child(stairs_lamp)

	# East Mouth of Alley -> Sidewalk ("Đường người đi bộ") + Tall Streetlamp ("Có đèn đường") + Night Street ("Đường xe cộ")
	_add_solid_box(alley, Vector3(15.95, 0.24, -14.85), Vector3(0.12, 0.48, 4.4), _mat_cast_iron)
	var mouth_block := CSGBox3D.new()
	mouth_block.position = Vector3(15.95, 1.8, -14.85)
	mouth_block.size = Vector3(0.2, 3.2, 4.4)
	mouth_block.use_collision = true
	mouth_block.visible = false
	alley.add_child(mouth_block)

	# Sidewalk (X: +16.1 .. +18.7) — extended 280m (Z: -140..+140) so cinematic camera NEVER sees void!
	_add_solid_box(alley, Vector3(17.4, -0.04, 0.0), Vector3(2.6, 0.22, 280.0), mat_sidewalk)
	# Tall Vintage Streetlamps along the sidewalk (Alley mouth + Street foreground/background)
	for lamp_z in [-92.0, -68.0, -44.0, -28.0, -13.0, 1.5, 16.0, 34.0, 56.0, 80.0]:
		_add_visual_cyl(alley, Vector3(17.1, 2.2, lamp_z), 0.06, 0.10, 4.4, _mat_cast_iron)
		_add_visual_box(alley, Vector3(16.75, 4.35, lamp_z), Vector3(0.75, 0.08, 0.08), _mat_cast_iron)
		_add_visual_cyl(alley, Vector3(16.45, 4.22, lamp_z), 0.10, 0.28, 0.22, _mat_brass)
		_add_visual_cyl(alley, Vector3(16.45, 4.10, lamp_z), 0.08, 0.08, 0.12, _mat_bulb_glow)
		if absf(lamp_z + 13.0) < 0.5 or absf(lamp_z - 1.5) < 0.5 or absf(lamp_z + 28.0) < 0.5:
			var street_lamp := SpotLight3D.new()
			street_lamp.position = Vector3(16.45, 4.02, lamp_z)
			street_lamp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			street_lamp.light_color = Color(1.0, 0.80, 0.36)
			street_lamp.light_energy = 4.6 if absf(lamp_z + 13.0) < 0.5 else 3.8
			street_lamp.spot_range = 13.5
			street_lamp.spot_angle = 72.0
			alley.add_child(street_lamp)

	# Overhanging pitched roof eaves & slate roof material (shared by Restaurant facade, alley & city block!)
	var mat_roof_tile := _make_tex_mat("res://assets/textures/roof_slate_dark.png", Color(0.94, 0.95, 0.98), 0.84, 0.05, 0.65, true)

	# === PARISIAN KITCHEN / RESTAURANT EXTERIOR FACADE DECORATION (East Wall X ≈ +16.0, Z: -12.5 .. +12.5) ===
	var mat_awning_red := _make_mat(Color(0.48, 0.11, 0.12), 0.82, 0.0, true)
	var mat_awning_cream := _make_mat(Color(0.86, 0.80, 0.68), 0.85, 0.0, true)
	var mat_sign_board := _make_mat(Color(0.11, 0.09, 0.08), 0.72, 0.08, true)
	var mat_foliage_ext := _make_mat(Color(0.16, 0.32, 0.16), 0.88, 0.0, true)
	var mat_terracotta_ext := _make_mat(Color(0.58, 0.30, 0.18), 0.86, 0.0, true)

	# Restaurant Main Pitched Slate Roof + Dark Cornice Trim overhanging East Facade (so the Kitchen has a real Parisian roof!)
	_add_visual_box(alley, Vector3(16.18, 4.34, 0.0), Vector3(0.46, 0.24, 25.4), _mat_wood_dark)
	_add_visual_box(alley, Vector3(13.6, 5.25, 0.0), Vector3(6.4, 0.34, 25.8), mat_roof_tile, Vector3(0.0, 0.0, -22.0))
	_add_visual_box(alley, Vector3(10.8, 5.55, 0.0), Vector3(0.45, 2.2, 25.4), _mat_wood_dark)
	# Warm Kitchen Brick Chimney rising cleanly above the slate roof
	_add_visual_box(alley, Vector3(14.2, 6.45, -5.2), Vector3(1.15, 2.1, 1.15), mat_neighbor)
	_add_visual_box(alley, Vector3(14.2, 7.55, -5.2), Vector3(1.32, 0.18, 1.32), _mat_cast_iron)

	# Warm Kitchen Facade Wainscoting / Brick Trim & Pilasters along X = 16.06
	_add_visual_box(alley, Vector3(16.06, 0.52, -0.5), Vector3(0.16, 1.04, 23.5), _mat_wood_dark)
	for pil_z in [-11.5, -7.8, -1.2, 5.8, 11.2]:
		_add_visual_box(alley, Vector3(16.10, 2.25, pil_z), Vector3(0.22, 4.5, 0.34), _mat_wood_dark)

	# Two large glowing Restaurant / Kitchen Windows with window-pane mullions + warm sidewalk spill
	for win_z in [-4.5, 2.3]:
		_add_visual_box(alley, Vector3(16.08, 2.05, win_z), Vector3(0.16, 1.65, 3.65), _mat_wood_dark)
		_add_visual_box(alley, Vector3(16.12, 2.05, win_z), Vector3(0.08, 1.42, 3.38), mat_win_glow)
		# Mullion bars (cross frames)
		_add_visual_box(alley, Vector3(16.16, 2.05, win_z), Vector3(0.06, 0.07, 3.45), _mat_wood_dark)
		for mz in [-1.1, 0.0, 1.1]:
			_add_visual_box(alley, Vector3(16.16, 2.05, win_z + mz), Vector3(0.06, 1.48, 0.07), _mat_wood_dark)
		# Window sill ledge
		_add_visual_box(alley, Vector3(16.22, 1.18, win_z), Vector3(0.32, 0.12, 3.85), _mat_wood_warm)
		# Striped Bistro Awning above each window
		for s_i in 7:
			var sz_slat: float = win_z - 1.56 + float(s_i) * 0.52
			var smat := mat_awning_red if s_i % 2 == 0 else mat_awning_cream
			_add_visual_box(alley, Vector3(16.62, 3.04, sz_slat), Vector3(1.18, 0.08, 0.52), smat, Vector3(0.0, 0.0, -24.0))
		# Warm window spill light onto the sidewalk
		var facade_spot := SpotLight3D.new()
		facade_spot.position = Vector3(16.45, 2.75, win_z)
		facade_spot.rotation_degrees = Vector3(-48.0, -90.0, 0.0)
		facade_spot.light_color = Color(1.0, 0.78, 0.40)
		facade_spot.light_energy = 2.8
		facade_spot.spot_range = 7.5
		facade_spot.spot_angle = 68.0
		facade_spot.shadow_enabled = false
		alley.add_child(facade_spot)

	# Illuminated Vintage "MAD KITCHEN" Facade Signboard + Brass Wall Sconces
	_add_visual_box(alley, Vector3(16.14, 3.68, -1.1), Vector3(0.14, 0.86, 5.2), _mat_brass)
	_add_visual_box(alley, Vector3(16.18, 3.68, -1.1), Vector3(0.10, 0.74, 5.02), mat_sign_board)
	var sign_lbl := Label3D.new()
	sign_lbl.text = "MAD KITCHEN"
	sign_lbl.font_size = 96
	sign_lbl.pixel_size = 0.0052
	sign_lbl.modulate = Color(1.0, 0.88, 0.56, 1.0)
	sign_lbl.outline_modulate = Color(0.12, 0.07, 0.03, 1.0)
	sign_lbl.outline_size = 10
	sign_lbl.shaded = false
	sign_lbl.position = Vector3(16.26, 3.68, -1.1)
	sign_lbl.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	alley.add_child(sign_lbl)
	for sconce_z in [-2.8, 0.6]:
		_add_visual_box(alley, Vector3(16.38, 4.18, sconce_z), Vector3(0.45, 0.05, 0.05), _mat_brass)
		_add_visual_cyl(alley, Vector3(16.58, 4.10, sconce_z), 0.06, 0.14, 0.12, _mat_brass)
		_add_visual_cyl(alley, Vector3(16.58, 4.02, sconce_z), 0.05, 0.05, 0.07, _mat_bulb_glow)

	# Stainless Kitchen Exhaust Vent Pipe + Sidewalk Potted Shrubs + Bistro Menu Board
	var mat_duct_ext := _make_mat(Color(0.52, 0.54, 0.58), 0.38, 0.65, true)
	_add_visual_cyl(alley, Vector3(16.26, 2.35, -10.4), 0.22, 0.22, 4.7, mat_duct_ext)
	_add_visual_box(alley, Vector3(16.26, 4.72, -10.4), Vector3(0.56, 0.34, 0.56), mat_duct_ext)
	for pot_z in [-8.3, 5.1]:
		_add_visual_cyl(alley, Vector3(16.45, 0.26, pot_z), 0.26, 0.20, 0.52, mat_terracotta_ext)
		_add_visual_cyl(alley, Vector3(16.45, 0.78, pot_z), 0.32, 0.36, 0.64, mat_foliage_ext)
	# Sidewalk A-Frame Menu Chalkboard near front window
	_add_visual_box(alley, Vector3(16.82, 0.48, -1.1), Vector3(0.06, 0.92, 0.62), _mat_wood_dark, Vector3(0.0, 12.0, 14.0))
	_add_visual_box(alley, Vector3(16.62, 0.48, -1.1), Vector3(0.06, 0.92, 0.62), _mat_wood_dark, Vector3(0.0, 12.0, -14.0))

	# Seamless Neighboring City Buildings North (Z: -140..-17) & South (Z: +12.5..+140) on West side of street + Pitched Roofs (ZERO VOID!)
	var west_ext_specs := [
		{ "z": -125.0, "len": 30.0, "h": 9.8,  "col": Color(0.13, 0.14, 0.17) },
		{ "z": -95.0,  "len": 30.0, "h": 10.6, "col": Color(0.16, 0.17, 0.20) },
		{ "z": -68.0,  "len": 24.0, "h": 8.8,  "col": Color(0.14, 0.15, 0.18) },
		{ "z": -46.0,  "len": 20.0, "h": 9.4,  "col": Color(0.18, 0.19, 0.22) },
		{ "z": -26.5,  "len": 19.5, "h": 7.6,  "col": Color(0.16, 0.17, 0.20) },
		{ "z": 22.0,   "len": 19.5, "h": 7.8,  "col": Color(0.17, 0.18, 0.21) },
		{ "z": 42.0,   "len": 21.0, "h": 9.2,  "col": Color(0.15, 0.16, 0.19) },
		{ "z": 64.0,   "len": 24.0, "h": 8.6,  "col": Color(0.18, 0.19, 0.22) },
		{ "z": 90.0,   "len": 28.0, "h": 10.2, "col": Color(0.14, 0.15, 0.18) },
		{ "z": 120.0,  "len": 34.0, "h": 9.6,  "col": Color(0.16, 0.17, 0.20) },
	]
	for w_idx in west_ext_specs.size():
		var ws: Dictionary = west_ext_specs[w_idx]
		var wz: float = float(ws["z"])
		var wlen: float = float(ws["len"])
		var wh: float = float(ws["h"])
		var wmat := _make_mat(ws["col"] as Color, 0.88, 0.0, true)
		_add_visual_box(alley, Vector3(13.1, wh * 0.5, wz), Vector3(5.8, wh, wlen + 0.2), wmat)
		_add_visual_box(alley, Vector3(13.4, wh + 0.35, wz), Vector3(6.6, 0.36, wlen + 0.3), mat_roof_tile, Vector3(0.0, 0.0, -14.0))
		for wy in [2.4, 5.0]:
			for wo in [-5.0, 0.0, 5.0]:
				var w_lit := ((w_idx + int(wy) + int(absf(wo))) % 3 == 0)
				_add_visual_box(alley, Vector3(16.04, wy, wz + wo), Vector3(0.08, 1.30, 1.10), mat_win_glow if w_lit else mat_win_dark)

	# Night Street ("Đường xe cộ") extended 280m North-South along X: +18.8 .. +26.8, Z: -140 .. +140 (ZERO VOID!)
	_add_visual_box(alley, Vector3(22.8, -0.22, 0.0), Vector3(8.0, 0.20, 280.0), mat_road)
	for sz in range(-136, 138, 4):
		_add_visual_box(alley, Vector3(22.8, -0.11, float(sz)), Vector3(0.22, 0.02, 2.0), mat_stripe)

	# Distant City-Block Horizon Silhouettes closing off far North (Z = -138) & far South (Z = +138) street ends in fog
	var mat_horizon := _make_mat(Color(0.09, 0.10, 0.13), 0.92, 0.0, true)
	_add_visual_box(alley, Vector3(22.0, 9.0, -138.0), Vector3(38.0, 18.0, 6.0), mat_horizon)
	_add_visual_box(alley, Vector3(22.0, 9.0, 138.0), Vector3(38.0, 18.0, 6.0), mat_horizon)

	# Restaurant North overhanging roof eave (Z: -13.45 .. -12.40)
	_add_visual_box(alley, Vector3(2.8, 4.35, -12.90), Vector3(27.2, 0.18, 1.45), mat_roof_tile, Vector3(-18.0, 0.0, 0.0))
	# Opposite Neighbor Building overhanging roof eave (Z: -17.30 .. -16.15)
	_add_visual_box(alley, Vector3(2.8, 5.75, -16.70), Vector3(27.2, 0.20, 1.55), mat_roof_tile, Vector3(18.0, 0.0, 0.0))

	# Continuous Across-Street Sidewalk (Z: -140 .. +140) + Extended Seamless Row of Noir Buildings across the Night Street (X = +29.8)
	_add_visual_box(alley, Vector3(27.0, -0.04, 0.0), Vector3(1.4, 0.22, 280.0), mat_sidewalk)
	var across_specs := [
		{ "z": -124.0, "len": 32.0, "h": 9.8,  "col": Color(0.14, 0.15, 0.18) },
		{ "z": -94.0,  "len": 28.0, "h": 10.4, "col": Color(0.17, 0.18, 0.21) },
		{ "z": -70.0,  "len": 20.0, "h": 8.4,  "col": Color(0.15, 0.16, 0.19) },
		{ "z": -52.0,  "len": 17.0, "h": 8.8,  "col": Color(0.19, 0.20, 0.23) },
		{ "z": -38.0,  "len": 13.0, "h": 7.6,  "col": Color(0.16, 0.17, 0.20) },
		{ "z": -26.0,  "len": 12.0, "h": 7.8,  "col": Color(0.16, 0.17, 0.20) },
		{ "z": -14.5,  "len": 12.0, "h": 8.4,  "col": Color(0.20, 0.21, 0.24) },
		{ "z": -3.0,   "len": 12.0, "h": 7.4,  "col": Color(0.15, 0.16, 0.19) },
		{ "z": 9.0,    "len": 13.0, "h": 8.0,  "col": Color(0.18, 0.19, 0.22) },
		{ "z": 22.5,   "len": 15.0, "h": 8.4,  "col": Color(0.16, 0.17, 0.20) },
		{ "z": 38.0,   "len": 17.0, "h": 7.8,  "col": Color(0.19, 0.20, 0.23) },
		{ "z": 56.0,   "len": 20.0, "h": 8.6,  "col": Color(0.15, 0.16, 0.19) },
		{ "z": 78.0,   "len": 24.0, "h": 9.4,  "col": Color(0.17, 0.18, 0.21) },
		{ "z": 106.0,  "len": 32.0, "h": 10.2, "col": Color(0.14, 0.15, 0.18) },
		{ "z": 130.0,  "len": 24.0, "h": 9.0,  "col": Color(0.16, 0.17, 0.20) },
	]
	for b_idx in across_specs.size():
		var bs: Dictionary = across_specs[b_idx]
		var bz: float = float(bs["z"])
		var blen: float = float(bs["len"])
		var bh: float = float(bs["h"])
		var bmat := _make_mat(bs["col"] as Color, 0.86, 0.0, true)
		_add_visual_box(alley, Vector3(29.8, bh * 0.5, bz), Vector3(5.6, bh, blen + 0.2), bmat)
		# Pitched roof cap
		_add_visual_box(alley, Vector3(29.4, bh + 0.35, bz), Vector3(6.2, 0.35, blen + 0.3), mat_roof_tile, Vector3(0.0, 0.0, 12.0))
		# Multi-story windows facing the road
		for wz_off in [-3.4, 0.0, 3.4]:
			for wy in [2.4, 4.8]:
				var w_lit := ((b_idx + int(wy)) % 2 == 0)
				_add_visual_box(alley, Vector3(26.96, wy, bz + wz_off), Vector3(0.10, 1.35, 1.15), _mat_wood_dark)
				_add_visual_box(alley, Vector3(26.92, wy, bz + wz_off), Vector3(0.06, 1.12, 0.94), mat_win_glow if w_lit else mat_win_dark)

	# === PARKOUR & PROPS ALONG "NHÀ ĐỐI DIỆN" WALL ===
	# Round Metal Trash Can ("Thùng rác tròn") at X = +4.6, Z = -16.18
	_add_solid_cyl(alley, Vector3(4.6, 0.16, -16.18), 0.36, 0.32, mat_trash_can)
	_add_solid_cyl(alley, Vector3(4.6, 0.33, -16.18), 0.39, 0.03, _mat_cast_iron)

	# Warm Alley Wall Lamp mounted high on wall (Electrical Box REMOVED per map sketch!)
	_add_visual_box(alley, Vector3(3.1, 2.85, -16.72), Vector3(0.08, 0.08, 0.50), _mat_cast_iron)
	_add_visual_cyl(alley, Vector3(3.1, 2.74, -16.48), 0.07, 0.22, 0.16, _mat_brass)
	_add_visual_cyl(alley, Vector3(3.1, 2.64, -16.48), 0.055, 0.055, 0.09, _mat_bulb_glow)
	var mid_lamp := SpotLight3D.new()
	mid_lamp.position = Vector3(3.1, 2.60, -16.48)
	mid_lamp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mid_lamp.light_color = Color(1.0, 0.78, 0.32)
	mid_lamp.light_energy = 3.2
	mid_lamp.spot_range = 9.5
	mid_lamp.spot_angle = 70.0
	alley.add_child(mid_lamp)

	# Big Green Dumpster ("Thùng rác lớn") at X = +0.55, Z = -16.18 (raised to 1.18m so pushable box cannot bridge-skip!)
	_add_solid_box(alley, Vector3(0.55, 0.59, -16.18), Vector3(2.35, 1.18, 1.24), mat_dumpster, Vector3.ZERO, true)
	_add_solid_box(alley, Vector3(0.55, 1.21, -16.18), Vector3(2.44, 0.06, 1.32), _mat_cast_iron)

	# Paint Can Wooden Crate Ledge at X = -2.0, Z = -16.28, top Y = 1.28m (tall enough to prevent pushable-crate skip!)
	_add_solid_box(alley, Vector3(-2.0, 0.64, -16.28), Vector3(1.18, 1.28, 1.05), _mat_wood_warm, Vector3.ZERO, true)
	_add_visual_box(alley, Vector3(-2.0, 1.29, -16.28), Vector3(1.22, 0.04, 1.09), _mat_wood_honey)

	# === NW PARKOUR ROUTE PER SKETCH: Barrel + 60° Climb Ramp -> Window Sill -> Shelf + Flowerpots -> Drop Ledge ===
	var mat_terracotta := _make_mat(Color(0.72, 0.34, 0.18), 0.78, 0.0, true)
	var mat_leaf := _make_mat(Color(0.22, 0.44, 0.18), 0.72, 0.0, true)
	var mat_brick := _make_mat(Color(0.46, 0.25, 0.16), 0.88, 0.0, true)

	# 1. Big Round Barrel ("Thùng") in NW corner (X = -9.85, Z = -16.28, top Y = 1.28m)
	_add_solid_cyl(alley, Vector3(-9.85, 0.64, -16.28), 0.48, 1.28, _mat_wood_dark)
	_add_visual_cyl(alley, Vector3(-9.85, 0.35, -16.28), 0.50, 0.50, 0.06, _mat_cast_iron)
	_add_visual_cyl(alley, Vector3(-9.85, 0.96, -16.28), 0.50, 0.50, 0.06, _mat_cast_iron)

	# 2. Steep climb ramp ("Một con dốc để chuột leo lên ~56°" — bottom at alley floor Z=-15.08, top flush on Barrel Z=-15.86!)
	_add_solid_box(alley, Vector3(-9.85, 0.64, -15.48), Vector3(0.68, 0.08, 1.48), _mat_wood_warm, Vector3(56.0, 0.0, 0.0))
	for step_i in 5:
		var u := float(step_i + 1) / 6.0
		_add_solid_box(alley, Vector3(-9.85, lerpf(0.12, 1.22, u), lerpf(-15.10, -15.86, u)), Vector3(0.66, 0.08, 0.24), _mat_wood_honey)

	# 3. Decorative window sill at X = -7.50, Y = 1.67 + Low-Poly Potted Plant sitting naturally on it!
	var vent_pot_holder := Node3D.new()
	vent_pot_holder.name = "BasementVentFlowerpot"
	vent_pot_holder.add_to_group("basement_vent_flowerpot")
	alley.add_child(vent_pot_holder)
	_build_lowpoly_alley_pot(vent_pot_holder, Vector3(-7.35, 1.73, -16.60), mat_terracotta, mat_leaf)

	# 4. Middle Shelf ("Cái kệ") + Low-Poly Potted Plant at X = -5.50
	_add_solid_box(alley, Vector3(-5.55, 1.76, -16.60), Vector3(1.85, 0.10, 0.68), _mat_wood_warm)
	for sbx in [-6.25, -4.85]:
		_add_visual_box(alley, Vector3(sbx, 1.62, -16.84), Vector3(0.08, 0.24, 0.14), _mat_cast_iron)
	_build_lowpoly_alley_pot(alley, Vector3(-5.55, 1.81, -16.58), mat_terracotta, mat_leaf)

	# 5. Decorative window sill at X = -3.50, Y = 1.86 (built above in window loop!)
	# 6. Natural Vintage Copper Wall-Mounted Exhaust Box / Pipe Ledge above the Paint Can (X = -2.00, top Y = 2.16)
	_add_solid_box(alley, Vector3(-2.00, 1.98, -16.62), Vector3(0.96, 0.36, 0.62), _mat_cast_iron)
	_add_visual_box(alley, Vector3(-2.00, 1.98, -16.30), Vector3(0.76, 0.22, 0.04), _mat_brass) # Louvered grille front
	_add_visual_cyl(alley, Vector3(-2.00, 2.71, -16.82), 0.10, 0.10, 1.35, _mat_copper)        # Vertical exhaust pipe rising to roof!

	# Alley Hide Zone matching the glowing Yellow Safe Hide Box (beside Back Stairs!)
	_add_hide_zone(alley, Vector3(-8.8, 0.14, -14.75), "Vùng Trốn Gần Cầu Thang")

	# Extra natural alley clutter toward the street mouth (trash bags, round bin, crates)
	_add_solid_cyl(alley, Vector3(10.8, 0.24, -16.25), 0.34, 0.48, mat_trash_can)
	_add_solid_cyl(alley, Vector3(9.8, 0.24, -16.35), 0.32, 0.48, mat_trash_bag)
	_add_solid_cyl(alley, Vector3(13.2, 0.26, -13.25), 0.34, 0.52, mat_trash_bag)
	_spawn_kaykit_model(alley, "crate.gltf", Vector3(7.4, 0.0, -16.35), 8.0, 0.65, true)
	_spawn_kaykit_model(alley, "crate.gltf", Vector3(-4.6, 0.0, -16.35), -10.0, 0.60, true)

	# Subtle warm spill light from the Loose Vent at X = -2.0, Z = -12.65
	var hole_glow := OmniLight3D.new()
	hole_glow.position = Vector3(-2.0, 0.32, -13.0)
	hole_glow.light_color = Color(1.0, 0.80, 0.32)
	hole_glow.light_energy = 1.05
	hole_glow.omni_range = 3.2
	alley.add_child(hole_glow)

	# === RESTAURANT KITCHEN EXTERIOR WALL DECORATION (South side of Alley, Z = -12.80) ===
	# Timber exterior pilasters + stone plinth base along the kitchen wall (skipping vent at X = -2.0)
	_add_visual_box(alley, Vector3(-7.0, 0.22, -12.82), Vector3(8.6, 0.44, 0.08), _mat_wood_dark)
	_add_visual_box(alley, Vector3(7.2, 0.22, -12.82), Vector3(17.2, 0.44, 0.08), _mat_wood_dark)
	for kpx in [-5.0, 0.5, 4.5, 8.5, 12.5, 15.5]:
		_add_visual_box(alley, Vector3(float(kpx), 2.0, -12.84), Vector3(0.24, 4.0, 0.14), _mat_wood_dark)

	# High amber-lit Kitchen Exhaust Windows along the restaurant wall (Y = 2.65m)
	for kwx in [2.5, 6.5, 10.5, 14.0]:
		_add_visual_box(alley, Vector3(kwx, 2.65, -12.82), Vector3(1.45, 0.92, 0.08), _mat_wood_dark)
		_add_visual_box(alley, Vector3(kwx, 2.65, -12.85), Vector3(1.22, 0.70, 0.06), mat_win_glow)
		_add_visual_box(alley, Vector3(kwx, 2.65, -12.88), Vector3(0.06, 0.74, 0.04), _mat_wood_dark)
		_add_visual_box(alley, Vector3(kwx, 2.65, -12.88), Vector3(1.26, 0.06, 0.04), _mat_wood_dark)
		_add_visual_box(alley, Vector3(kwx, 2.16, -12.89), Vector3(1.56, 0.08, 0.18), _mat_wood_warm)

	# Copper & cast-iron kitchen exhaust ducts / pipes running along the restaurant wall
	_add_visual_cyl(alley, Vector3(5.5, 3.45, -12.96), 0.12, 0.12, 16.0, _mat_copper, Vector3(0.0, 0.0, 90.0))
	_add_visual_cyl(alley, Vector3(0.2, 1.85, -12.94), 0.09, 0.09, 3.5, _mat_cast_iron)
	_add_visual_cyl(alley, Vector3(8.9, 1.85, -12.94), 0.09, 0.09, 3.5, _mat_cast_iron)
	# Wall-mounted vintage gooseneck sconces on the kitchen wall
	for klx in [4.5, 12.2]:
		_add_visual_box(alley, Vector3(klx, 2.95, -13.02), Vector3(0.08, 0.08, 0.42), _mat_cast_iron)
		_add_visual_cyl(alley, Vector3(klx, 2.85, -13.20), 0.07, 0.22, 0.16, _mat_brass)
		_add_visual_cyl(alley, Vector3(klx, 2.75, -13.20), 0.055, 0.055, 0.09, _mat_bulb_glow)

	# Ground-level lived-in kitchen alley props along Z = -13.15 (keeping Vent at X = -2.0 wide open!)
	_add_solid_box(alley, Vector3(1.4, 0.42, -13.18), Vector3(0.85, 0.84, 0.65), _mat_wood_warm, Vector3.ZERO, true) # Wooden supply box
	_add_solid_cyl(alley, Vector3(2.35, 0.34, -13.15), 0.28, 0.68, _mat_wood_dark) # Vintage barrel
	_add_solid_cyl(alley, Vector3(6.2, 0.18, -13.15), 0.20, 0.36, _mat_copper)     # Copper mop bucket
	_add_visual_cyl(alley, Vector3(6.48, 0.72, -13.02), 0.025, 0.025, 1.45, _mat_wood_honey, Vector3(8.0, 0.0, -10.0)) # Broom handle
	_add_visual_box(alley, Vector3(6.62, 0.12, -13.08), Vector3(0.26, 0.20, 0.08), _mat_wood_warm) # Broom head
	_spawn_kaykit_model(alley, "crate.gltf", Vector3(9.8, 0.0, -13.22), 6.0, 0.68, true)
	_spawn_kaykit_model(alley, "crate.gltf", Vector3(11.4, 0.0, -13.20), -12.0, 0.62, true)
	_add_solid_box(alley, Vector3(-4.2, 0.30, -13.18), Vector3(0.75, 0.60, 0.60), _mat_wood_honey, Vector3.ZERO, true) # Crate near vent
	_add_visual_box(alley, Vector3(14.5, 1.65, -12.86), Vector3(1.36, 0.96, 0.08), _mat_wood_dark) # Back-alley vintage chalkboard menu frame
	var alley_menu_tex := _load_texture_safe("res://assets/decals/chalkboard_alley_menu.png")
	if alley_menu_tex != null:
		var am_mi := MeshInstance3D.new()
		var am_q := QuadMesh.new()
		am_q.size = Vector2(1.24, 0.86)
		am_mi.mesh = am_q
		am_mi.position = Vector3(14.5, 1.65, -12.91)
		am_mi.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		var am_mat := StandardMaterial3D.new()
		am_mat.albedo_texture = alley_menu_tex
		am_mat.roughness = 0.78
		am_mi.material_override = am_mat
		alley.add_child(am_mi)
	else:
		_add_visual_box(alley, Vector3(14.5, 1.65, -12.89), Vector3(1.12, 0.68, 0.05), _mat_cast_iron)


func _build_lighting_and_beams() -> void:
	var root := Node3D.new()
	root.name = "RestaurantLightingAndBeams"
	add_child(root)

	for bz in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		_add_visual_box(root, Vector3(0.0, 3.88, bz), Vector3(31.8, 0.22, 0.26), _mat_wood_dark)

	var lamps := [
		{ "pos": Vector3(8.5, 2.75, -0.8),  "energy": 3.2, "range": 8.0, "zone": "warm" },
		{ "pos": Vector3(6.8, 2.75, -5.0),  "energy": 2.6, "range": 7.0, "zone": "warm" },
		{ "pos": Vector3(9.5, 2.85, -9.5),  "energy": 2.5, "range": 8.0, "zone": "cool_storage" },
		{ "pos": Vector3(0.45, 2.65, -10.95), "energy": 2.4, "range": 6.2, "zone": "cool_janitor" },
		{ "pos": Vector3(12.2, 2.85, 9.2),  "energy": 2.6, "range": 6.8, "zone": "warm" },
		{ "pos": Vector3(5.2, 2.85, 9.2),   "energy": 2.2, "range": 6.0, "zone": "cool_storage" },
		{ "pos": Vector3(0.8, 2.85, 0.5),   "energy": 2.8, "range": 8.0, "zone": "dining" },
		{ "pos": Vector3(-5.8, 2.85, 0.5),  "energy": 2.6, "range": 8.0, "zone": "dining" },
		{ "pos": Vector3(-9.5, 2.85, -7.5), "energy": 2.5, "range": 8.5, "zone": "dining" },
		{ "pos": Vector3(-9.5, 2.85, 7.8),  "energy": 2.5, "range": 8.5, "zone": "dining" },
	]
	for i in lamps.size():
		var spec: Dictionary = lamps[i]
		var p: Vector3 = spec["pos"]
		var zone: String = str(spec["zone"])
		var is_cool := zone.begins_with("cool")
		var h := Node3D.new()
		h.name = "Pendant_%d" % i
		h.position = p
		root.add_child(h)

		var cord_len := maxf(4.0 - p.y, 0.4)
		_add_visual_cyl(h, Vector3(0.0, cord_len * 0.5, 0.0), 0.015, 0.015, cord_len, _mat_cast_iron)
		var shade_r := 0.36 if zone == "cool_janitor" else 0.30
		_add_visual_cyl(h, Vector3(0.0, 0.04, 0.0), 0.10 if zone == "cool_janitor" else 0.08, shade_r, 0.20, _mat_storage_shelf if is_cool else _mat_brass)
		if zone == "cool_janitor":
			# Make the existing Janitor Closet ceiling lamp a solid parkour stepping stone!
			var lamp_body := StaticBody3D.new()
			lamp_body.name = "JanitorLampPlatform"
			lamp_body.collision_layer = 1
			lamp_body.collision_mask = 0
			var lcol := CollisionShape3D.new()
			var lcyl := CylinderShape3D.new()
			lcyl.radius = 0.38
			lcyl.height = 0.14
			lcol.shape = lcyl
			lcol.position = Vector3(0.0, 0.04, 0.0)
			lamp_body.add_child(lcol)
			h.add_child(lamp_body)
		var bulb := _add_visual_cyl(h, Vector3(0.0, -0.05, 0.0), 0.06, 0.06, 0.10, _mat_bulb_cool if is_cool else _mat_bulb_glow)
		if zone == "dining":
			bulb.add_to_group("dining_hall_lights")
			bulb.visible = false
		elif zone == "cool_janitor":
			bulb.add_to_group("janitor_closet_lights")
			bulb.visible = false

		var spot := SpotLight3D.new()
		spot.position = Vector3(0.0, -0.08, 0.0)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		spot.light_color = Color(0.86, 0.92, 1.0) if is_cool else Color(1.0, 0.72, 0.24)
		spot.light_energy = float(spec["energy"]) * 1.25
		spot.spot_range = float(spec["range"]) + 1.5
		spot.spot_angle = 65.0
		spot.spot_attenuation = 1.20
		spot.shadow_enabled = false
		if zone == "dining":
			spot.add_to_group("dining_hall_lights")
			spot.visible = false
		elif zone == "cool_janitor":
			spot.add_to_group("janitor_closet_lights")
			spot.visible = false
		h.add_child(spot)

	var fill_lights := [
		{ "pos": Vector3(-9.0, 3.2, -7.5), "zone": "dining" },
		{ "pos": Vector3(-9.0, 3.2, 7.5),  "zone": "dining" },
		{ "pos": Vector3(8.8, 3.2, -1.5),  "zone": "warm" },
		{ "pos": Vector3(9.0, 3.2, -9.5),  "zone": "cool_storage" },
		{ "pos": Vector3(11.8, 3.2, 9.0),  "zone": "warm" },
	]
	for fl in fill_lights:
		var fp: Vector3 = fl["pos"]
		var fz: String = str(fl["zone"])
		var omni := OmniLight3D.new()
		omni.position = fp
		omni.light_color = Color(0.86, 0.91, 0.98) if fz == "cool_storage" else Color(1.0, 0.76, 0.34)
		omni.light_energy = 1.25 if fz == "warm" else 1.05
		omni.omni_range = 10.5
		omni.omni_attenuation = 1.35
		omni.shadow_enabled = false
		if fz == "dining":
			omni.add_to_group("dining_hall_lights")
			omni.visible = false
		root.add_child(omni)


func _add_eye_level_note(parent: Node3D, pos: Vector3, rot_deg: Vector3, note_text: String) -> void:
	## Diegetic vintage paper note pinned at Chef's eye level (no interaction popup — read directly in 3D!).
	var holder := Node3D.new()
	holder.name = "EyeLevelNote"
	holder.position = pos
	holder.rotation_degrees = rot_deg
	parent.add_child(holder)

	var mat_paper := _make_mat(Color(0.97, 0.94, 0.84), 0.85, 0.0, true)
	var mat_pin := _make_mat(Color(0.78, 0.16, 0.14), 0.35, 0.25, false)
	_add_visual_box(holder, Vector3.ZERO, Vector3(0.60, 0.46, 0.012), mat_paper)
	_add_visual_cyl(holder, Vector3(0.0, 0.19, 0.012), 0.022, 0.022, 0.018, mat_pin, Vector3(90.0, 0.0, 0.0))

	var lbl := Label3D.new()
	lbl.position = Vector3(0.0, -0.02, 0.011)
	lbl.text = note_text
	lbl.font_size = 20
	lbl.pixel_size = 0.0020
	lbl.width = 250.0
	lbl.modulate = Color(0.14, 0.11, 0.09, 1.0)
	lbl.outline_size = 0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.width = 230.0
	holder.add_child(lbl)


func _add_framed_decal(parent: Node3D, res_path: String, pos: Vector3, rot_deg: Vector3, size_2d: Vector2) -> void:
	## Vintage framed painting/portrait decal loaded dynamically at runtime via _load_texture_safe().
	var holder := Node3D.new()
	holder.name = "FramedPortrait"
	holder.position = pos
	holder.rotation_degrees = rot_deg
	parent.add_child(holder)

	_add_visual_box(holder, Vector3.ZERO, Vector3(size_2d.x + 0.12, size_2d.y + 0.12, 0.06), _mat_wood_dark)
	_add_visual_box(holder, Vector3(0.0, 0.0, 0.012), Vector3(size_2d.x + 0.04, size_2d.y + 0.04, 0.05), _mat_brass)

	var tex := _load_texture_safe(res_path)
	if tex != null:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = size_2d
		mi.mesh = qm
		mi.position = Vector3(0.0, 0.0, 0.042)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.roughness = 0.72
		mi.material_override = mat
		holder.add_child(mi)
	else:
		_add_visual_box(holder, Vector3(0.0, 0.0, 0.036), Vector3(size_2d.x, size_2d.y, 0.02), _mat_wood_honey)


func _build_lowpoly_alley_pot(parent: Node3D, base_pos: Vector3, mat_pot: Material, mat_leaf: Material) -> void:
	## Sculpted low-poly terracotta flowerpot + fanned leaves for North Alley parkour ledges (pot height 0.24m).
	var root := Node3D.new()
	root.position = base_pos
	parent.add_child(root)

	# Single tight BoxShape3D matching ONLY the terracotta pot body (0.24m tall) for clean parkour jumps!
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.28, 0.24, 0.28)
	col.shape = bs
	col.position = Vector3(0.0, 0.12, 0.0)
	sb.add_child(col)
	root.add_child(sb)

	# Faceted inverted-frustum terracotta pot + rim + soil
	var pot := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.17
	pcyl.bottom_radius = 0.11
	pcyl.height = 0.24
	pcyl.radial_segments = 8
	pot.mesh = pcyl
	pot.position = Vector3(0.0, 0.12, 0.0)
	pot.material_override = mat_pot
	root.add_child(pot)

	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.19
	rcyl.bottom_radius = 0.18
	rcyl.height = 0.045
	rcyl.radial_segments = 8
	rim.mesh = rcyl
	rim.position = Vector3(0.0, 0.23, 0.0)
	rim.material_override = mat_pot
	root.add_child(rim)

	var mat_soil := _make_mat(Color(0.22, 0.15, 0.10), 0.95, 0.0, false)
	_add_visual_cyl(root, Vector3(0.0, 0.24, 0.0), 0.15, 0.15, 0.03, mat_soil)

	# Fanned low-poly leaves (visual only — zero invisible collision above pot rim!)
	for i in 6:
		var ang_deg := float(i) * 60.0 + 15.0
		var tilt := 26.0 + float(i % 2) * 14.0
		var h_len := 0.24 + float(i % 3) * 0.06
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 0.24, 0.0)
		pivot.rotation_degrees = Vector3(tilt, ang_deg, 0.0)
		root.add_child(pivot)
		_add_visual_box(pivot, Vector3(0.0, h_len * 0.5, 0.0), Vector3(0.09, h_len, 0.022), mat_leaf)


func _add_parkour_platform(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.add_to_group("no_occlusion_fade")
	sb.position = pos
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	parent.add_child(sb)
	return sb
