extends CanvasLayer
class_name PauseMenu
## Minimalist Dark Frosted-Blur Settings & Pause Menu (4 Tabs: SOUND, GRAPHIC, GAMEPLAY, MENU).
## Zero bulky panels — matches MainMenu's clean dark typography aesthetic.
## Saves all audio, graphics & gameplay settings via AudioManager (user://settings.cfg)
## and preserves 100% signal/API compatibility with Main.gd and run_all_tests.gd.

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

const BLUR_SHADER: Shader = preload("res://shaders/ui_blur_dark.gdshader")
const UI_TO_CAM_MODE: Array[int] = [4, 0, 1] # 0=Auto Lock(MOUSE_LOCK), 1=Free Mouse(ORBIT), 2=No Mouse(SMOOTH_TURN)

# Public controls (kept directly wired to real UI nodes for run_all_tests.gd & Main.gd!)
var camera_option: OptionButton = null
var sens_slider: HSlider = null
var debug_panel_toggle: CheckButton = null
var debug_cam_toggle: CheckButton = null
var debug_vision_toggle: CheckButton = null
var debug_minimap_toggle: CheckButton = null

var is_open: bool = false
var is_settings_only: bool = false

var _note_viewer: NoteViewerUI = null
var _main_menu: MainMenu = null
var _camera_rig_ref: CameraRig = null
var _syncing_ui: bool = false
var _active_tab: String = "sound"

# Header & Navigation
var _header_label: Label = null
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}

# SOUND controls
var _master_slider: HSlider = null
var _master_val: Label = null
var _bgm_slider: HSlider = null
var _bgm_val: Label = null
var _sfx_slider: HSlider = null
var _sfx_val: Label = null
var _voice_slider: HSlider = null
var _voice_val: Label = null
var _mute_all_btn: CheckButton = null

# GRAPHIC controls
var _preset_opt: OptionButton = null
var _fullscreen_btn: CheckButton = null
var _render_dist_slider: HSlider = null
var _render_dist_val: Label = null
var _meshes_btn: CheckButton = null
var _shadows_btn: CheckButton = null
var _glow_btn: CheckButton = null
var _vsync_btn: CheckButton = null

# GAMEPLAY controls
var _sens_val: Label = null
var _fov_slider: HSlider = null
var _fov_val: Label = null
var _shake_slider: HSlider = null
var _shake_val: Label = null
var _dev_debug_btn: CheckButton = null
var _dev_debug_box: VBoxContainer = null
var _keybind_buttons: Dictionary = {}
var _listening_action: String = ""

# Cached runtime values
var _voice_volume: float = 1.0
var _graphics_preset: int = 2
var _render_distance: float = 55.0
var _detailed_meshes: bool = true
var _shadows_enabled: bool = true
var _glow_enabled: bool = true
var _vsync_enabled: bool = true
var _camera_fov: float = 82.0
var _camera_shake: float = 1.0
var _light_default_shadows: Dictionary = {}


func _cam_mode_to_ui_idx(cam_mode: int) -> int:
	var idx := UI_TO_CAM_MODE.find(cam_mode)
	return idx if idx >= 0 else 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	visible = false
	_build_minimalist_ui()
	_refresh_all_ui_from_manager()
	_switch_tab("sound")
	var win := get_window()
	if win and not win.focus_exited.is_connected(_on_window_focus_lost):
		win.focus_exited.connect(_on_window_focus_lost)


func set_external_guards(note_viewer: NoteViewerUI, main_menu: MainMenu) -> void:
	_note_viewer = note_viewer
	_main_menu = main_menu


func apply_saved_settings(camera_rig: CameraRig) -> void:
	_camera_rig_ref = camera_rig
	var am := get_node_or_null("/root/AudioManager")
	if am == null or not am.has_method("get_cached_settings"):
		return
	var cfg: Dictionary = am.get_cached_settings()
	var sens := clampf(float(cfg.get("mouse_sensitivity", 0.0025)), 0.001, 0.006)
	var cam_mode := clampi(int(cfg.get("camera_mode", 4)), 0, 4)
	_voice_volume = clampf(float(cfg.get("voice_volume", 1.0)), 0.0, 1.0)
	_graphics_preset = clampi(int(cfg.get("graphics_preset", 2)), 0, 2)
	_render_distance = clampf(float(cfg.get("render_distance", 55.0)), 15.0, 80.0)
	_detailed_meshes = bool(cfg.get("detailed_meshes", true))
	_shadows_enabled = bool(cfg.get("shadows", true))
	_glow_enabled = bool(cfg.get("glow", true))
	_vsync_enabled = bool(cfg.get("vsync", true))
	_camera_fov = clampf(float(cfg.get("camera_fov", 82.0)), 70.0, 100.0)
	_camera_shake = clampf(float(cfg.get("camera_shake", 1.0)), 0.0, 1.0)

	if camera_rig:
		camera_rig.mouse_sensitivity = sens
		camera_rig.set_camera_mode(cam_mode as CameraRig.CameraMode)
		camera_rig._base_fov = _camera_fov
		camera_rig.shake_strength = _camera_shake
		if camera_rig.camera:
			camera_rig.camera.fov = _camera_fov
	sync_camera_controls(cam_mode, sens)
	_refresh_all_ui_from_manager()
	call_deferred("_apply_graphics_to_world")


func sync_camera_controls(mode_idx: int, sens: float) -> void:
	_syncing_ui = true
	var ui_idx := _cam_mode_to_ui_idx(mode_idx)
	if camera_option and ui_idx >= 0 and ui_idx < camera_option.item_count:
		camera_option.selected = ui_idx
	if sens_slider:
		sens_slider.set_value_no_signal(sens)
	if _sens_val:
		_sens_val.text = "%.2fx" % (sens / 0.0025)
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


func _notification(what: int) -> void:
	if what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT or what == Window.NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_on_window_focus_lost()


func _on_window_focus_lost() -> void:
	# Alt-Tab / Window Focus Loss: reset stuck Alt key and auto-open Settings Pause while playing!
	if _camera_rig_ref and is_instance_valid(_camera_rig_ref) and _camera_rig_ref.has_method("reset_input_locks"):
		_camera_rig_ref.reset_input_locks()
	if DisplayServer.get_name() == "headless" or is_open:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or int(gm.get("current_state")) != gm.GameState.PLAYING:
		return
	# Skip if MainMenu, DeathMenu, EndingScreen, or NoteViewerUI is currently open
	var root_sc := get_tree().current_scene if get_tree() else null
	if root_sc:
		for n_name in ["MainMenu", "DeathMenu", "EndingScreen", "NoteViewerUI"]:
			var ui_n := root_sc.find_child(n_name, true, false)
			if ui_n and "visible" in ui_n and bool(ui_n.get("visible")):
				return
	open_pause()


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
	if _header_label:
		_header_label.text = "PAUSED"
	var menu_btn := _tab_buttons.get("menu") as Button
	if menu_btn:
		menu_btn.text = "MENU"
	_refresh_all_ui_from_manager()
	_switch_tab(_active_tab)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func open_settings_only() -> void:
	is_settings_only = true
	is_open = true
	visible = true
	if _header_label:
		_header_label.text = "SETTINGS"
	var menu_btn := _tab_buttons.get("menu") as Button
	if menu_btn:
		menu_btn.text = "← BACK"
	_refresh_all_ui_from_manager()
	_switch_tab("sound" if _active_tab == "menu" else _active_tab)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_pause() -> void:
	if not is_open:
		return
	_cancel_keybind_listen()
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
	if _camera_rig_ref and is_instance_valid(_camera_rig_ref):
		if _camera_rig_ref.has_method("reset_input_locks"):
			_camera_rig_ref.reset_input_locks()
		if _camera_rig_ref.has_method("sync_mouse_capture_state"):
			_camera_rig_ref.sync_mouse_capture_state()
			_camera_rig_ref.call_deferred("sync_mouse_capture_state")
	resumed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and not _listening_action.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			var kb_ev := event as InputEventKey
			var vp_kb := get_viewport()
			if vp_kb:
				vp_kb.set_input_as_handled()
			if kb_ev.physical_keycode == KEY_ESCAPE:
				_cancel_keybind_listen()
				return
			var kc := int(kb_ev.physical_keycode) if kb_ev.physical_keycode != KEY_NONE else int(kb_ev.keycode)
			if kc > 0:
				var am_kb := get_node_or_null("/root/AudioManager")
				if am_kb and am_kb.has_method("set_action_key"):
					am_kb.set_action_key(_listening_action, kc)
				_play_click()
			_listening_action = ""
			_refresh_keybind_buttons()
			return
		elif event is InputEventMouseButton and event.pressed:
			_cancel_keybind_listen()
			return

	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_F11 or (k.physical_keycode == KEY_ENTER and k.alt_pressed):
			var am_fs := get_node_or_null("/root/AudioManager")
			if am_fs and am_fs.has_method("set_fullscreen") and am_fs.has_method("is_fullscreen"):
				var next_fs: bool = not bool(am_fs.is_fullscreen())
				am_fs.set_fullscreen(next_fs)
				_syncing_ui = true
				if _fullscreen_btn:
					_fullscreen_btn.set_pressed_no_signal(next_fs)
				_syncing_ui = false
				_save_current_settings()
				var vp_fs := get_viewport()
				if vp_fs:
					vp_fs.set_input_as_handled()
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


# ============================================================================
# MINIMALIST DARK FROSTED-BLUR UI BUILDER
# ============================================================================
func _build_minimalist_ui() -> void:
	# 1. Fullscreen Frosted Dark Blur Backdrop
	var backdrop := ColorRect.new()
	backdrop.name = "FrostedBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.024, 0.032, 0.84)
	if DisplayServer.get_name() != "headless":
		var smat := ShaderMaterial.new()
		smat.shader = BLUR_SHADER
		backdrop.material = smat
	add_child(backdrop)

	# 2. Centered Spacious Layout (NO heavy frame box — floating cleanly over blurred dark screen!)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 96)
	margin.add_theme_constant_override("margin_right", 96)
	margin.add_theme_constant_override("margin_top", 72)
	margin.add_theme_constant_override("margin_bottom", 64)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 24)
	margin.add_child(root_vbox)

	# Top Minimalist Header
	_header_label = Label.new()
	_header_label.text = "SETTINGS"
	_header_label.add_theme_font_size_override("font_size", 34)
	_header_label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92, 0.96))
	root_vbox.add_child(_header_label)

	var top_line := ColorRect.new()
	top_line.custom_minimum_size = Vector2(0, 1)
	top_line.color = Color(1.0, 1.0, 1.0, 0.14)
	root_vbox.add_child(top_line)

	# Main 2-Column Area (Left Tabs | Thin Line | Right Content)
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 44)
	root_vbox.add_child(body_hbox)

	# Left Sidebar: 4 Clean Text Categories
	var nav_col := VBoxContainer.new()
	nav_col.custom_minimum_size = Vector2(210, 0)
	nav_col.add_theme_constant_override("separation", 10)
	body_hbox.add_child(nav_col)

	var tab_defs := [
		["sound", "SOUND"],
		["graphic", "GRAPHIC"],
		["gameplay", "GAMEPLAY"],
		["menu", "MENU"],
	]
	for td in tab_defs:
		var tid: String = td[0]
		var tlabel: String = td[1]
		var tbtn := _make_minimal_nav_button(tlabel)
		tbtn.pressed.connect(func():
			_play_click()
			if tid == "menu" and is_settings_only:
				close_pause()
			else:
				_switch_tab(tid)
		)
		nav_col.add_child(tbtn)
		_tab_buttons[tid] = tbtn

	var nav_spacer := Control.new()
	nav_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_col.add_child(nav_spacer)

	var esc_hint := Label.new()
	esc_hint.text = "[ESC] Close  •  [F11] Fullscreen"
	esc_hint.add_theme_font_size_override("font_size", 13)
	esc_hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.78, 0.55))
	nav_col.add_child(esc_hint)

	# Hairline Vertical Divider
	var v_line := ColorRect.new()
	v_line.custom_minimum_size = Vector2(1, 0)
	v_line.color = Color(1.0, 1.0, 1.0, 0.12)
	body_hbox.add_child(v_line)

	# Right Content Scroll Container (clean, spacious)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_hbox.add_child(scroll)

	var page_holder := VBoxContainer.new()
	page_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_holder.custom_minimum_size = Vector2(520, 0)
	scroll.add_child(page_holder)

	_build_sound_page(page_holder)
	_build_graphic_page(page_holder)
	_build_gameplay_page(page_holder)
	_build_menu_page(page_holder)


func _build_sound_page(parent: VBoxContainer) -> void:
	var page := _make_page("sound", parent)

	var m_row := _add_slider_row(page, "Master Volume", 0.0, 1.0, 0.05, 1.0)
	_master_slider = m_row["slider"]
	_master_val = m_row["val"]
	_master_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("set_bus_volume"):
			am.set_bus_volume("Master", v)
		_master_val.text = "%d%%" % int(round(v * 100.0))
		_save_current_settings()
	)

	var bgm_row := _add_slider_row(page, "Music (BGM)", 0.0, 1.0, 0.05, 0.75)
	_bgm_slider = bgm_row["slider"]
	_bgm_val = bgm_row["val"]
	_bgm_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("set_bus_volume"):
			am.set_bus_volume("BGM", v)
		_bgm_val.text = "%d%%" % int(round(v * 100.0))
		_save_current_settings()
	)

	var sfx_row := _add_slider_row(page, "Sound Effects (SFX)", 0.0, 1.0, 0.05, 1.0)
	_sfx_slider = sfx_row["slider"]
	_sfx_val = sfx_row["val"]
	_sfx_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("set_bus_volume"):
			am.set_bus_volume("SFX", v)
		_sfx_val.text = "%d%%" % int(round(v * 100.0))
		_save_current_settings()
	)

	var v_row := _add_slider_row(page, "Narrator & Voices", 0.0, 1.0, 0.05, 1.0)
	_voice_slider = v_row["slider"]
	_voice_val = v_row["val"]
	_voice_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		_voice_volume = v
		var v_idx := AudioServer.get_bus_index("Voice")
		if v_idx >= 0:
			AudioServer.set_bus_mute(v_idx, v <= 0.001)
			AudioServer.set_bus_volume_db(v_idx, linear_to_db(maxf(v, 0.0001)))
		_voice_val.text = "%d%%" % int(round(v * 100.0))
		_save_current_settings()
	)

	_mute_all_btn = _add_toggle_row(page, "Mute All Audio", false)
	_mute_all_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("set_bus_muted"):
			am.set_bus_muted("Master", on)
		_save_current_settings()
	)


func _build_graphic_page(parent: VBoxContainer) -> void:
	var page := _make_page("graphic", parent)

	_preset_opt = _add_option_row(page, "Graphics Quality", ["Low (Fastest)", "Medium", "High (Default)"])
	_preset_opt.selected = 2
	_preset_opt.item_selected.connect(func(idx: int):
		if _syncing_ui: return
		_play_click()
		_apply_graphics_preset(idx)
	)

	_fullscreen_btn = _add_toggle_row(page, "Fullscreen (Borderless)", true)
	_fullscreen_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("set_fullscreen"):
			am.set_fullscreen(on)
		elif DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
		_save_current_settings()
	)

	var rd_row := _add_slider_row(page, "Render Distance", 15.0, 80.0, 5.0, 55.0)
	_render_dist_slider = rd_row["slider"]
	_render_dist_val = rd_row["val"]
	_render_dist_val.text = "55m"
	_render_dist_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		_render_distance = v
		_render_dist_val.text = "%dm" % int(round(v))
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_meshes_btn = _add_toggle_row(page, "Detailed 3D Meshes (Props)", true)
	_meshes_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_detailed_meshes = on
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_shadows_btn = _add_toggle_row(page, "3D Light Shadows (Keeps Mouse Shadow)", true)
	_shadows_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_shadows_enabled = on
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_glow_btn = _add_toggle_row(page, "Bloom & Glow", true)
	_glow_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_glow_enabled = on
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_vsync_btn = _add_toggle_row(page, "VSync", true)
	_vsync_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_vsync_enabled = on
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)
		_save_current_settings()
	)


func _build_gameplay_page(parent: VBoxContainer) -> void:
	var page := _make_page("gameplay", parent)

	camera_option = _add_option_row(page, "Mouse Control Mode", [
		"Auto Lock Mouse (Mặc định — Xoay không cần đè chuột)",
		"Free Mouse — Right-Click to Lock",
		"No Mouse (Auto-Follow)",
	])
	camera_option.selected = 0
	camera_option.item_selected.connect(func(idx: int):
		if _syncing_ui: return
		_play_click()
		var mapped: int = UI_TO_CAM_MODE[clampi(idx, 0, UI_TO_CAM_MODE.size() - 1)]
		camera_mode_selected.emit(mapped)
		_save_current_settings()
	)

	var s_row := _add_slider_row(page, "Mouse Sensitivity", 0.0010, 0.0060, 0.0002, 0.0025)
	sens_slider = s_row["slider"]
	_sens_val = s_row["val"]
	_sens_val.text = "1.00x"
	sens_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		_sens_val.text = "%.2fx" % (v / 0.0025)
		sensitivity_changed.emit(v)
		_save_current_settings()
	)

	var fov_row := _add_slider_row(page, "Camera FOV", 70.0, 100.0, 1.0, 82.0)
	_fov_slider = fov_row["slider"]
	_fov_val = fov_row["val"]
	_fov_val.text = "82°"
	_fov_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		_camera_fov = v
		_fov_val.text = "%d°" % int(round(v))
		if _camera_rig_ref and is_instance_valid(_camera_rig_ref):
			_camera_rig_ref._base_fov = v
			if _camera_rig_ref.camera:
				_camera_rig_ref.camera.fov = v
		_save_current_settings()
	)

	var sh_row := _add_slider_row(page, "Screen Shake", 0.0, 1.0, 0.05, 1.0)
	_shake_slider = sh_row["slider"]
	_shake_val = sh_row["val"]
	_shake_val.text = "100%"
	_shake_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		_camera_shake = v
		_shake_val.text = "%d%%" % int(round(v * 100.0))
		if _camera_rig_ref and is_instance_valid(_camera_rig_ref):
			_camera_rig_ref.shake_strength = v
		_save_current_settings()
	)

	# Collapsible Developer Debug section
	_dev_debug_btn = _add_toggle_row(page, "Developer Debug Tools", false)
	_dev_debug_box = VBoxContainer.new()
	_dev_debug_box.add_theme_constant_override("separation", 10)
	_dev_debug_box.visible = false
	page.add_child(_dev_debug_box)

	debug_panel_toggle = _add_toggle_row(_dev_debug_box, "   Debug HUD [F3]", false)
	debug_panel_toggle.toggled.connect(func(on: bool): debug_panel_toggled.emit(on))

	debug_cam_toggle = _add_toggle_row(_dev_debug_box, "   Overview Camera [F2]", false)
	debug_cam_toggle.toggled.connect(func(on: bool): debug_camera_toggled.emit(on))

	debug_vision_toggle = _add_toggle_row(_dev_debug_box, "   3D Vision & Sound [F4]", false)
	debug_vision_toggle.toggled.connect(func(on: bool): debug_vision_toggled.emit(on))

	debug_minimap_toggle = _add_toggle_row(_dev_debug_box, "   A* Grid Minimap [M]", false)
	debug_minimap_toggle.toggled.connect(func(on: bool): debug_minimap_toggled.emit(on))

	_dev_debug_btn.toggled.connect(func(on: bool):
		_dev_debug_box.visible = on
	)

	# Keybindings customization section
	var kb_sep := ColorRect.new()
	kb_sep.custom_minimum_size = Vector2(0, 1)
	kb_sep.color = Color(1.0, 1.0, 1.0, 0.14)
	page.add_child(kb_sep)

	var kb_header_row := HBoxContainer.new()
	kb_header_row.add_theme_constant_override("separation", 12)
	page.add_child(kb_header_row)

	var kb_title := Label.new()
	kb_title.text = "KEYBINDINGS (TÙY BIẾN PHÍM)"
	kb_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kb_title.add_theme_font_size_override("font_size", 16)
	kb_title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45, 0.96))
	kb_header_row.add_child(kb_title)

	var reset_kb_btn := Button.new()
	reset_kb_btn.name = "ResetKeybindsBtn"
	reset_kb_btn.text = "Mặc định / Reset"
	reset_kb_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reset_kb_btn.add_theme_font_size_override("font_size", 13)
	var reset_sb := StyleBoxFlat.new()
	reset_sb.bg_color = Color(1.0, 1.0, 1.0, 0.08)
	reset_sb.corner_radius_top_left = 4
	reset_sb.corner_radius_top_right = 4
	reset_sb.corner_radius_bottom_left = 4
	reset_sb.corner_radius_bottom_right = 4
	reset_sb.content_margin_left = 10.0
	reset_sb.content_margin_right = 10.0
	reset_sb.content_margin_top = 4.0
	reset_sb.content_margin_bottom = 4.0
	reset_kb_btn.add_theme_stylebox_override("normal", reset_sb)
	reset_kb_btn.add_theme_stylebox_override("hover", reset_sb)
	reset_kb_btn.pressed.connect(func():
		_play_click()
		_cancel_keybind_listen()
		var am_r := get_node_or_null("/root/AudioManager")
		if am_r and am_r.has_method("reset_keybindings_to_default"):
			am_r.reset_keybindings_to_default()
		_refresh_keybind_buttons()
	)
	kb_header_row.add_child(reset_kb_btn)

	var am_init := get_node_or_null("/root/AudioManager")
	var actions_list: Array = am_init.KEYBIND_ACTIONS if (am_init and "KEYBIND_ACTIONS" in am_init) else ["move_forward", "move_back", "move_left", "move_right", "jump", "crouch", "sprint", "interact", "env_interact", "climb_wire"]
	var labels_map: Dictionary = am_init.KEYBIND_LABELS if (am_init and "KEYBIND_LABELS" in am_init) else {}
	for act_raw in actions_list:
		var act := str(act_raw)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		page.add_child(row)

		var lbl := Label.new()
		lbl.text = str(labels_map.get(act, act))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.90, 0.90, 0.94, 0.90))
		row.add_child(lbl)

		var btn := Button.new()
		btn.name = "KeybindBtn_" + act
		btn.custom_minimum_size = Vector2(150, 32)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 14)
		var btn_sb := StyleBoxFlat.new()
		btn_sb.bg_color = Color(1.0, 1.0, 1.0, 0.08)
		btn_sb.border_color = Color(1.0, 1.0, 1.0, 0.16)
		btn_sb.border_width_left = 1
		btn_sb.border_width_right = 1
		btn_sb.border_width_top = 1
		btn_sb.border_width_bottom = 1
		btn_sb.corner_radius_top_left = 4
		btn_sb.corner_radius_top_right = 4
		btn_sb.corner_radius_bottom_left = 4
		btn_sb.corner_radius_bottom_right = 4
		btn.add_theme_stylebox_override("normal", btn_sb)
		btn.add_theme_stylebox_override("hover", btn_sb)
		btn.pressed.connect(func():
			_play_click()
			_begin_keybind_listen(act)
		)
		row.add_child(btn)
		_keybind_buttons[act] = btn

	_refresh_keybind_buttons()


func _begin_keybind_listen(action_name: String) -> void:
	_listening_action = action_name
	_refresh_keybind_buttons()


func _cancel_keybind_listen() -> void:
	if _listening_action.is_empty():
		return
	_listening_action = ""
	_refresh_keybind_buttons()


func _refresh_keybind_buttons() -> void:
	var am := get_node_or_null("/root/AudioManager")
	for act_key in _keybind_buttons.keys():
		var act := str(act_key)
		var btn := _keybind_buttons[act_key] as Button
		if btn == null or not is_instance_valid(btn):
			continue
		if _listening_action == act:
			btn.text = "Nhấn phím bất kỳ... [ESC]"
			btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30, 1.0))
		else:
			var key_txt: String = str(am.get_action_key_label(act)) if (am and am.has_method("get_action_key_label")) else "?"
			btn.text = "[ %s ]" % key_txt
			btn.add_theme_color_override("font_color", Color(0.95, 0.95, 0.97, 0.96))


func _build_menu_page(parent: VBoxContainer) -> void:
	var page := _make_page("menu", parent)

	var resume_btn := _make_minimal_nav_button("RESUME GAME")
	resume_btn.pressed.connect(func():
		_play_click()
		close_pause()
	)
	page.add_child(resume_btn)

	var main_btn := _make_minimal_nav_button("MAIN MENU")
	main_btn.pressed.connect(func():
		_play_click()
		_save_current_settings()
		is_open = false
		visible = false
		main_menu_requested.emit()
	)
	page.add_child(main_btn)

	var quit_btn := _make_minimal_nav_button("QUIT GAME")
	quit_btn.add_theme_color_override("font_color", Color(0.95, 0.52, 0.48, 0.92))
	quit_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.65, 0.60, 1.0))
	quit_btn.pressed.connect(func():
		_play_click()
		_save_current_settings()
		if get_tree() and DisplayServer.get_name() != "headless":
			get_tree().quit()
	)
	page.add_child(quit_btn)


# ============================================================================
# LIVE GRAPHICS ENGINE APPLICATION
# ============================================================================
func _apply_graphics_preset(preset_idx: int) -> void:
	_graphics_preset = clampi(preset_idx, 0, 2)
	match _graphics_preset:
		0: # Low (Fastest)
			_render_distance = 25.0
			_detailed_meshes = false
			_shadows_enabled = false
			_glow_enabled = false
		1: # Medium
			_render_distance = 40.0
			_detailed_meshes = true
			_shadows_enabled = false
			_glow_enabled = true
		_: # High
			_render_distance = 55.0
			_detailed_meshes = true
			_shadows_enabled = true
			_glow_enabled = true
	_syncing_ui = true
	if _render_dist_slider: _render_dist_slider.set_value_no_signal(_render_distance)
	if _render_dist_val: _render_dist_val.text = "%dm" % int(round(_render_distance))
	if _meshes_btn: _meshes_btn.set_pressed_no_signal(_detailed_meshes)
	if _shadows_btn: _shadows_btn.set_pressed_no_signal(_shadows_enabled)
	if _glow_btn: _glow_btn.set_pressed_no_signal(_glow_enabled)
	_syncing_ui = false
	_apply_graphics_to_world()
	_save_current_settings()


func _apply_graphics_to_world() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return

	# 1. Detailed 3D Meshes toggle (hides heavy KayKit decorative meshes while keeping colliders!)
	for n in tree.get_nodes_in_group("optional_detail_mesh"):
		if n is Node3D:
			(n as Node3D).visible = _detailed_meshes

	# 2. Walk scene for Camera3D (far), WorldEnvironment (glow & fog_depth_end), Light3D (shadows)
	_apply_graphics_recursive(tree.root)


func _apply_graphics_recursive(node: Node) -> void:
	if node is Camera3D:
		(node as Camera3D).far = maxf(_render_distance + 12.0, 28.0)
	elif node is WorldEnvironment:
		var env := (node as WorldEnvironment).environment
		if env:
			env.glow_enabled = _glow_enabled
			env.fog_depth_end = _render_distance
			env.fog_depth_begin = clampf(_render_distance * 0.25, 4.0, 18.0)
	elif node is Light3D:
		var l := node as Light3D
		var lid := l.get_instance_id()
		if not _light_default_shadows.has(lid):
			_light_default_shadows[lid] = l.shadow_enabled
		l.shadow_enabled = bool(_light_default_shadows[lid]) and _shadows_enabled
	for child in node.get_children():
		_apply_graphics_recursive(child)


# ============================================================================
# UI HELPERS & SETTINGS SYNC
# ============================================================================
func _make_page(tab_id: String, parent: VBoxContainer) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = "Page_" + tab_id
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 18)
	page.visible = false
	parent.add_child(page)
	_tab_pages[tab_id] = page
	return page


func _switch_tab(tab_id: String) -> void:
	_active_tab = tab_id
	for tid in _tab_pages.keys():
		var p := _tab_pages[tid] as Control
		if p:
			p.visible = (tid == tab_id)
	for tid in _tab_buttons.keys():
		var b := _tab_buttons[tid] as Button
		if b == null:
			continue
		var is_cur: bool = (tid == tab_id)
		var base_label: String = "← BACK" if (tid == "menu" and is_settings_only) else str(tid).to_upper()
		b.text = ("▸  " + base_label) if is_cur else ("    " + base_label)
		b.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84, 1.0) if is_cur else Color(0.76, 0.76, 0.78, 0.75))


func _make_minimal_nav_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = "    " + label_text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(200, 44)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color(0.78, 0.78, 0.80, 0.78))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.90, 0.55, 1.0))
	var empty_sb := StyleBoxEmpty.new()
	empty_sb.content_margin_left = 6.0
	empty_sb.content_margin_top = 8.0
	empty_sb.content_margin_bottom = 8.0
	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = Color(1.0, 1.0, 1.0, 0.06)
	hover_sb.corner_radius_top_left = 4
	hover_sb.corner_radius_top_right = 4
	hover_sb.corner_radius_bottom_left = 4
	hover_sb.corner_radius_bottom_right = 4
	hover_sb.content_margin_left = 10.0
	hover_sb.content_margin_top = 8.0
	hover_sb.content_margin_bottom = 8.0
	btn.add_theme_stylebox_override("normal", empty_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	return btn


func _add_slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, init_v: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(250, 0)
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94, 0.92))
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = init_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)

	var val_lbl := Label.new()
	val_lbl.text = "%d%%" % int(round(init_v * 100.0))
	val_lbl.custom_minimum_size = Vector2(64, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 16)
	val_lbl.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78, 0.88))
	row.add_child(val_lbl)

	return {"slider": sl, "val": val_lbl}


func _add_toggle_row(parent: VBoxContainer, label_text: String, init_on: bool) -> CheckButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94, 0.92))
	row.add_child(lbl)

	var cb := CheckButton.new()
	cb.button_pressed = init_on
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(cb)
	return cb


func _add_option_row(parent: VBoxContainer, label_text: String, items: Array[String]) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(250, 0)
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94, 0.92))
	row.add_child(lbl)

	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opt.add_theme_font_size_override("font_size", 15)
	for it in items:
		opt.add_item(it)
	var opt_sb := StyleBoxFlat.new()
	opt_sb.bg_color = Color(1.0, 1.0, 1.0, 0.08)
	opt_sb.corner_radius_top_left = 4
	opt_sb.corner_radius_top_right = 4
	opt_sb.corner_radius_bottom_left = 4
	opt_sb.corner_radius_bottom_right = 4
	opt_sb.content_margin_left = 12.0
	opt_sb.content_margin_right = 12.0
	opt_sb.content_margin_top = 6.0
	opt_sb.content_margin_bottom = 6.0
	opt.add_theme_stylebox_override("normal", opt_sb)
	opt.add_theme_stylebox_override("hover", opt_sb)
	row.add_child(opt)
	return opt


func _refresh_all_ui_from_manager() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	_syncing_ui = true
	if am.has_method("get_bus_volume") and am.has_method("is_bus_muted"):
		var mv: float = am.get_bus_volume("Master")
		var bv: float = am.get_bus_volume("BGM")
		var sv: float = am.get_bus_volume("SFX")
		if _master_slider: _master_slider.set_value_no_signal(mv)
		if _master_val: _master_val.text = "%d%%" % int(round(mv * 100.0))
		if _bgm_slider: _bgm_slider.set_value_no_signal(bv)
		if _bgm_val: _bgm_val.text = "%d%%" % int(round(bv * 100.0))
		if _sfx_slider: _sfx_slider.set_value_no_signal(sv)
		if _sfx_val: _sfx_val.text = "%d%%" % int(round(sv * 100.0))
		if _mute_all_btn: _mute_all_btn.set_pressed_no_signal(am.is_bus_muted("Master"))
	if _voice_slider: _voice_slider.set_value_no_signal(_voice_volume)
	if _voice_val: _voice_val.text = "%d%%" % int(round(_voice_volume * 100.0))
	if _fullscreen_btn and am.has_method("is_fullscreen"):
		_fullscreen_btn.set_pressed_no_signal(bool(am.is_fullscreen()))
	if _preset_opt: _preset_opt.selected = _graphics_preset
	if _render_dist_slider: _render_dist_slider.set_value_no_signal(_render_distance)
	if _render_dist_val: _render_dist_val.text = "%dm" % int(round(_render_distance))
	if _meshes_btn: _meshes_btn.set_pressed_no_signal(_detailed_meshes)
	if _shadows_btn: _shadows_btn.set_pressed_no_signal(_shadows_enabled)
	if _glow_btn: _glow_btn.set_pressed_no_signal(_glow_enabled)
	if _vsync_btn: _vsync_btn.set_pressed_no_signal(_vsync_enabled)
	if _fov_slider: _fov_slider.set_value_no_signal(_camera_fov)
	if _fov_val: _fov_val.text = "%d°" % int(round(_camera_fov))
	if _shake_slider: _shake_slider.set_value_no_signal(_camera_shake)
	if _shake_val: _shake_val.text = "%d%%" % int(round(_camera_shake * 100.0))
	_refresh_keybind_buttons()
	_syncing_ui = false


func _save_current_settings() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null or not am.has_method("save_settings"):
		return
	var ui_idx: int = camera_option.selected if camera_option else 0
	var mapped_cam: int = UI_TO_CAM_MODE[clampi(ui_idx, 0, UI_TO_CAM_MODE.size() - 1)]
	am.save_settings({
		"voice_volume": _voice_volume,
		"mouse_sensitivity": sens_slider.value if sens_slider else 0.0025,
		"camera_mode": mapped_cam,
		"camera_fov": _camera_fov,
		"camera_shake": _camera_shake,
		"fullscreen": _fullscreen_btn.button_pressed if _fullscreen_btn else (bool(am.is_fullscreen()) if am.has_method("is_fullscreen") else true),
		"graphics_preset": _graphics_preset,
		"render_distance": _render_distance,
		"detailed_meshes": _detailed_meshes,
		"shadows": _shadows_enabled,
		"glow": _glow_enabled,
		"vsync": _vsync_enabled,
	})


func _play_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -8.0, 1.0)
