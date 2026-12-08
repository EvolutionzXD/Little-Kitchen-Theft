extends CanvasLayer
class_name PrototypeHUD
## Clean 4-region gameplay HUD with Settings modal, F3 hidden Debug panel, and Chase Fear heartbeat overlay.

signal settings_camera_mode_selected(mode_index: int)
signal settings_sensitivity_changed(value: float)
signal settings_restart_requested
signal settings_closed
signal settings_debug_camera_toggled(enabled: bool)
signal settings_debug_vision_toggled(enabled: bool)

# Hidden Debug Panel references (preserved & toggled via F3 or DebugToggle)
@onready var debug_panel: PanelContainer = $Panel
@onready var state_label: Label = $Panel/VBox/StateLabel
@onready var stamina_label: Label = $Panel/VBox/StaminaLabel
@onready var stamina_bar: ProgressBar = $Panel/VBox/StaminaBar
@onready var loudness_label: Label = $Panel/VBox/LoudnessLabel
@onready var detection_label: Label = $Panel/VBox/DetectionLabel
@onready var suspicion_label: Label = $Panel/VBox/SuspicionLabel
@onready var suspicion_bar: ProgressBar = $Panel/VBox/SuspicionBar
@onready var hearing_zone_label: Label = $Panel/VBox/HearingZoneLabel
@onready var incident_label: Label = $Panel/VBox/IncidentLabel
@onready var chef_state_label: Label = $Panel/VBox/ChefStateLabel
@onready var camera_mode_label: Label = $Panel/VBox/CameraModeLabel
@onready var prompt_label: Label = $Panel/VBox/PromptLabel

# Clean Gameplay HUD references (4 regions)
@onready var compact_stamina_bar: ProgressBar = $CleanHUD/BottomLeft/VBox/CompactStaminaBar
@onready var food_label: Label = $CleanHUD/BottomLeft/VBox/FoodLabel
@onready var center_prompt_label: Label = $CleanHUD/CenterPrompt
@onready var settings_button: Button = $CleanHUD/SettingsButton
@onready var debug_minimap: DebugGridMinimap = $CleanHUD/DebugGridMinimap
@onready var chef_symbol_label: Label = $CleanHUD/TopCenterAlert/VBox/SymbolLabel
@onready var chef_alert_bar: ProgressBar = $CleanHUD/TopCenterAlert/VBox/AlertBar
@onready var chef_alert_state_label: Label = $CleanHUD/TopCenterAlert/VBox/AlertStateLabel
@onready var caught_banner: Label = $CaughtBanner

# Chase Fear Overlay
@onready var fear_vignette: ColorRect = $FearOverlay/FearVignette
@onready var fear_warning_label: Label = $FearOverlay/FearWarningLabel

# Settings Modal
@onready var settings_modal: PanelContainer = $SettingsModal
@onready var camera_option: OptionButton = $SettingsModal/VBox/CameraOption
@onready var debug_toggle: CheckButton = $SettingsModal/VBox/DebugToggle
@onready var debug_camera_toggle: CheckButton = $SettingsModal/VBox/DebugCameraToggle
@onready var debug_vision_toggle: CheckButton = $SettingsModal/VBox/DebugVisionToggle
@onready var debug_minimap_toggle: CheckButton = $SettingsModal/VBox/DebugMinimapToggle
@onready var sens_slider: HSlider = $SettingsModal/VBox/SensSlider
@onready var volume_label: Label = $SettingsModal/VBox/VolumeLabel
@onready var volume_slider: HSlider = $SettingsModal/VBox/VolumeSlider
@onready var resume_button: Button = $SettingsModal/VBox/ButtonRow/ResumeButton
@onready var restart_button: Button = $SettingsModal/VBox/ButtonRow/RestartButton
@onready var quit_button: Button = $SettingsModal/VBox/ButtonRow/QuitButton

var _fear_intensity: float = 0.0
var _fear_time: float = 0.0
var _current_suspicion: float = 0.0
var _current_chef_state: String = "PATROL"
var _prompt_hide_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if debug_panel:
		debug_panel.visible = false
	if settings_modal:
		settings_modal.visible = false
	if fear_vignette:
		fear_vignette.color = Color(0.55, 0.02, 0.02, 0.0)
	if fear_warning_label:
		fear_warning_label.visible = false

	set_hearing_zone("Ngoài tầm nghe")

	if camera_option:
		camera_option.clear()
		camera_option.add_item("[1] Roblox Drag (Giữ Chuột Phải xoay)", 0)
		camera_option.add_item("[2] Smooth Camera Turn (Lái xe mượt)", 1)
		camera_option.add_item("[3] Fixed 45° Angle Delay", 2)
		camera_option.add_item("[4] Auto-Fix Behind", 3)
		camera_option.selected = 1
		camera_option.item_selected.connect(func(idx: int): settings_camera_mode_selected.emit(idx))

	if debug_toggle:
		debug_toggle.button_pressed = false
		debug_toggle.toggled.connect(func(on: bool):
			if debug_panel:
				debug_panel.visible = on
		)

	if debug_camera_toggle:
		debug_camera_toggle.button_pressed = false
		debug_camera_toggle.toggled.connect(func(on: bool):
			settings_debug_camera_toggled.emit(on)
		)

	if debug_vision_toggle:
		debug_vision_toggle.button_pressed = false
		debug_vision_toggle.toggled.connect(func(on: bool):
			settings_debug_vision_toggled.emit(on)
		)

	if debug_minimap_toggle:
		debug_minimap_toggle.button_pressed = true
		debug_minimap_toggle.toggled.connect(func(on: bool):
			if debug_minimap:
				debug_minimap.visible = on
		)

	if sens_slider:
		sens_slider.value_changed.connect(func(val: float): settings_sensitivity_changed.emit(val))

	if volume_slider:
		var master_idx := AudioServer.get_bus_index("Master")
		var initial_lin := 1.0
		if master_idx >= 0 and not AudioServer.is_bus_mute(master_idx):
			initial_lin = clampf(db_to_linear(AudioServer.get_bus_volume_db(master_idx)), 0.0, 1.0)
		elif master_idx >= 0 and AudioServer.is_bus_mute(master_idx):
			initial_lin = 0.0
		volume_slider.value = initial_lin
		_update_volume_label(initial_lin)
		volume_slider.value_changed.connect(_on_volume_slider_changed)

	if settings_button:
		settings_button.pressed.connect(toggle_settings)
	if resume_button:
		resume_button.pressed.connect(close_settings)
	if restart_button:
		restart_button.pressed.connect(func():
			close_settings()
			settings_restart_requested.emit()
		)
	if quit_button:
		quit_button.pressed.connect(func():
			if get_tree():
				get_tree().quit()
		)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		set_debug_panel_visible(not (debug_panel.visible if debug_panel else false))


func set_debug_panel_visible(show_panel: bool) -> void:
	if debug_panel:
		debug_panel.visible = show_panel
	if debug_toggle:
		debug_toggle.set_pressed_no_signal(show_panel)


func _process(delta: float) -> void:
	if _prompt_hide_timer > 0.0:
		_prompt_hide_timer -= delta
		if _prompt_hide_timer <= 0.0:
			_prompt_hide_timer = 0.0
			if center_prompt_label:
				center_prompt_label.text = ""
				center_prompt_label.visible = false

	if _fear_intensity > 0.01:
		_fear_time += delta
		var beat_freq := lerpf(6.0, 14.0, _fear_intensity)
		var pulse := pow(maxf(sin(_fear_time * beat_freq), 0.0), 2.0)
		if fear_vignette:
			var alpha := clampf(_fear_intensity * (0.14 + pulse * 0.24), 0.0, 0.45)
			fear_vignette.color = Color(0.65, 0.02, 0.03, alpha)
		if fear_warning_label:
			fear_warning_label.visible = _fear_intensity >= 0.35
			fear_warning_label.modulate = Color(1.0, 0.25, 0.2, 0.55 + pulse * 0.45)
	else:
		if fear_vignette and fear_vignette.color.a > 0.001:
			fear_vignette.color.a = move_toward(fear_vignette.color.a, 0.0, delta * 1.5)
		if fear_warning_label:
			fear_warning_label.visible = false


func _on_volume_slider_changed(val: float) -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, val <= 0.001)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(val, 0.0001)))
	_update_volume_label(val)


func _update_volume_label(val: float) -> void:
	if volume_label:
		volume_label.text = "Âm lượng tổng (%d%%):" % int(round(clampf(val, 0.0, 1.0) * 100.0))


func toggle_settings() -> void:
	if settings_modal == null:
		return
	if settings_modal.visible:
		close_settings()
	else:
		open_settings()


func open_settings() -> void:
	if settings_modal:
		settings_modal.visible = true
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state"):
		gm.set_state(gm.GameState.PAUSED)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_settings() -> void:
	if settings_modal:
		settings_modal.visible = false
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state") and int(gm.get("current_state")) == gm.GameState.PAUSED:
		gm.set_state(gm.GameState.PLAYING)
	settings_closed.emit()


func bind_minimap(chef: ChefController, mouse: MouseController) -> void:
	if debug_minimap:
		debug_minimap.bind_targets(chef, mouse)


func set_chase_fear(intensity: float) -> void:
	_fear_intensity = clampf(intensity, 0.0, 1.0)


func set_food_count(count: int, weight: float) -> void:
	if food_label:
		food_label.text = "Đồ ăn: %d | Nặng: %.1f" % [count, weight]


func sync_camera_mode_index(mode_idx: int) -> void:
	if camera_option and mode_idx >= 0 and mode_idx < camera_option.item_count:
		camera_option.selected = mode_idx


func sync_sensitivity_value(sens: float) -> void:
	if sens_slider:
		sens_slider.set_value_no_signal(sens)


func set_state_text(state_text: String) -> void:
	if state_label:
		state_label.text = "Trạng thái: " + state_text


func set_stamina(current: float, max_value: float, is_exhausted: bool) -> void:
	if stamina_label:
		var suffix := " (Hết sức)" if is_exhausted else ""
		stamina_label.text = "Thể lực: %.1f / %.1f%s" % [current, max_value, suffix]
	for bar in [stamina_bar, compact_stamina_bar]:
		if bar:
			bar.max_value = maxf(max_value, 0.001)
			bar.value = clampf(current, 0.0, bar.max_value)
			bar.modulate = Color(1.0, 0.35, 0.35, 1.0) if is_exhausted else Color(0.45, 0.92, 0.55, 1.0)


func set_detection_info(loudness: float, detection_percent: float, zone_name: String, zone_multiplier: float) -> void:
	if loudness_label:
		loudness_label.text = "Độ ồn (Loudness): %.1f / 3.0 | Khu vực: %s (x%.2f)" % [loudness, zone_name, zone_multiplier]
	if detection_label:
		detection_label.text = "Nguy cơ bị phát hiện: %.1f%%" % detection_percent


func set_suspicion(suspicion: float, state_text: String) -> void:
	_current_suspicion = suspicion
	if suspicion_label:
		suspicion_label.text = "Nghi ngờ của Đầu bếp: %.1f%% — %s" % [suspicion, state_text]
	for bar in [suspicion_bar, chef_alert_bar]:
		if bar:
			bar.value = clampf(suspicion, 0.0, 100.0)
			if suspicion >= 100.0:
				bar.modulate = Color(1.0, 0.25, 0.25, 1.0)
			elif suspicion >= 75.0:
				bar.modulate = Color(1.0, 0.55, 0.2, 1.0)
			elif suspicion >= 30.0:
				bar.modulate = Color(1.0, 0.9, 0.25, 1.0)
			else:
				bar.modulate = Color(0.65, 1.0, 0.7, 1.0)
	_refresh_top_alert_badge()


func set_incident_count(count: int) -> void:
	if incident_label:
		if count > 3:
			incident_label.text = "Số lần khả nghi: %d (Cảnh giác gầm tủ!)" % count
			incident_label.modulate = Color(1.0, 0.55, 0.2, 1.0)
		else:
			incident_label.text = "Số lần khả nghi: %d" % count
			incident_label.modulate = Color(1.0, 1.0, 1.0, 1.0)


func set_chef_state(state_name: String) -> void:
	_current_chef_state = state_name
	if chef_state_label:
		chef_state_label.text = "Đầu bếp: " + state_name
	_refresh_top_alert_badge()


func _refresh_top_alert_badge() -> void:
	if chef_symbol_label == null or chef_alert_state_label == null:
		return
	chef_alert_state_label.text = _current_chef_state
	if _current_chef_state == "CHASE" or _current_chef_state == "GRAB_ATTEMPT" or _current_chef_state == "HIGH_GRAB_ATTEMPT" or _current_chef_state == "CHECK_HIDESPOT" or _current_chef_state == "HOLDING_PLAYER" or _current_suspicion >= 100.0:
		chef_symbol_label.text = "!"
		chef_symbol_label.modulate = Color(1.0, 0.22, 0.2, 1.0)
	elif _current_chef_state == "STUNNED":
		chef_symbol_label.text = "@.@"
		chef_symbol_label.modulate = Color(1.0, 0.68, 0.25, 1.0)
	elif _current_suspicion >= 75.0 or _current_chef_state == "CROSS_ROOM_SEARCH" or _current_chef_state == "SEARCH":
		chef_symbol_label.text = "?!"
		chef_symbol_label.modulate = Color(1.0, 0.58, 0.18, 1.0)
	elif _current_suspicion >= 30.0 or _current_chef_state == "INVESTIGATE":
		chef_symbol_label.text = "?"
		chef_symbol_label.modulate = Color(1.0, 0.9, 0.28, 1.0)
	else:
		chef_symbol_label.text = "—"
		chef_symbol_label.modulate = Color(0.75, 0.92, 0.78, 1.0)


func set_camera_mode_text(mode_text: String) -> void:
	if camera_mode_label:
		camera_mode_label.text = "Camera: " + mode_text


func set_prompt_text(text: String, auto_hide_after: float = 0.0) -> void:
	if prompt_label:
		prompt_label.text = text
	if center_prompt_label:
		center_prompt_label.text = text
		center_prompt_label.visible = not text.is_empty()
		_prompt_hide_timer = auto_hide_after if (auto_hide_after > 0.0 and not text.is_empty()) else 0.0


func set_hearing_zone(zone_text: String) -> void:
	if hearing_zone_label:
		hearing_zone_label.text = "Vùng nghe: " + zone_text
		if zone_text.find("Gần") >= 0:
			hearing_zone_label.modulate = Color(1.0, 0.35, 0.25, 1.0)
		elif zone_text.find("Xa") >= 0:
			hearing_zone_label.modulate = Color(1.0, 0.85, 0.3, 1.0)
		else:
			hearing_zone_label.modulate = Color(0.68, 0.92, 0.72, 1.0)


func set_caught_banner_visible(show_banner: bool) -> void:
	if caught_banner:
		caught_banner.visible = show_banner
