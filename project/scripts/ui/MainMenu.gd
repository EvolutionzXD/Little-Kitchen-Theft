extends CanvasLayer
class_name MainMenu
## Clean Hello-Neighbor-style Main Menu:
## - Left side: Live 3D Kitchen stove & warm amber hearth (NO Chef standing cooking!).
## - Right side: Sleek borderless transparent UI (CONTINUE, NEW GAME, SETTINGS, QUIT) with black hover bar.

signal continue_requested
signal act_selected(act_index: int)
signal play_requested
signal settings_requested
signal quit_requested

const CHECKPOINT_SAVE_PATH := "user://save_checkpoint.json"
const ACT_SAVE_PATH := "user://act_save.cfg"

@onready var legacy_center: Control = get_node_or_null("CenterContainer") as Control
@onready var card_panel: PanelContainer = get_node_or_null("CenterContainer/CardPanel") as PanelContainer
@onready var play_button: Button = get_node_or_null("CenterContainer/CardPanel/Margin/VBox/PlayButton") as Button
@onready var guide_button: Button = get_node_or_null("CenterContainer/CardPanel/Margin/VBox/GuideButton") as Button
@onready var settings_button: Button = get_node_or_null("CenterContainer/CardPanel/Margin/VBox/SettingsButton") as Button
@onready var quit_button: Button = get_node_or_null("CenterContainer/CardPanel/Margin/VBox/QuitButton") as Button
@onready var guide_panel: PanelContainer = get_node_or_null("CenterContainer/CardPanel/Margin/VBox/GuidePanel") as PanelContainer

var _orbit_cam: Camera3D = null
var _sway_time: float = 0.0
var _player_cam: Camera3D = null
var _chef_node: Node3D = null

var _clean_root: Control = null
var _continue_btn: Button = null
var _act_select_box: VBoxContainer = null
var _act_buttons: Dictionary = {}
var _new_game_btn: Button = null
var _settings_btn: Button = null
var _quit_btn: Button = null


static func get_max_unlocked_act() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(ACT_SAVE_PATH) != OK:
		return -1
	var cur := int(cfg.get_value("progress", "current_act", 0))
	return int(cfg.get_value("progress", "max_unlocked_act", cur))


static func has_saved_checkpoint() -> bool:
	if not FileAccess.file_exists(CHECKPOINT_SAVE_PATH):
		return false
	var raw := FileAccess.get_file_as_string(CHECKPOINT_SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_DICTIONARY:
		return bool((parsed as Dictionary).get("reached_janitor_closet", false))
	return false


static func save_janitor_checkpoint(reached: bool = true) -> void:
	var f := FileAccess.open(CHECKPOINT_SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"reached_janitor_closet": reached}))
		f.close()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	if legacy_center:
		legacy_center.visible = false
	_build_clean_right_menu()


func _build_clean_right_menu() -> void:
	_clean_root = Control.new()
	_clean_root.name = "CleanMainMenuRoot"
	_clean_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_clean_root)

	# Subtle dark gradient veil ONLY on the right side so white menu text pops cleanly over the warm Kitchen!
	var right_veil := TextureRect.new()
	right_veil.name = "RightContrastVeil"
	right_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	right_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	grad.colors = PackedColorArray([
		Color(0.02, 0.015, 0.01, 0.0),
		Color(0.02, 0.015, 0.01, 0.25),
		Color(0.015, 0.01, 0.008, 0.82),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	right_veil.texture = gtex
	_clean_root.add_child(right_veil)

	# Sleek Right-Side Menu Column (Hello-Neighbor minimalist style!)
	var vbox := VBoxContainer.new()
	vbox.name = "RightMenuVBox"
	vbox.anchor_left = 0.62
	vbox.anchor_right = 0.96
	vbox.anchor_top = 0.18
	vbox.anchor_bottom = 0.84
	vbox.offset_left = 0.0
	vbox.offset_right = 0.0
	vbox.offset_top = 0.0
	vbox.offset_bottom = 0.0
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	_clean_root.add_child(vbox)

	# Crisp Vector SVG Logo ("LITTLE KITCHEN THIEF")
	var logo_tex: Texture2D = null
	var logo_path := "res://assets/ui/logo_little_kitchen_thief.svg"
	if ResourceLoader.exists(logo_path):
		logo_tex = load(logo_path) as Texture2D
	if logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.name = "GameTitleLogo"
		logo_rect.texture = logo_tex
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		logo_rect.custom_minimum_size = Vector2(390, 168)
		logo_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(logo_rect)
	else:
		var title := Label.new()
		title.text = "LITTLE KITCHEN THIEF"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.add_theme_font_size_override("font_size", 34)
		title.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84, 1.0))
		title.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.01, 0.95))
		title.add_theme_constant_override("outline_size", 8)
		vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "  MAD KITCHEN"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.92, 0.74, 0.36, 0.92))
	vbox.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	vbox.add_child(spacer)

	_continue_btn = _make_clean_menu_button("CONTINUE  ▸")
	_continue_btn.pressed.connect(func():
		_play_click()
		if _act_select_box:
			_act_select_box.visible = not _act_select_box.visible
	)
	vbox.add_child(_continue_btn)

	# Sleek collapsible Act Selector (Act 0 / Act 1 / Act 2) under CONTINUE!
	_act_select_box = VBoxContainer.new()
	_act_select_box.name = "ActSelectBox"
	_act_select_box.visible = false
	_act_select_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_act_select_box)

	var act_specs := [
		{ "idx": 0, "label": "    ACT 0 — The Alley" },
		{ "idx": 1, "label": "    ACT 1 — The Kitchen" },
		{ "idx": 2, "label": "    ACT 2 — The Chase" },
	]
	for sp in act_specs:
		var abtn := _make_clean_menu_button(str(sp["label"]))
		abtn.add_theme_font_size_override("font_size", 18)
		abtn.custom_minimum_size = Vector2(320, 36)
		var a_idx: int = int(sp["idx"])
		abtn.pressed.connect(func():
			_play_click()
			_act_select_box.visible = false
			close_menu(true)
			act_selected.emit(a_idx)
		)
		_act_select_box.add_child(abtn)
		_act_buttons[a_idx] = abtn

	_new_game_btn = _make_clean_menu_button("NEW GAME")
	_new_game_btn.pressed.connect(func():
		_play_click()
		close_menu(true)
		play_requested.emit()
	)
	vbox.add_child(_new_game_btn)

	_settings_btn = _make_clean_menu_button("SETTINGS")
	_settings_btn.pressed.connect(func():
		_play_click()
		settings_requested.emit()
	)
	vbox.add_child(_settings_btn)

	_quit_btn = _make_clean_menu_button("QUIT")
	_quit_btn.pressed.connect(func():
		_play_click()
		quit_requested.emit()
		if get_tree() and DisplayServer.get_name() != "headless":
			get_tree().quit()
	)
	vbox.add_child(_quit_btn)


func _make_clean_menu_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(320, 44)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", Color(0.86, 0.85, 0.82, 0.90))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.45, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.44, 0.42, 0.45))

	var normal_sb := StyleBoxEmpty.new()
	normal_sb.content_margin_left = 18.0
	normal_sb.content_margin_right = 18.0
	normal_sb.content_margin_top = 6.0
	normal_sb.content_margin_bottom = 6.0

	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = Color(0.03, 0.025, 0.02, 0.92)
	hover_sb.content_margin_left = 22.0
	hover_sb.content_margin_right = 18.0
	hover_sb.content_margin_top = 6.0
	hover_sb.content_margin_bottom = 6.0

	var pressed_sb := StyleBoxFlat.new()
	pressed_sb.bg_color = Color(0.08, 0.05, 0.02, 0.96)
	pressed_sb.content_margin_left = 24.0
	pressed_sb.content_margin_right = 18.0
	pressed_sb.content_margin_top = 6.0
	pressed_sb.content_margin_bottom = 6.0

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("disabled", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	return btn


func bind_orbit_backdrop(player_cam: Camera3D, chef_node: Node3D = null) -> void:
	_player_cam = player_cam
	if chef_node != null:
		_chef_node = chef_node
	if _orbit_cam == null:
		_orbit_cam = Camera3D.new()
		_orbit_cam.name = "MainMenuKitchenCam"
		_orbit_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_orbit_cam.fov = 54.0
		_orbit_cam.current = false
		add_child(_orbit_cam)


func open_menu() -> void:
	visible = true
	if _chef_node and is_instance_valid(_chef_node):
		_chef_node.visible = false
	var max_act := get_max_unlocked_act()
	if _continue_btn:
		_continue_btn.visible = (max_act >= 0)
		_continue_btn.disabled = (max_act < 0)
		_continue_btn.text = "CONTINUE  ▸"
	if _act_select_box:
		_act_select_box.visible = false
	for a_idx in _act_buttons.keys():
		var abtn := _act_buttons[a_idx] as Button
		if abtn:
			abtn.visible = (int(a_idx) <= max_act)
			abtn.disabled = (int(a_idx) > max_act)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state"):
		gm.set_state(gm.GameState.PAUSED)
	if _orbit_cam:
		_orbit_cam.current = true
	if _player_cam:
		_player_cam.current = false
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_menu(resume_playing: bool = true) -> void:
	visible = false
	if _chef_node and is_instance_valid(_chef_node):
		_chef_node.visible = true
	if _orbit_cam:
		_orbit_cam.current = false
	if _player_cam:
		_player_cam.current = true
	if resume_playing:
		if get_tree():
			get_tree().paused = false
		var gm := get_node_or_null("/root/GameManager")
		if gm and gm.has_method("set_state"):
			gm.set_state(gm.GameState.PLAYING)
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _process(delta: float) -> void:
	if not visible or _orbit_cam == null:
		return
	_sway_time += delta
	# Frame the warm glowing Kitchen stove & copper cookware on the LEFT half of the screen!
	# (No Chef posed cooking — just the atmospheric live 3D Kitchen hearth!)
	var base_pos := Vector3(11.4, 2.05, 0.25)
	var sway := Vector3(sin(_sway_time * 0.32) * 0.18, sin(_sway_time * 0.45) * 0.06, cos(_sway_time * 0.28) * 0.14)
	_orbit_cam.global_position = base_pos + sway
	# Aim slightly right of the stove so the glowing stove & counter sit cleanly on the LEFT side!
	_orbit_cam.look_at(Vector3(9.4, 1.35, -5.6), Vector3.UP)


func _play_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -5.0)
