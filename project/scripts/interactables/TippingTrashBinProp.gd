extends "res://scripts/interactables/InteractableBase.gd"
## ============================================================================
## TippingTrashBinProp — Pushable Trash Bin That Spills 4 Garbage Types (+ Key)
## ============================================================================
## Placed beside Dining Hall tables and beside the Kitchen stove.
## - Pressing [E] Push tips the bin onto its side and spills real CarryableItems:
##   1) Pebble (PebbleItem)
##   2) Crumpled Paper (CarryableItem)
##   3) Banana Peel (BananaPeelProp)
##   4) Boss Key (when contains_boss_key == true, randomly assigned to 1 bin!)
## - Kitchen bin can optionally auto-refill after auto_refill_seconds.
## - Plays Subconscious cues "trash_tip_1", "trash_tip_2", "trash_tip_3" (4+ silent).
## ============================================================================

signal bin_tipped(world_pos: Vector3, dropped_boss_key: bool)

const PEBBLE_SCRIPT := preload("res://scripts/interactables/PebbleItem.gd")
const BANANA_SCRIPT := preload("res://scripts/interactables/BananaPeelProp.gd")
const CARRYABLE_SCRIPT := preload("res://scripts/interactables/CarryableItem.gd")
const SAFE_MANUAL_SCRIPT := preload("res://scripts/interactables/SafeManualNoteProp.gd")

static var _global_bins_tipped: int = 0

@export var bin_id: String = "trash_bin"
@export var contains_boss_key: bool = false
@export var contains_safe_manual: bool = false
@export var auto_refill_seconds: float = 0.0

var is_tipped: bool = false
var chef_noticed: bool = false
var _refill_timer: float = 0.0
var _bin_pivot: Node3D = null
var _solid_col: CollisionShape3D = null
var _spawned_loot: Array[Node] = []


static func reset_global_counter() -> void:
	_global_bins_tipped = 0


func _ready() -> void:
	interact_radius = 0.92
	max_height_diff = 0.65
	tiny_prompt_text = "[E] Push"
	tiny_prompt_offset = Vector3(0.0, 0.68, 0.0)
	super._ready()
	add_to_group("tipping_trash_bins")
	_build_bin_visuals()


func _build_bin_visuals() -> void:
	var sb := StaticBody3D.new()
	sb.name = "TrashBinCollider"
	sb.collision_layer = 1
	sb.collision_mask = 0
	_solid_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.40, 0.56, 0.40)
	_solid_col.shape = box
	_solid_col.position = Vector3(0.0, 0.28, 0.0)
	sb.add_child(_solid_col)
	add_child(sb)

	_bin_pivot = Node3D.new()
	_bin_pivot.name = "BinPivot"
	add_child(_bin_pivot)

	var mat_metal := _make_mat(Color(0.36, 0.39, 0.43), 0.42, 0.72)
	var mat_rim := _make_mat(Color(0.24, 0.26, 0.29), 0.38, 0.78)
	var mat_bag := _make_mat(Color(0.10, 0.11, 0.13), 0.55, 0.05)

	var body := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.20
	bcyl.bottom_radius = 0.16
	bcyl.height = 0.52
	bcyl.radial_segments = 10
	body.mesh = bcyl
	body.position = Vector3(0.0, 0.26, 0.0)
	body.material_override = mat_metal
	_bin_pivot.add_child(body)

	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.22
	rcyl.bottom_radius = 0.21
	rcyl.height = 0.05
	rcyl.radial_segments = 10
	rim.mesh = rcyl
	rim.position = Vector3(0.0, 0.51, 0.0)
	rim.material_override = mat_rim
	_bin_pivot.add_child(rim)

	var bag := MeshInstance3D.new()
	var bsph := SphereMesh.new()
	bsph.radius = 0.17
	bsph.height = 0.22
	bsph.radial_segments = 8
	bsph.rings = 4
	bag.mesh = bsph
	bag.position = Vector3(0.0, 0.52, 0.0)
	bag.material_override = mat_bag
	_bin_pivot.add_child(bag)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _shared_outline_mat != null:
		m.next_pass = _shared_outline_mat
	return m


func _process(delta: float) -> void:
	if is_tipped:
		_is_mouse_near = false
		set_tiny_prompt_visible(false)
		if auto_refill_seconds > 0.0:
			_refill_timer -= delta
			if _refill_timer <= 0.0:
				_stand_upright_refill()
		return
	if _mouse == null or not is_instance_valid(_mouse):
		if is_inside_tree() and get_tree() != null:
			_mouse = get_tree().get_first_node_in_group("player") as MouseController
	if _mouse == null or not is_instance_valid(_mouse):
		return
	var dist_xz := get_mouse_dist_xz()
	var dy := absf(_mouse.global_position.y - global_position.y)
	var in_rng := dist_xz <= interact_radius and dy <= max_height_diff
	var now_near := in_rng and InteractableBase.report_prompt_candidate(self, dist_xz)
	_is_mouse_near = now_near
	var am_tb := get_node_or_null("/root/AudioManager")
	set_tiny_prompt_visible(now_near, str(am_tb.call("tr_pair", "[E] Đẩy", "[E] Push")) if (am_tb and am_tb.has_method("tr_pair")) else "[E] Đẩy")


func _unhandled_input(event: InputEvent) -> void:
	if is_tipped or not _is_mouse_near:
		return
	if event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		tip_over()


func tip_over() -> void:
	if is_tipped:
		return
	is_tipped = true
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	if auto_refill_seconds > 0.0:
		_refill_timer = auto_refill_seconds

	# Tip away from the mouse
	var tip_dir := Vector3(1.0, 0.0, 0.0)
	if _mouse != null and is_instance_valid(_mouse):
		var v := global_position - _mouse.global_position
		v.y = 0.0
		if v.length() > 0.05:
			tip_dir = v.normalized()

	if _bin_pivot != null:
		var yaw := atan2(tip_dir.x, tip_dir.z)
		_bin_pivot.rotation = Vector3(0.0, yaw, 0.0)
		var tw := create_tween()
		tw.tween_property(_bin_pivot, "rotation:x", deg_to_rad(86.0), 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	if _solid_col != null:
		_solid_col.disabled = true

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", global_position, 13.0, -3.5, 0.05, 0.92)

	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 13.0, 2.4, "trash_bin_tipped")

	_spill_garbage_items(tip_dir)

	_global_bins_tipped += 1
	var voice := get_node_or_null("/root/SubconsciousVoiceSystem")
	if voice == null and is_inside_tree() and get_tree() != null:
		voice = get_tree().get_first_node_in_group("subconscious_voice")
	if voice and voice.has_method("play_cue"):
		if _global_bins_tipped == 1:
			voice.call("play_cue", "trash_tip_1", true)
		elif _global_bins_tipped == 2:
			voice.call("play_cue", "trash_tip_2", true)
		elif _global_bins_tipped == 3:
			voice.call("play_cue", "trash_tip_3", true)

	bin_tipped.emit(global_position, contains_boss_key)


func _spill_garbage_items(tip_dir: Vector3) -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var right_dir := tip_dir.cross(Vector3.UP).normalized()
	var base_pos := global_position + tip_dir * 0.56

	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() and get_tree() != null else null
	var chef_node: ChefController = null
	if is_inside_tree() and get_tree() != null:
		var search_root := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		if search_root != null:
			chef_node = search_root.find_child("ChefAI", true, false) as ChefController

	# 1. Pebble
	var pebble := PEBBLE_SCRIPT.new() as Node3D
	pebble.name = "%s_Pebble_%d" % [bin_id, randi() % 1000]
	pebble.position = base_pos + right_dir * -0.24 + Vector3(0.0, 0.08, 0.0)
	parent_node.add_child(pebble)
	if _mouse != null and pebble.has_method("bind_mouse"):
		pebble.bind_mouse(_mouse)
	if hud:
		if pebble.has_signal("item_picked_up") and hud.has_method("add_inventory_item"):
			pebble.connect("item_picked_up", hud.add_inventory_item)
		if pebble.has_signal("item_dropped") and hud.has_method("remove_inventory_item"):
			pebble.connect("item_dropped", hud.remove_inventory_item)
	_spawned_loot.append(pebble)

	# 2. Crumpled Paper (generic CarryableItem trash)
	var paper := CARRYABLE_SCRIPT.new() as Node3D
	paper.name = "%s_Paper_%d" % [bin_id, randi() % 1000]
	paper.set("display_name", "Giấy lộn")
	paper.set("hud_icon", "📄")
	paper.position = base_pos + tip_dir * 0.16 + Vector3(0.0, 0.08, 0.0)
	var pmesh := MeshInstance3D.new()
	var psph := SphereMesh.new()
	psph.radius = 0.075
	psph.height = 0.13
	psph.radial_segments = 6
	psph.rings = 3
	pmesh.mesh = psph
	pmesh.material_override = _make_mat(Color(0.92, 0.90, 0.84), 0.90, 0.0)
	paper.add_child(pmesh)
	parent_node.add_child(paper)
	if _mouse != null and paper.has_method("bind_mouse"):
		paper.bind_mouse(_mouse)
	if hud:
		if paper.has_signal("item_picked_up") and hud.has_method("add_inventory_item"):
			paper.connect("item_picked_up", hud.add_inventory_item)
		if paper.has_signal("item_dropped") and hud.has_method("remove_inventory_item"):
			paper.connect("item_dropped", hud.remove_inventory_item)
	_spawned_loot.append(paper)

	# 3. Banana Peel
	var banana := BANANA_SCRIPT.new() as Node3D
	banana.name = "%s_Banana_%d" % [bin_id, randi() % 1000]
	banana.position = base_pos + right_dir * 0.24 + Vector3(0.0, 0.08, 0.0)
	parent_node.add_child(banana)
	if banana.has_method("bind_targets"):
		banana.call("bind_targets", _mouse, chef_node)
	elif _mouse != null and banana.has_method("bind_mouse"):
		banana.bind_mouse(_mouse)
	if hud:
		if banana.has_signal("peel_picked_up") and hud.has_method("add_inventory_item"):
			banana.connect("peel_picked_up", hud.add_inventory_item)
		if banana.has_signal("peel_dropped") and hud.has_method("remove_inventory_item"):
			banana.connect("peel_dropped", hud.remove_inventory_item)
	_spawned_loot.append(banana)

	# 4. Boss Key (ONLY if this bin was randomly assigned contains_boss_key!)
	if contains_boss_key:
		var puzzle := get_tree().get_first_node_in_group("puzzle_system")
		if puzzle and puzzle.has_method("spawn_spilled_boss_key"):
			puzzle.spawn_spilled_boss_key(base_pos + tip_dir * 0.52 + Vector3(0.0, 0.10, 0.0))

	# 5. Illustrated Safe Manual Note (ONLY if this bin was randomly assigned contains_safe_manual!)
	if contains_safe_manual:
		var manual := SAFE_MANUAL_SCRIPT.new() as Node3D
		manual.name = "%s_SafeManual" % bin_id
		manual.position = base_pos + tip_dir * 0.44 + right_dir * -0.18 + Vector3(0.0, 0.01, 0.0)
		manual.rotation_degrees = Vector3(0.0, randf_range(-28.0, 28.0), 0.0)
		parent_node.add_child(manual)
		if _mouse != null and manual.has_method("bind_mouse"):
			manual.bind_mouse(_mouse)
		_spawned_loot.append(manual)


func clean_up_by_chef() -> void:
	chef_noticed = false
	_stand_upright_refill()


func _stand_upright_refill() -> void:
	is_tipped = false
	chef_noticed = false
	if _bin_pivot != null:
		_bin_pivot.rotation = Vector3.ZERO
	if _solid_col != null:
		_solid_col.disabled = false


func reset_bin(assign_boss_key: bool = false, assign_safe_manual: bool = false) -> void:
	contains_boss_key = assign_boss_key
	contains_safe_manual = assign_safe_manual
	is_tipped = false
	chef_noticed = false
	_refill_timer = 0.0
	if _bin_pivot != null:
		_bin_pivot.rotation = Vector3.ZERO
	if _solid_col != null:
		_solid_col.disabled = false
	for item in _spawned_loot:
		if is_instance_valid(item):
			item.queue_free()
	_spawned_loot.clear()
