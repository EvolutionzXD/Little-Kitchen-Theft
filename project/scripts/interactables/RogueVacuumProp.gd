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
var _rampage_elapsed: float = 0.0
var _strobe_t: float = 0.0
var _led_mat: StandardMaterial3D = null
var _visual_root: Node3D = null
var _target_chef: Node3D = null
var _puzzle_ref: Node = null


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
	_rampage_elapsed = 0.0
	_target_chef = chef
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 22.0, 3.0, "robot_rampage")
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", global_position, 16.0, 2.0, 0.05, 1.45)
	return true


var _seen_joke_played: bool = false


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
			var d_xz := get_mouse_dist_xz()
			var dy := absf(_mouse.global_position.y - global_position.y)
			if d_xz <= 1.85 and dy <= 0.85:
				_seen_joke_played = true
				var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
				if svs == null and is_inside_tree() and get_tree() != null and get_tree().root != null:
					svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
				if svs and svs.has_method("play_cue"):
					svs.call("play_cue", "robot_vacuum_first_seen", false)

	if _active:
		_rampage_elapsed += delta
		_strobe_t += delta
		if _led_mat:
			var red_on := (int(_strobe_t * 16.0) % 2) == 0
			_led_mat.albedo_color = Color(1.0, 0.15, 0.15) if red_on else Color(0.18, 0.95, 1.0)
			_led_mat.emission = _led_mat.albedo_color
		_step_chase_chef(delta)


func _step_chase_chef(delta: float) -> void:
	if _target_chef == null or not is_instance_valid(_target_chef):
		_finish_knockout_and_vanish()
		return
	var target := Vector3(_target_chef.global_position.x, 0.0, _target_chef.global_position.z)
	var to_t := target - Vector3(global_position.x, 0.0, global_position.z)
	var dist := to_t.length()
	var spd := 7.2
	if dist <= 1.15 or _rampage_elapsed >= 4.5:
		_finish_knockout_and_vanish()
	else:
		global_position += to_t.normalized() * spd * delta
		rotation.y += delta * 14.0


func _finish_knockout_and_vanish() -> void:
	_active = false
	_finished = true
	_wifi_armed = false
	if _target_chef != null and is_instance_valid(_target_chef) and _target_chef.has_method("knockout_by_wifi_robot"):
		_target_chef.call("knockout_by_wifi_robot", KNOCKOUT_DURATION_SEC)
	_spawn_vanish_puff(global_position)
	if _visual_root:
		_visual_root.visible = false
	visible = false

	# Play British subconscious voice cue: "Now is our chance!" / "Bây giờ là thời cơ của chúng ta!"
	if is_inside_tree() and get_tree() != null:
		var voice := get_tree().get_first_node_in_group("subconscious_voice")
		if voice and voice.has_method("play_cue"):
			voice.call("play_cue", "robot_chef_down", true)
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
