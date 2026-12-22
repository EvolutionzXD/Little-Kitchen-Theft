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
signal main_menu_requested

const CARRY_ILLUST := preload("res://assets/ui/bad_ending_carry.jpg")
const TRASH_ILLUST := preload("res://assets/ui/ending_bad.jpg")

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
			"vi": "Quái lạ thật! Cứ nghe tiếng chai lọ rơi vỡ ngoài Sảnh Ăn Nhanh là tôi chạy ra chẳng thấy ai!",
			"en": "So weird! Every time a bottle crashes in the Dining Hall, I rush out and nobody's there!",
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
var _scare_flash_rect: ColorRect = null
var _scare_hand_rect: TextureRect = null
var _scare_audio_player: AudioStreamPlayer = null
var _dream_art: TextureRect = null
var _ending_banner: PanelContainer = null
var _ending_banner_lbl: Label = null
var _ending_banner_tween: Tween = null
var _subtitle_box: VBoxContainer = null
var _speaker_label: Label = null
var _vi_label: Label = null
var _en_label: Label = null
var _button_row: HBoxContainer = null
var _continue_button: Button = null
var _main_menu_button: Button = null

var _cutscene_active: bool = false
var _is_dream_ending: bool = false
var _is_non_capture_ending: bool = false
var _non_capture_art_path: String = ""
var _non_capture_banner_text: String = ""
var _non_capture_banner_fired: bool = false
var _cutscene_phase: int = -1 # -1 = horror jumpscare, 0 = toss anim, 1 = black screen dialogue, 2 = Ending 1 Just a dream, 3 = Black fade -> Non-capture Ending (e.g. Ending 5: Yummy)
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

	# Frame 1: Fullscreen hand-drawn illustration of Chef carrying mouse by fist
	_chef_art = TextureRect.new()
	_chef_art.texture = _load_ui_tex_safe("res://assets/ui/bad_ending_carry.jpg", CARRY_ILLUST)
	_chef_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chef_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_chef_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic_root.add_child(_chef_art)

	# Frame 2: Fullscreen hand-drawn illustration of Mouse tossed flat inside the Dumpster!
	_mouse_art = TextureRect.new()
	_mouse_art.texture = _load_ui_tex_safe("res://assets/ui/ending_bad.jpg", TRASH_ILLUST)
	_mouse_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mouse_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_mouse_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mouse_art.modulate.a = 0.0
	_cinematic_root.add_child(_mouse_art)

	# Frame 3: Ending 1 "Just a dream" — Mouse jolts awake in the alley!
	_dream_art = TextureRect.new()
	_dream_art.name = "DreamWakeupArt"
	_dream_art.texture = _load_ui_tex_safe("res://assets/ui/ending_dream_wakeup.jpg", TRASH_ILLUST)
	_dream_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dream_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dream_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dream_art.visible = false
	_cinematic_root.add_child(_dream_art)

	# Top-Left Sleek Swipe-In Banner (NEVER overlaps bottom subtitles or buttons!)
	_ending_banner = PanelContainer.new()
	_ending_banner.name = "EndingSwipeBanner"
	_ending_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_banner.anchor_left = 0.0
	_ending_banner.anchor_right = 0.0
	_ending_banner.anchor_top = 0.0
	_ending_banner.anchor_bottom = 0.0
	_ending_banner.offset_left = -760.0
	_ending_banner.offset_right = -20.0
	_ending_banner.offset_top = 26.0
	_ending_banner.offset_bottom = 102.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.03, 0.03, 0.04, 0.90)
	bsb.border_color = Color(0.95, 0.72, 0.24, 0.95)
	bsb.border_width_left = 6
	bsb.set_corner_radius_all(6)
	bsb.content_margin_left = 26.0
	bsb.content_margin_right = 32.0
	bsb.content_margin_top = 14.0
	bsb.content_margin_bottom = 14.0
	_ending_banner.add_theme_stylebox_override("panel", bsb)
	_ending_banner.visible = false
	_cinematic_root.add_child(_ending_banner)

	_ending_banner_lbl = Label.new()
	_ending_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ending_banner_lbl.add_theme_font_size_override("font_size", 34)
	_ending_banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_ending_banner.add_child(_ending_banner_lbl)

	# Bottom Subtitle + Button Container with readable dark backdrop (always clear of top banner!)
	var sub_panel := PanelContainer.new()
	sub_panel.name = "SubtitleBackdropPanel"
	sub_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sub_panel.offset_left = 96
	sub_panel.offset_right = -96
	sub_panel.offset_top = -182
	sub_panel.offset_bottom = -22
	var sub_sb := StyleBoxFlat.new()
	sub_sb.bg_color = Color(0.03, 0.03, 0.05, 0.86)
	sub_sb.border_color = Color(0.95, 0.74, 0.28, 0.38)
	sub_sb.set_border_width_all(1)
	sub_sb.set_corner_radius_all(10)
	sub_sb.content_margin_left = 28.0
	sub_sb.content_margin_right = 28.0
	sub_sb.content_margin_top = 14.0
	sub_sb.content_margin_bottom = 14.0
	sub_panel.add_theme_stylebox_override("panel", sub_sb)
	sub_panel.visible = false
	_cinematic_root.add_child(sub_panel)

	_subtitle_box = VBoxContainer.new()
	_subtitle_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_subtitle_box.add_theme_constant_override("separation", 8)
	_subtitle_box.visible = false
	_subtitle_box.visibility_changed.connect(func():
		sub_panel.visible = _subtitle_box.visible
	)
	sub_panel.add_child(_subtitle_box)

	_speaker_label = Label.new()
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_label.add_theme_font_size_override("font_size", 16)
	_speaker_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.24))
	_subtitle_box.add_child(_speaker_label)

	_vi_label = Label.new()
	_vi_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vi_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vi_label.add_theme_font_size_override("font_size", 21)
	_vi_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.80))
	_subtitle_box.add_child(_vi_label)

	_en_label = Label.new()
	_en_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_en_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_en_label.add_theme_font_size_override("font_size", 15)
	_en_label.add_theme_color_override("font_color", Color(0.76, 0.66, 0.48))
	_subtitle_box.add_child(_en_label)

	_button_row = HBoxContainer.new()
	_button_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button_row.add_theme_constant_override("separation", 18)
	_button_row.visible = false
	_subtitle_box.add_child(_button_row)

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.14, 0.12, 0.10, 0.95)
	btn_norm.border_color = Color(0.92, 0.70, 0.26, 0.85)
	btn_norm.set_border_width_all(2)
	btn_norm.set_corner_radius_all(6)
	var btn_hov := StyleBoxFlat.new()
	btn_hov.bg_color = Color(0.24, 0.19, 0.12, 0.98)
	btn_hov.border_color = Color(1.0, 0.85, 0.42, 1.0)
	btn_hov.set_border_width_all(2)
	btn_hov.set_corner_radius_all(6)

	_continue_button = Button.new()
	_continue_button.text = "Chơi lại / Retry  [Space]"
	_continue_button.custom_minimum_size = Vector2(260, 42)
	_continue_button.add_theme_stylebox_override("normal", btn_norm)
	_continue_button.add_theme_stylebox_override("hover", btn_hov)
	_continue_button.add_theme_stylebox_override("pressed", btn_hov)
	_continue_button.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	_continue_button.pressed.connect(_finish_cutscene_and_wake_in_alley)
	_button_row.add_child(_continue_button)

	_main_menu_button = Button.new()
	_main_menu_button.text = "Về Màn Hình Chính / Main Menu  [M]"
	_main_menu_button.custom_minimum_size = Vector2(300, 42)
	_main_menu_button.add_theme_stylebox_override("normal", btn_norm)
	_main_menu_button.add_theme_stylebox_override("hover", btn_hov)
	_main_menu_button.add_theme_stylebox_override("pressed", btn_hov)
	_main_menu_button.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	_main_menu_button.pressed.connect(_return_to_main_menu)
	_button_row.add_child(_main_menu_button)

	# === PHASE -1: HORROR JUMPSCARE OVERLAY (Red/Black Strobe + Lunging Giant Chef Hand!) ===
	_scare_flash_rect = ColorRect.new()
	_scare_flash_rect.name = "JumpscareFlashRect"
	_scare_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scare_flash_rect.color = Color(0.82, 0.04, 0.04, 1.0)
	_scare_flash_rect.visible = false
	_cinematic_root.add_child(_scare_flash_rect)

	_scare_hand_rect = TextureRect.new()
	_scare_hand_rect.name = "JumpscareHandRect"
	_scare_hand_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scare_hand_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_scare_hand_rect.set_anchors_preset(Control.PRESET_CENTER)
	_scare_hand_rect.offset_left = -280.0
	_scare_hand_rect.offset_top = -280.0
	_scare_hand_rect.offset_right = 280.0
	_scare_hand_rect.offset_bottom = 280.0
	_scare_hand_rect.pivot_offset = Vector2(280.0, 280.0)
	_scare_hand_rect.visible = false
	_scare_hand_rect.texture = _load_jumpscare_hand_texture()
	_cinematic_root.add_child(_scare_hand_rect)

	_scare_audio_player = AudioStreamPlayer.new()
	_scare_audio_player.name = "JumpscareStingPlayer"
	_scare_audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_scare_audio_player.bus = &"SFX"
	_scare_audio_player.volume_db = 2.5
	_scare_audio_player.stream = _load_jumpscare_sting_stream()
	add_child(_scare_audio_player)


func _load_ui_tex_safe(res_path: String, fallback: Texture2D = null) -> Texture2D:
	if FileAccess.file_exists(res_path):
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(res_path)) == OK:
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return fallback


func _play_ending_banner_swipe(banner_text: String) -> void:
	if _ending_banner == null or _ending_banner_lbl == null:
		return
	_ending_banner_lbl.text = banner_text
	_ending_banner.visible = true
	_ending_banner.reset_size()
	var target_w := maxf(_ending_banner.get_combined_minimum_size().x, 360.0)
	_ending_banner.offset_left = -target_w - 40.0
	_ending_banner.offset_right = -40.0
	if _ending_banner_tween and _ending_banner_tween.is_valid():
		_ending_banner_tween.kill()
	_ending_banner_tween = create_tween()
	_ending_banner_tween.set_parallel(true)
	_ending_banner_tween.set_trans(Tween.TRANS_CUBIC)
	_ending_banner_tween.set_ease(Tween.EASE_OUT)
	_ending_banner_tween.tween_property(_ending_banner, "offset_left", 28.0, 0.55)
	_ending_banner_tween.tween_property(_ending_banner, "offset_right", 28.0 + target_w, 0.55)


func _load_jumpscare_hand_texture() -> Texture2D:
	return _load_ui_tex_safe("res://assets/ui/chef_jumpscare_hand.png", null)


func _load_jumpscare_sting_stream() -> AudioStream:
	var res_path := "res://assets/audio/sfx/jumpscare_sting.wav"
	if FileAccess.file_exists(res_path):
		var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(res_path))
		if wav != null:
			return wav
	if ResourceLoader.exists(res_path):
		return load(res_path) as AudioStream
	return null


func _play_jumpscare_sting() -> void:
	if _scare_audio_player and _scare_audio_player.stream != null:
		_scare_audio_player.stop()
		_scare_audio_player.play()
		return
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("chef_alert", 4.0, 0.65)


func _process(delta: float) -> void:
	if not visible or not _cutscene_active:
		return

	_cutscene_time += delta
	if _cutscene_phase == -1:
		# Phase -1 (0.0 - 1.15s): Horror Jumpscare!
		# 0.00 - 0.85s: Rapid Red/Black strobe + giant Chef hand lunging right into player's face!
		# 0.85 - 1.15s: Hard cut to pitch black silence before transitioning into Ending!
		if _cutscene_time < 0.85:
			var is_red := (int(floor(_cutscene_time * 22.0)) % 2) == 0
			if _scare_flash_rect:
				_scare_flash_rect.visible = true
				_scare_flash_rect.color = Color(0.84, 0.04, 0.04, 1.0) if is_red else Color(0.02, 0.01, 0.01, 1.0)
			if _scare_hand_rect:
				_scare_hand_rect.visible = true
				var lunge_u := clampf(_cutscene_time / 0.28, 0.0, 1.0)
				var hand_scale := lerpf(0.22, 2.65, pow(lunge_u, 0.36))
				if _cutscene_time >= 0.28:
					hand_scale += sin(_cutscene_time * 48.0) * 0.14
				_scare_hand_rect.scale = Vector2(hand_scale, hand_scale)
				var jx := randf_range(-28.0, 28.0)
				var jy := randf_range(-28.0, 28.0)
				_scare_hand_rect.offset_left = -280.0 + jx
				_scare_hand_rect.offset_right = 280.0 + jx
				_scare_hand_rect.offset_top = -280.0 + jy
				_scare_hand_rect.offset_bottom = 280.0 + jy
				_scare_hand_rect.rotation_degrees = randf_range(-14.0, 14.0)
		elif _cutscene_time < 1.15:
			if _scare_flash_rect:
				_scare_flash_rect.visible = true
				_scare_flash_rect.color = Color(0.01, 0.01, 0.01, 1.0)
			if _scare_hand_rect:
				_scare_hand_rect.visible = false
		else:
			if _scare_flash_rect:
				_scare_flash_rect.visible = false
			if _scare_hand_rect:
				_scare_hand_rect.visible = false
			if _is_dream_ending:
				_cutscene_phase = 2
				_cutscene_time = 0.0
				if _chef_art:
					_chef_art.visible = false
				if _mouse_art:
					_mouse_art.visible = false
				if _dream_art:
					_dream_art.texture = _load_ui_tex_safe("res://assets/ui/ending_dream_wakeup.jpg", TRASH_ILLUST)
					_dream_art.visible = true
					_dream_art.modulate.a = 0.0
				_play_ending_banner_swipe("Ending 1: Just a dream")
			else:
				_cutscene_phase = 0
				_cutscene_time = 0.0
				_play_ending_banner_swipe("Caught! Tossed to the Alley")
	elif _cutscene_phase == 3:
		# Non-capture death (Ending 5: Yummy / Poison / OOB): 0.45s pitch-black screen -> fade into Diffusion Ending art!
		if _cutscene_time >= 0.45:
			if not _non_capture_banner_fired:
				_non_capture_banner_fired = true
				if _dream_art:
					_dream_art.texture = _load_ui_tex_safe(_non_capture_art_path, TRASH_ILLUST)
					_dream_art.visible = true
					_dream_art.modulate.a = 0.0
				_play_ending_banner_swipe(_non_capture_banner_text)
			if _dream_art:
				_dream_art.modulate.a = clampf((_cutscene_time - 0.45) / 0.60, 0.0, 1.0)
		if _cutscene_time >= 2.0 and _button_row:
			_subtitle_box.visible = true
			_speaker_label.visible = false
			_vi_label.visible = false
			_en_label.visible = false
			_button_row.visible = true
	elif _cutscene_phase == 2:
		# Ending 1: Just a dream — Mouse jolts awake in the alley!
		if _dream_art:
			_dream_art.modulate.a = clampf(_cutscene_time / 0.55, 0.0, 1.0)
		if _cutscene_time >= 1.8 and _button_row:
			_subtitle_box.visible = true
			_speaker_label.visible = false
			_vi_label.visible = false
			_en_label.visible = false
			_button_row.visible = true
	elif _cutscene_phase == 0:
		# Phase 0 (0.0 - 3.4s):
		# 0.0 - 1.5s: Chef striding away holding mouse (bad_ending_carry.jpg)
		# 1.5 - 2.9s: Crossfade to Mouse dumped inside the open dumpster (ending_bad.jpg)
		# 2.9 - 3.4s: Fade to black -> bilingual Chef & Manager clue dialogue!
		if _cutscene_time < 1.5:
			_chef_art.modulate.a = 1.0
			_mouse_art.modulate.a = 0.0
		elif _cutscene_time < 2.9:
			var t_swap := clampf((_cutscene_time - 1.5) / 0.45, 0.0, 1.0)
			_chef_art.modulate.a = 1.0 - t_swap
			_mouse_art.modulate.a = t_swap
		else:
			var t_fade := clampf((_cutscene_time - 2.9) / 0.50, 0.0, 1.0)
			_chef_art.modulate.a = 0.0
			_mouse_art.modulate.a = 1.0 - t_fade
			_black_bg.color = Color(0.01, 0.01, 0.01, 1.0)
		if _cutscene_time >= 3.4:
			_enter_dialogue_phase()
	elif _cutscene_phase == 1:
		_dialogue_timer += delta
		if _dialogue_idx < _active_dialogue.size() - 1 and _dialogue_timer >= 4.2:
			_dialogue_idx += 1
			_dialogue_timer = 0.0
			_show_current_dialogue_line()
		if _dialogue_idx >= _active_dialogue.size() - 1 and _dialogue_timer >= 1.2:
			if _button_row:
				_button_row.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _cutscene_active:
		return
	if event is InputEventKey:
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		if not event.pressed or event.echo:
			return
		if event.physical_keycode == KEY_M:
			if _cutscene_phase == -1:
				return
			_return_to_main_menu()
			return
		if event.physical_keycode == KEY_SPACE or event.physical_keycode == KEY_ENTER:
			if _cutscene_phase == -1:
				return
			if _cutscene_phase == 2 or _cutscene_phase == 3:
				if _cutscene_time >= 1.2:
					_finish_cutscene_and_wake_in_alley()
				return
			if _cutscene_phase == 0:
				_enter_dialogue_phase()
			elif _dialogue_idx < _active_dialogue.size() - 1:
				_dialogue_idx += 1
				_dialogue_timer = 0.0
				_show_current_dialogue_line()
			else:
				_finish_cutscene_and_wake_in_alley()


func _enter_dialogue_phase() -> void:
	_cutscene_phase = 1
	_chef_art.visible = false
	_mouse_art.visible = false
	_black_bg.color = Color(0.01, 0.01, 0.01, 1.0)
	_speaker_label.visible = true
	_vi_label.visible = true
	_en_label.visible = true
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
	var gm := get_node_or_null("/root/GameManager") if is_inside_tree() else null
	reset_confirmed.emit()
	if gm and is_instance_valid(gm) and gm.has_method("reset_run"):
		gm.reset_run(DisplayServer.get_name() != "headless")


func _return_to_main_menu() -> void:
	_cutscene_active = false
	visible = false
	if get_tree():
		get_tree().paused = false
	main_menu_requested.emit()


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
			_is_dream_ending = (reason == "ENDING_1_DREAM")
			var r_low := reason.to_lower()
			_is_non_capture_ending = (reason == "ENDING_5_YUMMY") or (reason == "ENDING_4_NO_RETURN") or r_low.contains("độc") or r_low.contains("poison") or r_low.contains("rơi") or r_low.contains("oob")
			_non_capture_banner_fired = false
			if reason == "ENDING_5_YUMMY":
				_non_capture_art_path = "res://assets/ui/ending_yummy_hotpot.jpg"
				_non_capture_banner_text = "Ending 5: Yummy"
			elif reason == "ENDING_4_NO_RETURN":
				_non_capture_art_path = "res://assets/ui/ending_4_no_return.jpg"
				_non_capture_banner_text = "Ending 4: No Return"
			else:
				_non_capture_art_path = "res://assets/ui/ending_bad.jpg"
				_non_capture_banner_text = "Ending 4: Bad Luck"
			_chef_art.texture = _load_ui_tex_safe("res://assets/ui/bad_ending_carry.jpg", CARRY_ILLUST)
			_mouse_art.texture = _load_ui_tex_safe("res://assets/ui/ending_bad.jpg", TRASH_ILLUST)
			_chef_art.visible = (not _is_dream_ending) and (not _is_non_capture_ending)
			_chef_art.modulate.a = 1.0
			_mouse_art.visible = (not _is_dream_ending) and (not _is_non_capture_ending)
			_mouse_art.modulate.a = 0.0
			if _dream_art:
				_dream_art.visible = false
				_dream_art.modulate.a = 0.0
			if _ending_banner:
				_ending_banner.visible = false
			_black_bg.color = Color(0.01, 0.01, 0.01, 1.0)
			_subtitle_box.visible = false
			if _button_row:
				_button_row.visible = false
			if _is_non_capture_ending:
				if _scare_flash_rect:
					_scare_flash_rect.visible = false
				if _scare_hand_rect:
					_scare_hand_rect.visible = false
				_cutscene_phase = 3
				_cutscene_time = 0.0
				_cutscene_active = true
			else:
				if _scare_flash_rect:
					_scare_flash_rect.visible = true
					_scare_flash_rect.color = Color(0.84, 0.04, 0.04, 1.0)
				if _scare_hand_rect:
					_scare_hand_rect.visible = true
					_scare_hand_rect.scale = Vector2(0.22, 0.22)
					_scare_hand_rect.rotation_degrees = 0.0
				var gm := get_node_or_null("/root/GameManager")
				var d_idx := maxi(int(gm.get("death_count")) - 1, 0) if gm else 0
				var json_dialogues := _load_clue_dialogues_from_json()
				var pool: Array = json_dialogues if not json_dialogues.is_empty() else CLUE_DIALOGUES
				_active_dialogue = pool[d_idx % pool.size()]
				_cutscene_phase = -1
				_cutscene_time = 0.0
				_cutscene_active = true
				_play_jumpscare_sting()


func _load_clue_dialogues_from_json() -> Array:
	if not FileAccess.file_exists("res://data/dialogues.json"):
		return []
	var f := FileAccess.open("res://data/dialogues.json", FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		var arr: Variant = (parsed as Dictionary).get("death_clue_dialogues", [])
		if typeof(arr) == TYPE_ARRAY:
			return arr as Array
	return []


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
			var gm := get_node_or_null("/root/GameManager") if is_inside_tree() else null
			reset_confirmed.emit()
			if gm and is_instance_valid(gm) and gm.has_method("reset_run"):
				gm.reset_run(DisplayServer.get_name() != "headless")
		PendingAction.QUIT:
			quit_requested = true
			var tree := get_tree()
			quit_confirmed_signal.emit()
			if tree:
				tree.paused = false
				if allow_os_quit and DisplayServer.get_name() != "headless":
					tree.quit()
