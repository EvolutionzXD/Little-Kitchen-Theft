extends Node3D
## ============================================================================
## StreetChaseRun — Dedicated Temple-Run Sidewalk Escape Sequence
## ============================================================================
## Triggered when Mouse escapes the restaurant AFTER having been spotted at
## least once (detection_count >= 1).
## - Auto-sprinting Mouse on a looping Parisian night sidewalk (A/D steer, Space jump).
## - Scripted Chef (NOT ChefAI!) chasing right behind Mouse's tail.
## - Active car lane on the right (X > 1.70): stepping into traffic = instant hit!
## - Dying here -> Ending 4: No Return (Graffiti Red & Black Mouse Skeleton).
## - Surviving 26s -> Victory! Proceeds to Royal Thief / Empty Stomach Ending.
## ============================================================================

signal chase_won
signal chase_lost(reason: String)

const RUN_DURATION: float = 26.0
const RUN_SPEED: float = 11.5
const SIDEWALK_MIN_X: float = -1.65
const CAR_LANE_X: float = 1.72
const MAX_X: float = 3.20

var _elapsed: float = 0.0
var _active: bool = false
var _ended: bool = false

var _mouse_x: float = 0.0
var _mouse_y: float = 0.0
var _mouse_vy: float = 0.0
var _chef_dist: float = 3.2
var _hit_invuln: float = 0.0
var _anim_t: float = 0.0

var _cam: Camera3D = null
var _mouse_sprite: Sprite3D = null
var _chef_sprite: Sprite3D = null
var _tiles: Array[Node3D] = []
var _obstacles: Array[Node3D] = []
var _cars: Array[Node3D] = []
var _obs_spawn_timer: float = 0.9
var _car_spawn_timer: float = 1.2

var _hud_layer: CanvasLayer = null
var _progress_bar: ProgressBar = null
var _hint_lbl: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_chase_environment()
	_build_looping_sidewalk()
	_build_runners()
	_build_chase_hud()
	_active = true
	if _cam:
		_cam.current = true


func _build_chase_environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.04, 0.08)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.28, 0.32, 0.44)
	e.ambient_light_energy = 0.85
	e.fog_enabled = true
	e.fog_light_color = Color(0.05, 0.06, 0.11)
	e.fog_density = 0.022
	env.environment = e
	add_child(env)

	var dir_l := DirectionalLight3D.new()
	dir_l.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	dir_l.light_color = Color(0.85, 0.88, 1.0)
	dir_l.light_energy = 0.9
	add_child(dir_l)

	_cam = Camera3D.new()
	_cam.name = "ChaseCamera"
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.position = Vector3(0.25, 2.35, 5.2)
	_cam.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
	_cam.fov = 76.0
	add_child(_cam)


func _build_looping_sidewalk() -> void:
	var mat_sw := StandardMaterial3D.new()
	mat_sw.albedo_color = Color(0.42, 0.43, 0.46)
	mat_sw.roughness = 0.88
	var mat_road := StandardMaterial3D.new()
	mat_road.albedo_color = Color(0.14, 0.15, 0.18)
	mat_road.roughness = 0.92
	var mat_wall := StandardMaterial3D.new()
	mat_wall.albedo_color = Color(0.24, 0.20, 0.18)
	mat_wall.roughness = 0.90
	var mat_curb := StandardMaterial3D.new()
	mat_curb.albedo_color = Color(0.82, 0.72, 0.24)
	var mat_pole := StandardMaterial3D.new()
	mat_pole.albedo_color = Color(0.16, 0.17, 0.20)
	mat_pole.metallic = 0.7

	# 8 looping 12m street segments (96m total seamless Temple Run loop!)
	for i in 8:
		var seg := Node3D.new()
		seg.position = Vector3(0.0, 0.0, 12.0 - float(i) * 12.0)
		add_child(seg)

		# Sidewalk (X: -2.2 .. +1.7)
		var sw := MeshInstance3D.new()
		var swm := BoxMesh.new()
		swm.size = Vector3(3.9, 0.2, 12.0)
		sw.mesh = swm
		sw.position = Vector3(-0.25, -0.1, 0.0)
		sw.material_override = mat_sw
		seg.add_child(sw)

		# Yellow hazard curb line warning of Car Lane!
		var curb := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.18, 0.22, 12.0)
		curb.mesh = cm
		curb.position = Vector3(1.68, -0.09, 0.0)
		curb.material_override = mat_curb
		seg.add_child(curb)

		# Night Street Car Lane (X: +1.75 .. +7.0)
		var rd := MeshInstance3D.new()
		var rdm := BoxMesh.new()
		rdm.size = Vector3(5.4, 0.16, 12.0)
		rd.mesh = rdm
		rd.position = Vector3(4.45, -0.14, 0.0)
		rd.material_override = mat_road
		seg.add_child(rd)

		# Left Brick Building Wall (X = -2.35)
		var wl := MeshInstance3D.new()
		var wlm := BoxMesh.new()
		wlm.size = Vector3(0.5, 5.5, 12.0)
		wl.mesh = wlm
		wl.position = Vector3(-2.45, 2.75, 0.0)
		wl.material_override = mat_wall
		seg.add_child(wl)

		# Warm Streetlamp every segment
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.06
		pm.bottom_radius = 0.09
		pm.height = 4.6
		pole.mesh = pm
		pole.position = Vector3(-2.0, 2.3, 0.0)
		pole.material_override = mat_pole
		seg.add_child(pole)

		var sl := OmniLight3D.new()
		sl.position = Vector3(-0.8, 4.1, 0.0)
		sl.light_color = Color(1.0, 0.78, 0.40)
		sl.light_energy = 2.4
		sl.omni_range = 10.5
		seg.add_child(sl)

		_tiles.append(seg)


func _build_runners() -> void:
	_mouse_sprite = Sprite3D.new()
	_mouse_sprite.name = "ChaseMouseSprite"
	_mouse_sprite.position = Vector3(0.0, 0.34, 0.0)
	_mouse_sprite.pixel_size = 0.0022
	_mouse_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	if ResourceLoader.exists("res://assets/sprites/mouse_walk_5dir.png"):
		_mouse_sprite.texture = load("res://assets/sprites/mouse_walk_5dir.png") as Texture2D
		_mouse_sprite.hframes = 4
		_mouse_sprite.vframes = 5
		_mouse_sprite.frame_coords = Vector2i(0, 4) # Back view running away!
	add_child(_mouse_sprite)

	_chef_sprite = Sprite3D.new()
	_chef_sprite.name = "ScriptedChasingChef"
	_chef_sprite.position = Vector3(0.0, 1.15, _chef_dist)
	_chef_sprite.pixel_size = 0.0085
	_chef_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	if ResourceLoader.exists("res://assets/sprites/chef_walk_5dir.png"):
		_chef_sprite.texture = load("res://assets/sprites/chef_walk_5dir.png") as Texture2D
		_chef_sprite.hframes = 4
		_chef_sprite.vframes = 5
		_chef_sprite.frame_coords = Vector2i(0, 4) # Back view chasing!
	add_child(_chef_sprite)


func _build_chase_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 18
	add_child(_hud_layer)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	vbox.offset_left = 180
	vbox.offset_right = -180
	vbox.offset_top = 24
	vbox.offset_bottom = 96
	vbox.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(vbox)

	_hint_lbl = Label.new()
	_hint_lbl.text = "🏃 ĐẦU BẾP ĐANG ĐUỔI SÁT LƯNG!!  [A / D] Né vật cản  •  [Space] Nhảy  •  ĐỪNG LÁCH SANG LÀN XE!"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 18)
	_hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65, 1.0))
	vbox.add_child(_hint_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = RUN_DURATION
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(0, 18)
	vbox.add_child(_progress_bar)


func _process(delta: float) -> void:
	if not _active or _ended:
		return
	_elapsed += delta
	_anim_t += delta
	if _hit_invuln > 0.0:
		_hit_invuln = maxf(_hit_invuln - delta, 0.0)
	if _progress_bar:
		_progress_bar.value = _elapsed

	# 1. Mouse lateral steering (A/D or Left/Right) + Jump (Space)
	var steer := 0.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer -= 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer += 1.0
	_mouse_x = clampf(_mouse_x + steer * 5.2 * delta, SIDEWALK_MIN_X, MAX_X)

	if _mouse_y <= 0.001 and (Input.is_action_just_pressed("jump") or Input.is_key_pressed(KEY_SPACE)):
		_mouse_vy = 7.6
	_mouse_vy -= 21.0 * delta
	_mouse_y = maxf(_mouse_y + _mouse_vy * delta, 0.0)
	if _mouse_y <= 0.0:
		_mouse_vy = 0.0

	# Instant death if Mouse steps into the Car Lane!
	if _mouse_x >= CAR_LANE_X:
		_finish_lost("ENDING_4_NO_RETURN")
		return

	# 2. Scroll looping sidewalk tiles
	for seg in _tiles:
		seg.position.z += RUN_SPEED * delta
		if seg.position.z > 18.0:
			seg.position.z -= 96.0

	# 3. Spawn & scroll sidewalk obstacles + zooming street cars
	_obs_spawn_timer -= delta
	if _obs_spawn_timer <= 0.0:
		_obs_spawn_timer = randf_range(0.75, 1.35)
		_spawn_obstacle()

	_car_spawn_timer -= delta
	if _car_spawn_timer <= 0.0:
		_car_spawn_timer = randf_range(0.95, 1.85)
		_spawn_street_car()

	for i in range(_obstacles.size() - 1, -1, -1):
		var ob := _obstacles[i]
		ob.position.z += RUN_SPEED * delta
		if absf(ob.position.z) < 0.45 and absf(ob.position.x - _mouse_x) < 0.48 and _mouse_y < 0.52 and _hit_invuln <= 0.0:
			_hit_invuln = 0.9
			_chef_dist -= 1.55
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("prop_crash", -2.0, 0.95)
			if _chef_dist <= 0.78:
				_finish_lost("ENDING_4_NO_RETURN")
				return
		if ob.position.z > 8.0:
			ob.queue_free()
			_obstacles.remove_at(i)

	for j in range(_cars.size() - 1, -1, -1):
		var c := _cars[j]
		c.position.z += (RUN_SPEED + 15.0) * delta
		if c.position.z > 12.0:
			c.queue_free()
			_cars.remove_at(j)

	# 4. Update runner visuals & scripted Chef recovery
	_chef_dist = minf(_chef_dist + delta * 0.24, 3.25)
	if _mouse_sprite:
		_mouse_sprite.position = Vector3(_mouse_x, 0.34 + _mouse_y, 0.0)
		_mouse_sprite.frame_coords = Vector2i(int(_anim_t * 14.0) % 4, 4)
	if _chef_sprite:
		_chef_sprite.position = Vector3(lerpf(_chef_sprite.position.x, _mouse_x, delta * 5.0), 1.15, _chef_dist)
		_chef_sprite.frame_coords = Vector2i(int(_anim_t * 10.0) % 4, 4)
	if _cam:
		_cam.position.x = lerpf(_cam.position.x, _mouse_x * 0.55 + 0.25, delta * 6.0)

	# 5. Victory at end of street!
	if _elapsed >= RUN_DURATION:
		_ended = true
		_active = false
		chase_won.emit()


func _spawn_obstacle() -> void:
	var lane_xs := [-1.15, -0.05, 1.05]
	var ox: float = lane_xs[randi() % lane_xs.size()]
	var ob := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.68, 0.52, 0.56)
	ob.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.54, 0.34, 0.16) if (randi() % 2 == 0) else Color(0.28, 0.34, 0.38)
	ob.material_override = m
	ob.position = Vector3(ox, 0.26, -54.0)
	add_child(ob)
	_obstacles.append(ob)


func _spawn_street_car() -> void:
	var car := Node3D.new()
	car.position = Vector3(3.15, 0.55, -62.0)
	add_child(car)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.65, 1.05, 3.4)
	body.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.18, 0.22, 0.32)
	body.material_override = m
	car.add_child(body)
	var hl := OmniLight3D.new()
	hl.position = Vector3(0.0, 0.0, 1.9)
	hl.light_color = Color(1.0, 0.94, 0.72)
	hl.light_energy = 4.5
	hl.omni_range = 8.0
	car.add_child(hl)
	_cars.append(car)


func _finish_lost(reason: String) -> void:
	_ended = true
	_active = false
	chase_lost.emit(reason)
