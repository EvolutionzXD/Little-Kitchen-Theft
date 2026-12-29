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
signal storage_door_busted()

const BACK_DOOR_POS := Vector3(15.72, 0.0, 4.75)
const STORAGE_DOOR_POS := Vector3(12.0, 0.0, -6.5)
const RESTOCK_DELAY_SEC: float = 30.0

var _origin_pos: Vector3 = Vector3(10.85, 0.0, -5.85)
var _exploded: bool = false
var _fuse_active: bool = false
var _fuse_timer: float = 0.0
var _fuse_target: String = "" # "storage_door" or "back_door"
var _restock_timer: float = 0.0
var _needs_chef_restock: bool = false
var _slide_vel: Vector3 = Vector3.ZERO
var _visual_root: Node3D = null
var _spark_light: OmniLight3D = null
var _scorch_marks: Array[Node3D] = []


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
		hud.call("show_notification", str(am.call("tr_pair", "🛢️ Đầu bếp vừa đem bình gas mới đặt lại cạnh bếp!", "🛢️ The Chef just restocked a fresh gas canister beside the stove!")) if (am and am.has_method("tr_pair")) else "🛢️ Đầu bếp vừa đem bình gas mới đặt lại cạnh bếp!", 3.5)


func _get_storage_door() -> Node:
	if not is_inside_tree() or get_tree() == null:
		return null
	for d in get_tree().get_nodes_in_group("room_doors"):
		if is_instance_valid(d) and d.name == "Door_Storage_Kitchen":
			return d
	return null


func _is_near_storage_door() -> bool:
	var dist := Vector2(global_position.x - STORAGE_DOOR_POS.x, global_position.z - STORAGE_DOOR_POS.z).length()
	if dist > 1.20:
		return false
	var door := _get_storage_door()
	if door != null and "is_smashed" in door and bool(door.is_smashed):
		return false
	return true


func _is_near_back_door() -> bool:
	return Vector2(global_position.x - BACK_DOOR_POS.x, global_position.z - BACK_DOOR_POS.z).length() <= 1.95


func _mouse_has_lighter() -> bool:
	var carried := CarryableItem.get_carried_item()
	return carried != null and carried.is_in_group("lighter_items")


func _get_detonate_target() -> String:
	if _is_near_back_door():
		return "back_door"
	if _is_near_storage_door():
		return "storage_door"
	return ""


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
			next_p.z = clampf(next_p.z, -6.15, 5.5)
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
	var am_k := get_node_or_null("/root/AudioManager")
	var target := _get_detonate_target()
	var has_lighter := _mouse_has_lighter()
	var prompt_str: String = str(am_k.call("tr_pair", "[E] Đẩy", "[E] Push")) if (am_k and am_k.has_method("tr_pair")) else "[E] Đẩy"
	if not target.is_empty():
		if has_lighter:
			prompt_str = str(am_k.call("tr_pair", "[E] Châm bật lửa!", "[E] Ignite gas!")) if (am_k and am_k.has_method("tr_pair")) else "[E] Châm bật lửa!"
		else:
			prompt_str = str(am_k.call("tr_pair", "[E] Đẩy (Cần bật lửa để châm)", "[E] Push (Need lighter to ignite)")) if (am_k and am_k.has_method("tr_pair")) else "[E] Đẩy (Cần bật lửa để châm)"
	set_tiny_prompt_visible(now_near, prompt_str)


func _unhandled_input(event: InputEvent) -> void:
	if _exploded or _fuse_active or not _is_mouse_near:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		var target := _get_detonate_target()
		if not target.is_empty() and _mouse_has_lighter():
			_start_fuse(target)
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


func _start_fuse(target: String = "back_door") -> void:
	_fuse_active = true
	_fuse_target = target
	_fuse_timer = 3.0
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_notification"):
		var am_f := get_node_or_null("/root/AudioManager")
		var tgt_vi := "Cửa Kho" if target == "storage_door" else "Cửa Hậu"
		var tgt_en := "Storage Door" if target == "storage_door" else "Back Door"
		var fmsg: String = str(am_f.call("tr_pair",
			"🔥 Bình gas đang xì tia lửa ngay %s... CHẠY LÙI NGAY (3s)!" % tgt_vi,
			"🔥 Gas canister hissing at the %s... RUN BACK NOW (3s)!" % tgt_en
		)) if (am_f and am_f.has_method("tr_pair")) else ("🔥 Bình gas đang xì tia lửa ngay %s... CHẠY LÙI NGAY (3s)!" % tgt_vi)
		hud.call("show_notification", fmsg, 3.0)


func _detonate() -> void:
	_fuse_active = false
	_exploded = true
	_restock_timer = RESTOCK_DELAY_SEC
	_needs_chef_restock = false
	var blast_pos := global_position
	var blast_target := _fuse_target if not _fuse_target.is_empty() else _get_detonate_target()
	if _visual_root:
		_visual_root.visible = false
	_spawn_explosion_vfx(blast_pos, blast_target == "storage_door")
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", blast_pos, 26.0, 5.5, 0.05, 0.62)
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(blast_pos, 28.0, 4.0, "gas_explosion")
	if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.90)

	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() and get_tree() != null else null
	if blast_target == "storage_door":
		var door := _get_storage_door()
		if door != null and door.has_method("smash_door_open"):
			door.call("smash_door_open")
		if hud and hud.has_method("show_notification"):
			var am_b1 := get_node_or_null("/root/AudioManager")
			hud.call("show_notification", str(am_b1.call("tr_pair", "💥 BÙM!! Nổ nhầm Cửa Kho Nguyên Liệu rồi...", "💥 BOOM!! Blew up the wrong door (Storage)...")) if (am_b1 and am_b1.has_method("tr_pair")) else "💥 BÙM!! Nổ nhầm Cửa Kho Nguyên Liệu rồi...", 3.5)
		storage_door_busted.emit()
		# Blew up the WRONG door (Storage instead of Back Door) -> Ending 8: Stuck!
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(1.55).timeout.connect(func():
				if not is_inside_tree() or get_tree() == null:
					return
				var gm_s := get_node_or_null("/root/GameManager")
				if gm_s and gm_s.has_method("trigger_player_death"):
					gm_s.trigger_player_death("ENDING_8_STUCK")
			)
		return
	else:
		if hud and hud.has_method("show_notification"):
			var am_b2 := get_node_or_null("/root/AudioManager")
			hud.call("show_notification", str(am_b2.call("tr_pair", "💥 BÙM!! Bình gas thổi bay Cửa Hậu Phía Đông!", "💥 BOOM!! The gas canister blasted open the East Back Door!")) if (am_b2 and am_b2.has_method("tr_pair")) else "💥 BÙM!! Bình gas thổi bay Cửa Hậu Phía Đông!", 4.5)
		back_door_busted.emit("gas_boom")

	# 4th-wall "God muted me!" blast resistance joke right after explosion settles!
	if is_inside_tree() and get_tree() != null:
		get_tree().create_timer(0.85).timeout.connect(func():
			if not is_inside_tree() or get_tree() == null:
				return
			var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
			if svs == null and get_tree().root != null:
				svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
			if svs and svs.has_method("play_cue"):
				svs.call("play_cue", "gas_blast_god_mute", false)
		)


func _spawn_explosion_vfx(world_pos: Vector3, is_wood_door: bool) -> void:
	var parent_node := get_parent()
	if parent_node == null or not is_inside_tree():
		return

	# 1. Persistent scorch mark on the floor (cleaned up on reset_canister)
	var scorch := MeshInstance3D.new()
	scorch.name = "GasExplosionScorch"
	var sc_mesh := CylinderMesh.new()
	sc_mesh.top_radius = 1.15
	sc_mesh.bottom_radius = 1.25
	sc_mesh.height = 0.014
	sc_mesh.radial_segments = 16
	scorch.mesh = sc_mesh
	var sc_mat := StandardMaterial3D.new()
	sc_mat.albedo_color = Color(0.05, 0.04, 0.04, 0.88)
	sc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sc_mat.roughness = 0.96
	scorch.material_override = sc_mat
	scorch.position = Vector3(world_pos.x, 0.01, world_pos.z)
	parent_node.add_child(scorch)
	_scorch_marks.append(scorch)

	# 2. Temporary VFX root (fireball + shockwave + flash + flying debris + smoke)
	var vfx := Node3D.new()
	vfx.name = "GasExplosionVFX"
	vfx.position = world_pos + Vector3(0.0, 0.45, 0.0)
	parent_node.add_child(vfx)

	# Expanding glowing fireball sphere
	var fireball := MeshInstance3D.new()
	var fb_mesh := SphereMesh.new()
	fb_mesh.radius = 0.35
	fb_mesh.height = 0.70
	fb_mesh.radial_segments = 14
	fb_mesh.rings = 8
	fireball.mesh = fb_mesh
	var fb_mat := StandardMaterial3D.new()
	fb_mat.albedo_color = Color(1.0, 0.55, 0.12, 0.92)
	fb_mat.emission_enabled = true
	fb_mat.emission = Color(1.0, 0.42, 0.05)
	fb_mat.emission_energy_multiplier = 4.2
	fb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fireball.material_override = fb_mat
	vfx.add_child(fireball)

	# Expanding shockwave ring
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.25
	rm.outer_radius = 0.42
	ring.mesh = rm
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(1.0, 0.78, 0.32, 0.85)
	r_mat.emission_enabled = true
	r_mat.emission = Color(1.0, 0.65, 0.18)
	r_mat.emission_energy_multiplier = 2.6
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = r_mat
	vfx.add_child(ring)

	# Blinding orange flash light
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.58, 0.18)
	flash.light_energy = 14.0
	flash.omni_range = 13.0
	vfx.add_child(flash)

	# 36 flying wood/metal door splinters & canister shrapnel!
	var debris := CPUParticles3D.new()
	debris.one_shot = true
	debris.explosiveness = 0.96
	debris.amount = 36
	debris.lifetime = 1.45
	debris.direction = Vector3(0.0, 0.65, -0.4 if is_wood_door else 0.0)
	debris.spread = 82.0
	debris.initial_velocity_min = 4.2
	debris.initial_velocity_max = 9.5
	debris.gravity = Vector3(0.0, -11.5, 0.0)
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(0.24, 0.08, 0.10) if is_wood_door else Vector3(0.18, 0.12, 0.06)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.45, 0.26, 0.12) if is_wood_door else Color(0.32, 0.34, 0.38)
	d_mat.metallic = 0.15 if is_wood_door else 0.75
	d_mat.roughness = 0.82 if is_wood_door else 0.38
	d_mesh.material = d_mat
	debris.mesh = d_mesh
	vfx.add_child(debris)
	debris.emitting = true

	# Dense rising black explosion smoke cloud
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.explosiveness = 0.78
	smoke.amount = 24
	smoke.lifetime = 2.2
	smoke.direction = Vector3(0.0, 1.0, 0.0)
	smoke.spread = 48.0
	smoke.initial_velocity_min = 1.2
	smoke.initial_velocity_max = 3.2
	smoke.gravity = Vector3(0.0, 0.45, 0.0)
	var sm_mesh := SphereMesh.new()
	sm_mesh.radius = 0.26
	sm_mesh.height = 0.52
	sm_mesh.radial_segments = 8
	sm_mesh.rings = 5
	var sm_mat := StandardMaterial3D.new()
	sm_mat.albedo_color = Color(0.14, 0.12, 0.11, 0.72)
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.roughness = 0.95
	sm_mesh.material = sm_mat
	smoke.mesh = sm_mesh
	vfx.add_child(smoke)
	smoke.emitting = true

	# Animate fireball expansion, shockwave burst & light fadeout, then auto-cleanup
	var tw := vfx.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fireball, "scale", Vector3.ONE * 4.8, 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(fb_mat, "albedo_color:a", 0.0, 0.48)
	tw.tween_property(ring, "scale", Vector3(6.2, 1.4, 6.2), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(r_mat, "albedo_color:a", 0.0, 0.45)
	tw.tween_property(flash, "light_energy", 0.0, 0.55)
	tw.set_parallel(false)
	tw.tween_interval(2.0)
	tw.tween_callback(vfx.queue_free)


func reset_canister() -> void:
	_exploded = false
	_fuse_active = false
	_fuse_target = ""
	_fuse_timer = 0.0
	_restock_timer = 0.0
	_needs_chef_restock = false
	_slide_vel = Vector3.ZERO
	position = _origin_pos
	if _visual_root:
		_visual_root.visible = true
	if _spark_light:
		_spark_light.light_energy = 0.0
	for sc in _scorch_marks:
		if is_instance_valid(sc):
			sc.queue_free()
	_scorch_marks.clear()
