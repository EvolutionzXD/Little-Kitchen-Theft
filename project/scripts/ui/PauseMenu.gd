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
var _fps_cap_opt: OptionButton = null
var _render_scale_opt: OptionButton = null
var _fullscreen_btn: CheckButton = null
var _render_dist_slider: HSlider = null
var _render_dist_val: Label = null
var _meshes_btn: CheckButton = null
var _outlines_btn: CheckButton = null
var _shadows_btn: CheckButton = null
var _glow_btn: CheckButton = null
var _vsync_btn: CheckButton = null

# GAMEPLAY controls
var _lang_opt: OptionButton = null
var _sens_val: Label = null
var _fov_slider: HSlider = null
var _fov_val: Label = null
var _shake_slider: HSlider = null
var _shake_val: Label = null
var _dev_debug_btn: CheckButton = null
var _dev_debug_box: VBoxContainer = null
var _keybind_buttons: Dictionary = {}
var _keybind_row_labels: Dictionary = {}
var _listening_action: String = ""

# Localized UI label references (refreshed live when Language changes!)
var _loc_labels: Array[Dictionary] = []
var _esc_hint_lbl: Label = null
var _kb_title_lbl: Label = null
var _reset_kb_btn: Button = null
var _resume_btn: Button = null
var _main_btn: Button = null
var _quit_btn: Button = null

# Cached runtime values (strict hard-capped GPU defaults!)
var _voice_volume: float = 1.0
var _graphics_preset: int = 1
var _render_distance: float = 26.0
var _detailed_meshes: bool = true
var _ink_outlines_enabled: bool = false
var _shadows_enabled: bool = false
var _glow_enabled: bool = false
var _vsync_enabled: bool = true
var _max_fps: int = 60
var _render_scale: float = 0.75
var _camera_fov: float = 82.0
var _camera_shake: float = 1.0
var _light_default_shadows: Dictionary = {}
var _mat_default_next_pass: Dictionary = {}

# Hard-capped render limits (NEVER uncapped FPS, NEVER > 85% 3D scale!)
const FPS_CAP_CHOICES: Array[int] = [30, 45, 60]
const RENDER_SCALE_CHOICES: Array[float] = [0.60, 0.75, 0.85]


func _cam_mode_to_ui_idx(cam_mode: int) -> int:
	var idx := UI_TO_CAM_MODE.find(cam_mode)
	return idx if idx >= 0 else 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	visible = false
	_build_minimalist_ui()
	_refresh_all_ui_from_manager()
	_apply_language_labels()
	_switch_tab("sound")
	var am_l := get_node_or_null("/root/AudioManager")
	if am_l and am_l.has_signal("language_changed") and not am_l.language_changed.is_connected(_on_language_changed):
		am_l.language_changed.connect(_on_language_changed)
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
	_graphics_preset = clampi(int(cfg.get("graphics_preset", 1)), 0, 2)
	_render_distance = clampf(float(cfg.get("render_distance", 26.0)), 15.0, 32.0)
	_detailed_meshes = bool(cfg.get("detailed_meshes", true))
	_ink_outlines_enabled = bool(cfg.get("ink_outlines", false))
	_shadows_enabled = false
	_glow_enabled = bool(cfg.get("glow", false))
	_vsync_enabled = bool(cfg.get("vsync", true))
	var raw_fps := int(cfg.get("max_fps", 60))
	_max_fps = clampi(raw_fps if raw_fps > 0 else 60, 24, 60)
	_render_scale = clampf(float(cfg.get("render_scale", 0.75)), 0.55, 0.85)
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
	# Skip if MainMenu, DeathMenu, EndingScreen, NoteViewerUI, or Act0IntroSequence is currently active
	var root_sc := get_tree().current_scene if get_tree() else null
	if root_sc:
		for n_name in ["MainMenu", "DeathMenu", "EndingScreen", "NoteViewerUI"]:
			var ui_n := root_sc.find_child(n_name, true, false)
			if ui_n and "visible" in ui_n and bool(ui_n.get("visible")):
				return
		var act0_n := root_sc.get_node_or_null("Act0IntroSequence")
		if act0_n and bool(act0_n.get("_playing")):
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
	_refresh_all_ui_from_manager()
	_apply_language_labels()
	_switch_tab(_active_tab)
	Engine.max_fps = mini(clampi(_max_fps, 24, 60), 24)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func open_settings_only() -> void:
	is_settings_only = true
	is_open = true
	visible = true
	_refresh_all_ui_from_manager()
	_apply_language_labels()
	_switch_tab("sound" if _active_tab == "menu" else _active_tab)
	Engine.max_fps = mini(clampi(_max_fps, 24, 60), 24)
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
	Engine.max_fps = clampi(_max_fps if _max_fps > 0 else 60, 24, 60)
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
	if is_inside_tree() and get_tree() != null:
		for pv in get_tree().get_nodes_in_group("paper_viewers"):
			if is_instance_valid(pv) and bool(pv.get("is_open")):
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
	# 1. Zero-shader Dark Translucent Backdrop (eliminates heavy 9-tap fullscreen blur GPU pass!)
	var backdrop := ColorRect.new()
	backdrop.name = "FrostedBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.022, 0.025, 0.034, 0.90)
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

	_esc_hint_lbl = Label.new()
	_esc_hint_lbl.text = "[ESC] Đóng  •  [F11] Toàn màn hình"
	_esc_hint_lbl.add_theme_font_size_override("font_size", 13)
	_esc_hint_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.78, 0.55))
	nav_col.add_child(_esc_hint_lbl)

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

	var m_row := _add_slider_row(page, "Master Volume", 0.0, 1.0, 0.05, 1.0, "Âm lượng tổng")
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

	var bgm_row := _add_slider_row(page, "Music (BGM)", 0.0, 1.0, 0.05, 0.75, "Nhạc nền (BGM)")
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

	var sfx_row := _add_slider_row(page, "Sound Effects (SFX)", 0.0, 1.0, 0.05, 1.0, "Hiệu ứng âm thanh (SFX)")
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

	var v_row := _add_slider_row(page, "Narrator & Voices", 0.0, 1.0, 0.05, 1.0, "Giọng dẫn & Lời thoại")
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

	_mute_all_btn = _add_toggle_row(page, "Mute All Audio", false, "Tắt toàn bộ âm thanh")
	_mute_all_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("set_bus_muted"):
			am.set_bus_muted("Master", on)
		_save_current_settings()
	)


func _build_graphic_page(parent: VBoxContainer) -> void:
	var page := _make_page("graphic", parent)

	_preset_opt = _add_option_row(page, "Graphics Quality", ["Low (Fastest)", "Medium (Recommended)", "High"], "Chất lượng đồ họa")
	_preset_opt.selected = 1
	_preset_opt.item_selected.connect(func(idx: int):
		if _syncing_ui: return
		_play_click()
		_apply_graphics_preset(idx)
	)

	_fps_cap_opt = _add_option_row(page, "FPS Limit (Max 60)", ["30 FPS (Eco)", "45 FPS", "60 FPS (Max)"], "Giới hạn FPS (Tối đa 60)")
	_fps_cap_opt.selected = 2
	_fps_cap_opt.item_selected.connect(func(idx: int):
		if _syncing_ui: return
		_play_click()
		_max_fps = FPS_CAP_CHOICES[clampi(idx, 0, FPS_CAP_CHOICES.size() - 1)]
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_render_scale_opt = _add_option_row(page, "3D Render Scale (Max 85%)", ["60% (Ultra Light)", "75% (Default)", "85% (Max)"], "Độ phân giải 3D (Tối đa 85%)")
	_render_scale_opt.selected = 1
	_render_scale_opt.item_selected.connect(func(idx: int):
		if _syncing_ui: return
		_play_click()
		_render_scale = RENDER_SCALE_CHOICES[clampi(idx, 0, RENDER_SCALE_CHOICES.size() - 1)]
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_fullscreen_btn = _add_toggle_row(page, "Fullscreen (Borderless)", true, "Toàn màn hình")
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

	var rd_row := _add_slider_row(page, "Render Distance (Max 32m)", 15.0, 32.0, 1.0, 26.0, "Tầm nhìn tối đa (≤ 32m)")
	_render_dist_slider = rd_row["slider"]
	_render_dist_val = rd_row["val"]
	_render_dist_val.text = "26m"
	_render_dist_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		_render_distance = v
		_render_dist_val.text = "%dm" % int(round(v))
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_meshes_btn = _add_toggle_row(page, "Detailed 3D Meshes (Props)", true, "Chi tiết vật thể 3D")
	_meshes_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_detailed_meshes = on
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_outlines_btn = _add_toggle_row(page, "3D Ink Outlines (Heavier GPU)", false, "Viền mực 3D (Nặng GPU)")
	_outlines_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_ink_outlines_enabled = on
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_shadows_btn = _add_toggle_row(page, "3D Light Shadows (Keeps Mouse Shadow)", true, "Đổ bóng ánh sáng 3D")
	_shadows_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_shadows_enabled = on
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_glow_btn = _add_toggle_row(page, "Bloom & Glow", true, "Hiệu ứng phát sáng (Glow)")
	_glow_btn.toggled.connect(func(on: bool):
		if _syncing_ui: return
		_play_click()
		_glow_enabled = on
		_apply_graphics_to_world()
		_save_current_settings()
	)

	_vsync_btn = _add_toggle_row(page, "VSync", true, "Đồng bộ dọc (VSync)")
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

	_lang_opt = _add_option_row(page, "Language", ["Tiếng Việt", "English"], "Ngôn ngữ")
	_lang_opt.name = "LanguageOption"
	_lang_opt.selected = 0
	_lang_opt.item_selected.connect(func(idx: int):
		if _syncing_ui: return
		_play_click()
		var am := get_node_or_null("/root/AudioManager")
		var target_lang := "en" if idx == 1 else "vi"
		if am and am.has_method("set_language"):
			am.call("set_language", target_lang)
		_apply_language_labels()
	)

	camera_option = _add_option_row(page, "Mouse Control Mode", [
		"Auto Lock Mouse (Default)",
		"Free Mouse — Right-Click to Lock",
		"No Mouse (Auto-Follow)",
	], "Chế độ xoay camera")
	camera_option.selected = 0
	camera_option.item_selected.connect(func(idx: int):
		if _syncing_ui: return
		_play_click()
		var mapped: int = UI_TO_CAM_MODE[clampi(idx, 0, UI_TO_CAM_MODE.size() - 1)]
		camera_mode_selected.emit(mapped)
		_save_current_settings()
	)

	var s_row := _add_slider_row(page, "Mouse Sensitivity", 0.0010, 0.0060, 0.0002, 0.0025, "Độ nhạy chuột")
	sens_slider = s_row["slider"]
	_sens_val = s_row["val"]
	_sens_val.text = "1.00x"
	sens_slider.value_changed.connect(func(v: float):
		if _syncing_ui: return
		_sens_val.text = "%.2fx" % (v / 0.0025)
		sensitivity_changed.emit(v)
		_save_current_settings()
	)

	var fov_row := _add_slider_row(page, "Camera FOV", 70.0, 100.0, 1.0, 82.0, "Góc nhìn (FOV)")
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

	var sh_row := _add_slider_row(page, "Screen Shake", 0.0, 1.0, 0.05, 1.0, "Độ rung màn hình")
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
	_dev_debug_btn = _add_toggle_row(page, "Developer Debug Tools", false, "Công cụ Debug (Dev)")
	_dev_debug_box = VBoxContainer.new()
	_dev_debug_box.add_theme_constant_override("separation", 10)
	_dev_debug_box.visible = false
	page.add_child(_dev_debug_box)

	debug_panel_toggle = _add_toggle_row(_dev_debug_box, "   Debug HUD [F3]", false, "   Bảng thông số Debug [F3]")
	debug_panel_toggle.toggled.connect(func(on: bool): debug_panel_toggled.emit(on))

	debug_cam_toggle = _add_toggle_row(_dev_debug_box, "   Overview Camera [F2]", false, "   Camera toàn cảnh [F2]")
	debug_cam_toggle.toggled.connect(func(on: bool): debug_camera_toggled.emit(on))

	debug_vision_toggle = _add_toggle_row(_dev_debug_box, "   3D Vision & Sound [F4]", false, "   Tầm nhìn & Âm thanh 3D [F4]")
	debug_vision_toggle.toggled.connect(func(on: bool): debug_vision_toggled.emit(on))

	debug_minimap_toggle = _add_toggle_row(_dev_debug_box, "   A* Grid Minimap [M]", false, "   Bản đồ lưới A* [M]")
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

	_kb_title_lbl = Label.new()
	_kb_title_lbl.text = "TÙY BIẾN PHÍM"
	_kb_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kb_title_lbl.add_theme_font_size_override("font_size", 16)
	_kb_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45, 0.96))
	kb_header_row.add_child(_kb_title_lbl)

	_reset_kb_btn = Button.new()
	_reset_kb_btn.name = "ResetKeybindsBtn"
	_reset_kb_btn.text = "Đặt lại mặc định"
	_reset_kb_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_reset_kb_btn.add_theme_font_size_override("font_size", 13)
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
	_reset_kb_btn.add_theme_stylebox_override("normal", reset_sb)
	_reset_kb_btn.add_theme_stylebox_override("hover", reset_sb)
	_reset_kb_btn.pressed.connect(func():
		_play_click()
		_cancel_keybind_listen()
		var am_r := get_node_or_null("/root/AudioManager")
		if am_r and am_r.has_method("reset_keybindings_to_default"):
			am_r.reset_keybindings_to_default()
		_refresh_keybind_buttons()
	)
	kb_header_row.add_child(_reset_kb_btn)

	var am_init := get_node_or_null("/root/AudioManager")
	var actions_list: Array = am_init.KEYBIND_ACTIONS if (am_init and "KEYBIND_ACTIONS" in am_init) else ["move_forward", "move_back", "move_left", "move_right", "jump", "crouch", "sprint", "interact", "env_interact", "climb_wire"]
	for act_raw in actions_list:
		var act := str(act_raw)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		page.add_child(row)

		var lbl := Label.new()
		lbl.text = str(am_init.call("get_keybind_label", act)) if (am_init and am_init.has_method("get_keybind_label")) else act
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.90, 0.90, 0.94, 0.90))
		row.add_child(lbl)
		_keybind_row_labels[act] = lbl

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
	var is_en: bool = bool(am.call("is_english")) if (am and am.has_method("is_english")) else false
	for act_key in _keybind_buttons.keys():
		var act := str(act_key)
		var btn := _keybind_buttons[act_key] as Button
		if btn == null or not is_instance_valid(btn):
			continue
		if _listening_action == act:
			btn.text = "Press any key... [ESC]" if is_en else "Nhấn phím bất kỳ... [ESC]"
			btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30, 1.0))
		else:
			var key_txt: String = str(am.get_action_key_label(act)) if (am and am.has_method("get_action_key_label")) else "?"
			btn.text = "[ %s ]" % key_txt
			btn.add_theme_color_override("font_color", Color(0.95, 0.95, 0.97, 0.96))


func _build_menu_page(parent: VBoxContainer) -> void:
	var page := _make_page("menu", parent)

	_resume_btn = _make_minimal_nav_button("RESUME GAME")
	_resume_btn.pressed.connect(func():
		_play_click()
		close_pause()
	)
	page.add_child(_resume_btn)

	_main_btn = _make_minimal_nav_button("MAIN MENU")
	_main_btn.pressed.connect(func():
		_play_click()
		_save_current_settings()
		is_open = false
		visible = false
		main_menu_requested.emit()
	)
	page.add_child(_main_btn)

	_quit_btn = _make_minimal_nav_button("QUIT GAME")
	_quit_btn.add_theme_color_override("font_color", Color(0.95, 0.52, 0.48, 0.92))
	_quit_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.65, 0.60, 1.0))
	_quit_btn.pressed.connect(func():
		_play_click()
		_save_current_settings()
		if get_tree() and DisplayServer.get_name() != "headless":
			get_tree().quit()
	)
	page.add_child(_quit_btn)


# ============================================================================
# LIVE GRAPHICS ENGINE APPLICATION
# ============================================================================
func _apply_graphics_preset(preset_idx: int) -> void:
	_graphics_preset = clampi(preset_idx, 0, 2)
	match _graphics_preset:
		0: # Low (Ultra-Low GPU Eco)
			_render_distance = 18.0
			_detailed_meshes = false
			_ink_outlines_enabled = false
			_shadows_enabled = false
			_glow_enabled = false
			_render_scale = 0.60
			_max_fps = 30
		1: # Medium (Recommended — hard-capped ultra-light GPU!)
			_render_distance = 26.0
			_detailed_meshes = true
			_ink_outlines_enabled = false
			_shadows_enabled = false
			_glow_enabled = false
			_render_scale = 0.75
			_max_fps = 60
		_: # High (Capped at 60 FPS / 85% / 32m — no heavy shadows!)
			_render_distance = 32.0
			_detailed_meshes = true
			_ink_outlines_enabled = false
			_shadows_enabled = false
			_glow_enabled = true
			_render_scale = 0.85
			_max_fps = 60
	_syncing_ui = true
	if _render_dist_slider: _render_dist_slider.set_value_no_signal(_render_distance)
	if _render_dist_val: _render_dist_val.text = "%dm" % int(round(_render_distance))
	if _meshes_btn: _meshes_btn.set_pressed_no_signal(_detailed_meshes)
	if _outlines_btn: _outlines_btn.set_pressed_no_signal(_ink_outlines_enabled)
	if _shadows_btn: _shadows_btn.set_pressed_no_signal(_shadows_enabled)
	if _glow_btn: _glow_btn.set_pressed_no_signal(_glow_enabled)
	if _fps_cap_opt:
		_fps_cap_opt.selected = _nearest_fps_idx(_max_fps)
	if _render_scale_opt:
		_render_scale_opt.selected = _nearest_scale_idx(_render_scale)
	_syncing_ui = false
	_apply_graphics_to_world()
	_save_current_settings()


func _nearest_fps_idx(val: int) -> int:
	var best_i := FPS_CAP_CHOICES.size() - 1
	var best_d := 999
	for i in range(FPS_CAP_CHOICES.size()):
		var d := absi(FPS_CAP_CHOICES[i] - val)
		if d < best_d:
			best_d = d
			best_i = i
	return best_i


func _nearest_scale_idx(val: float) -> int:
	var best_i := 1
	var best_d := 999.0
	for i in range(RENDER_SCALE_CHOICES.size()):
		var d := absf(RENDER_SCALE_CHOICES[i] - val)
		if d < best_d:
			best_d = d
			best_i = i
	return best_i


func _apply_graphics_to_world() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return

	# 0. Enforce strict hard GPU ceilings (<= 60 FPS gameplay, <= 24 FPS in menus, <= 0.85 3D scale!)
	var main_menu_open := _main_menu != null and is_instance_valid(_main_menu) and _main_menu.visible
	var clamped_fps := clampi(_max_fps if _max_fps > 0 else 60, 24, 60)
	if main_menu_open or is_open:
		Engine.max_fps = mini(clamped_fps, 24)
	else:
		Engine.max_fps = clamped_fps
	if DisplayServer.get_name() != "headless" and get_viewport() != null:
		get_viewport().scaling_3d_scale = clampf(_render_scale, 0.55, 0.85)

	# 1. Detailed 3D Meshes toggle (hides heavy KayKit decorative meshes while keeping colliders!)
	for n in tree.get_nodes_in_group("optional_detail_mesh"):
		if n is Node3D:
			(n as Node3D).visible = _detailed_meshes

	# 2. Walk scene for Camera3D (far), WorldEnvironment (glow & fog), Light3D (shadows/fade), and Ink Outline next_pass
	_apply_graphics_recursive(tree.root)


func _toggle_material_outline(mat: Material) -> void:
	if mat == null:
		return
	var mid := mat.get_instance_id()
	if not _mat_default_next_pass.has(mid):
		if mat.next_pass != null:
			_mat_default_next_pass[mid] = mat.next_pass
		else:
			return
	mat.next_pass = _mat_default_next_pass[mid] if _ink_outlines_enabled else null


func _apply_graphics_recursive(node: Node) -> void:
	if node is Camera3D:
		var cam := node as Camera3D
		if cam.name == "MainMenuKitchenCam":
			cam.far = minf(maxf(_render_distance + 6.0, 20.0), 22.0)
		else:
			cam.far = maxf(_render_distance + 10.0, 26.0)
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
		if (l is OmniLight3D or l is SpotLight3D) and not l.distance_fade_enabled:
			l.distance_fade_enabled = true
			l.distance_fade_begin = clampf(_render_distance * 0.35, 8.0, 16.0)
			l.distance_fade_length = 4.0
	elif node is CSGShape3D:
		var csg := node as CSGShape3D
		if "material" in csg:
			var cm: Variant = csg.get("material")
			if cm is Material:
				_toggle_material_outline(cm as Material)
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != null:
			_toggle_material_outline(mi.material_override)
		elif mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.get_active_material(s)
				if sm != null:
					_toggle_material_outline(sm)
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
	var am := get_node_or_null("/root/AudioManager")
	var is_en: bool = bool(am.call("is_english")) if (am and am.has_method("is_english")) else false
	var tab_names: Dictionary = {
		"sound": "SOUND" if is_en else "ÂM THANH",
		"graphic": "GRAPHIC" if is_en else "ĐỒ HỌA",
		"gameplay": "GAMEPLAY" if is_en else "LỐI CHƠI",
		"menu": ("← BACK" if is_en else "← QUAY LẠI") if is_settings_only else "MENU",
	}
	for tid in _tab_pages.keys():
		var p := _tab_pages[tid] as Control
		if p:
			p.visible = (tid == tab_id)
	for tid in _tab_buttons.keys():
		var b := _tab_buttons[tid] as Button
		if b == null:
			continue
		var is_cur: bool = (tid == tab_id)
		var base_label: String = str(tab_names.get(str(tid), str(tid).to_upper()))
		b.text = ("▸  " + base_label) if is_cur else ("    " + base_label)
		b.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84, 1.0) if is_cur else Color(0.76, 0.76, 0.78, 0.75))


func _on_language_changed(_lang: String) -> void:
	_apply_language_labels()


func _apply_language_labels() -> void:
	var am := get_node_or_null("/root/AudioManager")
	var is_en: bool = bool(am.call("is_english")) if (am and am.has_method("is_english")) else false
	if _header_label:
		if is_settings_only:
			_header_label.text = "SETTINGS" if is_en else "CÀI ĐẶT"
		else:
			_header_label.text = "PAUSED" if is_en else "TẠM DỪNG"
	if _esc_hint_lbl:
		_esc_hint_lbl.text = "[ESC] Close  •  [F11] Fullscreen" if is_en else "[ESC] Đóng  •  [F11] Toàn màn hình"
	for entry: Dictionary in _loc_labels:
		var l := entry.get("node") as Label
		if l and is_instance_valid(l):
			l.text = str(entry["en"]) if is_en else str(entry["vi"])
	if _preset_opt and _preset_opt.item_count >= 3:
		_preset_opt.set_item_text(0, "Low (Fastest)" if is_en else "Thấp (Mượt nhất)")
		_preset_opt.set_item_text(1, "Medium" if is_en else "Trung bình")
		_preset_opt.set_item_text(2, "High (Default)" if is_en else "Cao (Mặc định)")
	if camera_option and camera_option.item_count >= 3:
		camera_option.set_item_text(0, "Auto Lock Mouse (Default)" if is_en else "Khóa chuột tự động (Mặc định)")
		camera_option.set_item_text(1, "Free Mouse — Right-Click to Lock" if is_en else "Chuột tự do — Giữ chuột phải xoay")
		camera_option.set_item_text(2, "No Mouse (Auto-Follow)" if is_en else "Tự bám theo hướng chạy")
	if _kb_title_lbl:
		_kb_title_lbl.text = "KEYBINDINGS" if is_en else "TÙY BIẾN PHÍM"
	if _reset_kb_btn:
		_reset_kb_btn.text = "Reset Default" if is_en else "Đặt lại mặc định"
	if _resume_btn:
		_resume_btn.text = "    " + ("RESUME GAME" if is_en else "TIẾP TỤC CHƠI")
	if _main_btn:
		_main_btn.text = "    " + ("MAIN MENU" if is_en else "MÀN HÌNH CHÍNH")
	if _quit_btn:
		_quit_btn.text = "    " + ("QUIT GAME" if is_en else "THOÁT GAME")
	for act_key in _keybind_row_labels.keys():
		var act := str(act_key)
		var klbl := _keybind_row_labels[act_key] as Label
		if klbl and is_instance_valid(klbl) and am and am.has_method("get_keybind_label"):
			klbl.text = str(am.call("get_keybind_label", act))
	_refresh_keybind_buttons()
	_switch_tab(_active_tab)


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


func _add_slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, init_v: float, vi_label: String = "") -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(250, 0)
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94, 0.92))
	row.add_child(lbl)
	_loc_labels.append({"node": lbl, "en": label_text, "vi": vi_label if not vi_label.is_empty() else label_text})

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


func _add_toggle_row(parent: VBoxContainer, label_text: String, init_on: bool, vi_label: String = "") -> CheckButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94, 0.92))
	row.add_child(lbl)
	_loc_labels.append({"node": lbl, "en": label_text, "vi": vi_label if not vi_label.is_empty() else label_text})

	var cb := CheckButton.new()
	cb.button_pressed = init_on
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(cb)
	return cb


func _add_option_row(parent: VBoxContainer, label_text: String, items: Array[String], vi_label: String = "") -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(250, 0)
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94, 0.92))
	row.add_child(lbl)
	_loc_labels.append({"node": lbl, "en": label_text, "vi": vi_label if not vi_label.is_empty() else label_text})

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
	if _fps_cap_opt:
		_fps_cap_opt.selected = _nearest_fps_idx(_max_fps)
	if _render_scale_opt:
		_render_scale_opt.selected = _nearest_scale_idx(_render_scale)
	if _render_dist_slider: _render_dist_slider.set_value_no_signal(_render_distance)
	if _render_dist_val: _render_dist_val.text = "%dm" % int(round(_render_distance))
	if _meshes_btn: _meshes_btn.set_pressed_no_signal(_detailed_meshes)
	if _outlines_btn: _outlines_btn.set_pressed_no_signal(_ink_outlines_enabled)
	if _shadows_btn: _shadows_btn.set_pressed_no_signal(_shadows_enabled)
	if _glow_btn: _glow_btn.set_pressed_no_signal(_glow_enabled)
	if _vsync_btn: _vsync_btn.set_pressed_no_signal(_vsync_enabled)
	if _fov_slider: _fov_slider.set_value_no_signal(_camera_fov)
	if _fov_val: _fov_val.text = "%d°" % int(round(_camera_fov))
	if _shake_slider: _shake_slider.set_value_no_signal(_camera_shake)
	if _shake_val: _shake_val.text = "%d%%" % int(round(_camera_shake * 100.0))
	if _lang_opt and am.has_method("is_english"):
		_lang_opt.selected = 1 if bool(am.call("is_english")) else 0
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
		"ink_outlines": _ink_outlines_enabled,
		"shadows": _shadows_enabled,
		"glow": _glow_enabled,
		"vsync": _vsync_enabled,
		"max_fps": _max_fps,
		"render_scale": _render_scale,
	})


func _play_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -8.0, 1.0)
