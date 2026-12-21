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

var is_open: bool = false
var is_settings_only: bool = false
var _note_viewer: NoteViewerUI = null
var _main_menu: MainMenu = null
var _syncing_ui: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	visible = false
	_apply_amber_wood_style()
	_populate_camera_options()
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
	if camera_option and mode_idx >= 0 and mode_idx < camera_option.item_count:
		camera_option.selected = mode_idx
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
	if restart_button: restart_button.visible = true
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
	if is_open:
		close_pause()
	else:
		open_pause()
	get_viewport().set_input_as_handled()


func _populate_camera_options() -> void:
	if camera_option == null:
		return
	camera_option.clear()
	camera_option.add_item("[1] Roblox Drag (Giữ Chuột Phải xoay)", 0)
	camera_option.add_item("[2] Smooth Turn (Lái xe mượt)", 1)
	camera_option.add_item("[3] Fixed 45° Delay", 2)
	camera_option.add_item("[4] Auto-Fix Behind", 3)
	camera_option.add_item("[5] Mouse Lock (Khóa chuột xoay tự do)", 4)
	camera_option.selected = 1


func _wire_controls() -> void:
	if camera_option:
		camera_option.item_selected.connect(func(idx: int):
			if _syncing_ui:
				return
			_play_click()
			camera_mode_selected.emit(idx)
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
	_syncing_ui = false


func _save_current_settings() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("save_settings"):
		var controls := {}
		if sens_slider:
			controls["mouse_sensitivity"] = sens_slider.value
		if camera_option:
			controls["camera_mode"] = camera_option.selected
		am.save_settings(controls)


func _play_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -5.0)


func _apply_amber_wood_style() -> void:
	var main_sb := StyleBoxFlat.new()
	main_sb.bg_color = Color(0.11, 0.07, 0.04, 0.94)
	main_sb.border_color = Color(0.84, 0.62, 0.24, 0.95)
	main_sb.set_border_width_all(3)
	main_sb.set_corner_radius_all(10)
	if root_panel:
		root_panel.add_theme_stylebox_override("panel", main_sb)
	if controls_panel:
		var sub_sb := StyleBoxFlat.new()
		sub_sb.bg_color = Color(0.16, 0.10, 0.06, 0.85)
		sub_sb.border_color = Color(0.68, 0.48, 0.18, 0.85)
		sub_sb.set_border_width_all(2)
		sub_sb.set_corner_radius_all(8)
		sub_sb.set_content_margin_all(10)
		controls_panel.add_theme_stylebox_override("panel", sub_sb)
