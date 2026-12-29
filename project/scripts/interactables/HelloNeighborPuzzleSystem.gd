extends Node3D
class_name HelloNeighborPuzzleSystem
## Hello Neighbor-style emergent physics & layered-gating puzzle loop:
## 1) Pushable wooden step crates & breakable/crashable kitchen props (lure Chef via SoundEventBus).
## 2) Visual glowing power wire running from the Royal Cheese Vault on the Prep Island to a high Wall Breaker.
## 3) Player pushes a wooden crate under the breaker to jump up and flip it (disables electric lock + emits loud click).
## 4) Player sneaks / lures Chef out of Living Room to grab the Brass Key.
## 5) Player unlocks the 2-layer Vault on the Prep Island to steal the Royal Cheese (+3 food).

signal prompt_requested(text: String, duration: float)
signal power_state_changed(is_power_on: bool)
signal heavy_cheese_spawned(item: HeavyFoodItem)
signal inventory_item_picked(icon: String, label: String)
signal inventory_item_consumed(label_substring: String)

const POTTED_PLANT_SCRIPT := preload("res://scripts/interactables/PottedPlantProp.gd")
const TRASH_BIN_SCRIPT := preload("res://scripts/interactables/TippingTrashBinProp.gd")
const HOTPOT_SCRIPT := preload("res://scripts/interactables/HotpotProp.gd")
const GAS_CANISTER_SCRIPT := preload("res://scripts/interactables/GasCanisterProp.gd")
const OFFICE_PC_SCRIPT := preload("res://scripts/interactables/OfficeComputerProp.gd")
const ROGUE_VACUUM_SCRIPT := preload("res://scripts/interactables/RogueVacuumProp.gd")
const KEY_CARRYABLE_SCRIPT := preload("res://scripts/interactables/KeyCarryableItem.gd")
const LIGHTER_SCRIPT := preload("res://scripts/interactables/LighterItem.gd")
const MEMORY_ECHO_SCRIPT := preload("res://scripts/interactables/MemoryEchoProp.gd")
const SINK_FAUCET_SCRIPT := preload("res://scripts/interactables/SinkFaucetProp.gd")
const MOUSE_TRAP_SCRIPT := preload("res://scripts/interactables/MouseTrapProp.gd")

var _mouse: MouseController = null
var _chef: ChefController = null

# Puzzle state
var breaker_locked: bool = true
var has_breaker_key: bool = false
var has_robot_battery: bool = false
var has_royal_cheese_in_bag: bool = false
var back_door_unlocked: bool = false
var power_cut: bool = false
var has_brass_key: bool = false
var vault_opened: bool = false
var blackout_count: int = 0
var _first_key_voice_played: bool = false
var _chef_restore_timer: float = 0.0
var _chef_recall_cooldown: float = 0.0

# Interactive world anchors (aligned with RestaurantMapBuilder floor plan)
@export var breaker_interact_reach: float = 2.0
const KEY_SPAWN_POOL: Array[Dictionary] = [
	{ "label": "Thùng rác Bàn Ăn Bắc Tây", "pos": Vector3(-10.8, 0.10, -9.6) },
	{ "label": "Thùng rác Bàn Ăn Bắc Đông", "pos": Vector3(-5.6, 0.10, -5.2) },
	{ "label": "Thùng rác Bàn Ăn Nam Tây", "pos": Vector3(-10.8, 0.10, 5.8) },
	{ "label": "Thùng rác Bàn Ăn Nam Đông", "pos": Vector3(-5.6, 0.10, 9.8) },
]

static var _last_safe_key_bin_idx: int = -1

const BREAKER_KEY_FIXED_POS: Vector3 = Vector3(12.35, 1.12, 10.65)

var _breaker_pos: Vector3 = Vector3(13.4, 1.05, -12.35)
var _breaker_stand_pos: Vector3 = Vector3(13.4, 0.0, -10.75)
var _breaker_key_pos: Vector3 = BREAKER_KEY_FIXED_POS
var _breaker_key_location_label: String = "Bàn Quản Lý (Phải)"
var _key_pos: Vector3 = Vector3(-10.8, 0.10, -9.6)
var _key_location_label: String = "Thùng rác Phòng Ăn"
var _vault_pos: Vector3 = Vector3(15.1, 0.0, 9.6)

# Visual refs updated dynamically
var _breaker_lever: Node3D = null
var _breaker_door_pivot: Node3D = null
var _breaker_padlock: Node3D = null
var _breaker_led_mat: StandardMaterial3D = null
var _wire_mat: StandardMaterial3D = null
var _vault_power_led_mat: StandardMaterial3D = null
var _vault_key_led_mat: StandardMaterial3D = null
var _vault_mode_lbl: Label3D = null
var _vault_cage_bars: Node3D = null
var _vault_cheese: Node3D = null
var _key_node: Node3D = null
var _breaker_key_node: Node3D = null
var _lighter_node: Node3D = null
var _breaker_prompt_lbl: Label3D = null
var _breaker_key_prompt_lbl: Label3D = null
var _boss_key_prompt_lbl: Label3D = null
var _vault_prompt_lbl: Label3D = null
var _dining_trash_bins: Array[Node] = []
var _all_trash_bins: Array[Node] = []
var _all_potted_plants: Array[Node] = []
var _hotpot_node: Node = null
var _gas_canister: Node = null
var _office_pc: Node = null
var _rogue_vacuum: Node = null
var spawned_royal_cheese: HeavyFoodItem = null

var _active_prompt: String = ""
var _spin_time: float = 0.0


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse
	var props_root := get_node_or_null("PushableProps")
	if props_root:
		for child in props_root.get_children():
			if child.has_method("bind_mouse"):
				child.call("bind_mouse", _mouse)
	for b in _all_trash_bins:
		if is_instance_valid(b) and b.has_method("bind_mouse"):
			b.call("bind_mouse", _mouse)
	for p in _all_potted_plants:
		if is_instance_valid(p) and p.has_method("bind_mouse"):
			p.call("bind_mouse", _mouse)
	for extra in [_gas_canister, _office_pc, _rogue_vacuum, _key_node, _breaker_key_node, _lighter_node]:
		if is_instance_valid(extra) and extra.has_method("bind_mouse"):
			extra.call("bind_mouse", _mouse)


func bind_chef(chef: ChefController) -> void:
	_chef = chef


func _ready() -> void:
	add_to_group("puzzle_system")
	_spawn_pushable_props()
	_spawn_kitchen_puzzle_props()
	_build_power_breaker()
	_build_visual_power_wire()
	_build_brass_key()
	_build_breaker_spare_key()
	_build_royal_cheese_vault()
	_place_breaker_key_fixed()
	randomize_key_location()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_puzzle_state):
		gm.run_reset.connect(reset_puzzle_state)


func get_reserved_key_positions() -> Array[Vector3]:
	return [_breaker_key_pos, _key_pos, _vault_pos]


func _place_breaker_key_fixed() -> void:
	_breaker_key_pos = BREAKER_KEY_FIXED_POS
	_breaker_key_location_label = "Bàn Quản Lý (Phải)"
	if _breaker_key_node and is_instance_valid(_breaker_key_node):
		if _breaker_key_node.get_parent() != self:
			_breaker_key_node.reparent(self, false)
		_breaker_key_node.rotation = Vector3.ZERO
		if "_fall_vel" in _breaker_key_node:
			_breaker_key_node.set("_fall_vel", Vector3.ZERO)
		if _breaker_key_node.has_method("reveal_at_world_pos"):
			_breaker_key_node.call("reveal_at_world_pos", _breaker_key_pos)
		else:
			_breaker_key_node.visible = true
			_breaker_key_node.position = _breaker_key_pos


func randomize_key_location(custom_seed: int = -1) -> Vector3:
	if _dining_trash_bins.is_empty():
		return _key_pos
	var rng := RandomNumberGenerator.new()
	if custom_seed >= 0:
		rng.seed = custom_seed
	else:
		rng.randomize()
	var chosen_idx := rng.randi_range(0, _dining_trash_bins.size() - 1)
	if custom_seed < 0 and _dining_trash_bins.size() > 1 and chosen_idx == _last_safe_key_bin_idx:
		chosen_idx = (chosen_idx + rng.randi_range(1, _dining_trash_bins.size() - 1)) % _dining_trash_bins.size()
	_last_safe_key_bin_idx = chosen_idx
	var manual_idx := chosen_idx
	if _dining_trash_bins.size() > 1:
		manual_idx = (chosen_idx + rng.randi_range(1, _dining_trash_bins.size() - 1)) % _dining_trash_bins.size()
	for i in _dining_trash_bins.size():
		var bin := _dining_trash_bins[i]
		if is_instance_valid(bin) and bin.has_method("reset_bin"):
			bin.call("reset_bin", i == chosen_idx, i == manual_idx)
	var chosen_bin := _dining_trash_bins[chosen_idx] as Node3D
	if chosen_bin != null:
		_key_pos = chosen_bin.position + Vector3(0.0, 0.12, 0.0)
		_key_location_label = "Thùng rác Phòng Ăn"
	if _key_node and is_instance_valid(_key_node):
		_key_node.visible = false
		_key_node.position = _key_pos
		if "carry_state" in _key_node:
			_key_node.set("carry_state", CarryableItem.CarryState.ON_GROUND)
	return _key_pos


func spawn_spilled_boss_key(world_pos: Vector3) -> void:
	if vault_opened:
		return
	_key_pos = world_pos
	if _key_node and is_instance_valid(_key_node):
		if _key_node.has_method("reveal_at_world_pos"):
			_key_node.call("reveal_at_world_pos", world_pos)
		else:
			_key_node.global_position = world_pos
			_key_node.visible = true


func _snap_key_to_physical_surface() -> void:
	if _key_node == null or not is_instance_valid(_key_node) or not is_inside_tree() or get_world_3d() == null:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(_key_pos.x, _key_pos.y + 0.45, _key_pos.z),
		Vector3(_key_pos.x, -0.5, _key_pos.z),
		1
	)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"] as Vector3
		if hit_pos.y >= -0.05:
			_key_pos = Vector3(_key_pos.x, hit_pos.y + 0.04, _key_pos.z)
			_key_node.global_position = _key_pos


func reset_puzzle_state() -> void:
	CarryableItem.clear_carried_reference()
	breaker_locked = true
	has_breaker_key = false
	has_robot_battery = false
	has_royal_cheese_in_bag = false
	back_door_unlocked = false
	power_cut = false
	has_brass_key = false
	vault_opened = false
	blackout_count = 0
	_first_key_voice_played = false
	_dark_kitchen_joke_played = false
	_safe_pin_joke_played = false
	_royal_cheese_joke_played = false
	_chef_restore_timer = 0.0
	_chef_recall_cooldown = 0.0
	_active_prompt = ""
	_hide_all_3d_prompts()
	prompt_requested.emit("", 0.0)
	POTTED_PLANT_SCRIPT.reset_global_counter()
	TRASH_BIN_SCRIPT.reset_global_counter()
	for p in _all_potted_plants:
		if is_instance_valid(p) and p.has_method("reset_plant"):
			p.call("reset_plant")
	for b in _all_trash_bins:
		if is_instance_valid(b) and b.has_method("reset_bin"):
			b.call("reset_bin", false, false)
	if is_instance_valid(_hotpot_node) and _hotpot_node.has_method("reset_hotpot"):
		_hotpot_node.call("reset_hotpot")
	if is_instance_valid(_gas_canister) and _gas_canister.has_method("reset_canister"):
		_gas_canister.call("reset_canister")
	if is_instance_valid(_office_pc) and _office_pc.has_method("reset_computer"):
		_office_pc.call("reset_computer")
	if is_instance_valid(_rogue_vacuum) and _rogue_vacuum.has_method("reset_robot"):
		_rogue_vacuum.call("reset_robot")
	if is_inside_tree() and get_tree() != null:
		for blk in get_tree().get_nodes_in_group("back_door_blockers"):
			if not is_instance_valid(blk):
				continue
			if blk is CSGShape3D:
				(blk as CSGShape3D).visible = true
				(blk as CSGShape3D).use_collision = true
			elif blk is StaticBody3D:
				(blk as StaticBody3D).visible = true
				(blk as StaticBody3D).collision_layer = 1
		var root_r := get_tree().current_scene
		if root_r != null:
			var back_exit_r := root_r.find_child("Escape_BackDoor", true, false)
			if back_exit_r != null:
				back_exit_r.set("is_unlocked", false)
	_place_breaker_key_fixed()
	randomize_key_location()
	if _breaker_door_pivot:
		_breaker_door_pivot.rotation_degrees.y = 0.0
	if _breaker_padlock:
		_breaker_padlock.visible = true
	if _breaker_lever:
		_breaker_lever.rotation_degrees.x = -38.0
	if _breaker_led_mat:
		_breaker_led_mat.albedo_color = Color(1.0, 0.22, 0.12)
		_breaker_led_mat.emission = Color(1.0, 0.18, 0.10)
	if _wire_mat:
		_wire_mat.albedo_color = Color(1.0, 0.78, 0.14)
		_wire_mat.emission = Color(1.0, 0.68, 0.08)
		_wire_mat.emission_energy_multiplier = 1.8
	if _vault_power_led_mat:
		_vault_power_led_mat.albedo_color = Color(1.0, 0.22, 0.12)
		_vault_power_led_mat.emission = Color(1.0, 0.18, 0.10)
	if _vault_key_led_mat:
		_vault_key_led_mat.albedo_color = Color(1.0, 0.22, 0.12)
		_vault_key_led_mat.emission = Color(1.0, 0.18, 0.10)
	if _breaker_key_node and is_instance_valid(_breaker_key_node):
		if _breaker_key_node.get_parent() != self:
			_breaker_key_node.reparent(self, false)
		_breaker_key_node.rotation = Vector3.ZERO
		if "_fall_vel" in _breaker_key_node:
			_breaker_key_node.set("_fall_vel", Vector3.ZERO)
		if _breaker_key_node.has_method("reveal_at_world_pos"):
			_breaker_key_node.call("reveal_at_world_pos", _breaker_key_pos)
		else:
			_breaker_key_node.visible = true
			_breaker_key_node.position = _breaker_key_pos
	if _key_node and is_instance_valid(_key_node):
		if _key_node.get_parent() != self:
			_key_node.reparent(self, false)
		_key_node.rotation = Vector3.ZERO
		if "_fall_vel" in _key_node:
			_key_node.set("_fall_vel", Vector3.ZERO)
		_key_node.visible = false
		_key_node.position = _key_pos
		if "carry_state" in _key_node:
			_key_node.set("carry_state", CarryableItem.CarryState.ON_GROUND)
	if _lighter_node and is_instance_valid(_lighter_node):
		if _lighter_node.get_parent() != self:
			_lighter_node.reparent(self, false)
		_lighter_node.rotation = Vector3.ZERO
		if "_fall_vel" in _lighter_node:
			_lighter_node.set("_fall_vel", Vector3.ZERO)
		_lighter_node.visible = false
		_lighter_node.position = _vault_pos + Vector3(-0.42, 0.10, 0.0)
		if "carry_state" in _lighter_node:
			_lighter_node.set("carry_state", CarryableItem.CarryState.ON_GROUND)
	if is_instance_valid(spawned_royal_cheese):
		spawned_royal_cheese.queue_free()
	spawned_royal_cheese = null
	if _vault_cage_bars:
		_vault_cage_bars.visible = true
	if _vault_cheese:
		_vault_cheese.visible = true
	if _vault_mode_lbl:
		_vault_mode_lbl.text = "ONLINE\nPIN MODE"
		_vault_mode_lbl.modulate = Color(0.45, 1.0, 0.62, 1.0)
	power_state_changed.emit(true)


func _is_carrying_key(target_key_id: String) -> bool:
	var carried := CarryableItem.get_carried_item()
	if carried != null and carried.is_in_group("carryable_keys"):
		return str(carried.get("key_id")) == target_key_id
	return false


func _process(delta: float) -> void:
	_spin_time += delta
	has_breaker_key = _is_carrying_key("breaker_key")
	has_brass_key = _is_carrying_key("safe_key")
	if _vault_cheese and _vault_cheese.visible:
		_vault_cheese.rotation.y = _spin_time * 1.1

	_update_chef_power_restore(delta)

	if _mouse == null or _mouse.is_caught or _mouse.is_struggling:
		return

	_evaluate_interactions()


func get_breaker_stand_position() -> Vector3:
	if is_inside_tree() and get_tree() != null:
		var m := get_tree().get_first_node_in_group("breaker_stand_points") as Node3D
		if m != null and is_instance_valid(m):
			return Vector3(m.global_position.x, 0.0, m.global_position.z)
	return _breaker_stand_pos


func _update_chef_power_restore(delta: float) -> void:
	if not power_cut or _chef == null or not is_instance_valid(_chef):
		_chef_restore_timer = 0.0
		return

	# If WiFi Vacuum Robot is actively rampaging on Chef, BLOCK Chef from restoring power!
	if _rogue_vacuum and is_instance_valid(_rogue_vacuum) and _rogue_vacuum.has_method("is_active") and bool(_rogue_vacuum.call("is_active")):
		_chef_restore_timer = 0.0
		return

	# Trigger WiFi Vacuum Ambush BEFORE Chef can reach/flip the breaker!
	if _rogue_vacuum and is_instance_valid(_rogue_vacuum) and _rogue_vacuum.has_method("is_wifi_armed") and bool(_rogue_vacuum.call("is_wifi_armed")):
		if _chef.global_position.z < -6.65 and _chef.global_position.x >= 2.15:
			_chef_restore_timer = 0.0
			_rogue_vacuum.call("trigger_wifi_rampage", _chef)
			return

	# If Chef is busy chasing/grabbing/stunned, wait until he calms down
	if _chef.current_state in [ChefController.AIState.CHASE, ChefController.AIState.GRAB_ATTEMPT, ChefController.AIState.HIGH_GRAB_ATTEMPT, ChefController.AIState.HOLDING_PLAYER, ChefController.AIState.STUNNED]:
		_chef_restore_timer = 0.0
		return

	var stand_pos := get_breaker_stand_position()
	var dist_breaker := Vector2(_chef.global_position.x - _breaker_pos.x, _chef.global_position.z - _breaker_pos.z).length()
	var dist_stand := Vector2(_chef.global_position.x - stand_pos.x, _chef.global_position.z - stand_pos.z).length()
	var can_reach := dist_breaker <= breaker_interact_reach + 0.35 or dist_stand <= 1.15 or (_chef.is_stuck and dist_breaker <= breaker_interact_reach + 0.55)
	if can_reach:
		_chef_restore_timer += delta
		if _chef_restore_timer >= 4.0:
			_trigger_restore_power_by_chef()
	else:
		_chef_restore_timer = maxf(_chef_restore_timer - delta * 0.5, 0.0)
		_chef_recall_cooldown -= delta
		if _chef_recall_cooldown <= 0.0 and _chef.current_state in [ChefController.AIState.PATROL, ChefController.AIState.SEARCH, ChefController.AIState.CROSS_ROOM_SEARCH]:
			_chef_recall_cooldown = 3.0
			_chef.send_to_breaker(_breaker_pos, stand_pos)


func _hide_all_3d_prompts() -> void:
	for lbl in [_breaker_prompt_lbl, _breaker_key_prompt_lbl, _boss_key_prompt_lbl, _vault_prompt_lbl]:
		if lbl and is_instance_valid(lbl):
			lbl.visible = false


func _show_3d_prompt(lbl: Label3D, txt: String) -> void:
	if lbl and is_instance_valid(lbl):
		var am := get_node_or_null("/root/AudioManager")
		lbl.text = str(am.call("format_prompt_text", txt)) if (am and am.has_method("format_prompt_text") and not txt.is_empty()) else txt
		lbl.visible = not txt.is_empty()


func _evaluate_interactions() -> void:
	var mpos := _mouse.global_position
	var new_prompt := ""
	_hide_all_3d_prompts()

	# 1. Wall Power Breaker (2-State Lockable Box — MUST be INSIDE Storage!)
	var am_loc := get_node_or_null("/root/AudioManager")
	var inside_storage := mpos.z > -12.45
	var dist_breaker := mpos.distance_to(_breaker_pos)
	if not power_cut and inside_storage and dist_breaker <= 1.15 and _has_clear_los_to_breaker(mpos):
		if InteractableBase.report_prompt_candidate(self, dist_breaker):
			if mpos.y < 0.30:
				new_prompt = str(am_loc.call("tr_pair", "[Quá cao — Kê thùng gỗ]", "[Too high — Stack a crate]")) if (am_loc and am_loc.has_method("tr_pair")) else "[Quá cao — Kê thùng gỗ]"
				_show_3d_prompt(_breaker_prompt_lbl, new_prompt)
			elif breaker_locked:
				if _is_carrying_key("breaker_key"):
					new_prompt = str(am_loc.call("tr_pair", "[E] Mở khóa Cầu Dao", "[E] Unlock Breaker")) if (am_loc and am_loc.has_method("tr_pair")) else "[E] Mở khóa Cầu Dao"
					_show_3d_prompt(_breaker_prompt_lbl, new_prompt)
					if Input.is_action_just_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
						_trigger_unlock_breaker()
						return
				else:
					new_prompt = str(am_loc.call("tr_pair", "[Khóa: Cần Chìa Xanh]", "[Locked: Need Blue Key]")) if (am_loc and am_loc.has_method("tr_pair")) else "[Khóa: Cần Chìa Xanh]"
					_show_3d_prompt(_breaker_prompt_lbl, new_prompt)
			else:
				new_prompt = str(am_loc.call("tr_pair", "[E] Gạt Cầu Dao", "[E] Flip Breaker")) if (am_loc and am_loc.has_method("tr_pair")) else "[E] Gạt Cầu Dao"
				_show_3d_prompt(_breaker_prompt_lbl, new_prompt)
				if Input.is_action_just_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
					_trigger_cut_power()
					return

	# 2. 2-Mode Smart Royal Cheese Safe (Online = PIN Mode, Offline = Mechanical Backup Key Mode!)
	elif not vault_opened and mpos.distance_to(_vault_pos) <= 1.55:
		var dist_v := mpos.distance_to(_vault_pos)
		if InteractableBase.report_prompt_candidate(self, dist_v):
			if not power_cut:
				new_prompt = str(am_loc.call("tr_pair", "[Két Sắt: Chế độ Online — Yêu cầu Mật Khẩu]", "[Safe: Online Mode — PIN Required]")) if (am_loc and am_loc.has_method("tr_pair")) else "[Két Sắt: Chế độ Online — Yêu cầu Mật Khẩu]"
				if not _safe_pin_joke_played:
					_safe_pin_joke_played = true
					_play_narrator_joke("safe_online_pin_joke")
			elif not _is_carrying_key("safe_key"):
				new_prompt = str(am_loc.call("tr_pair", "[Két Sắt Offline — Cần Chìa Vàng]", "[Safe Offline — Need Gold Key]")) if (am_loc and am_loc.has_method("tr_pair")) else "[Két Sắt Offline — Cần Chìa Vàng]"
			else:
				new_prompt = str(am_loc.call("tr_pair", "[E] Mở Két Sắt!", "[E] Open Safe!")) if (am_loc and am_loc.has_method("tr_pair")) else "[E] Mở Két Sắt!"
				_show_3d_prompt(_vault_prompt_lbl, new_prompt)
				if Input.is_action_just_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
					_trigger_open_vault()
					return
			_show_3d_prompt(_vault_prompt_lbl, new_prompt)

	# 3. Contextual narrator jokes: Entering darkened Kitchen (first time) & approaching Royal Cheese!
	if power_cut and not _dark_kitchen_joke_played:
		if mpos.x >= 2.2 and mpos.x <= 15.8 and mpos.z >= -6.3 and mpos.z <= 3.3:
			_dark_kitchen_joke_played = true
			_play_narrator_joke("kitchen_dark_first_time")
	if not vault_opened and power_cut and not _royal_cheese_joke_played:
		if mpos.distance_to(_vault_pos) <= 2.20:
			_royal_cheese_joke_played = true
			_play_narrator_joke("royal_cheese_close_joke")

	if new_prompt != _active_prompt:
		_active_prompt = new_prompt
		prompt_requested.emit(new_prompt, 0.0)


var _dark_kitchen_joke_played: bool = false
var _safe_pin_joke_played: bool = false
var _royal_cheese_joke_played: bool = false


func _play_narrator_joke(cue_id: String) -> void:
	var voice := get_node_or_null("/root/SubconsciousVoiceSystem")
	if voice == null and is_inside_tree() and get_tree() != null:
		voice = get_tree().get_first_node_in_group("subconscious_voice")
	if voice and voice.has_method("play_cue"):
		voice.call("play_cue", cue_id, false)


func _play_first_key_voice() -> void:
	if _first_key_voice_played:
		return
	_first_key_voice_played = true
	var voice := get_node_or_null("/root/SubconsciousVoiceSystem")
	if voice == null and is_inside_tree() and get_tree() != null:
		voice = get_tree().get_first_node_in_group("subconscious_voice")
	if voice and voice.has_method("play_cue"):
		voice.call("play_cue", "key_first_pickup", true)


func _trigger_pickup_breaker_key() -> void:
	has_breaker_key = true
	if _breaker_key_node:
		_breaker_key_node.visible = false
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.14)
	_play_first_key_voice()
	_active_prompt = ""
	inventory_item_picked.emit("🗝️", "Chìa Khóa Cầu Dao (Mở tủ điện)")
	prompt_requested.emit("", 0.0)


func _trigger_unlock_breaker() -> void:
	breaker_locked = false
	if _breaker_key_node and is_instance_valid(_breaker_key_node) and _breaker_key_node.has_method("consume_key"):
		_breaker_key_node.call("consume_key")
	if _breaker_padlock:
		_breaker_padlock.visible = false
	if _breaker_door_pivot:
		var tw := create_tween()
		tw.tween_property(_breaker_door_pivot, "rotation_degrees:y", -115.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", _breaker_pos, 10.0, -2.0, 0.05, 1.15)
	_active_prompt = ""
	inventory_item_consumed.emit("Chìa Xanh")
	prompt_requested.emit("", 0.0)


func _has_clear_los_to_breaker(mpos: Vector3) -> bool:
	if not is_inside_tree() or get_world_3d() == null or get_world_3d().direct_space_state == null:
		return true
	var from_p := mpos + Vector3(0.0, 0.16, 0.0)
	var to_p := _breaker_pos + Vector3(0.0, 0.0, 0.18)
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()


func _trigger_cut_power() -> void:
	power_cut = true
	blackout_count += 1
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set("blackout_count", blackout_count)
	_chef_restore_timer = 0.0
	_chef_recall_cooldown = 6.0
	if _breaker_lever:
		_breaker_lever.rotation_degrees.x = 42.0
	if _breaker_led_mat:
		_breaker_led_mat.albedo_color = Color(0.25, 0.95, 0.45)
		_breaker_led_mat.emission = Color(0.20, 0.95, 0.40)
	if _wire_mat:
		_wire_mat.albedo_color = Color(0.25, 0.88, 0.45)
		_wire_mat.emission = Color(0.18, 0.85, 0.38)
		_wire_mat.emission_energy_multiplier = 1.0
	if _vault_power_led_mat:
		_vault_power_led_mat.albedo_color = Color(0.25, 0.95, 0.45)
		_vault_power_led_mat.emission = Color(0.20, 0.95, 0.40)
	if _vault_mode_lbl and not vault_opened:
		_vault_mode_lbl.text = "OFFLINE\nKEY MODE"
		_vault_mode_lbl.modulate = Color(1.0, 0.80, 0.25, 1.0)

	power_state_changed.emit(false)

	# Hello Neighbor twist: flipping the heavy breaker cuts room power & draws the Chef straight to restore it!
	var sound_bus := get_node_or_null("/root/SoundEventBus")
	if sound_bus and sound_bus.has_method("emit_sound"):
		sound_bus.emit_sound(_breaker_pos, 20.0, 3.0, "breaker_clack")
	if _chef and is_instance_valid(_chef):
		var stand_pos := get_breaker_stand_position()
		if _chef.has_method("set_blackout_mode"):
			_chef.set_blackout_mode(true, _breaker_pos, stand_pos)
		elif _chef.has_method("set_blackout_active"):
			_chef.set_blackout_active(true)
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.32)

	_active_prompt = ""
	prompt_requested.emit("", 0.0)


func _trigger_restore_power_by_chef() -> void:
	power_cut = false
	_chef_restore_timer = 0.0
	if _breaker_lever:
		_breaker_lever.rotation_degrees.x = -38.0
	if _breaker_led_mat:
		_breaker_led_mat.albedo_color = Color(1.0, 0.22, 0.12)
		_breaker_led_mat.emission = Color(1.0, 0.18, 0.10)
	if _wire_mat:
		_wire_mat.albedo_color = Color(1.0, 0.78, 0.14)
		_wire_mat.emission = Color(1.0, 0.68, 0.08)
		_wire_mat.emission_energy_multiplier = 1.8
	if _vault_power_led_mat and not vault_opened:
		_vault_power_led_mat.albedo_color = Color(1.0, 0.22, 0.12)
		_vault_power_led_mat.emission = Color(1.0, 0.18, 0.10)
	if _vault_mode_lbl and not vault_opened:
		_vault_mode_lbl.text = "ONLINE\nPIN MODE"
		_vault_mode_lbl.modulate = Color(0.45, 1.0, 0.62, 1.0)

	power_state_changed.emit(true)
	if _chef and is_instance_valid(_chef):
		if _chef.has_method("set_blackout_mode"):
			_chef.set_blackout_mode(false)
		elif _chef.has_method("set_blackout_active"):
			_chef.set_blackout_active(false)
		if _chef.has_method("on_power_restored_at_breaker"):
			_chef.on_power_restored_at_breaker(_breaker_pos, blackout_count)
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.18)


func _trigger_pickup_key() -> void:
	has_brass_key = true
	if _key_node:
		_key_node.visible = false
	if _vault_key_led_mat:
		_vault_key_led_mat.albedo_color = Color(0.25, 0.95, 0.45)
		_vault_key_led_mat.emission = Color(0.20, 0.95, 0.40)
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.18)
	_play_first_key_voice()

	_active_prompt = ""
	inventory_item_picked.emit("🔑", "Chìa Khóa Đồng (Mở Két Sắt)")
	prompt_requested.emit("", 0.0)


func _trigger_open_vault() -> void:
	vault_opened = true
	has_royal_cheese_in_bag = true
	if _key_node and is_instance_valid(_key_node) and _key_node.has_method("consume_key"):
		_key_node.call("consume_key")
	if _vault_cage_bars:
		_vault_cage_bars.visible = false
	if _vault_cheese:
		_vault_cheese.visible = false
	if _vault_mode_lbl:
		_vault_mode_lbl.text = "OPENED"
		_vault_mode_lbl.modulate = Color(0.55, 1.0, 0.65, 1.0)

	# Reveal the real CarryableItem Brass Lighter right in front of the opened Safe!
	if _lighter_node and is_instance_valid(_lighter_node):
		var lighter_spot := _vault_pos + Vector3(-0.52, 0.08, 0.0)
		if _lighter_node.has_method("reveal_at_world_pos"):
			_lighter_node.call("reveal_at_world_pos", lighter_spot)
		else:
			_lighter_node.global_position = lighter_spot
			_lighter_node.visible = true

	# Put Royal Cheese DIRECTLY into Mouse's Inventory (NO heavy dragging, NO red alarm, Chef doesn't know!)
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		if gm.has_method("secure_royal_cheese"):
			gm.call("secure_royal_cheese", 0.0, 3)
		elif gm.has_method("add_food"):
			gm.call("add_food", 0.0, 3)
			gm.set("royal_cheese_secured", true)
		if gm.has_method("hit_stop"):
			gm.hit_stop(0.045, 0.06)

	var voice := get_node_or_null("/root/SubconsciousVoiceSystem")
	if voice == null and is_inside_tree() and get_tree() != null:
		voice = get_tree().get_first_node_in_group("subconscious_voice")
	if voice and voice.has_method("play_cue"):
		voice.call("play_cue", "royal_cheese_stolen", true)

	_active_prompt = ""
	inventory_item_consumed.emit("Chìa Vàng")
	inventory_item_picked.emit("👑", "Phô Mai Thượng Hạng (+3)")
	prompt_requested.emit("", 0.0)


func _spawn_pushable_props() -> void:
	var props_root := Node3D.new()
	props_root.name = "PushableProps"
	add_child(props_root)

	# 1) Pushable Step Crates (Storage crate uses cool industrial grey!)
	var crates := [
		{ "name": "Thùng gỗ tập đẩy (Bãi Rác)",     "pos": Vector3(6.2, 0.24, -14.8),   "size": Vector3(0.46, 0.44, 0.46), "col": Color(0.56, 0.35, 0.14) },
		{ "name": "Thùng kê chân (Kho Cầu Dao)",    "pos": Vector3(12.35, 0.24, -10.15), "size": Vector3(0.46, 0.44, 0.46), "col": Color(0.52, 0.55, 0.58) },
		{ "name": "Thùng gỗ kê chân (Đảo Bếp)",     "pos": Vector3(10.8, 0.24, 0.5),    "size": Vector3(0.46, 0.44, 0.46), "col": Color(0.56, 0.35, 0.14) },
		{ "name": "Hộp gỗ nhỏ (Quầy Order)",        "pos": Vector3(-3.2, 0.22, -0.5),   "size": Vector3(0.42, 0.40, 0.42), "col": Color(0.56, 0.35, 0.14) },
	]
	for c in crates:
		_create_box_prop(
			props_root,
			str(c["name"]),
			c["pos"] as Vector3,
			c["size"] as Vector3,
			c["col"] as Color,
			1.25,
			true
		)

	# 2) Pushable Distraction Props (push off tables/counters to crash & lure Chef!)
	var distractors := [
		# On Kitchen Prep Island (easy to knock onto floor to lure Chef!)
		{ "name": "Hũ gia vị thủy tinh", "pos": Vector3(9.6, 1.15, 0.25),   "r": 0.09, "h": 0.24, "col": Color(0.86, 0.58, 0.18), "mass": 0.55 },
		{ "name": "Lon đồ hộp đồng",     "pos": Vector3(7.9, 1.13, 0.85),   "r": 0.08, "h": 0.20, "col": Color(0.84, 0.62, 0.22), "mass": 0.60 },
		# On Kitchen East Counter
		{ "name": "Chai dầu ô-liu",      "pos": Vector3(15.1, 1.18, -1.2),  "r": 0.07, "h": 0.30, "col": Color(0.72, 0.52, 0.16), "mass": 0.50 },
		# On Dining Table near spawn so player can immediately push & test physics!
		{ "name": "Chai rượu Bàn Ăn",    "pos": Vector3(-7.0, 1.02, 5.8),   "r": 0.07, "h": 0.28, "col": Color(0.78, 0.56, 0.22), "mass": 0.45 },
		# Extra distraction props around Storage, Kitchen Counter, Service Hallway & Dining Hall
		{ "name": "Hũ đồ hộp Kho (Kệ Đông)", "pos": Vector3(15.25, 1.22, -9.60), "r": 0.09, "h": 0.22, "col": Color(0.82, 0.58, 0.24), "mass": 0.50 },
		{ "name": "Chai giấm Táo (Quầy Bếp)", "pos": Vector3(8.2, 1.14, -5.55),  "r": 0.07, "h": 0.26, "col": Color(0.76, 0.48, 0.18), "mass": 0.45 },
		{ "name": "Bình gốm Hành Lang",      "pos": Vector3(11.6, 0.14, 4.45),   "r": 0.10, "h": 0.28, "col": Color(0.72, 0.36, 0.22), "mass": 0.55 },
		{ "name": "Chai rượu vang Đỏ",       "pos": Vector3(-4.8, 1.02, -4.4),   "r": 0.07, "h": 0.28, "col": Color(0.68, 0.16, 0.18), "mass": 0.45 },
		# In North Trash Alley Tutorial + Foyer so player can test pushing right away!
		{ "name": "Lon thiếc Bãi Rác",   "pos": Vector3(3.8, 0.12, -14.2),  "r": 0.09, "h": 0.22, "col": Color(0.78, 0.56, 0.22), "mass": 0.45 },
		{ "name": "Lon thiếc cũ",        "pos": Vector3(-4.6, 0.12, -1.4),  "r": 0.09, "h": 0.22, "col": Color(0.78, 0.56, 0.22), "mass": 0.45 },
		{ "name": "Hũ mật ong gỗ",       "pos": Vector3(-4.4, 0.13, -0.9),  "r": 0.10, "h": 0.24, "col": Color(0.90, 0.64, 0.18), "mass": 0.50 },
	]
	for d in distractors:
		_create_cyl_prop(
			props_root,
			str(d["name"]),
			d["pos"] as Vector3,
			float(d["r"]),
			float(d["h"]),
			d["col"] as Color,
			float(d["mass"])
		)


func _create_box_prop(parent: Node3D, label: String, pos: Vector3, sz: Vector3, col: Color, m: float, step_crate: bool) -> PushableProp:
	var prop := PushableProp.new()
	prop.name = label.replace(" ", "_")
	prop.prop_display_name = label
	prop.push_mass = m
	prop.is_step_crate = step_crate
	prop.position = pos

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = sz
	shape.shape = box_shape
	prop.add_child(shape)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = sz
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.72
	_attach_ink_outline(mat)
	mi.material_override = mat
	prop.add_child(mi)

	# Decorative brass corner straps so step crates stand out visually
	if step_crate:
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(sz.x + 0.02, 0.05, sz.z + 0.02)
		strap.mesh = sm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.88, 0.65, 0.20)
		bmat.metallic = 0.8
		bmat.roughness = 0.3
		strap.material_override = bmat
		prop.add_child(strap)

	prop.prop_crashed.connect(_on_prop_crashed)
	if _mouse != null:
		prop.bind_mouse(_mouse)
	parent.add_child(prop)
	return prop


var _shared_outline_mat: ShaderMaterial = null


func _attach_ink_outline(mat: StandardMaterial3D) -> void:
	if _shared_outline_mat == null:
		var sh := load("res://shaders/ink_outline.gdshader") as Shader
		if sh == null:
			return
		_shared_outline_mat = ShaderMaterial.new()
		_shared_outline_mat.shader = sh
		_shared_outline_mat.set_shader_parameter("outline_color", Color(0.06, 0.04, 0.03, 1.0))
		_shared_outline_mat.set_shader_parameter("outline_width", 0.012)
	mat.next_pass = _shared_outline_mat


func _create_cyl_prop(parent: Node3D, label: String, pos: Vector3, radius: float, height: float, col: Color, m: float) -> PushableProp:
	var prop := PushableProp.new()
	prop.name = label.replace(" ", "_")
	prop.prop_display_name = label
	prop.push_mass = m
	prop.impact_noise_radius = 16.0
	prop.position = pos

	var shape := CollisionShape3D.new()
	var cyl_shape := CylinderShape3D.new()
	cyl_shape.radius = radius
	cyl_shape.height = height
	shape.shape = cyl_shape
	prop.add_child(shape)

	var mat_metal := StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.72, 0.70, 0.65)
	mat_metal.metallic = 0.75
	mat_metal.roughness = 0.30
	_attach_ink_outline(mat_metal)

	var mat_label := StandardMaterial3D.new()
	mat_label.albedo_color = col
	mat_label.metallic = 0.12
	mat_label.roughness = 0.52
	_attach_ink_outline(mat_label)

	var is_bottle := label.contains("Chai")
	if is_bottle:
		# Vintage glass bottle: main body + tapered neck + cork stopper
		var body_mi := MeshInstance3D.new()
		var body_m := CylinderMesh.new()
		body_m.top_radius = radius
		body_m.bottom_radius = radius
		body_m.height = height * 0.68
		body_m.radial_segments = 14
		body_mi.mesh = body_m
		body_mi.position.y = -height * 0.16
		body_mi.material_override = mat_label
		prop.add_child(body_mi)

		var neck_mi := MeshInstance3D.new()
		var neck_m := CylinderMesh.new()
		neck_m.top_radius = radius * 0.36
		neck_m.bottom_radius = radius * 0.56
		neck_m.height = height * 0.32
		neck_m.radial_segments = 12
		neck_mi.mesh = neck_m
		neck_mi.position.y = height * 0.30
		neck_mi.material_override = mat_label
		prop.add_child(neck_mi)

		var cork_mi := MeshInstance3D.new()
		var cork_m := CylinderMesh.new()
		cork_m.top_radius = radius * 0.32
		cork_m.bottom_radius = radius * 0.30
		cork_m.height = 0.045
		cork_m.radial_segments = 10
		cork_mi.mesh = cork_m
		cork_mi.position.y = height * 0.48
		cork_mi.material_override = mat_metal
		prop.add_child(cork_mi)
	else:
		# Detailed Vintage Tin Can / Jar: metallic body + 3 embossed ribs + top/bottom rims + wrapped paper label + recessed lid & pull-tab!
		var core_mi := MeshInstance3D.new()
		var core_m := CylinderMesh.new()
		core_m.top_radius = radius * 0.96
		core_m.bottom_radius = radius * 0.96
		core_m.height = height * 0.94
		core_m.radial_segments = 18
		core_mi.mesh = core_m
		core_mi.material_override = mat_metal
		prop.add_child(core_mi)

		# Wrapped paper label sleeve around middle of tin can
		var lbl_mi := MeshInstance3D.new()
		var lbl_m := CylinderMesh.new()
		lbl_m.top_radius = radius * 1.01
		lbl_m.bottom_radius = radius * 1.01
		lbl_m.height = height * 0.62
		lbl_m.radial_segments = 18
		lbl_m.cap_top = false
		lbl_m.cap_bottom = false
		lbl_mi.mesh = lbl_m
		lbl_mi.material_override = mat_label
		prop.add_child(lbl_mi)

		# Raised metal rims (top & bottom) + 3 embossed tin ribs
		for ry in [-height * 0.47, height * 0.47]:
			var rim_mi := MeshInstance3D.new()
			var rim_m := CylinderMesh.new()
			rim_m.top_radius = radius * 1.06
			rim_m.bottom_radius = radius * 1.06
			rim_m.height = 0.022
			rim_m.radial_segments = 18
			rim_mi.mesh = rim_m
			rim_mi.position.y = ry
			rim_mi.material_override = mat_metal
			prop.add_child(rim_mi)
		for rib_y in [-height * 0.18, 0.0, height * 0.18]:
			var rib_mi := MeshInstance3D.new()
			var rib_m := CylinderMesh.new()
			rib_m.top_radius = radius * 1.035
			rib_m.bottom_radius = radius * 1.035
			rib_m.height = 0.012
			rib_m.radial_segments = 18
			rib_mi.mesh = rib_m
			rib_mi.position.y = rib_y
			rib_mi.material_override = mat_metal
			prop.add_child(rib_mi)

		# Recessed dark lid interior + small pull-tab ring on top!
		var lid_mat := StandardMaterial3D.new()
		lid_mat.albedo_color = Color(0.36, 0.34, 0.30)
		lid_mat.metallic = 0.65
		lid_mat.roughness = 0.42
		var lid_mi := MeshInstance3D.new()
		var lid_m := CylinderMesh.new()
		lid_m.top_radius = radius * 0.84
		lid_m.bottom_radius = radius * 0.84
		lid_m.height = 0.012
		lid_m.radial_segments = 16
		lid_mi.mesh = lid_m
		lid_mi.position.y = height * 0.465
		lid_mi.material_override = lid_mat
		prop.add_child(lid_mi)

		var tab_mi := MeshInstance3D.new()
		var tab_m := BoxMesh.new()
		tab_m.size = Vector3(radius * 0.48, 0.014, radius * 0.28)
		tab_mi.mesh = tab_m
		tab_mi.position = Vector3(radius * 0.22, height * 0.485, 0.0)
		tab_mi.rotation_degrees = Vector3(0.0, 22.0, -14.0)
		tab_mi.material_override = mat_metal
		prop.add_child(tab_mi)

	prop.prop_crashed.connect(_on_prop_crashed)
	if _mouse != null:
		prop.bind_mouse(_mouse)
	parent.add_child(prop)
	return prop


func _on_prop_crashed(_world_pos: Vector3, _prop_name: String) -> void:
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.16)


func _spawn_kitchen_puzzle_props() -> void:
	var props_root := Node3D.new()
	props_root.name = "KitchenPuzzleProps"
	add_child(props_root)

	# 1) Low-poly Potted Plants (Dining Hall corners ONLY — clean Service Hallway & Janitor Closet!)
	var plant_spots := [
		{ "name": "Plant_DiningNW", "pos": Vector3(-14.6, 0.0, -11.4) },
		{ "name": "Plant_DiningSW", "pos": Vector3(-14.6, 0.0, 9.2) },
		{ "name": "Plant_DiningNE", "pos": Vector3(-5.0, 0.0, -11.6) },
		{ "name": "Plant_DiningSE", "pos": Vector3(-3.2, 0.0, 11.4) },
		{ "name": "Plant_DiningMid", "pos": Vector3(-1.2, 0.0, -6.5) },
	]
	for ps in plant_spots:
		var plant := POTTED_PLANT_SCRIPT.new() as Node3D
		plant.name = str(ps["name"])
		plant.position = ps["pos"] as Vector3
		props_root.add_child(plant)
		if _mouse != null and plant.has_method("bind_mouse"):
			plant.call("bind_mouse", _mouse)
		_all_potted_plants.append(plant)

	# 2) Tipping Trash Bins beside Dining Hall tables (ONE randomly holds the Boss Key!)
	var dining_bins := [
		{ "id": "bin_dining_nw", "pos": Vector3(-10.8, 0.0, -9.6) },
		{ "id": "bin_dining_ne", "pos": Vector3(-5.6, 0.0, -5.2) },
		{ "id": "bin_dining_sw", "pos": Vector3(-10.8, 0.0, 5.8) },
		{ "id": "bin_dining_se", "pos": Vector3(-5.6, 0.0, 9.8) },
	]
	for db in dining_bins:
		var bin := TRASH_BIN_SCRIPT.new() as Node3D
		bin.name = str(db["id"])
		bin.set("bin_id", str(db["id"]))
		bin.position = db["pos"] as Vector3
		props_root.add_child(bin)
		if _mouse != null and bin.has_method("bind_mouse"):
			bin.call("bind_mouse", _mouse)
		_dining_trash_bins.append(bin)
		_all_trash_bins.append(bin)

	# 3) Kitchen Trash Bin beside Stove (auto-refills every 35s so mouse always has trash for Hotpot!)
	var kbin := TRASH_BIN_SCRIPT.new() as Node3D
	kbin.name = "bin_kitchen_stove"
	kbin.set("bin_id", "bin_kitchen_stove")
	kbin.set("auto_refill_seconds", 35.0)
	kbin.position = Vector3(3.6, 0.0, -5.6)
	props_root.add_child(kbin)
	if _mouse != null and kbin.has_method("bind_mouse"):
		kbin.call("bind_mouse", _mouse)
	_all_trash_bins.append(kbin)

	# 4) Single functional Boiling Copper Hotpot directly on Kitchen Stove burner (sabotage + Ending 5: Yummy!)
	var hotpot := HOTPOT_SCRIPT.new() as Node3D
	hotpot.name = "KitchenHotpot"
	hotpot.position = Vector3(5.15, 1.10, -5.85)
	props_root.add_child(hotpot)
	_hotpot_node = hotpot

	# 5) Back Door Break Route 1 — Gas Canister tucked realistically beside Kitchen Stove East end
	var gas := GAS_CANISTER_SCRIPT.new() as Node3D
	gas.name = "KitchenGasCanister"
	gas.position = Vector3(10.85, 0.0, -5.85)
	props_root.add_child(gas)
	if _mouse != null and gas.has_method("bind_mouse"):
		gas.call("bind_mouse", _mouse)
	gas.connect("back_door_busted", _on_back_door_busted)
	_gas_canister = gas

	# 6) Boss Office PC -> Arms WiFi Vacuum Robot Overdrive (no back-door bust!)
	var pc := OFFICE_PC_SCRIPT.new() as Node3D
	pc.name = "BossOfficePC"
	pc.position = Vector3(11.4, 1.07, 10.45)
	props_root.add_child(pc)
	if _mouse != null and pc.has_method("bind_mouse"):
		pc.call("bind_mouse", _mouse)
	_office_pc = pc

	# 7) WiFi Vacuum Robot parked UNDER Storage Shelf 2 (knocks Chef out for 3 min when PC armed + power restored!)
	var bot := ROGUE_VACUUM_SCRIPT.new() as Node3D
	bot.name = "StorageRogueVacuum"
	bot.position = Vector3(9.8, 0.0, -11.90)
	props_root.add_child(bot)
	if _mouse != null and bot.has_method("bind_mouse"):
		bot.call("bind_mouse", _mouse)
	if bot.has_method("bind_puzzle_system"):
		bot.call("bind_puzzle_system", self)
	_rogue_vacuum = bot
	pc.connect("pc_wifi_armed", func():
		if _rogue_vacuum and is_instance_valid(_rogue_vacuum) and _rogue_vacuum.has_method("arm_wifi_override"):
			_rogue_vacuum.call("arm_wifi_override")
	)

	# 8) Lighter spawned hidden until Boss Safe is opened!
	var lighter := LIGHTER_SCRIPT.new() as Node3D
	lighter.name = "SafeBrassLighter"
	lighter.position = _vault_pos + Vector3(-0.52, 0.08, 0.0)
	lighter.visible = false
	props_root.add_child(lighter)
	if _mouse != null and lighter.has_method("bind_mouse"):
		lighter.call("bind_mouse", _mouse)
	if lighter.has_signal("item_picked_up"):
		lighter.connect("item_picked_up", func(ic: String, lb: String): inventory_item_picked.emit(ic, lb))
	if lighter.has_signal("item_dropped"):
		lighter.connect("item_dropped", func(lb: String): inventory_item_consumed.emit(lb))

	# 9) 4 Prologue-to-Act-1 Memory Echoes — placed strictly on verified furniture in all 4 main rooms
	#    (Boss Office, Dining Hall, Storage Room, Kitchen) + physics-snapped flush onto each surface!
	var echo_specs := [
		{
			"id": "memory_newspaper", "kind": "newspaper", "cue": "memory_echo_1",
			"vi": "Tờ báo vụ tai nạn", "en": "Crash Newspaper",
			"pos": Vector3(13.06, 1.07, 10.96), # Boss Office: Executive Manager Desk (Top Y = 1.07m, clear of Key/PC/Lamp)
			"yaw": -14.0,
		},
		{
			"id": "memory_crayon_drawing", "kind": "crayon", "cue": "memory_echo_2",
			"vi": "Mẩu tranh sáp màu", "en": "Crayon Drawing",
			"pos": Vector3(-12.58, 0.84, -5.52), # Dining Hall: Mid-NW Dining Table (Top Y = 0.84m, clear of runner/cheese)
			"yaw": 18.0,
		},
		{
			"id": "memory_scarf", "kind": "scarf", "cue": "memory_echo_3",
			"vi": "Chiếc khăn quàng nhỏ", "en": "Small Coral Scarf",
			"pos": Vector3(5.55, 0.56, -7.25), # Storage Room: Supply Cardboard Crate top (Top Y = 0.56m, 1-hop reachable)
			"yaw": -22.0,
		},
		{
			"id": "memory_headlight_shard", "kind": "shard", "cue": "memory_echo_4",
			"vi": "Mảnh đèn pha vỡ", "en": "Headlight Shard",
			"pos": Vector3(9.92, 1.00, -1.20), # Kitchen: Central Prep Island East end (Top Y = 1.00m, clear of cheese/note)
			"yaw": 26.0,
		},
	]
	for es in echo_specs:
		var me := MEMORY_ECHO_SCRIPT.new() as Node3D
		me.name = "MemoryEcho_" + str(es["id"])
		me.set("echo_id", str(es["id"]))
		me.set("echo_kind", str(es["kind"]))
		me.set("dialogue_cue", str(es["cue"]))
		me.set("label_vi", str(es["vi"]))
		me.set("label_en", str(es["en"]))
		me.position = es["pos"] as Vector3
		me.rotation_degrees.y = float(es.get("yaw", 0.0))
		props_root.add_child(me)
		if _mouse != null and me.has_method("bind_mouse"):
			me.call("bind_mouse", _mouse)

	# 10) 2 Emergent Stealth Overflowing Sink Faucets (Kitchen Sink + Restroom Sink!)
	var faucet_specs := [
		{ "id": "kitchen_sink", "pos": Vector3(7.35, 1.05, -6.05), "puddle": Vector3(0.0, -1.03, 1.35) },
		{ "id": "restroom_sink", "pos": Vector3(8.15, 1.05, 8.85), "puddle": Vector3(-1.15, -1.03, 0.0) },
	]
	for fs in faucet_specs:
		var sf := SINK_FAUCET_SCRIPT.new() as Node3D
		sf.name = "SinkFaucet_" + str(fs["id"])
		sf.set("sink_id", str(fs["id"]))
		sf.set("puddle_offset", fs["puddle"] as Vector3)
		sf.position = fs["pos"] as Vector3
		props_root.add_child(sf)
		if _mouse != null and sf.has_method("bind_mouse"):
			sf.call("bind_mouse", _mouse)
		if _chef != null and sf.has_method("bind_chef"):
			sf.call("bind_chef", _chef)

	# 11) 2 Ambient Armed MouseTraps (can be sprung with dropped Pebbles/Trash as loud "TÁCH!" lures!)
	for mt_pos in [Vector3(-3.8, 0.0, 4.4), Vector3(11.6, 0.0, -7.8)]:
		var mt := MOUSE_TRAP_SCRIPT.new() as Node3D
		mt.name = "AmbientMouseTrap_%d_%d" % [int(mt_pos.x), int(mt_pos.z)]
		mt.set("persist_across_runs", true)
		mt.position = mt_pos
		props_root.add_child(mt)
	_lighter_node = lighter


func _on_back_door_busted(method: String) -> void:
	back_door_unlocked = true
	if is_inside_tree() and get_tree() != null:
		for blk in get_tree().get_nodes_in_group("back_door_blockers"):
			if not is_instance_valid(blk):
				continue
			if blk is CSGShape3D:
				(blk as CSGShape3D).visible = false
				(blk as CSGShape3D).use_collision = false
			elif blk is StaticBody3D:
				(blk as StaticBody3D).visible = false
				(blk as StaticBody3D).collision_layer = 0
		var root := get_tree().current_scene
		if root != null:
			var back_exit := root.find_child("Escape_BackDoor", true, false)
			if back_exit != null:
				back_exit.set("is_unlocked", true)
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_notification"):
			var am_bd := get_node_or_null("/root/AudioManager")
			var msg: String = str(am_bd.call("tr_pair", "🚪 CỬA SAU ĐÃ BỊ PHÁ MỞ! Chạy ra Hành Lang Đông để thoát!", "🚪 BACK DOOR BLASTED OPEN! Run to the East Corridor to escape!")) if (am_bd and am_bd.has_method("tr_pair")) else "🚪 CỬA SAU ĐÃ BỊ PHÁ MỞ! Chạy ra Hành Lang Đông để thoát!"
			if method == "boss_scold":
				msg = str(am_bd.call("tr_pair", "🚪 Sếp đang mắng Đầu bếp ngoài Cửa Sau — Lẻn qua Cửa Sau thoát ngay!", "🚪 The Boss is scolding the Chef outside — Slip out the Back Door now!")) if (am_bd and am_bd.has_method("tr_pair")) else "🚪 Sếp đang mắng Đầu bếp ngoài Cửa Sau — Lẻn qua Cửa Sau thoát ngay!"
			elif method == "robot_ram":
				msg = str(am_bd.call("tr_pair", "🤖 Robot đã đâm tung chốt Cửa Sau! Mau thoát ra ngoài!", "🤖 The Vacuum Robot rammed open the Back Door! Escape now!")) if (am_bd and am_bd.has_method("tr_pair")) else "🤖 Robot đã đâm tung chốt Cửa Sau! Mau thoát ra ngoài!"
			hud.call("show_notification", msg, 5.0)


func _build_power_breaker() -> void:
	var root := Node3D.new()
	root.name = "PuzzlePowerBreaker"
	root.position = _breaker_pos
	add_child(root)

	# Cool Industrial Steel Electric Breaker Box (2-state: Locked door + padlock -> Open swinging door!)
	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.42, 0.46, 0.50)
	box_mat.metallic = 0.65
	box_mat.roughness = 0.42
	_attach_ink_outline(box_mat)

	var dark_in_mat := StandardMaterial3D.new()
	dark_in_mat.albedo_color = Color(0.14, 0.16, 0.19)
	dark_in_mat.metallic = 0.55
	dark_in_mat.roughness = 0.50

	var box_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.58, 0.18)
	box_mi.mesh = bm
	box_mi.material_override = box_mat
	root.add_child(box_mi)

	var inner_mi := MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.38, 0.48, 0.04)
	inner_mi.mesh = im
	inner_mi.position = Vector3(0.0, 0.0, 0.08)
	inner_mi.material_override = dark_in_mat
	root.add_child(inner_mi)

	# Lever pivot inside box
	_breaker_lever = Node3D.new()
	_breaker_lever.position = Vector3(0.0, -0.02, 0.10)
	_breaker_lever.rotation_degrees.x = -38.0
	root.add_child(_breaker_lever)

	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.06, 0.24, 0.06)
	handle.mesh = hm
	handle.position = Vector3(0.0, 0.10, 0.04)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.95, 0.72, 0.20)
	hmat.metallic = 0.85
	hmat.roughness = 0.25
	handle.material_override = hmat
	_breaker_lever.add_child(handle)

	# Hinged Steel Front Door (swings open -115 deg when unlocked with Spare Breaker Key!)
	_breaker_door_pivot = Node3D.new()
	_breaker_door_pivot.name = "BreakerDoorPivot"
	_breaker_door_pivot.position = Vector3(-0.22, 0.0, 0.10)
	root.add_child(_breaker_door_pivot)

	var door_mi := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.44, 0.54, 0.03)
	door_mi.mesh = dm
	door_mi.position = Vector3(0.22, 0.0, 0.015)
	door_mi.material_override = box_mat
	_breaker_door_pivot.add_child(door_mi)

	var bolt_lbl := Label3D.new()
	bolt_lbl.text = "⚡"
	bolt_lbl.position = Vector3(0.22, 0.04, 0.038)
	bolt_lbl.font_size = 56
	bolt_lbl.pixel_size = 0.004
	bolt_lbl.modulate = Color(1.0, 0.85, 0.16, 1.0)
	_breaker_door_pivot.add_child(bolt_lbl)

	# Brass Padlock on door latch (hidden when unlocked!)
	_breaker_padlock = Node3D.new()
	_breaker_padlock.name = "BreakerPadlock"
	_breaker_padlock.position = Vector3(0.42, -0.02, 0.05)
	_breaker_door_pivot.add_child(_breaker_padlock)
	var lock_body := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.09, 0.10, 0.05)
	lock_body.mesh = lbm
	lock_body.material_override = hmat
	_breaker_padlock.add_child(lock_body)

	# Glowing Red/Green Status LED on top of Breaker
	var led := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.055
	lm.height = 0.11
	led.mesh = lm
	led.position = Vector3(0.0, 0.31, 0.06)
	_breaker_prompt_lbl = _make_floating_3d_prompt(root, Vector3(0.0, 0.56, 0.18))
	_breaker_led_mat = StandardMaterial3D.new()
	_breaker_led_mat.albedo_color = Color(1.0, 0.22, 0.12)
	_breaker_led_mat.emission_enabled = true
	_breaker_led_mat.emission = Color(1.0, 0.18, 0.10)
	_breaker_led_mat.emission_energy_multiplier = 2.4
	led.material_override = _breaker_led_mat
	root.add_child(led)

	var beacon := OmniLight3D.new()
	beacon.position = Vector3(0.0, 0.15, 0.28)
	beacon.light_color = Color(1.0, 0.65, 0.18)
	beacon.light_energy = 0.7
	beacon.omni_range = 2.2
	root.add_child(beacon)

	var stand_marker := Marker3D.new()
	stand_marker.name = "BreakerStandPoint"
	stand_marker.position = _breaker_stand_pos
	stand_marker.add_to_group("breaker_stand_points")
	add_child(stand_marker)


func _build_breaker_spare_key() -> void:
	var bk := KEY_CARRYABLE_SCRIPT.new() as Node3D
	bk.name = "PuzzleSpareBreakerKey"
	bk.set("key_id", "breaker_key")
	bk.position = _breaker_key_pos
	add_child(bk)
	if _mouse != null and bk.has_method("bind_mouse"):
		bk.call("bind_mouse", _mouse)
	if bk.has_signal("item_picked_up"):
		bk.connect("item_picked_up", func(ic: String, lb: String):
			_play_first_key_voice()
			inventory_item_picked.emit(ic, lb)
		)
	if bk.has_signal("item_dropped"):
		bk.connect("item_dropped", func(lb: String): inventory_item_consumed.emit(lb))
	_breaker_key_node = bk


func _build_visual_power_wire() -> void:
	# Hello Neighbor visual clue: glowing yellow cable running from Vault -> Floor -> North Wall -> Breaker!
	var wire_root := Node3D.new()
	wire_root.name = "PuzzleVisualWire"
	add_child(wire_root)

	_wire_mat = StandardMaterial3D.new()
	_wire_mat.albedo_color = Color(1.0, 0.78, 0.14)
	_wire_mat.emission_enabled = true
	_wire_mat.emission = Color(1.0, 0.68, 0.08)
	_wire_mat.emission_energy_multiplier = 1.8

	var points: Array[Vector3] = [
		Vector3(_vault_pos.x, _vault_pos.y + 0.02, _vault_pos.z),
		Vector3(_vault_pos.x, 3.65, _vault_pos.z),
		Vector3(_vault_pos.x, 3.65, _breaker_pos.z),
		Vector3(_breaker_pos.x, 3.65, _breaker_pos.z),
		Vector3(_breaker_pos.x, _breaker_pos.y, _breaker_pos.z),
	]
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.022
		cm.bottom_radius = 0.022
		cm.height = a.distance_to(b)
		cm.radial_segments = 8
		seg.mesh = cm
		seg.material_override = _wire_mat
		var mid := (a + b) * 0.5
		seg.position = mid
		var dir := (b - a).normalized()
		if absf(dir.y) < 0.99:
			seg.look_at_from_position(mid, b, Vector3.UP)
			seg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		wire_root.add_child(seg)


func _build_brass_key() -> void:
	var sk := KEY_CARRYABLE_SCRIPT.new() as Node3D
	sk.name = "PuzzleBrassKey"
	sk.set("key_id", "safe_key")
	sk.position = _key_pos
	sk.visible = false
	add_child(sk)
	if _mouse != null and sk.has_method("bind_mouse"):
		sk.call("bind_mouse", _mouse)
	if sk.has_signal("item_picked_up"):
		sk.connect("item_picked_up", func(ic: String, lb: String):
			_play_first_key_voice()
			if _vault_key_led_mat:
				_vault_key_led_mat.albedo_color = Color(0.25, 0.95, 0.45)
				_vault_key_led_mat.emission = Color(0.20, 0.95, 0.40)
			inventory_item_picked.emit(ic, lb)
		)
	if sk.has_signal("item_dropped"):
		sk.connect("item_dropped", func(lb: String): inventory_item_consumed.emit(lb))
	_key_node = sk


func _make_floating_3d_prompt(parent_n: Node3D, offset: Vector3) -> Label3D:
	var lbl := Label3D.new()
	lbl.position = offset
	lbl.pixel_size = 0.0028
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1.0, 0.92, 0.56, 0.98)
	lbl.outline_size = 6
	lbl.visible = false
	parent_n.add_child(lbl)
	return lbl


func _build_royal_cheese_vault() -> void:
	# Heavy Metal Manager Safe ("Két Sắt Quản Lý") in MNG Office with SOLID StaticBody3D Collision Box!
	var vault := Node3D.new()
	vault.name = "RoyalCheeseVault"
	vault.position = _vault_pos
	vault.rotation_degrees.y = -90.0 # Safe front door faces West toward MNG Office room!
	add_child(vault)

	var safe_sb := StaticBody3D.new()
	safe_sb.name = "SafeCollisionBody"
	safe_sb.collision_layer = 1
	safe_sb.collision_mask = 0
	var safe_col := CollisionShape3D.new()
	var safe_box := BoxShape3D.new()
	safe_box.size = Vector3(0.84, 0.90, 0.76)
	safe_col.shape = safe_box
	safe_col.position = Vector3(0.0, 0.45, 0.0)
	safe_sb.add_child(safe_col)
	vault.add_child(safe_sb)

	var safe_mat := StandardMaterial3D.new()
	safe_mat.albedo_color = Color(0.20, 0.22, 0.25)
	safe_mat.metallic = 0.72
	safe_mat.roughness = 0.38

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.86, 0.64, 0.20)
	trim_mat.metallic = 0.88
	trim_mat.roughness = 0.26

	# Safe outer shell (floor, ceiling, back, left, right walls — open front for cheese!)
	for part in [
		{ "p": Vector3(0.0, 0.05, 0.0),   "s": Vector3(0.84, 0.10, 0.76) }, # Bottom
		{ "p": Vector3(0.0, 0.85, 0.0),   "s": Vector3(0.84, 0.10, 0.76) }, # Top
		{ "p": Vector3(0.0, 0.45, -0.34), "s": Vector3(0.84, 0.72, 0.08) }, # Back
		{ "p": Vector3(-0.38, 0.45, 0.0), "s": Vector3(0.08, 0.72, 0.76) }, # Left
		{ "p": Vector3(0.38, 0.45, 0.0),  "s": Vector3(0.08, 0.72, 0.76) }, # Right
	]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part["s"]
		mi.mesh = bm
		mi.position = part["p"]
		mi.material_override = safe_mat
		vault.add_child(mi)

	# Two lock indicator LEDs on top front trim: Power Lock (Left) & Key Lock (Right)
	_vault_power_led_mat = StandardMaterial3D.new()
	_vault_power_led_mat.albedo_color = Color(1.0, 0.22, 0.12)
	_vault_power_led_mat.emission_enabled = true
	_vault_power_led_mat.emission = Color(1.0, 0.18, 0.10)
	_vault_power_led_mat.emission_energy_multiplier = 2.2

	_vault_key_led_mat = StandardMaterial3D.new()
	_vault_key_led_mat.albedo_color = Color(1.0, 0.72, 0.15)
	_vault_key_led_mat.emission_enabled = true
	_vault_key_led_mat.emission = Color(1.0, 0.62, 0.10)
	_vault_key_led_mat.emission_energy_multiplier = 2.0

	for spec in [
		{ "x": -0.18, "mat": _vault_power_led_mat },
		{ "x":  0.18, "mat": _vault_key_led_mat },
	]:
		var led := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.045
		lm.height = 0.09
		led.mesh = lm
		led.position = Vector3(float(spec["x"]), 0.86, 0.39)
		led.material_override = spec["mat"]
		vault.add_child(led)

	# Heavy Safe Door + Brass Combination Dial (hides when unlocked!)
	_vault_cage_bars = Node3D.new()
	vault.add_child(_vault_cage_bars)
	var door_mi := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.68, 0.68, 0.07)
	door_mi.mesh = dm
	door_mi.position = Vector3(0.0, 0.45, 0.35)
	door_mi.material_override = safe_mat
	_vault_cage_bars.add_child(door_mi)

	var dial := MeshInstance3D.new()
	var dcm := CylinderMesh.new()
	dcm.top_radius = 0.13
	dcm.bottom_radius = 0.13
	dcm.height = 0.05
	dial.mesh = dcm
	dial.position = Vector3(0.0, 0.45, 0.40)
	dial.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	dial.material_override = trim_mat
	_vault_cage_bars.add_child(dial)

	for spoke_ang in [0.0, 60.0, 120.0]:
		var spoke := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.24, 0.025, 0.025)
		spoke.mesh = spm
		spoke.position = Vector3(0.0, 0.45, 0.43)
		spoke.rotation_degrees = Vector3(0.0, 0.0, spoke_ang)
		spoke.material_override = trim_mat
		_vault_cage_bars.add_child(spoke)

	# Glowing Low-Poly Royal Cheese Wedge inside the Safe (~100 verts vs 35,628-vert ZBrush sculpt!)
	_vault_cheese = Node3D.new()
	_vault_cheese.position = Vector3(0.0, 0.34, 0.0)
	vault.add_child(_vault_cheese)

	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.85, 0.22)
	cmat.roughness = 0.30
	cmat.metallic = 0.14
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.72, 0.14)
	cmat.emission_energy_multiplier = 1.25

	var cheese_mi := MeshInstance3D.new()
	cheese_mi.name = "CheeseWedgeModel"
	var chm := CylinderMesh.new()
	chm.top_radius = 0.18
	chm.bottom_radius = 0.19
	chm.height = 0.16
	chm.radial_segments = 3
	chm.rings = 1
	cheese_mi.mesh = chm
	cheese_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cheese_mi.material_override = cmat
	_vault_cheese.add_child(cheese_mi)

	var vhole_mat := StandardMaterial3D.new()
	vhole_mat.albedo_color = Color(0.76, 0.48, 0.08)
	vhole_mat.roughness = 0.62
	for vho in [Vector3(0.04, 0.082, 0.025), Vector3(-0.048, 0.082, 0.032), Vector3(0.0, 0.082, -0.06)]:
		var hmi := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.028
		hm.bottom_radius = 0.028
		hm.height = 0.01
		hm.radial_segments = 6
		hm.rings = 1
		hmi.mesh = hm
		hmi.position = vho
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hmi.material_override = vhole_mat
		_vault_cheese.add_child(hmi)

	var vlight := OmniLight3D.new()
	vlight.position = Vector3(0.0, 0.30, 0.0)
	vlight.light_color = Color(1.0, 0.78, 0.24)
	vlight.light_energy = 0.95
	vlight.omni_range = 2.4
	vlight.shadow_enabled = false
	vlight.distance_fade_enabled = true
	vlight.distance_fade_begin = 5.5
	vlight.distance_fade_length = 2.5
	vault.add_child(vlight)

	_vault_mode_lbl = Label3D.new()
	_vault_mode_lbl.name = "SafeModeScreen"
	_vault_mode_lbl.position = Vector3(0.0, 0.72, 0.40)
	_vault_mode_lbl.text = "ONLINE\nPIN MODE"
	_vault_mode_lbl.font_size = 18
	_vault_mode_lbl.pixel_size = 0.0020
	_vault_mode_lbl.modulate = Color(0.45, 1.0, 0.62, 1.0)
	vault.add_child(_vault_mode_lbl)

	_vault_prompt_lbl = _make_floating_3d_prompt(vault, Vector3(0.0, 1.18, 0.0))
