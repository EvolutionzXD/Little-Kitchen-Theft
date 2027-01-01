extends RigidBody3D
class_name HeavyFoodItem
## Heavy Royal Cheese wedge unlocked from the 2-layer Vault.
## Press [Q] to drag (40% slower, no sprint/jump, periodic drag noise), and [Q] or Right-Click to drop anytime.

const CHEESE_MODEL_PATH: String = "res://assets/models/cheese_wedge/scene.gltf"

signal prompt_requested(text: String, duration: float)
signal drag_state_changed(is_dragging: bool)
signal dropped_loudly(world_pos: Vector3)

@export var item_name: String = "Phô Mai Hoàng Gia"
@export var food_value: int = 3
@export var food_weight: float = 2.5
@export var interact_radius: float = 1.15
@export var floor_drop_noise_radius: float = 18.0
@export var floor_drop_loudness: float = 3.0
@export var drag_follow_distance: float = 0.36

var is_being_dragged: bool = false
var is_secured: bool = false
var drag_carrier: MouseController = null

var _mouse: MouseController = null
var _showing_prompt: bool = false
var _last_speed: float = 0.0
var _floor_crash_cooldown: float = 0.0
var _spawn_grace: float = 0.5
var _toggle_lock_timer: float = 0.0
var _fall_vel_y: float = 0.0
var _fall_start_y: float = 0.0
var _spawn_transform: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	mass = 1.8
	collision_layer = 1
	collision_mask = 3
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp = 2.0
	angular_damp = 6.0
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	add_to_group("heavy_food_items")
	_build_visuals_and_collider()
	_spawn_transform = global_transform
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_heavy_item):
		gm.run_reset.connect(reset_heavy_item)


func reset_heavy_item() -> void:
	if is_being_dragged:
		end_drag()
	is_secured = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _spawn_transform
	_fall_vel_y = 0.0
	_fall_start_y = global_position.y
	_spawn_grace = 0.5
	_floor_crash_cooldown = 0.0
	_toggle_lock_timer = 0.0
	_clear_prompt()
	reset_physics_interpolation()


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func _build_visuals_and_collider() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(0.22, 0.18, 0.22)
		col.shape = box
		add_child(col)

	if get_node_or_null("CheeseVisual") == null:
		var vis := Node3D.new()
		vis.name = "CheeseVisual"
		add_child(vis)

		# Stylized low-poly Royal Cheese wedge (~100 vertices instead of 35,628-vert ZBrush sculpt!)
		var mi := MeshInstance3D.new()
		mi.name = "CheeseWedgeModel"
		var chm := CylinderMesh.new()
		chm.top_radius = 0.16
		chm.bottom_radius = 0.175
		chm.height = 0.15
		chm.radial_segments = 3
		chm.rings = 1
		mi.mesh = chm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(1.0, 0.84, 0.20)
		cmat.roughness = 0.30
		cmat.metallic = 0.12
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.72, 0.14)
		cmat.emission_energy_multiplier = 1.15
		mi.material_override = cmat
		vis.add_child(mi)

		var hole_mat := StandardMaterial3D.new()
		hole_mat.albedo_color = Color(0.78, 0.50, 0.08)
		hole_mat.roughness = 0.6
		for ho in [Vector3(0.035, 0.078, 0.02), Vector3(-0.045, 0.078, 0.03), Vector3(0.0, 0.078, -0.055)]:
			var hmi := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.026
			hm.bottom_radius = 0.026
			hm.height = 0.01
			hm.radial_segments = 6
			hm.rings = 1
			hmi.mesh = hm
			hmi.position = ho
			hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hmi.material_override = hole_mat
			vis.add_child(hmi)

		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 0.22, 0.0)
		light.light_color = Color(1.0, 0.82, 0.25)
		light.light_energy = 0.60
		light.omni_range = 1.9
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 5.0
		light.distance_fade_length = 2.5
		light.set_meta("keep_on_in_blackout", true)
		vis.add_child(light)


func _process(delta: float) -> void:
	_toggle_lock_timer = maxf(_toggle_lock_timer - delta, 0.0)
	if is_secured:
		_clear_prompt()
		return

	if is_being_dragged and drag_carrier != null and is_instance_valid(drag_carrier):
		_showing_prompt = true
		var am_hf1 := get_node_or_null("/root/AudioManager")
		prompt_requested.emit(str(am_hf1.call("tr_pair", "[Q] Thả %s" % item_name, "[Q] Drop %s" % item_name)) if (am_hf1 and am_hf1.has_method("tr_pair")) else ("[Q] Thả %s" % item_name), 0.0)
		if _toggle_lock_timer <= 0.0 and Input.is_action_just_pressed("env_interact"):
			end_drag()
		return

	if _mouse == null or not is_instance_valid(_mouse) or _mouse.is_caught or _mouse.is_struggling:
		_clear_prompt()
		return

	if bool(_mouse.get("is_dragging_heavy")) or _mouse.is_climbing or float(_mouse.get("_drag_toggle_lock_timer")) > 0.0 or CarryableItem.has_carried_item():
		_clear_prompt()
		return

	if _mouse.global_position.distance_to(global_position) <= interact_radius:
		_showing_prompt = true
		var am_hf2 := get_node_or_null("/root/AudioManager")
		prompt_requested.emit(str(am_hf2.call("tr_pair", "[Q] Kéo %s (+%d Thức ăn, Nặng)" % [item_name, food_value], "[Q] Drag %s (+%d Food, Heavy)" % [item_name, food_value])) if (am_hf2 and am_hf2.has_method("tr_pair")) else ("[Q] Kéo %s (+%d Thức ăn, Nặng)" % [item_name, food_value]), 0.0)
		if _toggle_lock_timer <= 0.0 and Input.is_action_just_pressed("env_interact"):
			begin_drag(_mouse)
			return
	else:
		_clear_prompt()


func _physics_process(delta: float) -> void:
	_spawn_grace = maxf(_spawn_grace - delta, 0.0)
	_floor_crash_cooldown = maxf(_floor_crash_cooldown - delta, 0.0)
	_toggle_lock_timer = maxf(_toggle_lock_timer - delta, 0.0)

	if is_being_dragged and drag_carrier != null and is_instance_valid(drag_carrier) and not is_secured:
		var target_pos: Vector3 = drag_carrier.get_drag_trail_target(drag_follow_distance)
		global_position.x = move_toward(global_position.x, target_pos.x, 12.0 * delta)
		global_position.z = move_toward(global_position.z, target_pos.z, 12.0 * delta)

		var ground_y := 0.0
		var has_ground := false
		if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
			var space := get_world_3d().direct_space_state
			var ray_from := Vector3(global_position.x, maxf(global_position.y + 0.18, target_pos.y + 0.25), global_position.z)
			var ray_to := Vector3(global_position.x, ray_from.y - 4.0, global_position.z)
			var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
			q.collide_with_areas = false
			q.exclude = [get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				ground_y = (hit["position"] as Vector3).y
				has_ground = true

		if has_ground and global_position.y - (ground_y + 0.11) <= 0.24:
			var was_falling := _fall_vel_y <= -2.0 and (_fall_start_y - global_position.y) >= 0.60
			global_position.y = move_toward(global_position.y, ground_y + 0.11, 6.0 * delta)
			_fall_vel_y = 0.0
			_fall_start_y = global_position.y
			if was_falling and _floor_crash_cooldown <= 0.0:
				_floor_crash_cooldown = 0.9
				var bus := get_node_or_null("/root/SoundEventBus")
				if bus and bus.has_method("emit_sound"):
					bus.emit_sound(global_position, floor_drop_noise_radius, floor_drop_loudness, "prop_crash")
				dropped_loudly.emit(global_position)
		else:
			_fall_vel_y -= 14.0 * delta
			global_position.y += _fall_vel_y * delta
			if has_ground and global_position.y <= ground_y + 0.09:
				global_position.y = ground_y + 0.09
				if _fall_start_y - global_position.y >= 0.60 and _floor_crash_cooldown <= 0.0:
					_floor_crash_cooldown = 0.9
					var bus2 := get_node_or_null("/root/SoundEventBus")
					if bus2 and bus2.has_method("emit_sound"):
						bus2.emit_sound(global_position, floor_drop_noise_radius, floor_drop_loudness, "prop_crash")
					dropped_loudly.emit(global_position)
				_fall_vel_y = 0.0
				_fall_start_y = global_position.y

		if is_inside_tree() and get_tree() != null:
			for sz_node in get_tree().get_nodes_in_group("stash_zones"):
				if sz_node is StashZone and is_instance_valid(sz_node):
					var sz := sz_node as StashZone
					if Vector2(global_position.x - sz.global_position.x, global_position.z - sz.global_position.z).length() <= 0.95 and absf(global_position.y - sz.global_position.y) <= 0.65:
						sz.secure_item(self)
						return

	_last_speed = linear_velocity.length()


func begin_drag(mouse: MouseController) -> bool:
	if is_secured or is_being_dragged or mouse == null or mouse.is_caught or mouse.is_struggling or mouse.is_climbing or CarryableItem.has_carried_item():
		return false
	is_being_dragged = true
	drag_carrier = mouse
	_mouse = mouse
	_toggle_lock_timer = 0.15
	_fall_vel_y = 0.0
	_fall_start_y = global_position.y
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	add_collision_exception_with(mouse)
	mouse.add_collision_exception_with(self)
	if mouse.has_method("start_dragging_heavy"):
		mouse.start_dragging_heavy(self)
	drag_state_changed.emit(true)
	return true


func end_drag() -> void:
	if not is_being_dragged:
		return
	var prev_carrier := drag_carrier
	is_being_dragged = false
	drag_carrier = null
	_toggle_lock_timer = 0.15
	if prev_carrier != null and is_instance_valid(prev_carrier):
		if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
			var space := get_world_3d().direct_space_state
			var ray_from := prev_carrier.global_position + Vector3(0.0, 0.12, 0.0)
			var ray_to := global_position + Vector3(0.0, 0.12, 0.0)
			var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
			q.collide_with_areas = false
			q.exclude = [get_rid(), prev_carrier.get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var back_dir := (ray_from - hp)
				back_dir.y = 0.0
				if back_dir.length_squared() > 0.0001:
					back_dir = back_dir.normalized()
					global_position.x = hp.x + back_dir.x * 0.16
					global_position.z = hp.z + back_dir.z * 0.16
		remove_collision_exception_with(prev_carrier)
		prev_carrier.remove_collision_exception_with(self)
		if prev_carrier.has_method("stop_dragging_heavy"):
			prev_carrier.stop_dragging_heavy(false)
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	drag_state_changed.emit(false)
	_clear_prompt()


func mark_secured(stash_pos: Vector3) -> void:
	if is_secured:
		return
	if is_being_dragged:
		end_drag()
	is_secured = true
	freeze = true
	global_position = stash_pos + Vector3(0.0, 0.12, 0.0)
	_clear_prompt()


func _clear_prompt() -> void:
	if _showing_prompt:
		_showing_prompt = false
		prompt_requested.emit("", 0.0)


func _on_body_entered(body: Node) -> void:
	if _spawn_grace > 0.0 or _floor_crash_cooldown > 0.0 or is_secured:
		return
	if body is MouseController:
		return
	var impact := maxf(_last_speed, linear_velocity.length())
	if impact >= 1.8 and global_position.y < 0.55:
		_floor_crash_cooldown = 0.9
		var bus := get_node_or_null("/root/SoundEventBus")
		if bus and bus.has_method("emit_sound"):
			bus.emit_sound(global_position, floor_drop_noise_radius, floor_drop_loudness, "prop_crash")
		dropped_loudly.emit(global_position)
