extends Area3D
class_name MouseTrapProp
## Physical mouse trap placed by Chef's TRAP_AMBUSH state near frequently used mouse holes or hide spots.
## Readable metallic glint makes it visible in darkness; stepping on it snares the mouse & alerts Chef,
## while pushing any PushableProp into it safely springs/disarms the trap.

enum TrapState {
	ARMED,
	SPRUNG,
}

signal trap_triggered_mouse(world_pos: Vector3)
signal trap_disarmed_by_prop(world_pos: Vector3, prop_name: String)

@export var snap_noise_radius: float = 22.0
@export var snap_loudness: float = 3.0
@export var mouse_hold_duration: float = 1.1
@export var mouse_slow_duration: float = 2.5

var current_state: TrapState = TrapState.ARMED

var _spring_bar: Node3D = null
var _glint_light: OmniLight3D = null
var _warning_mat: StandardMaterial3D = null


func _ready() -> void:
	collision_layer = 8
	collision_mask = 3
	add_to_group("mouse_traps")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(0.42, 0.24, 0.42)
		col.shape = box
		col.position = Vector3(0.0, 0.12, 0.0)
		add_child(col)

	_build_visuals()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _build_visuals() -> void:
	if get_node_or_null("TrapVisual") != null:
		return

	var vis := Node3D.new()
	vis.name = "TrapVisual"
	add_child(vis)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.36, 0.20, 0.08)
	wood_mat.roughness = 0.72

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.84, 0.86, 0.90)
	metal_mat.metallic = 0.92
	metal_mat.roughness = 0.22
	metal_mat.emission_enabled = true
	metal_mat.emission = Color(0.65, 0.72, 0.85)
	metal_mat.emission_energy_multiplier = 0.35

	_warning_mat = StandardMaterial3D.new()
	_warning_mat.albedo_color = Color(1.0, 0.32, 0.18)
	_warning_mat.emission_enabled = true
	_warning_mat.emission = Color(1.0, 0.28, 0.14)
	_warning_mat.emission_energy_multiplier = 1.6

	# Walnut trap board
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.032, 0.42)
	board.mesh = bm
	board.position = Vector3(0.0, 0.016, 0.0)
	board.material_override = wood_mat
	vis.add_child(board)

	# Small bait trigger plate (readable yellow-orange accent)
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.10, 0.025, 0.10)
	plate.mesh = pm
	plate.position = Vector3(0.0, 0.04, 0.11)
	plate.material_override = _warning_mat
	vis.add_child(plate)

	# Metallic snap bar
	_spring_bar = Node3D.new()
	_spring_bar.position = Vector3(0.0, 0.036, 0.0)
	_spring_bar.rotation_degrees.x = -24.0
	vis.add_child(_spring_bar)

	var bar := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.28, 0.024, 0.024)
	bar.mesh = sbm
	bar.position = Vector3(0.0, 0.0, -0.13)
	bar.material_override = metal_mat
	_spring_bar.add_child(bar)

	for side_x in [-0.13, 0.13]:
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.022, 0.022, 0.16)
		arm.mesh = am
		arm.position = Vector3(side_x, 0.0, -0.06)
		arm.material_override = metal_mat
		_spring_bar.add_child(arm)

	# Faint readable glint light that stays on during Blackout
	_glint_light = OmniLight3D.new()
	_glint_light.position = Vector3(0.0, 0.12, 0.0)
	_glint_light.light_color = Color(1.0, 0.42, 0.24)
	_glint_light.light_energy = 0.28
	_glint_light.omni_range = 1.05
	_glint_light.set_meta("keep_on_in_blackout", true)
	vis.add_child(_glint_light)


func _on_body_entered(body: Node3D) -> void:
	if current_state != TrapState.ARMED:
		return
	if body is PushableProp:
		disarm_by_prop(body as PushableProp)
	elif body is MouseController:
		trigger_on_mouse(body as MouseController)


func disarm_by_prop(prop: PushableProp) -> bool:
	if current_state != TrapState.ARMED:
		return false
	current_state = TrapState.SPRUNG
	_apply_sprung_visuals()

	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, snap_noise_radius * 0.85, snap_loudness * 0.85, "mouse_trap_disarm")

	var prop_label := prop.prop_display_name if prop != null else "Đồ vật"
	trap_disarmed_by_prop.emit(global_position, prop_label)
	return true


func trigger_on_mouse(mouse: MouseController) -> bool:
	if current_state != TrapState.ARMED or mouse == null:
		return false
	if mouse.is_caught or mouse.is_struggling or mouse.escape_invuln_timer > 0.0:
		return false

	current_state = TrapState.SPRUNG
	_apply_sprung_visuals()

	if mouse.has_method("apply_trap_snare"):
		mouse.apply_trap_snare(mouse_hold_duration, mouse_slow_duration)
	if mouse.camera_rig and mouse.camera_rig.has_method("add_trauma"):
		mouse.camera_rig.add_trauma(0.45)

	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, snap_noise_radius, snap_loudness, "mouse_trap_snap")

	trap_triggered_mouse.emit(global_position)
	return true


func _apply_sprung_visuals() -> void:
	if _spring_bar:
		_spring_bar.rotation_degrees.x = 165.0
	if _glint_light:
		_glint_light.light_energy = 0.04
	if _warning_mat:
		_warning_mat.emission_energy_multiplier = 0.1
