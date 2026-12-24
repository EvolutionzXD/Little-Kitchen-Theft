extends "res://scripts/interactables/InteractableBase.gd"
## ============================================================================
## OfficeComputerProp — Boss PC (Jump on Keyboard to Arm WiFi Vacuum Overdrive!)
## ============================================================================
## Sits on the Executive Boss Desk in MNG Office (11.4, 1.07, 10.45).
## - No spoiler prompts or "Jump on Keys" caption!
## - When Mouse jumps on the keyboard 5 times, PC queues an OVERDRIVE command
##   to the WiFi Vacuum Robot in Storage.
## - When power is cut and Chef walks into Storage to flip the Breaker back ON,
##   WiFi reconnects -> Robot goes haywire and knocks Chef out for 3 minutes!
## ============================================================================

signal pc_wifi_armed()

const OPTIONAL_PC_GLB := "res://assets/models/furniture/computer.glb"

var _hacked: bool = false
var _key_jumps: int = 0
var _was_airborne_on_desk: bool = false
var _screen_mat: StandardMaterial3D = null
var _screen_lbl: Label3D = null


func _ready() -> void:
	interact_radius = 1.05
	max_height_diff = 0.85
	tiny_prompt_text = ""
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
	_screen_lbl.text = "MANAGER PC\nWiFi Vacuum:\nSTANDBY"
	_screen_lbl.font_size = 20
	_screen_lbl.pixel_size = 0.0019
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


var _mouse_joke_played: bool = false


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
	if not _mouse_joke_played and dist_xz <= 1.25 and dy >= -0.05 and dy <= 0.90:
		_mouse_joke_played = true
		var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
		if svs == null and is_inside_tree() and get_tree() != null and get_tree().root != null:
			svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
		if svs and svs.has_method("play_cue"):
			svs.call("play_cue", "computer_mouse_first_time", false)
	# Detect Mouse jumping on top of the Keyboard (NO spoiler prompt!)
	if dist_xz <= 0.78 and dy >= -0.05 and dy <= 0.88:
		if not _mouse.is_on_floor():
			_was_airborne_on_desk = true
		elif _was_airborne_on_desk:
			_was_airborne_on_desk = false
			_register_key_mash()

	_is_mouse_near = false
	set_tiny_prompt_visible(false)


func _unhandled_input(_event: InputEvent) -> void:
	pass


func is_wifi_armed() -> bool:
	return _hacked


func _register_key_mash() -> void:
	if _hacked:
		return
	_key_jumps += 1
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", global_position, 8.0, -4.0, 0.03, randf_range(1.25, 1.55))
	var gibberish := ["aksjdhf...", "qweoiu!!", "CMD: WIFI...", "VACUUM_MAX!", "OVERDRIVE!"]
	if _screen_lbl:
		_screen_lbl.text = gibberish[clampi(_key_jumps - 1, 0, gibberish.size() - 1)]
	if _key_jumps >= 5:
		_arm_wifi_vacuum()


func _arm_wifi_vacuum() -> void:
	_hacked = true
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	if _screen_mat:
		_screen_mat.albedo_color = Color(0.18, 0.78, 0.34)
		_screen_mat.emission = Color(0.22, 0.90, 0.40)
	if _screen_lbl:
		_screen_lbl.text = "WIFI VACUUM:\nOVERDRIVE\n[QUEUED]"
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("ui_click", global_position, 8.0, -2.0, 0.05, 1.35)
	pc_wifi_armed.emit()


func reset_computer() -> void:
	_hacked = false
	_key_jumps = 0
	_was_airborne_on_desk = false
	_mouse_joke_played = false
	if _screen_mat:
		_screen_mat.albedo_color = Color(0.12, 0.34, 0.56)
		_screen_mat.emission = Color(0.18, 0.52, 0.82)
	if _screen_lbl:
		_screen_lbl.text = "MANAGER PC\nWiFi Vacuum:\nSTANDBY"
