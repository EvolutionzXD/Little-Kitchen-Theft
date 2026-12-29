extends "res://scripts/interactables/InteractableBase.gd"
class_name SafeManualNoteProp
## ============================================================================
## SafeManualNoteProp — Illustrated 3D Paper Manual Dropped From Random Trash Bin
## ============================================================================
## Flat 3D vintage paper plane showing a schematic illustration of the Smart Safe's
## 2 modes (Online PIN vs Offline Backup Key) directly on the mesh, plus [E] Read
## opens NoteViewerUI with full details.
## ============================================================================

const DIAGRAM_TEX_PATH := "res://assets/decals/safe_manual_diagram.png"
const MANUAL_TITLE := "HƯỚNG DẪN SỬ DỤNG KÉT SẮT THÔNG MINH"
const MANUAL_BODY := """MODEL: SMART-SAFE WIFI PRO

• CHẾ ĐỘ 1 — CÓ MẠNG / CÓ ĐIỆN (ONLINE):
  Két tự động khóa điện tử bằng MẬT KHẨU (PIN).
  Ổ khóa cơ phía dưới được chốt kín.

• CHẾ ĐỘ 2 — MẤT MẠNG / MẤT ĐIỆN (OFFLINE):
  Khi mất nguồn điện hoặc rớt mạng, khóa điện tử tự ngắt
  và mở chốt dự phòng cho PHÍM CHÌA KHÓA CƠ (Chìa Vàng).

(Ghi chú của Sếp: Nhớ cất chìa dự phòng cẩn thận,
đừng để rơi lẫn vào thùng rác ngoài phòng ăn!)"""

var _sheet_root: Node3D = null
var _read_count: int = 0


func _ready() -> void:
	interact_radius = 1.05
	max_height_diff = 0.70
	tiny_prompt_text = "[E] Đọc giấy hướng dẫn"
	tiny_prompt_offset = Vector3(0.0, 0.28, 0.0)
	super._ready()
	add_to_group("safe_manual_notes")
	_build_sheet_mesh()


func _build_sheet_mesh() -> void:
	_sheet_root = Node3D.new()
	_sheet_root.name = "SafeManualSheet"
	add_child(_sheet_root)

	# Flat vintage paper plane lying naturally on the floor (slightly angled)
	var paper := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.36, 0.008, 0.46)
	paper.mesh = pm
	paper.position = Vector3(0.0, 0.012, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.96, 0.92, 0.82)
	pmat.roughness = 0.86
	if _shared_outline_mat != null:
		pmat.next_pass = _shared_outline_mat
	paper.material_override = pmat
	_sheet_root.add_child(paper)

	# Printed schematic diagram of the Smart Safe directly on the top face of the paper!
	var diagram := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.42)
	diagram.mesh = qm
	diagram.position = Vector3(0.0, 0.018, 0.0)
	diagram.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.roughness = 0.78
	var tex := _load_diagram_tex()
	if tex != null:
		dmat.albedo_texture = tex
	else:
		dmat.albedo_color = Color(0.92, 0.88, 0.76)
	diagram.material_override = dmat
	_sheet_root.add_child(diagram)

	# Subtle warm highlight so the spilled manual catches the player's eye on the dark floor
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 0.22, 0.0)
	glow.light_color = Color(1.0, 0.90, 0.65)
	glow.light_energy = 0.55
	glow.omni_range = 1.8
	_sheet_root.add_child(glow)


func _load_diagram_tex() -> Texture2D:
	if FileAccess.file_exists(DIAGRAM_TEX_PATH):
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(DIAGRAM_TEX_PATH)) == OK:
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(DIAGRAM_TEX_PATH):
		return load(DIAGRAM_TEX_PATH) as Texture2D
	return null


func _process(_delta: float) -> void:
	if not visible:
		set_tiny_prompt_visible(false)
		_is_mouse_near = false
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
	var am_k := get_node_or_null("/root/AudioManager")
	var raw_lbl: String = str(am_k.call("tr_pair", "[E] Đọc giấy hướng dẫn", "[E] Read manual")) if (am_k and am_k.has_method("tr_pair")) else "[E] Đọc giấy hướng dẫn"
	set_tiny_prompt_visible(now_near, raw_lbl)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _is_mouse_near:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		_open_in_viewer()


func _open_in_viewer() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("note_flip", -4.0)
	_read_count += 1
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		var nv := get_tree().current_scene.find_child("NoteViewerUI", true, false)
		if nv != null and nv.has_method("open_image_note"):
			nv.call("open_image_note", MANUAL_TITLE, DIAGRAM_TEX_PATH)
		elif nv != null and nv.has_method("open_note"):
			nv.call("open_note", MANUAL_TITLE, MANUAL_BODY)
	# Play British narrator "Mice can't read, mate" (1st) / "Still trying?" (2nd)!
	var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
	if svs == null and is_inside_tree() and get_tree() != null and get_tree().root != null:
		svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
	if svs and svs.has_method("play_cue"):
		if _read_count == 1:
			svs.call("play_cue", "safe_manual_read_1", false)
		elif _read_count == 2:
			svs.call("play_cue", "safe_manual_read_2", false)
