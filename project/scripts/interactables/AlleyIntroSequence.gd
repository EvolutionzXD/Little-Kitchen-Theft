extends Node3D
class_name AlleyIntroSequence
## North Alley Intro Sequence (Parkour -> Paint Can Push -> Steep Ramp -> Vent Shatter -> Chef Repairs & Activates):
## 1) Chef AI is INACTIVE while the mouse explores the outdoor North Alley.
## 2) Vintage night-street cars drive along the East Street (auto-disabled once mouse enters).
## 3) Mouse parkours up Round Trash Can -> Lamp Box -> Dumpster -> Crate Ledge to reach an upright Paint Can.
## 4) Approaching the Paint Can shows "[E] Đẩy hộp sơn". Pressing E nudges the can gently, tipping it onto a compact
##    steep ramp ("dốc đứng") where it accelerates into the Loose Vent at (-2.0, 0.25, -12.65).
## 5) On impact: paint-splash & dust particles burst out, and BOTH the vent grate slats and paint can fly & scatter!
## 6) Once the mouse enters the restaurant through the broken vent, Chef bends down to repair & permanently seal it,
##    then Chef AI activates and the main game begins!

signal prompt_requested(text: String, duration: float)

const CHEF_BEND_TEX := preload("res://assets/sprites/chef_bend_8dir.png")
const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

enum IntroPhase {
	OUTSIDE_LOCKED,     # Chef inactive; mouse must parkour up & press E to push the Paint Can
	PAINT_CAN_FALLING,  # Paint Can nudges, tips onto steep ramp, slides & smashes into the Vent!
	VENT_BROKEN_RUSH,   # Vent shattered! Enter restaurant through the hole
	CHEF_REPAIRING,     # Mouse entered restaurant; Chef bends down & fixes/seals vent shut
	SEALED_DONE,        # Vent permanently sealed; street cars off; Chef AI ACTIVE!
}

var phase: IntroPhase = IntroPhase.OUTSIDE_LOCKED
var _mouse: MouseController = null
var _chef: ChefController = null

var _vent_pos: Vector3 = Vector3(-2.0, 0.25, -12.65)
var _paint_can_start_pos: Vector3 = Vector3(-2.0, 1.18, -15.92)
var _loose_vent_root: Node3D = null
var _loose_vent_blocker: StaticBody3D = null
var _sealed_plate_root: Node3D = null
var _paint_can_root: Node3D = null
var _paint_can_prompt_lbl: Label3D = null
var _chef_bend_sprite: Sprite3D = null

# Paint can trajectory & flying debris physics
var _can_anim_t: float = 0.0
var _can_in_range: bool = false
var _debris_items: Array[Dictionary] = []

# Passing cars along East Night Street (X = +21.4 / +24.2, driving along Z)
var _street_cars_root: Node3D = null
var _active_car: Node3D = null
var _car_spawn_timer: float = 1.4
var _car_dir: float = 1.0
var _car_speed: float = 12.5

var _rumble_timer: float = 0.0
var _repair_timer: float = 0.0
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
	_repair_timer = 0.0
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
	if _chef_bend_sprite:
		_chef_bend_sprite.visible = false
	if _street_cars_root:
		_street_cars_root.visible = true
	if _chef and is_instance_valid(_chef):
		_chef.set_ai_active(false)


func _ready() -> void:
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = INK_OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", Color(0.05, 0.03, 0.015, 1.0))
	_outline_mat.set_shader_parameter("outline_width", 0.016)

	_build_loose_vent()
	_build_compact_steep_ramp_and_paint_can()
	_build_sealed_plate_and_chef_repair()
	_build_street_car()

	if _chef:
		_chef.set_ai_active(false)

	call_deferred("_emit_opening_hint")


func _emit_opening_hint() -> void:
	prompt_requested.emit("Leo parkour theo dãy Thùng Rác bên hẻm để tìm cách phá Cửa Thông Gió vào nhà hàng!", 6.0)


func _process(delta: float) -> void:
	_update_passing_cars(delta)
	_update_flying_debris(delta)

	if _mouse == null or not is_instance_valid(_mouse):
		return

	match phase:
		IntroPhase.OUTSIDE_LOCKED:
			_update_paint_can_prompt()
		IntroPhase.PAINT_CAN_FALLING:
			_step_paint_can_fall(delta)
		IntroPhase.VENT_BROKEN_RUSH:
			_rumble_timer += delta
			if _rumble_timer >= 0.45:
				_rumble_timer = 0.0
				if _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
					_mouse.camera_rig.add_trauma(0.24)
				var am := get_node_or_null("/root/AudioManager")
				if am and am.has_method("play_sfx_3d"):
					am.play_sfx_3d("chef_footstep", _vent_pos + Vector3(0.0, 0.0, 2.5), -3.0, randf_range(0.78, 0.92))
			# Once mouse crawls through the North Vent into the Restaurant (Z > -11.9)
			if _mouse.global_position.z > -11.9 and absf(_mouse.global_position.x) < 15.6:
				_begin_chef_repair_and_seal()
		IntroPhase.CHEF_REPAIRING:
			_repair_timer += delta
			if _chef_bend_sprite:
				_chef_bend_sprite.position.y = 0.05 + absf(sin(_repair_timer * 10.0)) * 0.06
			if _repair_timer >= 2.2:
				_finish_seal_vent()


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
	var height_ok := _mouse.global_position.y >= 0.72
	var now_in_range := dist_xz <= 1.25 and height_ok
	if _paint_can_prompt_lbl:
		_paint_can_prompt_lbl.visible = now_in_range
	if now_in_range and not _can_in_range:
		prompt_requested.emit("[E] Đẩy hộp sơn", 2.5)
	_can_in_range = now_in_range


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
	# Phase A (0.00 -> 0.30s): Hộp sơn dịch nhẹ & nghiêng đổ qua mép kệ
	if _can_anim_t < 0.30:
		var u := _can_anim_t / 0.30
		var ease_u := u * u
		_paint_can_root.position = _paint_can_start_pos.lerp(Vector3(-2.0, 1.15, -15.62), ease_u)
		_paint_can_root.rotation_degrees = Vector3(ease_u * 48.0, 0.0, 0.0)
	# Phase B (0.30 -> 0.68s): Rớt xuống dốc đứng (Z: -15.62 -> -14.68, Y: 1.15 -> 0.20) & tăng tốc mạnh!
	elif _can_anim_t < 0.68:
		var u := (_can_anim_t - 0.30) / 0.38
		var accel := u * u
		_paint_can_root.position = Vector3(-2.0, lerpf(1.12, 0.20, accel), lerpf(-15.62, -14.68, accel))
		_paint_can_root.rotation_degrees = Vector3(48.0 + u * 220.0, 0.0, 0.0)
	# Phase C (0.68 -> 0.96s): Lao thẳng qua hẻm (Z: -14.68 -> -12.78) đập thẳng vào cửa thông gió!
	elif _can_anim_t < 0.96:
		var u := (_can_anim_t - 0.68) / 0.28
		_paint_can_root.position = Vector3(-2.0, 0.20 + sin(u * PI) * 0.08, lerpf(-14.68, -12.78, u))
		_paint_can_root.rotation_degrees = Vector3(268.0 + u * 310.0, 0.0, 0.0)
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

	# Spawn juicy paint-splash & dust particles + make BOTH vent slats AND paint can fly away!
	_spawn_impact_particles(_vent_pos + Vector3(0.0, 0.05, -0.15))
	_launch_vent_and_can_debris()

	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.58)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", _vent_pos, 2.5, 0.92)
	prompt_requested.emit("💥 CỬA THÔNG GIÓ ĐÃ BỊ ĐẬP VĂNG! Chui vào nhà hàng ngay trước khi Đầu Bếp ra kiểm tra!", 6.0)


func _spawn_impact_particles(origin: Vector3) -> void:
	# Burst 1: Bright vintage yellow-amber paint droplets splashing outward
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

	# Burst 2: Dusty wood/metal impact puff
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
	# 1. Paint can ricochets upward & tumbles back into the alley floor!
	if _paint_can_root:
		_debris_items.append({
			"node": _paint_can_root,
			"vel": Vector3(randf_range(-1.4, 1.4), 3.1, -2.6),
			"ang_vel": Vector3(9.5, 5.2, -7.8),
			"floor_y": 0.14,
			"bounces": 0,
		})

	# 2. Four broken metal vent slats fly & scatter both inward and outward!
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


func _begin_chef_repair_and_seal() -> void:
	phase = IntroPhase.CHEF_REPAIRING
	_repair_timer = 0.0
	if _sealed_plate_root:
		_sealed_plate_root.visible = true
		var body := _sealed_plate_root.get_node_or_null("SealBody") as StaticBody3D
		if body:
			body.collision_layer = 1
	if _chef_bend_sprite:
		_chef_bend_sprite.visible = true
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", _vent_pos, 1.0, 0.85)
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.38)
	prompt_requested.emit("🔨 Đầu Bếp phát hiện cửa thông gió vỡ và đang cúi xuống sửa lại...", 2.8)


func _finish_seal_vent() -> void:
	phase = IntroPhase.SEALED_DONE
	if _chef_bend_sprite:
		_chef_bend_sprite.visible = false
	if _street_cars_root:
		_street_cars_root.visible = false
	# NOW activate Chef AI — the main game begins!
	if _chef and is_instance_valid(_chef):
		_chef.set_ai_active(true)
	prompt_requested.emit("🔒 Cửa thông gió đã bị bịt kín! Đầu Bếp bắt đầu tuần tra — cuộc đột nhập chính thức bắt đầu!", 5.0)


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

	# Crooked loose metal grate slats across North wall hole (spanning X)
	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.46, 0.05)
		bar.mesh = bm
		bar.material_override = grate_mat
		bar.position = Vector3(-0.24 + float(i) * 0.16, 0.0, -0.14)
		bar.rotation_degrees = Vector3(6.0, 0.0, 11.0 if i % 2 == 0 else -8.0)
		_loose_vent_root.add_child(bar)

	# Warm interior light spilling through the Loose Vent slats
	var vent_glow := MeshInstance3D.new()
	var gm_box := BoxMesh.new()
	gm_box.size = Vector3(0.66, 0.44, 0.04)
	vent_glow.mesh = gm_box
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.84, 0.36)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.76, 0.24)
	gmat.emission_energy_multiplier = 2.4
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
	# Subtle, compact steep ramp ("dốc đứng") tucked right against the crate ledge (only ~1.05m Z footprint!)
	# Leaves plenty of open alley floor so it doesn't look obvious or take up the whole alley.
	var ramp := StaticBody3D.new()
	ramp.name = "AlleySteepRamp"
	ramp.collision_layer = 1
	ramp.position = Vector3(-2.0, 0.52, -15.22)
	ramp.rotation_degrees = Vector3(43.0, 0.0, 0.0)
	var rcol := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(0.62, 0.06, 1.38)
	rcol.shape = rbs
	ramp.add_child(rcol)
	var rmi := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.62, 0.06, 1.38)
	rmi.mesh = rbm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.38, 0.26, 0.14)
	rmat.roughness = 0.78
	rmat.next_pass = _outline_mat
	rmi.material_override = rmat
	ramp.add_child(rmi)
	add_child(ramp)

	# Natural upright Paint Can ("Hộp Sơn") standing on top of the crate ledge at (-2.0, 1.18, -15.92)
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

	# Main cylindrical paint bucket
	var body_mi := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.14
	bm.bottom_radius = 0.13
	bm.height = 0.32
	bm.radial_segments = 16
	body_mi.mesh = bm
	body_mi.material_override = tin_mat
	_paint_can_root.add_child(body_mi)

	# Vintage amber paint label band around the middle
	var band_mi := MeshInstance3D.new()
	var band_m := CylinderMesh.new()
	band_m.top_radius = 0.144
	band_m.bottom_radius = 0.137
	band_m.height = 0.17
	band_m.radial_segments = 16
	band_mi.mesh = band_m
	band_mi.material_override = label_mat
	_paint_can_root.add_child(band_mi)

	# Top metal lid rim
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

	# Floating 3D "[E] Đẩy" prompt that ONLY appears when the mouse gets close!
	_paint_can_prompt_lbl = Label3D.new()
	_paint_can_prompt_lbl.text = "[E] Đẩy"
	_paint_can_prompt_lbl.position = Vector3(0.0, 0.42, 0.0)
	_paint_can_prompt_lbl.pixel_size = 0.0045
	_paint_can_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_paint_can_prompt_lbl.modulate = Color(1.0, 0.90, 0.48)
	_paint_can_prompt_lbl.outline_size = 8
	_paint_can_prompt_lbl.visible = false
	_paint_can_root.add_child(_paint_can_prompt_lbl)


func _build_sealed_plate_and_chef_repair() -> void:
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

	# Bending Chef sprite visible outside the North vent while repairing it!
	_chef_bend_sprite = Sprite3D.new()
	_chef_bend_sprite.name = "ChefRepairSprite"
	_chef_bend_sprite.texture = CHEF_BEND_TEX
	_chef_bend_sprite.hframes = 4
	_chef_bend_sprite.vframes = 2
	_chef_bend_sprite.frame = 0
	_chef_bend_sprite.pixel_size = 0.0056
	_chef_bend_sprite.offset = Vector2(0, 180)
	_chef_bend_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_chef_bend_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_chef_bend_sprite.position = Vector3(-2.0, 0.05, -13.55)
	_chef_bend_sprite.visible = false
	add_child(_chef_bend_sprite)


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
