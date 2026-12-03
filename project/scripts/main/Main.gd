extends Node3D
## Root scene wiring the greybox level, mouse player, chef villain, suspicion, HUD, struggle overlay, and death menu.

@onready var mouse_player: MouseController = $MousePlayer
@onready var chef_ai: ChefController = $ChefAI
@onready var chef_suspicion: ChefSuspicion = $ChefSuspicion
@onready var kitchen_level: Node3D = $Kitchen_Greybox
@onready var prototype_hud: PrototypeHUD = $PrototypeHUD
@onready var struggle_overlay: StruggleOverlay = $StruggleOverlay
@onready var death_menu: DeathMenu = $DeathMenu


func _ready() -> void:
	if mouse_player and prototype_hud:
		mouse_player.state_text_changed.connect(prototype_hud.set_state_text)
		mouse_player.stamina_changed.connect(prototype_hud.set_stamina)
		mouse_player.detection_changed.connect(prototype_hud.set_detection_info)
		mouse_player.climb_prompt_changed.connect(prototype_hud.set_prompt_text)
		prototype_hud.set_stamina(
			mouse_player.current_stamina,
			mouse_player.sprint_stamina,
			mouse_player.is_exhausted
		)
		prototype_hud.set_detection_info(
			mouse_player.current_loudness,
			mouse_player.detection_percent,
			mouse_player.current_zone_name,
			mouse_player.current_zone_multiplier
		)
		if mouse_player.camera_rig:
			mouse_player.camera_rig.camera_mode_changed.connect(func(mode_text: String):
				prototype_hud.set_camera_mode_text(mode_text)
				prototype_hud.sync_camera_mode_index(int(mouse_player.camera_rig.current_mode))
			)
			prototype_hud.set_camera_mode_text(mouse_player.camera_rig.get_mode_name())
			prototype_hud.sync_camera_mode_index(int(mouse_player.camera_rig.current_mode))
			prototype_hud.sync_sensitivity_value(mouse_player.camera_rig.mouse_sensitivity)
			prototype_hud.settings_camera_mode_selected.connect(func(idx: int):
				mouse_player.camera_rig.set_camera_mode(idx as CameraRig.CameraMode)
			)
			prototype_hud.settings_sensitivity_changed.connect(func(val: float):
				mouse_player.camera_rig.mouse_sensitivity = val
			)
			prototype_hud.settings_closed.connect(func():
				var gm_c := get_node_or_null("/root/GameManager")
				if gm_c and int(gm_c.get("current_state")) == gm_c.GameState.DEAD:
					return
				if DisplayServer.get_name() != "headless":
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mouse_player.camera_rig.current_mode == CameraRig.CameraMode.MOUSE_ORBIT else Input.mouse_mode
			)
		prototype_hud.settings_restart_requested.connect(func():
			var gm_r := get_node_or_null("/root/GameManager")
			if gm_r and gm_r.has_method("reset_run"):
				gm_r.reset_run()
		)

	if mouse_player and struggle_overlay:
		mouse_player.struggle_key_pressed.connect(struggle_overlay.on_key_pressed)
		mouse_player.struggle_grip_surged.connect(struggle_overlay.on_grip_surge)
		mouse_player.death_sequence_started.connect(struggle_overlay.on_death_sequence)

	if chef_suspicion and mouse_player and prototype_hud:
		chef_suspicion.suspicion_changed.connect(prototype_hud.set_suspicion)
		chef_suspicion.suspicion_incident_changed.connect(prototype_hud.set_incident_count)
		chef_suspicion.hearing_zone_changed.connect(prototype_hud.set_hearing_zone)
		chef_suspicion.bind_mouse(mouse_player)
		prototype_hud.set_incident_count(chef_suspicion.suspicion_incident_count)
		prototype_hud.set_hearing_zone(chef_suspicion.current_hearing_zone_text)

	if chef_ai and kitchen_level:
		var schedule_root := kitchen_level.get_node_or_null("ChefSchedulePoints")
		if schedule_root:
			chef_ai.set_patrol_markers(schedule_root.get_children())
		var rooms_root := kitchen_level.get_node_or_null("RoomZones")
		if rooms_root:
			chef_ai.register_room_zones(rooms_root.get_children())

	if chef_ai and mouse_player and chef_suspicion:
		chef_ai.bind_references(mouse_player, chef_suspicion)
		if prototype_hud:
			chef_ai.mouse_caught_started.connect(func(): prototype_hud.set_caught_banner_visible(true))
			chef_ai.mouse_caught_finished.connect(func(): prototype_hud.set_caught_banner_visible(false))
			chef_ai.ai_state_changed.connect(prototype_hud.set_chef_state)
			chef_ai.chase_fear_changed.connect(prototype_hud.set_chase_fear)
			prototype_hud.set_chef_state(chef_ai.get_state_name())

	if kitchen_level and prototype_hud:
		_bind_level_interactables(kitchen_level)

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		if gm.has_signal("state_changed"):
			gm.state_changed.connect(_on_game_state_changed)
		if gm.has_signal("struggle_started"):
			gm.struggle_started.connect(_on_struggle_started)
		if gm.has_signal("struggle_updated"):
			gm.struggle_updated.connect(_on_struggle_updated)
		if gm.has_signal("struggle_escaped"):
			gm.struggle_escaped.connect(_on_struggle_escaped)
		if gm.has_signal("player_died"):
			gm.player_died.connect(_on_player_died)
		if gm.has_signal("food_collected") and prototype_hud:
			gm.food_collected.connect(prototype_hud.set_food_count)
			prototype_hud.set_food_count(int(gm.get("food_count")), float(gm.get("carried_weight")))
		if gm.has_signal("run_reset"):
			gm.run_reset.connect(_on_run_reset)


func _bind_level_interactables(node: Node) -> void:
	if node is HighShelfLoot:
		var loot := node as HighShelfLoot
		if not loot.prompt_changed.is_connected(prototype_hud.set_prompt_text):
			loot.prompt_changed.connect(prototype_hud.set_prompt_text)
		loot.loot_interacted.connect(func(msg: String, _ok: bool): prototype_hud.set_prompt_text(msg))
	elif node is ElectricalWire:
		var wire := node as ElectricalWire
		if not wire.prompt_changed.is_connected(prototype_hud.set_prompt_text):
			wire.prompt_changed.connect(prototype_hud.set_prompt_text)

	for child in node.get_children():
		_bind_level_interactables(child)


func _on_struggle_started(grab_count: int) -> void:
	if struggle_overlay:
		var gm := get_node_or_null("/root/GameManager")
		var weight := float(gm.get("carried_weight")) if gm else 0.0
		var low_stamina := false
		if mouse_player:
			low_stamina = mouse_player.current_stamina < mouse_player.sprint_stamina * 0.35
		struggle_overlay.show_struggle(grab_count, weight, low_stamina)


func _on_struggle_updated(progress: float, time_ratio: float) -> void:
	if struggle_overlay:
		struggle_overlay.update_struggle(progress, time_ratio)


func _on_struggle_escaped() -> void:
	if struggle_overlay:
		struggle_overlay.hide_overlay()
	if prototype_hud:
		prototype_hud.set_caught_banner_visible(false)
		prototype_hud.set_prompt_text("Đã vùng thoát khỏi Đầu bếp! Chạy ngay!", 3.5)


func _on_player_died(reason: String) -> void:
	if struggle_overlay:
		struggle_overlay.hide_overlay()
	if prototype_hud:
		prototype_hud.set_caught_banner_visible(false)
		prototype_hud.set_chase_fear(0.0)
	if death_menu:
		var gm := get_node_or_null("/root/GameManager")
		var stats := {
			"food_count": int(gm.get("food_count")) if gm else 0,
			"incident_count": chef_suspicion.suspicion_incident_count if chef_suspicion else 0,
			"grab_count": int(gm.get("grab_count_in_run")) if gm else 0,
			"survival_time": float(gm.get("survival_time")) if gm else 0.0,
		}
		death_menu.show_death_menu(reason, stats)


func _on_run_reset() -> void:
	if struggle_overlay:
		struggle_overlay.hide_overlay()
	if death_menu:
		death_menu.hide()
	if prototype_hud:
		prototype_hud.set_caught_banner_visible(false)
		prototype_hud.set_food_count(0, 0.0)
		prototype_hud.set_chase_fear(0.0)


func _on_game_state_changed(new_state: int) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or prototype_hud == null:
		return
	if new_state == gm.GameState.STRUGGLING:
		prototype_hud.set_prompt_text("BỊ TÓM! Nhấn W/A/S/D liên tục để thoát!")
	elif new_state == gm.GameState.DEAD:
		prototype_hud.set_prompt_text("BẠN ĐÃ BỊ TIÊU DIỆT (DEAD)")
