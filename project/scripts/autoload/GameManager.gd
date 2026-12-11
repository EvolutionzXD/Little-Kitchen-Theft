extends Node
## Global game state, food quota tracking, struggle lifecycle, and run management.

enum GameState {
	PLAYING,
	PAUSED,
	STRUGGLING,
	DEAD,
	ESCAPED,
}

signal state_changed(new_state: GameState)
signal food_collected(current_count: int, total_weight: float)
signal struggle_started(grab_count: int)
signal struggle_updated(progress: float, time_ratio: float)
signal struggle_escaped
signal player_died(reason: String)
signal run_reset

@export var required_food_for_good_ending: int = 5

var current_state: GameState = GameState.PLAYING
var food_count: int = 0
var carried_weight: float = 0.0
var death_count: int = 0
var grab_count_in_run: int = 0
var last_death_reason: String = ""
var survival_time: float = 0.0
var _hit_stop_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if current_state == GameState.PLAYING or current_state == GameState.STRUGGLING:
		survival_time += delta


func set_state(new_state: GameState) -> void:
	if current_state == new_state:
		return
	current_state = new_state
	get_tree().paused = (new_state == GameState.PAUSED or new_state == GameState.DEAD)
	var time_manager := get_node_or_null("/root/TimeManager")
	if time_manager:
		time_manager.set("is_running", new_state == GameState.PLAYING)
	if new_state == GameState.DEAD and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	state_changed.emit(current_state)


func add_food(weight: float = 1.0, amount: int = 1) -> void:
	food_count += maxi(amount, 1)
	carried_weight += maxf(weight, 0.0)
	food_collected.emit(food_count, carried_weight)


func start_struggle() -> bool:
	if current_state != GameState.PLAYING:
		return false
	grab_count_in_run += 1
	set_state(GameState.STRUGGLING)
	struggle_started.emit(grab_count_in_run)
	return true


func notify_struggle_progress(progress: float, time_ratio: float) -> void:
	struggle_updated.emit(progress, time_ratio)


func finish_struggle_escaped() -> void:
	if current_state != GameState.STRUGGLING:
		return
	set_state(GameState.PLAYING)
	struggle_escaped.emit()


func trigger_player_death(reason: String = "Bị Lão Đầu Bếp tóm gọn!") -> void:
	if current_state == GameState.DEAD:
		return
	death_count += 1
	last_death_reason = reason
	set_state(GameState.DEAD)
	player_died.emit(reason)


func trigger_caught() -> void:
	start_struggle()


func trigger_escape(is_secret_exit: bool = false) -> String:
	set_state(GameState.ESCAPED)
	if is_secret_exit and food_count >= required_food_for_good_ending:
		return "GOOD_ENDING"
	return "BAD_ENDING"


func hit_stop(duration_sec: float = 0.06, slow_scale: float = 0.05) -> void:
	if _hit_stop_active or DisplayServer.get_name() == "headless":
		return
	_hit_stop_active = true
	Engine.time_scale = clampf(slow_scale, 0.01, 1.0)
	await get_tree().create_timer(duration_sec, true, false, true).timeout
	Engine.time_scale = 1.0
	_hit_stop_active = false


func reset_run(reload_scene: bool = true) -> void:
	Engine.time_scale = 1.0
	_hit_stop_active = false
	food_count = 0
	carried_weight = 0.0
	grab_count_in_run = 0
	last_death_reason = ""
	survival_time = 0.0
	var time_manager := get_node_or_null("/root/TimeManager")
	if time_manager and time_manager.has_method("reset_clock"):
		time_manager.reset_clock()
	set_state(GameState.PLAYING)
	run_reset.emit()
	if reload_scene and get_tree().current_scene != null:
		get_tree().reload_current_scene()
