extends Area3D
class_name NoteItem
## Collectible/readable paper note clue in the world. Press [Q] to open NoteViewerUI.

signal prompt_requested(text: String, duration: float)
signal note_opened(note: NoteItem)

@export var note_id: String = "note_1"
@export var note_title: String = "Ghi chú"
@export_multiline var note_body: String = ""
@export var interact_radius: float = 1.25

var is_read: bool = false
var _mouse: MouseController = null
var _showing_prompt: bool = false
var _glow_light: OmniLight3D = null


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	add_to_group("note_items")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(0.55, 0.45, 0.55)
		col.shape = box
		add_child(col)

	_build_visuals()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_note):
		gm.run_reset.connect(reset_note)


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func reset_note() -> void:
	is_read = false
	_showing_prompt = false
	if _glow_light:
		_glow_light.light_energy = 0.45


func _build_visuals() -> void:
	if get_node_or_null("PaperSheet") != null:
		return
	var paper := MeshInstance3D.new()
	paper.name = "PaperSheet"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.014, 0.36)
	paper.mesh = bm

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.88, 0.68)
	mat.roughness = 0.65
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.82, 0.45)
	mat.emission_energy_multiplier = 0.45
	paper.material_override = mat
	add_child(paper)

	_glow_light = OmniLight3D.new()
	_glow_light.position = Vector3(0.0, 0.18, 0.0)
	_glow_light.light_color = Color(1.0, 0.86, 0.48)
	_glow_light.light_energy = 0.45
	_glow_light.omni_range = 1.4
	_glow_light.set_meta("keep_on_in_blackout", true)
	add_child(_glow_light)


func _process(_delta: float) -> void:
	if _mouse == null or not is_instance_valid(_mouse) or _mouse.is_caught or _mouse.is_struggling:
		_clear_prompt()
		return
	if bool(_mouse.get("is_dragging_heavy")) or float(_mouse.get("_drag_toggle_lock_timer")) > 0.0 or CarryableItem.has_carried_item():
		_clear_prompt()
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and int(gm.get("current_state")) != gm.GameState.PLAYING:
		_clear_prompt()
		return

	if _mouse.global_position.distance_to(global_position) <= interact_radius:
		_showing_prompt = true
		var tag := " (Đã đọc)" if is_read else ""
		prompt_requested.emit("[Q] Đọc ghi chú: %s%s" % [note_title, tag], 0.0)
		if Input.is_action_just_pressed("env_interact"):
			open_note()
	else:
		_clear_prompt()


func open_note() -> void:
	is_read = true
	if _glow_light:
		_glow_light.light_energy = 0.22
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("mark_note_read"):
		gm.mark_note_read(note_id)
	_clear_prompt()
	note_opened.emit(self)


func _clear_prompt() -> void:
	if _showing_prompt:
		_showing_prompt = false
		prompt_requested.emit("", 0.0)
