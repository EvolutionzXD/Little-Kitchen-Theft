extends Node3D
class_name AlleyIntroSequence
## Cinematic Alley Intro Sequence:
## 1) Passing low-poly vintage cars with amber headlights drive along the night street (auto-disabled once mouse enters).
## 2) A Loose Alley Vent blocks the wall hole at (-16.15, 0.22, -1.5). Mouse pushes/kicks a heavy rolling can/ball into it.
## 3) The vent shatters! Ground trembles continuously ("Get inside & hide! Something is coming!") until mouse enters & hides.
## 4) Chef bends down outside the vent (chef_bend_8dir.png), repairs & permanently seals the vent so mouse cannot go back out!

signal prompt_requested(text: String, duration: float)

const CHEF_BEND_TEX := preload("res://assets/sprites/chef_bend_8dir.png")
const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

enum IntroPhase {
	OUTSIDE_LOCKED,    # Vent is loose; mouse must roll the heavy object into it
	VENT_BROKEN_RUSH,  # Vent shattered! Ground shaking — hurry inside & hide!
	CHEF_REPAIRING,    # Mouse entered safe zone; Chef bends down & hammers vent shut
	SEALED_DONE,       # Vent permanently sealed; outdoor cars turned off
}

var phase: IntroPhase = IntroPhase.OUTSIDE_LOCKED
var _mouse: MouseController = null

var _vent_pos: Vector3 = Vector3(-16.15, 0.25, -1.5)
var _loose_vent_root: Node3D = null
var _loose_vent_blocker: StaticBody3D = null
var _sealed_plate_root: Node3D = null
var _rolling_ball: PushableProp = null
var _chef_bend_sprite: Sprite3D = null

var _street_cars_root: Node3D = null
var _active_car: Node3D = null
var _car_spawn_timer: float = 1.5
var _car_dir: float = 1.0
var _car_speed: float = 12.0

var _rumble_timer: float = 0.0
var _repair_timer: float = 0.0
var _outline_mat: ShaderMaterial = null


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func _ready() -> void:
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = INK_OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", Color(0.05, 0.03, 0.015, 1.0))
	_outline_mat.set_shader_parameter("outline_width", 0.016)

	_build_loose_vent()
	_build_rolling_breaker_ball()
	_build_sealed_plate_and_chef_repair()
	_build_street_car()

	call_deferred("_emit_opening_hint")


func _emit_opening_hint() -> void:
	prompt_requested.emit("Đẩy thùng gỗ leo lên nóc Thùng Rác, rồi đẩy Quả Cầu Sắt trượt dốc lấy quán tính đập vỡ Cửa Thông Gió!", 6.5)


func _process(delta: float) -> void:
	_update_passing_cars(delta)

	if _mouse == null or not is_instance_valid(_mouse):
		return

	match phase:
		IntroPhase.OUTSIDE_LOCKED:
			if _rolling_ball and is_instance_valid(_rolling_ball):
				var dist_to_vent := Vector2(_rolling_ball.global_position.x - _vent_pos.x, _rolling_ball.global_position.z - _vent_pos.z).length()
				var speed := _rolling_ball.linear_velocity.length()
				if dist_to_vent <= 0.85 and speed >= 1.65:
					_shatter_loose_vent()
		IntroPhase.VENT_BROKEN_RUSH:
			# Continuous heavy ground rumble as the giant Chef approaches!
			_rumble_timer += delta
			if _rumble_timer >= 0.42:
				_rumble_timer = 0.0
				if _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
					_mouse.camera_rig.add_trauma(0.32)
				var am := get_node_or_null("/root/AudioManager")
				if am and am.has_method("play_sfx_3d"):
					am.play_sfx_3d("chef_footstep", _vent_pos + Vector3(-2.5, 0.0, 0.0), -2.0, randf_range(0.75, 0.90))
			# Once mouse climbs through the West Alley vent into Restaurant & takes cover
			if _mouse.global_position.x > -15.3 and (_mouse.is_hidden_in_hide_zone() or _mouse.global_position.x > -12.0):
				_begin_chef_repair_and_seal()
		IntroPhase.CHEF_REPAIRING:
			_repair_timer += delta
			if _chef_bend_sprite:
				_chef_bend_sprite.position.y = 0.05 + absf(sin(_repair_timer * 10.0)) * 0.06
			if _repair_timer >= 2.2:
				_finish_seal_vent()


func _shatter_loose_vent() -> void:
	phase = IntroPhase.VENT_BROKEN_RUSH
	_rumble_timer = 0.0
	if _loose_vent_root:
		_loose_vent_root.visible = false
	if _loose_vent_blocker:
		_loose_vent_blocker.collision_layer = 0
		_loose_vent_blocker.collision_mask = 0
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.55)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", _vent_pos, 2.0, 0.9)
	prompt_requested.emit("⚠️ CỬA THÔNG GIÓ ĐÃ VỠ! CHUI VÀO NHÀ TRỐN NGAY — CÓ GÌ ĐÓ KHỔNG LỒ ĐANG TỚI!!", 6.0)


func _begin_chef_repair_and_seal() -> void:
	phase = IntroPhase.CHEF_REPAIRING
	_repair_timer = 0.0
	# Immediately seal the vent physically so mouse cannot run back out into the alley!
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
		_mouse.camera_rig.add_trauma(0.40)
	prompt_requested.emit("🔨 Lão Đầu Bếp đang cúi xuống sửa & bịt kín ống thông gió ngoài hẻm!", 3.2)


func _finish_seal_vent() -> void:
	phase = IntroPhase.SEALED_DONE
	if _chef_bend_sprite:
		_chef_bend_sprite.visible = false
	# Disable outdoor street cars once mouse is safely inside the restaurant!
	if _street_cars_root:
		_street_cars_root.visible = false
	prompt_requested.emit("🔒 Ống thông gió đã bị bịt kín! Không thể quay ra bãi rác — hãy tìm cách trộm Phô Mai Hoàng Gia!", 5.0)


func _build_loose_vent() -> void:
	_loose_vent_root = Node3D.new()
	_loose_vent_root.name = "LooseAlleyVent"
	_loose_vent_root.position = _vent_pos
	add_child(_loose_vent_root)

	# Crooked loose metal grate slats across the hole
	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_color = Color(0.55, 0.42, 0.22)
	grate_mat.metallic = 0.72
	grate_mat.roughness = 0.35
	grate_mat.next_pass = _outline_mat

	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.46, 0.04)
		bar.mesh = bm
		bar.material_override = grate_mat
		bar.position = Vector3(-0.14, 0.0, -0.24 + float(i) * 0.16)
		bar.rotation_degrees = Vector3(12.0 if i % 2 == 0 else -8.0, 0.0, 6.0)
		_loose_vent_root.add_child(bar)

	# Bright warm interior light spilling through the Loose Vent slats so the player spots it immediately!
	var vent_glow := MeshInstance3D.new()
	var gm_box := BoxMesh.new()
	gm_box.size = Vector3(0.04, 0.44, 0.66)
	vent_glow.mesh = gm_box
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.84, 0.36)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.76, 0.24)
	gmat.emission_energy_multiplier = 2.6
	vent_glow.material_override = gmat
	vent_glow.position = Vector3(0.08, 0.0, 0.0)
	_loose_vent_root.add_child(vent_glow)

	var vent_lbl := Label3D.new()
	vent_lbl.text = "CỬA THÔNG GIÓ LỎNG"
	vent_lbl.position = Vector3(-0.32, 0.55, 0.0)
	vent_lbl.pixel_size = 0.004
	vent_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	vent_lbl.modulate = Color(1.0, 0.88, 0.42)
	vent_lbl.outline_size = 8
	_loose_vent_root.add_child(vent_lbl)

	# Solid blocker preventing mouse from walking through until broken by high-momentum impact
	_loose_vent_blocker = StaticBody3D.new()
	_loose_vent_blocker.name = "VentBlocker"
	_loose_vent_blocker.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.34, 0.52, 0.76)
	col.shape = bs
	_loose_vent_blocker.add_child(col)
	_loose_vent_root.add_child(_loose_vent_blocker)


func _build_rolling_breaker_ball() -> void:
	# Sloped wooden plank ramp running from Dumpster top (-17.4, 1.50, -3.9) straight down toward the Loose Vent (-16.6, 0.25, -1.7)!
	var ramp := StaticBody3D.new()
	ramp.name = "AlleyMomentumRamp"
	ramp.collision_layer = 1
	ramp.position = Vector3(-17.0, 0.88, -2.85)
	ramp.rotation_degrees = Vector3(28.0, 18.0, 0.0)
	var rcol := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(0.78, 0.08, 2.55)
	rcol.shape = rbs
	ramp.add_child(rcol)
	var rmi := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.78, 0.08, 2.55)
	rmi.mesh = rbm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.54, 0.34, 0.14)
	rmat.roughness = 0.65
	rmat.next_pass = _outline_mat
	rmi.material_override = rmat
	ramp.add_child(rmi)
	add_child(ramp)

	# Heavy Iron Ball perched on top of the Dumpster (-17.4, 1.72, -4.3) ready to roll down the ramp with momentum!
	_rolling_ball = PushableProp.new()
	_rolling_ball.name = "AlleyRollingCan"
	_rolling_ball.prop_display_name = "Quả Cầu Sắt Nặng"
	_rolling_ball.push_mass = 1.1
	_rolling_ball.is_step_crate = false
	_rolling_ball.position = Vector3(-17.4, 1.72, -4.3)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.16
	col.shape = sph
	_rolling_ball.add_child(col)

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.62, 0.22)
	mat.metallic = 0.78
	mat.roughness = 0.28
	mat.next_pass = _outline_mat
	mi.material_override = mat
	_rolling_ball.add_child(mi)
	add_child(_rolling_ball)


func _build_sealed_plate_and_chef_repair() -> void:
	_sealed_plate_root = Node3D.new()
	_sealed_plate_root.name = "SealedVentPlate"
	_sealed_plate_root.position = _vent_pos
	_sealed_plate_root.visible = false
	add_child(_sealed_plate_root)

	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.28, 0.52, 0.76)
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
	bs.size = Vector3(0.34, 0.54, 0.78)
	col.shape = bs
	body.add_child(col)
	_sealed_plate_root.add_child(body)

	# Bending Chef sprite visible outside the vent while repairing it!
	_chef_bend_sprite = Sprite3D.new()
	_chef_bend_sprite.name = "ChefRepairSprite"
	_chef_bend_sprite.texture = CHEF_BEND_TEX
	_chef_bend_sprite.hframes = 4
	_chef_bend_sprite.vframes = 2
	_chef_bend_sprite.frame = 2
	_chef_bend_sprite.pixel_size = 0.0056
	_chef_bend_sprite.offset = Vector2(0, 180)
	_chef_bend_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_chef_bend_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_chef_bend_sprite.position = Vector3(-17.0, 0.05, -1.5)
	_chef_bend_sprite.visible = false
	add_child(_chef_bend_sprite)


func _build_street_car() -> void:
	_street_cars_root = Node3D.new()
	_street_cars_root.name = "NightStreetTraffic"
	add_child(_street_cars_root)

	_active_car = Node3D.new()
	_active_car.position = Vector3(-25.8, 0.45, -24.0)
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

	# Glowing amber headlights sweeping across the alley!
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
	if absf(_active_car.position.z) > 26.0:
		_car_spawn_timer = randf_range(3.5, 6.5)
		_car_dir = -_car_dir
		_active_car.position.z = -25.0 * _car_dir
		_active_car.position.x = -25.4 if _car_dir > 0.0 else -27.8
		_active_car.rotation_degrees.y = 0.0 if _car_dir > 0.0 else 180.0
