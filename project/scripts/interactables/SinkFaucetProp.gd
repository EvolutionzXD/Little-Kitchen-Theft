extends InteractableBase
class_name SinkFaucetProp
## ============================================================================
## SinkFaucetProp — Emergent Stealth Water Overflow (Kitchen & Restroom Sinks)
## ============================================================================
## - Mouse climbs onto the Kitchen or Restroom sink counter and presses [E]
##   to turn on the faucet -> water visibly pours & floods the floor puddle!
## - Emits "faucet_overflow" sound onto SoundEventBus to draw Chef's attention.
## - If Chef steps on the flooded floor puddle -> slips & stumbles (2.2s stun)!
## - Chef's vision-based cleanup routine notices the flooded puddle, walks into
##   Storage to grab the mop/broom, cleans the floor & shuts off the faucet!
## ============================================================================

signal faucet_overflow_started(world_pos: Vector3)
signal faucet_cleaned_by_chef

@export var sink_id: String = "kitchen_sink"
@export var puddle_offset: Vector3 = Vector3(0.0, -1.03, 1.15)
@export var slip_stun_duration: float = 2.2
@export var overflow_noise_radius: float = 12.5
@export var overflow_loudness: float = 2.6

var is_overflowing: bool = false
var chef_noticed: bool = false
var _puddle_scale: float = 0.0
var _stream_t: float = 0.0
var _slip_cooldown: float = 0.0
var _water_sound_tick: float = 0.0

var _stream_mesh: MeshInstance3D = null
var _puddle_mesh: MeshInstance3D = null
var _handle_mesh: MeshInstance3D = null
var _chef: ChefController = null


func _ready() -> void:
	interact_radius = 1.05
	max_height_diff = 0.55
	tiny_prompt_offset = Vector3(0.0, 0.36, 0.0)
	tiny_prompt_text = "[E] Mở vòi nước"
	super._ready()
	add_to_group("sink_faucets")
	_build_visuals()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_faucet):
		gm.run_reset.connect(reset_faucet)


func reset_faucet() -> void:
	is_overflowing = false
	chef_noticed = false
	_puddle_scale = 0.0
	_slip_cooldown = 0.0
	_water_sound_tick = 0.0
	_is_mouse_near = false
	if _stream_mesh:
		_stream_mesh.visible = false
	if _puddle_mesh:
		_puddle_mesh.visible = false
		_puddle_mesh.scale = Vector3(0.15, 1.0, 0.15)
	if _handle_mesh:
		_handle_mesh.rotation_degrees.z = 0.0
	set_tiny_prompt_visible(false)


func bind_chef(chef: ChefController) -> void:
	_chef = chef


func get_puddle_world_pos() -> Vector3:
	return global_position + puddle_offset


func _build_visuals() -> void:
	var brass_mat := make_ink_material(Color(0.84, 0.66, 0.26), 0.28, 0.82)

	# Curved faucet neck
	var base_cyl := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.028
	bcm.bottom_radius = 0.036
	bcm.height = 0.22
	base_cyl.mesh = bcm
	base_cyl.position = Vector3(0.0, 0.11, 0.0)
	base_cyl.material_override = brass_mat
	add_child(base_cyl)

	var spout := MeshInstance3D.new()
	var scm := BoxMesh.new()
	scm.size = Vector3(0.05, 0.045, 0.18)
	spout.mesh = scm
	spout.position = Vector3(0.0, 0.22, 0.07)
	spout.material_override = brass_mat
	add_child(spout)

	_handle_mesh = MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.12, 0.025, 0.025)
	_handle_mesh.mesh = hbm
	_handle_mesh.position = Vector3(0.07, 0.16, 0.0)
	_handle_mesh.material_override = make_ink_material(Color(0.75, 0.22, 0.18), 0.45, 0.2)
	add_child(_handle_mesh)

	# Pouring water stream
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.42, 0.76, 0.96, 0.72)
	water_mat.roughness = 0.10
	water_mat.metallic = 0.15
	water_mat.emission_enabled = true
	water_mat.emission = Color(0.20, 0.55, 0.85)
	water_mat.emission_energy_multiplier = 0.35
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_stream_mesh = MeshInstance3D.new()
	var stc := CylinderMesh.new()
	stc.top_radius = 0.022
	stc.bottom_radius = 0.036
	stc.height = 0.26
	_stream_mesh.mesh = stc
	_stream_mesh.position = Vector3(0.0, 0.09, 0.14)
	_stream_mesh.material_override = water_mat
	_stream_mesh.visible = false
	add_child(_stream_mesh)

	# Spreading glossy floor water puddle
	_puddle_mesh = MeshInstance3D.new()
	var pdm := CylinderMesh.new()
	pdm.top_radius = 1.05
	pdm.bottom_radius = 1.08
	pdm.height = 0.014
	pdm.radial_segments = 20
	_puddle_mesh.mesh = pdm
	_puddle_mesh.position = puddle_offset
	_puddle_mesh.material_override = water_mat
	_puddle_mesh.scale = Vector3(0.15, 1.0, 0.15)
	_puddle_mesh.visible = false
	add_child(_puddle_mesh)


func _process(delta: float) -> void:
	if _slip_cooldown > 0.0:
		_slip_cooldown = maxf(_slip_cooldown - delta, 0.0)

	if is_overflowing:
		_stream_t += delta
		_puddle_scale = move_toward(_puddle_scale, 1.0, delta * 0.45)
		if _puddle_mesh:
			_puddle_mesh.visible = true
			var s := maxf(_puddle_scale, 0.15)
			_puddle_mesh.scale = Vector3(s, 1.0, s)
		if _stream_mesh:
			_stream_mesh.visible = true
			var pulse := 0.90 + 0.14 * sin(_stream_t * 22.0)
			_stream_mesh.scale = Vector3(pulse, 1.0, pulse)

		# Periodic subtle running-water sound lure
		_water_sound_tick += delta
		if _water_sound_tick >= 4.2:
			_water_sound_tick = 0.0
			var bus := get_node_or_null("/root/SoundEventBus")
			if bus and bus.has_method("emit_sound"):
				bus.emit_sound(get_puddle_world_pos(), overflow_noise_radius * 0.85, overflow_loudness * 0.75, "faucet_overflow")

		_check_chef_slip()
		set_tiny_prompt_visible(false)
		_is_mouse_near = false
		return

	if _mouse == null or not is_instance_valid(_mouse):
		if is_inside_tree() and get_tree() != null:
			_mouse = get_tree().get_first_node_in_group("player") as MouseController
	if _mouse == null or not is_instance_valid(_mouse):
		return

	# Mouse must climb onto the sink counter (near faucet Y!) to reach the handle
	var in_rng := is_mouse_in_range() and _mouse.global_position.y >= global_position.y - 0.35
	var now_near := in_rng and InteractableBase.report_prompt_candidate(self, get_mouse_dist_xz())
	_is_mouse_near = now_near
	var am := get_node_or_null("/root/AudioManager")
	var prompt_txt: String = str(am.call("tr_pair", "[E] Mở vòi nước", "[E] Turn on faucet")) if (am and am.has_method("tr_pair")) else "[E] Mở vòi nước"
	set_tiny_prompt_visible(now_near, prompt_txt)


func _unhandled_input(event: InputEvent) -> void:
	if is_overflowing or not _is_mouse_near:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		turn_on_faucet()


func turn_on_faucet() -> bool:
	if is_overflowing:
		return false
	is_overflowing = true
	chef_noticed = false
	_puddle_scale = 0.25
	_water_sound_tick = 0.0
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	if _handle_mesh:
		_handle_mesh.rotation_degrees.z = -55.0
	if _stream_mesh:
		_stream_mesh.visible = true
	if _puddle_mesh:
		_puddle_mesh.visible = true

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_push", global_position, 14.0, -2.0, 0.05, 1.35)
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(get_puddle_world_pos(), overflow_noise_radius, overflow_loudness, "faucet_overflow")

	var hud := get_tree().get_first_node_in_group("hud") if (is_inside_tree() and get_tree() != null) else null
	if hud and hud.has_method("show_notification"):
		var msg: String = str(am.call("tr_pair",
			"💧 Vòi nước đang tràn ra sàn! Đầu bếp sẽ trượt ngã hoặc phải đi lấy chổi lau!",
			"💧 Sink overflowing onto the floor! The Chef will slip or fetch the mop!"
		)) if (am and am.has_method("tr_pair")) else "💧 Vòi nước đang tràn ra sàn!"
		hud.call("show_notification", msg, 3.8)

	faucet_overflow_started.emit(get_puddle_world_pos())
	return true


func _check_chef_slip() -> void:
	if _slip_cooldown > 0.0 or _puddle_scale < 0.55:
		return
	if _chef == null or not is_instance_valid(_chef):
		if is_inside_tree() and get_tree() != null:
			_chef = get_tree().get_first_node_in_group("chef") as ChefController
			if _chef == null and get_tree().root != null:
				_chef = get_tree().root.find_child("ChefAI", true, false) as ChefController
	if _chef == null or not is_instance_valid(_chef) or not _chef.ai_active:
		return
	if _chef.current_state in [ChefController.AIState.STUNNED, ChefController.AIState.HOLDING_PLAYER]:
		return
	# Don't slip if Chef is already actively mopping this exact faucet
	if str(_chef.get("_cleanup_type")) == "faucet_mop" and _chef.get("_cleanup_target_node") == self:
		return
	var ppos := get_puddle_world_pos()
	var dist := Vector2(_chef.global_position.x - ppos.x, _chef.global_position.z - ppos.z).length()
	if dist <= 1.05:
		_slip_cooldown = 7.5
		if _chef.has_method("trigger_banana_slip"):
			_chef.trigger_banana_slip(slip_stun_duration)


func clean_up_by_chef() -> void:
	reset_faucet()
	faucet_cleaned_by_chef.emit()
