extends Node
class_name ChefSuspicion
## Enemy-side suspicion meter (0-100%) driven by detection %, SoundEventBus loudness, and Chef vision.

signal suspicion_changed(suspicion: float, state_text: String)
signal mouse_detected
signal sound_heard(origin: Vector3, loudness: float, source_tag: String)
signal suspicion_incident_changed(count: int)

@export_group("Suspicion Tuning")
@export var max_suspicion_gain_rate: float = 26.0
@export var suspicion_decay_rate: float = 10.0
@export var decay_delay: float = 0.8
@export var stealth_safe_threshold: float = 10.0
@export var sound_burst_suspicion: float = 3.5
@export var suspicious_threshold: float = 30.0
@export var alert_threshold: float = 75.0
@export var incident_cooldown: float = 4.0

@export_group("Vision Tuning")
@export var max_vision_gain_rate: float = 55.0
@export var instant_detect_distance: float = 1.6
@export var vision_max_distance: float = 9.0
@export var high_exposure_vision_bonus: float = 1.6

@export_group("Optional Spatial Reference")
@export var chef_node: Node3D = null
@export var max_hearing_distance: float = 12.0

var suspicion: float = 0.0
var suspicion_state_text: String = "Bình tĩnh"
var suspicion_incident_count: int = 0
var is_player_in_sight: bool = false
var has_last_known_sound: bool = false
var last_known_sound_position: Vector3 = Vector3.ZERO
var has_last_known_player: bool = false
var last_known_player_position: Vector3 = Vector3.ZERO

var _mouse: MouseController = null
var _decay_delay_timer: float = 0.0
var _detected_emitted: bool = false
var _was_calm: bool = true
var _incident_cooldown_timer: float = 0.0


func _ready() -> void:
	var sound_bus := get_node_or_null("/root/SoundEventBus")
	if sound_bus and not sound_bus.sound_emitted.is_connected(_on_sound_emitted):
		sound_bus.sound_emitted.connect(_on_sound_emitted)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_all):
		gm.run_reset.connect(reset_all)


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse
	_update_state_and_emit(true)


func bind_chef(chef: Node3D) -> void:
	chef_node = chef


func reset_all() -> void:
	suspicion = 0.0
	suspicion_incident_count = 0
	is_player_in_sight = false
	_detected_emitted = false
	_was_calm = true
	_incident_cooldown_timer = 0.0
	_decay_delay_timer = 0.0
	clear_investigation_targets()
	suspicion_incident_changed.emit(suspicion_incident_count)
	_update_state_and_emit(true)


func reset_incidents() -> void:
	suspicion_incident_count = 0
	_was_calm = true
	_incident_cooldown_timer = 0.0
	suspicion_incident_changed.emit(suspicion_incident_count)


func set_incident_count(count: int) -> void:
	suspicion_incident_count = maxi(count, 0)
	_was_calm = suspicion < suspicious_threshold
	suspicion_incident_changed.emit(suspicion_incident_count)


func set_player_in_sight(in_sight: bool, player_pos: Vector3 = Vector3.ZERO) -> void:
	is_player_in_sight = in_sight
	if in_sight or player_pos != Vector3.ZERO:
		last_known_player_position = player_pos
		has_last_known_player = true


func notify_lost_sight(cooloff_suspicion: float = 85.0) -> void:
	is_player_in_sight = false
	_detected_emitted = false
	if suspicion > cooloff_suspicion:
		suspicion = cooloff_suspicion
		_decay_delay_timer = decay_delay
		_update_state_and_emit(false)


func cool_down_to_patrol() -> void:
	is_player_in_sight = false
	_detected_emitted = false
	_was_calm = true
	suspicion = minf(suspicion, maxf(suspicious_threshold - 10.0, 0.0))
	_update_state_and_emit(false)


func apply_vision_suspicion(delta: float, distance: float, exposure_multiplier: float = 1.0, player_pos: Vector3 = Vector3.ZERO) -> void:
	set_player_in_sight(true, player_pos)
	var prev := suspicion
	var prev_state := suspicion_state_text

	if distance <= instant_detect_distance:
		suspicion = 100.0
	else:
		var dist_factor := clampf(1.0 - (distance / maxf(vision_max_distance, 0.1)) * 0.65, 0.35, 1.0)
		var exp_factor := maxf(exposure_multiplier, 0.5)
		if exp_factor > 1.0:
			exp_factor *= high_exposure_vision_bonus
		suspicion = minf(suspicion + max_vision_gain_rate * dist_factor * exp_factor * delta, 100.0)

	_decay_delay_timer = decay_delay

	if suspicion >= 100.0 and not _detected_emitted:
		_detected_emitted = true
		mouse_detected.emit()

	_check_incident_increment()

	var new_state := _compute_state_text(suspicion)
	if not is_equal_approx(prev, suspicion) or new_state != prev_state:
		suspicion_state_text = new_state
		suspicion_changed.emit(suspicion, suspicion_state_text)


func has_investigation_target() -> bool:
	return has_last_known_player or has_last_known_sound


func get_investigation_target() -> Vector3:
	if has_last_known_player:
		return last_known_player_position
	return last_known_sound_position


func clear_investigation_targets() -> void:
	has_last_known_sound = false
	has_last_known_player = false


func _physics_process(delta: float) -> void:
	if _mouse == null:
		return
	step_suspicion(delta, _mouse.detection_percent)


func step_suspicion(delta: float, detection_percent: float) -> void:
	if _incident_cooldown_timer > 0.0:
		_incident_cooldown_timer = maxf(_incident_cooldown_timer - delta, 0.0)

	var prev := suspicion
	var prev_state := suspicion_state_text

	# Only raise suspicion from passive detection when:
	# 1) Chef actually SEES the mouse in his forward FOV (is_player_in_sight), OR
	# 2) Mouse is actively making LOUD noise (sprinting) close behind/near Chef (capped below 100% so he turns to investigate instead of telepathically seeing behind his head!)
	var close_loud_noise := false
	if not is_player_in_sight and _mouse != null and chef_node != null:
		var dist := chef_node.global_position.distance_to(_mouse.global_position)
		if _mouse.current_loudness >= 2.0 and dist <= 5.5:
			close_loud_noise = true

	if is_player_in_sight and detection_percent > stealth_safe_threshold:
		var denom := maxf(100.0 - stealth_safe_threshold, 1.0)
		var effective_ratio := clampf((detection_percent - stealth_safe_threshold) / denom, 0.0, 1.0)
		suspicion = minf(suspicion + effective_ratio * max_suspicion_gain_rate * delta, 100.0)
		_decay_delay_timer = decay_delay
	elif close_loud_noise and detection_percent > stealth_safe_threshold:
		var denom := maxf(100.0 - stealth_safe_threshold, 1.0)
		var effective_ratio := clampf((detection_percent - stealth_safe_threshold) / denom, 0.0, 1.0)
		suspicion = minf(suspicion + effective_ratio * max_suspicion_gain_rate * 0.55 * delta, 80.0)
		_decay_delay_timer = decay_delay
	elif not is_player_in_sight:
		if _decay_delay_timer > 0.0:
			_decay_delay_timer = maxf(_decay_delay_timer - delta, 0.0)
		elif suspicion > 0.0:
			suspicion = maxf(suspicion - suspicion_decay_rate * delta, 0.0)

	if is_player_in_sight and suspicion >= 100.0 and not _detected_emitted:
		_detected_emitted = true
		mouse_detected.emit()
	elif suspicion < alert_threshold:
		_detected_emitted = false

	_check_incident_increment()

	var new_state := _compute_state_text(suspicion)
	if not is_equal_approx(prev, suspicion) or new_state != prev_state:
		suspicion_state_text = new_state
		suspicion_changed.emit(suspicion, suspicion_state_text)


func _on_sound_emitted(origin: Vector3, radius: float, loudness: float, source_tag: String) -> void:
	if loudness <= 1.0:
		return

	var distance_factor := 1.0
	if chef_node != null:
		var dist := chef_node.global_position.distance_to(origin)
		var effective_range := maxf(radius, max_hearing_distance)
		if dist > effective_range:
			return
		distance_factor = clampf(1.0 - (dist / effective_range) * 0.6, 0.25, 1.0)

	var loud_ratio := clampf(loudness / 3.0, 0.0, 1.0)
	var burst := pow(loud_ratio, 2.0) * sound_burst_suspicion * distance_factor
	var prev := suspicion
	# Hearing a sound behind his back raises suspicion to investigate (cap at 85%), never instant telepathic sight-chase
	suspicion = minf(suspicion + burst, 85.0)
	_decay_delay_timer = decay_delay
	last_known_sound_position = origin
	has_last_known_sound = true
	sound_heard.emit(origin, loudness, source_tag)

	_check_incident_increment()

	if not is_equal_approx(prev, suspicion):
		_update_state_and_emit(false)


func _check_incident_increment() -> void:
	if suspicion < suspicious_threshold:
		_was_calm = true
	elif _was_calm and suspicion >= suspicious_threshold:
		_was_calm = false
		if _incident_cooldown_timer <= 0.0:
			suspicion_incident_count += 1
			_incident_cooldown_timer = incident_cooldown
			suspicion_incident_changed.emit(suspicion_incident_count)


func _compute_state_text(value: float) -> String:
	if value >= 100.0:
		return "Phát hiện chuột (!)"
	if value >= alert_threshold:
		return "Cảnh giác cao (?!)"
	if value >= suspicious_threshold:
		return "Nghi ngờ (?)"
	return "Bình tĩnh"


func _update_state_and_emit(force: bool) -> void:
	var new_state := _compute_state_text(suspicion)
	if force or new_state != suspicion_state_text:
		suspicion_state_text = new_state
	suspicion_changed.emit(suspicion, suspicion_state_text)
