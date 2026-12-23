extends Node3D
class_name ScrewdriverVentPuzzle
## ============================================================================
## ScrewdriverVentPuzzle — Storage High Ceiling Vent + 3-Step Interactive Unscrew
## ============================================================================
## 1) Pickup low-poly 3D Screwdriver on Storage Counter ([E] Pick up Screwdriver).
## 2) High Ceiling Vent Grille between Storage & Kitchen (NO SPOILER prompts!):
##    - Without Screwdriver: "[E] Interact" -> You: "Look at that. Another vent. It needs something to unscrew it."
##    - With Screwdriver (Step 1): "[E] Plug in" -> 3D Screwdriver slides & plugs into the screw head!
##    - Step 2 ("[E] Spin" x 5): Each press spins Screwdriver 360° & backs screw out 1/5 -> 5/5!
##    - On Spin #5: Screw, 3D Screwdriver & Vent Grille drop down to the Storage floor with a clang!
## ============================================================================

const REQUIRED_SPINS: int = 5

@export var screwdriver_pickup_pos: Vector3 = Vector3(15.42, 1.13, -10.55)
@export var vent_center_pos: Vector3 = Vector3(14.85, 3.38, -6.50)

var _mouse: Node3D = null
var _has_screwdriver: bool = false
var _plugged_in: bool = false
var _spin_count: int = 0
var _is_open: bool = false
var _anim_busy: bool = false

var _pickup_root: Node3D = null
var _pickup_prompt: Label3D = null

var _vent_root: Node3D = null
var _grille_body: StaticBody3D = null
var _grille_visual: Node3D = null
var _screw_visual: Node3D = null
var _plugged_driver: Node3D = null
var _vent_prompt: Label3D = null


func _ready() -> void:
	name = "ScrewdriverVentPuzzle"
	add_to_group("screwdriver_vent_puzzle")
	_build_screwdriver_pickup()
	_build_vent_grille_assembly()
	call_deferred("_resolve_mouse")


func _resolve_mouse() -> void:
	if get_tree():
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node3D:
			_mouse = players[0] as Node3D
		elif get_tree().root:
			_mouse = get_tree().root.find_child("MousePlayer", true, false) as Node3D


func _make_mat(col: Color, rough: float = 0.5, metal: float = 0.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _build_3d_screwdriver_mesh() -> Node3D:
	var root := Node3D.new()
	var mat_handle := _make_mat(Color(0.86, 0.22, 0.14), 0.42, 0.05) # Red vintage grip
	var mat_collar := _make_mat(Color(0.16, 0.16, 0.18), 0.48, 0.25)
	var mat_shaft := _make_mat(Color(0.76, 0.79, 0.84), 0.22, 0.88)

	# Grip handle (along -Z)
	var h := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.024
	hm.bottom_radius = 0.020
	hm.height = 0.14
	h.mesh = hm
	h.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	h.position = Vector3(0.0, 0.0, -0.15)
	h.material_override = mat_handle
	root.add_child(h)

	# Collar ring
	var c := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.018
	cm.height = 0.025
	c.mesh = cm
	c.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	c.position = Vector3(0.0, 0.0, -0.075)
	c.material_override = mat_collar
	root.add_child(c)

	# Metal shaft pointing toward +Z (into screw head!)
	var s := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.006
	sm.bottom_radius = 0.006
	sm.height = 0.14
	s.mesh = sm
	s.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	s.position = Vector3(0.0, 0.0, 0.005)
	s.material_override = mat_shaft
	root.add_child(s)

	# Flat tip
	var tip := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.014, 0.004, 0.022)
	tip.mesh = tm
	tip.position = Vector3(0.0, 0.0, 0.082)
	tip.material_override = mat_shaft
	root.add_child(tip)
	return root


func _build_screwdriver_pickup() -> void:
	_pickup_root = Node3D.new()
	_pickup_root.name = "ScrewdriverPickup"
	_pickup_root.position = screwdriver_pickup_pos
	add_child(_pickup_root)

	var mesh := _build_3d_screwdriver_mesh()
	mesh.scale = Vector3(1.55, 1.55, 1.55)
	mesh.rotation_degrees = Vector3(0.0, 28.0, 0.0)
	_pickup_root.add_child(mesh)

	_pickup_prompt = Label3D.new()
	_pickup_prompt.text = "[E] Pick up"
	_pickup_prompt.position = Vector3(0.0, 0.24, 0.0)
	_pickup_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pickup_prompt.font_size = 24
	_pickup_prompt.outline_size = 6
	_pickup_prompt.modulate = Color(1.0, 0.94, 0.65, 1.0)
	_pickup_prompt.visible = false
	_pickup_root.add_child(_pickup_prompt)


func _build_vent_grille_assembly() -> void:
	_vent_root = Node3D.new()
	_vent_root.name = "ScrewedHighVent"
	_vent_root.position = vent_center_pos
	add_child(_vent_root)

	var mat_iron := _make_mat(Color(0.22, 0.24, 0.28), 0.45, 0.72)
	var mat_screw := _make_mat(Color(0.82, 0.76, 0.48), 0.28, 0.85)

	# Solid blocker until unscrewed!
	_grille_body = StaticBody3D.new()
	_grille_body.collision_layer = 1
	_grille_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.78, 0.62, 0.24)
	col.shape = box
	_grille_body.add_child(col)
	_vent_root.add_child(_grille_body)

	# Visual louvered metal grille on Storage side (Z = -0.14)
	_grille_visual = Node3D.new()
	_grille_visual.position = Vector3(0.0, 0.0, -0.14)
	_vent_root.add_child(_grille_visual)

	for slat_i in 5:
		var slat := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.74, 0.04, 0.04)
		slat.mesh = sm
		slat.position = Vector3(0.0, -0.22 + float(slat_i) * 0.11, 0.0)
		slat.rotation_degrees = Vector3(18.0, 0.0, 0.0)
		slat.material_override = mat_iron
		_grille_visual.add_child(slat)

	# Visible prominent Brass Screw on the lower-center of the grille (Storage side)
	_screw_visual = Node3D.new()
	_screw_visual.position = Vector3(0.0, -0.12, -0.18)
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

	# Plugged-in 3D Screwdriver (hidden until [E] Plug in!)
	_plugged_driver = _build_3d_screwdriver_mesh()
	_plugged_driver.scale = Vector3(1.6, 1.6, 1.6)
	_plugged_driver.position = Vector3(0.0, -0.12, -0.58)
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


func _process(_delta: float) -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		_resolve_mouse()
		return

	# 1. Pickup prompt
	if _pickup_root and _pickup_root.visible and _pickup_prompt:
		var d_pick := _mouse.global_position.distance_to(_pickup_root.global_position)
		_pickup_prompt.visible = d_pick <= 1.25

	# 2. Vent prompt (NEVER spoils screwdriver!)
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
				elif _has_screwdriver:
					_vent_prompt.text = "[E] Plug in"
				else:
					_vent_prompt.text = "[E] Interact"


func _unhandled_input(event: InputEvent) -> void:
	if _mouse == null or not is_instance_valid(_mouse) or _anim_busy:
		return
	var pressed_e: bool = (
		(InputMap.has_action("interact") and event.is_action_pressed("interact"))
		or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E)
	)
	if not pressed_e:
		return

	# 1. Pick up Screwdriver on Storage Counter
	if _pickup_root and _pickup_root.visible and _mouse.global_position.distance_to(_pickup_root.global_position) <= 1.25:
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		_has_screwdriver = true
		_pickup_root.visible = false
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("ui_click", -2.0, 1.25)
		return

	# 2. Interact with High Screwed Vent (3-Step Flow!)
	if not _is_open and _mouse.global_position.distance_to(_vent_root.global_position) <= 1.45 and _mouse.global_position.y >= 2.35:
		var vp2 := get_viewport()
		if vp2:
			vp2.set_input_as_handled()
		if not _has_screwdriver:
			_play_subconscious_cue("storage_vent_need_screwdriver")
			var am_n := get_node_or_null("/root/AudioManager")
			if am_n and am_n.has_method("play_sfx_2d"):
				am_n.play_sfx_2d("breaker_clack", -6.0, 0.85)
		elif not _plugged_in:
			_do_plug_in_animation()
		else:
			_do_spin_step()


func _do_plug_in_animation() -> void:
	_anim_busy = true
	_plugged_in = true
	_plugged_driver.visible = true
	_plugged_driver.position = Vector3(0.0, -0.12, -0.58)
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

	# Animate Screw, Screwdriver & Vent Grille tumbling down to Storage floor (Y = -3.28 local)!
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
