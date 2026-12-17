@tool
extends Node3D
class_name KitchenEnvironmentDressing
## Procedural vintage amber-wood kitchen dressing (stove pots, cleaver, hanging pot rack,
## upper cabinets, spice jars, and warm brass pendant spotlights). Visible in Editor & Runtime.

var _mat_dark_wood: StandardMaterial3D
var _mat_warm_wood: StandardMaterial3D
var _mat_honey_wood: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_copper: StandardMaterial3D
var _mat_cast_iron: StandardMaterial3D
var _mat_ceramic: StandardMaterial3D
var _mat_blade: StandardMaterial3D
var _mat_bulb_glow: StandardMaterial3D
var _mat_flame_glow: StandardMaterial3D
var _mat_bread: StandardMaterial3D
var _mat_glass_amber: StandardMaterial3D
var _mat_carpet_red: StandardMaterial3D
var _mat_plant_leaf: StandardMaterial3D
var _mat_tile_cream: StandardMaterial3D
var _mat_linen: StandardMaterial3D


func _ready() -> void:
	_rebuild_dressing()


func _rebuild_dressing() -> void:
	for child in get_children():
		child.queue_free()

	_init_materials()
	_build_pendant_lamps()
	_build_stove_and_cookware()
	_build_sink_details()
	_build_island_details_and_pot_rack()
	_build_upper_cabinets_and_spice_jars()
	_build_wooden_ceiling_beams()
	_build_2x_perimeter_trim()
	_build_2x_wing_decor()
	_build_2x_floor_tiling_and_feature_trim()
	_build_2x_perimeter_lighting()


func _init_materials() -> void:
	_mat_dark_wood = _make_mat(Color(0.22, 0.13, 0.06), 0.78, 0.0)
	_mat_warm_wood = _make_mat(Color(0.45, 0.27, 0.11), 0.65, 0.0)
	_mat_honey_wood = _make_mat(Color(0.68, 0.48, 0.22), 0.58, 0.0)
	_mat_brass = _make_mat(Color(0.88, 0.64, 0.20), 0.28, 0.85)
	_mat_copper = _make_mat(Color(0.82, 0.44, 0.18), 0.30, 0.82)
	_mat_cast_iron = _make_mat(Color(0.11, 0.08, 0.05), 0.72, 0.45)
	_mat_ceramic = _make_mat(Color(0.84, 0.71, 0.45), 0.30, 0.0)
	_mat_blade = _make_mat(Color(0.76, 0.68, 0.52), 0.22, 0.88)
	_mat_bread = _make_mat(Color(0.78, 0.52, 0.20), 0.85, 0.0)

	_mat_bulb_glow = _make_mat(Color(1.0, 0.86, 0.45), 0.2, 0.0)
	_mat_bulb_glow.emission_enabled = true
	_mat_bulb_glow.emission = Color(1.0, 0.78, 0.30)
	_mat_bulb_glow.emission_energy_multiplier = 3.2

	_mat_flame_glow = _make_mat(Color(1.0, 0.55, 0.12), 0.3, 0.0)
	_mat_flame_glow.emission_enabled = true
	_mat_flame_glow.emission = Color(1.0, 0.48, 0.08)
	_mat_flame_glow.emission_energy_multiplier = 2.6

	_mat_glass_amber = _make_mat(Color(0.85, 0.58, 0.18, 0.72), 0.15, 0.1)
	_mat_glass_amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_carpet_red = _make_mat(Color(0.42, 0.12, 0.08), 0.90, 0.0)
	_mat_plant_leaf = _make_mat(Color(0.22, 0.36, 0.16), 0.75, 0.0)
	_mat_tile_cream = _make_mat(Color(0.76, 0.62, 0.38), 0.45, 0.0)
	_mat_linen = _make_mat(Color(0.82, 0.75, 0.60), 0.88, 0.0)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = sz
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = h
	mesh.radial_segments = 14
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_pendant_lamps() -> void:
	var lamps_root := Node3D.new()
	lamps_root.name = "PendantLamps"
	add_child(lamps_root)

	# Focused warm amber pools of light over key kitchen, dining & 2x wing spots
	var lamp_specs := [
		{ "pos": Vector3(-5.0, 2.55, -3.8),  "energy": 3.0, "range": 6.2, "angle": 52.0 }, # Prep Island
		{ "pos": Vector3(-5.0, 2.50, -8.2),  "energy": 2.4, "range": 5.2, "angle": 48.0 }, # Gas Stove
		{ "pos": Vector3(-9.7, 2.55, -3.9),  "energy": 2.1, "range": 5.2, "angle": 50.0 }, # West Counter
		{ "pos": Vector3(5.2, 2.65, -4.4),   "energy": 2.6, "range": 6.8, "angle": 56.0 }, # Dining Table
		{ "pos": Vector3(-13.5, 2.65, -9.8), "energy": 2.4, "range": 6.2, "angle": 55.0 }, # Pantry & Breaker Alcove
		{ "pos": Vector3(13.2, 2.65, -6.5),  "energy": 2.4, "range": 6.4, "angle": 56.0 }, # Extended Dining East
		{ "pos": Vector3(13.8, 2.65, -1.2),  "energy": 2.2, "range": 5.8, "angle": 54.0 }, # Back Service Corridor
		{ "pos": Vector3(11.5, 2.65, 9.5),   "energy": 2.4, "range": 6.8, "angle": 58.0 }, # Extended Living Wing
		{ "pos": Vector3(-13.5, 2.65, 7.5),  "energy": 2.2, "range": 6.2, "angle": 56.0 }, # Extended Utility Wing
	]

	# Faint hallway nightlight kept on during Blackout as a readable residual landmark
	var nightlight := OmniLight3D.new()
	nightlight.name = "HallwayNightLight"
	nightlight.position = Vector3(1.0, 1.4, 1.0)
	nightlight.light_color = Color(0.95, 0.65, 0.25)
	nightlight.light_energy = 0.38
	nightlight.omni_range = 2.6
	nightlight.add_to_group("residual_light_source")
	nightlight.set_meta("keep_on_in_blackout", true)
	nightlight.set_meta("residual_light_radius", 2.0)
	lamps_root.add_child(nightlight)

	for i in lamp_specs.size():
		var spec: Dictionary = lamp_specs[i]
		var p: Vector3 = spec["pos"]
		var holder := Node3D.new()
		holder.name = "PendantLamp_%d" % i
		holder.position = p
		lamps_root.add_child(holder)

		# Suspension cord up to ceiling (y=4.0)
		var cord_len := maxf(4.0 - p.y, 0.4)
		_add_cyl(holder, Vector3(0.0, cord_len * 0.5, 0.0), 0.015, 0.015, cord_len, _mat_cast_iron)
		# Vintage brass dome shade
		_add_cyl(holder, Vector3(0.0, 0.04, 0.0), 0.08, 0.30, 0.20, _mat_brass)
		# Glowing Edison bulb underneath
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.075
		sm.height = 0.14
		bulb.mesh = sm
		bulb.material_override = _mat_bulb_glow
		bulb.position = Vector3(0.0, -0.05, 0.0)
		holder.add_child(bulb)

		# Focused downward spotlight creating dramatic Bendy-style amber pools
		var spot := SpotLight3D.new()
		spot.position = Vector3(0.0, -0.08, 0.0)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		spot.light_color = Color(1.0, 0.72, 0.22)
		spot.light_energy = float(spec["energy"])
		spot.spot_range = float(spec["range"])
		spot.spot_angle = float(spec["angle"])
		spot.spot_attenuation = 1.4
		holder.add_child(spot)


func _build_stove_and_cookware() -> void:
	var stove := Node3D.new()
	stove.name = "StoveCookware"
	add_child(stove)

	# 4 Brass stove knobs on front face of GasStoveBody (-5, 1.05, -8.45)
	for i in 4:
		var kx := -5.48 + float(i) * 0.32
		_add_cyl(stove, Vector3(kx, 1.04, -8.01), 0.04, 0.04, 0.05, _mat_brass, Vector3(90.0, 0.0, 0.0))

	# Cast-iron grates around burners
	for bx in [-5.35, -4.65]:
		_add_box(stove, Vector3(bx, 1.12, -8.45), Vector3(0.42, 0.025, 0.04), _mat_cast_iron)
		_add_box(stove, Vector3(bx, 1.12, -8.45), Vector3(0.04, 0.025, 0.42), _mat_cast_iron)

	# Giant Copper Soup Pot on left burner (-5.35, 1.13, -8.45)
	_add_cyl(stove, Vector3(-5.35, 1.32, -8.45), 0.24, 0.22, 0.36, _mat_copper)
	# Slightly tilted lid + knob
	_add_cyl(stove, Vector3(-5.33, 1.52, -8.45), 0.25, 0.25, 0.03, _mat_brass, Vector3(0.0, 0.0, -7.0))
	_add_cyl(stove, Vector3(-5.33, 1.56, -8.45), 0.04, 0.025, 0.06, _mat_cast_iron)
	# Pot side handles
	_add_box(stove, Vector3(-5.61, 1.40, -8.45), Vector3(0.08, 0.03, 0.12), _mat_brass)
	_add_box(stove, Vector3(-5.09, 1.40, -8.45), Vector3(0.08, 0.03, 0.12), _mat_brass)
	# Subtle amber burner glow under pot
	_add_cyl(stove, Vector3(-5.35, 1.125, -8.45), 0.15, 0.15, 0.02, _mat_flame_glow)
	var flame_light := OmniLight3D.new()
	flame_light.position = Vector3(-5.35, 1.20, -8.35)
	flame_light.light_color = Color(1.0, 0.50, 0.12)
	flame_light.light_energy = 0.65
	flame_light.omni_range = 2.4
	flame_light.add_to_group("residual_light_source")
	flame_light.set_meta("keep_on_in_blackout", true)
	flame_light.set_meta("residual_light_radius", 2.3)
	stove.add_child(flame_light)

	# Heavy Cast-Iron Skillet on right burner (-4.65, 1.13, -8.45)
	_add_cyl(stove, Vector3(-4.65, 1.17, -8.45), 0.22, 0.19, 0.08, _mat_cast_iron)
	_add_box(stove, Vector3(-4.65, 1.20, -8.12), Vector3(0.055, 0.025, 0.36), _mat_cast_iron, Vector3(-8.0, 0.0, 0.0))


func _build_sink_details() -> void:
	var sink := Node3D.new()
	sink.name = "SinkDetails"
	add_child(sink)

	# Gooseneck faucet spout extending over basin (-2.6, 1.03, -8.45)
	_add_box(sink, Vector3(-2.6, 1.46, -8.68), Vector3(0.05, 0.05, 0.28), _mat_brass)
	_add_cyl(sink, Vector3(-2.6, 1.39, -8.56), 0.025, 0.03, 0.12, _mat_brass)
	# Hot & cold brass tap handles
	_add_cyl(sink, Vector3(-2.82, 1.10, -8.78), 0.04, 0.03, 0.09, _mat_brass)
	_add_cyl(sink, Vector3(-2.38, 1.10, -8.78), 0.04, 0.03, 0.09, _mat_brass)

	# Stack of vintage ceramic plates beside sink (-3.55, 1.0, -8.42)
	for i in 5:
		_add_cyl(sink, Vector3(-3.55, 1.02 + float(i) * 0.032, -8.42), 0.19, 0.14, 0.026, _mat_ceramic)

	# Wooden knife block near counter right (-1.85, 1.0, -8.55)
	_add_box(sink, Vector3(-1.85, 1.14, -8.55), Vector3(0.18, 0.28, 0.24), _mat_warm_wood, Vector3(-14.0, 0.0, 0.0))


func _build_island_details_and_pot_rack() -> void:
	var island := Node3D.new()
	island.name = "IslandDetails"
	add_child(island)

	# Chef's Giant Cleaver embedded dramatically into PrepIslandBoard (-5.45, 1.06, -3.8)
	_add_box(island, Vector3(-5.48, 1.19, -3.85), Vector3(0.015, 0.24, 0.36), _mat_blade, Vector3(0.0, 12.0, -10.0))
	_add_cyl(island, Vector3(-5.52, 1.30, -3.60), 0.026, 0.026, 0.22, _mat_dark_wood, Vector3(82.0, 12.0, 0.0))

	# Wooden rolling pin & rustic baguette bread on island
	_add_cyl(island, Vector3(-5.90, 1.045, -3.55), 0.042, 0.042, 0.44, _mat_honey_wood, Vector3(0.0, 22.0, 90.0))
	_add_cyl(island, Vector3(-4.25, 1.06, -4.12), 0.08, 0.08, 0.56, _mat_bread, Vector3(0.0, -18.0, 90.0))

	# Overhead Brass Hanging Pot Rack suspended above Prep Island (y = 2.45)
	var rack_y := 2.45
	_add_box(island, Vector3(-5.0, rack_y, -3.8), Vector3(2.2, 0.06, 0.85), _mat_cast_iron)
	# 4 suspension chains up to ceiling
	for cx in [-6.0, -4.0]:
		for cz in [-4.15, -3.45]:
			_add_cyl(island, Vector3(cx, rack_y + 0.78, cz), 0.016, 0.016, 1.56, _mat_brass)

	# Hanging copper pans & ladles dangling from the rack (looks massive from mouse POV!)
	var pan_xs := [-5.75, -5.25, -4.75, -4.25]
	for idx in pan_xs.size():
		var px: float = pan_xs[idx]
		var pz: float = -3.48 if idx % 2 == 0 else -4.12
		# Hook + pan handle + vertical hanging pan disc
		_add_cyl(island, Vector3(px, rack_y - 0.16, pz), 0.014, 0.014, 0.30, _mat_brass)
		var pan_r := 0.16 + float(idx % 2) * 0.04
		_add_cyl(island, Vector3(px, rack_y - 0.40, pz), pan_r, pan_r, 0.05, _mat_copper if idx % 2 == 0 else _mat_cast_iron, Vector3(90.0, 0.0, 0.0))


func _build_upper_cabinets_and_spice_jars() -> void:
	var cab := Node3D.new()
	cab.name = "UpperCabinetsAndSpices"
	add_child(cab)

	# Upper wooden wall cabinets along North wall (left & right of range hood)
	for cx in [-7.4, -2.5]:
		_add_box(cab, Vector3(cx, 2.55, -8.72), Vector3(2.1, 0.95, 0.48), _mat_warm_wood)
		# Cabinet door trim + brass knobs
		_add_box(cab, Vector3(cx - 0.52, 2.55, -8.46), Vector3(0.92, 0.82, 0.04), _mat_honey_wood)
		_add_box(cab, Vector3(cx + 0.52, 2.55, -8.46), Vector3(0.92, 0.82, 0.04), _mat_honey_wood)
		_add_cyl(cab, Vector3(cx - 0.12, 2.40, -8.42), 0.025, 0.025, 0.05, _mat_brass, Vector3(90.0, 0.0, 0.0))
		_add_cyl(cab, Vector3(cx + 0.12, 2.40, -8.42), 0.025, 0.025, 0.05, _mat_brass, Vector3(90.0, 0.0, 0.0))

	# Wooden Spice Rack + glowing amber glass spice jars on West wall above counter
	_add_box(cab, Vector3(-10.82, 1.75, -3.9), Vector3(0.32, 0.06, 3.2), _mat_warm_wood)
	for j in 8:
		var jz := -5.2 + float(j) * 0.37
		_add_cyl(cab, Vector3(-10.78, 1.90, jz), 0.065, 0.075, 0.22, _mat_glass_amber)
		_add_cyl(cab, Vector3(-10.78, 2.02, jz), 0.058, 0.058, 0.04, _mat_dark_wood)

	# (2x perimeter wainscoting is built cleanly in _build_2x_perimeter_trim())


func _build_wooden_ceiling_beams() -> void:
	var beams := Node3D.new()
	beams.name = "CeilingBeams"
	add_child(beams)

	# Heavy vintage oak rafters overhead across the full 32m x 25m 2x map
	for bz in [-10.5, -7.5, -4.2, -0.8, 3.0, 6.8, 10.5]:
		_add_box(beams, Vector3(0.0, 3.88, bz), Vector3(31.8, 0.22, 0.26), _mat_dark_wood)


func _add_solid_box(body: StaticBody3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	col.shape = box
	col.position = pos
	body.add_child(col)
	_add_box(body, pos, sz, mat)


func _add_solid_cyl(body: StaticBody3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material) -> void:
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(r_top, r_bot)
	cyl.height = h
	col.shape = cyl
	col.position = pos
	body.add_child(col)
	_add_cyl(body, pos, r_top, r_bot, h, mat)


func _build_2x_perimeter_trim() -> void:
	var trim := Node3D.new()
	trim.name = "PerimeterTrim2x"
	add_child(trim)

	# Baseboards & wainscoting along all 4 outer walls (X = +-15.96, Z = +-12.46)
	_add_box(trim, Vector3(0.0, 0.10, -12.46), Vector3(31.8, 0.20, 0.06), _mat_dark_wood)
	_add_box(trim, Vector3(0.0, 0.10, 12.46), Vector3(31.8, 0.20, 0.06), _mat_dark_wood)
	_add_box(trim, Vector3(-15.96, 0.10, 0.0), Vector3(0.06, 0.20, 24.8), _mat_dark_wood)
	_add_box(trim, Vector3(15.96, 0.10, 0.0), Vector3(0.06, 0.20, 24.8), _mat_dark_wood)

	# Wainscoting lower wall panels
	_add_box(trim, Vector3(0.0, 0.58, -12.47), Vector3(31.8, 0.78, 0.04), _mat_warm_wood)
	_add_box(trim, Vector3(0.0, 0.58, 12.47), Vector3(31.8, 0.78, 0.04), _mat_warm_wood)
	_add_box(trim, Vector3(-15.97, 0.58, 0.0), Vector3(0.04, 0.78, 24.8), _mat_warm_wood)
	_add_box(trim, Vector3(15.97, 0.58, 0.0), Vector3(0.04, 0.78, 24.8), _mat_warm_wood)

	# Kitchen & Pantry backsplash tiles along North-West & West walls
	_add_box(trim, Vector3(-7.6, 1.48, -12.46), Vector3(16.4, 0.90, 0.04), _mat_tile_cream)
	_add_box(trim, Vector3(-15.96, 1.48, -6.5), Vector3(0.04, 0.90, 11.6), _mat_tile_cream)


func _build_2x_wing_decor() -> void:
	var decor := Node3D.new()
	decor.name = "WingDecor2x"
	add_child(decor)

	var solid := StaticBody3D.new()
	solid.name = "WingDecorSolidBody"
	solid.collision_layer = 1
	solid.collision_mask = 0
	solid.add_to_group("nav_walkable")
	decor.add_child(solid)

	# --- 1. NW PANTRY & KITCHEN PERIMETER (away from BreakerStandPoint (-13.2,-10.85) & Tunnel (-15.2,-4.5)) ---
	# Multi-tier Pantry Shelf at West Wall (x = -15.50, z = -6.2)
	_add_solid_box(solid, Vector3(-15.50, 1.00, -6.20), Vector3(0.85, 2.00, 1.50), _mat_warm_wood)
	_add_box(decor, Vector3(-15.42, 0.52, -6.50), Vector3(0.45, 0.34, 0.42), _mat_linen) # Flour sack
	_add_box(decor, Vector3(-15.42, 0.52, -5.85), Vector3(0.42, 0.30, 0.40), _mat_linen)
	_add_cyl(decor, Vector3(-15.40, 1.24, -6.55), 0.16, 0.16, 0.38, _mat_dark_wood) # Oil barrel
	_add_cyl(decor, Vector3(-15.40, 1.24, -5.90), 0.12, 0.12, 0.32, _mat_glass_amber) # Amber jar
	_add_cyl(decor, Vector3(-15.40, 2.14, -6.20), 0.11, 0.11, 0.24, _mat_copper) # Tin canister

	# Side prep cart along North Wall (-6.0, -12.02)
	_add_solid_box(solid, Vector3(-6.00, 0.44, -12.02), Vector3(1.60, 0.88, 0.76), _mat_warm_wood)
	_add_box(decor, Vector3(-6.20, 0.94, -12.02), Vector3(0.42, 0.08, 0.34), _mat_honey_wood) # Cutting board
	_add_cyl(decor, Vector3(-5.55, 0.96, -12.00), 0.12, 0.10, 0.16, _mat_ceramic) # Mixing bowl

	# Wall Utensil Rack on North Kitchen Wall (visual-only)
	_add_box(decor, Vector3(-3.20, 2.05, -12.42), Vector3(2.20, 0.08, 0.06), _mat_brass)
	for ux in [-3.9, -3.4, -2.9, -2.4]:
		_add_cyl(decor, Vector3(ux, 1.92, -12.38), 0.015, 0.015, 0.24, _mat_cast_iron)
		_add_cyl(decor, Vector3(ux, 1.72, -12.38), 0.14, 0.14, 0.04, _mat_copper, Vector3(90.0, 0.0, 0.0))

	# Metal trash bin & mop bucket in far NW corner (-15.55, -12.0) — solid Layer 1
	_add_solid_cyl(solid, Vector3(-15.55, 0.32, -12.00), 0.24, 0.20, 0.64, _mat_blade)
	_add_solid_cyl(solid, Vector3(-14.95, 0.18, -12.05), 0.18, 0.15, 0.36, _mat_brass)

	# --- 2. NE DINING WING ---
	# Tall China Hutch / Sideboard along North-East Wall (8.5, -12.02)
	_add_solid_box(solid, Vector3(8.50, 1.10, -12.02), Vector3(3.20, 2.20, 0.85), _mat_dark_wood)
	# Tea set, plate stacks & wine bottles on hutch ledge (decor)
	_add_cyl(decor, Vector3(7.50, 2.28, -11.95), 0.16, 0.16, 0.14, _mat_ceramic)
	_add_cyl(decor, Vector3(8.10, 2.34, -11.95), 0.06, 0.06, 0.28, _mat_glass_amber)
	_add_cyl(decor, Vector3(8.45, 2.34, -11.95), 0.06, 0.06, 0.28, _mat_glass_amber)
	_add_cyl(decor, Vector3(9.35, 2.29, -11.95), 0.11, 0.11, 0.18, _mat_brass) # Small table lamp base

	# Grandfather clock in far NE corner (15.45, -11.95)
	_add_solid_box(solid, Vector3(15.45, 1.20, -11.95), Vector3(0.76, 2.40, 0.76), _mat_dark_wood)
	_add_cyl(decor, Vector3(15.05, 1.85, -11.95), 0.22, 0.22, 0.04, _mat_ceramic, Vector3(0.0, 0.0, 90.0))

	# Framed culinary wall art along North & East Dining walls (visual-only)
	for fx in [4.2, 12.2]:
		_add_box(decor, Vector3(fx, 2.15, -12.44), Vector3(1.25, 0.90, 0.05), _mat_brass)
		_add_box(decor, Vector3(fx, 2.15, -12.41), Vector3(1.05, 0.70, 0.04), _mat_honey_wood)
	_add_box(decor, Vector3(15.94, 2.15, -8.8), Vector3(0.05, 0.95, 1.35), _mat_brass)
	_add_box(decor, Vector3(15.91, 2.15, -8.8), Vector3(0.04, 0.75, 1.15), _mat_honey_wood)

	# Warm Dining Runner Rug
	_add_box(decor, Vector3(9.5, 0.008, -7.0), Vector3(5.0, 0.015, 2.2), _mat_carpet_red)

	# --- 3. SE LIVING WING ---
	# Tall Wall Bookshelf along South Wall (6.5, 12.02)
	_add_solid_box(solid, Vector3(6.50, 1.10, 12.02), Vector3(3.00, 2.20, 0.85), _mat_dark_wood)
	for bi in range(8):
		var bx := 5.3 + float(bi) * 0.34
		var bmat := _mat_carpet_red if bi % 3 == 0 else (_mat_honey_wood if bi % 2 == 0 else _mat_brass)
		_add_box(decor, Vector3(bx, 1.45, 11.75), Vector3(0.14, 0.32, 0.24), bmat)
		_add_box(decor, Vector3(bx, 0.85, 11.75), Vector3(0.14, 0.30, 0.24), _mat_warm_wood)

	# Vintage Gramophone / Radio stand along East Wall (15.45, 6.2)
	_add_solid_box(solid, Vector3(15.45, 0.45, 6.20), Vector3(0.85, 0.90, 1.10), _mat_warm_wood)
	_add_box(decor, Vector3(15.42, 1.02, 6.20), Vector3(0.42, 0.22, 0.42), _mat_dark_wood)
	_add_cyl(decor, Vector3(15.32, 1.24, 6.20), 0.22, 0.06, 0.26, _mat_brass, Vector3(0.0, 0.0, 40.0))

	# Standing Amber Floor Lamp in SE corner (15.35, 11.85) + Potted Plants — solid Layer 1 bases
	_add_solid_cyl(solid, Vector3(15.35, 0.06, 11.85), 0.22, 0.26, 0.12, _mat_brass)
	_add_solid_cyl(solid, Vector3(15.35, 1.00, 11.85), 0.04, 0.04, 1.80, _mat_brass)
	_add_cyl(decor, Vector3(15.35, 1.98, 11.85), 0.28, 0.36, 0.38, _mat_bulb_glow)
	for ppos in [Vector3(15.35, 0.0, 3.20), Vector3(-1.20, 0.0, 11.95)]:
		_add_solid_cyl(solid, ppos + Vector3(0.0, 0.25, 0.0), 0.26, 0.20, 0.50, _mat_ceramic)
		_add_solid_cyl(solid, ppos + Vector3(0.0, 0.72, 0.0), 0.12, 0.34, 0.58, _mat_plant_leaf)

	# Expanded Living Rug
	_add_box(decor, Vector3(11.8, 0.008, 9.8), Vector3(5.4, 0.015, 2.3), _mat_carpet_red)

	# --- 4. SW BATHROOM & BACK CORRIDOR ---
	# Overhead copper pipes running along West & South Bathroom walls (visual-only)
	_add_cyl(decor, Vector3(-15.86, 3.25, 6.50), 0.045, 0.045, 11.2, _mat_copper, Vector3(90.0, 0.0, 0.0))
	_add_cyl(decor, Vector3(-9.00, 3.25, 12.36), 0.045, 0.045, 13.6, _mat_copper, Vector3(0.0, 0.0, 90.0))

	# Laundry hamper & towel/detergent shelf along West Bathroom Wall (-15.50, 11.2)
	_add_solid_box(solid, Vector3(-15.50, 0.55, 11.20), Vector3(0.85, 1.10, 1.50), _mat_warm_wood)
	_add_box(decor, Vector3(-15.42, 1.18, 10.90), Vector3(0.45, 0.14, 0.55), _mat_linen)
	_add_cyl(decor, Vector3(-15.42, 1.24, 11.55), 0.10, 0.10, 0.28, _mat_ceramic)
	_add_cyl(decor, Vector3(-15.88, 1.55, 7.60), 0.025, 0.025, 1.20, _mat_brass, Vector3(90.0, 0.0, 0.0)) # Towel bar

	# Neatly stacked logistics crates against East Wall near StashZone (clear of StashZone (14.2,-1.5) & Wire (14.7,-1.2))
	_add_solid_box(solid, Vector3(15.45, 0.45, -3.50), Vector3(0.85, 0.90, 1.10), _mat_honey_wood)
	_add_solid_box(solid, Vector3(15.45, 1.12, -3.55), Vector3(0.55, 0.44, 0.65), _mat_warm_wood)


func _build_2x_floor_tiling_and_feature_trim() -> void:
	var root := Node3D.new()
	root.name = "FloorTilingAndFeatureTrim2x"
	add_child(root)

	# 1. Feature Back-Wall Architectural Trim (thin visual panels <= 0.04m thick, exempt from solid collider audit)
	# KitchenNorthBackWall (-5.10, z=-9.12, width=7.30): South backsplash + North corridor wainscoting
	_add_box(root, Vector3(-5.10, 1.48, -8.98), Vector3(7.15, 0.90, 0.03), _mat_tile_cream)
	_add_box(root, Vector3(-5.10, 3.88, -8.98), Vector3(7.25, 0.14, 0.04), _mat_dark_wood)
	_add_box(root, Vector3(-5.10, 0.10, -9.26), Vector3(7.25, 0.20, 0.03), _mat_dark_wood)
	_add_box(root, Vector3(-5.10, 0.58, -9.26), Vector3(7.25, 0.76, 0.025), _mat_warm_wood)
	_add_box(root, Vector3(-5.10, 2.10, -9.26), Vector3(1.50, 0.85, 0.03), _mat_brass)
	_add_box(root, Vector3(-5.10, 2.10, -9.27), Vector3(1.26, 0.64, 0.025), _mat_honey_wood)

	# KitchenWestBackWall (x=-11.12, z=-3.90, len=4.40)
	_add_box(root, Vector3(-11.26, 0.10, -3.90), Vector3(0.03, 0.20, 4.35), _mat_dark_wood)
	_add_box(root, Vector3(-11.26, 0.58, -3.90), Vector3(0.025, 0.76, 4.35), _mat_warm_wood)
	_add_box(root, Vector3(-10.98, 1.48, -3.90), Vector3(0.025, 0.85, 4.25), _mat_tile_cream)

	# DiningEastBackWall (x=11.02, z=-4.40, len=3.90)
	_add_box(root, Vector3(11.16, 0.10, -4.40), Vector3(0.03, 0.20, 3.85), _mat_dark_wood)
	_add_box(root, Vector3(11.16, 0.58, -4.40), Vector3(0.025, 0.76, 3.85), _mat_warm_wood)

	# LivingBookcaseBackWall (x=11.12, z=4.80, len=6.40)
	_add_box(root, Vector3(11.26, 0.10, 4.80), Vector3(0.03, 0.20, 6.35), _mat_dark_wood)
	_add_box(root, Vector3(11.26, 0.58, 4.80), Vector3(0.025, 0.76, 6.35), _mat_warm_wood)

	# BathroomVanityBackWall (x=-11.12, z=3.40, len=2.50)
	_add_box(root, Vector3(-11.26, 0.10, 3.40), Vector3(0.03, 0.20, 2.45), _mat_dark_wood)
	_add_box(root, Vector3(-11.26, 1.45, 3.40), Vector3(0.025, 0.90, 2.40), _mat_tile_cream)

	# 2. Full 2x Floor Covering (visual-only thin tiles at y=0.002..0.004, below rugs at y=0.008)
	# Expanded Kitchen Checkered Dark Tiles covering NW/N/W Kitchen wings (x in -15.5..0.5, z in -11.5..0.5)
	for ix in range(-15, 1):
		for iz in range(-11, 1):
			if ix >= -9 and iz >= -8:
				continue # Original 1x Kitchen already has KTile_1..60
			if (ix + iz) % 2 == 0:
				_add_box(root, Vector3(float(ix) - 0.5, 0.004, float(iz) - 0.5), Vector3(0.96, 0.004, 0.96), _mat_cast_iron)

	# Expanded Dining & Living Warm Oak Floor Panels (east wing x in 1..16, z in -12.4..12.4)
	_add_box(root, Vector3(8.5, 0.002, -5.75), Vector3(14.8, 0.003, 13.3), _mat_honey_wood)
	_add_box(root, Vector3(8.5, 0.002, 6.75), Vector3(14.8, 0.003, 11.3), _mat_warm_wood)

	# Expanded Bathroom & Utility Wing Cream Ceramic Tiles (x in -15.5..-11.5, z in 1.5..11.5)
	for bx in range(-15, -10):
		for bz in range(2, 12):
			if (bx + bz) % 2 == 0:
				_add_box(root, Vector3(float(bx) - 0.5, 0.004, float(bz) - 0.5), Vector3(0.94, 0.004, 0.94), _mat_tile_cream)


func _build_2x_perimeter_lighting() -> void:
	var lights_root := Node3D.new()
	lights_root.name = "PerimeterLights2x"
	add_child(lights_root)

	# Warm amber wall sconces & corner lamps lighting all 4 expanded perimeter wings (all turn off in Blackout)
	var light_specs := [
		{ "name": "Sconce_NW_Pantry",    "pos": Vector3(-15.65, 2.45, -6.20), "energy": 1.65, "range": 6.5 },
		{ "name": "Sconce_N_Kitchen",    "pos": Vector3(-5.80, 2.45, -12.15), "energy": 1.55, "range": 6.5 },
		{ "name": "Lamp_NE_ChinaHutch",  "pos": Vector3(9.35, 2.55, -11.75),  "energy": 1.75, "range": 7.0 },
		{ "name": "Sconce_NE_Corner",    "pos": Vector3(15.65, 2.45, -9.20),  "energy": 1.55, "range": 6.5 },
		{ "name": "Lamp_SE_FloorLamp",   "pos": Vector3(15.10, 2.15, 11.60),  "energy": 1.85, "range": 7.2 },
		{ "name": "Sconce_S_Bookshelf",  "pos": Vector3(6.50, 2.45, 12.15),   "energy": 1.60, "range": 6.8 },
		{ "name": "Sconce_SW_Utility",   "pos": Vector3(-15.65, 2.45, 10.60), "energy": 1.60, "range": 6.5 },
		{ "name": "Sconce_S_Bathroom",   "pos": Vector3(-8.50, 2.45, 12.15),  "energy": 1.55, "range": 6.5 },
	]
	for sp in light_specs:
		var omni := OmniLight3D.new()
		omni.name = sp["name"]
		omni.position = sp["pos"]
		omni.light_color = Color(1.0, 0.74, 0.34)
		omni.light_energy = sp["energy"]
		omni.omni_range = sp["range"]
		omni.omni_attenuation = 1.6
		omni.shadow_enabled = false
		lights_root.add_child(omni)

		# Small glowing brass sconce bulb fixture
		_add_cyl(lights_root, sp["pos"] - Vector3(0.0, 0.08, 0.0), 0.07, 0.05, 0.14, _mat_bulb_glow)
