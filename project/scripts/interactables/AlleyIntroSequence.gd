extends Node3D
class_name AlleyIntroSequence
## North Alley Intro + Cinematic Vent-Repair Cutscene + Dynamic Dining Hall Lights:
## 1) Dining Hall lights are OFF by default (Chef only flips them ON when he enters the Dining Hall!).
## 2) Chef AI is INACTIVE while the mouse parkours in the North Alley and pushes the upright Paint Can down the 65° ramp.
## 3) Paint Can smashes the Loose Vent (paint-splash + dust particles, flying vent slats + bouncing paint can).
## 4) Mouse crawls into the darkened Dining Hall -> glowing hide cue points straight to the nearest dining table!
## 5) Cutscene triggers: Chef enters, flips Dining Hall lights ON, inspects & fixes the broken vent with subtitle dialogue:
##    "Xem ra có kẻ nào đột nhập vào đây... Không thể để Sếp biết được!", walks back to Kitchen, flips lights OFF -> GAMEPLAY BEGINS!

signal prompt_requested(text: String, duration: float)

const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

enum IntroPhase {
	OUTSIDE_LOCKED,     # Chef inactive; mouse parkours up & presses E to push the Paint Can
	PAINT_CAN_FALLING,  # Paint Can nudges, drops down 65° steep ramp, smashes into Vent!
	VENT_BROKEN_RUSH,   # Vent shattered! Crawl into Dining Hall & hide at the glowing marker!
	HIDE_NOW_COUNTDOWN, # Mouse entered Dining Hall; urgent pointer to hide under nearest table!
	CHEF_CUTSCENE,      # Chef enters, turns Dining lights ON, inspects & repairs vent, speaks, leaves & turns lights OFF!
	SEALED_DONE,        # Vent permanently sealed; street cars off; Chef AI ACTIVE; Dining lights react to Chef!
}

var phase: IntroPhase = IntroPhase.OUTSIDE_LOCKED
var _mouse: MouseController = null
var _chef: ChefController = null

var _vent_pos: Vector3 = Vector3(-2.0, 0.25, -12.65)
var _paint_can_start_pos: Vector3 = Vector3(-2.0, 1.18, -15.92)
var _hide_cue_pos: Vector3 = Vector3(-7.0, 0.85, -9.6)

var _loose_vent_root: Node3D = null
var _loose_vent_blocker: StaticBody3D = null
var _sealed_plate_root: Node3D = null
var _paint_can_root: Node3D = null
var _paint_can_prompt_lbl: Label3D = null
var _hide_beacon_root: Node3D = null
var _cutscene_ui: CanvasLayer = null
var _cutscene_speaker_lbl: Label = null
var _cutscene_sub_lbl: Label = null

# Paint can trajectory & flying debris physics
var _can_anim_t: float = 0.0
var _can_in_range: bool = false
var _e_key_was_down: bool = false
var _debris_items: Array[Dictionary] = []

# Cutscene state
var _hide_countdown: float = 0.0
var _cutscene_t: float = 0.0
var _cutscene_step: int = 0
var _dining_lights_on: bool = false

# Passing cars along East Night Street (X = +21.4 / +24.2, driving along Z)
var _street_cars_root: Node3D = null
var _active_car: Node3D = null
var _car_spawn_timer: float = 1.4
var _car_dir: float = 1.0
var _car_speed: float = 12.5

var _rumble_timer: float = 0.0
var _outline_mat: ShaderMaterial = null


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func bind_chef(chef: ChefController) -> void:
	_chef = chef
	if _chef and phase != IntroPhase.SEALED_DONE:
		_chef.set_ai_active(false)


func reset_intro() -> void:
	phase = IntroPhase.OUTSIDE_LOCKED
	_can_anim_t = 0.0
	_can_in_range = false
	_rumble_timer = 0.0
	_hide_countdown = 0.0
	_cutscene_t = 0.0
	_cutscene_step = 0
	for item in _debris_items:
		var node: Node3D = item.get("node") as Node3D
		if node != null and is_instance_valid(node) and node != _paint_can_root:
			node.queue_free()
	_debris_items.clear()
	if _paint_can_root:
		_paint_can_root.position = _paint_can_start_pos
		_paint_can_root.rotation = Vector3.ZERO
	if _paint_can_prompt_lbl:
		_paint_can_prompt_lbl.visible = false
	if _loose_vent_root:
		_loose_vent_root.visible = true
	if _loose_vent_blocker:
		_loose_vent_blocker.collision_layer = 1
		_loose_vent_blocker.collision_mask = 1
	if _sealed_plate_root:
		_sealed_plate_root.visible = false
		var body := _sealed_plate_root.get_node_or_null("SealBody") as StaticBody3D
		if body:
			body.collision_layer = 0
	if _hide_beacon_root:
		_hide_beacon_root.visible = false
	if _cutscene_ui:
		_cutscene_ui.visible = false
	if _street_cars_root:
		_street_cars_root.visible = true
	_set_dining_hall_lights(false)
	if _chef and is_instance_valid(_chef):
		_chef.set_ai_active(false)
		_chef.global_position = Vector3(5.5, 0.05, -4.2)


func _ready() -> void:
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = INK_OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", Color(0.05, 0.03, 0.015, 1.0))
	_outline_mat.set_shader_parameter("outline_width", 0.016)

	_build_loose_vent()
	_build_compact_steep_ramp_and_paint_can()
	_build_sealed_plate()
	_build_hide_beacon()
	_build_cutscene_subtitle_ui()
	_build_street_car()

	if _chef:
		_chef.set_ai_active(false)
	call_deferred("_set_dining_hall_lights", false)
	call_deferred("_emit_opening_hint")


func _emit_opening_hint() -> void:
	prompt_requested.emit("Leo parkour theo dãy Thùng Rác bên hẻm để tìm cách phá Cửa Thông Gió vào nhà hàng!", 6.0)


func _process(delta: float) -> void:
	_update_passing_cars(delta)
	_update_flying_debris(delta)
	if _hide_beacon_root and _hide_beacon_root.visible:
		_hide_beacon_root.position.y = _hide_cue_pos.y + sin(Time.get_ticks_msec() * 0.008) * 0.14

	if _mouse == null or not is_instance_valid(_mouse):
		return

	# Fail-safe: ONLY if mouse is actually INSIDE the restaurant (z > -11.5) and deep inside!
	if phase != IntroPhase.SEALED_DONE and phase != IntroPhase.CHEF_CUTSCENE:
		if _mouse.global_position.z > -11.5 and (_mouse.global_position.z > -6.0 or _mouse.global_position.x > 2.2):
			_seal_vent_physically()
			_finish_cutscene_and_start_game()
			return

	match phase:
		IntroPhase.OUTSIDE_LOCKED:
			_update_paint_can_prompt()
		IntroPhase.PAINT_CAN_FALLING:
			_step_paint_can_fall(delta)
		IntroPhase.VENT_BROKEN_RUSH:
			_step_footstep_rumble(delta, 0.22)
			# Mouse crawls through North Vent into the darkened Dining Hall
			if _mouse.global_position.z > -11.9 and absf(_mouse.global_position.x) < 15.6:
				_enter_hide_now_phase()
		IntroPhase.HIDE_NOW_COUNTDOWN:
			_step_footstep_rumble(delta, 0.30)
			_hide_countdown += delta
			if _mouse.is_hidden_in_hide_zone() or _hide_countdown >= 5.5:
				_start_chef_vent_cutscene()
		IntroPhase.CHEF_CUTSCENE:
			_step_chef_vent_cutscene(delta)
		IntroPhase.SEALED_DONE:
			_update_dynamic_dining_lights()


func _step_footstep_rumble(delta: float, trauma: float) -> void:
	_rumble_timer += delta
	if _rumble_timer >= 0.45:
		_rumble_timer = 0.0
		if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
			_mouse.camera_rig.add_trauma(trauma)
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_3d"):
			am.play_sfx_3d("chef_footstep", Vector3(2.0, 0.0, -4.2), -3.0, randf_range(0.78, 0.92))


func _unhandled_input(event: InputEvent) -> void:
	if phase != IntroPhase.OUTSIDE_LOCKED or not _can_in_range:
		return
	if event.is_action_pressed("interact"):
		_trigger_paint_can_push()
		get_viewport().set_input_as_handled()


func _update_paint_can_prompt() -> void:
	if _paint_can_root == null or _mouse == null:
		return
	var dist_xz := Vector2(_mouse.global_position.x - _paint_can_root.global_position.x, _mouse.global_position.z - _paint_can_root.global_position.z).length()
	var height_ok := _mouse.global_position.y >= 0.55
	var now_in_range := dist_xz <= 1.75 and height_ok
	if _paint_can_prompt_lbl:
		_paint_can_prompt_lbl.visible = now_in_range
	if now_in_range and not _can_in_range:
		prompt_requested.emit("[E] Đẩy hộp sơn", 3.0)
	_can_in_range = now_in_range

	# Direct reliable trigger: press E while in range OR physically bump right into the paint can!
	var e_down := Input.is_action_pressed("interact") or Input.is_physical_key_pressed(KEY_E)
	var e_just_pressed := e_down and not _e_key_was_down
	_e_key_was_down = e_down
	if now_in_range and (e_just_pressed or dist_xz <= 0.36):
		_trigger_paint_can_push()


func _trigger_paint_can_push() -> void:
	phase = IntroPhase.PAINT_CAN_FALLING
	_can_anim_t = 0.0
	_can_in_range = false
	if _paint_can_prompt_lbl:
		_paint_can_prompt_lbl.visible = false
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_push", _paint_can_start_pos, -1.0, 1.05)


func _step_paint_can_fall(delta: float) -> void:
	if _paint_can_root == null:
		return
	_can_anim_t += delta
	# Phase A (0.00 -> 0.28s): Hộp sơn dịch nhẹ & nghiêng đổ qua mép kệ
	if _can_anim_t < 0.28:
		var u := _can_anim_t / 0.28
		var ease_u := u * u
		_paint_can_root.position = _paint_can_start_pos.lerp(Vector3(-2.0, 1.14, -15.72), ease_u)
		_paint_can_root.rotation_degrees = Vector3(ease_u * 65.0, 0.0, 0.0)
	# Phase B (0.28 -> 0.58s): Rớt dọc dốc đứng 65° (Z: -15.72 -> -15.22, Y: 1.14 -> 0.18) & tăng tốc mạnh!
	elif _can_anim_t < 0.58:
		var u := (_can_anim_t - 0.28) / 0.30
		var accel := u * u
		_paint_can_root.position = Vector3(-2.0, lerpf(1.14, 0.18, accel), lerpf(-15.72, -15.22, accel))
		_paint_can_root.rotation_degrees = Vector3(65.0 + u * 210.0, 0.0, 0.0)
	# Phase C (0.58 -> 0.90s): Lao thẳng qua hẻm (Z: -15.22 -> -12.78) đập thẳng vào cửa thông gió!
	elif _can_anim_t < 0.90:
		var u := (_can_anim_t - 0.58) / 0.32
		_paint_can_root.position = Vector3(-2.0, 0.18 + sin(u * PI) * 0.09, lerpf(-15.22, -12.78, u))
		_paint_can_root.rotation_degrees = Vector3(275.0 + u * 340.0, 0.0, 0.0)
	else:
		_shatter_loose_vent()


func _shatter_loose_vent() -> void:
	phase = IntroPhase.VENT_BROKEN_RUSH
	_rumble_timer = 0.0
	if _loose_vent_root:
		_loose_vent_root.visible = false
	if _loose_vent_blocker:
		_loose_vent_blocker.collision_layer = 0
		_loose_vent_blocker.collision_mask = 0

	_spawn_impact_particles(_vent_pos + Vector3(0.0, 0.05, -0.15))
	_launch_vent_and_can_debris()

	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.58)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", _vent_pos, 2.5, 0.92)
	prompt_requested.emit("💥 CỬA THÔNG GIÓ ĐÃ BỊ ĐẬP VĂNG! Chui vào bên trong ngay!", 5.0)


func _enter_hide_now_phase() -> void:
	phase = IntroPhase.HIDE_NOW_COUNTDOWN
	_hide_countdown = 0.0
	if _hide_beacon_root:
		_hide_beacon_root.visible = true
	prompt_requested.emit("⚠️ ĐẦU BẾP ĐANG ĐI RA! Chạy TRỐN NGAY vào gầm bàn có mũi tên chỉ!", 5.5)


func _start_chef_vent_cutscene() -> void:
	phase = IntroPhase.CHEF_CUTSCENE
	_cutscene_t = 0.0
	_cutscene_step = 0
	if _hide_beacon_root:
		_hide_beacon_root.visible = false
	if _cutscene_ui:
		_cutscene_ui.visible = true
	# Chef enters Dining Hall & flips the Dining Hall lights ON!
	_set_dining_hall_lights(true)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("breaker_clack", -2.0, 1.1)
	if _chef and is_instance_valid(_chef):
		_chef.global_position = Vector3(1.2, 0.05, -4.5)
		if _chef.billboard:
			_chef.billboard.set_anim_state(ChefBillboard.AnimState.WALK)
			_chef.billboard.set_posture_pose("NORMAL")
	_set_cutscene_subtitle("ĐẦU BẾP", "Hả?! Ai vừa gây ra tiếng động ngoài sảnh khách vậy?!")


func _step_chef_vent_cutscene(delta: float) -> void:
	_cutscene_t += delta
	var inspect_pos := Vector3(-2.0, 0.05, -11.35)
	var exit_pos := Vector3(5.5, 0.05, -4.2)

	# Step 0 (0.0s -> 1.6s): Chef walks from Dining door across to the broken vent
	if _cutscene_t < 1.6:
		var u := _cutscene_t / 1.6
		if _chef and is_instance_valid(_chef):
			_chef.global_position = Vector3(1.2, 0.05, -4.5).lerp(inspect_pos, u)
			if _chef.billboard:
				_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(_vent_pos)
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.WALK)
		_step_footstep_rumble(delta, 0.14)
	# Step 1 (1.6s -> 4.0s): Chef bends down to inspect & hammer/seal the broken vent + dramatic line!
	elif _cutscene_t < 4.0:
		if _cutscene_step < 1:
			_cutscene_step = 1
			_seal_vent_physically()
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_3d"):
				am.play_sfx_3d("breaker_clack", _vent_pos, 12.0, 1.5, 0.05, 0.82)
			if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.32)
			_set_cutscene_subtitle("ĐẦU BẾP", "Xem ra có kẻ nào đột nhập vào đây... Không thể để Sếp biết chuyện này được!")
		if _chef and is_instance_valid(_chef):
			_chef.global_position = inspect_pos
			if _chef.billboard:
				_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(_vent_pos)
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
				_chef.billboard.set_posture_pose("HIDE_TELEGRAPH")
	# Step 2 (4.0s -> 5.8s): Chef stands up & walks back into the Kitchen!
	elif _cutscene_t < 5.8:
		if _cutscene_step < 2:
			_cutscene_step = 2
			_set_cutscene_subtitle("ĐẦU BẾP", "Hừ... đóng kín lại rồi. Tắt đèn sảnh cho đỡ tốn điện, quay lại bếp làm việc thôi.")
		var u := (_cutscene_t - 4.0) / 1.8
		if _chef and is_instance_valid(_chef):
			_chef.global_position = inspect_pos.lerp(exit_pos, u)
			if _chef.billboard:
				_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(exit_pos)
				_chef.billboard.set_posture_pose("NORMAL")
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.WALK)
		# Once Chef steps back through the Kitchen door (X >= 2.0), flip Dining Hall lights OFF!
		if _chef and _chef.global_position.x >= 2.0 and _dining_lights_on:
			_set_dining_hall_lights(false)
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("breaker_clack", -4.0, 0.92)
		_step_footstep_rumble(delta, 0.12)
	else:
		_finish_cutscene_and_start_game()


func _seal_vent_physically() -> void:
	if _sealed_plate_root:
		_sealed_plate_root.visible = true
		var body := _sealed_plate_root.get_node_or_null("SealBody") as StaticBody3D
		if body:
			body.collision_layer = 1


func _finish_cutscene_and_start_game() -> void:
	phase = IntroPhase.SEALED_DONE
	if _cutscene_ui:
		_cutscene_ui.visible = false
	if _street_cars_root:
		_street_cars_root.visible = false
	_set_dining_hall_lights(false)
	if _chef and is_instance_valid(_chef):
		if _chef.billboard:
			_chef.billboard.set_posture_pose("NORMAL")
		_chef.set_ai_active(true)
	prompt_requested.emit("🔒 Ống thông gió đã bị bịt kín! Cuộc đột nhập trộm Phô Mai Hoàng Gia chính thức bắt đầu!", 5.0)


func _update_dynamic_dining_lights() -> void:
	if _chef == null or not is_instance_valid(_chef):
		return
	# Dining Hall lights stay OFF when empty; Chef flips them ON when he walks into Dining Hall (unless blackout!)
	var blackout := _chef.is_blackout_active
	var chef_in_dining := _chef.global_position.x < 1.85
	var want_on := chef_in_dining and not blackout
	if want_on != _dining_lights_on:
		_set_dining_hall_lights(want_on)


func _set_dining_hall_lights(enabled: bool) -> void:
	_dining_lights_on = enabled
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("dining_hall_lights"):
		if is_instance_valid(node) and node is Node3D:
			(node as Node3D).visible = enabled


func _set_cutscene_subtitle(speaker: String, line: String) -> void:
	if _cutscene_speaker_lbl:
		_cutscene_speaker_lbl.text = speaker
	if _cutscene_sub_lbl:
		_cutscene_sub_lbl.text = "“%s”" % line


func _spawn_impact_particles(origin: Vector3) -> void:
	var paint_p := CPUParticles3D.new()
	paint_p.position = origin
	paint_p.one_shot = true
	paint_p.explosiveness = 0.95
	paint_p.amount = 28
	paint_p.lifetime = 0.95
	paint_p.direction = Vector3(0.0, 0.7, -0.6)
	paint_p.spread = 65.0
	paint_p.initial_velocity_min = 2.4
	paint_p.initial_velocity_max = 5.4
	paint_p.gravity = Vector3(0.0, -9.8, 0.0)
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.045
	pmesh.height = 0.09
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.95, 0.68, 0.14)
	pmat.emission_enabled = true
	pmat.emission = Color(0.95, 0.62, 0.10)
	pmat.emission_energy_multiplier = 0.65
	pmesh.material = pmat
	paint_p.mesh = pmesh
	add_child(paint_p)
	paint_p.emitting = true

	var dust_p := CPUParticles3D.new()
	dust_p.position = origin
	dust_p.one_shot = true
	dust_p.explosiveness = 0.92
	dust_p.amount = 18
	dust_p.lifetime = 0.85
	dust_p.direction = Vector3(0.0, 0.5, -0.8)
	dust_p.spread = 80.0
	dust_p.initial_velocity_min = 1.4
	dust_p.initial_velocity_max = 3.6
	dust_p.gravity = Vector3(0.0, -3.5, 0.0)
	var dmesh := BoxMesh.new()
	dmesh.size = Vector3(0.07, 0.07, 0.07)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.55, 0.44, 0.28)
	dmesh.material = dmat
	dust_p.mesh = dmesh
	add_child(dust_p)
	dust_p.emitting = true


func _launch_vent_and_can_debris() -> void:
	if _paint_can_root:
		_debris_items.append({
			"node": _paint_can_root,
			"vel": Vector3(randf_range(-1.4, 1.4), 3.1, -2.6),
			"ang_vel": Vector3(9.5, 5.2, -7.8),
			"floor_y": 0.14,
			"bounces": 0,
		})

	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_color = Color(0.52, 0.40, 0.22)
	grate_mat.metallic = 0.72
	grate_mat.roughness = 0.38
	grate_mat.next_pass = _outline_mat

	for i in 4:
		var slat := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.42, 0.04)
		slat.mesh = bm
		slat.material_override = grate_mat
		slat.position = _vent_pos + Vector3(-0.22 + float(i) * 0.15, 0.05, -0.05)
		add_child(slat)
		var inward := 1.0 if i % 2 == 0 else -1.0
		_debris_items.append({
			"node": slat,
			"vel": Vector3(randf_range(-2.2, 2.2), randf_range(2.2, 3.8), inward * randf_range(2.0, 3.8)),
			"ang_vel": Vector3(randf_range(-12.0, 12.0), randf_range(-10.0, 10.0), randf_range(-12.0, 12.0)),
			"floor_y": 0.04,
			"bounces": 0,
		})


func _update_flying_debris(delta: float) -> void:
	for item in _debris_items:
		var node: Node3D = item["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var vel: Vector3 = item["vel"] as Vector3
		var ang_vel: Vector3 = item["ang_vel"] as Vector3
		var floor_y: float = float(item["floor_y"])
		var bounces: int = int(item["bounces"])
		if bounces >= 3 and vel.length_squared() < 0.01:
			continue
		vel.y -= 11.5 * delta
		node.position += vel * delta
		node.rotation += ang_vel * delta
		if node.position.y <= floor_y:
			node.position.y = floor_y
			vel.y = -vel.y * 0.38
			vel.x *= 0.62
			vel.z *= 0.62
			ang_vel *= 0.55
			bounces += 1
			if bounces >= 3:
				vel = Vector3.ZERO
				ang_vel = Vector3.ZERO
		item["vel"] = vel
		item["ang_vel"] = ang_vel
		item["bounces"] = bounces


func _build_loose_vent() -> void:
	_loose_vent_root = Node3D.new()
	_loose_vent_root.name = "LooseAlleyVent"
	_loose_vent_root.position = _vent_pos
	add_child(_loose_vent_root)

	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_color = Color(0.55, 0.42, 0.22)
	grate_mat.metallic = 0.72
	grate_mat.roughness = 0.35
	grate_mat.next_pass = _outline_mat

	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.46, 0.05)
		bar.mesh = bm
		bar.material_override = grate_mat
		bar.position = Vector3(-0.24 + float(i) * 0.16, 0.0, -0.14)
		bar.rotation_degrees = Vector3(6.0, 0.0, 11.0 if i % 2 == 0 else -8.0)
		_loose_vent_root.add_child(bar)

	var vent_glow := MeshInstance3D.new()
	var gm_box := BoxMesh.new()
	gm_box.size = Vector3(0.66, 0.44, 0.04)
	vent_glow.mesh = gm_box
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.84, 0.36)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.76, 0.24)
	gmat.emission_energy_multiplier = 2.0
	vent_glow.material_override = gmat
	vent_glow.position = Vector3(0.0, 0.0, 0.08)
	_loose_vent_root.add_child(vent_glow)

	_loose_vent_blocker = StaticBody3D.new()
	_loose_vent_blocker.name = "VentBlocker"
	_loose_vent_blocker.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.76, 0.52, 0.34)
	col.shape = bs
	_loose_vent_blocker.add_child(col)
	_loose_vent_root.add_child(_loose_vent_blocker)


func _build_compact_steep_ramp_and_paint_can() -> void:
	# Subtle, compact 65° steep ramp ("dốc đứng") tucked tightly against the crate ledge (~0.45m Z footprint!)
	var ramp := StaticBody3D.new()
	ramp.name = "AlleySteepRamp"
	ramp.collision_layer = 1
	ramp.position = Vector3(-2.0, 0.51, -15.52)
	ramp.rotation_degrees = Vector3(65.0, 0.0, 0.0)
	var rcol := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(0.60, 0.06, 1.08)
	rcol.shape = rbs
	ramp.add_child(rcol)
	var rmi := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.60, 0.06, 1.08)
	rmi.mesh = rbm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.38, 0.26, 0.14)
	rmat.roughness = 0.78
	rmat.next_pass = _outline_mat
	rmi.material_override = rmat
	ramp.add_child(rmi)
	add_child(ramp)

	_paint_can_root = Node3D.new()
	_paint_can_root.name = "AlleyPaintCan"
	_paint_can_root.position = _paint_can_start_pos
	add_child(_paint_can_root)

	var tin_mat := StandardMaterial3D.new()
	tin_mat.albedo_color = Color(0.68, 0.64, 0.56)
	tin_mat.metallic = 0.72
	tin_mat.roughness = 0.34
	tin_mat.next_pass = _outline_mat

	var label_mat := StandardMaterial3D.new()
	label_mat.albedo_color = Color(0.88, 0.56, 0.14)
	label_mat.roughness = 0.52
	label_mat.next_pass = _outline_mat

	var body_mi := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.14
	bm.bottom_radius = 0.13
	bm.height = 0.32
	bm.radial_segments = 16
	body_mi.mesh = bm
	body_mi.material_override = tin_mat
	_paint_can_root.add_child(body_mi)

	var band_mi := MeshInstance3D.new()
	var band_m := CylinderMesh.new()
	band_m.top_radius = 0.144
	band_m.bottom_radius = 0.137
	band_m.height = 0.17
	band_m.radial_segments = 16
	band_mi.mesh = band_m
	band_mi.material_override = label_mat
	_paint_can_root.add_child(band_mi)

	var lid_mi := MeshInstance3D.new()
	var lid_m := CylinderMesh.new()
	lid_m.top_radius = 0.148
	lid_m.bottom_radius = 0.148
	lid_m.height = 0.03
	lid_m.radial_segments = 16
	lid_mi.mesh = lid_m
	lid_mi.position = Vector3(0.0, 0.16, 0.0)
	lid_mi.material_override = tin_mat
	_paint_can_root.add_child(lid_mi)

	_paint_can_prompt_lbl = Label3D.new()
	_paint_can_prompt_lbl.text = "[E] Đẩy"
	_paint_can_prompt_lbl.position = Vector3(0.0, 0.42, 0.0)
	_paint_can_prompt_lbl.pixel_size = 0.0045
	_paint_can_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_paint_can_prompt_lbl.modulate = Color(1.0, 0.90, 0.48)
	_paint_can_prompt_lbl.outline_size = 8
	_paint_can_prompt_lbl.visible = false
	_paint_can_root.add_child(_paint_can_prompt_lbl)


func _build_sealed_plate() -> void:
	_sealed_plate_root = Node3D.new()
	_sealed_plate_root.name = "SealedVentPlate"
	_sealed_plate_root.position = _vent_pos
	_sealed_plate_root.visible = false
	add_child(_sealed_plate_root)

	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.76, 0.52, 0.28)
	plate.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.28, 0.18, 0.09)
	pmat.roughness = 0.75
	pmat.next_pass = _outline_mat
	plate.material_override = pmat
	_sealed_plate_root.add_child(plate)

	var body := StaticBody3D.new()
	body.name = "SealBody"
	body.collision_layer = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.78, 0.54, 0.34)
	col.shape = bs
	body.add_child(col)
	_sealed_plate_root.add_child(body)


func _build_hide_beacon() -> void:
	_hide_beacon_root = Node3D.new()
	_hide_beacon_root.name = "HideNowBeacon"
	_hide_beacon_root.position = _hide_cue_pos
	_hide_beacon_root.visible = false
	add_child(_hide_beacon_root)

	var lbl := Label3D.new()
	lbl.text = "▼ TRỐN NGAY VÀO GẦM BÀN NÀY! ▼"
	lbl.pixel_size = 0.0055
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1.0, 0.88, 0.28)
	lbl.outline_size = 10
	_hide_beacon_root.add_child(lbl)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, -0.55, 0.0)
	glow.light_color = Color(1.0, 0.82, 0.32)
	glow.light_energy = 1.6
	glow.omni_range = 3.2
	_hide_beacon_root.add_child(glow)


func _build_cutscene_subtitle_ui() -> void:
	_cutscene_ui = CanvasLayer.new()
	_cutscene_ui.layer = 18
	_cutscene_ui.visible = false
	add_child(_cutscene_ui)

	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -126.0
	bar.offset_bottom = -16.0
	bar.offset_left = 120.0
	bar.offset_right = -120.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.03, 0.88)
	sb.border_color = Color(0.88, 0.65, 0.24, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	bar.add_theme_stylebox_override("panel", sb)
	_cutscene_ui.add_child(bar)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(vb)

	_cutscene_speaker_lbl = Label.new()
	_cutscene_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutscene_speaker_lbl.add_theme_font_size_override("font_size", 15)
	_cutscene_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28))
	vb.add_child(_cutscene_speaker_lbl)

	_cutscene_sub_lbl = Label.new()
	_cutscene_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutscene_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cutscene_sub_lbl.add_theme_font_size_override("font_size", 20)
	_cutscene_sub_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	vb.add_child(_cutscene_sub_lbl)


func _build_street_car() -> void:
	_street_cars_root = Node3D.new()
	_street_cars_root.name = "NightStreetTraffic"
	add_child(_street_cars_root)

	_active_car = Node3D.new()
	_active_car.position = Vector3(21.4, 0.45, -34.0)
	_street_cars_root.add_child(_active_car)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.24, 0.16, 0.10)
	body_mat.roughness = 0.45
	body_mat.metallic = 0.35
	body_mat.next_pass = _outline_mat

	var chassis := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.9, 0.72, 4.2)
	chassis.mesh = cm
	chassis.material_override = body_mat
	_active_car.add_child(chassis)

	var cabin := MeshInstance3D.new()
	var cabm := BoxMesh.new()
	cabm.size = Vector3(1.65, 0.62, 2.0)
	cabin.mesh = cabm
	cabin.position = Vector3(0.0, 0.62, -0.15)
	cabin.material_override = body_mat
	_active_car.add_child(cabin)

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.88, 0.48)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.82, 0.36)
	head_mat.emission_energy_multiplier = 3.5

	for hx in [-0.65, 0.65]:
		var lamp := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.26, 0.18, 0.08)
		lamp.mesh = lm
		lamp.position = Vector3(hx, 0.05, 2.12)
		lamp.material_override = head_mat
		_active_car.add_child(lamp)

	var headlight := SpotLight3D.new()
	headlight.position = Vector3(0.0, 0.15, 2.2)
	headlight.rotation_degrees = Vector3(-6.0, 180.0, 0.0)
	headlight.light_color = Color(1.0, 0.82, 0.38)
	headlight.light_energy = 4.5
	headlight.spot_range = 16.0
	headlight.spot_angle = 42.0
	_active_car.add_child(headlight)


func _update_passing_cars(delta: float) -> void:
	if phase == IntroPhase.SEALED_DONE or _street_cars_root == null or not _street_cars_root.visible:
		return
	if _active_car == null:
		return

	if _car_spawn_timer > 0.0:
		_car_spawn_timer -= delta
		_active_car.visible = false
		return

	_active_car.visible = true
	_active_car.position.z += _car_dir * _car_speed * delta
	if _active_car.position.z > 20.0 or _active_car.position.z < -36.0:
		_car_spawn_timer = randf_range(3.0, 6.0)
		_car_dir = -_car_dir
		_active_car.position.z = -35.0 if _car_dir > 0.0 else 19.0
		_active_car.position.x = 21.4 if _car_dir > 0.0 else 24.2
		_active_car.rotation_degrees.y = 0.0 if _car_dir > 0.0 else 180.0
