extends CanvasLayer
class_name PauseMenu
## Unified Amber Wood Pause & Settings Menu.
## Saves audio & camera settings to user://settings.cfg via AudioManager and supports settings-only mode for MainMenu.

signal resumed
signal restart_requested
signal main_menu_requested
signal settings_closed_only
signal camera_mode_selected(mode_idx: int)
signal sensitivity_changed(val: float)
signal debug_panel_toggled(on: bool)
signal debug_camera_toggled(on: bool)
signal debug_vision_toggled(on: bool)
signal debug_minimap_toggled(on: bool)

@onready var root_panel: PanelContainer = $CenterContainer/Panel
@onready var title_label: Label = $CenterContainer/Panel/Margin/VBox/TitleLabel
@onready var camera_option: OptionButton = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/CameraOption
@onready var sens_label: Label = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/SensLabel
@onready var sens_slider: HSlider = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/SensSlider
@onready var master_label: Label = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/MasterRow/MasterLabel
@onready var master_slider: HSlider = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/MasterRow/MasterSlider
@onready var master_mute: CheckBox = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/MasterRow/MasterMute
@onready var sfx_label: Label = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/SfxRow/SfxLabel
@onready var sfx_slider: HSlider = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/SfxRow/SfxSlider
@onready var sfx_mute: CheckBox = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/SfxRow/SfxMute
@onready var bgm_label: Label = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/BgmRow/BgmLabel
@onready var bgm_slider: HSlider = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/BgmRow/BgmSlider
@onready var bgm_mute: CheckBox = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/BgmRow/BgmMute
@onready var debug_panel_toggle: CheckButton = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/DebugPanelToggle
@onready var debug_cam_toggle: CheckButton = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/DebugCamToggle
@onready var debug_vision_toggle: CheckButton = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/DebugVisionToggle
@onready var debug_minimap_toggle: CheckButton = $CenterContainer/Panel/Margin/VBox/Columns/LeftCol/DebugMinimapToggle

@onready var controls_panel: PanelContainer = $CenterContainer/Panel/Margin/VBox/Columns/RightCol/ControlsBox
@onready var action_row: HBoxContainer = $CenterContainer/Panel/Margin/VBox/ActionRow
@onready var resume_button: Button = $CenterContainer/Panel/Margin/VBox/ActionRow/ResumeButton
@onready var restart_button: Button = $CenterContainer/Panel/Margin/VBox/ActionRow/RestartButton
@onready var main_menu_button: Button = $CenterContainer/Panel/Margin/VBox/ActionRow/MainMenuButton
@onready var quit_button: Button = $CenterContainer/Panel/Margin/VBox/ActionRow/QuitButton
@onready var close_only_button: Button = $CenterContainer/Panel/Margin/VBox/ActionRow/CloseOnlyButton

const UI_TO_CAM_MODE: Array[int] = [0, 4, 1] # 0=Free Mouse(ORBIT), 1=Auto Lock(MOUSE_LOCK), 2=No Mouse(SMOOTH_TURN)

var is_open: bool = false
var is_settings_only: bool = false
var _note_viewer: NoteViewerUI = null
var _main_menu: MainMenu = null
var _syncing_ui: bool = false
var _voice_slider: HSlider = null
var _voice_label: Label = null
var _fullscreen_toggle: CheckButton = null
var _dev_debug_toggle: CheckButton = null


func _cam_mode_to_ui_idx(cam_mode: int) -> int:
	var idx := UI_TO_CAM_MODE.find(cam_mode)
	return idx if idx >= 0 else 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	visible = false
	_apply_dark_minimalist_style()
	_populate_camera_options()
	_build_extra_modern_settings()
	_wire_controls()
	_refresh_audio_ui_from_manager()


func set_external_guards(note_viewer: NoteViewerUI, main_menu: MainMenu) -> void:
	_note_viewer = note_viewer
	_main_menu = main_menu


var _camera_rig_ref: CameraRig = null


func apply_saved_settings(camera_rig: CameraRig) -> void:
	_camera_rig_ref = camera_rig
	var am := get_node_or_null("/root/AudioManager")
	if am == null or not am.has_method("get_cached_settings"):
		return
	var cfg: Dictionary = am.get_cached_settings()
	var sens := clampf(float(cfg.get("mouse_sensitivity", 0.0025)), 0.001, 0.006)
	var cam_mode := clampi(int(cfg.get("camera_mode", 1)), 0, 4)
	if camera_rig:
		camera_rig.mouse_sensitivity = sens
		camera_rig.set_camera_mode(cam_mode as CameraRig.CameraMode)
	sync_camera_controls(cam_mode, sens)
	_refresh_audio_ui_from_manager()


func sync_camera_controls(mode_idx: int, sens: float) -> void:
	_syncing_ui = true
	var ui_idx := _cam_mode_to_ui_idx(mode_idx)
	if camera_option and ui_idx >= 0 and ui_idx < camera_option.item_count:
		camera_option.selected = ui_idx
	if sens_slider:
		sens_slider.set_value_no_signal(sens)
	if sens_label:
		sens_label.text = "Độ nhạy chuột: %.4f" % sens
	_syncing_ui = false


func sync_debug_toggles(panel_on: bool, cam_on: bool, vision_on: bool, minimap_on: bool) -> void:
	if debug_panel_toggle:
		debug_panel_toggle.set_pressed_no_signal(panel_on)
	if debug_cam_toggle:
		debug_cam_toggle.set_pressed_no_signal(cam_on)
	if debug_vision_toggle:
		debug_vision_toggle.set_pressed_no_signal(vision_on)
	if debug_minimap_toggle:
		debug_minimap_toggle.set_pressed_no_signal(minimap_on)


func open_pause() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		var gs := int(gm.get("current_state"))
		if gs == gm.GameState.DEAD or gs == gm.GameState.ESCAPED:
			return
		gm.set_state(gm.GameState.PAUSED)
	is_settings_only = false
	is_open = true
	visible = true
	if title_label:
		title_label.text = "⏸ TẠM DỪNG & CÀI ĐẶT"
	if resume_button: resume_button.visible = true
	if restart_button: restart_button.visible = false
	if main_menu_button: main_menu_button.visible = true
	if quit_button: quit_button.visible = true
	if close_only_button: close_only_button.visible = false
	_refresh_audio_ui_from_manager()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func open_settings_only() -> void:
	is_settings_only = true
	is_open = true
	visible = true
	if title_label:
		title_label.text = "⚙ CÀI ĐẶT HỆ THỐNG"
	if resume_button: resume_button.visible = false
	if restart_button: restart_button.visible = false
	if main_menu_button: main_menu_button.visible = false
	if quit_button: quit_button.visible = false
	if close_only_button: close_only_button.visible = true
	_refresh_audio_ui_from_manager()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_pause() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	_save_current_settings()
	if is_settings_only:
		is_settings_only = false
		settings_closed_only.emit()
		return
	if get_tree():
		get_tree().paused = false
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state") and int(gm.get("current_state")) == gm.GameState.PAUSED:
		gm.set_state(gm.GameState.PLAYING)
	if _camera_rig_ref and is_instance_valid(_camera_rig_ref) and _camera_rig_ref.has_method("sync_mouse_capture_state"):
		_camera_rig_ref.call_deferred("sync_mouse_capture_state")
	resumed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var is_f11: bool = event.physical_keycode == KEY_F11
		var is_alt_enter: bool = event.alt_pressed and (event.physical_keycode == KEY_ENTER or event.physical_keycode == KEY_KP_ENTER)
		if is_f11 or is_alt_enter:
			var vp_fs := get_viewport()
			if vp_fs:
				vp_fs.set_input_as_handled()
			_toggle_fullscreen()
			return
	var pressed_esc: bool = event.is_action_pressed("pause") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE)
	if not pressed_esc:
		return
	if _note_viewer and _note_viewer.is_open:
		return
	if _main_menu and _main_menu.visible and not is_open:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		var gs := int(gm.get("current_state"))
		if gs == gm.GameState.DEAD or gs == gm.GameState.ESCAPED:
			return
	var vp := get_viewport()
	if vp:
		vp.set_input_as_handled()
	if is_open:
		close_pause()
	else:
		open_pause()


func _populate_camera_options() -> void:
	if camera_option == null:
		return
	camera_option.clear()
	camera_option.add_item("Free Mouse — Right-Click to Lock", 0)
	camera_option.add_item("Auto Lock Mouse", 1)
	camera_option.add_item("No Mouse (Auto-Follow)", 2)
	camera_option.selected = 0


func _build_extra_modern_settings() -> void:
	var left_col := get_node_or_null("CenterContainer/Panel/Margin/VBox/Columns/LeftCol") as VBoxContainer
	if left_col == null:
		return

	# 1. Voice Volume slider (bus "Voice")
	var v_row := HBoxContainer.new()
	v_row.name = "VoiceRow"
	_voice_label = Label.new()
	_voice_label.text = "Giọng dẫn truyện (100%)"
	_voice_label.custom_minimum_size = Vector2(185, 0)
	v_row.add_child(_voice_label)
	_voice_slider = HSlider.new()
	_voice_slider.min_value = 0.0
	_voice_slider.max_value = 1.0
	_voice_slider.step = 0.05
	_voice_slider.value = 1.0
	_voice_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voice_slider.value_changed.connect(func(val: float):
		if _voice_label:
			_voice_label.text = "Giọng dẫn truyện (%d%%)" % int(round(val * 100.0))
		var v_idx := AudioServer.get_bus_index("Voice")
		if v_idx >= 0:
			AudioServer.set_bus_mute(v_idx, val <= 0.001)
			AudioServer.set_bus_volume_db(v_idx, linear_to_db(maxf(val, 0.0001)))
	)
	v_row.add_child(_voice_slider)
	left_col.add_child(v_row)

	# 2. Fullscreen toggle
	_fullscreen_toggle = CheckButton.new()
	_fullscreen_toggle.text = "Toàn màn hình (F11 / Fullscreen)"
	_fullscreen_toggle.button_pressed = _is_currently_fullscreen()
	_fullscreen_toggle.toggled.connect(func(on: bool):
		if _syncing_ui:
			return
		_apply_fullscreen(on)
	)
	left_col.add_child(_fullscreen_toggle)

	# 3. Fold the 4 legacy debug toggles behind a clean collapsible Developer Debug toggle!
	_dev_debug_toggle = CheckButton.new()
	_dev_debug_toggle.text = "Developer Debug Tools"
	_dev_debug_toggle.button_pressed = false
	left_col.add_child(_dev_debug_toggle)
	var dbg_nodes := [debug_panel_toggle, debug_cam_toggle, debug_vision_toggle, debug_minimap_toggle]
	for dn in dbg_nodes:
		if dn:
			dn.visible = false
	_dev_debug_toggle.toggled.connect(func(show_dbg: bool):
		for dn in dbg_nodes:
			if dn:
				dn.visible = show_dbg
	)


func _wire_controls() -> void:
	if camera_option:
		camera_option.item_selected.connect(func(ui_idx: int):
			if _syncing_ui:
				return
			_play_click()
			var real_mode: int = UI_TO_CAM_MODE[clampi(ui_idx, 0, UI_TO_CAM_MODE.size() - 1)]
			camera_mode_selected.emit(real_mode)
			_save_current_settings()
		)
	if sens_slider:
		sens_slider.value_changed.connect(func(val: float):
			if sens_label:
				sens_label.text = "Độ nhạy chuột: %.4f" % val
			if _syncing_ui:
				return
			sensitivity_changed.emit(val)
			_save_current_settings()
		)

	_wire_bus_row("Master", master_slider, master_mute, master_label, "Tổng")
	_wire_bus_row("SFX", sfx_slider, sfx_mute, sfx_label, "SFX")
	_wire_bus_row("BGM", bgm_slider, bgm_mute, bgm_label, "Nhạc nền")

	if debug_panel_toggle:
		debug_panel_toggle.toggled.connect(func(on: bool): debug_panel_toggled.emit(on))
	if debug_cam_toggle:
		debug_cam_toggle.toggled.connect(func(on: bool): debug_camera_toggled.emit(on))
	if debug_vision_toggle:
		debug_vision_toggle.toggled.connect(func(on: bool): debug_vision_toggled.emit(on))
	if debug_minimap_toggle:
		debug_minimap_toggle.toggled.connect(func(on: bool): debug_minimap_toggled.emit(on))

	if resume_button:
		resume_button.pressed.connect(func():
			_play_click()
			close_pause()
		)
	if close_only_button:
		close_only_button.pressed.connect(func():
			_play_click()
			close_pause()
		)
	if restart_button:
		restart_button.pressed.connect(func():
			_play_click()
			is_open = false
			visible = false
			_save_current_settings()
			restart_requested.emit()
		)
	if main_menu_button:
		main_menu_button.pressed.connect(func():
			_play_click()
			is_open = false
			visible = false
			_save_current_settings()
			main_menu_requested.emit()
		)
	if quit_button:
		quit_button.pressed.connect(func():
			_play_click()
			_save_current_settings()
			if get_tree() and DisplayServer.get_name() != "headless":
				get_tree().quit()
		)


func _wire_bus_row(bus_name: String, slider: HSlider, mute_cb: CheckBox, lbl: Label, title_vn: String) -> void:
	if slider:
		slider.value_changed.connect(func(val: float):
			if lbl:
				lbl.text = "%s (%d%%)" % [title_vn, int(round(val * 100.0))]
			if _syncing_ui:
				return
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("set_bus_volume"):
				am.set_bus_volume(bus_name, val)
			if mute_cb:
				mute_cb.set_pressed_no_signal(val <= 0.001)
			_save_current_settings()
		)
	if mute_cb:
		mute_cb.toggled.connect(func(muted: bool):
			if _syncing_ui:
				return
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("set_bus_muted"):
				am.set_bus_muted(bus_name, muted)
			_save_current_settings()
		)


func _refresh_audio_ui_from_manager() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	_syncing_ui = true
	var specs := [
		["Master", master_slider, master_mute, master_label, "Tổng"],
		["SFX", sfx_slider, sfx_mute, sfx_label, "SFX"],
		["BGM", bgm_slider, bgm_mute, bgm_label, "Nhạc nền"],
	]
	for sp in specs:
		var bname: String = sp[0]
		var sl: HSlider = sp[1]
		var cb: CheckBox = sp[2]
		var lb: Label = sp[3]
		var txt: String = sp[4]
		var vol := float(am.get_bus_volume(bname)) if am.has_method("get_bus_volume") else 1.0
		var muted := bool(am.is_bus_muted(bname)) if am.has_method("is_bus_muted") else false
		if sl:
			sl.set_value_no_signal(vol)
		if cb:
			cb.set_pressed_no_signal(muted)
		if lb:
			lb.text = "%s (%d%%)" % [txt, int(round(vol * 100.0))]
	if _fullscreen_toggle:
		_fullscreen_toggle.set_pressed_no_signal(_is_currently_fullscreen())
	_syncing_ui = false


func _is_currently_fullscreen() -> bool:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("is_fullscreen"):
		return bool(am.is_fullscreen())
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _apply_fullscreen(enabled: bool) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("set_fullscreen"):
		am.set_fullscreen(enabled)
	elif DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)
	if _fullscreen_toggle:
		_fullscreen_toggle.set_pressed_no_signal(enabled)
	_save_current_settings()


func _toggle_fullscreen() -> void:
	_apply_fullscreen(not _is_currently_fullscreen())


func _save_current_settings() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("save_settings"):
		var controls := {}
		if sens_slider:
			controls["mouse_sensitivity"] = sens_slider.value
		if camera_option:
			controls["camera_mode"] = UI_TO_CAM_MODE[clampi(camera_option.selected, 0, UI_TO_CAM_MODE.size() - 1)]
		if _fullscreen_toggle:
			controls["fullscreen"] = _fullscreen_toggle.button_pressed
		am.save_settings(controls)


func _play_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -5.0)


func _apply_dark_minimalist_style() -> void:
	# Sleek Hello-Neighbor Dark Minimalist style matching MainMenu.gd!
	var main_sb := StyleBoxFlat.new()
	main_sb.bg_color = Color(0.04, 0.04, 0.05, 0.92)
	main_sb.border_color = Color(1.0, 1.0, 1.0, 0.14)
	main_sb.set_border_width_all(1)
	main_sb.set_corner_radius_all(6)
	if root_panel:
		root_panel.add_theme_stylebox_override("panel", main_sb)
	if controls_panel:
		var sub_sb := StyleBoxFlat.new()
		sub_sb.bg_color = Color(0.08, 0.08, 0.10, 0.80)
		sub_sb.border_color = Color(1.0, 1.0, 1.0, 0.10)
		sub_sb.set_border_width_all(1)
		sub_sb.set_corner_radius_all(6)
		sub_sb.set_content_margin_all(12)
		controls_panel.add_theme_stylebox_override("panel", sub_sb)
		for child in controls_panel.find_children("*", "Label", true, false):
			var lbl := child as Label
			if lbl and lbl.text.length() > 35:
				lbl.text = (
					"WASD — Di chuyển\n" +
					"Ctrl — Chạy nhanh (Không tốn thể lực)\n" +
					"Shift — Cúi thấp / Lẻn gầm bàn\n" +
					"Space — Nhảy (Hỗ trợ Coyote Time)\n" +
					"E — Nhặt / Đẩy / Tương tác gần nhất\n" +
					"Q — Thả đồ đang ngậm\n" +
					"Alt — Thả chuột tạm (ở chế độ Auto Lock)\n" +
					"F11 / Alt+Enter — Bật/tắt Toàn màn hình\n" +
					"Esc — Tạm dừng / Cài đặt"
				)
				break
