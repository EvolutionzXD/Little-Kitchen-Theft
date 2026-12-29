extends Area3D
class_name Chewable
## Hold [Q] obstacle (wire mesh / rope) sealing the High Escape Vent.
## Emits periodic chewing noise onto SoundEventBus; once chewed through, unlocks the linked EscapeZone.

signal prompt_requested(text: String, duration: float)
signal chew_progress_changed(ratio: float)
signal chew_completed(chewable: Chewable)

@export var obstacle_name: String = "Dây lưới Ống Thông Gió"
@export var chew_duration: float = 3.5
@export var chew_noise_interval: float = 0.55
@export var chew_noise_radius: float = 7.5
@export var chew_loudness: float = 1.8
@export var interact_radius: float = 1.25

var is_chewed: bool = false
var chew_progress: float = 0.0
var linked_escape_zone: EscapeZone = null

var _mouse: MouseController = null
var _bars_visual: Node3D = null
var _noise_tick: float = 0.0
var _showing_prompt: bool = false


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	add_to_group("chewables")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(1.1, 0.85, 0.85)
		col.shape = box
		add_child(col)

	_build_visuals()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_chewable):
		gm.run_reset.connect(reset_chewable)


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func bind_escape_zone(ez: EscapeZone) -> void:
	linked_escape_zone = ez
	if ez != null:
		ez.set_unlocked(is_chewed)


func reset_chewable() -> void:
	is_chewed = false
	chew_progress = 0.0
	_noise_tick = 0.0
	_showing_prompt = false
	if _bars_visual:
		_bars_visual.visible = true
	if linked_escape_zone:
		linked_escape_zone.set_unlocked(false)
	chew_progress_changed.emit(0.0)


func _build_visuals() -> void:
	if get_node_or_null("VentMeshBars") != null:
		return
	_bars_visual = Node3D.new()
	_bars_visual.name = "VentMeshBars"
	add_child(_bars_visual)

	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.86, 0.68, 0.30)
	rope_mat.roughness = 0.72
	rope_mat.emission_enabled = true
	rope_mat.emission = Color(0.75, 0.52, 0.14)
	rope_mat.emission_energy_multiplier = 0.45

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.25, 0.22, 0.18)
	iron_mat.metallic = 0.75
	iron_mat.roughness = 0.4

	for bx in [-0.21, -0.07, 0.07, 0.21]:
		var bar := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.012
		bm.bottom_radius = 0.012
		bm.height = 0.44
		bar.mesh = bm
		bar.position = Vector3(bx, 0.0, 0.0)
		bar.material_override = iron_mat
		_bars_visual.add_child(bar)

	# Rope tie holding the grate shut (what the mouse chews!)
	var rope := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.52, 0.045, 0.045)
	rope.mesh = rm
	rope.position = Vector3(0.0, -0.04, 0.02)
	rope.material_override = rope_mat
	_bars_visual.add_child(rope)


func _process(delta: float) -> void:
	if is_chewed:
		_clear_prompt()
		return
	if _mouse == null or not is_instance_valid(_mouse) or _mouse.is_caught or _mouse.is_struggling:
		_clear_prompt()
		return
	if bool(_mouse.get("is_dragging_heavy")) or float(_mouse.get("_drag_toggle_lock_timer")) > 0.0 or CarryableItem.has_carried_item():
		_clear_prompt()
		return

	if _mouse.global_position.distance_to(global_position) <= interact_radius:
		if Input.is_action_pressed("env_interact"):
			advance_chew(delta)
		else:
			if chew_progress > 0.0:
				chew_progress = maxf(chew_progress - delta * 0.35, 0.0)
				chew_progress_changed.emit(chew_progress / maxf(chew_duration, 0.01))
			_showing_prompt = true
			var am_ch := get_node_or_null("/root/AudioManager")
			var pct := int(roundf((chew_progress / maxf(chew_duration, 0.01)) * 100.0))
			if pct > 0:
				prompt_requested.emit(str(am_ch.call("tr_pair", "[Giữ Q] Tiếp tục gặm %s (%d%%)" % [obstacle_name, pct], "[Hold Q] Continue chewing %s (%d%%)" % [obstacle_name, pct])) if (am_ch and am_ch.has_method("tr_pair")) else ("[Giữ Q] Tiếp tục gặm %s (%d%%)" % [obstacle_name, pct]), 0.0)
			else:
				prompt_requested.emit(str(am_ch.call("tr_pair", "[Giữ Q] Gặm %s (%.1fs)" % [obstacle_name, chew_duration], "[Hold Q] Chew %s (%.1fs)" % [obstacle_name, chew_duration])) if (am_ch and am_ch.has_method("tr_pair")) else ("[Giữ Q] Gặm %s (%.1fs)" % [obstacle_name, chew_duration]), 0.0)
	else:
		if chew_progress > 0.0:
			chew_progress = maxf(chew_progress - delta * 0.35, 0.0)
			chew_progress_changed.emit(chew_progress / maxf(chew_duration, 0.01))
		_clear_prompt()


func advance_chew(delta: float) -> bool:
	if is_chewed:
		return true
	chew_progress = minf(chew_progress + delta, chew_duration)
	var ratio := clampf(chew_progress / maxf(chew_duration, 0.01), 0.0, 1.0)
	chew_progress_changed.emit(ratio)
	_showing_prompt = true
	var am_ch2 := get_node_or_null("/root/AudioManager")
	var pct_now := int(roundf(ratio * 100.0))
	prompt_requested.emit(str(am_ch2.call("tr_pair", "[Giữ Q] Đang gặm %s... %d%%" % [obstacle_name, pct_now], "[Hold Q] Chewing %s... %d%%" % [obstacle_name, pct_now])) if (am_ch2 and am_ch2.has_method("tr_pair")) else ("[Giữ Q] Đang gặm %s... %d%%" % [obstacle_name, pct_now]), 0.0)

	_noise_tick += delta
	if _noise_tick >= chew_noise_interval:
		_noise_tick = 0.0
		var mask := 1.0
		if _mouse != null and _mouse.has_method("get_ambient_noise_mask_multiplier"):
			mask = _mouse.get_ambient_noise_mask_multiplier()
		var bus := get_node_or_null("/root/SoundEventBus")
		if bus and bus.has_method("emit_sound"):
			bus.emit_sound(global_position, chew_noise_radius * mask, chew_loudness * mask, "chew_vent")

	if chew_progress >= chew_duration:
		complete_chew()
		return true
	return false


func complete_chew() -> void:
	if is_chewed:
		return
	is_chewed = true
	chew_progress = chew_duration
	if _bars_visual:
		_bars_visual.visible = false
	if linked_escape_zone:
		linked_escape_zone.set_unlocked(true)
	chew_progress_changed.emit(0.0)
	_showing_prompt = false
	prompt_requested.emit("", 0.0)
	chew_completed.emit(self)


func _clear_prompt() -> void:
	if _showing_prompt:
		_showing_prompt = false
		prompt_requested.emit("", 0.0)
		chew_progress_changed.emit(0.0)
