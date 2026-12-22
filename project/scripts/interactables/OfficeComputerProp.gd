extends "res://scripts/interactables/InteractableBase.gd"
## ============================================================================
## OfficeComputerProp — Route 2 to Open Back Door (Boss PC Keyboard Jump Hack!)
## ============================================================================
## Sits on the enlarged 3.2m Executive Boss Desk in MNG Office (11.4, 1.07, 10.45).
## - Mouse climbs onto the desk and jumps 5 times on the keyboard (or presses [E])
##   to mash out a chaotic complaint email to the Boss!
## - Boss storms up to the Back Door scolding the Chef -> unlocks Back Door!
## ============================================================================

signal back_door_busted(method: String)

const OPTIONAL_PC_GLB := "res://assets/models/furniture/computer.glb"

var _hacked: bool = false
var _key_jumps: int = 0
var _was_airborne_on_desk: bool = false
var _screen_mat: StandardMaterial3D = null
var _screen_lbl: Label3D = null


func _ready() -> void:
	interact_radius = 1.05
	max_height_diff = 0.85
	tiny_prompt_text = "[E] Mash Keyboard (0/5)"
	tiny_prompt_offset = Vector3(0.0, 0.58, 0.0)
	super._ready()
	add_to_group("office_computers")
	_build_pc_mesh()


func _build_pc_mesh() -> void:
	if ResourceLoader.exists(OPTIONAL_PC_GLB):
		var packed := ResourceLoader.load(OPTIONAL_PC_GLB) as PackedScene
		if packed != null:
			add_child(packed.instantiate())
			_build_screen_label()
			return

	var mat_case := _make_mat(Color(0.84, 0.81, 0.74), 0.62, 0.12)
	var mat_dark := _make_mat(Color(0.18, 0.19, 0.22), 0.50, 0.25)
	_screen_mat = _make_mat(Color(0.12, 0.34, 0.56), 0.20, 0.05)
	_screen_mat.emission_enabled = true
	_screen_mat.emission = Color(0.18, 0.52, 0.82)
	_screen_mat.emission_energy_multiplier = 0.85

	# Retro CRT / Office Monitor
	var stand := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.24, 0.08, 0.22)
	stand.mesh = sm
	stand.position = Vector3(0.0, 0.04, -0.14)
	stand.material_override = mat_case
	add_child(stand)

	var mon := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.46, 0.36, 0.34)
	mon.mesh = mm
	mon.position = Vector3(0.0, 0.26, -0.16)
	mon.material_override = mat_case
	add_child(mon)

	var scr := MeshInstance3D.new()
	var scm := BoxMesh.new()
	scm.size = Vector3(0.38, 0.28, 0.02)
	scr.mesh = scm
	scr.position = Vector3(0.0, 0.26, 0.012)
	scr.material_override = _screen_mat
	add_child(scr)

	# Desktop PC Tower beside Monitor
	var tower := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.20, 0.40, 0.38)
	tower.mesh = tm
	tower.position = Vector3(0.42, 0.20, -0.10)
	tower.material_override = mat_case
	add_child(tower)

	# Low-Poly Keyboard in front of Monitor (jumpable!)
	var kb := MeshInstance3D.new()
	var km := BoxMesh.new()
	km.size = Vector3(0.46, 0.035, 0.18)
	kb.mesh = km
	kb.position = Vector3(0.0, 0.018, 0.20)
	kb.material_override = mat_case
	add_child(kb)

	for row in 3:
		var krow := MeshInstance3D.new()
		var krm := BoxMesh.new()
		krm.size = Vector3(0.40, 0.015, 0.035)
		krow.mesh = krm
		krow.position = Vector3(0.0, 0.040, 0.15 + float(row) * 0.05)
		krow.material_override = mat_dark
		add_child(krow)

	# Small Mouse beside Keyboard
	var pm := MeshInstance3D.new()
	var pmm := BoxMesh.new()
	pmm.size = Vector3(0.07, 0.03, 0.11)
	pm.mesh = pmm
	pm.position = Vector3(0.32, 0.015, 0.20)
	pm.material_override = mat_case
	add_child(pm)

	_build_screen_label()


func _build_screen_label() -> void:
	_screen_lbl = Label3D.new()
	_screen_lbl.position = Vector3(0.0, 0.26, 0.030)
	_screen_lbl.text = "BOSS PC\n[LOCKED]\nJump on Keys!"
	_screen_lbl.font_size = 24
	_screen_lbl.pixel_size = 0.0020
	_screen_lbl.modulate = Color(0.85, 0.98, 1.0, 1.0)
	add_child(_screen_lbl)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _shared_outline_mat != null:
		m.next_pass = _shared_outline_mat
	return m


func _process(_delta: float) -> void:
	if _hacked:
		_is_mouse_near = false
		set_tiny_prompt_visible(false)
		return
	if _mouse == null or not is_instance_valid(_mouse):
		if is_inside_tree() and get_tree() != null:
			_mouse = get_tree().get_first_node_in_group("player") as MouseController
	if _mouse == null or not is_instance_valid(_mouse):
		return

	var dist_xz := get_mouse_dist_xz()
	var dy := _mouse.global_position.y - global_position.y
	# Detect Mouse jumping playfully on top of the Keyboard!
	if dist_xz <= 0.72 and dy >= -0.05 and dy <= 0.85:
		if not _mouse.is_on_floor():
			_was_airborne_on_desk = true
		elif _was_airborne_on_desk:
			_was_airborne_on_desk = false
			_register_key_mash()

	var in_rng := dist_xz <= interact_radius and absf(dy) <= max_height_diff
	var now_near := in_rng and InteractableBase.report_prompt_candidate(self, dist_xz)
	_is_mouse_near = now_near
	set_tiny_prompt_visible(now_near, "[E] Mash Keyboard (%d/5)" % _key_jumps)


func _unhandled_input(event: InputEvent) -> void:
	if _hacked or not _is_mouse_near:
		return
	if event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		_register_key_mash()


func _register_key_mash() -> void:
	if _hacked:
		return
	_key_jumps += 1
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", global_position, 8.0, -4.0, 0.03, randf_range(1.25, 1.55))
	var gibberish := ["aksjdhf!", "qweoiu!!", "BẾP BẨN!", "SẾP ƠI!!", "EMAIL SENT!"]
	if _screen_lbl:
		_screen_lbl.text = gibberish[clampi(_key_jumps - 1, 0, gibberish.size() - 1)]
	if _key_jumps >= 5:
		_trigger_boss_scold_visit()


func _trigger_boss_scold_visit() -> void:
	_hacked = true
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	if _screen_mat:
		_screen_mat.albedo_color = Color(0.18, 0.78, 0.34)
		_screen_mat.emission = Color(0.22, 0.90, 0.40)
	if _screen_lbl:
		_screen_lbl.text = "SENT TO BOSS!\nBack Door Opening!"
	var boss_line := "ĐẦU BẾP!! RA MỞ CỬA SAU NGAY!! Bếp bốc mùi kinh khủng!"
	if FileAccess.file_exists("res://data/dialogues.json"):
		var f := FileAccess.open("res://data/dialogues.json", FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("boss_scold_back_door"):
				boss_line = str((parsed as Dictionary)["boss_scold_back_door"]).replace("📢 SẾP (Ngoài Cửa Sau): ", "")
	var voice := get_tree().get_first_node_in_group("subconscious_voice") if is_inside_tree() else null
	if voice and voice.has_method("show_transient_line"):
		voice.call("show_transient_line", "SẾP (Ngoài Cửa Sau)", boss_line, 4.6, 3)
	else:
		var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
		if hud and hud.has_method("show_notification"):
			hud.call("show_notification", "📢 SẾP: " + boss_line, 4.8)
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(Vector3(15.2, 0.0, 4.75), 26.0, 3.5, "boss_knocking_back_door")
	back_door_busted.emit("boss_scold")


func reset_computer() -> void:
	_hacked = false
	_key_jumps = 0
	_was_airborne_on_desk = false
	if _screen_mat:
		_screen_mat.albedo_color = Color(0.12, 0.34, 0.56)
		_screen_mat.emission = Color(0.18, 0.52, 0.82)
	if _screen_lbl:
		_screen_lbl.text = "BOSS PC\n[LOCKED]\nJump on Keys!"
