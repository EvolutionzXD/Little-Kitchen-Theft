extends Node
class_name ChefSuspicion
## Enemy-side suspicion meter (0-100%) driven by detection %, SoundEventBus loudness, and Chef vision.

signal suspicion_changed(suspicion: float, state_text: String)
signal mouse_detected
signal sound_heard(origin: Vector3, loudness: float, source_tag: String)
signal suspicion_incident_changed(count: int)
signal hearing_zone_changed(zone_text: String)

@export_group("Suspicion Tuning")
@export var max_suspicion_gain_rate: float = 26.0
@export var suspicion_decay_rate: float = 10.0
@export var decay_delay: float = 0.8
@export var stealth_safe_threshold: float = 10.0
@export var sound_burst_suspicion: float = 3.5
@export var suspicious_threshold: float = 30.0
@export var alert_threshold: float = 75.0
@export var incident_cooldown: float = 4.0

@export_group("Vision Tuning")
@export var max_vision_gain_rate: float = 55.0
@export var instant_detect_distance: float = 1.6
@export var vision_max_distance: float = 10.5
@export var high_exposure_vision_bonus: float = 1.6

@export_group("Optional Spatial Reference")
@export var chef_node: Node3D = null
@export var max_hearing_distance: float = 12.0

@export_group("Sound Localization")
@export var passive_awareness_range: float = 6.5
@export var wall_occlusion_multiplier: float = 0.35
@export var wall_sound_range_multiplier: float = 0.55
@export var max_major_sound_distance: float = 26.0
@export var wall_sound_attenuation: float = 0.45
@export var distant_sound_suspicion_cap: float = 72.0
@export var close_sound_detect_distance: float = 2.6
@export var footstep_sound_update_cooldown: float = 0.85
@export var sound_position_jitter_per_meter: float = 0.28
@export var max_sound_position_jitter: float = 2.8
@export var enable_sound_position_jitter: bool = true

@export_group("Hearing Zone")
@export var hearing_near_radius: float = 6.5
@export var hearing_max_radius: float = 12.0
@export var near_suspicion_multiplier: float = 1.4
@export var far_suspicion_rate_multiplier: float = 0.0
@export var wall_occlusion_hearing_multiplier: float = 0.20
@export var debug_show_hearing_zone: bool = false:
	set(value):
		debug_show_hearing_zone = value
		_sync_debug_hearing_rings()

var suspicion: float = 0.0
var suspicion_state_text: String = "Bình tĩnh"
var current_hearing_zone_text: String = "Ngoài tầm nghe"
var suspicion_incident_count: int = 0
var is_player_in_sight: bool = false
var has_last_known_sound: bool = false
var last_known_sound_position: Vector3 = Vector3.ZERO
var has_last_known_player: bool = false
var last_known_player_position: Vector3 = Vector3.ZERO

var _mouse: MouseController = null
var _decay_delay_timer: float = 0.0
var _detected_emitted: bool = false
var _was_calm: bool = true
var _incident_cooldown_timer: float = 0.0
var _debug_rings_root: Node3D = null
var blackout_hearing_multiplier: float = 1.0
var _footstep_update_cooldown_timer: float = 0.0
var last_sound_jitter_radius: float = 0.0


func _ready() -> void:
	var sound_bus := get_node_or_null("/root/SoundEventBus")
	if sound_bus and not sound_bus.sound_emitted.is_connected(_on_sound_emitted):
		sound_bus.sound_emitted.connect(_on_sound_emitted)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_all):
		gm.run_reset.connect(reset_all)


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse
	_refresh_hearing_zone(true)
	_update_state_and_emit(true)


func bind_chef(chef: Node3D) -> void:
	chef_node = chef
	_sync_debug_hearing_rings()
	_refresh_hearing_zone(true)


func reset_all() -> void:
	suspicion = 0.0
	suspicion_incident_count = 0
	is_player_in_sight = false
	blackout_hearing_multiplier = 1.0
	_detected_emitted = false
	_was_calm = true
	_incident_cooldown_timer = 0.0
	_decay_delay_timer = 0.0
	_footstep_update_cooldown_timer = 0.0
	last_sound_jitter_radius = 0.0
	clear_investigation_targets()
	suspicion_incident_changed.emit(suspicion_incident_count)
	_update_state_and_emit(true)


func set_blackout_hearing_multiplier(mult: float) -> void:
	blackout_hearing_multiplier = maxf(mult, 0.5)
	_sync_debug_hearing_rings()


func reset_incidents() -> void:
	suspicion_incident_count = 0
	_was_calm = true
	_incident_cooldown_timer = 0.0
	suspicion_incident_changed.emit(suspicion_incident_count)


func set_incident_count(count: int) -> void:
	suspicion_incident_count = maxi(count, 0)
	_was_calm = suspicion < suspicious_threshold
	suspicion_incident_changed.emit(suspicion_incident_count)


func set_player_in_sight(in_sight: bool, player_pos: Vector3 = Vector3.ZERO) -> void:
	is_player_in_sight = in_sight
	if in_sight or player_pos != Vector3.ZERO:
		last_known_player_position = player_pos
		has_last_known_player = true


func notify_lost_sight(cooloff_suspicion: float = 85.0) -> void:
	is_player_in_sight = false
	_detected_emitted = false
	if suspicion > cooloff_suspicion:
		suspicion = cooloff_suspicion
		_decay_delay_timer = decay_delay
		_update_state_and_emit(false)


func cool_down_to_patrol() -> void:
	is_player_in_sight = false
	_detected_emitted = false
	_was_calm = true
	suspicion = minf(suspicion, maxf(suspicious_threshold - 10.0, 0.0))
	_update_state_and_emit(false)


func apply_vision_suspicion(delta: float, distance: float, exposure_multiplier: float = 1.0, player_pos: Vector3 = Vector3.ZERO) -> void:
	set_player_in_sight(true, player_pos)
	var prev := suspicion
	var prev_state := suspicion_state_text

	if distance <= instant_detect_distance:
		suspicion = 100.0
	else:
		var dist_factor := clampf(1.0 - (distance / maxf(vision_max_distance, 0.1)) * 0.82, 0.18, 1.0)
		var exp_factor := maxf(exposure_multiplier, 0.5)
		if exp_factor > 1.0:
			exp_factor *= high_exposure_vision_bonus
		suspicion = minf(suspicion + max_vision_gain_rate * dist_factor * exp_factor * delta, 100.0)

	_decay_delay_timer = decay_delay

	if suspicion >= 100.0 and not _detected_emitted:
		_detected_emitted = true
		mouse_detected.emit()

	_check_incident_increment()

	var new_state := _compute_state_text(suspicion)
	if not is_equal_approx(prev, suspicion) or new_state != prev_state:
		suspicion_state_text = new_state
		suspicion_changed.emit(suspicion, suspicion_state_text)


func has_investigation_target() -> bool:
	return has_last_known_player or has_last_known_sound


func get_investigation_target() -> Vector3:
	if has_last_known_player:
		return last_known_player_position
	return last_known_sound_position


func clear_investigation_targets() -> void:
	has_last_known_sound = false
	has_last_known_player = false


func get_distance_to_chef(pos: Vector3) -> float:
	if chef_node == null:
		return INF
	return chef_node.global_position.distance_to(pos)


func compute_hearing_zone_text(dist: float) -> String:
	var eff_near := passive_awareness_range * blackout_hearing_multiplier
	var eff_max := max_hearing_distance * blackout_hearing_multiplier
	if dist <= eff_near:
		return "Trong vùng nghe (Gần)"
	if dist <= eff_max:
		return "Vùng nghe (Xa)"
	return "Ngoài tầm nghe"


func is_sound_occluded_by_wall(source_pos: Vector3) -> bool:
	if chef_node == null or not chef_node.is_inside_tree():
		return false
	var world := chef_node.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var from_pos := chef_node.global_position + Vector3(0.0, 1.5, 0.0)
	var to_pos := source_pos + Vector3(0.0, 0.25, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	query.collide_with_areas = false
	var exclude: Array[RID] = []
	if chef_node is CollisionObject3D:
		exclude.append((chef_node as CollisionObject3D).get_rid())
	if _mouse != null:
		exclude.append(_mouse.get_rid())
	query.exclude = exclude
	var hit := world.direct_space_state.intersect_ray(query)
	return not hit.is_empty()


func get_hearing_multiplier(source_pos: Vector3, apply_wall_occlusion: bool = true) -> float:
	if chef_node == null:
		return blackout_hearing_multiplier
	var dist := get_distance_to_chef(source_pos)
	var eff_near := hearing_near_radius * blackout_hearing_multiplier
	var eff_max := hearing_max_radius * blackout_hearing_multiplier
	var mult := 1.0
	if dist <= eff_near:
		mult = near_suspicion_multiplier
	elif dist <= eff_max:
		var t := clampf((dist - eff_near) / maxf(eff_max - eff_near, 0.01), 0.0, 1.0)
		mult = lerpf(1.0, 0.15, t)
	else:
		mult = far_suspicion_rate_multiplier
	if mult > 0.0 and apply_wall_occlusion and is_sound_occluded_by_wall(source_pos):
		mult *= wall_occlusion_hearing_multiplier
	return mult * blackout_hearing_multiplier


func _refresh_hearing_zone(force_emit: bool = false) -> void:
	if _mouse == null or chef_node == null:
		return
	var next_text := compute_hearing_zone_text(get_distance_to_chef(_mouse.global_position))
	if force_emit or next_text != current_hearing_zone_text:
		current_hearing_zone_text = next_text
		hearing_zone_changed.emit(current_hearing_zone_text)


func _sync_debug_hearing_rings() -> void:
	if chef_node == null or not chef_node.is_inside_tree():
		return
	if not debug_show_hearing_zone:
		if _debug_rings_root != null and is_instance_valid(_debug_rings_root):
			_debug_rings_root.visible = false
		return
	if _debug_rings_root == null or not is_instance_valid(_debug_rings_root):
		_debug_rings_root = chef_node.get_node_or_null("HearingZoneDebugRings") as Node3D
		if _debug_rings_root == null:
			_debug_rings_root = Node3D.new()
			_debug_rings_root.name = "HearingZoneDebugRings"
			chef_node.add_child(_debug_rings_root)
	_debug_rings_root.visible = true
	_rebuild_ring_node("NearRing", passive_awareness_range * blackout_hearing_multiplier, Color(1.0, 0.28, 0.18, 0.55))
	_rebuild_ring_node("MaxRing", max_hearing_distance * blackout_hearing_multiplier, Color(1.0, 0.82, 0.22, 0.40))


func _rebuild_ring_node(node_name: String, radius: float, ring_color: Color) -> void:
	if _debug_rings_root == null:
		return
	var mesh_inst := _debug_rings_root.get_node_or_null(node_name) as MeshInstance3D
	if mesh_inst == null:
		mesh_inst = MeshInstance3D.new()
		mesh_inst.name = node_name
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_debug_rings_root.add_child(mesh_inst)
	var imm := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = ring_color
	var inner_r := maxf(radius - 0.08, 0.05)
	var outer_r := radius + 0.08
	var segs := 64
	imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	for i in range(segs + 1):
		var a := float(i) / float(segs) * TAU
		var ca := cos(a)
		var sa := sin(a)
		imm.surface_add_vertex(Vector3(ca * inner_r, 0.04, sa * inner_r))
		imm.surface_add_vertex(Vector3(ca * outer_r, 0.04, sa * outer_r))
	imm.surface_end()
	mesh_inst.mesh = imm


func _physics_process(delta: float) -> void:
	if _mouse == null:
		return
	step_suspicion(delta, _mouse.detection_percent)


func step_suspicion(delta: float, detection_percent: float) -> void:
	if _incident_cooldown_timer > 0.0:
		_incident_cooldown_timer = maxf(_incident_cooldown_timer - delta, 0.0)
	_footstep_update_cooldown_timer = maxf(_footstep_update_cooldown_timer - delta, 0.0)

	_refresh_hearing_zone(false)

	var prev := suspicion
	var prev_state := suspicion_state_text

	var mouse_quiet := _mouse != null and (_mouse.current_loudness < 1.2 or _mouse.is_crouching)
	var spatial_factor := 1.0
	var dist_to_mouse := 0.0
	var has_spatial_pair := _mouse != null and chef_node != null
	if has_spatial_pair:
		dist_to_mouse = get_distance_to_chef(_mouse.global_position)
		if is_player_in_sight:
			spatial_factor = 1.0
		else:
			var eff_passive := passive_awareness_range * blackout_hearing_multiplier
			if dist_to_mouse > eff_passive:
				spatial_factor = 0.0
			else:
				spatial_factor = pow(clampf(1.0 - (dist_to_mouse / maxf(eff_passive, 0.01)), 0.0, 1.0), 1.6)
				if spatial_factor > 0.0 and is_sound_occluded_by_wall(_mouse.global_position):
					spatial_factor *= wall_occlusion_multiplier

	if is_player_in_sight and detection_percent > stealth_safe_threshold:
		var denom := maxf(100.0 - stealth_safe_threshold, 1.0)
		var effective_ratio := clampf((detection_percent - stealth_safe_threshold) / denom, 0.0, 1.0)
		suspicion = minf(suspicion + effective_ratio * max_suspicion_gain_rate * delta, 100.0)
		_decay_delay_timer = decay_delay
	elif not is_player_in_sight and not mouse_quiet and detection_percent > stealth_safe_threshold and spatial_factor > 0.0:
		var denom := maxf(100.0 - stealth_safe_threshold, 1.0)
		var effective_ratio := clampf((detection_percent - stealth_safe_threshold) / denom, 0.0, 1.0)
		var cap := distant_sound_suspicion_cap if (has_spatial_pair and dist_to_mouse > close_sound_detect_distance) else 80.0
		if suspicion < cap:
			suspicion = minf(suspicion + effective_ratio * max_suspicion_gain_rate * 0.55 * spatial_factor * blackout_hearing_multiplier * delta, cap)
		_decay_delay_timer = decay_delay
	elif not is_player_in_sight:
		if _decay_delay_timer > 0.0:
			_decay_delay_timer = maxf(_decay_delay_timer - delta, 0.0)
		elif suspicion > 0.0:
			suspicion = maxf(suspicion - suspicion_decay_rate * delta, 0.0)

	if is_player_in_sight and suspicion >= 100.0 and not _detected_emitted:
		_detected_emitted = true
		mouse_detected.emit()
	elif suspicion < alert_threshold:
		_detected_emitted = false

	_check_incident_increment()

	var new_state := _compute_state_text(suspicion)
	if not is_equal_approx(prev, suspicion) or new_state != prev_state:
		suspicion_state_text = new_state
		suspicion_changed.emit(suspicion, suspicion_state_text)


func _is_in_same_room(pos: Vector3) -> bool:
	if chef_node == null or not chef_node.has_method("get_room_at_position"):
		return true
	var chef_room: Variant = chef_node.get_room_at_position(chef_node.global_position)
	var target_room: Variant = chef_node.get_room_at_position(pos)
	if chef_room == null or target_room == null:
		return true
	return chef_room == target_room


func _on_sound_emitted(origin: Vector3, radius: float, loudness: float, source_tag: String) -> void:
	if source_tag == "chef_door" or source_tag == "room_door":
		return
	if loudness <= 0.05:
		return

	var eff_radius := radius
	var eff_loudness := loudness
	if is_inside_tree() and get_tree() != null:
		for az in get_tree().get_nodes_in_group("ambient_noise_zones"):
			if is_instance_valid(az) and az.has_method("contains_world_point") and az.contains_world_point(origin):
				var mask := float(az.get("noise_mask_multiplier"))
				eff_radius *= mask
				eff_loudness *= mask

	var is_major_event := (
		source_tag in ["prop_crash", "breaker_clack", "kitchen_timer", "mouse_trap_snap", "mouse_trap_disarm", "mouse_high_fall"]
		or source_tag.begins_with("wire")
	)
	var is_footstep_sound := not is_major_event and (
		source_tag.contains("walk")
		or source_tag.contains("sprint")
		or source_tag.contains("crouch")
		or source_tag.contains("climb")
		or source_tag.contains("footstep")
		or source_tag.contains("drag")
		or source_tag == "creaky_wood"
		or source_tag == "puddle_splash"
		or source_tag == "chew_vent"
	)
	var is_regular_footstep := is_footstep_sound and not (source_tag in ["creaky_wood", "puddle_splash", "chew_vent", "heavy_drag"])
	if is_regular_footstep and eff_loudness <= 1.05:
		return

	var range_cap := max_major_sound_distance if is_major_event else max_hearing_distance
	var effective_range := minf(maxf(eff_radius, 0.5), range_cap) * blackout_hearing_multiplier
	var dist := 0.0
	var distance_factor := 1.0
	var occluded := false

	if chef_node != null:
		dist = chef_node.global_position.distance_to(origin)
		occluded = is_sound_occluded_by_wall(origin)
		if occluded:
			effective_range *= (0.90 if is_major_event else wall_sound_range_multiplier)
		if dist > effective_range:
			return
		distance_factor = pow(clampf(1.0 - (dist / maxf(effective_range, 0.01)), 0.0, 1.0), 1.6)
		if distance_factor <= 0.02:
			return

	var base_burst := 38.0 if is_major_event else sound_burst_suspicion * clampf(eff_loudness / 3.0, 0.25, 1.5) * 1.5
	var burst := base_burst * distance_factor * blackout_hearing_multiplier
	if occluded:
		burst *= wall_sound_attenuation

	var prev := suspicion
	var cap := distant_sound_suspicion_cap if (not is_player_in_sight and dist > close_sound_detect_distance) else 85.0
	if suspicion < cap:
		suspicion = minf(suspicion + burst, cap)
	_decay_delay_timer = decay_delay
	var skip_position_update := is_footstep_sound and _footstep_update_cooldown_timer > 0.0
	if not skip_position_update:
		if is_footstep_sound:
			_footstep_update_cooldown_timer = footstep_sound_update_cooldown
		var jitter_r := clampf((dist - 2.5) * sound_position_jitter_per_meter, 0.0, max_sound_position_jitter)
		if is_major_event:
			jitter_r *= 0.35
		last_sound_jitter_radius = jitter_r
		var estimated_pos := origin
		if enable_sound_position_jitter and jitter_r > 0.01:
			var ang := randf() * TAU
			var mag := sqrt(randf()) * jitter_r
			estimated_pos = Vector3(origin.x + cos(ang) * mag, origin.y, origin.z + sin(ang) * mag)
			estimated_pos = _clamp_sound_estimate_inside_room(origin, estimated_pos)
		last_known_sound_position = estimated_pos
		has_last_known_sound = true
		if is_major_event:
			has_last_known_player = false
		sound_heard.emit(estimated_pos, eff_loudness, source_tag)

	_check_incident_increment()

	if not is_equal_approx(prev, suspicion):
		_update_state_and_emit(false)


func _clamp_sound_estimate_inside_room(origin: Vector3, candidate: Vector3) -> Vector3:
	if chef_node == null or not chef_node.is_inside_tree():
		return candidate
	if candidate.distance_squared_to(origin) <= 0.0001:
		return candidate
	var world := chef_node.get_world_3d()
	if world == null or world.direct_space_state == null:
		return candidate
	var from_pt := origin + Vector3(0.0, 0.25, 0.0)
	var to_pt := candidate + Vector3(0.0, 0.25, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1)
	query.collide_with_areas = false
	var exclude: Array[RID] = []
	if chef_node is CollisionObject3D:
		exclude.append((chef_node as CollisionObject3D).get_rid())
	if _mouse != null:
		exclude.append(_mouse.get_rid())
	query.exclude = exclude
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return candidate
	var hit_pos: Vector3 = hit["position"]
	var dir_xz := Vector2(candidate.x - origin.x, candidate.z - origin.z)
	var full_len := dir_xz.length()
	if full_len <= 0.001:
		return origin
	var unit_xz := dir_xz / full_len
	var hit_dist := Vector2(hit_pos.x - origin.x, hit_pos.z - origin.z).length()
	var clamped_dist := maxf(hit_dist - 0.35, 0.0)
	return Vector3(origin.x + unit_xz.x * clamped_dist, origin.y, origin.z + unit_xz.y * clamped_dist)


func _check_incident_increment() -> void:
	if suspicion < suspicious_threshold:
		_was_calm = true
	elif _was_calm and suspicion >= suspicious_threshold:
		_was_calm = false
		if _incident_cooldown_timer <= 0.0:
			suspicion_incident_count += 1
			_incident_cooldown_timer = incident_cooldown
			suspicion_incident_changed.emit(suspicion_incident_count)


func _compute_state_text(value: float) -> String:
	if value >= 100.0:
		return "Phát hiện chuột (!)"
	if value >= alert_threshold:
		return "Cảnh giác cao (?!)"
	if value >= suspicious_threshold:
		return "Nghi ngờ (?)"
	return "Bình tĩnh"


func _update_state_and_emit(force: bool) -> void:
	var new_state := _compute_state_text(suspicion)
	if force or new_state != suspicion_state_text:
		suspicion_state_text = new_state
	suspicion_changed.emit(suspicion, suspicion_state_text)
