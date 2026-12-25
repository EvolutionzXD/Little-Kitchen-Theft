extends Node3D
class_name LevelExpansionBuilder
## Builds the 3-Tier Map Expansion (MouseHoleTunnels, Deep L-Hide baffles, Tabletop distraction props,
## High-Altitude Parkour walkways, SurfaceZones, AmbientNoiseZone) plus Phase 2-4 interactables.

@export var random_cheese_spawn_count: int = 7
@export var poison_cheese_min_annoyance: int = 5
@export var poison_cheese_chance: float = 0.40

const MIN_KEY_CHEESE_SEPARATION_XZ: float = 1.85

const RANDOM_CHEESE_SPAWN_POOL: Array[Dictionary] = [
	{ "label": "Bếp Nướng Bắc",         "pos": Vector3(4.20, 1.05, -5.85) },
	{ "label": "Bồn Rửa Bếp",           "pos": Vector3(7.35, 1.05, -5.85) },
	{ "label": "Đảo Bếp Tây",           "pos": Vector3(8.55, 1.05, -0.45) },
	{ "label": "Quầy Chuẩn Bị Đông",    "pos": Vector3(15.20, 1.05, -0.60) },
	{ "label": "Kệ Kho Tây",            "pos": Vector3(6.75, 1.12, -11.95) },
	{ "label": "Kệ Kho Đông",           "pos": Vector3(15.35, 1.14, -7.85) },
	{ "label": "Quầy Order Giữa",       "pos": Vector3(0.80, 1.05, 0.45) },
	{ "label": "Quầy Order Nam",        "pos": Vector3(0.80, 1.05, 2.45) },
	{ "label": "Trạm Nước Góc Tây-Nam", "pos": Vector3(-14.80, 1.05, 11.40) },
	{ "label": "Băng Ghế Tây Bắc",      "pos": Vector3(-15.25, 0.62, -3.40) },
	{ "label": "Băng Ghế Tây Nam",      "pos": Vector3(-15.25, 0.62, 3.50) },
	{ "label": "Bàn Ăn Bắc Tây",        "pos": Vector3(-12.20, 0.88, -9.60) },
	{ "label": "Bàn Ăn Bắc Đông",       "pos": Vector3(-7.00, 0.88, -5.20) },
	{ "label": "Bàn Ăn Nam Tây",        "pos": Vector3(-12.20, 0.88, 9.80) },
	{ "label": "Bàn Ăn Nam Đông",       "pos": Vector3(-7.45, 0.88, 5.80) },
	{ "label": "Bàn Quản Lý (Trái)",    "pos": Vector3(10.85, 1.10, 10.25) },
	{ "label": "Quầy Cà Phê Nhân Viên", "pos": Vector3(15.20, 1.05, 7.95) },
	{ "label": "Bồn Rửa WC Đông",       "pos": Vector3(8.02, 1.05, 8.85) },
]

static var _last_cheese_labels: Array[String] = []

const OUTER_EXIT_SPAWN_POOL: Array[Dictionary] = [
	{
		"id": "east_back_door",
		"exit_name": "Vỉa hè phố đêm ngoài Cửa Hậu",
		"exit_pos": Vector3(17.50, 0.25, 0.80),
		"stash_pos": Vector3(14.35, 0.25, 4.75),
		"light_offset": Vector3(0.0, 0.35, 0.0),
	},
]

var _random_cheeses_root: Node3D = null
var _cheese_respawn_queued: bool = false
var _stash_zone: StashZone = null
var _back_exit: EscapeZone = null
var _back_exit_light: OmniLight3D = null
var active_exit_id: String = ""
var _mat_wood_dark: StandardMaterial3D
var _mat_wood_warm: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_copper: StandardMaterial3D
var _mat_carpet: StandardMaterial3D
var _mat_creak: StandardMaterial3D
var _mat_puddle: StandardMaterial3D


func _ready() -> void:
	_init_materials()
	_build_restaurant_gameplay_props()
	randomize_exit_and_stash_location()
	respawn_random_cheeses()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_run_reset_cheeses):
		gm.run_reset.connect(_on_run_reset_cheeses)


func _build_restaurant_gameplay_props() -> void:
	# 1. Boiling Pot AmbientNoiseZone at Kitchen Stove (5.15, 1.0, -6.15)
	var boiling := AmbientNoiseZone.new()
	boiling.name = "Ambient_BoilingPot"
	boiling.zone_name = "Nồi nước sôi (Giảm 50% tiếng ồn)"
	boiling.masking_radius = 3.0
	boiling.noise_mask_multiplier = 0.50
	boiling.position = Vector3(5.15, 1.0, -6.15)
	add_child(boiling)

	# 2. Kitchen Timers for tactical Chef distractions
	var timers_root := Node3D.new()
	timers_root.name = "KitchenTimers"
	add_child(timers_root)
	for sp in [
		{ "name": "Timer_KitchenEast", "label": "Đồng hồ Quầy Bếp Đông", "pos": Vector3(15.20, 1.01, -2.50) },
		{ "name": "Timer_DrinkStation", "label": "Đồng hồ Trạm Nước", "pos": Vector3(-14.80, 1.04, 11.05) },
	]:
		var t := KitchenTimer.new()
		t.name = sp["name"]
		t.timer_name = sp["label"]
		t.position = sp["pos"]
		timers_root.add_child(t)
	call_deferred("_snap_timers_to_surfaces")

	# 3. StashZone in Employee Break Area / Back Service Corridor (East Exit)
	var stash := StashZone.new()
	stash.name = "RoyalCheeseStashZone"
	stash.position = Vector3(14.35, 0.25, 4.75)
	add_child(stash)
	_stash_zone = stash

	# 4. Diegetic 3D World Notes (pinned on walls / placed on tables — read directly by looking!)
	var notes_root := Node3D.new()
	notes_root.name = "WorldNotes"
	add_child(notes_root)
	for ns in [
		{
			"name": "Note_JanitorParkour",
			"id": "note_janitor_parkour",
			"title": "Ghi Chú Tạp Vụ",
			"pos": Vector3(-2.1, 0.92, -9.63),
			"mode": NoteItem.PlacementMode.ON_WALL,
			"yaw": 180.0,
			"body": "Cửa phụ lại kẹt ổ khóa...\nThợ bảo trì quên lắp lưới\nphía trên kệ cao góc phòng.",
		},
		{
			"name": "Note_KitchenSafeHint",
			"id": "note_foyer_guide",
			"title": "Phiếu Nhập Hàng",
			"pos": Vector3(8.95, 1.01, -0.78),
			"mode": NoteItem.PlacementMode.ON_TABLE,
			"yaw": -12.0,
			"body": "Lô Phô Mai Hoàng Gia tối nay\nSếp đã cất kỹ bên trong\nVăn Phòng Quản Lý rồi.",
		},
		{
			"name": "Note_StorageBreaker",
			"id": "note_storage_breaker",
			"title": "Biên Bản Điện",
			"pos": Vector3(12.35, 1.05, -12.40),
			"mode": NoteItem.PlacementMode.ON_WALL,
			"yaw": 0.0,
			"body": "Tủ điện tổng cấp nguồn cho\ntoàn bộ mạng WiFi & thiết bị\ntrong quán. Khóa kỹ sau ca!",
		},
		{
			"name": "Note_OfficeKeyHint",
			"id": "note_office_key",
			"title": "Giấy Nhắc Sếp",
			"pos": Vector3(12.85, 1.08, 10.55),
			"mode": NoteItem.PlacementMode.ON_TABLE,
			"yaw": 18.0,
			"body": "Hôm nay mạng chập chờn quá!\nTờ hướng dẫn két sắt mình\nlỡ vo tròn ném đâu ngoài\nsảnh ăn mất rồi...",
		},
	]:
		var note := NoteItem.new()
		note.name = ns["name"]
		note.note_id = ns["id"]
		note.note_title = ns["title"]
		note.note_body = ns["body"]
		note.placement_mode = int(ns["mode"]) as NoteItem.PlacementMode
		note.wall_yaw_deg = float(ns["yaw"])
		note.position = ns["pos"]
		notes_root.add_child(note)

	# 5. Escape Exits (Back Service Corridor East Door + High Kitchen Vent)
	var exits_root := Node3D.new()
	exits_root.name = "EscapeExits"
	add_child(exits_root)

	var back_exit := EscapeZone.new()
	back_exit.name = "Escape_BackDoor"
	back_exit.exit_type = EscapeZone.ExitType.BACK_DOOR_FLOOR
	back_exit.exit_name = "Cửa Hậu Hành Lang Đông (Khóa — Phá bằng Gas / PC Sếp / Robot)"
	back_exit.is_unlocked = false
	back_exit.position = Vector3(15.72, 0.25, 4.75)
	exits_root.add_child(back_exit)
	_back_exit = back_exit

	var crack_light := OmniLight3D.new()
	crack_light.name = "BackDoorCrackLight"
	crack_light.position = Vector3(-0.15, 0.0, 0.0)
	crack_light.light_color = Color(0.95, 0.78, 0.42)
	crack_light.light_energy = 0.55
	crack_light.omni_range = 2.4
	crack_light.add_to_group("residual_light_source")
	crack_light.set_meta("keep_on_in_blackout", true)
	crack_light.set_meta("residual_light_radius", 2.0)
	back_exit.add_child(crack_light)
	_back_exit_light = crack_light

	# Legacy Exit 2 (Escape_HighVent above Kitchen Fridge) REMOVED per design — East Back Door is the sole restaurant exit!

	# 6. Mouse Hole Tunnels connecting Dining <-> Kitchen <-> Storage <-> Office!
	var tunnels_root := Node3D.new()
	tunnels_root.name = "MouseHoleTunnels"
	add_child(tunnels_root)

	var t_dk := MouseHoleTunnel.new()
	t_dk.name = "Tunnel_Foyer_Kitchen"
	t_dk.tunnel_id = "foyer_kitchen"
	t_dk.display_name = "Hầm chuột (Sảnh <-> Bếp chính)"
	t_dk.waypoints = PackedVector3Array([
		Vector3(1.15, 0.0, 0.5),
		Vector3(2.85, 0.0, 0.5),
	])
	t_dk.build_physical_enclosure = true
	tunnels_root.add_child(t_dk)

	var t_ko := MouseHoleTunnel.new()
	t_ko.name = "Tunnel_Restroom_Office"
	t_ko.tunnel_id = "restroom_office"
	t_ko.display_name = "Hầm chuột (Nhà vệ sinh <-> Văn phòng Sếp)"
	t_ko.waypoints = PackedVector3Array([
		Vector3(7.75, 0.0, 7.0),
		Vector3(9.25, 0.0, 7.0),
	])
	t_ko.build_physical_enclosure = true
	tunnels_root.add_child(t_ko)


func _build_high_vent_and_access_routes(exits_root: Node3D) -> void:
	# 1. Visual metallic/brass vent frame on East Wall above Fridge (X=15.92, Y=2.50, Z=-4.20)
	var vent_frame := Node3D.new()
	vent_frame.name = "HighVentFrame"
	vent_frame.position = Vector3(15.92, 2.50, -4.20)
	exits_root.add_child(vent_frame)

	var frame_mesh := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.14, 0.56, 0.68)
	frame_mesh.mesh = fm
	frame_mesh.material_override = _mat_brass
	vent_frame.add_child(frame_mesh)

	var duct_dark := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.16, 0.42, 0.52)
	duct_dark.mesh = dm
	duct_dark.material_override = _mat_wood_dark
	vent_frame.add_child(duct_dark)

	var vent_glow := OmniLight3D.new()
	vent_glow.name = "HighVentGlow"
	vent_glow.position = Vector3(-0.35, 0.05, 0.0)
	vent_glow.light_color = Color(0.55, 0.92, 0.72)
	vent_glow.light_energy = 0.75
	vent_glow.omni_range = 3.2
	vent_glow.add_to_group("residual_light_source")
	vent_glow.set_meta("keep_on_in_blackout", true)
	vent_glow.set_meta("residual_light_radius", 2.2)
	vent_frame.add_child(vent_glow)

	# 2. High Vent EscapeZone + Chewable mesh gate tucked flush inside HighVentFrame on East Wall (y = 2.50m)
	var vent_exit := EscapeZone.new()
	vent_exit.name = "Escape_HighVent"
	vent_exit.exit_type = EscapeZone.ExitType.HIGH_VENT_SECRET
	vent_exit.exit_name = "Ống Thông Gió Bếp trên cao"
	vent_exit.is_unlocked = false
	vent_exit.position = Vector3(15.72, 2.50, -4.20)
	exits_root.add_child(vent_exit)

	var vent_chew := Chewable.new()
	vent_chew.name = "VentChewable"
	vent_chew.obstacle_name = "Lưới dây Ống Thông Gió"
	vent_chew.chew_duration = 3.5
	vent_chew.position = Vector3(15.82, 2.50, -4.20)
	vent_chew.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	vent_chew.bind_escape_zone(vent_exit)
	exits_root.add_child(vent_chew)

	# 3. Route A — Jumpable Step Route (every jump <= 0.34m, works even with jump_velocity = 3.2):
	#    Floor (0.0) -> StepCrate_Low (0.34) -> StepCrate_EastCounter (0.68) -> East Prep Counter (1.00)
	#    -> MidShelf_Low (1.34) -> MidShelf_FridgeStep (1.68) -> MidShelf_Upper (1.98) -> Fridge Top (2.20)
	var route_root := Node3D.new()
	route_root.name = "HighVentJumpRoute"
	exits_root.add_child(route_root)

	_add_solid_platform_box(route_root, "StepCrate_Low", Vector3(14.55, 0.17, 1.95), Vector3(0.55, 0.34, 0.55), _mat_wood_warm)
	_add_solid_platform_box(route_root, "StepCrate_EastCounter", Vector3(14.55, 0.34, 1.35), Vector3(0.58, 0.68, 0.58), _mat_wood_warm)
	_add_solid_platform_box(route_root, "MidShelf_Low", Vector3(15.35, 1.30, -2.05), Vector3(0.90, 0.08, 0.62), _mat_wood_warm)
	_add_solid_platform_box(route_root, "MidShelf_FridgeStep", Vector3(15.35, 1.64, -2.55), Vector3(0.90, 0.08, 0.56), _mat_wood_warm)
	_add_solid_platform_box(route_root, "MidShelf_Upper", Vector3(15.35, 1.94, -2.95), Vector3(0.90, 0.08, 0.42), _mat_wood_warm)
	for bz in [-2.90, -2.10]:
		var brk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.16, 0.06)
		brk.mesh = bm
		brk.position = Vector3(15.72, 1.52, bz)
		brk.material_override = _mat_brass
		route_root.add_child(brk)

	# 4. Route B — Climbable Electrical Wire [F] on West face of Fridge (X=13.95, Z=-3.55)
	var wire := ClimbableWire.new()
	wire.name = "FridgeVentClimbWire"
	wire.position = Vector3(13.95, 1.14, -3.55)
	wire.collision_layer = 8
	wire.collision_mask = 2
	wire.wire_bottom_y = 0.05
	wire.wire_top_y = 2.28
	wire.surface_top_y = 2.20
	wire.outward_normal = Vector3(-1.0, 0.0, 0.0)
	wire.prompt_label = "[F] Leo dây điện lên Tủ Lạnh (Ống Thông Gió)"

	var wcol := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(0.45, 2.30, 0.45)
	wcol.shape = wbox
	wire.add_child(wcol)

	var wmesh := MeshInstance3D.new()
	var wcyl := CylinderMesh.new()
	wcyl.top_radius = 0.018
	wcyl.bottom_radius = 0.018
	wcyl.height = 2.25
	wmesh.mesh = wcyl
	wmesh.material_override = _mat_copper
	wire.add_child(wmesh)

	var dismount := Marker3D.new()
	dismount.name = "TopDismountPoint"
	dismount.position = Vector3(0.42, 1.12, 0.0)
	wire.add_child(dismount)

	exits_root.add_child(wire)


func _add_solid_platform_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.collision_layer = 1
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	col.shape = box
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	parent.add_child(sb)
	return sb


func _on_run_reset_cheeses() -> void:
	randomize_exit_and_stash_location()
	if not _cheese_respawn_queued:
		_cheese_respawn_queued = true
		call_deferred("_run_deferred_cheese_respawn")


func _run_deferred_cheese_respawn() -> void:
	if not _cheese_respawn_queued:
		return
	_cheese_respawn_queued = false
	respawn_random_cheeses()


func randomize_exit_and_stash_location(custom_seed: int = -1) -> Dictionary:
	if OUTER_EXIT_SPAWN_POOL.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	if custom_seed >= 0:
		rng.seed = custom_seed
	else:
		rng.randomize()
	var idx := rng.randi_range(0, OUTER_EXIT_SPAWN_POOL.size() - 1)
	var spec: Dictionary = OUTER_EXIT_SPAWN_POOL[idx]
	active_exit_id = str(spec["id"])
	if _stash_zone and is_instance_valid(_stash_zone):
		_stash_zone.position = spec["stash_pos"] as Vector3
	if _back_exit and is_instance_valid(_back_exit):
		_back_exit.position = spec["exit_pos"] as Vector3
		_back_exit.exit_name = str(spec["exit_name"])
	if _back_exit_light and is_instance_valid(_back_exit_light):
		_back_exit_light.position = spec["light_offset"] as Vector3
	return spec


func _collect_reserved_item_positions() -> Array[Vector3]:
	var reserved: Array[Vector3] = []
	if not is_inside_tree() or get_tree() == null:
		return reserved
	var puzzle := get_tree().get_first_node_in_group("puzzle_system")
	if puzzle != null and is_instance_valid(puzzle) and puzzle.has_method("get_reserved_key_positions"):
		var kpos: Array = puzzle.call("get_reserved_key_positions")
		for p in kpos:
			if p is Vector3:
				reserved.append(p as Vector3)
	var svp := get_tree().get_first_node_in_group("screwdriver_vent_puzzle")
	if svp != null and is_instance_valid(svp) and svp.has_method("get_screwdriver_pos"):
		var sp: Variant = svp.call("get_screwdriver_pos")
		if sp is Vector3:
			reserved.append(sp as Vector3)
	return reserved


func _is_clear_of_reserved(pos: Vector3, reserved: Array[Vector3]) -> bool:
	for r in reserved:
		var dxz := Vector2(pos.x - r.x, pos.z - r.z).length()
		if dxz < MIN_KEY_CHEESE_SEPARATION_XZ:
			return false
	return true


func respawn_random_cheeses(custom_seed: int = -1) -> Array[CheeseCollectible]:
	_cheese_respawn_queued = false
	if _random_cheeses_root == null:
		_random_cheeses_root = Node3D.new()
		_random_cheeses_root.name = "RandomCheeses"
		add_child(_random_cheeses_root)
	for child in _random_cheeses_root.get_children():
		child.queue_free()

	var reserved := _collect_reserved_item_positions()
	var fresh_indices: Array[int] = []
	var prev_indices: Array[int] = []
	var fallback_indices: Array[int] = []
	for i in range(RANDOM_CHEESE_SPAWN_POOL.size()):
		var sp: Dictionary = RANDOM_CHEESE_SPAWN_POOL[i]
		var spos: Vector3 = sp["pos"] as Vector3
		var slbl: String = str(sp["label"])
		if _is_clear_of_reserved(spos, reserved):
			if custom_seed < 0 and _last_cheese_labels.has(slbl):
				prev_indices.append(i)
			else:
				fresh_indices.append(i)
		else:
			fallback_indices.append(i)

	var rng := RandomNumberGenerator.new()
	if custom_seed >= 0:
		rng.seed = custom_seed
	else:
		rng.randomize()

	for bucket in [fresh_indices, prev_indices, fallback_indices]:
		var b_arr: Array[int] = bucket
		for i in range(b_arr.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: int = b_arr[i]
			b_arr[i] = b_arr[j]
			b_arr[j] = tmp

	var ordered: Array[int] = []
	ordered.append_array(fresh_indices)
	ordered.append_array(prev_indices)
	ordered.append_array(fallback_indices)

	var spawned: Array[CheeseCollectible] = []
	var new_labels: Array[String] = []
	var count := mini(random_cheese_spawn_count, ordered.size())
	for k in range(count):
		var spec: Dictionary = RANDOM_CHEESE_SPAWN_POOL[ordered[k]]
		var cheese := CheeseCollectible.new()
		cheese.name = "RandomCheese_%d" % k
		cheese.item_name = "Phô Mai Vàng (%s)" % str(spec["label"])
		cheese.position = spec["pos"]
		_random_cheeses_root.add_child(cheese)
		if is_inside_tree() and get_world_3d() != null:
			var snapped: Dictionary = _snap_to_physical_surface(cheese.global_position, 0.0)
			if bool(snapped.get("valid", false)):
				cheese.global_position = snapped["pos"] as Vector3
		spawned.append(cheese)
		new_labels.append(str(spec["label"]))

	if custom_seed < 0:
		_last_cheese_labels = new_labels

	call_deferred("_snap_all_spawned_cheeses_to_surfaces")
	return spawned


func apply_poison_cheese_for_annoyance(annoyance_level: int, custom_seed: int = -1) -> int:
	if annoyance_level < poison_cheese_min_annoyance or _random_cheeses_root == null:
		return 0
	var uncollected: Array[CheeseCollectible] = []
	var poisoned_count: int = 0
	for child in _random_cheeses_root.get_children():
		if child is CheeseCollectible:
			var cc := child as CheeseCollectible
			if not cc.is_collected:
				uncollected.append(cc)
				if cc.is_poisoned:
					poisoned_count += 1
	if uncollected.is_empty():
		return 0
	if poisoned_count > 0:
		return poisoned_count
	var rng := RandomNumberGenerator.new()
	if custom_seed >= 0:
		rng.seed = custom_seed
	else:
		rng.randomize()
	for cc in uncollected:
		if rng.randf() <= poison_cheese_chance:
			cc.set_poisoned(true)
			poisoned_count += 1
	if poisoned_count == 0 and uncollected.size() >= 2:
		var pick := rng.randi_range(0, uncollected.size() - 1)
		uncollected[pick].set_poisoned(true)
		poisoned_count = 1
	return poisoned_count


func _snap_to_physical_surface(candidate: Vector3, half_height: float = 0.0) -> Dictionary:
	if not is_inside_tree() or get_world_3d() == null:
		return { "valid": false, "pos": candidate }
	var space := get_world_3d().direct_space_state
	if space == null:
		return { "valid": false, "pos": candidate }
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(candidate.x, candidate.y + 0.45, candidate.z),
		Vector3(candidate.x, -0.5, candidate.z),
		1
	)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return { "valid": false, "pos": candidate }
	var hit_pos: Vector3 = hit["position"] as Vector3
	if hit_pos.y < -0.05:
		return { "valid": false, "pos": candidate }
	return {
		"valid": true,
		"pos": Vector3(candidate.x, hit_pos.y + half_height, candidate.z),
		"collider": hit.get("collider"),
	}


func _snap_all_spawned_cheeses_to_surfaces() -> void:
	if _random_cheeses_root == null or not is_inside_tree() or get_world_3d() == null:
		return
	for child in _random_cheeses_root.get_children():
		if child is CheeseCollectible:
			var cheese := child as CheeseCollectible
			var snapped: Dictionary = _snap_to_physical_surface(cheese.global_position, 0.0)
			if bool(snapped.get("valid", false)):
				cheese.global_position = snapped["pos"] as Vector3


func _snap_timers_to_surfaces() -> void:
	var timers_root := get_node_or_null("KitchenTimers")
	if timers_root == null or not is_inside_tree() or get_world_3d() == null:
		return
	for child in timers_root.get_children():
		if child is KitchenTimer:
			var t := child as KitchenTimer
			var snapped: Dictionary = _snap_to_physical_surface(t.global_position, 0.01)
			if bool(snapped.get("valid", false)):
				t.global_position = snapped["pos"] as Vector3


func _init_materials() -> void:
	_mat_wood_dark = _make_mat(Color(0.24, 0.14, 0.06), 0.76, 0.0)
	_mat_wood_warm = _make_mat(Color(0.48, 0.29, 0.12), 0.62, 0.0)
	_mat_brass = _make_mat(Color(0.88, 0.64, 0.20), 0.28, 0.85)
	_mat_copper = _make_mat(Color(0.82, 0.44, 0.18), 0.30, 0.82)
	_mat_carpet = _make_mat(Color(0.46, 0.12, 0.08), 0.92, 0.0)
	_mat_creak = _make_mat(Color(0.58, 0.38, 0.16), 0.68, 0.0)
	_mat_puddle = _make_mat(Color(0.26, 0.42, 0.48, 0.72), 0.08, 0.15)
	_mat_puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _build_mouse_tunnels() -> void:
	var tunnels_root := Node3D.new()
	tunnels_root.name = "MouseHoleTunnels"
	add_child(tunnels_root)

	# 1. Kitchen SE <-> Living Room (cuts straight toward Brass Key & cuts off VirtualMouse)
	var t_kl := MouseHoleTunnel.new()
	t_kl.name = "Tunnel_Kitchen_Living"
	t_kl.tunnel_id = "kitchen_living"
	t_kl.display_name = "Hầm chuột (Bếp <-> Phòng khách)"
	t_kl.waypoints = PackedVector3Array([
		Vector3(0.55, 0.0, 0.45),
		Vector3(1.70, 0.0, 0.45),
		Vector3(1.70, 0.0, 1.00),
		Vector3(1.70, 0.0, 1.80),
	])
	t_kl.has_branch = true
	t_kl.branch_waypoints = PackedVector3Array([
		Vector3(1.70, 0.0, 1.80),
		Vector3(2.85, 0.0, 2.35),
	])
	t_kl.build_physical_enclosure = true
	tunnels_root.add_child(t_kl)

	# 2. Breaker Corner <-> Behind Fridge <-> Kitchen West (quick escape after flipping Pantry Breaker)
	var t_be := MouseHoleTunnel.new()
	t_be.name = "Tunnel_Breaker_Escape"
	t_be.tunnel_id = "breaker_escape"
	t_be.display_name = "Hầm Cầu Dao <-> Sau Tủ Lạnh"
	t_be.waypoints = PackedVector3Array([
		Vector3(-13.80, 0.0, -12.00),
		Vector3(-11.80, 0.0, -12.00),
		Vector3(-10.72, 0.0, -8.75),
		Vector3(-10.72, 0.0, -6.20),
	])
	t_be.has_branch = true
	t_be.branch_waypoints = PackedVector3Array([
		Vector3(-10.72, 0.0, -6.20),
		Vector3(-9.65, 0.0, -1.40),
	])
	t_be.build_physical_enclosure = true
	tunnels_root.add_child(t_be)

	# 3. Breaker Corner <-> North Counter Rear <-> Gas Stove / Sink / Dining Hole
	var t_ns := MouseHoleTunnel.new()
	t_ns.name = "Tunnel_Kitchen_StoveSink"
	t_ns.tunnel_id = "kitchen_stovesink"
	t_ns.display_name = "Hầm chân tủ Bếp Bắc (Cầu dao <-> Bồn rửa)"
	t_ns.waypoints = PackedVector3Array([
		Vector3(-8.55, 0.0, -8.75),
		Vector3(-5.10, 0.0, -8.75),
		Vector3(-1.45, 0.0, -8.75),
		Vector3(0.45, 0.0, -8.20),
	])
	t_ns.has_branch = true
	t_ns.branch_waypoints = PackedVector3Array([
		Vector3(0.45, 0.0, -8.20),
		Vector3(1.55, 0.0, -8.20),
	])
	t_ns.build_physical_enclosure = false
	tunnels_root.add_child(t_ns)

	# 4. Dining <-> Living Wall Tunnel (connects Dining & Living baseboard safely)
	var t_dl := MouseHoleTunnel.new()
	t_dl.name = "Tunnel_Dining_Living_Link"
	t_dl.tunnel_id = "dining_living_link"
	t_dl.display_name = "Hầm chuột (Nhà ăn <-> Phòng khách)"
	t_dl.waypoints = PackedVector3Array([
		Vector3(9.40, 0.0, 0.45),
		Vector3(9.40, 0.0, 1.00),
		Vector3(9.40, 0.0, 1.65),
	])
	t_dl.has_branch = true
	t_dl.branch_waypoints = PackedVector3Array([
		Vector3(9.40, 0.0, 1.65),
		Vector3(8.55, 0.0, 2.25),
	])
	t_dl.build_physical_enclosure = true
	tunnels_root.add_child(t_dl)

	# 5. Pantry SW <-> Utility/Bathroom West
	var t_pu := MouseHoleTunnel.new()
	t_pu.name = "Tunnel_Pantry_Utility"
	t_pu.tunnel_id = "pantry_utility"
	t_pu.display_name = "Hầm Kho <-> Khu Giặt Tây"
	t_pu.waypoints = PackedVector3Array([
		Vector3(-15.20, 0.0, -4.50),
		Vector3(-15.20, 0.0, 0.50),
		Vector3(-15.20, 0.0, 2.50),
	])
	t_pu.has_branch = true
	t_pu.branch_waypoints = PackedVector3Array([
		Vector3(-15.20, 0.0, 0.50),
		Vector3(-13.60, 0.0, 2.20),
	])
	t_pu.build_physical_enclosure = false
	tunnels_root.add_child(t_pu)

	# 6. Living SE <-> Back Service Corridor (aligned with WallCross_MouseHoleLB at x = 15.00)
	var t_lb := MouseHoleTunnel.new()
	t_lb.name = "Tunnel_Living_BackCorridor"
	t_lb.tunnel_id = "living_back_corridor"
	t_lb.display_name = "Hầm Phòng Khách <-> Hành Lang Sau"
	t_lb.waypoints = PackedVector3Array([
		Vector3(15.00, 0.0, 4.50),
		Vector3(15.00, 0.0, 1.00),
		Vector3(15.00, 0.0, -0.50),
	])
	t_lb.has_branch = true
	t_lb.branch_waypoints = PackedVector3Array([
		Vector3(15.00, 0.0, 1.00),
		Vector3(13.80, 0.0, 2.20),
	])
	t_lb.build_physical_enclosure = false
	tunnels_root.add_child(t_lb)


func _build_2x_wing_architecture() -> void:
	var arch_root := Node3D.new()
	arch_root.name = "Expanded2xWings"
	add_child(arch_root)

	var wall_body := StaticBody3D.new()
	wall_body.name = "ExpandedWallsAndFurniture"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	wall_body.add_to_group("nav_walkable")
	arch_root.add_child(wall_body)

	var blocks := [
		# Dividing walls are now 100% sealed StaticBody3D partitions directly in Kitchen_Greybox.tscn.
		# 1. Pantry & Breaker Alcove (NW): Pantry counter leaving >= 2.6m x 2.6m open space in front of Breaker
		{ "pos": Vector3(-15.35, 0.65, -9.6), "size": Vector3(0.85, 0.7, 3.6), "mat": _mat_wood_warm },
		{ "pos": Vector3(-15.35, 0.15, -11.30), "size": Vector3(0.85, 0.30, 0.18), "mat": _mat_wood_dark },
		{ "pos": Vector3(-15.35, 0.15, -7.90), "size": Vector3(0.85, 0.30, 0.18), "mat": _mat_wood_dark },
		{ "pos": Vector3(-15.2, 2.15, -8.05), "size": Vector3(1.0, 0.08, 2.6), "mat": _mat_wood_warm },

		# 2. Extended Dining Banquet Wing (NE): Sideboard + East High Shelf for DiningLivingClimbWire
		{ "pos": Vector3(15.2, 0.65, -6.2), "size": Vector3(0.95, 0.7, 4.4), "mat": _mat_wood_warm },
		{ "pos": Vector3(15.2, 0.15, -8.30), "size": Vector3(0.95, 0.30, 0.18), "mat": _mat_wood_dark },
		{ "pos": Vector3(15.2, 0.15, -4.10), "size": Vector3(0.95, 0.30, 0.18), "mat": _mat_wood_dark },
		{ "pos": Vector3(15.2, 2.10, -1.2), "size": Vector3(0.90, 0.08, 3.2), "mat": _mat_wood_warm },

		# 3. Extended Living & Library Wing (SE): Bookshelf + Coffee table + 4 grounded legs
		{ "pos": Vector3(12.2, 0.45, 11.4), "size": Vector3(2.8, 0.30, 1.1), "mat": _mat_wood_warm },
		{ "pos": Vector3(10.92, 0.15, 10.95), "size": Vector3(0.14, 0.30, 0.14), "mat": _mat_wood_dark },
		{ "pos": Vector3(13.48, 0.15, 10.95), "size": Vector3(0.14, 0.30, 0.14), "mat": _mat_wood_dark },
		{ "pos": Vector3(10.92, 0.15, 11.85), "size": Vector3(0.14, 0.30, 0.14), "mat": _mat_wood_dark },
		{ "pos": Vector3(13.48, 0.15, 11.85), "size": Vector3(0.14, 0.30, 0.14), "mat": _mat_wood_dark },
		{ "pos": Vector3(15.2, 1.10, 9.8), "size": Vector3(0.9, 2.2, 2.2), "mat": _mat_wood_dark },

		# 4. Extended Bathroom & Utility Wing (SW): Laundry bench + grounded legs
		{ "pos": Vector3(-15.1, 0.65, 7.6), "size": Vector3(1.0, 0.7, 3.6), "mat": _mat_wood_warm },
		{ "pos": Vector3(-15.1, 0.15, 5.90), "size": Vector3(1.0, 0.30, 0.18), "mat": _mat_wood_dark },
		{ "pos": Vector3(-15.1, 0.15, 9.30), "size": Vector3(1.0, 0.30, 0.18), "mat": _mat_wood_dark },

		# 5. Architectural Feature Back-Walls supporting 1x wall-mounted counters, upper cabinets, mirrors & bookcases
		{ "pos": Vector3(-5.10, 1.90, -9.12), "size": Vector3(7.30, 4.20, 0.26), "mat": _mat_wood_warm },
		{ "pos": Vector3(-11.12, 1.90, -3.90), "size": Vector3(0.26, 4.20, 4.40), "mat": _mat_wood_warm },
		{ "pos": Vector3(11.02, 1.90, -4.40), "size": Vector3(0.26, 4.20, 3.90), "mat": _mat_wood_warm },
		{ "pos": Vector3(11.12, 1.90, 4.80), "size": Vector3(0.26, 4.20, 6.40), "mat": _mat_wood_dark },
		{ "pos": Vector3(-11.12, 1.90, 3.40), "size": Vector3(0.26, 4.20, 2.50), "mat": _mat_wood_warm },
	]
	for b in blocks:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b["size"]
		col.shape = box
		col.position = b["pos"]
		wall_body.add_child(col)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b["size"]
		mi.mesh = bm
		mi.material_override = b["mat"]
		mi.position = b["pos"]
		wall_body.add_child(mi)

	# HideZones in expanded wings (0.32m clearance)
	var hide_scene := load("res://scenes/props/HideZone.tscn") as PackedScene
	if hide_scene:
		var hide_specs := [
			{ "name": "HideZone_PantryShelf", "pos": Vector3(-15.2, 0.14, -9.8), "label": "Gầm kệ Kho đồ khô", "deep": false },
			{ "name": "HideZone_LivingSouthCabinet", "pos": Vector3(12.2, 0.14, 11.4), "label": "Gầm tủ Phòng khách Nam", "deep": true },
			{ "name": "HideZone_UtilityBench", "pos": Vector3(-15.1, 0.14, 7.6), "label": "Gầm bàn Giặt ủi", "deep": true },
		]
		for hs in hide_specs:
			var hz := hide_scene.instantiate() as HideZone
			hz.name = hs["name"]
			hz.position = hs["pos"]
			hz.hide_zone_name = hs["label"]
			if bool(hs["deep"]):
				hz.hide_type = HideZone.HideType.DEEP_L_HIDE
			arch_root.add_child(hz)

	# Extra small food pickups across the 2x wings (guaranteed path to good_ending_food_quota = 5)
	var loot_specs := [
		{ "name": "Pantry_CheeseLoot", "pos": Vector3(-15.1, 1.15, -9.8) },
		{ "name": "DiningEast_TartLoot", "pos": Vector3(15.1, 1.15, -6.2) },
		{ "name": "LivingSouth_CrackerLoot", "pos": Vector3(12.2, 0.72, 11.4) },
	]
	for ls in loot_specs:
		var loot := HighShelfLoot.new()
		loot.name = ls["name"]
		loot.position = ls["pos"]
		loot.collision_layer = 8
		loot.collision_mask = 2
		var lcol := CollisionShape3D.new()
		var lsph := SphereShape3D.new()
		lsph.radius = 0.45
		lcol.shape = lsph
		loot.add_child(lcol)
		var dmesh := CSGBox3D.new()
		dmesh.name = "DeliciousMesh"
		dmesh.size = Vector3(0.28, 0.18, 0.28)
		dmesh.material = _mat_brass
		loot.add_child(dmesh)
		var emesh := CSGBox3D.new()
		emesh.name = "EmptyMesh"
		emesh.visible = false
		emesh.size = Vector3(0.22, 0.14, 0.22)
		emesh.material = _mat_wood_dark
		loot.add_child(emesh)
		arch_root.add_child(loot)

	# Extra Carpet & Creaky Wood strip in Extended Living Wing
	var ext_carpet := SurfaceZone.new()
	ext_carpet.name = "Surface_LivingSouthCarpet"
	ext_carpet.surface_type = SurfaceZone.SurfaceType.CARPET
	ext_carpet.surface_name = "Thảm Phòng khách mở rộng (-45% ồn)"
	ext_carpet.noise_multiplier = 0.55
	ext_carpet.debug_size = Vector2(5.5, 2.4)
	ext_carpet.position = Vector3(11.8, 0.16, 9.8)
	var ec_col := CollisionShape3D.new()
	var ec_box := BoxShape3D.new()
	ec_box.size = Vector3(5.5, 0.34, 2.4)
	ec_col.shape = ec_box
	ext_carpet.add_child(ec_col)
	arch_root.add_child(ext_carpet)

	# Dedicated clean BreakerStandPoint Marker3D on open floor in front of Pantry Breaker
	var breaker_stand := Marker3D.new()
	breaker_stand.name = "BreakerStandPoint"
	breaker_stand.position = Vector3(-13.2, 0.0, -10.85)
	breaker_stand.add_to_group("breaker_stand_points")
	arch_root.add_child(breaker_stand)


func _build_deep_hide_baffles() -> void:
	# Physical L-shaped low sightline baffles inside Deep L-Hide zones so Chef's outside peek raycast is blocked
	var root := StaticBody3D.new()
	root.name = "DeepHideBaffles"
	root.collision_layer = 1
	root.collision_mask = 0
	add_child(root)

	var baffles := [
		# Kitchen West Counter Deep L-Hide inner L-divider (mouse slips behind x < -10.22)
		{ "pos": Vector3(-10.14, 0.16, -3.55), "size": Vector3(0.10, 0.32, 1.55) },
		# Living Room Sofa Deep L-Hide front skirt baffle
		{ "pos": Vector3(7.20, 0.16, 6.86), "size": Vector3(1.55, 0.32, 0.10) },
		# Dining Booth Deep L-Hide corner divider
		{ "pos": Vector3(6.20, 0.16, -8.06), "size": Vector3(2.10, 0.32, 0.10) },
		# Bathroom Tub Deep L-Hide inner baffle
		{ "pos": Vector3(-6.80, 0.16, 7.72), "size": Vector3(1.15, 0.32, 0.10) },
	]
	for b in baffles:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b["size"]
		col.shape = box
		col.position = b["pos"]
		root.add_child(col)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b["size"]
		mi.mesh = bm
		mi.material_override = _mat_wood_dark
		mi.position = b["pos"]
		root.add_child(mi)


func _build_tier2_tabletop_props() -> void:
	var root := Node3D.new()
	root.name = "Tier2TabletopProps"
	add_child(root)

	var extra_props := [
		# Prep Island edges opposite Vault (push off to lure Chef away from center)
		{ "name": "Hũ tiêu đồng (Đảo bếp)",  "pos": Vector3(-6.06, 1.12, -3.32), "r": 0.075, "h": 0.22, "col": Color(0.84, 0.56, 0.18), "mass": 0.45 },
		{ "name": "Đĩa sứ cổ (Đảo bếp)",     "pos": Vector3(-5.68, 1.07, -4.32), "r": 0.12,  "h": 0.08, "col": Color(0.86, 0.78, 0.58), "mass": 0.42 },
		# North Counter near Breaker path
		{ "name": "Hũ muối gốm (Bếp Bắc)",   "pos": Vector3(-7.15, 1.12, -8.02), "r": 0.08,  "h": 0.20, "col": Color(0.84, 0.72, 0.46), "mass": 0.45 },
		# West Counter edge
		{ "name": "Lon cà chua (Quầy Tây)",  "pos": Vector3(-10.02, 1.12, -5.55), "r": 0.08, "h": 0.22, "col": Color(0.76, 0.28, 0.14), "mass": 0.48 },
		# Dining Table edge
		{ "name": "Chai rượu vang (Bàn ăn)", "pos": Vector3(3.82, 1.18, -4.15),  "r": 0.07,  "h": 0.30, "col": Color(0.28, 0.42, 0.18), "mass": 0.55 },
		# Extended Pantry & East Sideboard distraction props
		{ "name": "Lon súp thiếc (Kho đồ khô)", "pos": Vector3(-14.78, 1.12, -8.55), "r": 0.075, "h": 0.20, "col": Color(0.82, 0.34, 0.16), "mass": 0.44 },
		{ "name": "Bình gốm (Tủ Nhà ăn Đông)", "pos": Vector3(14.80, 1.14, -4.90), "r": 0.085, "h": 0.24, "col": Color(0.74, 0.62, 0.38), "mass": 0.48 },
		{ "name": "Chai tẩy rửa (Khu Giặt Tây)", "pos": Vector3(-14.85, 1.12, 8.20), "r": 0.075, "h": 0.22, "col": Color(0.32, 0.54, 0.62), "mass": 0.45 },
		{ "name": "Hũ kẹo đồng (Phòng Khách Nam)", "pos": Vector3(11.30, 0.72, 11.20), "r": 0.080, "h": 0.20, "col": Color(0.85, 0.62, 0.22), "mass": 0.45 },
	]
	for d in extra_props:
		var prop := PushableProp.new()
		prop.name = str(d["name"]).replace(" ", "_")
		prop.prop_display_name = str(d["name"])
		prop.push_mass = float(d["mass"])
		prop.impact_noise_radius = 16.0
		prop.position = d["pos"]

		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = float(d["r"])
		cyl.height = float(d["h"])
		col.shape = cyl
		prop.add_child(col)

		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(d["r"])
		cm.bottom_radius = float(d["r"])
		cm.height = float(d["h"])
		cm.radial_segments = 12
		mi.mesh = cm
		mi.material_override = _make_mat(d["col"] as Color, 0.34, 0.25)
		prop.add_child(mi)

		root.add_child(prop)


func _build_tier3_high_parkour() -> void:
	var root := Node3D.new()
	root.name = "Tier3HighParkour"
	add_child(root)

	# 1. Climbable wire up the Retro Fridge (-9.42, 1.08, -7.95) -> dismounts onto Fridge top (-9.88, 2.21, -7.95)
	var fridge_wire := ClimbableWire.new()
	fridge_wire.name = "FridgeClimbWire"
	fridge_wire.position = Vector3(-9.42, 1.08, -7.95)
	fridge_wire.wire_bottom_y = 0.05
	fridge_wire.wire_top_y = 2.23
	fridge_wire.surface_top_y = 2.15
	fridge_wire.zone_name = "Dây điện Tủ lạnh (Tầng cao x1.8)"
	fridge_wire.prompt_label = "[F] Leo dây điện lên Tủ lạnh"
	fridge_wire.outward_normal = Vector3(1.0, 0.0, 0.0)
	fridge_wire.detection_multiplier = 1.8
	fridge_wire.collision_layer = 8
	fridge_wire.collision_mask = 2

	var wcol := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(0.55, 2.24, 0.55)
	wcol.shape = wbox
	fridge_wire.add_child(wcol)

	var wvis := MeshInstance3D.new()
	var wcyl := CylinderMesh.new()
	wcyl.top_radius = 0.028
	wcyl.bottom_radius = 0.028
	wcyl.height = 2.18
	wvis.mesh = wcyl
	wvis.position = Vector3(0.0, 0.04, 0.0)
	wvis.material_override = _mat_copper
	fridge_wire.add_child(wvis)

	var dismount := Marker3D.new()
	dismount.name = "TopDismountPoint"
	dismount.position = Vector3(-0.46, 1.13, 0.0)
	fridge_wire.add_child(dismount)
	root.add_child(fridge_wire)

	# 1b. DiningLivingClimbWire (East Sideboard -> East High Shelf)
	var east_wire := ClimbableWire.new()
	east_wire.name = "DiningLivingClimbWire"
	east_wire.position = Vector3(14.70, 1.08, -1.20)
	east_wire.wire_bottom_y = 0.05
	east_wire.wire_top_y = 2.22
	east_wire.surface_top_y = 2.14
	east_wire.zone_name = "Dây điện Kệ Đông (Tầng cao x1.8)"
	east_wire.prompt_label = "[F] Leo dây điện lên Kệ Đông"
	east_wire.outward_normal = Vector3(-1.0, 0.0, 0.0)
	east_wire.detection_multiplier = 1.8
	east_wire.collision_layer = 8
	east_wire.collision_mask = 2

	var ewcol := CollisionShape3D.new()
	var ewbox := BoxShape3D.new()
	ewbox.size = Vector3(0.50, 2.24, 0.50)
	ewcol.shape = ewbox
	east_wire.add_child(ewcol)

	var ewvis := MeshInstance3D.new()
	var ewcyl := CylinderMesh.new()
	ewcyl.top_radius = 0.028
	ewcyl.bottom_radius = 0.028
	ewcyl.height = 2.17
	ewvis.mesh = ewcyl
	ewvis.position = Vector3(0.0, 0.04, 0.0)
	ewvis.material_override = _mat_copper
	east_wire.add_child(ewvis)

	var edismount := Marker3D.new()
	edismount.name = "TopDismountPoint"
	edismount.position = Vector3(0.38, 1.12, 0.0)
	east_wire.add_child(edismount)
	root.add_child(east_wire)

	# 1c. Overhead ElectricalWire bridges connecting 2x wings
	var wire_scene := load("res://scenes/props/ElectricalWire.tscn") as PackedScene
	if wire_scene:
		var w_east := wire_scene.instantiate() as ElectricalWire
		w_east.name = "Wire_EastShelfToDining"
		w_east.position = Vector3(14.75, 2.16, -0.50)
		w_east.start_point = Vector3.ZERO
		w_east.end_point = Vector3(-3.95, 0.0, 0.0)
		w_east.sag_amount = 0.16
		root.add_child(w_east)

		var w_pantry := wire_scene.instantiate() as ElectricalWire
		w_pantry.name = "Wire_PantryToFridge"
		w_pantry.position = Vector3(-14.70, 2.21, -8.05)
		w_pantry.start_point = Vector3.ZERO
		w_pantry.end_point = Vector3(4.20, -0.02, 0.0)
		w_pantry.sag_amount = 0.16
		root.add_child(w_pantry)

	# 2. Walkable high-altitude platforms (StaticBody3D on Layer 1) connecting:
	#    Fridge Top (-10.05, 2.15) -> Upper Cabinets North -> Escape Vent Platform (-3.4, 2.08)
	#    -> KitchenHigh_ShelfPlank (-0.2, 2.0) AND Hanging Pot Rack (-5.0, 2.45) -> West High Shelf (-9.8, 1.95)
	var walkway_body := StaticBody3D.new()
	walkway_body.name = "HighWalkwaysBody"
	# Layer 7 (64) so Mouse (mask 65) walks on Tier-3 catwalks while 3.0m Chef (mask 1) passes cleanly underneath
	walkway_body.collision_layer = 64
	walkway_body.collision_mask = 0
	root.add_child(walkway_body)

	var segments := [
		# Fridge top bridge to North Upper Cabinet Left
		{ "pos": Vector3(-8.95, 2.10, -8.52), "size": Vector3(1.25, 0.08, 0.52), "mat": _mat_wood_warm },
		# Upper Cabinet Left top surface (matches KitchenEnvironmentDressing x=-7.4, y=2.55 -> ledge at y=2.08 front)
		{ "pos": Vector3(-7.40, 2.08, -8.60), "size": Vector3(2.15, 0.08, 0.60), "mat": _mat_wood_warm },
		# Range Hood bridge across stove (x=-5.0)
		{ "pos": Vector3(-5.00, 2.12, -8.56), "size": Vector3(2.75, 0.08, 0.58), "mat": _mat_brass },
		# Escape Vent high platform (directly beneath KitchenEscapeVent at x=-3.4, z=-8.62)
		{ "pos": Vector3(-3.40, 2.08, -8.58), "size": Vector3(1.25, 0.08, 0.65), "mat": _mat_wood_warm },
		# Upper Cabinet Right top ledge -> KitchenHigh_ShelfPlank (-0.2, 2.0, -7.2)
		{ "pos": Vector3(-2.10, 2.08, -8.56), "size": Vector3(2.15, 0.08, 0.60), "mat": _mat_wood_warm },
		{ "pos": Vector3(-0.90, 2.02, -8.05), "size": Vector3(0.75, 0.08, 1.10), "mat": _mat_copper },
		# Copper overhead pipe catwalk from Range Hood -> Hanging Pot Rack above Prep Island
		{ "pos": Vector3(-5.00, 2.28, -6.20), "size": Vector3(0.46, 0.07, 4.10), "mat": _mat_copper },
		# Hanging Pot Rack top walkable deck (matches KitchenEnvironmentDressing rack_y = 2.45)
		{ "pos": Vector3(-5.00, 2.46, -3.80), "size": Vector3(2.25, 0.07, 0.88), "mat": _mat_wood_dark },
		# Catwalk from Pot Rack -> West High Shelf (-9.8, 1.95, -0.5) & Spice Rack (-10.75, 1.75, -3.9)
		{ "pos": Vector3(-7.65, 2.24, -3.80), "size": Vector3(3.15, 0.07, 0.44), "mat": _mat_copper },
		{ "pos": Vector3(-10.15, 1.98, -3.90), "size": Vector3(1.20, 0.07, 0.65), "mat": _mat_wood_warm },
		{ "pos": Vector3(-10.55, 1.78, -3.90), "size": Vector3(0.55, 0.07, 3.25), "mat": _mat_wood_warm },
		{ "pos": Vector3(-10.10, 1.88, -1.95), "size": Vector3(0.70, 0.07, 1.35), "mat": _mat_copper },
	]

	for s in segments:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s["size"]
		col.shape = box
		col.position = s["pos"]
		walkway_body.add_child(col)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s["size"]
		mi.mesh = bm
		mi.material_override = s["mat"]
		mi.position = s["pos"]
		walkway_body.add_child(mi)

	# 3. High-Exposure DetectionZones along the overhead walkways (bright under pendant lamps!)
	var det_specs := [
		{ "name": "HighDet_NorthLedge", "pos": Vector3(-5.0, 2.42, -8.56), "size": Vector3(8.5, 0.8, 0.9) },
		{ "name": "HighDet_PotRack",    "pos": Vector3(-5.0, 2.75, -3.80), "size": Vector3(2.5, 0.8, 1.2) },
		{ "name": "HighDet_Catwalk",    "pos": Vector3(-6.2, 2.55, -5.20), "size": Vector3(3.6, 0.8, 3.8) },
	]
	for ds in det_specs:
		var dz := DetectionZone.new()
		dz.name = ds["name"]
		dz.zone_name = "Đường trên cao (Lộ thiên x2.3)"
		dz.detection_multiplier = 2.3
		dz.base_detection_percent = 25.0
		dz.position = ds["pos"]
		dz.collision_layer = 0
		dz.collision_mask = 2

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = ds["size"]
		col.shape = box
		dz.add_child(col)
		root.add_child(dz)


func _build_surface_and_ambient_zones() -> void:
	var root := Node3D.new()
	root.name = "SurfaceAndAmbientZones"
	add_child(root)

	# 1. Living Room Velvet Carpet (-45% footstep noise)
	var carpet := SurfaceZone.new()
	carpet.name = "Surface_LivingCarpet"
	carpet.surface_type = SurfaceZone.SurfaceType.CARPET
	carpet.surface_name = "Thảm phòng khách (-45% ồn)"
	carpet.noise_multiplier = 0.55
	carpet.speed_multiplier = 1.0
	carpet.debug_size = Vector2(5.0, 4.0)
	carpet.position = Vector3(6.5, 0.16, 5.0)
	var c_col := CollisionShape3D.new()
	var c_box := BoxShape3D.new()
	c_box.size = Vector3(5.0, 0.34, 4.0)
	c_col.shape = c_box
	carpet.add_child(c_col)
	root.add_child(carpet)

	# 2. Living Room Creaky Wood Planks (loud creaks unless crouching!)
	var creak_specs := [
		{ "name": "Surface_LivingCreakA", "pos": Vector3(3.1, 0.16, 4.6), "size": Vector2(2.0, 2.4) },
		{ "name": "Surface_LivingCreakB", "pos": Vector3(3.2, 0.16, 2.2), "size": Vector2(2.2, 1.4) },
	]
	for cs in creak_specs:
		var cz := SurfaceZone.new()
		cz.name = cs["name"]
		cz.surface_type = SurfaceZone.SurfaceType.CREAKY_WOOD
		cz.surface_name = "Ván gỗ cọt kẹt (Cúi người để tránh kêu!)"
		cz.noise_multiplier = 1.35
		cz.speed_multiplier = 1.0
		cz.creak_cooldown = 0.72
		cz.creak_noise_radius = 12.0
		cz.creak_loudness = 2.6
		var sz: Vector2 = cs["size"]
		cz.debug_size = sz
		cz.position = cs["pos"]
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(sz.x, 0.34, sz.y)
		col.shape = box
		cz.add_child(col)

		# Weathered wooden plank strips on floor
		for p in range(3):
			var plank := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(sz.x * 0.92, 0.014, sz.y * 0.24)
			plank.mesh = pm
			plank.material_override = _mat_creak
			plank.position = Vector3(0.0, -0.15, (float(p) - 1.0) * (sz.y * 0.31))
			cz.add_child(plank)

		root.add_child(cz)

	# 3. Kitchen Sink Puddle (-25% speed, +45% splash noise)
	var puddle := SurfaceZone.new()
	puddle.name = "Surface_SinkPuddle"
	puddle.surface_type = SurfaceZone.SurfaceType.PUDDLE
	puddle.surface_name = "Vũng nước bồn rửa (-25% tốc độ, ồn lép bép)"
	puddle.noise_multiplier = 1.45
	puddle.speed_multiplier = 0.75
	puddle.debug_size = Vector2(2.0, 1.4)
	puddle.position = Vector3(-2.6, 0.16, -7.25)
	var p_col := CollisionShape3D.new()
	var p_box := BoxShape3D.new()
	p_box.size = Vector3(2.0, 0.34, 1.4)
	p_col.shape = p_box
	puddle.add_child(p_col)

	var puddle_vis := MeshInstance3D.new()
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 0.88
	pmesh.bottom_radius = 0.94
	pmesh.height = 0.012
	puddle_vis.mesh = pmesh
	puddle_vis.material_override = _mat_puddle
	puddle_vis.position = Vector3(0.0, -0.152, 0.0)
	puddle_vis.scale = Vector3(1.05, 1.0, 0.72)
	puddle.add_child(puddle_vis)
	root.add_child(puddle)

	# 4. Boiling Pot AmbientNoiseZone (-50% noise masking within 3.0m)
	var boiling := AmbientNoiseZone.new()
	boiling.name = "Ambient_BoilingPot"
	boiling.zone_name = "Nồi nước sôi (Giảm 50% tiếng ồn)"
	boiling.masking_radius = 3.0
	boiling.noise_mask_multiplier = 0.50
	boiling.position = Vector3(-5.35, 1.0, -8.45)
	root.add_child(boiling)


func _build_kitchen_timers() -> void:
	var timers_root := Node3D.new()
	timers_root.name = "KitchenTimers"
	add_child(timers_root)

	var specs := [
		{ "name": "Timer_WestCounter", "label": "Đồng hồ Quầy Tây", "pos": Vector3(-10.10, 1.01, -2.55) },
		{ "name": "Timer_DiningTable", "label": "Đồng hồ Bàn Ăn",   "pos": Vector3(4.10, 1.03, -4.40) },
	]
	for sp in specs:
		var t := KitchenTimer.new()
		t.name = sp["name"]
		t.timer_name = sp["label"]
		t.position = sp["pos"]
		timers_root.add_child(t)


func _build_stash_zone() -> void:
	var stash := StashZone.new()
	stash.name = "RoyalCheeseStashZone"
	stash.position = Vector3(14.2, 0.25, -1.5)
	add_child(stash)


func _build_notes_and_exits() -> void:
	var notes_root := Node3D.new()
	notes_root.name = "WorldNotes"
	add_child(notes_root)

	var note_specs := [
		{
			"name": "Note_FridgeSchedule",
			"id": "note_fridge_schedule",
			"title": "Lịch Trình Đầu Bếp & Lồng Phô Mai",
			"pos": Vector3(-9.75, 0.04, -7.25),
			"body": "LỊCH TRÌNH CỦA LÃO ĐẦU BẾP:\n- Tuần tra từ Phòng khách -> Nhà ăn -> Bồn rửa -> Bếp gas -> Tủ lạnh -> Bàn đảo bếp.\n- Lồng Phô Mai Hoàng Gia trên Đảo bếp khóa 2 LỚP:\n  1) Đẩy thùng gỗ dưới Cầu dao tổng để gạt ngắt điện [E].\n  2) Lẻn sang Phòng khách nhặt Chìa khóa đồng [E].\n  3) Mở Lồng & nhấn [Q] KÉO Phô Mai về Vùng Tập Kết gần cửa sau!",
		},
		{
			"name": "Note_LivingRoomKey",
			"id": "note_living_room",
			"title": "Mẹo Phòng Khách & Ván Sàn",
			"pos": Vector3(6.65, 0.47, 4.75),
			"body": "GHI CHÚ PHÒNG KHÁCH:\n- Chìa khóa đồng nằm ở góc khu Sofa phòng khách.\n- Thảm nhung đỏ giữa phòng giảm 45% tiếng bước chân.\n- Cẩn thận VÁN GỖ CỌT KẸT gần cửa vào: hãy bấm [C/Ctrl] cúi người đi qua để không phát tiếng kêu!\n- Hầm chuột nối từ góc Bếp thẳng qua tường Phòng khách giúp cắt đuôi cực nhanh.",
		},
		{
			"name": "Note_BreakerAndVent",
			"id": "note_breaker_vent",
			"title": "Cầu Dao Tổng & Ống Thông Gió Trên Cao",
			"pos": Vector3(-13.0, 0.04, -12.0),
			"body": "KỸ THUẬT & LỐI THOÁT BÍ MẬT:\n- Gạt Cầu dao gây mất điện toàn phòng: tầm nhìn Đầu bếp giảm còn ~3.8m, nhưng thính giác tăng +30%!\n- Ngắt điện từ lần thứ 2 trở đi, Lão Đầu Bếp sẽ cảnh giác RÌNH ĐẶT BẪY quanh góc bếp.\n- Đẩy lon/hũ rơi xuống sàn hoặc gài bẫy để vô hiệu hóa bẫy chuột.\n- TRUE ENDING: Kéo Phô Mai về Vùng Tập Kết, đủ 5 món, trèo dây điện cạnh Tủ lạnh lên nóc tủ -> giữ [Q] gặm Ống Thông Gió phía Bắc!",
		},
	]
	for ns in note_specs:
		var note := NoteItem.new()
		note.name = ns["name"]
		note.note_id = ns["id"]
		note.note_title = ns["title"]
		note.note_body = ns["body"]
		note.position = ns["pos"]
		notes_root.add_child(note)

	var exits_root := Node3D.new()
	exits_root.name = "EscapeExits"
	add_child(exits_root)

	# Exit 1: Ground-floor Back Door crack (always open -> Bad Ending if quota/cheese missing)
	var back_exit := EscapeZone.new()
	back_exit.name = "Escape_BackDoor"
	back_exit.exit_type = EscapeZone.ExitType.BACK_DOOR_FLOOR
	back_exit.exit_name = "Khe cửa sau"
	back_exit.is_unlocked = true
	back_exit.position = Vector3(15.72, 0.25, -1.5)
	exits_root.add_child(back_exit)

	# Residual light crack at Back Door (stays visible in Blackout)
	var crack_light := OmniLight3D.new()
	crack_light.name = "BackDoorCrackLight"
	crack_light.position = Vector3(0.10, 0.0, 0.0)
	crack_light.light_color = Color(0.75, 0.92, 1.0)
	crack_light.light_energy = 0.55
	crack_light.omni_range = 2.4
	crack_light.add_to_group("residual_light_source")
	crack_light.set_meta("keep_on_in_blackout", true)
	crack_light.set_meta("residual_light_radius", 2.0)
	back_exit.add_child(crack_light)

	# Exit 2: High-Altitude Secret Escape Vent above North Kitchen Wall (sealed by Chewable)
	var vent_exit := EscapeZone.new()
	vent_exit.name = "Escape_HighVent"
	vent_exit.exit_type = EscapeZone.ExitType.HIGH_VENT_SECRET
	vent_exit.exit_name = "Ống Thông Gió trên cao"
	vent_exit.is_unlocked = false
	vent_exit.position = Vector3(-3.40, 2.25, -8.68)
	exits_root.add_child(vent_exit)

	var vent_chew := Chewable.new()
	vent_chew.name = "VentChewable"
	vent_chew.obstacle_name = "Dây lưới Ống Thông Gió"
	vent_chew.chew_duration = 3.5
	vent_chew.position = Vector3(-3.40, 2.30, -8.74)
	vent_chew.bind_escape_zone(vent_exit)
	exits_root.add_child(vent_chew)
