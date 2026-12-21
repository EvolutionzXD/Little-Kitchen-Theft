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


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func _ready() -> void:
	_shared_outline_mat = ShaderMaterial.new()
	_shared_outline_mat.shader = INK_OUTLINE_SHADER
	_shared_outline_mat.set_shader_parameter("outline_color", Color(0.06, 0.04, 0.02, 1.0))
	_shared_outline_mat.set_shader_parameter("outline_width", 0.014)
	_build_tiny_prompt_label()


func _build_tiny_prompt_label() -> void:
	_tiny_prompt_lbl = Label3D.new()
	_tiny_prompt_lbl.name = "TinyPromptLabel"
	_tiny_prompt_lbl.text = tiny_prompt_text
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
		_tiny_prompt_lbl.text = custom_text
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
