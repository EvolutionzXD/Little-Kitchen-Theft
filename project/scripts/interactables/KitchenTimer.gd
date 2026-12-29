extends Node3D
class_name KitchenTimer
## Interactive tabletop timer triggered with [Q]: counts down 5.0s with ticking light/motion,
## then rings loudly for 3.0s on SoundEventBus to lure VirtualMouse and Chef away.

enum TimerState {
	IDLE,
	COUNTDOWN,
	RINGING,
	COOLDOWN,
	DISABLED_BY_CHEF,
}

signal prompt_requested(text: String, duration: float)
signal timer_started(timer: KitchenTimer)
signal timer_ringing(world_pos: Vector3)
signal timer_finished(timer: KitchenTimer)

@export var timer_name: String = "Đồng hồ hẹn giờ"
@export var timer_countdown: float = 5.0
@export var ring_duration: float = 3.0
@export var ring_noise_radius: float = 20.0
@export var ring_loudness: float = 3.0
@export var reuse_cooldown: float = 6.0
@export var interact_radius: float = 1.25
@export var ring_pulse_interval: float = 0.75

var current_state: TimerState = TimerState.IDLE
var time_remaining: float = 0.0

var _mouse: MouseController = null
var _visual_body: Node3D = null
var _dial_hand: Node3D = null
var _led_mat: StandardMaterial3D = null
var _beacon: OmniLight3D = null
var _ring_pulse_timer: float = 0.0
var _tick_accum: float = 0.0
var _showing_prompt: bool = false


func _ready() -> void:
	add_to_group("kitchen_timers")
	_build_visuals()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_timer):
		gm.run_reset.connect(reset_timer)


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func reset_timer() -> void:
	current_state = TimerState.IDLE
	time_remaining = 0.0
	_ring_pulse_timer = 0.0
	_tick_accum = 0.0
	_showing_prompt = false
	if _visual_body:
		_visual_body.position = Vector3.ZERO
	if _dial_hand:
		_dial_hand.rotation.z = 0.0
	_sync_led()


func disable_by_chef() -> void:
	current_state = TimerState.DISABLED_BY_CHEF
	time_remaining = 0.0
	_ring_pulse_timer = 0.0
	_tick_accum = 0.0
	if _visual_body:
		_visual_body.position = Vector3.ZERO
	_sync_led()


func is_disabled_by_chef() -> bool:
	return current_state == TimerState.DISABLED_BY_CHEF


func _build_visuals() -> void:
	_visual_body = Node3D.new()
	_visual_body.name = "TimerVisual"
	add_child(_visual_body)

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.90, 0.66, 0.20)
	brass_mat.metallic = 0.85
	brass_mat.roughness = 0.25

	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.92, 0.84, 0.64)
	face_mat.roughness = 0.45

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.16, 0.10, 0.05)
	dark_mat.roughness = 0.7

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.11
	bm.bottom_radius = 0.13
	bm.height = 0.18
	base.mesh = bm
	base.position = Vector3(0.0, 0.09, 0.0)
	base.material_override = brass_mat
	_visual_body.add_child(base)

	var face := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.085
	fm.bottom_radius = 0.085
	fm.height = 0.02
	face.mesh = fm
	face.position = Vector3(0.0, 0.10, 0.11)
	face.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	face.material_override = face_mat
	_visual_body.add_child(face)

	_dial_hand = Node3D.new()
	_dial_hand.position = Vector3(0.0, 0.10, 0.125)
	_visual_body.add_child(_dial_hand)

	var needle := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.014, 0.06, 0.01)
	needle.mesh = nm
	needle.position = Vector3(0.0, 0.025, 0.0)
	needle.material_override = dark_mat
	_dial_hand.add_child(needle)

	var led := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.032
	lm.height = 0.064
	led.mesh = lm
	led.position = Vector3(0.0, 0.21, 0.0)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.95, 0.75, 0.20)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.95, 0.68, 0.16)
	_led_mat.emission_energy_multiplier = 1.2
	led.material_override = _led_mat
	_visual_body.add_child(led)

	_beacon = OmniLight3D.new()
	_beacon.position = Vector3(0.0, 0.26, 0.0)
	_beacon.light_color = Color(1.0, 0.78, 0.28)
	_beacon.light_energy = 0.35
	_beacon.omni_range = 1.4
	_beacon.set_meta("keep_on_in_blackout", true)
	_visual_body.add_child(_beacon)


func _process(delta: float) -> void:
	step_timer(delta)

	if _mouse == null or not is_instance_valid(_mouse) or _mouse.is_caught or _mouse.is_struggling:
		_clear_prompt()
		return

	if bool(_mouse.get("is_dragging_heavy")) or float(_mouse.get("_drag_toggle_lock_timer")) > 0.0:
		_clear_prompt()
		return

	var dist := _mouse.global_position.distance_to(global_position)
	if dist <= interact_radius:
		var am_kt := get_node_or_null("/root/AudioManager")
		if current_state == TimerState.IDLE:
			_showing_prompt = true
			prompt_requested.emit(str(am_kt.call("tr_pair", "[Q] Hẹn giờ đánh lạc hướng (%.0fs)" % timer_countdown, "[Q] Set distraction timer (%.0fs)" % timer_countdown)) if (am_kt and am_kt.has_method("tr_pair")) else ("[Q] Hẹn giờ đánh lạc hướng (%.0fs)" % timer_countdown), 0.0)
			if Input.is_action_just_pressed("env_interact"):
				start_timer()
		elif current_state == TimerState.COUNTDOWN:
			_showing_prompt = true
			prompt_requested.emit(str(am_kt.call("tr_pair", "⏱ %s đang đếm ngược: %.1fs..." % [timer_name, time_remaining], "⏱ %s counting down: %.1fs..." % [timer_name, time_remaining])) if (am_kt and am_kt.has_method("tr_pair")) else ("⏱ %s đang đếm ngược: %.1fs..." % [timer_name, time_remaining]), 0.0)
		elif current_state == TimerState.RINGING:
			_showing_prompt = true
			prompt_requested.emit(str(am_kt.call("tr_pair", "🔔 %s ĐANG REO LỚN!" % timer_name, "🔔 %s IS RINGING LOUDLY!" % timer_name)) if (am_kt and am_kt.has_method("tr_pair")) else ("🔔 %s ĐANG REO LỚN!" % timer_name), 0.0)
		elif current_state == TimerState.DISABLED_BY_CHEF:
			_showing_prompt = true
			prompt_requested.emit(str(am_kt.call("tr_pair", "⚡ %s đã bị Đầu bếp rút điện!" % timer_name, "⚡ %s was unplugged by the Chef!" % timer_name)) if (am_kt and am_kt.has_method("tr_pair")) else ("⚡ %s đã bị Đầu bếp rút điện!" % timer_name), 0.0)
		else:
			_showing_prompt = true
			prompt_requested.emit(str(am_kt.call("tr_pair", "⏱ %s đang hồi lại (%.1fs)" % [timer_name, time_remaining], "⏱ %s cooling down (%.1fs)" % [timer_name, time_remaining])) if (am_kt and am_kt.has_method("tr_pair")) else ("⏱ %s đang hồi lại (%.1fs)" % [timer_name, time_remaining]), 0.0)
	else:
		_clear_prompt()


func _clear_prompt() -> void:
	if _showing_prompt:
		_showing_prompt = false
		prompt_requested.emit("", 0.0)


func start_timer() -> bool:
	if current_state != TimerState.IDLE:
		return false
	current_state = TimerState.COUNTDOWN
	time_remaining = maxf(timer_countdown, 0.1)
	_tick_accum = 0.0
	_sync_led()
	timer_started.emit(self)
	return true


func step_timer(delta: float) -> void:
	match current_state:
		TimerState.COUNTDOWN:
			time_remaining -= delta
			_tick_accum += delta
			if _dial_hand:
				_dial_hand.rotation.z = -time_remaining * 1.4
			# Faint tick sound for player awareness (low radius)
			if _tick_accum >= 1.0:
				_tick_accum -= 1.0
				var pulse := sin(time_remaining * 10.0) > 0.0
				if _beacon:
					_beacon.light_energy = 0.85 if pulse else 0.25
				var audio_mgr := get_node_or_null("/root/AudioManager")
				if audio_mgr and audio_mgr.has_method("play_sfx_3d"):
					audio_mgr.play_sfx_3d("timer_tick", global_position, 6.0, -6.0, 0.02)
			if time_remaining <= 0.0:
				_begin_ringing()
		TimerState.RINGING:
			time_remaining -= delta
			_ring_pulse_timer -= delta
			if _visual_body:
				_visual_body.position = Vector3(
					randf_range(-0.015, 0.015),
					absf(sin(time_remaining * 32.0)) * 0.025,
					randf_range(-0.015, 0.015)
				)
			if _ring_pulse_timer <= 0.0:
				_ring_pulse_timer = ring_pulse_interval
				_emit_ring_sound()
			if time_remaining <= 0.0:
				_finish_ringing()
		TimerState.COOLDOWN:
			time_remaining -= delta
			if time_remaining <= 0.0:
				current_state = TimerState.IDLE
				time_remaining = 0.0
				_sync_led()


func _begin_ringing() -> void:
	current_state = TimerState.RINGING
	time_remaining = maxf(ring_duration, 0.5)
	_ring_pulse_timer = ring_pulse_interval
	_sync_led()
	_emit_ring_sound()
	timer_ringing.emit(global_position)


func _emit_ring_sound() -> void:
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, ring_noise_radius, ring_loudness, "kitchen_timer")


func _finish_ringing() -> void:
	if _visual_body:
		_visual_body.position = Vector3.ZERO
	current_state = TimerState.COOLDOWN
	time_remaining = maxf(reuse_cooldown, 0.5)
	_sync_led()
	timer_finished.emit(self)


func _sync_led() -> void:
	if _led_mat == null:
		return
	match current_state:
		TimerState.IDLE:
			_led_mat.albedo_color = Color(0.95, 0.75, 0.20)
			_led_mat.emission = Color(0.95, 0.68, 0.16)
			_led_mat.emission_energy_multiplier = 1.2
			if _beacon:
				_beacon.light_energy = 0.35
				_beacon.light_color = Color(1.0, 0.78, 0.28)
		TimerState.COUNTDOWN:
			_led_mat.albedo_color = Color(1.0, 0.55, 0.12)
			_led_mat.emission = Color(1.0, 0.50, 0.10)
			_led_mat.emission_energy_multiplier = 2.4
			if _beacon:
				_beacon.light_energy = 0.75
				_beacon.light_color = Color(1.0, 0.55, 0.14)
		TimerState.RINGING:
			_led_mat.albedo_color = Color(1.0, 0.18, 0.15)
			_led_mat.emission = Color(1.0, 0.15, 0.12)
			_led_mat.emission_energy_multiplier = 3.5
			if _beacon:
				_beacon.light_energy = 1.25
				_beacon.light_color = Color(1.0, 0.25, 0.15)
		TimerState.COOLDOWN:
			_led_mat.albedo_color = Color(0.45, 0.45, 0.48)
			_led_mat.emission = Color(0.35, 0.35, 0.40)
			_led_mat.emission_energy_multiplier = 0.4
			if _beacon:
				_beacon.light_energy = 0.15
