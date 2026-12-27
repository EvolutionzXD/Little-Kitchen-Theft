extends Node3D
class_name InteractableBase
## ============================================================================
## InteractableBase — Shared OOP Base Class for 3D Interactable World Props
## ============================================================================
## Provides unified proximity detection, minimalist tiny 3D prompt Label3D,
## shared ink-outline material creation, and mouse binding for child props.
## ============================================================================

signal prompt_requested(text: String, duration: float)

const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

@export var interact_radius: float = 1.05
@export var max_height_diff: float = 0.70
@export var tiny_prompt_text: String = "[E]"
@export var tiny_prompt_offset: Vector3 = Vector3(0.0, 0.30, 0.0)

var _mouse: MouseController = null
var _is_mouse_near: bool = false
var _tiny_prompt_lbl: Label3D = null
var _shared_outline_mat: ShaderMaterial = null

# Global single-closest [E] prompt arbitration (only ONE closest [E] shows & triggers at a time!)
static var _arb_frame: int = -1
static var _best_candidate: Object = null
static var _best_dist: float = 99999.0
static var _prev_best_candidate: Object = null


static func report_prompt_candidate(candidate: Object, dist: float) -> bool:
	var f := Engine.get_process_frames()
	if f != _arb_frame:
		_prev_best_candidate = _best_candidate if (f - _arb_frame) <= 1 else null
		_best_candidate = null
		_best_dist = 99999.0
		_arb_frame = f
	if dist < _best_dist:
		_best_dist = dist
		_best_candidate = candidate
	# Winner from previous completed frame (or current if first candidate) -> zero flicker!
	if _prev_best_candidate != null and is_instance_valid(_prev_best_candidate):
		return _prev_best_candidate == candidate
	return _best_candidate == candidate


static func reset_arbitration() -> void:
	_arb_frame = -1
	_best_candidate = null
	_best_dist = 99999.0
	_prev_best_candidate = null


static func is_best_prompt_candidate(candidate: Object) -> bool:
	if _prev_best_candidate != null and is_instance_valid(_prev_best_candidate):
		return _prev_best_candidate == candidate
	return _best_candidate == candidate


func get_mouse_dist_xz() -> float:
	if _mouse == null or not is_instance_valid(_mouse):
		return 99999.0
	return Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func _ready() -> void:
	_shared_outline_mat = ShaderMaterial.new()
	_shared_outline_mat.shader = INK_OUTLINE_SHADER
	_shared_outline_mat.set_shader_parameter("outline_color", Color(0.06, 0.04, 0.02, 1.0))
	_shared_outline_mat.set_shader_parameter("outline_width", 0.014)
	_build_tiny_prompt_label()


func _format_key_prompt(raw: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("format_prompt_text"):
		return str(am.call("format_prompt_text", raw))
	return raw


func _build_tiny_prompt_label() -> void:
	_tiny_prompt_lbl = Label3D.new()
	_tiny_prompt_lbl.name = "TinyPromptLabel"
	_tiny_prompt_lbl.text = _format_key_prompt(tiny_prompt_text)
	_tiny_prompt_lbl.position = tiny_prompt_offset
	_tiny_prompt_lbl.pixel_size = 0.0028
	_tiny_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tiny_prompt_lbl.no_depth_test = true
	_tiny_prompt_lbl.modulate = Color(1.0, 0.92, 0.56, 0.95)
	_tiny_prompt_lbl.outline_size = 6
	_tiny_prompt_lbl.visible = false
	add_child(_tiny_prompt_lbl)


func set_tiny_prompt_visible(show_lbl: bool, custom_text: String = "") -> void:
	if _tiny_prompt_lbl == null:
		return
	if not custom_text.is_empty():
		_tiny_prompt_lbl.text = _format_key_prompt(custom_text)
	elif show_lbl:
		_tiny_prompt_lbl.text = _format_key_prompt(tiny_prompt_text)
	_tiny_prompt_lbl.visible = show_lbl


func is_mouse_in_range() -> bool:
	if _mouse == null or not is_instance_valid(_mouse):
		return false
	var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	var dy := absf(_mouse.global_position.y - global_position.y)
	return dist_xz <= interact_radius and dy <= max_height_diff


func make_ink_material(col: Color, rough: float = 0.65, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _shared_outline_mat != null:
		m.next_pass = _shared_outline_mat
	return m
