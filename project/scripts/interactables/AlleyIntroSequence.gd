extends Node3D
class_name AlleyIntroSequence
## ============================================================================
## AlleyIntroSequence — North Alley Empty Paint Can + Pebble Puzzle & Cutscenes
## ============================================================================
## 1) Dining Hall lights are OFF by default; ChefAI is INACTIVE while outside.
## 2) Empty Paint Can sits on the crate ledge (0/3 pebbles). Mouse grabs Pebbles
##    ("[E] Grab"), parkours to the Upper Shelf above the can, and drops them
##    ("[Q] Drop") into the open top. Absorbed pebbles weigh down the can.
## 3) Pushing the Paint Can ("[E] Push", single fixed forward direction, NO auto-push):
##    - IF NOT HEAVY ENOUGH (< 3 pebbles): can bounces off the Loose Vent, pebbles
##      scatter back onto the alley floor, and a SCRIPTED Cutscene Chef (NOT AI)
##      walks out of the Back Kitchen Stairs cursing "Lũ trẻ hư!", resets the can,
##      and returns inside. If Mouse did NOT hide -> Tutorial Lost Ending!
##    - IF HEAVY ENOUGH (>= 3 pebbles): SMASHES the Loose Vent with paint/dust
##      particles & flying slats! Mouse enters darkened Dining Hall -> Hide Cue ->
##      Indoor Vent-Repair Cutscene -> ChefAI activates & main game begins!
## ============================================================================

signal prompt_requested(text: String, duration: float)

const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")
const INSPECTABLE_PROP_SCRIPT := preload("res://scripts/interactables/InspectableProp.gd")
const CHEF_IDLE_TEX := preload("res://assets/sprites/chef_idle_8dir.png")
const CHEF_WALK_TEX := preload("res://assets/sprites/chef_walk_5dir.png")
const CHEF_BEND_TEX := preload("res://assets/sprites/chef_bend_8dir.png")
var _chef_angry_tex: Texture2D = null
var _chef_angry_5dir_tex: Texture2D = null
const REQUIRED_WEIGHT: float = 5.0
const MAX_CAN_ITEMS: int = 8
const CAN_SLOT_OFFSETS: Array[Vector3] = [
	Vector3(-0.048, -0.075,  0.032),
	Vector3( 0.052, -0.070, -0.028),
	Vector3(-0.012, -0.025, -0.045),
	Vector3( 0.044, -0.010,  0.040),
	Vector3(-0.038,  0.045,  0.008),
	Vector3( 0.032,  0.060, -0.026),
	Vector3(-0.010,  0.095,  0.028),
	Vector3( 0.018,  0.115, -0.012),
]

enum IntroPhase {
	OUTSIDE_LOCKED,        # ChefAI inactive; mouse fills Paint Can with Pebbles & presses [E] Push
	PAINT_CAN_FALLING,     # Paint Can drops down 65° steep ramp toward Vent!
	ALLEY_CHEF_RESET,      # Too light! Scripted Cutscene Chef walks out of stairs, scolds & resets can!
	VENT_BROKEN_RUSH,      # Heavy enough! Vent shattered — crawl into Dining Hall
	HIDE_NOW_COUNTDOWN,    # Mouse entered darkened Dining Hall — hide under glowing table!
	CHEF_CUTSCENE,         # Indoor cutscene: Chef turns lights ON, fixes vent, speaks, leaves & turns lights OFF
	SEALED_DONE,           # Vent sealed; street cars off; ChefAI ACTIVE; dynamic dining lights!
}

var phase: IntroPhase = IntroPhase.OUTSIDE_LOCKED
var _mouse: MouseController = null
var _chef: ChefController = null
var _subconscious_voice: Node = null

var _stood_on_barrel: bool = false
var _ever_stood_on_barrel: bool = false
var _jumped_from_barrel: bool = false
var _barrel_fail_count: int = 0
var _alley_idle_barrel_timer: float = 0.0
var _barrel_idle_hint_played: bool = false
var _first_pebble_praised: bool = false
var _tiny_can_roasted: bool = false
var _box_vent_roasted: bool = false

const FAIL_COUNT_CUES := {
	1: "parkour_barrel_fail",
	2: "parkour_fail_2",
	3: "parkour_fail_3",
	4: "parkour_fail_4",
	10: "parkour_fail_10",
	11: "parkour_fail_11",
	12: "parkour_fail_12",
}

var _crickets_player: AudioStreamPlayer = null
var _crickets_active: bool = true
var _sub_bar_swiped_up: bool = false
var _sub_bar_tween: Tween = null

var _vent_pos: Vector3 = Vector3(-2.0, 0.25, -12.65)
var _paint_can_start_pos: Vector3 = Vector3(-2.0, 1.45, -15.92)
var _hide_cue_pos: Vector3 = Vector3(-4.05, 0.85, -11.75)

var _loose_vent_root: Node3D = null
var _loose_vent_blocker: StaticBody3D = null
var _vent_inspect_prop: Node3D = null
var _sealed_vent_inspect_prop: Node3D = null
var _sealed_plate_root: Node3D = null
var _paint_can_root: Node3D = null
var _paint_can_collider: StaticBody3D = null
var _paint_can_prompt_lbl: Label3D = null
var _stored_items: Array[Node] = []
var _stored_weight: float = 0.0

var _alley_reset_count: int = 0
var _empty_fail_count: int = 0
var _consecutive_empty_fails: int = 0
var _empty_3_hint_played: bool = false
var _non_empty_fail_count: int = 0
var _last_fail_was_empty: bool = true

var _kitchen_banter_timer: float = 420.0
var _kitchen_banter_bag: Array[String] = []

# Storage 15s sarcastic hint, Act 1 5-min Janitor encouragement, 1st-time Kitchen crouch hint, & Chef<->Boss phone call eavesdrop
var _storage_wait_timer: float = 0.0
var _storage_hint_played: bool = false
var _janitor_stay_timer: float = 0.0
var _janitor_5min_played: bool = false
var _kitchen_entered_once: bool = false
var _phone_call_delay_timer: float = -1.0
var _phone_call_active: bool = false
var _phone_call_idx: int = 0
var _phone_call_line_timer: float = 0.0
var _phone_call_lines: Array = []

var _alley_cutscene_chef: Sprite3D = null
var _alley_chef_anger_lbl: Label3D = null
var _alley_hide_zone_beacon: Node3D = null
var _hide_beacon_root: Node3D = null
var _cutscene_ui: CanvasLayer = null
var _cutscene_sub_bar: Control = null
var _cutscene_speaker_lbl: Label = null
var _cutscene_sub_lbl: Label = null
var _panic_overlay_rect: ColorRect = null
var _panic_shader_mat: ShaderMaterial = null
var _panic_intensity: float = 0.0
var _door_slammed_in_cutscene: bool = false

var _can_anim_t: float = 0.0
var _can_in_range: bool = false
var _can_drop_in_range: bool = false
var _debris_items: Array[Dictionary] = []

# Cutscene state
var _alley_reset_t: float = 0.0
var _alley_reset_step: int = 0
var _alley_door_alert_fired: bool = false
var _tutorial_lost_triggered: bool = false
var _indoor_caught_triggered: bool = false
var _hide_countdown: float = 0.0
var _cutscene_t: float = 0.0
var _cutscene_step: int = 0
var _dining_lights_on: bool = false

# Passing cars along East Night Street (X = +21.4 / +24.2, driving along Z)
var _street_cars_root: Node3D = null
var _active_car: Node3D = null
var _car_spawn_timer: float = 1.4
var _car_dir: float = 1.0
var _car_speed: float = 12.5

var _rumble_timer: float = 0.0
var _outline_mat: ShaderMaterial = null


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse
	if _vent_inspect_prop and _vent_inspect_prop.has_method("bind_mouse"):
		_vent_inspect_prop.call("bind_mouse", _mouse)
	if _sealed_vent_inspect_prop and _sealed_vent_inspect_prop.has_method("bind_mouse"):
		_sealed_vent_inspect_prop.call("bind_mouse", _mouse)


func bind_chef(chef: ChefController) -> void:
	_chef = chef
	if _chef and phase != IntroPhase.SEALED_DONE:
		_chef.set_ai_active(false)


func bind_subconscious_voice(voice_sys: Node) -> void:
	_subconscious_voice = voice_sys
	if _vent_inspect_prop and _vent_inspect_prop.has_method("bind_voice_system"):
		_vent_inspect_prop.call("bind_voice_system", _subconscious_voice)
	if _sealed_vent_inspect_prop and _sealed_vent_inspect_prop.has_method("bind_voice_system"):
		_sealed_vent_inspect_prop.call("bind_voice_system", _subconscious_voice)


func _play_voice(cue_id: String, one_shot: bool = false) -> void:
	if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("play_cue"):
		_subconscious_voice.call("play_cue", cue_id, one_shot)


func _get_dialogue_text(cue_id: String, fallback: String) -> String:
	if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("get_line_text"):
		return str(_subconscious_voice.call("get_line_text", cue_id, fallback))
	return fallback


func reset_intro() -> void:
	phase = IntroPhase.OUTSIDE_LOCKED
	_stored_weight = 0.0
	_can_anim_t = 0.0
	_can_in_range = false
	_can_drop_in_range = false
	_rumble_timer = 0.0
	_alley_reset_t = 0.0
	_alley_reset_step = 0
	_alley_reset_count = 0
	_empty_fail_count = 0
	_non_empty_fail_count = 0
	_last_fail_was_empty = true
	_kitchen_banter_timer = randf_range(360.0, 600.0)
	_kitchen_banter_bag.clear()
	_storage_wait_timer = 0.0
	_storage_hint_played = false
	_kitchen_entered_once = false
	_phone_call_delay_timer = -1.0
	_phone_call_active = false
	_phone_call_idx = 0
	_phone_call_line_timer = 0.0
	_phone_call_lines.clear()
	_tutorial_lost_triggered = false
	_indoor_caught_triggered = false
	_door_slammed_in_cutscene = false
	_stood_on_barrel = false
	_ever_stood_on_barrel = false
	_jumped_from_barrel = false
	_barrel_fail_count = 0
	_alley_idle_barrel_timer = 0.0
	_barrel_idle_hint_played = false
	_first_pebble_praised = false
	_tiny_can_roasted = false
	_box_vent_roasted = false
	_sub_bar_swiped_up = false
	if _cutscene_sub_bar:
		_cutscene_sub_bar.offset_top = -155.0
		_cutscene_sub_bar.offset_bottom = -28.0
	_set_panic_intensity(0.0)
	_hide_countdown = 0.0
	_cutscene_t = 0.0
	_cutscene_step = 0
	if _vent_inspect_prop:
		_vent_inspect_prop.set("active_enabled", true)
	if _sealed_vent_inspect_prop:
		_sealed_vent_inspect_prop.set("active_enabled", false)
	_set_alley_crickets_active(true)
	for item in _stored_items:
		if is_instance_valid(item) and item.has_method("respawn_at_origin"):
			item.call("respawn_at_origin")
	_stored_items.clear()
	for item in _debris_items:
		var node: Node3D = item.get("node") as Node3D
		if node != null and is_instance_valid(node) and node != _paint_can_root:
			node.queue_free()
	_debris_items.clear()
	if _paint_can_root:
		_paint_can_root.position = _paint_can_start_pos
		_paint_can_root.rotation = Vector3.ZERO
	if _paint_can_collider:
		_paint_can_collider.collision_layer = 1
	if _paint_can_prompt_lbl:
		_paint_can_prompt_lbl.visible = false
	if _alley_cutscene_chef:
		_alley_cutscene_chef.visible = false
	if _alley_hide_zone_beacon:
		_alley_hide_zone_beacon.visible = false
	_set_alley_back_door_angle(0.0)
	if _loose_vent_root:
		_loose_vent_root.visible = true
	if _loose_vent_blocker:
		_loose_vent_blocker.collision_layer = 1
		_loose_vent_blocker.collision_mask = 1
	if _sealed_plate_root:
		_sealed_plate_root.visible = false
		var body := _sealed_plate_root.get_node_or_null("SealBody") as StaticBody3D
		if body:
			body.collision_layer = 0
	if _hide_beacon_root:
		_hide_beacon_root.visible = false
	if _cutscene_ui:
		_cutscene_ui.visible = false
	if _street_cars_root:
		_street_cars_root.visible = true
	_set_dining_hall_lights(false)
	if _chef and is_instance_valid(_chef):
		_chef.cutscene_anim_override = false
		_chef.set_ai_active(false)
		_chef.global_position = Vector3(5.5, 0.05, -4.2)


func _ready() -> void:
	add_to_group("alley_intro_sequence")
	if ResourceLoader.exists("res://assets/sprites/chef_angry_scold_5dir.png"):
		_chef_angry_5dir_tex = load("res://assets/sprites/chef_angry_scold_5dir.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/chef_angry_scold.png"):
		_chef_angry_tex = load("res://assets/sprites/chef_angry_scold.png") as Texture2D
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = INK_OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", Color(0.05, 0.03, 0.015, 1.0))
	_outline_mat.set_shader_parameter("outline_width", 0.016)

	_build_loose_vent()
	_build_compact_steep_ramp_and_paint_can()
	_build_alley_cutscene_chef()
	_build_alley_hide_zone_beacon()
	_build_sealed_plate()
	_build_hide_beacon()
	_build_cutscene_subtitle_ui()
	_build_street_car()
	_setup_alley_crickets_ambience()

	if _chef:
		_chef.set_ai_active(false)
	call_deferred("_set_dining_hall_lights", false)
	call_deferred("_set_janitor_closet_lights", false)


func try_receive_pebble(pebble: Node3D) -> bool:
	return try_receive_item(pebble)


func try_receive_item(item: Node3D, force_insert: bool = false) -> bool:
	if phase != IntroPhase.OUTSIDE_LOCKED or _paint_can_root == null or item == null:
		return false
	if _stored_items.size() >= MAX_CAN_ITEMS or _stored_items.has(item):
		return false
	# Check if ANY CarryableItem (Pebble OR Banana Peel!) dropped/fell into the open top of the Paint Can!
	var can_top := _paint_can_root.global_position + Vector3(0.0, 0.16, 0.0)
	var dist_xz := Vector2(item.global_position.x - can_top.x, item.global_position.z - can_top.z).length()
	var dy := item.global_position.y - can_top.y
	if force_insert or (dist_xz <= 0.68 and dy >= -0.25 and dy <= 0.90):
		var slot_idx := mini(_stored_items.size(), CAN_SLOT_OFFSETS.size() - 1)
		var slot_pos := CAN_SLOT_OFFSETS[slot_idx]
		var slot_rot := Vector3(randf_range(-0.22, 0.22), randf_range(0.0, TAU), randf_range(-0.22, 0.22))
		if item.has_method("place_in_container"):
			item.call("place_in_container", _paint_can_root, slot_pos, slot_rot)
		elif item.has_method("consume_item"):
			item.call("consume_item")
		_stored_items.append(item)
		var w := float(item.get("item_weight")) if item.get("item_weight") != null else 1.0
		_stored_weight += maxf(w, 0.05)
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_3d"):
			am.play_sfx_3d("breaker_clack", can_top, 10.0, -2.0, 0.04, 1.18 + float(_stored_items.size()) * 0.06)
		if not _first_pebble_praised and w >= 0.9:
			_first_pebble_praised = true
			_play_voice("pebble_first_in_can", true)
		return true
	return false


func on_pebble_dropped_on_ground(pos: Vector3) -> void:
	if phase != IntroPhase.OUTSIDE_LOCKED:
		return
	# Generous radius right next to the Loose Alley Vent (<= 1.35m)!
	var dist_xz := Vector2(pos.x - _vent_pos.x, pos.z - _vent_pos.z).length()
	if dist_xz <= 1.35 and pos.z < -12.55:
		_play_voice("pebble_near_vent", true)


func _eject_all_stored_items(origin_pos: Vector3, is_shatter: bool) -> void:
	for item in _stored_items:
		if not is_instance_valid(item):
			continue
		var launch_vel: Vector3
		if is_shatter:
			# Burst forward/outward when the Paint Can smashes the Vent!
			launch_vel = Vector3(randf_range(-2.6, 2.6), randf_range(2.2, 3.8), randf_range(-1.8, 2.6))
		else:
			# Bounce back onto the alley floor when Paint Can is too light!
			launch_vel = Vector3(randf_range(-2.4, 2.4), randf_range(2.4, 3.6), randf_range(-2.8, -1.2))
		if item.has_method("eject_from_container"):
			item.call("eject_from_container", origin_pos, launch_vel)
		elif item.has_method("scatter_to_alley_floor"):
			item.call("scatter_to_alley_floor", origin_pos, launch_vel)
	_stored_items.clear()
	_stored_weight = 0.0


func _process(delta: float) -> void:
	_update_passing_cars(delta)
	_update_flying_debris(delta)
	_update_subtitle_swipe_layout()
	if _hide_beacon_root and _hide_beacon_root.visible:
		_hide_beacon_root.position.y = _hide_cue_pos.y + sin(Time.get_ticks_msec() * 0.008) * 0.14

	if _mouse == null or not is_instance_valid(_mouse):
		return

	# Fail-safe: if mouse leaves the Janitor Closet into the main restaurant, wake ChefAI immediately!
	if phase != IntroPhase.SEALED_DONE and phase != IntroPhase.CHEF_CUTSCENE:
		var left_janitor_into_restaurant := _mouse.global_position.z > -11.5 and (_mouse.global_position.z > -9.1 or _mouse.global_position.x > 2.2)
		var bypassed_locked := phase == IntroPhase.OUTSIDE_LOCKED and _mouse.global_position.z > -11.2 and (_mouse.global_position.z > -9.1 or _mouse.global_position.x > 2.2)
		if left_janitor_into_restaurant or bypassed_locked:
			_seal_vent_physically()
			_finish_cutscene_and_start_game()
			return

	match phase:
		IntroPhase.OUTSIDE_LOCKED:
			_update_paint_can_prompt()
			_update_parkour_miss_hint()
			_update_barrel_idle_hint(delta)
			_check_tiny_can_near_vent()
		IntroPhase.PAINT_CAN_FALLING:
			_step_paint_can_fall(delta)
		IntroPhase.ALLEY_CHEF_RESET:
			_step_alley_chef_reset_cutscene(delta)
		IntroPhase.VENT_BROKEN_RUSH:
			_step_footstep_rumble(delta, 0.22)
			if _mouse.global_position.z > -11.9 and absf(_mouse.global_position.x) < 15.6:
				_enter_hide_now_phase()
		IntroPhase.HIDE_NOW_COUNTDOWN:
			_step_footstep_rumble(delta, 0.30)
			_hide_countdown += delta
			if _mouse.is_hidden_in_hide_zone() or _hide_countdown >= 5.5:
				_start_chef_vent_cutscene()
		IntroPhase.CHEF_CUTSCENE:
			_step_chef_vent_cutscene(delta)
		IntroPhase.SEALED_DONE:
			_update_dynamic_dining_lights()
			_step_kitchen_milestones(delta)
			_step_kitchen_banter(delta)


func _step_kitchen_milestones(delta: float) -> void:
	if _mouse == null or not is_instance_valid(_mouse):
		return
	var mp := _mouse.global_position
	var gm := get_node_or_null("/root/GameManager")
	if gm and int(gm.get("current_state")) != 0:
		return

	# 0. Act 1 ONLY: Staying in Janitor Closet for 5 minutes (300s) first time -> encouraging "You" cue!
	if not _janitor_5min_played:
		var in_janitor := mp.x >= -4.9 and mp.x <= 2.05 and mp.z >= -12.5 and mp.z <= -9.4
		if in_janitor:
			_janitor_stay_timer += delta
			if _janitor_stay_timer >= 300.0:
				_janitor_5min_played = true
				_play_voice("janitor_5min_encourage", false)

	# 1. 15s Sarcastic Storage Door Hint (Mouse inside Storage while Chef is NOT in Storage!)
	if not _storage_hint_played:
		var mouse_in_storage := mp.x >= 2.0 and mp.x <= 15.8 and mp.z >= -12.4 and mp.z <= -6.5
		var chef_in_storage := false
		if _chef and is_instance_valid(_chef):
			var cp := _chef.global_position
			chef_in_storage = cp.x >= 2.0 and cp.x <= 15.8 and cp.z >= -12.4 and cp.z <= -6.5
		if mouse_in_storage and not chef_in_storage:
			_storage_wait_timer += delta
			if _storage_wait_timer >= 15.0:
				_storage_hint_played = true
				_play_voice("storage_door_hint", true)
		else:
			_storage_wait_timer = maxf(_storage_wait_timer - delta * 0.5, 0.0)

	# 2. First-Time Main Kitchen Entry -> Auto-Unlock "You", play crouch hint, & queue Boss Phone Call!
	if not _kitchen_entered_once:
		var mouse_in_kitchen := mp.x >= 2.2 and mp.x <= 15.8 and mp.z >= -6.2 and mp.z <= 3.6
		if mouse_in_kitchen:
			_kitchen_entered_once = true
			if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("unlock_identity"):
				_subconscious_voice.call("unlock_identity")
			_play_voice("kitchen_crouch_hint", true)
			# Mid-game low-frequency Boss phone call (restroom mouse-hole hint after 95-145s in Kitchen!)
			_phone_call_delay_timer = randf_range(95.0, 145.0)

	# 3. Eavesdrop Chef <-> Boss Phone Call (ONLY when Chef is calm/patrolling, mid-game!)
	if _phone_call_delay_timer > 0.0:
		_phone_call_delay_timer -= delta
		if _phone_call_delay_timer <= 0.0:
			var chef_calm := _chef != null and is_instance_valid(_chef) and int(_chef.get("current_state")) == 0
			if chef_calm and randf() <= 0.65:
				_start_boss_phone_call()
			else:
				_phone_call_delay_timer = randf_range(22.0, 38.0)
	elif _phone_call_active:
		_step_boss_phone_call(delta)


func _start_boss_phone_call() -> void:
	_phone_call_lines.clear()
	if FileAccess.file_exists("res://data/dialogues.json"):
		var f := FileAccess.open("res://data/dialogues.json", FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				var cues: Dictionary = parsed.get("cues", {})
				if cues.has("chef_boss_phone_call"):
					_phone_call_lines = cues["chef_boss_phone_call"].get("lines", [])
	if _phone_call_lines.is_empty():
		return
	_phone_call_active = true
	_phone_call_idx = 0
	_phone_call_line_timer = 0.0
	_show_phone_call_line(0)


func _show_phone_call_line(idx: int) -> void:
	if idx < 0 or idx >= _phone_call_lines.size():
		_phone_call_active = false
		if _cutscene_ui:
			_cutscene_ui.visible = false
		return
	var entry: Dictionary = _phone_call_lines[idx]
	var speaker := str(entry.get("speaker", "Đầu bếp (Điện thoại)"))
	var txt := str(entry.get("text", ""))
	if _cutscene_ui:
		_cutscene_ui.visible = true
	if _cutscene_speaker_lbl:
		_cutscene_speaker_lbl.text = speaker
	if _cutscene_sub_lbl:
		_cutscene_sub_lbl.text = txt
	_phone_call_line_timer = float(entry.get("duration", 3.2))


func _step_boss_phone_call(delta: float) -> void:
	_phone_call_line_timer -= delta
	if _phone_call_line_timer <= 0.0:
		_phone_call_idx += 1
		_show_phone_call_line(_phone_call_idx)


func _step_kitchen_banter(delta: float) -> void:
	if _mouse == null or not is_instance_valid(_mouse) or _subconscious_voice == null or not is_instance_valid(_subconscious_voice):
		return
	# Strictly inside the restaurant interior (NOT outside in the alley)
	if _mouse.global_position.z <= -12.2:
		return
	# Never interrupt active chase/grab/struggle or paused/dead state
	var gm := get_node_or_null("/root/GameManager")
	if gm and int(gm.get("current_state")) != 0:
		return
	if _chef and is_instance_valid(_chef):
		if _chef.current_state in [ChefController.AIState.CHASE, ChefController.AIState.GRAB_ATTEMPT, ChefController.AIState.HIGH_GRAB_ATTEMPT, ChefController.AIState.HOLDING_PLAYER]:
			return
	_kitchen_banter_timer -= delta
	if _kitchen_banter_timer > 0.0:
		return
	# If Subconscious is currently speaking another line, wait briefly and try again
	if _subconscious_voice.has_method("is_playing_voice") and bool(_subconscious_voice.call("is_playing_voice")):
		_kitchen_banter_timer = 15.0
		return
	# Refill & shuffle 20-line bag so lines NEVER repeat until all 20 have been heard!
	if _kitchen_banter_bag.is_empty():
		for i in range(1, 21):
			_kitchen_banter_bag.append("kitchen_banter_%02d" % i)
		_kitchen_banter_bag.shuffle()
	var cue_id: String = _kitchen_banter_bag.pop_back()
	_play_voice(cue_id, false)
	# Rare cadence: 6 to 10 minutes between philosophical nonsense lines!
	_kitchen_banter_timer = randf_range(360.0, 600.0)


func _step_footstep_rumble(delta: float, _base_trauma: float, source_pos: Vector3 = Vector3(2.0, 0.0, -4.2)) -> void:
	_rumble_timer += delta
	if _rumble_timer >= 0.45:
		_rumble_timer = 0.0
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_3d"):
			am.play_sfx_3d("chef_footstep", source_pos, 14.0, -2.0, 0.1, randf_range(0.78, 0.92))
		# Distance-based screen shake: ZERO shake when far (>= 8.5m), stronger the closer Chef gets!
		if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
			var dist := source_pos.distance_to(_mouse.global_position)
			var max_shake_dist := 8.5
			if dist < max_shake_dist:
				var falloff := pow(1.0 - (dist / max_shake_dist), 1.8)
				var trauma := clampf(falloff * 0.55, 0.0, 0.55)
				if trauma > 0.015:
					_mouse.camera_rig.add_trauma(trauma)


func _set_alley_back_door_angle(deg: float) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var pivot := get_tree().get_first_node_in_group("alley_back_door_pivot") as Node3D
	if pivot and is_instance_valid(pivot):
		pivot.rotation_degrees.y = deg


func _update_paint_can_prompt() -> void:
	if _paint_can_root == null or _mouse == null:
		return
	var dist_xz := Vector2(_mouse.global_position.x - _paint_can_root.global_position.x, _mouse.global_position.z - _paint_can_root.global_position.z).length()
	var dy := _mouse.global_position.y - _paint_can_root.global_position.y
	var carried := CarryableItem.get_carried_item()
	var can_accept := (carried != null and _stored_items.size() < MAX_CAN_ITEMS)

	# 1. Carrying a Pebble/Item near the Paint Can (either on the upper exhaust shelf above OR beside the can on the crate ledge)
	var in_drop_rng := can_accept and ((dist_xz <= 1.25 and dy > 0.24 and dy <= 1.35) or (dist_xz <= 0.95 and dy >= -0.35 and dy <= 0.24))
	var am_p := get_node_or_null("/root/AudioManager")
	if in_drop_rng:
		var now_drop := InteractableBase.report_prompt_candidate(self, dist_xz)
		_can_drop_in_range = now_drop
		_can_in_range = false
		if _paint_can_prompt_lbl:
			var raw_drop: String = str(am_p.call("tr_pair", "[E] Bỏ vào", "[E] Drop in")) if (am_p and am_p.has_method("tr_pair")) else "[E] Bỏ vào"
			_paint_can_prompt_lbl.text = str(am_p.call("format_prompt_text", raw_drop)) if (am_p and am_p.has_method("format_prompt_text")) else raw_drop
			_paint_can_prompt_lbl.visible = now_drop
		return

	_can_drop_in_range = false
	# 2. Empty-handed beside the Paint Can on the crate ledge -> Push the Paint Can down the ramp!
	var in_rng := dist_xz <= 0.78 and dy >= -0.35 and dy <= 0.24
	var now_in_range := in_rng and InteractableBase.report_prompt_candidate(self, dist_xz)
	if _paint_can_prompt_lbl:
		var raw_push: String = str(am_p.call("tr_pair", "[E] Đẩy", "[E] Push")) if (am_p and am_p.has_method("tr_pair")) else "[E] Đẩy"
		_paint_can_prompt_lbl.text = str(am_p.call("format_prompt_text", raw_push)) if (am_p and am_p.has_method("format_prompt_text")) else raw_push
		_paint_can_prompt_lbl.visible = now_in_range
	_can_in_range = now_in_range


func _update_subtitle_swipe_layout() -> void:
	if _cutscene_sub_bar == null or not _cutscene_sub_bar.visible:
		return
	var voice_showing := false
	if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("is_subtitle_visible"):
		voice_showing = bool(_subconscious_voice.call("is_subtitle_visible"))
	if voice_showing == _sub_bar_swiped_up:
		return
	_sub_bar_swiped_up = voice_showing
	var target_top := -278.0 if voice_showing else -155.0
	var target_bot := -151.0 if voice_showing else -28.0
	if _sub_bar_tween and _sub_bar_tween.is_valid():
		_sub_bar_tween.kill()
	_sub_bar_tween = create_tween()
	_sub_bar_tween.set_parallel(true)
	_sub_bar_tween.set_trans(Tween.TRANS_CUBIC)
	_sub_bar_tween.set_ease(Tween.EASE_OUT)
	_sub_bar_tween.tween_property(_cutscene_sub_bar, "offset_top", target_top, 0.24)
	_sub_bar_tween.tween_property(_cutscene_sub_bar, "offset_bottom", target_bot, 0.24)


func _update_barrel_idle_hint(delta: float) -> void:
	if _barrel_idle_hint_played or _ever_stood_on_barrel or _barrel_fail_count > 0 or _mouse == null or not is_instance_valid(_mouse):
		return
	if not _mouse.is_physics_processing():
		return
	_alley_idle_barrel_timer += delta
	# After 2.5 minutes (150s) wandering in the alley without ever climbing the barrel -> playful hint!
	if _alley_idle_barrel_timer >= 150.0:
		_barrel_idle_hint_played = true
		_play_voice("alley_barrel_idle_hint", true)


func _update_parkour_miss_hint() -> void:
	if _barrel_fail_count >= 100 or _mouse == null or not is_instance_valid(_mouse):
		return
	var p := _mouse.global_position
	var on_floor := _mouse.is_on_floor()

	# Step 1: Detect standing on the Barrel (X: -10.35..-9.30, Z: -16.65..-15.40, Y >= 0.72)
	var on_barrel := on_floor and p.x >= -10.35 and p.x <= -9.25 and p.z >= -16.70 and p.z <= -15.35 and p.y >= 0.72
	if on_barrel:
		_stood_on_barrel = true
		_ever_stood_on_barrel = true
		_jumped_from_barrel = false
		return

	if not _stood_on_barrel:
		return

	# Step 2: Detect jumping from Barrel toward the first Window Sill platform (X: -8.6..-6.5)
	if not on_floor and p.x >= -9.55 and p.x <= -6.40 and p.z <= -15.10:
		_jumped_from_barrel = true
		return

	# Step 3: Mouse landed after attempting the jump!
	if _jumped_from_barrel and on_floor:
		_stood_on_barrel = false
		_jumped_from_barrel = false
		# Landed ON the Window Sill platform (NOT on ground!) -> SUCCESS!
		if p.y >= 1.50 and p.x >= -8.35 and p.x <= -6.65:
			if _barrel_fail_count == 0:
				_play_voice("parkour_barrel_success", true)
			elif _barrel_fail_count >= 1 and _barrel_fail_count < 100:
				_play_voice("parkour_win_after_fail", true)
			# Lock counter to 100 so it never overlaps or retriggers again!
			_barrel_fail_count = 100
		# Landed back ON THE ALLEY FLOOR -> FAIL!
		elif p.y < 0.30:
			_barrel_fail_count += 1
			if FAIL_COUNT_CUES.has(_barrel_fail_count):
				_play_voice(str(FAIL_COUNT_CUES[_barrel_fail_count]), true)


func _unhandled_input(event: InputEvent) -> void:
	if phase != IntroPhase.OUTSIDE_LOCKED:
		return
	if _can_drop_in_range:
		if event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
			var carried := CarryableItem.get_carried_item() as Node3D
			if carried != null and try_receive_item(carried, true):
				var vp := get_viewport()
				if vp:
					vp.set_input_as_handled()
				_can_drop_in_range = false
		return
	if not _can_in_range:
		return
	if event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		_trigger_paint_can_push()


func _trigger_paint_can_push() -> void:
	phase = IntroPhase.PAINT_CAN_FALLING
	_can_anim_t = 0.0
	_can_in_range = false
	_can_drop_in_range = false
	if _paint_can_collider:
		_paint_can_collider.collision_layer = 0
	if _paint_can_prompt_lbl:
		_paint_can_prompt_lbl.visible = false
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_push", _paint_can_start_pos, 5.5, -15.0, 0.04, 1.02)


func _step_paint_can_fall(delta: float) -> void:
	if _paint_can_root == null:
		return
	_can_anim_t += delta
	# Single fixed forward push direction -> tips off ledge -> slides down 65° steep ramp -> hits Vent!
	if _can_anim_t < 0.28:
		var u := _can_anim_t / 0.28
		var ease_u := u * u
		_paint_can_root.position = _paint_can_start_pos.lerp(Vector3(-2.0, 1.40, -15.72), ease_u)
		_paint_can_root.rotation_degrees = Vector3(ease_u * 65.0, 0.0, 0.0)
	elif _can_anim_t < 0.58:
		var u := (_can_anim_t - 0.28) / 0.30
		var accel := u * u
		_paint_can_root.position = Vector3(-2.0, lerpf(1.40, 0.18, accel), lerpf(-15.72, -15.16, accel))
		_paint_can_root.rotation_degrees = Vector3(65.0 + u * 210.0, 0.0, 0.0)
	elif _can_anim_t < 0.90:
		var u := (_can_anim_t - 0.58) / 0.32
		_paint_can_root.position = Vector3(-2.0, 0.18 + sin(u * PI) * 0.09, lerpf(-15.16, -12.78, u))
		_paint_can_root.rotation_degrees = Vector3(275.0 + u * 340.0, 0.0, 0.0)
	else:
		if _stored_weight >= REQUIRED_WEIGHT:
			_shatter_loose_vent()
		else:
			_fail_paint_can_too_light()


func _fail_paint_can_too_light() -> void:
	# Paint Can was NOT heavy enough! Clangs off vent, ALL items scatter out, Cutscene Chef walks out of stairs!
	phase = IntroPhase.ALLEY_CHEF_RESET
	_alley_reset_t = 0.0
	_alley_reset_step = 0
	_tutorial_lost_triggered = false
	_indoor_caught_triggered = false
	_last_fail_was_empty = _stored_items.is_empty()

	# Eject & scatter ALL real 3D items inside the Paint Can back onto the alley floor!
	_eject_all_stored_items(_vent_pos + Vector3(0.0, 0.25, -0.35), false)

	# Bounce Paint Can back slightly onto the alley floor
	if _paint_can_root:
		_paint_can_root.position = Vector3(-2.0, 0.16, -13.65)
		_paint_can_root.rotation_degrees = Vector3(88.0, 18.0, 0.0)

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", _vent_pos, 14.0, 2.0, 0.05, 0.72)
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.28)
	# Keep camera UNLOCKED for 1.0s so player clearly sees the Vent did NOT break!
	_alley_door_alert_fired = false
	if _cutscene_ui:
		_cutscene_ui.visible = true
	if _cutscene_sub_bar:
		_cutscene_sub_bar.visible = false


func _step_alley_chef_reset_cutscene(delta: float) -> void:
	# Pure scripted Cutscene Chef (NOT real ChefAI!):
	# 0.0 -> 1.0s: Unlocked 1.0s beat so player clearly sees Paint Can bounced & Vent did NOT break!
	# 1.0s: Back door SLAMS open, hide spotlight activates, camera locks 2.0s toward hide spot, voice cue plays!
	# 1.0 -> 9.0s: Generous 8.0s suspense wait (+1.5s extra) before Chef steps out!
	# 9.0 -> 12.2s: Steps out onto landing, walks DOWN stairs onto alley floor (lose check ONLY after t_seg >= 2.2!)
	# 12.2 -> 19.2s: Stands in alley CURSING for 7 full seconds (checks Tutorial Lost Ending)!
	# 19.2 -> 20.8s: Bends down & places Paint Can back upright on ledge!
	# 20.8 -> 24.0s: Walks back UP stairs into doorway & SLAMS door shut with heavy screen shake!
	_alley_reset_t += delta
	var door_pos := Vector3(-9.2, 1.12, -13.20)
	var stair_top := Vector3(-7.25, 1.10, -13.45)
	var stair_bot := Vector3(-5.85, 0.05, -13.85)
	var can_pickup_pos := Vector3(-2.4, 0.05, -14.35)

	# 0.0 -> 1.0s: Let player see Vent stayed intact before locking camera!
	if _alley_reset_t < 1.0:
		return

	# At 1.0s: SLAM back door wide open, illuminate safe hide spot, lock camera 2.0s toward it, play voice!
	if not _alley_door_alert_fired:
		_alley_door_alert_fired = true
		_set_alley_back_door_angle(-108.0)
		var am_open := get_node_or_null("/root/AudioManager")
		if am_open and am_open.has_method("play_sfx_3d"):
			am_open.play_sfx_3d("prop_crash", Vector3(-9.2, 2.0, -12.8), 18.0, 3.0, 0.05, 0.78)
		if _alley_hide_zone_beacon:
			_alley_hide_zone_beacon.visible = true
		_set_panic_intensity(0.45)
		if _mouse and _mouse.camera_rig:
			if _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.38)
			if _mouse.camera_rig.has_method("focus_toward_world_pos"):
				_mouse.camera_rig.call("focus_toward_world_pos", Vector3(-8.8, 0.35, -14.75), 2.0, -18.0, true)
		if _alley_reset_count == 0:
			_play_voice("hide_alley_first", true)
		else:
			_play_voice("hide_alley_now", false)

	# 1.0 -> 9.0s: Back door wide open, heavy footsteps approaching from inside kitchen
	if _alley_reset_t < 9.0:
		if _alley_reset_t > 6.5:
			_step_footstep_rumble(delta, 0.2, door_pos)
		return

	if _alley_cutscene_chef:
		_alley_cutscene_chef.visible = true

	# 9.0 -> 12.2s: Walk out onto landing -> DOWN the stairs -> into alley toward Paint Can
	if _alley_reset_t < 12.2:
		if _alley_reset_step < 1:
			_alley_reset_step = 1
			_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text("chef_alley_hear", "Hừ!! Tiếng gì loảng xoảng ngoài hẻm thế?!"))
		var t_seg := _alley_reset_t - 9.0
		var pos := door_pos
		if t_seg < 0.9:
			pos = door_pos.lerp(stair_top, t_seg / 0.9)
		elif t_seg < 1.9:
			pos = stair_top.lerp(stair_bot, (t_seg - 0.9) / 1.0)
		else:
			pos = stair_bot.lerp(can_pickup_pos, (t_seg - 1.9) / 1.3)
		if _alley_cutscene_chef:
			_alley_cutscene_chef.position = pos
			_update_alley_cutscene_chef_8dir(atan2(1.0, 0.0), true, false)
		_step_footstep_rumble(delta, 0.2, pos)
		# Only catch the mouse AFTER Chef has actually come down the stairs onto the alley floor!
		if t_seg >= 2.2 and not _tutorial_lost_triggered and _is_mouse_exposed_in_alley():
			_trigger_tutorial_lost_ending()
			return
	# 12.2 -> 19.2s (7 FULL SECONDS of furious scolding facing OUTWARD toward street so Mouse sees Chef's BACK!)
	elif _alley_reset_t < 19.2:
		_set_panic_intensity(0.55)
		if _alley_cutscene_chef:
			var angry_jitter := Vector3(sin(_alley_reset_t * 36.0) * 0.018, absf(sin(_alley_reset_t * 10.0)) * 0.055, 0.0) if _alley_reset_count < 3 else Vector3.ZERO
			_alley_cutscene_chef.position = can_pickup_pos + angry_jitter
			# Face outward toward the street (+X = PI * 0.5) so from the hide zone behind him you see his BACK!
			_update_alley_cutscene_chef_scold_8dir(PI * 0.5)
		if _alley_reset_count >= 3:
			if _alley_reset_step < 2:
				_alley_reset_step = 4
				_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text("chef_alley_scold_r4", "..."))
		else:
			var prefix := "chef_alley_scold_" if _alley_reset_count == 0 else ("chef_alley_scold_r2_" if _alley_reset_count == 1 else "chef_alley_scold_r3_")
			if _alley_reset_t < 14.6:
				if _alley_reset_step < 2:
					_alley_reset_step = 2
					_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text(prefix + "1", "Nữa hả!?!"))
			elif _alley_reset_t < 17.0:
				if _alley_reset_step < 3:
					_alley_reset_step = 3
					_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text(prefix + "2", "Mấy con quỷ nhỏ này, chỉ biết nghịch phá!!"))
			else:
				if _alley_reset_step < 4:
					_alley_reset_step = 4
					_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text(prefix + "3", "Nhanh mau vào bếp mới được..."))
		if not _tutorial_lost_triggered and _is_mouse_exposed_in_alley():
			_trigger_tutorial_lost_ending()
			return
	# 19.2 -> 20.8s: Bends down & places Paint Can back upright on ledge!
	elif _alley_reset_t < 20.8:
		if _alley_reset_step < 5:
			_alley_reset_step = 5
			if _paint_can_root:
				_paint_can_root.position = _paint_can_start_pos
				_paint_can_root.rotation = Vector3.ZERO
			if _paint_can_collider:
				_paint_can_collider.collision_layer = 1
			_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text("chef_alley_reset", "Dựng lại cái xô sơn lên kệ đã... Hừ!"))
		if _alley_cutscene_chef:
			_alley_cutscene_chef.position = can_pickup_pos
			_update_alley_cutscene_chef_8dir(PI, false, true)
		if not _tutorial_lost_triggered and _is_mouse_exposed_in_alley():
			_trigger_tutorial_lost_ending()
			return
	# 20.8 -> 24.0s: Walks back UP the stairs -> steps inside -> SLAMS door shut!
	elif _alley_reset_t < 24.0:
		var t_seg := _alley_reset_t - 20.8
		var pos := can_pickup_pos
		if t_seg < 1.3:
			pos = can_pickup_pos.lerp(stair_bot, t_seg / 1.3)
		elif t_seg < 2.3:
			pos = stair_bot.lerp(stair_top, (t_seg - 1.3) / 1.0)
		else:
			pos = stair_top.lerp(door_pos, (t_seg - 2.3) / 0.9)
		if _alley_cutscene_chef:
			_alley_cutscene_chef.position = pos
			_update_alley_cutscene_chef_8dir(atan2(-1.0, 0.0), true, false)
		_step_footstep_rumble(delta, 0.2, pos)
	else:
		if _alley_cutscene_chef:
			_alley_cutscene_chef.visible = false
		if _alley_hide_zone_beacon:
			_alley_hide_zone_beacon.visible = false
		_set_alley_back_door_angle(0.0)
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_3d"):
			am.play_sfx_3d("prop_crash", door_pos, 18.0, 3.5, 0.05, 0.72)
		if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
			_mouse.camera_rig.add_trauma(0.68)
		if _cutscene_ui:
			_cutscene_ui.visible = false
		_set_panic_intensity(0.0)
		phase = IntroPhase.OUTSIDE_LOCKED
		# Trigger post-reset Subconscious companion voice reactions!
		_alley_reset_count += 1
		if _last_fail_was_empty:
			_empty_fail_count += 1
			_consecutive_empty_fails += 1
			if _consecutive_empty_fails == 3 and not _empty_3_hint_played:
				_empty_3_hint_played = true
				_play_voice("alley_paint_can_empty_3", true)
			elif _alley_reset_count == 1 and _empty_fail_count == 1:
				_play_voice("bucket_fail_first_empty", true)
		else:
			_consecutive_empty_fails = 0
			_non_empty_fail_count += 1
			if _alley_reset_count == 1 and _non_empty_fail_count == 1:
				_play_voice("bucket_fail_first_partial", true)
			elif _non_empty_fail_count == 1:
				_play_voice("bucket_fail_partial_1", true)
			elif _non_empty_fail_count == 2:
				_play_voice("bucket_fail_partial_2", true)


func _is_mouse_exposed_in_alley() -> bool:
	if _mouse == null or not is_instance_valid(_mouse):
		return false
	# Keep the white light beacon at the original NW spot, but expand logical Safe Zone:
	# 1) Full NW corner including Stairs, Bright Hide Spot, AND all around/behind the NW Round Barrel (X: -10.65..-6.85, Z: -17.05..-13.95)
	# 2) Behind/tucked beside the Paint Can Crate & Big Green Dumpster along North Wall (X: -2.80..+1.90, Z: -17.05..-15.55)
	var p := _mouse.global_position
	var in_nw_safe := (p.x >= -10.65 and p.x <= -6.85 and p.z >= -17.05 and p.z <= -13.95 and p.y <= 1.65)
	var in_north_crate_cover := (p.x >= -2.80 and p.x <= 1.90 and p.z >= -17.05 and p.z <= -15.55 and p.y <= 0.65)
	return not (in_nw_safe or in_north_crate_cover)


func _trigger_tutorial_lost_ending() -> void:
	_tutorial_lost_triggered = true
	if _alley_hide_zone_beacon:
		_alley_hide_zone_beacon.visible = false
	if _cutscene_ui:
		_cutscene_ui.visible = false
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("trigger_player_death"):
		gm.trigger_player_death("ENDING_1_DREAM")


func _check_tiny_can_near_vent() -> void:
	if (_tiny_can_roasted and _box_vent_roasted) or not is_inside_tree() or get_tree() == null or get_tree().current_scene == null:
		return
	var props_root := get_tree().current_scene.find_child("PushableProps", true, false)
	if props_root == null:
		return
	for child in props_root.get_children():
		if not (child is PushableProp):
			continue
		var prop := child as PushableProp
		var dist_xz := Vector2(prop.global_position.x - _vent_pos.x, prop.global_position.z - _vent_pos.z).length()
		if dist_xz <= 1.25 and prop.global_position.z < -12.55:
			if prop.is_step_crate:
				if not _box_vent_roasted:
					_box_vent_roasted = true
					_play_voice("alley_box_vent_no_velocity", true)
					return
			elif not _tiny_can_roasted:
				_tiny_can_roasted = true
				_play_voice("tiny_can_near_vent", true)
				return


func _shatter_loose_vent() -> void:
	phase = IntroPhase.VENT_BROKEN_RUSH
	_rumble_timer = 0.0
	if _vent_inspect_prop:
		_vent_inspect_prop.set("active_enabled", false)
	if _loose_vent_root:
		_loose_vent_root.visible = false
	if _loose_vent_blocker:
		_loose_vent_blocker.collision_layer = 0
		_loose_vent_blocker.collision_mask = 0

	# Eject & scatter ALL real 3D items (pebbles + any banana peels!) out of the Paint Can on impact!
	_eject_all_stored_items(_vent_pos + Vector3(0.0, 0.28, -0.25), true)
	_spawn_impact_particles(_vent_pos + Vector3(0.0, 0.05, -0.15))
	_launch_vent_and_can_debris()

	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.58)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", _vent_pos, 16.0, 2.5, 0.05, 0.92)
	_play_voice("vent_shattered_success", true)


func _enter_hide_now_phase() -> void:
	phase = IntroPhase.HIDE_NOW_COUNTDOWN
	_hide_countdown = 0.0
	if _hide_beacon_root:
		_hide_beacon_root.visible = true
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("focus_toward_world_pos"):
		_mouse.camera_rig.call("focus_toward_world_pos", _hide_cue_pos, 2.0, -16.0, true)
	_play_voice("hide_janitor_now", false)


func _get_janitor_door() -> Node:
	if not is_inside_tree() or get_tree() == null or get_tree().current_scene == null:
		return null
	return get_tree().current_scene.find_child("Door_Janitor_Storage", true, false)


func _set_panic_intensity(val: float) -> void:
	_panic_intensity = clampf(val, 0.0, 1.0)
	if _panic_shader_mat:
		_panic_shader_mat.set_shader_parameter("panic_amount", _panic_intensity)
	if _panic_overlay_rect:
		_panic_overlay_rect.visible = _panic_intensity > 0.01


func _start_chef_vent_cutscene() -> void:
	phase = IntroPhase.CHEF_CUTSCENE
	_cutscene_t = 0.0
	_cutscene_step = 0
	_indoor_caught_triggered = false
	_door_slammed_in_cutscene = false
	if _hide_beacon_root:
		_hide_beacon_root.visible = false
	if _cutscene_ui:
		_cutscene_ui.visible = true

	# 0.0s: OPEN real Door_Janitor_Storage, turn ON Janitor lights, trigger Dark Panic Vignette GUI!
	var jdoor := _get_janitor_door()
	if jdoor and jdoor.has_method("force_open_door"):
		jdoor.call("force_open_door", true)
	_set_janitor_closet_lights(true)
	_set_panic_intensity(0.55)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("breaker_clack", Vector3(2.0, 1.4, -11.0), 14.0, 1.0, 0.05, 0.88)
	if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.24)
	if _chef and is_instance_valid(_chef):
		_chef.cutscene_anim_override = true
		_chef.global_position = Vector3(2.75, 0.05, -11.0)
		if _chef.billboard:
			_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(_vent_pos)
			_chef.billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
			_chef.billboard.set_posture_pose("NORMAL")
	_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text("chef_janitor_open", "...Hả? Tiếng gì vừa vang lên trong Kho Đồ Lau Nhà?!"))


func _step_chef_vent_cutscene(delta: float) -> void:
	_cutscene_t += delta
	var threshold_pos := Vector3(2.75, 0.05, -11.0)
	var inspect_pos := Vector3(-1.85, 0.05, -11.45)
	var exit_pos := Vector3(3.85, 0.05, -10.85)
	var final_kitchen_pos := Vector3(11.6, 0.05, -5.2)

	# Check if Mouse is exposed in Janitor Closet while Chef is inside (1.8s .. 7.4s)
	if _cutscene_t >= 1.8 and _cutscene_t < 7.4 and not _indoor_caught_triggered and _is_mouse_exposed_in_dining_cutscene():
		_indoor_caught_triggered = true
		_set_panic_intensity(0.0)
		if _cutscene_ui:
			_cutscene_ui.visible = false
		if _chef and is_instance_valid(_chef):
			_chef.cutscene_anim_override = false
		var gm := get_node_or_null("/root/GameManager")
		if gm and gm.has_method("trigger_player_death"):
			gm.trigger_player_death("💀 Bạn không kịp trốn vào gầm tủ Kho Đồ Lau Nhà khi Đầu Bếp vào kiểm tra ống thông gió!")
		return

	# 0.0s -> 1.4s: Door opened — Chef pauses ominously at doorway threshold (Panic GUI builds!)
	if _cutscene_t < 1.4:
		var u := _cutscene_t / 1.4
		_set_panic_intensity(lerpf(0.45, 0.72, u))
		if _chef and is_instance_valid(_chef):
			_chef.global_position = threshold_pos
			if _chef.billboard:
				_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(_vent_pos)
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
	# 1.4s -> 3.4s: Chef walks heavily INTO Janitor Closet — booming footsteps ("rầm rầm")!
	elif _cutscene_t < 3.4:
		var u := (_cutscene_t - 1.4) / 2.0
		var pos := threshold_pos.lerp(inspect_pos, u)
		_set_panic_intensity(lerpf(0.72, 0.88, u))
		if _chef and is_instance_valid(_chef):
			_chef.global_position = pos
			if _chef.billboard:
				_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(_vent_pos)
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.WALK)
		_step_footstep_rumble(delta, 0.36, pos)
	# 3.4s -> 4.8s: Chef pauses & scans around inside the closet (peak panic!)
	elif _cutscene_t < 4.8:
		_set_panic_intensity(0.92)
		if _cutscene_step < 1:
			_cutscene_step = 1
			_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text("chef_janitor_inspect", "Quái lạ... Cái lưới thông gió ngoài hẻm bung ra từ lúc nào thế này?!"))
		if _chef and is_instance_valid(_chef):
			_chef.global_position = inspect_pos
			if _chef.billboard:
				var look_ang := _chef.get_facing_to_position(_vent_pos) + sin((_cutscene_t - 3.4) * 3.0) * 0.55
				_chef.billboard.facing_angle_rad = look_ang
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
	# 4.8s -> 7.4s: Chef bends down, repairs & seals the Vent + grumbles dialogue!
	elif _cutscene_t < 7.4:
		_set_panic_intensity(0.76)
		if _cutscene_step < 2:
			_cutscene_step = 2
			_seal_vent_physically()
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_3d"):
				am.play_sfx_3d("breaker_clack", _vent_pos, 14.0, 2.5, 0.05, 0.76)
			if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.36)
			_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text("chef_janitor_repair", "Xem ra có kẻ nào đột nhập vào đây... Không thể để Sếp biết chuyện này được!"))
		if _chef and is_instance_valid(_chef):
			_chef.global_position = inspect_pos
			if _chef.billboard:
				_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(_vent_pos)
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.IDLE)
				_chef.billboard.set_posture_pose("HIDE_TELEGRAPH")
	# 7.4s -> 9.4s: Chef speaks closing line & walks OUT with heavy footsteps!
	elif _cutscene_t < 9.4:
		if _cutscene_step < 3:
			_cutscene_step = 3
			_set_cutscene_subtitle("ĐẦU BẾP", _get_dialogue_text("chef_janitor_leave", "Đóng kín lỗ rồi... Tắt đèn khóa chặt cửa kho lau nhà lại, quay về bếp thôi!"))
		var u := (_cutscene_t - 7.4) / 2.0
		var pos := inspect_pos.lerp(exit_pos, u)
		_set_panic_intensity(lerpf(0.72, 0.35, u))
		if _chef and is_instance_valid(_chef):
			_chef.global_position = pos
			if _chef.billboard:
				_chef.billboard.facing_angle_rad = _chef.get_facing_to_position(exit_pos)
				_chef.billboard.set_posture_pose("NORMAL")
				_chef.billboard.set_anim_state(ChefBillboard.AnimState.WALK)
		_step_footstep_rumble(delta, 0.30, pos)
	# 9.4s -> 10.2s: DOOR SLAMS SHUT -> Big screen jolt + lights OFF + Panic fades out!
	elif _cutscene_t < 10.2:
		if not _door_slammed_in_cutscene:
			_door_slammed_in_cutscene = true
			var jdoor := _get_janitor_door()
			if jdoor and jdoor.has_method("force_close_door"):
				jdoor.call("force_close_door", true)
			_set_janitor_closet_lights(false)
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_3d"):
				am.play_sfx_3d("prop_crash", Vector3(2.0, 1.4, -11.0), 18.0, 4.0, 0.04, 0.70)
			if _mouse and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.72)
			if _chef and is_instance_valid(_chef):
				_chef.global_position = final_kitchen_pos
			_set_cutscene_subtitle("", "")
		var u := (_cutscene_t - 9.4) / 0.8
		_set_panic_intensity(lerpf(0.35, 0.0, u))
	else:
		_set_panic_intensity(0.0)
		_finish_cutscene_and_start_game()


func _is_mouse_exposed_in_dining_cutscene() -> bool:
	if _mouse == null or not is_instance_valid(_mouse):
		return false
	if _mouse.is_hidden_in_hide_zone():
		return false
	var mp := _mouse.global_position
	# Inside Janitor Closet (X: -4.8..+2.0, Z: -12.5..-9.5) and NOT hidden in NW cabinet!
	return mp.x >= -4.85 and mp.x <= 2.05 and mp.z >= -12.55 and mp.z <= -9.45 and mp.y < 1.15


func _seal_vent_physically() -> void:
	if _sealed_plate_root:
		_sealed_plate_root.visible = true
		var body := _sealed_plate_root.get_node_or_null("SealBody") as StaticBody3D
		if body:
			body.collision_layer = 1
	if _sealed_vent_inspect_prop:
		_sealed_vent_inspect_prop.set("active_enabled", true)


func force_break_vent_from_monster() -> void:
	## Called by BasementCreatureVent during Ending 2 (Realistic Tentacles smash the Loose Vent!)
	if phase != IntroPhase.OUTSIDE_LOCKED and phase != IntroPhase.PAINT_CAN_FALLING:
		return
	phase = IntroPhase.VENT_BROKEN_RUSH
	if _loose_vent_root:
		_loose_vent_root.visible = false
	if _loose_vent_blocker:
		_loose_vent_blocker.collision_layer = 0
		_loose_vent_blocker.collision_mask = 0
	if _vent_inspect_prop:
		_vent_inspect_prop.set("active_enabled", false)
	if _hide_beacon_root:
		_hide_beacon_root.visible = true


func skip_to_janitor_closet_checkpoint() -> void:
	# CONTINUE button: spawn Mouse right inside Janitor Closet, seal vent, and wake ChefAI ACTIVE!
	if _loose_vent_root:
		_loose_vent_root.visible = false
	if _loose_vent_blocker:
		_loose_vent_blocker.collision_layer = 0
		_loose_vent_blocker.collision_mask = 0
	if _vent_inspect_prop:
		_vent_inspect_prop.set("active_enabled", false)
	if _hide_beacon_root:
		_hide_beacon_root.visible = false
	if _alley_hide_zone_beacon:
		_alley_hide_zone_beacon.visible = false
	if _alley_cutscene_chef:
		_alley_cutscene_chef.visible = false
	_set_panic_intensity(0.0)
	_seal_vent_physically()
	if _mouse and is_instance_valid(_mouse):
		if _mouse.has_method("teleport_safely"):
			_mouse.teleport_safely(Vector3(-1.4, 0.22, -11.0), -PI * 0.5)
		else:
			_mouse.global_position = Vector3(-1.4, 0.22, -11.0)
			_mouse.velocity = Vector3.ZERO
	if _chef and is_instance_valid(_chef):
		_chef.global_position = Vector3(6.2, 0.05, -4.4)
		_chef.velocity = Vector3.ZERO
		_chef.reset_physics_interpolation()
		if _chef.get("_suspicion") != null and _chef.get("_suspicion").has_method("reset_all"):
			_chef.get("_suspicion").call("reset_all")
	if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("unlock_identity"):
		_subconscious_voice.call("unlock_identity")
	_finish_cutscene_and_start_game()


func _finish_cutscene_and_start_game() -> void:
	phase = IntroPhase.SEALED_DONE
	MainMenu.save_janitor_checkpoint(true)
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		if get_tree().current_scene.has_method("notify_act1_started"):
			get_tree().current_scene.call("notify_act1_started")
		var act0 := get_tree().current_scene.get_node_or_null("Act0IntroSequence")
		if act0 and act0.has_method("show_standalone_act_banner"):
			act0.call("show_standalone_act_banner", "Act 1")
	if _cutscene_ui:
		_cutscene_ui.visible = false
	if _street_cars_root:
		_street_cars_root.visible = false
	_set_dining_hall_lights(false)
	_set_janitor_closet_lights(false)
	_set_alley_crickets_active(false)
	if _chef and is_instance_valid(_chef):
		_chef.cutscene_anim_override = false
		if _chef.billboard:
			_chef.billboard.set_posture_pose("NORMAL")
		_chef.set_ai_active(true)
		# Advance past Stove waypoint so Chef immediately walks his updated schedule!
		if _chef.patrol_points.size() > 1:
			_chef._current_wp_idx = 1
		_chef.reset_patrol_pause()
		_chef.transition_to(ChefController.AIState.PATROL)


func _update_alley_cutscene_chef_8dir(facing_rad: float, is_walking: bool, is_bending: bool) -> void:
	if _alley_cutscene_chef == null:
		return
	_alley_cutscene_chef.modulate = Color.WHITE
	if _alley_chef_anger_lbl:
		_alley_chef_anger_lbl.visible = false
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	var sector := 0
	if cam != null:
		var cam_fwd := -cam.global_transform.basis.z
		cam_fwd.y = 0.0
		var cam_right := cam.global_transform.basis.x
		cam_right.y = 0.0
		if cam_fwd.length_squared() > 0.0001 and cam_right.length_squared() > 0.0001:
			cam_fwd = cam_fwd.normalized()
			cam_right = cam_right.normalized()
			var char_fwd := Vector3(sin(facing_rad), 0.0, cos(facing_rad))
			var ang := atan2(char_fwd.dot(cam_right), char_fwd.dot(-cam_fwd))
			sector = posmod(int(round(ang / (PI / 4.0))), 8)
	if is_bending:
		_alley_cutscene_chef.texture = CHEF_BEND_TEX
		_alley_cutscene_chef.hframes = 4
		_alley_cutscene_chef.vframes = 2
		_alley_cutscene_chef.frame = sector
		_alley_cutscene_chef.flip_h = false
		return
	var row := 0
	var flip := false
	match sector:
		0: row = 0; flip = false
		1: row = 1; flip = false
		2: row = 2; flip = false
		3: row = 3; flip = false
		4: row = 4; flip = false
		5: row = 3; flip = true
		6: row = 2; flip = true
		7: row = 1; flip = true
	_alley_cutscene_chef.texture = CHEF_WALK_TEX
	_alley_cutscene_chef.hframes = 4
	_alley_cutscene_chef.vframes = 5
	var col := (int(floor(_alley_reset_t * 6.5)) % 4) if is_walking else 0
	_alley_cutscene_chef.frame = row * 4 + col
	_alley_cutscene_chef.flip_h = flip


func _update_alley_cutscene_chef_scold_8dir(facing_rad: float) -> void:
	if _alley_cutscene_chef == null:
		return
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	var sector := 4 # Default to back view if camera unavailable
	if cam != null:
		var cam_fwd := -cam.global_transform.basis.z
		cam_fwd.y = 0.0
		var cam_right := cam.global_transform.basis.x
		cam_right.y = 0.0
		if cam_fwd.length_squared() > 0.0001 and cam_right.length_squared() > 0.0001:
			cam_fwd = cam_fwd.normalized()
			cam_right = cam_right.normalized()
			var char_fwd := Vector3(sin(facing_rad), 0.0, cos(facing_rad))
			var ang := atan2(char_fwd.dot(cam_right), char_fwd.dot(-cam_fwd))
			sector = posmod(int(round(ang / (PI / 4.0))), 8)
	# Standing Idle pose facing outward (+X) with enraged red tint & anger mark (NO walking legs!)
	_alley_cutscene_chef.texture = CHEF_IDLE_TEX
	_alley_cutscene_chef.hframes = 4
	_alley_cutscene_chef.vframes = 2
	_alley_cutscene_chef.frame = sector
	_alley_cutscene_chef.flip_h = false
	_alley_cutscene_chef.modulate = Color(1.0, 0.84, 0.80, 1.0) if _alley_reset_count < 3 else Color(0.88, 0.88, 0.90, 1.0)
	if _alley_chef_anger_lbl:
		_alley_chef_anger_lbl.visible = (_alley_reset_count < 3)
		_alley_chef_anger_lbl.position.y = 3.15 + sin(_alley_reset_t * 14.0) * 0.08


func _update_dynamic_dining_lights() -> void:
	if _chef == null or not is_instance_valid(_chef):
		return
	var blackout := _chef.is_blackout_active
	var chef_in_dining := _chef.global_position.x < 1.85
	var want_on := chef_in_dining and not blackout
	if want_on != _dining_lights_on:
		_set_dining_hall_lights(want_on)


func _set_dining_hall_lights(enabled: bool) -> void:
	_dining_lights_on = enabled
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("dining_hall_lights"):
		if is_instance_valid(node) and node is Node3D:
			(node as Node3D).visible = enabled


func _set_janitor_closet_lights(enabled: bool) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("janitor_closet_lights"):
		if is_instance_valid(node) and node is Node3D:
			(node as Node3D).visible = enabled


func _set_cutscene_subtitle(speaker: String, line: String) -> void:
	if _cutscene_sub_bar:
		_cutscene_sub_bar.visible = not line.is_empty()
	if _cutscene_speaker_lbl:
		_cutscene_speaker_lbl.text = speaker
	if _cutscene_sub_lbl:
		_cutscene_sub_lbl.text = "“%s”" % line


func _setup_alley_crickets_ambience() -> void:
	_crickets_player = AudioStreamPlayer.new()
	_crickets_player.name = "AlleyNightAmbience"
	_crickets_player.bus = &"Master"
	_crickets_player.volume_db = -10.0
	add_child(_crickets_player)

	var ogg_path := "res://assets/audio/sfx/alley_night_ambience.ogg"
	var stream: AudioStream = null
	if ResourceLoader.exists(ogg_path):
		var loaded := load(ogg_path) as AudioStream
		if loaded is AudioStreamOggVorbis:
			(loaded as AudioStreamOggVorbis).loop = true
		stream = loaded
	if stream == null and FileAccess.file_exists(ogg_path):
		var ogg := AudioStreamOggVorbis.load_from_file(ogg_path)
		if ogg != null:
			ogg.loop = true
			stream = ogg
	if stream != null:
		_crickets_player.stream = stream


func _set_alley_crickets_active(active: bool) -> void:
	_crickets_active = active
	var bgm_idx := AudioServer.get_bus_index("BGM")
	if bgm_idx >= 0:
		AudioServer.set_bus_mute(bgm_idx, active)
	if _crickets_player == null or _crickets_player.stream == null:
		return
	if active:
		if DisplayServer.get_name() != "headless" and not _crickets_player.playing:
			_crickets_player.play()
	else:
		_crickets_player.stop()


func _spawn_impact_particles(origin: Vector3) -> void:
	var paint_p := CPUParticles3D.new()
	paint_p.position = origin
	paint_p.one_shot = true
	paint_p.explosiveness = 0.95
	paint_p.amount = 28
	paint_p.lifetime = 0.95
	paint_p.direction = Vector3(0.0, 0.7, -0.6)
	paint_p.spread = 65.0
	paint_p.initial_velocity_min = 2.4
	paint_p.initial_velocity_max = 5.4
	paint_p.gravity = Vector3(0.0, -9.8, 0.0)
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.045
	pmesh.height = 0.09
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.95, 0.68, 0.14)
	pmat.emission_enabled = true
	pmat.emission = Color(0.95, 0.62, 0.10)
	pmat.emission_energy_multiplier = 0.65
	pmesh.material = pmat
	paint_p.mesh = pmesh
	add_child(paint_p)
	paint_p.emitting = true

	var dust_p := CPUParticles3D.new()
	dust_p.position = origin
	dust_p.one_shot = true
	dust_p.explosiveness = 0.92
	dust_p.amount = 18
	dust_p.lifetime = 0.85
	dust_p.direction = Vector3(0.0, 0.5, -0.8)
	dust_p.spread = 80.0
	dust_p.initial_velocity_min = 1.4
	dust_p.initial_velocity_max = 3.6
	dust_p.gravity = Vector3(0.0, -3.5, 0.0)
	var dmesh := BoxMesh.new()
	dmesh.size = Vector3(0.07, 0.07, 0.07)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.55, 0.44, 0.28)
	dmesh.material = dmat
	dust_p.mesh = dmesh
	add_child(dust_p)
	dust_p.emitting = true


func _launch_vent_and_can_debris() -> void:
	if _paint_can_root:
		_debris_items.append({
			"node": _paint_can_root,
			"vel": Vector3(randf_range(-1.4, 1.4), 3.1, -2.6),
			"ang_vel": Vector3(9.5, 5.2, -7.8),
			"floor_y": 0.14,
			"bounces": 0,
		})

	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_color = Color(0.52, 0.40, 0.22)
	grate_mat.metallic = 0.72
	grate_mat.roughness = 0.38
	grate_mat.next_pass = _outline_mat

	for i in 4:
		var slat := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.42, 0.04)
		slat.mesh = bm
		slat.material_override = grate_mat
		slat.position = _vent_pos + Vector3(-0.22 + float(i) * 0.15, 0.05, -0.05)
		add_child(slat)
		var inward := 1.0 if i % 2 == 0 else -1.0
		_debris_items.append({
			"node": slat,
			"vel": Vector3(randf_range(-2.2, 2.2), randf_range(2.2, 3.8), inward * randf_range(2.0, 3.8)),
			"ang_vel": Vector3(randf_range(-12.0, 12.0), randf_range(-10.0, 10.0), randf_range(-12.0, 12.0)),
			"floor_y": 0.04,
			"bounces": 0,
		})


func _update_flying_debris(delta: float) -> void:
	for item in _debris_items:
		var node: Node3D = item["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var vel: Vector3 = item["vel"] as Vector3
		var ang_vel: Vector3 = item["ang_vel"] as Vector3
		var floor_y: float = float(item["floor_y"])
		var bounces: int = int(item["bounces"])
		if bounces >= 3 and vel.length_squared() < 0.01:
			continue
		vel.y -= 11.5 * delta
		node.position += vel * delta
		node.rotation += ang_vel * delta
		if node.position.y <= floor_y:
			node.position.y = floor_y
			vel.y = -vel.y * 0.38
			vel.x *= 0.62
			vel.z *= 0.62
			ang_vel *= 0.55
			bounces += 1
			if bounces >= 3:
				vel = Vector3.ZERO
				ang_vel = Vector3.ZERO
		item["vel"] = vel
		item["ang_vel"] = ang_vel
		item["bounces"] = bounces


func _build_loose_vent() -> void:
	_loose_vent_root = Node3D.new()
	_loose_vent_root.name = "LooseAlleyVent"
	_loose_vent_root.position = _vent_pos
	add_child(_loose_vent_root)

	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_color = Color(0.55, 0.42, 0.22)
	grate_mat.metallic = 0.72
	grate_mat.roughness = 0.35
	grate_mat.next_pass = _outline_mat

	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.46, 0.05)
		bar.mesh = bm
		bar.material_override = grate_mat
		bar.position = Vector3(-0.24 + float(i) * 0.16, 0.0, -0.14)
		bar.rotation_degrees = Vector3(6.0, 0.0, 11.0 if i % 2 == 0 else -8.0)
		_loose_vent_root.add_child(bar)

	var vent_glow := MeshInstance3D.new()
	var gm_box := BoxMesh.new()
	gm_box.size = Vector3(0.66, 0.44, 0.04)
	vent_glow.mesh = gm_box
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.84, 0.36)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.76, 0.24)
	gmat.emission_energy_multiplier = 2.0
	vent_glow.material_override = gmat
	vent_glow.position = Vector3(0.0, 0.0, 0.08)
	_loose_vent_root.add_child(vent_glow)

	_loose_vent_blocker = StaticBody3D.new()
	_loose_vent_blocker.name = "VentBlocker"
	_loose_vent_blocker.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.76, 0.52, 0.34)
	col.shape = bs
	_loose_vent_blocker.add_child(col)
	_loose_vent_root.add_child(_loose_vent_blocker)

	# Data-driven InspectableProp on Loose Alley Vent (ZERO if/else — reads "vent_inspect" from dialogues.json!)
	_vent_inspect_prop = INSPECTABLE_PROP_SCRIPT.new() as Node3D
	_vent_inspect_prop.name = "VentInspectable"
	_vent_inspect_prop.position = Vector3(0.0, 0.0, -0.22)
	_vent_inspect_prop.set("dialogue_id", "vent_inspect")
	_vent_inspect_prop.set("interact_radius", 0.85)
	_vent_inspect_prop.set("tiny_prompt_height", 0.56)
	if _mouse and _vent_inspect_prop.has_method("bind_mouse"):
		_vent_inspect_prop.call("bind_mouse", _mouse)
	if _subconscious_voice and _vent_inspect_prop.has_method("bind_voice_system"):
		_vent_inspect_prop.call("bind_voice_system", _subconscious_voice)
	_loose_vent_root.add_child(_vent_inspect_prop)


func _build_compact_steep_ramp_and_paint_can() -> void:
	# Subtle, compact 65° steep ramp ("dốc đứng") tucked tightly against the raised 1.28m crate ledge
	var ramp := StaticBody3D.new()
	ramp.name = "AlleySteepRamp"
	ramp.collision_layer = 1
	ramp.position = Vector3(-2.0, 0.65, -15.46)
	ramp.rotation_degrees = Vector3(65.0, 0.0, 0.0)
	var rcol := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(0.60, 0.06, 1.38)
	rcol.shape = rbs
	ramp.add_child(rcol)
	var rmi := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.60, 0.06, 1.38)
	rmi.mesh = rbm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.38, 0.26, 0.14)
	rmat.roughness = 0.78
	rmat.next_pass = _outline_mat
	rmi.material_override = rmat
	ramp.add_child(rmi)
	add_child(ramp)

	# Empty open-top Paint Can ("Thùng Sơn Rỗng") on top of the crate ledge — WITH SOLID COLLISION (NO NOCLIP!)
	_paint_can_root = Node3D.new()
	_paint_can_root.name = "AlleyPaintCan"
	_paint_can_root.position = _paint_can_start_pos
	add_child(_paint_can_root)

	_paint_can_collider = StaticBody3D.new()
	_paint_can_collider.name = "PaintCanCollider"
	_paint_can_collider.collision_layer = 1
	_paint_can_collider.collision_mask = 0
	var pc_col := CollisionShape3D.new()
	var pc_cyl := CylinderShape3D.new()
	pc_cyl.radius = 0.16
	pc_cyl.height = 0.34
	pc_col.shape = pc_cyl
	_paint_can_collider.add_child(pc_col)
	_paint_can_root.add_child(_paint_can_collider)

	var tin_mat := StandardMaterial3D.new()
	tin_mat.albedo_color = Color(0.68, 0.64, 0.56)
	tin_mat.metallic = 0.72
	tin_mat.roughness = 0.34
	tin_mat.next_pass = _outline_mat

	var label_mat := StandardMaterial3D.new()
	label_mat.albedo_color = Color(0.88, 0.56, 0.14)
	label_mat.roughness = 0.52
	label_mat.next_pass = _outline_mat

	var inner_mat := StandardMaterial3D.new()
	inner_mat.albedo_color = Color(0.22, 0.20, 0.17)
	inner_mat.metallic = 0.45
	inner_mat.roughness = 0.72

	# REAL 3D HOLLOW Paint Can carved with CSGCombiner3D (outer tin bucket minus inner cylinder cavity!)
	var can_csg := CSGCombiner3D.new()
	can_csg.name = "HollowPaintCanCSG"
	var outer_cyl := CSGCylinder3D.new()
	outer_cyl.radius = 0.165
	outer_cyl.height = 0.32
	outer_cyl.sides = 24
	outer_cyl.material = tin_mat
	can_csg.add_child(outer_cyl)
	var inner_cut := CSGCylinder3D.new()
	inner_cut.operation = CSGShape3D.OPERATION_SUBTRACTION
	inner_cut.radius = 0.138
	inner_cut.height = 0.30
	inner_cut.sides = 24
	inner_cut.position = Vector3(0.0, 0.045, 0.0)
	inner_cut.material = inner_mat
	can_csg.add_child(inner_cut)
	_paint_can_root.add_child(can_csg)

	# Open-ended orange label sleeve (cap_top/cap_bottom = false so it NEVER plugs the hollow cavity!)
	var band_mi := MeshInstance3D.new()
	var band_m := CylinderMesh.new()
	band_m.top_radius = 0.169
	band_m.bottom_radius = 0.169
	band_m.height = 0.17
	band_m.radial_segments = 24
	band_m.cap_top = false
	band_m.cap_bottom = false
	band_mi.mesh = band_m
	band_mi.material_override = label_mat
	_paint_can_root.add_child(band_mi)

	# Minimalist tiny "[E] Push" prompt
	_paint_can_prompt_lbl = Label3D.new()
	_paint_can_prompt_lbl.text = "[E] Push"
	_paint_can_prompt_lbl.position = Vector3(0.0, 0.44, 0.0)
	_paint_can_prompt_lbl.pixel_size = 0.0028
	_paint_can_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_paint_can_prompt_lbl.no_depth_test = true
	_paint_can_prompt_lbl.modulate = Color(1.0, 0.92, 0.56)
	_paint_can_prompt_lbl.outline_size = 6
	_paint_can_prompt_lbl.visible = false
	_paint_can_root.add_child(_paint_can_prompt_lbl)


func _build_alley_cutscene_chef() -> void:
	_alley_cutscene_chef = Sprite3D.new()
	_alley_cutscene_chef.name = "ChefAlleyCutsceneSprite"
	_alley_cutscene_chef.texture = CHEF_WALK_TEX
	_alley_cutscene_chef.hframes = 4
	_alley_cutscene_chef.vframes = 5
	_alley_cutscene_chef.pixel_size = 0.0062
	_alley_cutscene_chef.offset = Vector2(0, 240)
	_alley_cutscene_chef.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_alley_cutscene_chef.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_alley_cutscene_chef.visible = false
	add_child(_alley_cutscene_chef)

	_alley_chef_anger_lbl = Label3D.new()
	_alley_chef_anger_lbl.name = "ChefAngerMark"
	_alley_chef_anger_lbl.text = "💢"
	_alley_chef_anger_lbl.position = Vector3(0.28, 3.15, 0.0)
	_alley_chef_anger_lbl.pixel_size = 0.0095
	_alley_chef_anger_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alley_chef_anger_lbl.no_depth_test = true
	_alley_chef_anger_lbl.modulate = Color(1.0, 0.25, 0.20, 1.0)
	_alley_chef_anger_lbl.outline_size = 8
	_alley_chef_anger_lbl.visible = false
	_alley_cutscene_chef.add_child(_alley_chef_anger_lbl)


func _build_alley_hide_zone_beacon() -> void:
	# Natural bright WHITE pool of light marking the safe hide spot beside the Back Stairs (NO yellow box pad!)
	_alley_hide_zone_beacon = Node3D.new()
	_alley_hide_zone_beacon.name = "AlleySafeLightBeacon"
	_alley_hide_zone_beacon.position = Vector3(-8.8, 0.02, -14.75)
	_alley_hide_zone_beacon.visible = false
	add_child(_alley_hide_zone_beacon)

	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 2.85, 0.0)
	spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	spot.light_color = Color(0.95, 0.97, 1.0)
	spot.light_energy = 5.4
	spot.spot_range = 5.2
	spot.spot_angle = 48.0
	spot.spot_attenuation = 1.15
	spot.shadow_enabled = false
	_alley_hide_zone_beacon.add_child(spot)

	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 0.65, 0.0)
	fill.light_color = Color(0.94, 0.96, 1.0)
	fill.light_energy = 1.65
	fill.omni_range = 2.6
	fill.omni_attenuation = 1.6
	fill.shadow_enabled = false
	_alley_hide_zone_beacon.add_child(fill)

	var lbl := Label3D.new()
	lbl.text = "▼ TRỐN VÀO ĐÂY ▼"
	lbl.position = Vector3(0.0, 0.85, 0.0)
	lbl.pixel_size = 0.0036
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(0.96, 0.98, 1.0)
	lbl.outline_size = 7
	_alley_hide_zone_beacon.add_child(lbl)


func _build_sealed_plate() -> void:
	_sealed_plate_root = Node3D.new()
	_sealed_plate_root.name = "SealedVentPlate"
	_sealed_plate_root.position = _vent_pos
	_sealed_plate_root.visible = false
	add_child(_sealed_plate_root)

	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.76, 0.52, 0.28)
	plate.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.28, 0.18, 0.09)
	pmat.roughness = 0.75
	pmat.next_pass = _outline_mat
	plate.material_override = pmat
	_sealed_plate_root.add_child(plate)

	var body := StaticBody3D.new()
	body.name = "SealBody"
	body.collision_layer = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.78, 0.54, 0.34)
	col.shape = bs
	body.add_child(col)
	_sealed_plate_root.add_child(body)

	# Data-driven [E] Interact on the sealed vent plate inside Janitor Closet ("Thôi xong!" -> "Mà kệ đi...")
	_sealed_vent_inspect_prop = INSPECTABLE_PROP_SCRIPT.new() as Node3D
	_sealed_vent_inspect_prop.name = "SealedVentInspectable"
	_sealed_vent_inspect_prop.position = Vector3(0.0, 0.0, 0.34)
	_sealed_vent_inspect_prop.set("dialogue_id", "vent_sealed_inspect")
	_sealed_vent_inspect_prop.set("interact_radius", 0.85)
	_sealed_vent_inspect_prop.set("tiny_prompt_height", 0.56)
	_sealed_vent_inspect_prop.set("active_enabled", false)
	if _mouse and _sealed_vent_inspect_prop.has_method("bind_mouse"):
		_sealed_vent_inspect_prop.call("bind_mouse", _mouse)
	if _subconscious_voice and _sealed_vent_inspect_prop.has_method("bind_voice_system"):
		_sealed_vent_inspect_prop.call("bind_voice_system", _subconscious_voice)
	_sealed_plate_root.add_child(_sealed_vent_inspect_prop)


func _build_hide_beacon() -> void:
	_hide_beacon_root = Node3D.new()
	_hide_beacon_root.name = "HideNowBeacon"
	_hide_beacon_root.position = _hide_cue_pos
	_hide_beacon_root.visible = false
	add_child(_hide_beacon_root)

	var lbl := Label3D.new()
	lbl.text = "▼ TRỐN NGAY! ▼"
	lbl.pixel_size = 0.0045
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1.0, 0.88, 0.28)
	lbl.outline_size = 9
	_hide_beacon_root.add_child(lbl)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, -0.55, 0.0)
	glow.light_color = Color(1.0, 0.82, 0.32)
	glow.light_energy = 1.6
	glow.omni_range = 3.2
	_hide_beacon_root.add_child(glow)


func _build_cutscene_subtitle_ui() -> void:
	_cutscene_ui = CanvasLayer.new()
	_cutscene_ui.layer = 18
	_cutscene_ui.visible = false
	add_child(_cutscene_ui)

	# Dark pulsing Panic Vignette GUI (closing black edges + heartbeat throb during Chef cutscene!)
	_panic_overlay_rect = ColorRect.new()
	_panic_overlay_rect.name = "CutscenePanicDarkVignette"
	_panic_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panic_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panic_overlay_rect.visible = false
	var psh := Shader.new()
	psh.code = """
shader_type canvas_item;
uniform float panic_amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv) * 1.45;
	float pulse = 0.88 + 0.12 * sin(TIME * 5.8);
	float edge = smoothstep(0.22, 0.92, dist);
	float alpha = clamp(panic_amount * pulse * (0.20 + edge * 0.85), 0.0, 0.94);
	COLOR = vec4(0.015, 0.012, 0.018, alpha);
}
"""
	_panic_shader_mat = ShaderMaterial.new()
	_panic_shader_mat.shader = psh
	_panic_shader_mat.set_shader_parameter("panic_amount", 0.0)
	_panic_overlay_rect.material = _panic_shader_mat
	_cutscene_ui.add_child(_panic_overlay_rect)

	# Minimalist transparent Chef cutscene subtitle (no fill, no border, white text + straight divider!)
	var vb := VBoxContainer.new()
	_cutscene_sub_bar = vb
	vb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	vb.offset_top = -155.0
	vb.offset_bottom = -28.0
	vb.offset_left = 140.0
	vb.offset_right = -140.0
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutscene_ui.add_child(vb)

	_cutscene_speaker_lbl = Label.new()
	_cutscene_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutscene_speaker_lbl.add_theme_font_size_override("font_size", 18)
	_cutscene_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_cutscene_speaker_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_cutscene_speaker_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_cutscene_speaker_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_cutscene_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_cutscene_speaker_lbl)

	var line_holder := CenterContainer.new()
	line_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(line_holder)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(240.0, 2.0)
	divider.color = Color(1.0, 1.0, 1.0, 0.92)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_holder.add_child(divider)

	_cutscene_sub_lbl = Label.new()
	_cutscene_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutscene_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cutscene_sub_lbl.add_theme_font_size_override("font_size", 20)
	_cutscene_sub_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_cutscene_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_cutscene_sub_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_cutscene_sub_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_cutscene_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_cutscene_sub_lbl)


func _build_street_car() -> void:
	_street_cars_root = Node3D.new()
	_street_cars_root.name = "NightStreetTraffic"
	add_child(_street_cars_root)

	_active_car = Node3D.new()
	_active_car.position = Vector3(21.4, 0.45, -34.0)
	_street_cars_root.add_child(_active_car)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.24, 0.16, 0.10)
	body_mat.roughness = 0.45
	body_mat.metallic = 0.35
	body_mat.next_pass = _outline_mat

	var chassis := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.9, 0.72, 4.2)
	chassis.mesh = cm
	chassis.material_override = body_mat
	_active_car.add_child(chassis)

	var cabin := MeshInstance3D.new()
	var cabm := BoxMesh.new()
	cabm.size = Vector3(1.65, 0.62, 2.0)
	cabin.mesh = cabm
	cabin.position = Vector3(0.0, 0.62, -0.15)
	cabin.material_override = body_mat
	_active_car.add_child(cabin)

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.88, 0.48)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.82, 0.36)
	head_mat.emission_energy_multiplier = 3.5

	for hx in [-0.65, 0.65]:
		var lamp := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.26, 0.18, 0.08)
		lamp.mesh = lm
		lamp.position = Vector3(hx, 0.05, 2.12)
		lamp.material_override = head_mat
		_active_car.add_child(lamp)

	var headlight := SpotLight3D.new()
	headlight.position = Vector3(0.0, 0.15, 2.2)
	headlight.rotation_degrees = Vector3(-6.0, 180.0, 0.0)
	headlight.light_color = Color(1.0, 0.82, 0.38)
	headlight.light_energy = 4.5
	headlight.spot_range = 16.0
	headlight.spot_angle = 42.0
	_active_car.add_child(headlight)


func _update_passing_cars(delta: float) -> void:
	if phase == IntroPhase.SEALED_DONE or _street_cars_root == null or not _street_cars_root.visible:
		return
	if _active_car == null:
		return

	if _car_spawn_timer > 0.0:
		_car_spawn_timer -= delta
		_active_car.visible = false
		return

	_active_car.visible = true
	_active_car.position.z += _car_dir * _car_speed * delta
	if _active_car.position.z > 20.0 or _active_car.position.z < -36.0:
		_car_spawn_timer = randf_range(3.0, 6.0)
		_car_dir = -_car_dir
		_active_car.position.z = -35.0 if _car_dir > 0.0 else 19.0
		_active_car.position.x = 21.4 if _car_dir > 0.0 else 24.2
		_active_car.rotation_degrees.y = 0.0 if _car_dir > 0.0 else 180.0


func _exit_tree() -> void:
	if _crickets_player and is_instance_valid(_crickets_player):
		_crickets_player.stop()
		_crickets_player.stream = null
