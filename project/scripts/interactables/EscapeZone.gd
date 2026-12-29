extends Area3D
class_name EscapeZone
## Escape exit trigger ([Q]) for either the ground-floor Back Door (always open -> Bad/Good check)
## or the high-altitude Secret Escape Vent (unlocked via Chewable -> Good/True Ending with Royal Cheese & quota).

enum ExitType {
	BACK_DOOR_FLOOR,
	HIGH_VENT_SECRET,
}

signal prompt_requested(text: String, duration: float)
signal escaped_triggered(ending_id: String)

@export var exit_type: ExitType = ExitType.BACK_DOOR_FLOOR
@export var exit_name: String = "Khe cửa sau"
@export var interact_radius: float = 1.35
@export var is_unlocked: bool = true

var _mouse: MouseController = null
var _incident_provider: ChefSuspicion = null
var _showing_prompt: bool = false
var _initial_unlocked: bool = true


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	add_to_group("escape_zones")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(1.2, 1.0, 1.2)
		col.shape = box
		add_child(col)

	_initial_unlocked = is_unlocked
	_build_visuals()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_escape_zone):
		gm.run_reset.connect(reset_escape_zone)


func reset_escape_zone() -> void:
	is_unlocked = _initial_unlocked
	_clear_prompt()


func bind_targets(mouse: MouseController, suspicion: ChefSuspicion = null) -> void:
	_mouse = mouse
	_incident_provider = suspicion


func set_unlocked(unlocked: bool) -> void:
	is_unlocked = unlocked


func _build_visuals() -> void:
	if get_node_or_null("ExitMarkerLabel") != null:
		return
	var lbl := Label3D.new()
	lbl.name = "ExitMarkerLabel"
	lbl.text = "LỐI THOÁT" if exit_type == ExitType.BACK_DOOR_FLOOR else "ỐNG THÔNG GIÓ"
	lbl.position = Vector3(0.0, 0.44, 0.0)
	lbl.font_size = 18
	lbl.pixel_size = 0.0020
	lbl.outline_size = 4
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.45, 1.0, 0.55, 0.88) if exit_type == ExitType.BACK_DOOR_FLOOR else Color(0.55, 0.92, 1.0, 0.85)
	add_child(lbl)


func _process(_delta: float) -> void:
	if not is_unlocked:
		_clear_prompt()
		return
	if _mouse == null or not is_instance_valid(_mouse) or _mouse.is_caught or _mouse.is_struggling:
		_clear_prompt()
		return
	if bool(_mouse.get("is_dragging_heavy")) or float(_mouse.get("_drag_toggle_lock_timer")) > 0.0 or CarryableItem.has_carried_item():
		_clear_prompt()
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and int(gm.get("current_state")) != gm.GameState.PLAYING:
		_clear_prompt()
		return

	if _mouse.global_position.distance_to(global_position) <= interact_radius:
		_showing_prompt = true
		var am_ez := get_node_or_null("/root/AudioManager")
		if exit_type == ExitType.HIGH_VENT_SECRET:
			prompt_requested.emit(str(am_ez.call("tr_pair", "[Q] Thoát qua Ống Thông Gió trên cao", "[Q] Escape via High Vent")) if (am_ez and am_ez.has_method("tr_pair")) else "[Q] Thoát qua Ống Thông Gió trên cao", 0.0)
		else:
			prompt_requested.emit(str(am_ez.call("tr_pair", "[Q] Thoát qua Khe cửa sau", "[Q] Escape via Back Door")) if (am_ez and am_ez.has_method("tr_pair")) else "[Q] Thoát qua Khe cửa sau", 0.0)
		if Input.is_action_just_pressed("env_interact"):
			attempt_escape()
	else:
		_clear_prompt()


func attempt_escape() -> String:
	if not is_unlocked:
		return ""
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("trigger_escape"):
		return ""
	var incidents := _incident_provider.suspicion_incident_count if _incident_provider != null else 0
	var is_secret := (exit_type == ExitType.HIGH_VENT_SECRET)
	var ending_id: String = gm.trigger_escape(is_secret, incidents)
	_clear_prompt()
	escaped_triggered.emit(ending_id)
	return ending_id


func _clear_prompt() -> void:
	if _showing_prompt:
		_showing_prompt = false
		prompt_requested.emit("", 0.0)
