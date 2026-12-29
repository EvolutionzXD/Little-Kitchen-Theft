extends RigidBody3D
class_name PushableProp
## ============================================================================
## PushableProp — Deliberate [E] Push Physics Prop (Boxes, Crates, Cans)
## ============================================================================
## - Mouse no longer nudges boxes accidentally on body bump.
## - Standing beside a PushableProp shows a tiny "[E] Push" prompt.
## - Pressing [E] computes the horizontal vector from Mouse Center -> Prop Center
##   and slides the prop cleanly along that exact direction!
## - Falling/crashing still emits loud noise on SoundEventBus to lure ChefAI.
## ============================================================================

signal prop_crashed(world_pos: Vector3, prop_name: String)

@export var prop_display_name: String = "Đồ vật"
@export var push_mass: float = 1.4
@export var push_interact_radius: float = 0.78
@export var push_impulse_strength: float = 6.2
@export var impact_speed_threshold: float = 1.25
@export var impact_noise_radius: float = 16.0
@export var impact_loudness: float = 3.0
@export var is_step_crate: bool = false
@export var max_crate_horiz_speed: float = 4.0
@export var max_prop_horiz_speed: float = 4.2
@export var max_upward_speed: float = 0.8

var _noise_cooldown: float = 0.0
var _push_cooldown: float = 0.0
var _last_speed: float = 0.0
var _spawn_grace: float = 0.6
var _mouse: Node3D = null
var _is_mouse_near: bool = false
var _prompt_lbl: Label3D = null
var _spawn_transform: Transform3D = Transform3D.IDENTITY


func bind_mouse(mouse_node: Node3D) -> void:
	_mouse = mouse_node


func _ready() -> void:
	mass = maxf(push_mass, 0.35)
	collision_layer = 1
	collision_mask = 3
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.85 if is_step_crate else 0.24
	pmat.bounce = 0.0
	physics_material_override = pmat
	linear_damp = 4.5 if is_step_crate else 1.2
	angular_damp = 5.5 if is_step_crate else 2.0
	if is_step_crate:
		axis_lock_angular_x = true
		axis_lock_angular_z = true
	body_entered.connect(_on_body_entered)
	_build_tiny_push_prompt()
	_spawn_transform = global_transform
	add_to_group("pushable_props")
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_prop):
		gm.run_reset.connect(reset_prop)


func reset_prop() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _spawn_transform
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _spawn_transform)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	sleeping = false
	_spawn_grace = 0.6
	_noise_cooldown = 0.0
	_push_cooldown = 0.0
	_last_speed = 0.0
	_is_mouse_near = false
	if _prompt_lbl:
		_prompt_lbl.visible = false
	reset_physics_interpolation()


func _build_tiny_push_prompt() -> void:
	_prompt_lbl = Label3D.new()
	_prompt_lbl.name = "TinyPushPrompt"
	_prompt_lbl.text = "[E] Push"
	_prompt_lbl.position = Vector3(0.0, 0.36 if is_step_crate else 0.24, 0.0)
	_prompt_lbl.pixel_size = 0.0028
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.modulate = Color(1.0, 0.92, 0.56, 0.95)
	_prompt_lbl.outline_size = 6
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)


func _process(delta: float) -> void:
	if _push_cooldown > 0.0:
		_push_cooldown = maxf(_push_cooldown - delta, 0.0)
	if _mouse == null or not is_instance_valid(_mouse):
		if is_inside_tree() and get_tree() != null:
			_mouse = get_tree().get_first_node_in_group("player") as Node3D
	if _mouse == null or not is_instance_valid(_mouse):
		return
	var dist_xz := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	var dy := _mouse.global_position.y - global_position.y
	var effective_radius := push_interact_radius if is_step_crate else minf(push_interact_radius, 0.62)
	# Show prompt ONLY when standing right beside the prop (not perched on top of it!)
	var in_rng := dist_xz <= effective_radius and dist_xz >= 0.14 and dy < 0.28 and dy > -0.55
	var now_near := in_rng and InteractableBase.report_prompt_candidate(self, dist_xz)
	_is_mouse_near = now_near
	if _prompt_lbl:
		if now_near:
			var am_p := get_node_or_null("/root/AudioManager")
			var raw_p: String = str(am_p.call("tr_pair", "[E] Đẩy", "[E] Push")) if (am_p and am_p.has_method("tr_pair")) else "[E] Đẩy"
			_prompt_lbl.text = str(am_p.call("format_prompt_text", raw_p)) if (am_p and am_p.has_method("format_prompt_text")) else raw_p
		_prompt_lbl.visible = now_near


func _unhandled_input(event: InputEvent) -> void:
	if not _is_mouse_near or _push_cooldown > 0.0 or _mouse == null or not is_instance_valid(_mouse):
		return
	if event.is_action_pressed("interact"):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		push_from_mouse(_mouse.global_position)


func push_from_mouse(mouse_world_pos: Vector3) -> void:
	var push_vec := Vector3(global_position.x - mouse_world_pos.x, 0.0, global_position.z - mouse_world_pos.z)
	if push_vec.length_squared() < 0.0004:
		return
	var push_dir := push_vec.normalized()
	_push_cooldown = 0.25
	sleeping = false
	apply_central_impulse(push_dir * push_impulse_strength * mass)
	if not is_step_crate:
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_3d"):
			am.play_sfx_3d("prop_push", global_position, 5.0, -16.0, 0.05, randf_range(0.92, 1.06))


func _physics_process(delta: float) -> void:
	if _spawn_grace > 0.0:
		_spawn_grace = maxf(_spawn_grace - delta, 0.0)
	if _noise_cooldown > 0.0:
		_noise_cooldown = maxf(_noise_cooldown - delta, 0.0)
	_last_speed = linear_velocity.length()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var v := state.linear_velocity
	var max_h := max_crate_horiz_speed if is_step_crate else max_prop_horiz_speed
	var h := Vector2(v.x, v.z)
	if h.length() > max_h:
		var clamped := h.normalized() * max_h
		v.x = clamped.x
		v.z = clamped.y
	if v.y > max_upward_speed:
		v.y = max_upward_speed
	state.linear_velocity = v


func _on_body_entered(body: Node) -> void:
	if is_step_crate:
		return
	if _spawn_grace > 0.0 or _noise_cooldown > 0.0:
		return
	if body is MouseController:
		return
	var impact := maxf(_last_speed, linear_velocity.length())
	if impact < impact_speed_threshold:
		return

	_noise_cooldown = 0.75
	var sound_bus := get_node_or_null("/root/SoundEventBus")
	if sound_bus and sound_bus.has_method("emit_sound"):
		sound_bus.emit_sound(global_position, impact_noise_radius, impact_loudness, "prop_crash")
	prop_crashed.emit(global_position, prop_display_name)
