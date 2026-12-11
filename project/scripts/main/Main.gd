extends Node3D
## Root scene wiring the greybox level, mouse player, chef villain, suspicion, HUD, struggle overlay, and death menu.

@onready var mouse_player: MouseController = $MousePlayer
@onready var chef_ai: ChefController = $ChefAI
@onready var chef_suspicion: ChefSuspicion = $ChefSuspicion
@onready var kitchen_level: Node3D = $Kitchen_Greybox
@onready var prototype_hud: PrototypeHUD = $PrototypeHUD
@onready var struggle_overlay: StruggleOverlay = $StruggleOverlay
@onready var death_menu: DeathMenu = $DeathMenu

var _debug_overview_cam: Camera3D = null
var _debug_vision_drawer: DebugVisionDrawer = null
var _debug_cam_active: bool = false
var _puzzle_system: HelloNeighborPuzzleSystem = null
var _darkness_controller: AtmosphereDarknessController = null


func _ready() -> void:
	_setup_atmosphere_particles()
	_setup_darkness_controller()
	_setup_puzzle_system()
	_setup_debug_tools()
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
				if DisplayServer.get_name() != "headless":
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
		if chef_ai.has_signal("chef_footstep"):
			chef_ai.chef_footstep.connect(_on_chef_footstep)
		if prototype_hud:
			chef_ai.mouse_caught_started.connect(func(): prototype_hud.set_caught_banner_visible(true))
			chef_ai.mouse_caught_finished.connect(func(): prototype_hud.set_caught_banner_visible(false))
			chef_ai.ai_state_changed.connect(prototype_hud.set_chef_state)
			chef_ai.chase_fear_changed.connect(prototype_hud.set_chase_fear)
			prototype_hud.set_chef_state(chef_ai.get_state_name())
			prototype_hud.bind_minimap(chef_ai, mouse_player)
			prototype_hud.settings_debug_camera_toggled.connect(_set_debug_overview_camera)
			prototype_hud.settings_debug_vision_toggled.connect(_set_debug_vision_enabled)
		if _debug_vision_drawer:
			_debug_vision_drawer.bind_targets(chef_ai, mouse_player, chef_suspicion)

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
	var gm_hit := get_node_or_null("/root/GameManager")
	if gm_hit and gm_hit.has_method("hit_stop"):
		gm_hit.hit_stop(0.06, 0.05)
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
	var gm_hit := get_node_or_null("/root/GameManager")
	if gm_hit and gm_hit.has_method("hit_stop"):
		gm_hit.hit_stop(0.05, 0.08)
	if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("add_trauma"):
		mouse_player.camera_rig.add_trauma(0.45)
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


func _setup_atmosphere_particles() -> void:
	var dust := GoldenDustMotes.new()
	dust.name = "GoldenDustMotes"
	dust.position = Vector3(0.0, 2.2, 0.0)
	add_child(dust)


func _setup_darkness_controller() -> void:
	_darkness_controller = AtmosphereDarknessController.new()
	_darkness_controller.name = "AtmosphereDarknessController"
	add_child(_darkness_controller)
	_darkness_controller.call_deferred("setup", mouse_player, kitchen_level)


func _setup_puzzle_system() -> void:
	_puzzle_system = HelloNeighborPuzzleSystem.new()
	_puzzle_system.name = "HelloNeighborPuzzleSystem"
	add_child(_puzzle_system)
	if mouse_player:
		_puzzle_system.bind_mouse(mouse_player)
	if chef_ai:
		_puzzle_system.bind_chef(chef_ai)
	if prototype_hud:
		_puzzle_system.prompt_requested.connect(func(msg: String, dur: float):
			prototype_hud.set_prompt_text(msg, dur)
		)
	_puzzle_system.power_state_changed.connect(func(is_power_on: bool):
		if _darkness_controller:
			_darkness_controller.set_blackout(not is_power_on)
	)


func _on_chef_footstep(world_pos: Vector3, intensity: float) -> void:
	if mouse_player == null or mouse_player.camera_rig == null:
		return
	var dist := world_pos.distance_to(mouse_player.global_position)
	var max_rumble_dist := 9.5
	if dist >= max_rumble_dist:
		return
	var falloff := pow(1.0 - (dist / max_rumble_dist), 1.6)
	var trauma_add := falloff * intensity * 0.34
	if trauma_add > 0.015:
		mouse_player.camera_rig.add_trauma(trauma_add)


func _setup_debug_tools() -> void:
	_debug_overview_cam = Camera3D.new()
	_debug_overview_cam.name = "DebugOverviewCamera"
	_debug_overview_cam.fov = 62.0
	_debug_overview_cam.position = Vector3(0.0, 15.5, 11.5)
	_debug_overview_cam.rotation_degrees = Vector3(-54.0, 0.0, 0.0)
	_debug_overview_cam.current = false
	add_child(_debug_overview_cam)

	_debug_vision_drawer = DebugVisionDrawer.new()
	_debug_vision_drawer.name = "DebugVisionDrawer"
	add_child(_debug_vision_drawer)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F2:
			_set_debug_overview_camera(not _debug_cam_active)
			if prototype_hud and prototype_hud.debug_camera_toggle:
				prototype_hud.debug_camera_toggle.set_pressed_no_signal(_debug_cam_active)
		elif event.physical_keycode == KEY_F4:
			var next_vis := not (_debug_vision_drawer != null and _debug_vision_drawer.visible)
			_set_debug_vision_enabled(next_vis)
			if prototype_hud and prototype_hud.debug_vision_toggle:
				prototype_hud.debug_vision_toggle.set_pressed_no_signal(next_vis)
		elif event.physical_keycode == KEY_M:
			if prototype_hud and prototype_hud.debug_minimap:
				var next_map := not prototype_hud.debug_minimap.visible
				prototype_hud.debug_minimap.visible = next_map
				if prototype_hud.debug_minimap_toggle:
					prototype_hud.debug_minimap_toggle.set_pressed_no_signal(next_map)


func _set_debug_overview_camera(enabled: bool) -> void:
	_debug_cam_active = enabled
	if _debug_overview_cam:
		_debug_overview_cam.current = enabled
	if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.camera:
		mouse_player.camera_rig.camera.current = not enabled


func _set_debug_vision_enabled(enabled: bool) -> void:
	if _debug_vision_drawer:
		_debug_vision_drawer.set_debug_visible(enabled)
