extends CanvasLayer
class_name PrototypeHUD
## Clean 4-region gameplay HUD with Settings modal, F3 hidden Debug panel, and Chase Fear heartbeat overlay.

signal settings_camera_mode_selected(mode_index: int)
signal settings_sensitivity_changed(value: float)
signal settings_restart_requested
signal settings_closed
signal settings_debug_camera_toggled(enabled: bool)
signal settings_debug_vision_toggled(enabled: bool)
signal pause_menu_requested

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
@onready var objective_status_label: Label = get_node_or_null("CleanHUD/BottomLeft/VBox/ObjectiveStatusLabel") as Label
@onready var bottom_left_panel: PanelContainer = $CleanHUD/BottomLeft
@onready var bottom_controls_hint: Label = get_node_or_null("CleanHUD/BottomControlsHint") as Label
@onready var top_center_alert: PanelContainer = $CleanHUD/TopCenterAlert
@onready var center_prompt_label: Label = $CleanHUD/CenterPrompt
@onready var chew_progress_bar: ProgressBar = $CleanHUD/ChewProgressBar
@onready var eavesdrop_panel: PanelContainer = $CleanHUD/EavesdropSubtitlePanel
@onready var eavesdrop_label: Label = $CleanHUD/EavesdropSubtitlePanel/EavesdropSubtitleLabel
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
var _eavesdrop_timer: float = 0.0
var _eavesdrop_alpha: float = 0.0
var _alert_panel_alpha: float = 0.0
var use_external_pause_menu: bool = true
var annoyance_debug_label: Label = null
var inventory_rings: MouseInventoryRingsUI = null
var _poison_overlay: Control = null
var _poison_blur_rect: ColorRect = null
var _poison_warning_label: Label = null
var _poison_target_intensity: float = 0.0
var _poison_current_intensity: float = 0.0
var _poison_warned: bool = false
var _poison_time: float = 0.0


func _ready() -> void:
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	if debug_panel:
		debug_panel.visible = false
	if bottom_left_panel:
		# Hide cluttered legacy stat panel — replaced by minimalist 3-circle inventory rings!
		bottom_left_panel.visible = false
	if settings_modal:
		settings_modal.visible = false
	if fear_vignette:
		fear_vignette.color = Color(0.55, 0.02, 0.02, 0.0)
	if fear_warning_label:
		fear_warning_label.visible = false

	_apply_amber_wood_theme()
	_setup_inventory_rings()
	_setup_poison_overlay()
	_ensure_annoyance_debug_label()
	set_hearing_zone("Ngoài tầm nghe")
	_refresh_bottom_controls_hint()
	var am_kb := get_node_or_null("/root/AudioManager")
	if am_kb and am_kb.has_signal("keybindings_changed") and not am_kb.keybindings_changed.is_connected(_refresh_bottom_controls_hint):
		am_kb.keybindings_changed.connect(_refresh_bottom_controls_hint)
	if am_kb and am_kb.has_signal("language_changed") and not am_kb.language_changed.is_connected(_on_language_changed):
		am_kb.language_changed.connect(_on_language_changed)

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
		debug_minimap_toggle.button_pressed = false
		if debug_minimap:
			debug_minimap.visible = false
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


func _setup_inventory_rings() -> void:
	inventory_rings = MouseInventoryRingsUI.new()
	inventory_rings.name = "MouseInventoryRingsUI"
	var clean_hud := get_node_or_null("CleanHUD")
	if clean_hud:
		clean_hud.add_child(inventory_rings)
	else:
		add_child(inventory_rings)


func add_inventory_item(icon: String, label: String) -> void:
	if inventory_rings:
		inventory_rings.add_item(icon, label)


func remove_inventory_item(label_substring: String) -> void:
	if inventory_rings:
		inventory_rings.remove_item_by_label(label_substring)


func clear_inventory_items() -> void:
	if inventory_rings:
		inventory_rings.clear_all()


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

	if _eavesdrop_timer > 0.0:
		_eavesdrop_timer = maxf(_eavesdrop_timer - delta, 0.0)
	_eavesdrop_alpha = 0.0
	if eavesdrop_panel:
		eavesdrop_panel.visible = false
		eavesdrop_panel.modulate.a = 0.0

	if top_center_alert:
		var show_alert := _current_suspicion >= 5.0 or _current_chef_state != "PATROL"
		_alert_panel_alpha = move_toward(_alert_panel_alpha, 1.0 if show_alert else 0.0, delta * 5.0)
		top_center_alert.visible = _alert_panel_alpha > 0.02
		top_center_alert.modulate.a = _alert_panel_alpha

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

	_poison_current_intensity = move_toward(_poison_current_intensity, _poison_target_intensity, delta * 4.0)
	if _poison_overlay:
		_poison_overlay.visible = _poison_current_intensity > 0.01
	if _poison_current_intensity > 0.01:
		_poison_time += delta
		if _poison_blur_rect and _poison_blur_rect.material is ShaderMaterial:
			var smat := _poison_blur_rect.material as ShaderMaterial
			smat.set_shader_parameter("intensity", _poison_current_intensity)
		if _poison_warning_label:
			# Hide spoiler "PHÔ MAI ĐỘC" text — subtle green blur vignette alone signals danger!
			_poison_warning_label.visible = false
	elif _poison_warning_label:
		_poison_warning_label.visible = false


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
	if use_external_pause_menu:
		pause_menu_requested.emit()
		return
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
		var gm := get_node_or_null("/root/GameManager")
		var quota := int(gm.get("good_ending_food_quota")) if gm else 5
		food_label.text = "🧀 Thức ăn: %d/%d | Nặng: %.1f" % [count, quota, weight]


func set_objective_status(has_key: bool, cheese_state: String) -> void:
	if objective_status_label:
		var key_str := "Đã có" if has_key else "Chưa có"
		objective_status_label.text = "👑 Phô Mai: %s | 🔑 Chìa đồng: %s" % [cheese_state, key_str]


func _apply_amber_wood_theme() -> void:
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.11, 0.07, 0.04, 0.88)
	panel_sb.border_color = Color(0.84, 0.62, 0.24, 0.90)
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(8)
	panel_sb.set_content_margin_all(10)
	for p in [bottom_left_panel]:
		if p:
			p.add_theme_stylebox_override("panel", panel_sb)
	# Legacy black-gold EavesdropSubtitlePanel disabled — all dialogue unified in minimalist SubconsciousVoiceSystem!
	if eavesdrop_panel:
		eavesdrop_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		eavesdrop_panel.visible = false
	# Minimalist borderless Chef Alert indicator (NO dark box, NO yellow border!)
	if top_center_alert:
		top_center_alert.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	if chef_alert_state_label:
		chef_alert_state_label.visible = debug_panel != null and debug_panel.visible
	# Minimalist 3-white-bar hamburger icon for Settings (FOCUS_NONE so Space jump NEVER opens Settings!)
	if settings_button:
		settings_button.focus_mode = Control.FOCUS_NONE
		settings_button.text = ""
		settings_button.tooltip_text = "Settings [ESC]"
		settings_button.custom_minimum_size = Vector2(44, 40)
		settings_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty_sb := StyleBoxEmpty.new()
		var hover_sb := StyleBoxFlat.new()
		hover_sb.bg_color = Color(1.0, 1.0, 1.0, 0.12)
		hover_sb.set_corner_radius_all(6)
		settings_button.add_theme_stylebox_override("normal", empty_sb)
		settings_button.add_theme_stylebox_override("hover", hover_sb)
		settings_button.add_theme_stylebox_override("pressed", hover_sb)
		settings_button.add_theme_stylebox_override("focus", empty_sb)
		if settings_button.get_node_or_null("HamburgerIcon") == null:
			var bars_box := VBoxContainer.new()
			bars_box.name = "HamburgerIcon"
			bars_box.set_anchors_preset(Control.PRESET_CENTER)
			bars_box.offset_left = -13.0
			bars_box.offset_right = 13.0
			bars_box.offset_top = -9.0
			bars_box.offset_bottom = 9.0
			bars_box.alignment = BoxContainer.ALIGNMENT_CENTER
			bars_box.add_theme_constant_override("separation", 5)
			bars_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for _bi in 3:
				var bar := ColorRect.new()
				bar.custom_minimum_size = Vector2(26, 2.5)
				bar.color = Color(0.96, 0.96, 0.96, 0.90)
				bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
				bars_box.add_child(bar)
			settings_button.add_child(bars_box)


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


func _ensure_annoyance_debug_label() -> void:
	if annoyance_debug_label != null:
		return
	var vbox := get_node_or_null("Panel/VBox") as VBoxContainer
	if vbox == null:
		return
	annoyance_debug_label = Label.new()
	annoyance_debug_label.name = "AnnoyanceDebugLabel"
	annoyance_debug_label.add_theme_font_size_override("font_size", 12)
	annoyance_debug_label.modulate = Color(1.0, 0.84, 0.48, 1.0)
	annoyance_debug_label.text = "Annoyed Lv 0 (0.00) | Patrol/Cook: 10/90% | Spd: x1.00 | Traps: 0/2"
	vbox.add_child(annoyance_debug_label)


func set_annoyance_debug_info(info: Dictionary) -> void:
	if annoyance_debug_label == null:
		_ensure_annoyance_debug_label()
	if annoyance_debug_label == null or info.is_empty():
		return
	var lvl := int(info.get("level", 0))
	var raw := float(info.get("raw", 0.0))
	var det := int(info.get("detections", 0))
	var chase_s := float(info.get("chase_seconds", 0.0))
	var food_g := float(info.get("food_grams", 0.0))
	var play_s := float(info.get("play_seconds", 0.0))
	var p_pct := int(round(float(info.get("patrol_ratio", 0.1)) * 100.0))
	var c_pct := int(round(float(info.get("cook_ratio", 0.9)) * 100.0))
	var spd := float(info.get("speed_mult", 1.0))
	var act_t := int(info.get("active_traps", 0))
	var max_t := int(info.get("max_traps", 2))
	annoyance_debug_label.text = "Annoyed Lv %d (%.2f) | Det:%d Chase:%.0fs Food:%.0fg Time:%.0fs | Patrol/Cook:%d/%d%% | Spd:x%.2f | Traps:%d/%d" % [
		lvl, raw, det, chase_s, food_g, play_s, p_pct, c_pct, spd, act_t, max_t
	]


func set_chef_state(state_name: String) -> void:
	_current_chef_state = state_name
	if chef_state_label:
		chef_state_label.text = "Đầu bếp: " + state_name
	_refresh_top_alert_badge()


func _refresh_top_alert_badge() -> void:
	if chef_symbol_label == null or chef_alert_state_label == null:
		return
	chef_alert_state_label.text = _current_chef_state
	chef_alert_state_label.visible = debug_panel != null and debug_panel.visible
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


func show_notification(msg: String, duration: float = 3.5) -> void:
	set_prompt_text(msg, duration)


func _on_language_changed(_lang: String) -> void:
	_refresh_bottom_controls_hint()


func _refresh_bottom_controls_hint() -> void:
	var am := get_node_or_null("/root/AudioManager")
	var is_en: bool = bool(am.call("is_english")) if (am and am.has_method("is_english")) else false
	if bottom_controls_hint != null:
		var base := "[E] Grab / Interact  •  [Q] Drop / Drag / Read / Chew / Escape  •  [Esc] Pause" if is_en else "[E] Nhặt / Tương tác  •  [Q] Thả / Kéo / Đọc / Gặm / Thoát  •  [Esc] Tạm dừng"
		bottom_controls_hint.text = str(am.call("format_prompt_text", base)) if (am and am.has_method("format_prompt_text")) else base
	if fear_warning_label != null:
		fear_warning_label.text = "⚠ RUN NOW! THE CHEF IS CHASING YOU!!" if is_en else "⚠ CHẠY NGAY! ĐẦU BẾP ĐANG ĐUỔI THEO!!"
	if caught_banner != null:
		caught_banner.text = "CAUGHT BY THE CHEF!!" if is_en else "BỊ ĐẦU BẾP TÓM RỒI!!"


func set_prompt_text(text: String, auto_hide_after: float = 0.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	var display_text := str(am.call("format_prompt_text", text)) if (am and am.has_method("format_prompt_text") and not text.is_empty()) else text
	if prompt_label:
		prompt_label.text = display_text
	if center_prompt_label:
		center_prompt_label.text = display_text
		center_prompt_label.visible = not display_text.is_empty()
		_prompt_hide_timer = auto_hide_after if (auto_hide_after > 0.0 and not display_text.is_empty()) else 0.0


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


func set_chew_progress(ratio: float) -> void:
	if chew_progress_bar:
		chew_progress_bar.visible = ratio > 0.005 and ratio < 1.0
		chew_progress_bar.value = clampf(ratio, 0.0, 1.0)


func show_eavesdrop_subtitle(_speaker: String, _line: String, duration: float = 4.6) -> void:
	# Kept only as silent timer state for test compatibility; never shows the legacy black-gold box.
	_eavesdrop_timer = maxf(duration, 1.0)
	if eavesdrop_panel:
		eavesdrop_panel.visible = false


func _setup_poison_overlay() -> void:
	_poison_overlay = Control.new()
	_poison_overlay.name = "PoisonWarningOverlay"
	_poison_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_poison_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poison_overlay.visible = false
	add_child(_poison_overlay)

	_poison_blur_rect = ColorRect.new()
	_poison_blur_rect.name = "PoisonBlurVignette"
	_poison_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_poison_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poison_blur_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * (3.5 * intensity);
	vec3 col = texture(SCREEN_TEXTURE, SCREEN_UV).rgb * 0.24;
	col += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(px.x, 0.0)).rgb * 0.12;
	col += texture(SCREEN_TEXTURE, SCREEN_UV - vec2(px.x, 0.0)).rgb * 0.12;
	col += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(0.0, px.y)).rgb * 0.12;
	col += texture(SCREEN_TEXTURE, SCREEN_UV - vec2(0.0, px.y)).rgb * 0.12;
	col += texture(SCREEN_TEXTURE, SCREEN_UV + px).rgb * 0.07;
	col += texture(SCREEN_TEXTURE, SCREEN_UV - px).rgb * 0.07;
	col += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(px.x, -px.y)).rgb * 0.07;
	col += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(-px.x, px.y)).rgb * 0.07;
	float d = distance(SCREEN_UV, vec2(0.5));
	float vig = smoothstep(0.24, 0.78, d) * intensity;
	vec3 toxic = mix(col, vec3(0.18, 0.52, 0.14), clamp(vig * 0.65, 0.0, 0.65));
	COLOR = vec4(toxic, clamp(intensity * 0.95, 0.0, 0.95));
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = sh
	smat.set_shader_parameter("intensity", 0.0)
	_poison_blur_rect.material = smat
	_poison_overlay.add_child(_poison_blur_rect)

	_poison_warning_label = Label.new()
	_poison_warning_label.name = "PoisonWarningLabel"
	_poison_warning_label.text = "☠ CẢNH BÁO CÓ ĐỘC! Phô mai gần đây đã bị tẩm độc — tránh xa!"
	_poison_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_poison_warning_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_poison_warning_label.offset_top = 86.0
	_poison_warning_label.offset_bottom = 124.0
	_poison_warning_label.add_theme_font_size_override("font_size", 20)
	_poison_warning_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.35, 1.0))
	_poison_warning_label.add_theme_color_override("font_outline_color", Color(0.05, 0.12, 0.04, 1.0))
	_poison_warning_label.add_theme_constant_override("outline_size", 5)
	_poison_warning_label.visible = false
	_poison_overlay.add_child(_poison_warning_label)


func set_poison_warning(intensity: float, warned: bool) -> void:
	_poison_target_intensity = clampf(intensity, 0.0, 1.0)
	_poison_warned = warned
