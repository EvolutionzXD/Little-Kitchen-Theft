extends Node
## ============================================================================
## GameManager (Autoload) — Global Run State, Food Quota & Lifecycle Controller
## ============================================================================
## Responsibilities:
##   - Owns authoritative GameState (PLAYING, PAUSED, STRUGGLING, DEAD, ESCAPED) and tree pause.
##   - Tracks stolen food count, grams, carried weight, Royal Cheese stash, blackouts, and notes.
##   - Broadcasts lifecycle signals (struggle_started/updated/escaped, player_died, game_escaped, run_reset).
## ============================================================================

enum GameState {
	PLAYING,
	PAUSED,
	STRUGGLING,
	DEAD,
	ESCAPED,
}

signal state_changed(new_state: GameState)
signal food_collected(current_count: int, total_weight: float)
signal food_grams_changed(total_grams: float)
signal royal_cheese_stashed
signal game_escaped(ending_id: String, stats: Dictionary)
signal note_read(note_id: String)
signal memory_echo_collected(echo_id: String, total_count: int)
signal struggle_started(grab_count: int)
signal struggle_updated(progress: float, time_ratio: float)
signal struggle_escaped
signal player_died(reason: String)
signal run_reset

@export var good_ending_food_quota: int = 5
@export var required_food_for_good_ending: int = 5
@export var small_food_grams: float = 10.0
@export var high_shelf_food_grams: float = 20.0
@export var royal_cheese_grams: float = 30.0

var current_state: GameState = GameState.PLAYING
var food_count: int = 0
var food_grams_stolen: float = 0.0
var carried_weight: float = 0.0
var royal_cheese_secured: bool = false
var blackout_count: int = 0
var notes_read_count: int = 0
var read_note_ids: Array[String] = []
var memory_echoes_collected: int = 0
var collected_memory_ids: Array[String] = []
const REQUIRED_MEMORY_ECHOES: int = 4
var active_ending_id: String = ""
var first_death_hint_shown: bool = false
var death_count: int = 0
var grab_count_in_run: int = 0
var last_death_reason: String = ""
var survival_time: float = 0.0
var skip_main_menu_on_reload: bool = false
var _hit_stop_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if current_state == GameState.PLAYING or current_state == GameState.STRUGGLING:
		survival_time += delta


func set_state(new_state: GameState) -> void:
	var should_pause := (new_state == GameState.PAUSED or new_state == GameState.DEAD or new_state == GameState.ESCAPED)
	if get_tree():
		get_tree().paused = should_pause
	if current_state == new_state:
		return
	current_state = new_state
	var time_manager := get_node_or_null("/root/TimeManager")
	if time_manager:
		time_manager.set("is_running", new_state == GameState.PLAYING)
	if (new_state == GameState.DEAD or new_state == GameState.ESCAPED) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	state_changed.emit(current_state)


func add_food_grams(grams: float) -> void:
	var gained := maxf(grams, 0.0)
	if gained <= 0.0:
		return
	food_grams_stolen += gained
	food_grams_changed.emit(food_grams_stolen)


func add_food(weight: float = 1.0, amount: int = 1, grams: float = -1.0) -> void:
	var count_added := maxi(amount, 1)
	food_count += count_added
	carried_weight += maxf(weight, 0.0)
	var grams_added := grams if grams >= 0.0 else float(count_added) * small_food_grams
	add_food_grams(grams_added)
	food_collected.emit(food_count, carried_weight)


func secure_royal_cheese(_weight: float = 0.0, food_val: int = 3) -> void:
	if royal_cheese_secured:
		return
	royal_cheese_secured = true
	# Stashed safely near exit: award food count without carried movement penalty
	add_food(0.0, food_val, royal_cheese_grams)
	royal_cheese_stashed.emit()


func mark_note_read(note_id: String) -> void:
	if note_id.is_empty():
		return
	if not read_note_ids.has(note_id):
		read_note_ids.append(note_id)
		notes_read_count = read_note_ids.size()
	note_read.emit(note_id)


func collect_memory_echo(echo_id: String) -> int:
	if echo_id.is_empty():
		return memory_echoes_collected
	if not collected_memory_ids.has(echo_id):
		collected_memory_ids.append(echo_id)
		memory_echoes_collected = collected_memory_ids.size()
		memory_echo_collected.emit(echo_id, memory_echoes_collected)
	return memory_echoes_collected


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


func trigger_death(reason: String = "Bị Lão Đầu Bếp tóm gọn!") -> void:
	trigger_player_death(reason)


func trigger_player_death(reason: String = "Bị Lão Đầu Bếp tóm gọn!") -> void:
	if current_state == GameState.DEAD:
		return
	death_count += 1
	last_death_reason = reason
	set_state(GameState.DEAD)
	player_died.emit(reason)


func trigger_out_of_bounds_death(reason: String = "Bạn đã rơi ra ngoài bản đồ!") -> void:
	if current_state == GameState.DEAD or current_state == GameState.ESCAPED:
		return
	Engine.time_scale = 1.0
	_hit_stop_active = false
	trigger_player_death(reason)


func trigger_caught() -> void:
	start_struggle()


func trigger_escape(is_secret_exit: bool = false, incident_count: int = 0) -> String:
	var quota := maxi(good_ending_food_quota, required_food_for_good_ending)
	# Collecting all 4/4 Prologue Memory Echoes unlocks Ending 9: Secret Lore Ending!
	var is_secret_lore := memory_echoes_collected >= REQUIRED_MEMORY_ECHOES
	# East Back Door is the sole restaurant exit; Good Ending requires Royal Cheese + food quota (>= 5).
	var is_good := royal_cheese_secured and food_count >= quota
	if is_secret_lore:
		active_ending_id = "SECRET_LORE_ENDING"
	else:
		active_ending_id = "GOOD_ENDING" if is_good else "BAD_ENDING"
	set_state(GameState.ESCAPED)
	var stats := {
		"ending_id": active_ending_id,
		"is_secret_exit": is_secret_exit,
		"food_count": food_count,
		"good_ending_food_quota": quota,
		"royal_cheese_secured": royal_cheese_secured,
		"memory_echoes_collected": memory_echoes_collected,
		"blackout_count": blackout_count,
		"grab_count": grab_count_in_run,
		"incident_count": incident_count,
		"survival_time": survival_time,
		"notes_read_count": notes_read_count,
	}
	game_escaped.emit(active_ending_id, stats)
	return active_ending_id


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
	food_grams_stolen = 0.0
	carried_weight = 0.0
	royal_cheese_secured = false
	blackout_count = 0
	notes_read_count = 0
	read_note_ids.clear()
	memory_echoes_collected = 0
	collected_memory_ids.clear()
	active_ending_id = ""
	grab_count_in_run = 0
	last_death_reason = ""
	survival_time = 0.0
	var time_manager := get_node_or_null("/root/TimeManager")
	if time_manager and time_manager.has_method("reset_clock"):
		time_manager.reset_clock()
	set_state(GameState.PLAYING)
	run_reset.emit()
	if reload_scene and get_tree().current_scene != null:
		skip_main_menu_on_reload = true
		get_tree().reload_current_scene()
