extends "res://scripts/interactables/InteractableBase.gd"
## ============================================================================
## RogueVacuumProp — Route 3 to Bust Back Door (Battery from Safe -> Ram Door!)
## ============================================================================
## - Parked realistically UNDER Storage Shelf 2 at (9.8, 0.0, -11.90).
## - Mouse brings the Robot Battery from the MNG Office Safe and presses [E].
## - Robot powers up with crazy red/green strobe -> zooms out through Storage
##   Door -> down East Kitchen -> through Open Hallway Arch -> SMASHES Back Door!
## ============================================================================

signal back_door_busted(method: String)

const WAYPOINTS: Array[Vector3] = [
	Vector3(9.8, 0.0, -10.8),
	Vector3(12.0, 0.0, -6.5),
	Vector3(13.2, 0.0, 3.5),
	Vector3(13.2, 0.0, 4.75),
	Vector3(15.55, 0.0, 4.75),
]

var _origin_pos: Vector3 = Vector3(9.8, 0.0, -11.90)
var _active: bool = false
var _finished: bool = false
var _wp_idx: int = 0
var _strobe_t: float = 0.0
var _led_mat: StandardMaterial3D = null
var _puzzle_ref: Node = null


func bind_puzzle_system(puzzle: Node) -> void:
	_puzzle_ref = puzzle


func _ready() -> void:
	interact_radius = 1.05
	max_height_diff = 0.65
	tiny_prompt_text = "[Needs Battery]"
	tiny_prompt_offset = Vector3(0.0, 0.36, 0.0)
	super._ready()
	add_to_group("rogue_vacuums")
	_origin_pos = position
	_build_robot_mesh()


func _build_robot_mesh() -> void:
	var mat_body := _make_mat(Color(0.22, 0.24, 0.28), 0.35, 0.55)
	var mat_bumper := _make_mat(Color(0.12, 0.13, 0.16), 0.55, 0.30)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.95, 0.18, 0.15)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.95, 0.18, 0.15)
	_led_mat.emission_energy_multiplier = 1.4

	var disc := MeshInstance3D.new()
	var dcyl := CylinderMesh.new()
	dcyl.top_radius = 0.22
	dcyl.bottom_radius = 0.23
	dcyl.height = 0.10
	dcyl.radial_segments = 14
	disc.mesh = dcyl
	disc.position = Vector3(0.0, 0.055, 0.0)
	disc.material_override = mat_body
	add_child(disc)

	var ring := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.24
	rcyl.bottom_radius = 0.24
	rcyl.height = 0.04
	rcyl.radial_segments = 14
	ring.mesh = rcyl
	ring.position = Vector3(0.0, 0.04, 0.0)
	ring.material_override = mat_bumper
	add_child(ring)

	var led := MeshInstance3D.new()
	var lsph := SphereMesh.new()
	lsph.radius = 0.045
	lsph.height = 0.09
	led.mesh = lsph
	led.position = Vector3(0.0, 0.12, 0.0)
	led.material_override = _led_mat
	add_child(led)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _shared_outline_mat != null:
		m.next_pass = _shared_outline_mat
	return m


func _has_battery() -> bool:
	if _puzzle_ref != null and is_instance_valid(_puzzle_ref):
		return bool(_puzzle_ref.get("has_robot_battery"))
	return false


func _process(delta: float) -> void:
	if _finished:
		_is_mouse_near = false
		set_tiny_prompt_visible(false)
		return

	if _active:
		_is_mouse_near = false
		set_tiny_prompt_visible(false)
		_strobe_t += delta
		if _led_mat:
			var green_on := (int(_strobe_t * 14.0) % 2) == 0
			_led_mat.albedo_color = Color(0.20, 1.0, 0.35) if green_on else Color(1.0, 0.15, 0.15)
			_led_mat.emission = _led_mat.albedo_color
		_step_rampage(delta)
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
	var txt := "[E] Insert Battery!" if _has_battery() else "[Robot: Needs Battery]"
	set_tiny_prompt_visible(now_near, txt)


func _unhandled_input(event: InputEvent) -> void:
	if _active or _finished or not _is_mouse_near:
		return
	if event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		if _has_battery():
			_start_rampage()


func _start_rampage() -> void:
	_active = true
	_wp_idx = 0
	if _puzzle_ref != null and is_instance_valid(_puzzle_ref):
		_puzzle_ref.set("has_robot_battery", false)
		if _puzzle_ref.has_signal("inventory_item_consumed"):
			_puzzle_ref.emit_signal("inventory_item_consumed", "Pin Robot")
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_notification"):
		hud.call("show_notification", "🤖 Robot Hút Bụi chạy loạn!! Nó đang lao thẳng tới Cửa Sau!", 4.0)
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 22.0, 3.0, "robot_rampage")


func _step_rampage(delta: float) -> void:
	if _wp_idx >= WAYPOINTS.size():
		_finish_ram_back_door()
		return
	var target := WAYPOINTS[_wp_idx]
	var to_t := target - position
	to_t.y = 0.0
	var dist := to_t.length()
	var spd := 5.8
	if dist <= spd * delta + 0.12:
		position = target
		_wp_idx += 1
	else:
		position += to_t.normalized() * spd * delta
		rotation.y += delta * 9.0


func _finish_ram_back_door() -> void:
	_active = false
	_finished = true
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", global_position, 20.0, 3.0, 0.05, 0.82)
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 26.0, 3.8, "robot_smashed_back_door")
	if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.60)
	back_door_busted.emit("robot_ram")


func reset_robot() -> void:
	_active = false
	_finished = false
	_wp_idx = 0
	position = _origin_pos
	rotation = Vector3.ZERO
	if _led_mat:
		_led_mat.albedo_color = Color(0.95, 0.18, 0.15)
		_led_mat.emission = Color(0.95, 0.18, 0.15)
