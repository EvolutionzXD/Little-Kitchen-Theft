extends "res://scripts/interactables/InteractableBase.gd"
## ============================================================================
## RogueVacuumProp — Robot Hút Bụi Bằng WiFi (WiFi Overdrive Ambush!)
## ============================================================================
## - Parked under Storage Shelf 2 at (9.8, 0.0, -11.90). Requires NO battery/key!
## - Activation conditions (all 3 required):
##   1) Manager Office PC has been mashed/hacked by Mouse (`_wifi_armed == true`).
##   2) Power was cut (Blackout).
##   3) Chef walks into Storage to restore the Power Breaker -> WiFi reconnects!
## - Robot goes berserk, slams straight into Chef -> knocks Chef out for
##   3 minutes (180s), sparks/smokes & vanishes, and plays British voice cue
##   "robot_chef_down" ("Now is our chance!" / "Bây giờ là thời cơ của chúng ta!").
## ============================================================================

signal chef_knocked_out(duration_sec: float)

const KNOCKOUT_DURATION_SEC: float = 180.0

var _origin_pos: Vector3 = Vector3(9.8, 0.0, -11.90)
var _wifi_armed: bool = false
var _active: bool = false
var _finished: bool = false
var _rampage_phase: int = 0 # 1 = harass Chef, 2 = fair mouse pursuit if trapped on floor, 3 = cooldown shutdown
var _rampage_elapsed: float = 0.0
var _phase_elapsed: float = 0.0
var _cue_step: int = 0
var _ram_sfx_timer: float = 0.0
var _chef_downed: bool = false
var _strobe_t: float = 0.0
var _led_mat: StandardMaterial3D = null
var _visual_root: Node3D = null
var _target_chef: Node3D = null
var _puzzle_ref: Node = null


func is_active() -> bool:
	return _active


func bind_puzzle_system(puzzle: Node) -> void:
	_puzzle_ref = puzzle


func _ready() -> void:
	interact_radius = 1.05
	max_height_diff = 0.65
	tiny_prompt_text = ""
	tiny_prompt_offset = Vector3(0.0, 0.38, 0.0)
	super._ready()
	add_to_group("rogue_vacuums")
	_origin_pos = position
	_build_robot_mesh()


func _build_robot_mesh() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "WiFiVacuumVisual"
	add_child(_visual_root)

	var mat_body := _make_mat(Color(0.22, 0.24, 0.28), 0.35, 0.55)
	var mat_bumper := _make_mat(Color(0.12, 0.13, 0.16), 0.55, 0.30)
	var mat_ant := _make_mat(Color(0.75, 0.80, 0.88), 0.25, 0.85)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.22, 0.72, 1.0)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.18, 0.65, 1.0)
	_led_mat.emission_energy_multiplier = 1.6

	var disc := MeshInstance3D.new()
	var dcyl := CylinderMesh.new()
	dcyl.top_radius = 0.22
	dcyl.bottom_radius = 0.23
	dcyl.height = 0.10
	dcyl.radial_segments = 14
	disc.mesh = dcyl
	disc.position = Vector3(0.0, 0.055, 0.0)
	disc.material_override = mat_body
	_visual_root.add_child(disc)

	var ring := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.24
	rcyl.bottom_radius = 0.24
	rcyl.height = 0.04
	rcyl.radial_segments = 14
	ring.mesh = rcyl
	ring.position = Vector3(0.0, 0.04, 0.0)
	ring.material_override = mat_bumper
	_visual_root.add_child(ring)

	# WiFi antenna mast + glowing cyan/amber WiFi status bulb
	var mast := MeshInstance3D.new()
	var mcyl := CylinderMesh.new()
	mcyl.top_radius = 0.010
	mcyl.bottom_radius = 0.014
	mcyl.height = 0.14
	mast.mesh = mcyl
	mast.position = Vector3(0.0, 0.15, 0.0)
	mast.material_override = mat_ant
	_visual_root.add_child(mast)

	var led := MeshInstance3D.new()
	var lsph := SphereMesh.new()
	lsph.radius = 0.042
	lsph.height = 0.084
	led.mesh = lsph
	led.position = Vector3(0.0, 0.23, 0.0)
	led.material_override = _led_mat
	_visual_root.add_child(led)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _shared_outline_mat != null:
		m.next_pass = _shared_outline_mat
	return m


func arm_wifi_override() -> void:
	if _finished or _active:
		return
	_wifi_armed = true
	if _led_mat:
		_led_mat.albedo_color = Color(1.0, 0.65, 0.12)
		_led_mat.emission = Color(1.0, 0.55, 0.08)


func is_wifi_armed() -> bool:
	return _wifi_armed


func trigger_wifi_rampage(chef: Node3D) -> bool:
	if not _wifi_armed or _active or _finished:
		return false
	if chef == null or not is_instance_valid(chef):
		return false
	_active = true
	_wifi_armed = false
	_rampage_phase = 1
	_rampage_elapsed = 0.0
	_phase_elapsed = 0.0
	_cue_step = 0
	_ram_sfx_timer = 0.0
	_chef_downed = false
	_target_chef = chef
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 22.0, 3.0, "robot_rampage")
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", global_position, 16.0, 2.0, 0.05, 1.45)
	return true


var _seen_joke_played: bool = false


func _play_cue(cue_id: String, interrupt: bool = true) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var voice := get_node_or_null("/root/SubconsciousVoiceSystem")
	if voice == null:
		voice = get_tree().get_first_node_in_group("subconscious_voice")
	if voice == null and get_tree().root != null:
		voice = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
	if voice and voice.has_method("play_cue"):
		voice.call("play_cue", cue_id, interrupt)


func _is_mouse_trapped_on_storage_floor() -> bool:
	if _mouse == null or not is_instance_valid(_mouse):
		if is_inside_tree() and get_tree() != null:
			_mouse = get_tree().get_first_node_in_group("player") as MouseController
	if _mouse == null or not is_instance_valid(_mouse):
		return false
	var mp := _mouse.global_position
	var on_storage_floor := (mp.x >= 2.15 and mp.x <= 15.9 and mp.z >= -12.45 and mp.z <= -6.55 and mp.y < 0.85)
	if not on_storage_floor:
		return false
	if is_inside_tree() and get_tree() != null:
		for d in get_tree().get_nodes_in_group("room_doors"):
			if is_instance_valid(d) and d.name == "Door_Storage_Kitchen":
				if bool(d.get("is_open")) or bool(d.get("is_smashed")):
					return false
	return true


func _process(delta: float) -> void:
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	if _finished:
		return

	if not _seen_joke_played and not _active:
		if _mouse == null or not is_instance_valid(_mouse):
			if is_inside_tree() and get_tree() != null:
				_mouse = get_tree().get_first_node_in_group("player") as MouseController
		if _mouse != null and is_instance_valid(_mouse):
			# Only trigger when Mouse is actually INSIDE the Storage room (never through the North Alley wall Z = -12.65!)
			var mp := _mouse.global_position
			var in_storage := (mp.z > -12.50 and mp.x >= 2.0)
			if in_storage:
				var d_xz := get_mouse_dist_xz()
				var dy := absf(mp.y - global_position.y)
				if d_xz <= 1.85 and dy <= 0.85:
					_seen_joke_played = true
					_play_cue("robot_vacuum_first_seen", false)

	if _active:
		_rampage_elapsed += delta
		_strobe_t += delta
		if _led_mat:
			var red_on := (int(_strobe_t * 16.0) % 2) == 0
			_led_mat.albedo_color = Color(1.0, 0.15, 0.15) if red_on else Color(0.18, 0.95, 1.0)
			_led_mat.emission = _led_mat.albedo_color
		_step_chase_chef(delta)


func _step_chase_chef(delta: float) -> void:
	_phase_elapsed += delta
	_ram_sfx_timer -= delta

	# === PHASE 1: Continuously harass Chef BEFORE he can flip the breaker (~13.2s) ===
	if _rampage_phase == 1:
		var cue_schedule := [
			[0.05, "robot_chef_wtf"],
			[1.90, "robot_brrrr_spam"],
			[3.45, "robot_chef_scream"],
			[5.10, "robot_brrrr_spam"],
			[7.20, "robot_brrrr_spam"],
			[8.15, "robot_poor_guy"],
			[10.00, "robot_brrrr_spam"],
			[11.70, "robot_brrrr_spam"],
		]
		if _cue_step < cue_schedule.size() and _phase_elapsed >= float(cue_schedule[_cue_step][0]):
			_play_cue(str(cue_schedule[_cue_step][1]), true)
			_cue_step += 1

		if _target_chef != null and is_instance_valid(_target_chef):
			var orbit_ang := _phase_elapsed * 6.5
			var orbit_r := 0.55 + 0.35 * sin(_phase_elapsed * 9.0)
			var target := Vector3(_target_chef.global_position.x + cos(orbit_ang) * orbit_r, 0.0, _target_chef.global_position.z + sin(orbit_ang) * orbit_r)
			var to_t := target - Vector3(global_position.x, 0.0, global_position.z)
			if to_t.length() > 0.12:
				global_position += to_t.normalized() * minf(7.4 * delta, to_t.length())
			rotation.y += delta * 18.0
			if _target_chef is CharacterBody3D:
				(_target_chef as CharacterBody3D).velocity.x = cos(orbit_ang) * 1.4
				(_target_chef as CharacterBody3D).velocity.z = sin(orbit_ang) * 1.4
			if _ram_sfx_timer <= 0.0:
				_ram_sfx_timer = 0.65
				var am := get_node_or_null("/root/AudioManager")
				if am and am.has_method("play_sfx_3d"):
					am.play_sfx_3d("prop_crash", global_position, 14.0, -4.0, 0.06, randf_range(1.15, 1.45))

		if _phase_elapsed >= 13.2:
			if not _chef_downed and _target_chef != null and is_instance_valid(_target_chef) and _target_chef.has_method("knockout_by_wifi_robot"):
				_chef_downed = true
				_target_chef.call("knockout_by_wifi_robot", KNOCKOUT_DURATION_SEC)
			if _is_mouse_trapped_on_storage_floor():
				_rampage_phase = 2
				_phase_elapsed = 0.0
				_play_cue("robot_target_mouse", true)
			else:
				_enter_cooldown_shutdown()
		return

	# === PHASE 2: Fair 1.2s Telegraph + 5.0s Pursuit of Trapped Mouse -> Ending 7 if caught! ===
	if _rampage_phase == 2:
		if _led_mat:
			_led_mat.albedo_color = Color(1.0, 0.08, 0.08)
			_led_mat.emission = Color(1.0, 0.08, 0.08)
		rotation.y += delta * 20.0
		if _phase_elapsed < 1.2:
			return
		if _mouse == null or not is_instance_valid(_mouse):
			_enter_cooldown_shutdown()
			return
		var mp := _mouse.global_position
		var still_on_floor := (mp.x >= 2.15 and mp.x <= 15.9 and mp.z >= -12.45 and mp.z <= -6.55 and mp.y < 0.85)
		if not still_on_floor or _phase_elapsed >= 6.2:
			_enter_cooldown_shutdown()
			return
		var to_m := Vector3(mp.x - global_position.x, 0.0, mp.z - global_position.z)
		var d_m := to_m.length()
		if d_m > 0.05:
			global_position += to_m.normalized() * 3.85 * delta
		if d_m <= 0.65 and mp.y < 0.70:
			_active = false
			_finished = true
			var gm := get_node_or_null("/root/GameManager")
			if gm and gm.has_method("trigger_player_death"):
				gm.trigger_player_death("ENDING_7_ROBOT_UPRISING")
			return
		return

	# === PHASE 3: "System cooldown! Shutting down." -> Vanish & play "Now is our chance!" ===
	if _rampage_phase == 3:
		rotation.y += delta * maxf(8.0 - _phase_elapsed * 4.0, 0.0)
		if _phase_elapsed >= 2.4:
			_finish_knockout_and_vanish()


func _enter_cooldown_shutdown() -> void:
	_rampage_phase = 3
	_phase_elapsed = 0.0
	_play_cue("robot_cooldown_shutdown", true)


func _finish_knockout_and_vanish() -> void:
	_active = false
	_finished = true
	_wifi_armed = false
	_rampage_phase = 0
	if not _chef_downed and _target_chef != null and is_instance_valid(_target_chef) and _target_chef.has_method("knockout_by_wifi_robot"):
		_chef_downed = true
		_target_chef.call("knockout_by_wifi_robot", KNOCKOUT_DURATION_SEC)
	_spawn_vanish_puff(global_position)
	if _visual_root:
		_visual_root.visible = false
	visible = false

	_play_cue("robot_chef_down", true)
	chef_knocked_out.emit(KNOCKOUT_DURATION_SEC)


func _spawn_vanish_puff(world_pos: Vector3) -> void:
	var pnode := get_parent()
	if pnode == null or not is_inside_tree():
		return
	var puff := CPUParticles3D.new()
	puff.name = "WiFiRobotVanishSmoke"
	puff.position = world_pos + Vector3(0.0, 0.25, 0.0)
	puff.one_shot = true
	puff.explosiveness = 0.92
	puff.amount = 18
	puff.lifetime = 1.2
	puff.direction = Vector3(0.0, 1.0, 0.0)
	puff.spread = 65.0
	puff.initial_velocity_min = 1.5
	puff.initial_velocity_max = 4.2
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.72, 1.0, 0.80)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.78, 1.0)
	mat.emission_energy_multiplier = 1.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat
	puff.mesh = sm
	pnode.add_child(puff)
	puff.emitting = true
	var tw := puff.create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(puff.queue_free)


func reset_robot() -> void:
	_wifi_armed = false
	_active = false
	_finished = false
	_seen_joke_played = false
	_rampage_elapsed = 0.0
	_target_chef = null
	position = _origin_pos
	rotation = Vector3.ZERO
	visible = true
	if _visual_root:
		_visual_root.visible = true
	if _led_mat:
		_led_mat.albedo_color = Color(0.22, 0.72, 1.0)
		_led_mat.emission = Color(0.18, 0.65, 1.0)
