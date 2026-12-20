extends CanvasLayer
class_name DeathMenu
## Narrative Capture Cutscene (replaces generic "You Died"):
## 1) Shows Chef holding the mouse -> tossing the mouse away into the alley.
## 2) Fades to black with bilingual (Vietnamese / English) dialogue between the Chef & Manager revealing clues.
## Preserves legacy confirmation API for automated tests.

enum PendingAction {
	NONE,
	RESET,
	QUIT,
}

signal reset_confirmed
signal quit_confirmed_signal

const CHEF_HOLD_TEX := preload("res://assets/sprites/chef_hold_up_8dir.png")
const MOUSE_FIST_TEX := preload("res://assets/sprites/mouse_caught_fist_8dir.png")

const CLUE_DIALOGUES: Array = [
	[
		{
			"speaker": "ĐẦU BẾP / CHEF",
			"vi": "Lại con chuột ranh đó! Tôi vừa quăng nó ra bãi rác bên hông quán rồi, thưa sếp!",
			"en": "That little rat again! I just tossed it back into the side-alley trash, Boss!",
		},
		{
			"speaker": "SẾP / MANAGER",
			"vi": "Cẩn thận cái Cầu Dao Tổng trong Kho phía Bắc đấy... cúp điện là khóa lồng phô mai bung ngay.",
			"en": "Watch that Main Breaker in the North Storage... if the power cuts, the cheese vault lock drops.",
		},
	],
	[
		{
			"speaker": "SẾP / MANAGER",
			"vi": "Này, tôi để quên Chìa Khóa Đồng trên bàn chữ L trong Văn Phòng Quản Lý (MNG Office) rồi.",
			"en": "Hey, I left my Brass Key on the L-desk inside the Manager's Office.",
		},
		{
			"speaker": "ĐẦU BẾP / CHEF",
			"vi": "Yên tâm đi sếp, tôi khóa chặt cửa rồi — chỉ có cái lỗ chuột thông từ nhà vệ sinh là chưa kịp bịt...",
			"en": "Don't worry Boss, the door is shut — only that tiny mouse hole from the restrooms isn't sealed yet...",
		},
	],
	[
		{
			"speaker": "ĐẦU BẾP / CHEF",
			"vi": "Quái lạ thật! Cứ nghe tiếng chai lọ rơi vỡ ngoài Quầy Bar chữ U là tôi chạy ra chẳng thấy ai!",
			"en": "So weird! Every time a bottle crashes at the U-Bar, I rush out and nobody's there!",
		},
		{
			"speaker": "SẾP / MANAGER",
			"vi": "Nó đang dụ cậu rời khỏi Bếp đấy! Nhớ giữ mắt vào miếng Phô Mai Hoàng Gia trên Đảo Bếp!",
			"en": "It's luring you out of the Kitchen! Keep your eyes on the Royal Cheese on the Prep Island!",
		},
	],
	[
		{
			"speaker": "SẾP / MANAGER",
			"vi": "Tối nay quán tắt đèn thì tối như mực, cậu nhớ đi chậm dò đường lên Kho bật cầu dao ngay.",
			"en": "If the power goes out tonight it's pitch black — grope your way up to Storage and flip the breaker back.",
		},
		{
			"speaker": "ĐẦU BẾP / CHEF",
			"vi": "Rõ thưa sếp! Lần sau tôi mà tóm được nó trong bếp là hết đường bò về bãi rác!",
			"en": "Got it, Boss! Next time I catch it in the kitchen, it won't crawl back to the alley!",
		},
	],
]

@onready var legacy_center: Control = get_node_or_null("CenterContainer") as Control
@onready var reason_label: Label = get_node_or_null("CenterContainer/Panel/VBox/ReasonLabel") as Label
@onready var stats_label: Label = get_node_or_null("CenterContainer/Panel/VBox/StatsLabel") as Label
@onready var first_death_hint_label: Label = get_node_or_null("CenterContainer/Panel/VBox/FirstDeathHintLabel") as Label
@onready var main_buttons: HBoxContainer = get_node_or_null("CenterContainer/Panel/VBox/MainButtons") as HBoxContainer
@onready var reset_button: Button = get_node_or_null("CenterContainer/Panel/VBox/MainButtons/ResetButton") as Button
@onready var quit_button: Button = get_node_or_null("CenterContainer/Panel/VBox/MainButtons/QuitButton") as Button
@onready var confirm_panel: PanelContainer = get_node_or_null("CenterContainer/Panel/VBox/ConfirmPanel") as PanelContainer
@onready var confirm_label: Label = get_node_or_null("CenterContainer/Panel/VBox/ConfirmPanel/ConfirmVBox/ConfirmLabel") as Label
@onready var confirm_accept_button: Button = get_node_or_null("CenterContainer/Panel/VBox/ConfirmPanel/ConfirmVBox/ConfirmButtons/ConfirmAcceptButton") as Button
@onready var confirm_cancel_button: Button = get_node_or_null("CenterContainer/Panel/VBox/ConfirmPanel/ConfirmVBox/ConfirmButtons/ConfirmCancelButton") as Button

var pending_action: PendingAction = PendingAction.NONE
var quit_requested: bool = false

# Cutscene nodes
var _cinematic_root: Control = null
var _black_bg: ColorRect = null
var _chef_art: TextureRect = null
var _mouse_art: TextureRect = null
var _subtitle_box: VBoxContainer = null
var _speaker_label: Label = null
var _vi_label: Label = null
var _en_label: Label = null
var _continue_button: Button = null

var _cutscene_active: bool = false
var _cutscene_phase: int = 0 # 0 = toss anim, 1 = black screen dialogue
var _cutscene_time: float = 0.0
var _active_dialogue: Array = []
var _dialogue_idx: int = 0
var _dialogue_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if confirm_panel:
		confirm_panel.visible = false

	if reset_button:
		reset_button.pressed.connect(request_reset_confirmation)
	if quit_button:
		quit_button.pressed.connect(request_quit_confirmation)
	if confirm_accept_button:
		confirm_accept_button.pressed.connect(func(): confirm_pending_action(true))
	if confirm_cancel_button:
		confirm_cancel_button.pressed.connect(cancel_confirmation)

	_build_cinematic_overlay()


func _build_cinematic_overlay() -> void:
	_cinematic_root = Control.new()
	_cinematic_root.name = "CaptureCutsceneOverlay"
	_cinematic_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic_root.visible = false
	add_child(_cinematic_root)

	_black_bg = ColorRect.new()
	_black_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black_bg.color = Color(0.05, 0.03, 0.015, 0.92)
	_cinematic_root.add_child(_black_bg)

	# Chef holding mouse portrait (AtlasTexture slicing first frame of 4x2 sheet)
	_chef_art = TextureRect.new()
	var chef_atlas := AtlasTexture.new()
	chef_atlas.atlas = CHEF_HOLD_TEX
	chef_atlas.region = Rect2(0, 0, CHEF_HOLD_TEX.get_width() / 4.0, CHEF_HOLD_TEX.get_height() / 2.0)
	_chef_art.texture = chef_atlas
	_chef_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chef_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chef_art.set_anchors_preset(Control.PRESET_CENTER)
	_chef_art.offset_left = -220
	_chef_art.offset_top = -240
	_chef_art.offset_right = 220
	_chef_art.offset_bottom = 200
	_cinematic_root.add_child(_chef_art)

	# Mouse in fist sprite that gets tossed spinning off-screen!
	_mouse_art = TextureRect.new()
	var mouse_atlas := AtlasTexture.new()
	mouse_atlas.atlas = MOUSE_FIST_TEX
	mouse_atlas.region = Rect2(0, 0, MOUSE_FIST_TEX.get_width() / 4.0, MOUSE_FIST_TEX.get_height() / 2.0)
	_mouse_art.texture = mouse_atlas
	_mouse_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mouse_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mouse_art.set_anchors_preset(Control.PRESET_CENTER)
	_mouse_art.offset_left = -90
	_mouse_art.offset_top = -150
	_mouse_art.offset_right = 90
	_mouse_art.offset_bottom = 30
	_mouse_art.pivot_offset = Vector2(90, 90)
	_cinematic_root.add_child(_mouse_art)

	# Bilingual Subtitle Box at bottom of black screen
	_subtitle_box = VBoxContainer.new()
	_subtitle_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_box.offset_left = 80
	_subtitle_box.offset_right = -80
	_subtitle_box.offset_top = -190
	_subtitle_box.offset_bottom = -34
	_subtitle_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_subtitle_box.add_theme_constant_override("separation", 8)
	_subtitle_box.visible = false
	_cinematic_root.add_child(_subtitle_box)

	_speaker_label = Label.new()
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_label.add_theme_font_size_override("font_size", 16)
	_speaker_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.24))
	_subtitle_box.add_child(_speaker_label)

	_vi_label = Label.new()
	_vi_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vi_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vi_label.add_theme_font_size_override("font_size", 22)
	_vi_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.80))
	_subtitle_box.add_child(_vi_label)

	_en_label = Label.new()
	_en_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_en_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_en_label.add_theme_font_size_override("font_size", 16)
	_en_label.add_theme_color_override("font_color", Color(0.76, 0.66, 0.48))
	_subtitle_box.add_child(_en_label)

	_continue_button = Button.new()
	_continue_button.text = "Tỉnh dậy ở Bãi Rác  /  Wake up in the Alley  [Space]"
	_continue_button.custom_minimum_size = Vector2(360, 40)
	_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_continue_button.pressed.connect(_finish_cutscene_and_wake_in_alley)
	_continue_button.visible = false
	_subtitle_box.add_child(_continue_button)


func _process(delta: float) -> void:
	if not visible or not _cutscene_active:
		return

	_cutscene_time += delta
	if _cutscene_phase == 0:
		# Phase 0 (0.0 - 1.35s): Hold mouse tightly (0.0-0.55s), then TOSS mouse flying off-screen & fade to black!
		if _cutscene_time < 0.55:
			var shake_x := sin(_cutscene_time * 42.0) * 6.0
			_mouse_art.position.x += shake_x * delta * 10.0
		else:
			var t := clampf((_cutscene_time - 0.55) / 0.80, 0.0, 1.0)
			_mouse_art.offset_left = lerpf(-90.0, 560.0, t * t)
			_mouse_art.offset_right = _mouse_art.offset_left + 180.0
			_mouse_art.offset_top = lerpf(-150.0, -340.0, t)
			_mouse_art.offset_bottom = _mouse_art.offset_top + 180.0
			_mouse_art.rotation = t * 9.5
			_mouse_art.modulate.a = 1.0 - t
			_chef_art.modulate.a = 1.0 - t
			_black_bg.color = Color(0.05, 0.03, 0.015, 0.92).lerp(Color(0.01, 0.01, 0.01, 1.0), t)
		if _cutscene_time >= 1.35:
			_enter_dialogue_phase()
	elif _cutscene_phase == 1:
		_dialogue_timer += delta
		if _dialogue_idx < _active_dialogue.size() - 1 and _dialogue_timer >= 4.2:
			_dialogue_idx += 1
			_dialogue_timer = 0.0
			_show_current_dialogue_line()
		if _dialogue_idx >= _active_dialogue.size() - 1 and _dialogue_timer >= 1.2:
			_continue_button.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _cutscene_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE or event.physical_keycode == KEY_ENTER:
			if _cutscene_phase == 0:
				_enter_dialogue_phase()
			elif _dialogue_idx < _active_dialogue.size() - 1:
				_dialogue_idx += 1
				_dialogue_timer = 0.0
				_show_current_dialogue_line()
			else:
				_finish_cutscene_and_wake_in_alley()
			get_viewport().set_input_as_handled()


func _enter_dialogue_phase() -> void:
	_cutscene_phase = 1
	_chef_art.visible = false
	_mouse_art.visible = false
	_black_bg.color = Color(0.01, 0.01, 0.01, 1.0)
	_subtitle_box.visible = true
	_dialogue_idx = 0
	_dialogue_timer = 0.0
	_show_current_dialogue_line()


func _show_current_dialogue_line() -> void:
	if _active_dialogue.is_empty():
		return
	var line: Dictionary = _active_dialogue[clampi(_dialogue_idx, 0, _active_dialogue.size() - 1)]
	_speaker_label.text = str(line.get("speaker", ""))
	_vi_label.text = "\"%s\"" % str(line.get("vi", ""))
	_en_label.text = "\"%s\"" % str(line.get("en", ""))
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("chef_mutter", -4.0, randf_range(0.88, 1.08))


func _finish_cutscene_and_wake_in_alley() -> void:
	_cutscene_active = false
	visible = false
	reset_confirmed.emit()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("reset_run"):
		gm.reset_run(DisplayServer.get_name() != "headless")


func show_death_menu(reason: String, stats: Dictionary) -> void:
	visible = true
	pending_action = PendingAction.NONE
	quit_requested = false
	if confirm_panel:
		confirm_panel.visible = false
	if main_buttons:
		main_buttons.visible = true

	if reason_label:
		reason_label.text = reason if not reason.is_empty() else "Bị Lão Đầu Bếp tóm gọn!"

	var food := int(stats.get("food_count", 0))
	var incidents := int(stats.get("incident_count", 0))
	var grabs := int(stats.get("grab_count", 0))
	var time_sec := float(stats.get("survival_time", 0.0))
	var mins := int(time_sec) / 60
	var secs := int(time_sec) % 60
	if stats_label:
		stats_label.text = "Đồ ăn đã gom: %d | Số lần khả nghi: %d\nSố lần bị tóm: %d | Thời gian sống sót: %02d:%02d" % [food, incidents, grabs, mins, secs]

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		# Show cinematic Chef-toss + bilingual clue dialogue instead of generic "Game Over"!
		if legacy_center:
			legacy_center.visible = false
		if _cinematic_root:
			_cinematic_root.visible = true
			_chef_art.visible = true
			_chef_art.modulate.a = 1.0
			_mouse_art.visible = true
			_mouse_art.modulate.a = 1.0
			_mouse_art.offset_left = -90.0
			_mouse_art.offset_right = 90.0
			_mouse_art.offset_top = -150.0
			_mouse_art.offset_bottom = 30.0
			_mouse_art.rotation = 0.0
			_black_bg.color = Color(0.05, 0.03, 0.015, 0.92)
			_subtitle_box.visible = false
			_continue_button.visible = false
			var gm := get_node_or_null("/root/GameManager")
			var d_idx := maxi(int(gm.get("death_count")) - 1, 0) if gm else 0
			_active_dialogue = CLUE_DIALOGUES[d_idx % CLUE_DIALOGUES.size()]
			_cutscene_phase = 0
			_cutscene_time = 0.0
			_cutscene_active = true


func request_reset_confirmation() -> void:
	pending_action = PendingAction.RESET
	if confirm_label:
		confirm_label.text = "Bạn có chắc muốn reset toàn bộ màn chơi và chơi lại từ đầu?"
	if confirm_accept_button:
		confirm_accept_button.text = "Xác nhận Reset"
	if confirm_panel:
		confirm_panel.visible = true


func request_quit_confirmation() -> void:
	pending_action = PendingAction.QUIT
	if confirm_label:
		confirm_label.text = "Bạn có chắc muốn thoát hoàn toàn khỏi game?"
	if confirm_accept_button:
		confirm_accept_button.text = "Xác nhận Thoát"
	if confirm_panel:
		confirm_panel.visible = true


func cancel_confirmation() -> void:
	pending_action = PendingAction.NONE
	if confirm_panel:
		confirm_panel.visible = false


func confirm_pending_action(allow_os_quit: bool = true) -> void:
	var action := pending_action
	pending_action = PendingAction.NONE
	if confirm_panel:
		confirm_panel.visible = false

	match action:
		PendingAction.RESET:
			visible = false
			reset_confirmed.emit()
			var gm := get_node_or_null("/root/GameManager")
			if gm and gm.has_method("reset_run"):
				gm.reset_run(DisplayServer.get_name() != "headless")
		PendingAction.QUIT:
			quit_requested = true
			quit_confirmed_signal.emit()
			get_tree().paused = false
			if allow_os_quit and DisplayServer.get_name() != "headless":
				get_tree().quit()
