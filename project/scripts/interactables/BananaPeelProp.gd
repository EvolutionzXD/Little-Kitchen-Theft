extends Node3D
class_name BananaPeelProp
## Interactive Banana Peel item found near trash cans!
## - Mouse can chew/pick up in mouth ("[E] Gặm vỏ chuối") and carry it (shown in 3-ring inventory HUD).
## - Press [Q] to drop/spit it out ("[Q] Nhả vỏ chuối") onto the floor as a live slip trap!
## - When Chef steps on an armed Banana Peel, he SLIPS & FALLS (5-frame animation) and is stunned for 3.5s!

signal prompt_requested(text: String, duration: float)
signal peel_picked_up(icon: String, label: String)
signal peel_dropped(label_substring: String)

const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

enum PeelState {
	ON_GROUND_IDLE,  # Sitting near trash can, ready for mouse to pick up
	CARRIED_BY_MOUSE,# Held in mouse's mouth!
	ARMED_TRAP,      # Dropped on floor — will trip Chef!
	CONSUMED,        # Already slipped Chef; respawns later near trash
}

@export var pickup_radius: float = 0.95
@export var chef_slip_radius: float = 0.95
@export var stun_duration: float = 3.6
@export var respawn_delay: float = 35.0

var state: PeelState = PeelState.ON_GROUND_IDLE
var _mouse: MouseController = null
var _chef: ChefController = null
var _spawn_pos: Vector3 = Vector3.ZERO
var _respawn_timer: float = 0.0
var _in_range: bool = false
var _visual_root: Node3D = null
var _prompt_lbl: Label3D = null


func bind_targets(mouse: MouseController, chef: ChefController) -> void:
	_mouse = mouse
	_chef = chef


func _ready() -> void:
	_spawn_pos = global_position
	_build_banana_peel_mesh()


func _process(delta: float) -> void:
	match state:
		PeelState.ON_GROUND_IDLE:
			_check_mouse_pickup_range()
		PeelState.CARRIED_BY_MOUSE:
			if _mouse and is_instance_valid(_mouse):
				var fwd := Vector3(sin(_mouse.rotation.y), 0.0, cos(_mouse.rotation.y))
				if _mouse.billboard_sprite:
					var ang := _mouse.billboard_sprite.facing_angle_rad
					fwd = Vector3(sin(ang), 0.0, cos(ang))
				global_position = _mouse.global_position + fwd * 0.24 + Vector3(0.0, 0.14, 0.0)
				rotation.y += delta * 2.0
		PeelState.ARMED_TRAP:
			_check_mouse_pickup_range()
			_check_chef_slip()
		PeelState.CONSUMED:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				_respawn_peel()


func _unhandled_input(event: InputEvent) -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		return
	if state == PeelState.CARRIED_BY_MOUSE:
		if event.is_action_pressed("drag_action") or event.is_action_pressed("drop_item") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q):
			_drop_peel_as_trap()
			get_viewport().set_input_as_handled()
	elif state in [PeelState.ON_GROUND_IDLE, PeelState.ARMED_TRAP] and _in_range:
		if event.is_action_pressed("interact"):
			_pickup_peel()
			get_viewport().set_input_as_handled()


func _check_mouse_pickup_range() -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		return
	var dist := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	var height_diff := absf(_mouse.global_position.y - global_position.y)
	var now_in := dist <= pickup_radius and height_diff <= 0.65
	if _prompt_lbl:
		_prompt_lbl.visible = now_in
	if now_in and not _in_range:
		prompt_requested.emit("[E] Gặm vỏ chuối", 2.0)
	_in_range = now_in


func _pickup_peel() -> void:
	state = PeelState.CARRIED_BY_MOUSE
	_in_range = false
	if _prompt_lbl:
		_prompt_lbl.visible = false
	peel_picked_up.emit("🍌", "Vỏ Chuối")
	prompt_requested.emit("🍌 Đang ngậm Vỏ Chuối! Nhấn [Q] để nhả ra đặt bẫy Đầu Bếp!", 3.5)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("cheese_pickup", -6.0, 1.25)


func _drop_peel_as_trap() -> void:
	state = PeelState.ARMED_TRAP
	if _mouse and is_instance_valid(_mouse):
		global_position = Vector3(_mouse.global_position.x, maxf(_mouse.global_position.y, 0.02), _mouse.global_position.z)
	rotation = Vector3.ZERO
	peel_dropped.emit("Vỏ Chuối")
	prompt_requested.emit("🍌 Đã nhả Vỏ Chuối xuống sàn! Dụ Đầu Bếp dẫm lên nào!", 3.0)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_push", global_position, 6.0, -6.0, 0.05, 1.35)


func _check_chef_slip() -> void:
	if _chef == null or not is_instance_valid(_chef) or not _chef.ai_active:
		return
	if _chef.current_state in [ChefController.AIState.STUNNED, ChefController.AIState.HOLDING_PLAYER]:
		return
	var dist := Vector2(_chef.global_position.x - global_position.x, _chef.global_position.z - global_position.z).length()
	if dist <= chef_slip_radius:
		state = PeelState.CONSUMED
		_respawn_timer = respawn_delay
		visible = false
		_chef.trigger_banana_slip(stun_duration)
		prompt_requested.emit("🍌💥 HẸ HẸ HẸ! Đầu Bếp trượt vỏ chuối ngã chỏng vó!!", 3.5)


func _respawn_peel() -> void:
	state = PeelState.ON_GROUND_IDLE
	global_position = _spawn_pos
	rotation = Vector3.ZERO
	visible = true


func _build_banana_peel_mesh() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = INK_OUTLINE_SHADER
	outline_mat.set_shader_parameter("outline_color", Color(0.06, 0.04, 0.02, 1.0))
	outline_mat.set_shader_parameter("outline_width", 0.014)

	var peel_mat := StandardMaterial3D.new()
	peel_mat.albedo_color = Color(0.98, 0.82, 0.14)
	peel_mat.roughness = 0.48
	peel_mat.next_pass = outline_mat

	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.32, 0.20, 0.08)
	stem_mat.roughness = 0.85
	stem_mat.next_pass = outline_mat

	# 3 curved banana peel petals splayed outward
	for i in 3:
		var ang := float(i) * TAU / 3.0
		var petal := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.025, 0.18)
		petal.mesh = bm
		petal.material_override = peel_mat
		petal.position = Vector3(sin(ang) * 0.09, 0.035, cos(ang) * 0.09)
		petal.rotation = Vector3(0.35, ang, 0.0)
		_visual_root.add_child(petal)

	# Brown stem crown at top center
	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.022
	sm.bottom_radius = 0.032
	sm.height = 0.07
	stem.mesh = sm
	stem.position = Vector3(0.0, 0.07, 0.0)
	stem.material_override = stem_mat
	_visual_root.add_child(stem)

	_prompt_lbl = Label3D.new()
	_prompt_lbl.text = "[E] Gặm vỏ chuối"
	_prompt_lbl.position = Vector3(0.0, 0.34, 0.0)
	_prompt_lbl.pixel_size = 0.004
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.modulate = Color(1.0, 0.90, 0.32)
	_prompt_lbl.outline_size = 7
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)
