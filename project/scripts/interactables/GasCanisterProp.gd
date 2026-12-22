extends "res://scripts/interactables/InteractableBase.gd"
## ============================================================================
## GasCanisterProp — Route 1 to Bust Back Door (Push in Dark + 3s Spark BOOM!)
## ============================================================================
## - Starts tucked realistically beside the East end of the Kitchen Stove (10.85, 0, -5.85).
## - Mouse pushes it with [E] Push (safest during Blackout when lights are OFF!).
## - If lights are ON and Chef spots it displaced, Chef returns it beside the Stove!
## - Once pushed near the locked Back Door (15.72, 4.75), pressing [E] opens the
##   valve & sparks it -> 3s hissing countdown -> BOOM! Unlocks the Back Door!
## ============================================================================

signal back_door_busted(method: String)

const BACK_DOOR_POS := Vector3(15.72, 0.0, 4.75)
const RESTOCK_DELAY_SEC: float = 30.0

var _origin_pos: Vector3 = Vector3(10.85, 0.0, -5.85)
var _exploded: bool = false
var _fuse_active: bool = false
var _fuse_timer: float = 0.0
var _restock_timer: float = 0.0
var _needs_chef_restock: bool = false
var _slide_vel: Vector3 = Vector3.ZERO
var _visual_root: Node3D = null
var _spark_light: OmniLight3D = null


func _ready() -> void:
	interact_radius = 0.98
	max_height_diff = 0.75
	tiny_prompt_text = "[E] Push"
	tiny_prompt_offset = Vector3(0.0, 0.72, 0.0)
	super._ready()
	add_to_group("gas_canisters")
	_origin_pos = position
	_build_canister_mesh()


func _build_canister_mesh() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "GasCanisterVisual"
	add_child(_visual_root)

	var mat_red := _make_mat(Color(0.84, 0.16, 0.14), 0.36, 0.35)
	var mat_metal := _make_mat(Color(0.75, 0.72, 0.65), 0.30, 0.80)
	var mat_brass := _make_mat(Color(0.92, 0.72, 0.22), 0.28, 0.85)

	var body := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.19
	bcyl.bottom_radius = 0.19
	bcyl.height = 0.56
	bcyl.radial_segments = 12
	body.mesh = bcyl
	body.position = Vector3(0.0, 0.28, 0.0)
	body.material_override = mat_red
	_visual_root.add_child(body)

	var collar := MeshInstance3D.new()
	var ccyl := CylinderMesh.new()
	ccyl.top_radius = 0.14
	ccyl.bottom_radius = 0.16
	ccyl.height = 0.10
	ccyl.radial_segments = 10
	collar.mesh = ccyl
	collar.position = Vector3(0.0, 0.59, 0.0)
	collar.material_override = mat_metal
	_visual_root.add_child(collar)

	var valve := MeshInstance3D.new()
	var vcyl := CylinderMesh.new()
	vcyl.top_radius = 0.06
	vcyl.bottom_radius = 0.06
	vcyl.height = 0.06
	valve.mesh = vcyl
	valve.position = Vector3(0.0, 0.65, 0.0)
	valve.material_override = mat_brass
	_visual_root.add_child(valve)

	_spark_light = OmniLight3D.new()
	_spark_light.position = Vector3(0.0, 0.68, 0.0)
	_spark_light.light_color = Color(1.0, 0.52, 0.12)
	_spark_light.light_energy = 0.0
	_spark_light.omni_range = 4.5
	_visual_root.add_child(_spark_light)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _shared_outline_mat != null:
		m.next_pass = _shared_outline_mat
	return m


func is_displaced() -> bool:
	if _exploded or _fuse_active:
		return false
	return Vector2(position.x - _origin_pos.x, position.z - _origin_pos.z).length() > 0.85


func return_to_stove_by_chef() -> void:
	if _exploded or _fuse_active:
		return
	_slide_vel = Vector3.ZERO
	position = _origin_pos


func needs_chef_restock() -> bool:
	return _exploded and _needs_chef_restock


func get_origin_pos() -> Vector3:
	return _origin_pos


func restock_by_chef() -> void:
	_exploded = false
	_fuse_active = false
	_fuse_timer = 0.0
	_restock_timer = 0.0
	_needs_chef_restock = false
	_slide_vel = Vector3.ZERO
	position = _origin_pos
	if _visual_root:
		_visual_root.visible = true
	if _spark_light:
		_spark_light.light_energy = 0.0
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_push", global_position, 10.0, -6.0, 0.05, 0.92)
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() and get_tree() != null else null
	if hud and hud.has_method("show_notification"):
		hud.call("show_notification", "🛢️ Đầu bếp vừa đem bình gas mới đặt lại cạnh bếp!", 3.5)


func _is_near_back_door() -> bool:
	return Vector2(global_position.x - BACK_DOOR_POS.x, global_position.z - BACK_DOOR_POS.z).length() <= 1.95


func _process(delta: float) -> void:
	if _exploded:
		_is_mouse_near = false
		set_tiny_prompt_visible(false)
		if not _needs_chef_restock:
			_restock_timer -= delta
			if _restock_timer <= 0.0:
				_restock_timer = 0.0
				_needs_chef_restock = true
		return

	# Smooth sliding physics with Layer-1 wall/island raycast + world clamp inside Kitchen/Hallway
	if _slide_vel.length_squared() > 0.001:
		var step := _slide_vel * delta
		var blocked := false
		if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
			var sdir := step.normalized()
			var from_p := global_position + Vector3(0.0, 0.25, 0.0)
			var to_p := from_p + step + sdir * 0.20
			var q := PhysicsRayQueryParameters3D.create(from_p, to_p, 1)
			q.collide_with_areas = false
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				blocked = true
		if blocked:
			_slide_vel = Vector3.ZERO
		else:
			var next_p := position + step
			next_p.x = clampf(next_p.x, 2.4, 15.35)
			next_p.z = clampf(next_p.z, -6.0, 5.5)
			position = next_p
			_slide_vel = _slide_vel.move_toward(Vector3.ZERO, delta * 7.5)

	if _fuse_active:
		_is_mouse_near = false
		set_tiny_prompt_visible(false)
		_fuse_timer -= delta
		if _spark_light:
			_spark_light.light_energy = 4.5 if (int(_fuse_timer * 18.0) % 2 == 0) else 0.8
		if _fuse_timer <= 0.0:
			_detonate()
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
	var prompt_str := "[E] Spark & BOOM!" if _is_near_back_door() else "[E] Push Gas"
	set_tiny_prompt_visible(now_near, prompt_str)


func _unhandled_input(event: InputEvent) -> void:
	if _exploded or _fuse_active or not _is_mouse_near:
		return
	if event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		if _is_near_back_door():
			_start_fuse()
		else:
			_push_from_mouse()


func _push_from_mouse() -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		return
	var dir := global_position - _mouse.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3(1.0, 0.0, 0.0)
	_slide_vel = dir.normalized() * 4.4


func _start_fuse() -> void:
	_fuse_active = true
	_fuse_timer = 3.0
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_notification"):
		hud.call("show_notification", "🛢️ Bình gas đang xì tia lửa... CHẠY LÙI NGAY (3s)!", 3.0)


func _detonate() -> void:
	_fuse_active = false
	_exploded = true
	_restock_timer = RESTOCK_DELAY_SEC
	_needs_chef_restock = false
	if _visual_root:
		_visual_root.visible = false
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", global_position, 22.0, 4.0, 0.05, 0.68)
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 28.0, 4.0, "gas_explosion")
	if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.75)
	back_door_busted.emit("gas_boom")


func reset_canister() -> void:
	_exploded = false
	_fuse_active = false
	_fuse_timer = 0.0
	_restock_timer = 0.0
	_needs_chef_restock = false
	_slide_vel = Vector3.ZERO
	position = _origin_pos
	if _visual_root:
		_visual_root.visible = true
	if _spark_light:
		_spark_light.light_energy = 0.0
