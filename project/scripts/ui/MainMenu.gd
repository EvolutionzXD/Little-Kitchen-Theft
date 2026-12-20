extends CanvasLayer
class_name MainMenu
## Amber Wood Main Menu overlay with a live 3D orbiting kitchen backdrop, 4 core buttons, and inline controls guide.

signal play_requested
signal settings_requested
signal quit_requested

@onready var card_panel: PanelContainer = $CenterContainer/CardPanel
@onready var play_button: Button = $CenterContainer/CardPanel/Margin/VBox/PlayButton
@onready var guide_button: Button = $CenterContainer/CardPanel/Margin/VBox/GuideButton
@onready var settings_button: Button = $CenterContainer/CardPanel/Margin/VBox/SettingsButton
@onready var quit_button: Button = $CenterContainer/CardPanel/Margin/VBox/QuitButton
@onready var guide_panel: PanelContainer = $CenterContainer/CardPanel/Margin/VBox/GuidePanel

var _orbit_cam: Camera3D = null
var _orbit_angle: float = 0.4
var _player_cam: Camera3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	_apply_amber_wood_style()
	if guide_panel:
		guide_panel.visible = false
	if play_button:
		play_button.pressed.connect(func():
			_play_click()
			close_menu(true)
			play_requested.emit()
		)
	if guide_button:
		guide_button.pressed.connect(func():
			_play_click()
			if guide_panel:
				guide_panel.visible = not guide_panel.visible
		)
	if settings_button:
		settings_button.pressed.connect(func():
			_play_click()
			settings_requested.emit()
		)
	if quit_button:
		quit_button.pressed.connect(func():
			_play_click()
			quit_requested.emit()
			if get_tree() and DisplayServer.get_name() != "headless":
				get_tree().quit()
		)


func bind_orbit_backdrop(player_cam: Camera3D) -> void:
	_player_cam = player_cam
	if _orbit_cam == null:
		_orbit_cam = Camera3D.new()
		_orbit_cam.name = "MainMenuOrbitCam"
		_orbit_cam.fov = 62.0
		_orbit_cam.current = false
		add_child(_orbit_cam)


func open_menu() -> void:
	visible = true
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
	_orbit_angle += delta * 0.14
	var center := Vector3(0.0, 2.0, -1.0)
	var radius := 6.4
	_orbit_cam.global_position = center + Vector3(cos(_orbit_angle) * radius, 1.8, sin(_orbit_angle) * radius)
	_orbit_cam.look_at(Vector3(0.0, 1.2, -2.5), Vector3.UP)


func _play_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -5.0)


func _apply_amber_wood_style() -> void:
	if card_panel:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.06, 0.03, 0.90)
		sb.border_color = Color(0.86, 0.64, 0.24, 0.95)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(12)
		card_panel.add_theme_stylebox_override("panel", sb)
	if guide_panel:
		var gsb := StyleBoxFlat.new()
		gsb.bg_color = Color(0.16, 0.10, 0.05, 0.92)
		gsb.border_color = Color(0.68, 0.48, 0.18, 0.85)
		gsb.set_border_width_all(2)
		gsb.set_corner_radius_all(8)
		gsb.set_content_margin_all(10)
		guide_panel.add_theme_stylebox_override("panel", gsb)
