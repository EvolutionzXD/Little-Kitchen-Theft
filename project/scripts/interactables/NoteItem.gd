extends Area3D
class_name NoteItem
## ============================================================================
## NoteItem — Diegetic 3D World Paper Note (Read Directly on Table or Wall!)
## ============================================================================
## Non-interactive physical paper clue placed on tables or pinned on walls.
## Players look directly at the 3D paper sheet to read its printed clue —
## NO button prompt, NO popup UI interruption!
## ============================================================================

signal prompt_requested(text: String, duration: float)
signal note_opened(note: NoteItem)

enum PlacementMode {
	ON_TABLE,
	ON_WALL,
}

const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

@export var note_id: String = "note_1"
@export var note_title: String = "Ghi chú"
@export_multiline var note_body: String = ""
@export var interact_radius: float = 1.25
@export var placement_mode: PlacementMode = PlacementMode.ON_TABLE
@export var wall_yaw_deg: float = 0.0

var is_read: bool = false
var _mouse: MouseController = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	add_to_group("note_items")
	_build_visuals()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_note):
		gm.run_reset.connect(reset_note)


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func reset_note() -> void:
	is_read = false


func _build_visuals() -> void:
	if get_node_or_null("PaperSheet") != null:
		return

	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = INK_OUTLINE_SHADER
	outline_mat.set_shader_parameter("outline_color", Color(0.08, 0.06, 0.04, 1.0))
	outline_mat.set_shader_parameter("outline_width", 0.006)

	var holder := Node3D.new()
	holder.name = "PaperSheet"
	if placement_mode == PlacementMode.ON_WALL:
		holder.rotation_degrees = Vector3(90.0, wall_yaw_deg, 0.0)
	else:
		holder.rotation_degrees = Vector3(0.0, wall_yaw_deg, 0.0)
	add_child(holder)

	# Simple crisp 3D paper sheet mesh
	var paper := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.008, 0.54)
	paper.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.93, 0.82)
	mat.roughness = 0.82
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.92, 0.80)
	mat.emission_energy_multiplier = 0.25
	mat.next_pass = outline_mat
	paper.material_override = mat
	holder.add_child(paper)

	# Small red pushpin when pinned on a wall
	if placement_mode == PlacementMode.ON_WALL:
		var pin := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.024
		pm.height = 0.032
		pin.mesh = pm
		pin.position = Vector3(0.0, 0.016, -0.22)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.82, 0.16, 0.14)
		pmat.roughness = 0.35
		pin.material_override = pmat
		holder.add_child(pin)

	# Printed readable text directly on the paper face (no popup needed!)
	var lbl := Label3D.new()
	lbl.name = "PaperText"
	lbl.text = "%s\n──────────\n%s" % [note_title.to_upper(), note_body]
	lbl.position = Vector3(0.0, 0.009, 0.0)
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lbl.pixel_size = 0.00145
	lbl.font_size = 24
	lbl.width = 290.0
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.modulate = Color(0.10, 0.08, 0.06)
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.double_sided = false
	holder.add_child(lbl)


func open_note() -> void:
	# Kept for legacy unit-test compatibility only (in-game notes are read directly by looking!)
	is_read = true
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("mark_note_read"):
		gm.mark_note_read(note_id)
	note_opened.emit(self)
