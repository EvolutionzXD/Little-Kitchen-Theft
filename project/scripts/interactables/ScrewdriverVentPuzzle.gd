extends Node3D
class_name ScrewdriverVentPuzzle
## ============================================================================
## ScrewdriverVentPuzzle — Storage High Ceiling Vent + 3-Step Interactive Unscrew
## ============================================================================
## 1) Spawns a real CarryableItem ScrewdriverItem on a separate Storage table
##    (sticks out of Mouse's mouth when carried, [E] Grab / [Q] Drop!).
## 2) High Ceiling Vent Grille between Storage & Kitchen (NO SPOILER prompts!):
##    - Without carrying Screwdriver: "[E] Interact" -> You: "Look at that. Another vent. It needs something to unscrew it."
##    - Carrying Screwdriver (Step 1): "[E] Plug in" -> removes Screwdriver from Mouse & plugs 3D Screwdriver into screw!
##    - Step 2 ("[E] Spin" x 5): Each press spins Screwdriver 360° & backs screw out 1/5 -> 5/5!
##    - On Spin #5: Screw, 3D Screwdriver & Vent Grille tumble down to Storage floor with a clang!
## ============================================================================

const REQUIRED_SPINS: int = 5
const SCREWDRIVER_SPAWN_POOL: Array[Vector3] = [
	Vector3(11.05, 1.14, -11.78),
	Vector3(6.65, 1.14, -11.82),
	Vector3(15.35, 1.14, -10.35),
]
static var _last_sd_idx: int = -1

@export var screwdriver_pickup_pos: Vector3 = Vector3(11.05, 1.14, -11.78)
@export var vent_center_pos: Vector3 = Vector3(14.85, 3.38, -6.50)

var _mouse: Node3D = null
var _screwdriver_item: ScrewdriverItem = null
var _plugged_in: bool = false
var _spin_count: int = 0
var _is_open: bool = false
var _anim_busy: bool = false

var _vent_root: Node3D = null
var _grille_body: StaticBody3D = null
var _grille_visual: Node3D = null
var _screw_visual: Node3D = null
var _plugged_driver: Node3D = null
var _vent_prompt: Label3D = null


func _ready() -> void:
	name = "ScrewdriverVentPuzzle"
	add_to_group("screwdriver_vent_puzzle")
	_spawn_carryable_screwdriver()
	_build_vent_grille_assembly()
	call_deferred("_resolve_mouse")
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_vent_puzzle):
		gm.run_reset.connect(reset_vent_puzzle)


func reset_vent_puzzle() -> void:
	_plugged_in = false
	_spin_count = 0
	_is_open = false
	_anim_busy = false
	if _screwdriver_item and is_instance_valid(_screwdriver_item):
		if CarryableItem.get_carried_item() == _screwdriver_item:
			CarryableItem.clear_carried_reference()
		_screwdriver_item.queue_free()
		_screwdriver_item = null
	if _vent_root and is_instance_valid(_vent_root):
		_vent_root.queue_free()
		_vent_root = null
	_grille_body = null
	_grille_visual = null
	_screw_visual = null
	_plugged_driver = null
	_vent_prompt = null
	_spawn_carryable_screwdriver()
	_build_vent_grille_assembly()
	call_deferred("_resolve_mouse")


func _resolve_mouse() -> void:
	if is_inside_tree() and get_tree():
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node3D:
			_mouse = players[0] as Node3D
		elif get_tree().root:
			_mouse = get_tree().root.find_child("MousePlayer", true, false) as Node3D
	if _mouse is MouseController and _screwdriver_item and is_instance_valid(_screwdriver_item):
		_screwdriver_item.bind_mouse(_mouse as MouseController)


func _make_mat(col: Color, rough: float = 0.5, metal: float = 0.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func get_screwdriver_pos() -> Vector3:
	return screwdriver_pickup_pos


func _pick_random_screwdriver_pos() -> Vector3:
	if SCREWDRIVER_SPAWN_POOL.is_empty():
		return screwdriver_pickup_pos
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var idx := rng.randi_range(0, SCREWDRIVER_SPAWN_POOL.size() - 1)
	if SCREWDRIVER_SPAWN_POOL.size() > 1 and idx == _last_sd_idx:
		idx = (idx + rng.randi_range(1, SCREWDRIVER_SPAWN_POOL.size() - 1)) % SCREWDRIVER_SPAWN_POOL.size()
	_last_sd_idx = idx
	screwdriver_pickup_pos = SCREWDRIVER_SPAWN_POOL[idx]
	return screwdriver_pickup_pos


func _spawn_carryable_screwdriver() -> void:
	_pick_random_screwdriver_pos()
	_screwdriver_item = ScrewdriverItem.new()
	_screwdriver_item.name = "StorageScrewdriver"
	_screwdriver_item.position = screwdriver_pickup_pos
	_screwdriver_item.rotation_degrees = Vector3(0.0, 28.0, 0.0)
	add_child(_screwdriver_item)


func _build_vent_grille_assembly() -> void:
	_vent_root = Node3D.new()
	_vent_root.name = "ScrewedHighVent"
	_vent_root.position = vent_center_pos
	add_child(_vent_root)

	var mat_iron := _make_mat(Color(0.22, 0.24, 0.28), 0.45, 0.72)
	var mat_screw := _make_mat(Color(0.82, 0.76, 0.48), 0.28, 0.85)

	_grille_body = StaticBody3D.new()
	_grille_body.collision_layer = 1
	_grille_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.78, 0.62, 0.24)
	col.shape = box
	_grille_body.add_child(col)
	_vent_root.add_child(_grille_body)

	_grille_visual = Node3D.new()
	_grille_visual.position = Vector3(0.0, 0.0, -0.14)
	_vent_root.add_child(_grille_visual)

	var mat_frame := _make_mat(Color(0.30, 0.33, 0.38), 0.38, 0.80)
	# Solid rectangular metallic outer frame (top, bottom, left, right) so the bottom-left screw mounts into real metal!
	var frame_bars := [
		{"pos": Vector3(0.0,  0.30, 0.0), "sz": Vector3(0.84, 0.065, 0.075)}, # Top bar
		{"pos": Vector3(0.0, -0.30, 0.0), "sz": Vector3(0.84, 0.065, 0.075)}, # Bottom bar
		{"pos": Vector3(-0.39, 0.0, 0.0), "sz": Vector3(0.065, 0.66, 0.075)}, # Right bar (viewer's right)
		{"pos": Vector3( 0.39, 0.0, 0.0), "sz": Vector3(0.065, 0.66, 0.075)}, # Left bar (viewer's left)
	]
	for fb in frame_bars:
		var fmi := MeshInstance3D.new()
		var fbm := BoxMesh.new()
		fbm.size = fb["sz"] as Vector3
		fmi.mesh = fbm
		fmi.position = fb["pos"] as Vector3
		fmi.material_override = mat_frame
		_grille_visual.add_child(fmi)
	# 4 corner mounting tabs (bottom-left tab at X=+0.34, Y=-0.26 holds the interactive screw!)
	for cx: float in [-0.34, 0.34]:
		for cy: float in [-0.26, 0.26]:
			var tab := MeshInstance3D.new()
			var tbm := BoxMesh.new()
			tbm.size = Vector3(0.11, 0.10, 0.08)
			tab.mesh = tbm
			tab.position = Vector3(cx, cy, 0.0)
			tab.material_override = mat_frame
			_grille_visual.add_child(tab)

	for slat_i in 5:
		var slat := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.74, 0.04, 0.04)
		slat.mesh = sm
		slat.position = Vector3(0.0, -0.20 + float(slat_i) * 0.10, 0.0)
		slat.rotation_degrees = Vector3(18.0, 0.0, 0.0)
		slat.material_override = mat_iron
		_grille_visual.add_child(slat)

	_screw_visual = Node3D.new()
	# Mounted directly onto the bottom-left rectangular frame corner tab (facing +Z -> left = +X)
	_screw_visual.position = Vector3(0.34, -0.26, -0.19)
	_vent_root.add_child(_screw_visual)
	var sh := MeshInstance3D.new()
	var shm := CylinderMesh.new()
	shm.top_radius = 0.036
	shm.bottom_radius = 0.036
	shm.height = 0.035
	sh.mesh = shm
	sh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	sh.material_override = mat_screw
	_screw_visual.add_child(sh)
	var slot := MeshInstance3D.new()
	var slm := BoxMesh.new()
	slm.size = Vector3(0.056, 0.010, 0.012)
	slot.mesh = slm
	slot.position = Vector3(0.0, 0.0, -0.018)
	slot.material_override = _make_mat(Color(0.08, 0.08, 0.10), 0.7, 0.2)
	_screw_visual.add_child(slot)

	# Plugged-in 3D Screwdriver (aligned to bottom-left corner frame tab at X = +0.34, Y = -0.26!)
	_plugged_driver = ScrewdriverItem.build_screwdriver_mesh()
	_plugged_driver.scale = Vector3(1.6, 1.6, 1.6)
	_plugged_driver.position = Vector3(0.34, -0.26, -0.58)
	_plugged_driver.visible = false
	_vent_root.add_child(_plugged_driver)

	_vent_prompt = Label3D.new()
	_vent_prompt.text = "[E] Interact"
	_vent_prompt.position = Vector3(0.0, 0.06, -0.45)
	_vent_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_vent_prompt.font_size = 24
	_vent_prompt.outline_size = 6
	_vent_prompt.modulate = Color(1.0, 0.94, 0.65, 1.0)
	_vent_prompt.visible = false
	_vent_root.add_child(_vent_prompt)


func _is_carrying_screwdriver() -> bool:
	var carried := CarryableItem.get_carried_item()
	return carried != null and is_instance_valid(carried) and carried is ScrewdriverItem


func _process(_delta: float) -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		_resolve_mouse()
		return

	if _vent_prompt:
		if _is_open or _anim_busy:
			_vent_prompt.visible = false
		else:
			var d_vent := _mouse.global_position.distance_to(_vent_root.global_position)
			var show_v := d_vent <= 1.45 and _mouse.global_position.y >= 2.35
			_vent_prompt.visible = show_v
			if show_v:
				if _plugged_in:
					_vent_prompt.text = "[E] Spin"
				elif _is_carrying_screwdriver():
					_vent_prompt.text = "[E] Plug in"
				else:
					_vent_prompt.text = "[E] Interact"


func _unhandled_input(event: InputEvent) -> void:
	if _mouse == null or not is_instance_valid(_mouse) or _anim_busy or _is_open:
		return
	var pressed_e: bool = (
		(InputMap.has_action("interact") and event.is_action_pressed("interact"))
		or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E)
	)
	if not pressed_e:
		return

	if _mouse.global_position.distance_to(_vent_root.global_position) <= 1.45 and _mouse.global_position.y >= 2.35:
		var vp2 := get_viewport()
		if vp2:
			vp2.set_input_as_handled()
		if _plugged_in:
			_do_spin_step()
		elif _is_carrying_screwdriver():
			var carried := CarryableItem.get_carried_item() as ScrewdriverItem
			if carried:
				carried.consume_into_vent()
			_do_plug_in_animation()
		else:
			_play_subconscious_cue("storage_vent_need_screwdriver")
			var am_n := get_node_or_null("/root/AudioManager")
			if am_n and am_n.has_method("play_sfx_2d"):
				am_n.play_sfx_2d("breaker_clack", -6.0, 0.85)


func _do_plug_in_animation() -> void:
	_anim_busy = true
	_plugged_in = true
	_plugged_driver.visible = true
	_plugged_driver.position = Vector3(0.34, -0.26, -0.58)
	_plugged_driver.rotation_degrees = Vector3.ZERO
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("breaker_clack", -2.0, 1.35)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_plugged_driver, "position:z", -0.32, 0.32)
	tw.tween_callback(func(): _anim_busy = false)


func _do_spin_step() -> void:
	_anim_busy = true
	_spin_count += 1
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("breaker_clack", -2.5, 0.95 + float(_spin_count) * 0.08)

	var pull_back := -0.025 * float(_spin_count)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_plugged_driver, "rotation_degrees:z", float(_spin_count) * 360.0, 0.24)
	tw.parallel().tween_property(_screw_visual, "rotation_degrees:z", float(_spin_count) * 360.0, 0.24)
	tw.parallel().tween_property(_screw_visual, "position:z", -0.18 + pull_back, 0.24)
	tw.parallel().tween_property(_plugged_driver, "position:z", -0.32 + pull_back, 0.24)

	if _spin_count >= REQUIRED_SPINS:
		tw.tween_callback(_drop_vent_and_tools_to_floor)
	else:
		tw.tween_callback(func(): _anim_busy = false)


func _drop_vent_and_tools_to_floor() -> void:
	_is_open = true
	_anim_busy = false
	if _grille_body:
		_grille_body.collision_layer = 0
		_grille_body.queue_free()
		_grille_body = null

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("prop_crash", -2.0, 1.15)

	var fall_tw := create_tween()
	fall_tw.set_parallel(true)
	fall_tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _screw_visual:
		fall_tw.tween_property(_screw_visual, "position", Vector3(-0.18, -3.32, -0.75), 0.55)
		fall_tw.tween_property(_screw_visual, "rotation_degrees", Vector3(240.0, 140.0, 320.0), 0.55)
	if _plugged_driver:
		fall_tw.tween_property(_plugged_driver, "position", Vector3(0.24, -3.30, -0.82), 0.58)
		fall_tw.tween_property(_plugged_driver, "rotation_degrees", Vector3(82.0, 110.0, 410.0), 0.58)
	if _grille_visual:
		fall_tw.tween_property(_grille_visual, "position", Vector3(0.0, -3.32, -0.68), 0.62)
		fall_tw.tween_property(_grille_visual, "rotation_degrees", Vector3(92.0, 12.0, -8.0), 0.62)


func _play_subconscious_cue(cue_id: String) -> void:
	var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
	if svs == null and get_tree() and get_tree().root:
		svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
	if svs and svs.has_method("play_cue"):
		svs.call("play_cue", cue_id, false)
