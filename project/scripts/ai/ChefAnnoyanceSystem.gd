extends Node
class_name ChefAnnoyanceSystem
## Tracks Chef's Annoyed Level using the team's weighted formula:
## raw = detection_count * 1.0 + total_chase_seconds * 0.01 + food_grams_stolen * 0.1 + play_time_seconds * 0.0033
## level = floori(raw)

signal annoyance_level_changed(new_level: int, raw_value: float)

@export var weight_detection: float = 0.75
@export var weight_chase_per_sec: float = 0.01
@export var weight_food_per_gram: float = 0.0
@export var weight_playtime_per_sec: float = 0.0
@export var detection_cooldown_sec: float = 5.0
@export var passive_decay_per_sec: float = 0.04

var detection_count: int = 0
var total_chase_seconds: float = 0.0
var food_grams_stolen: float = 0.0
var play_time_seconds: float = 0.0
var incident_bonus: float = 0.0
var annoyance_raw: float = 0.0
var annoyance_level: int = 0

var _detection_cooldown: float = 0.0


func compute_raw(det_count: int, chase_sec: float, food_grams: float, play_sec: float) -> float:
	return clampf(
		float(maxi(det_count, 0)) * weight_detection
		+ maxf(chase_sec, 0.0) * weight_chase_per_sec
		+ maxf(food_grams, 0.0) * weight_food_per_gram
		+ maxf(play_sec, 0.0) * weight_playtime_per_sec
		+ maxf(incident_bonus, 0.0),
		0.0,
		10.0
	)


func add_annoyance(amount: float) -> void:
	if amount <= 0.0:
		return
	incident_bonus = clampf(incident_bonus + amount, 0.0, 10.0)
	recalculate(true)


func recalculate(emit_changes: bool = true) -> int:
	annoyance_raw = compute_raw(detection_count, total_chase_seconds, food_grams_stolen, play_time_seconds)
	var new_level := floori(annoyance_raw)
	if new_level != annoyance_level:
		var increased := new_level > annoyance_level
		annoyance_level = new_level
		if emit_changes and increased:
			annoyance_level_changed.emit(annoyance_level, annoyance_raw)
	return annoyance_level


func step_cooldown(delta: float) -> void:
	_detection_cooldown = maxf(_detection_cooldown - delta, 0.0)
	if incident_bonus > 0.0 and _detection_cooldown <= 0.0:
		incident_bonus = maxf(incident_bonus - passive_decay_per_sec * delta, 0.0)


func record_detection(force: bool = false) -> bool:
	if not force and _detection_cooldown > 0.0:
		return false
	detection_count += 1
	_detection_cooldown = detection_cooldown_sec
	recalculate(true)
	return true


func add_chase_time(delta: float) -> void:
	if delta <= 0.0:
		return
	total_chase_seconds += delta
	recalculate(true)


func sync_from_game_manager(gm: Node) -> void:
	if gm == null:
		return
	var g_val = gm.get("food_grams_stolen")
	if g_val != null:
		food_grams_stolen = maxf(float(g_val), 0.0)
	var t_val = gm.get("survival_time")
	if t_val != null:
		play_time_seconds = maxf(float(t_val), 0.0)
	recalculate(true)


func set_manual_inputs(det_count: int, chase_sec: float, food_grams: float, play_sec: float, emit_changes: bool = false) -> int:
	detection_count = maxi(det_count, 0)
	total_chase_seconds = maxf(chase_sec, 0.0)
	food_grams_stolen = maxf(food_grams, 0.0)
	play_time_seconds = maxf(play_sec, 0.0)
	return recalculate(emit_changes)


func reset() -> void:
	detection_count = 0
	total_chase_seconds = 0.0
	food_grams_stolen = 0.0
	play_time_seconds = 0.0
	incident_bonus = 0.0
	annoyance_raw = 0.0
	annoyance_level = 0
	_detection_cooldown = 0.0


func get_debug_snapshot() -> Dictionary:
	return {
		"level": annoyance_level,
		"raw": annoyance_raw,
		"detections": detection_count,
		"chase_seconds": total_chase_seconds,
		"food_grams": food_grams_stolen,
		"play_seconds": play_time_seconds,
	}
