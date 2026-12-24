extends CanvasLayer
class_name EndingScreen
## Cinematic Victory Ending Screen with bespoke animated transitions & unique SFX:
## - Ending 3 (Royal Thief): Giant golden Royal Cheese wedge swipes across screen + Royal Fanfare SFX.
## - Ending 6 (Perfect Crime): Diagonal yellow-black Crime Scene police tape pulls across screen + Tape/Siren SFX.
## - Press any key to skip transition cleanly (no accidental Space restart!).

signal restart_requested
signal quit_requested
signal main_menu_requested
signal retry_act_requested

const GOOD_ENDING_IMG := preload("res://assets/ui/ending_good.jpg")
const BAD_ENDING_IMG := preload("res://assets/ui/ending_bad.jpg")

@onready var center_container: Control = get_node_or_null("CenterContainer") as Control
@onready var title_label: Label = $CenterContainer/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $CenterContainer/Panel/VBox/SubtitleLabel
@onready var stats_label: Label = $CenterContainer/Panel/VBox/StatsLabel
@onready var restart_button: Button = $CenterContainer/Panel/VBox/ButtonRow/RestartButton
@onready var quit_button: Button = $CenterContainer/Panel/VBox/ButtonRow/QuitButton

var _black_curtain: ColorRect = null
var _bg_art: TextureRect = null
var _bg_tint: ColorRect = null
var _cheese_wipe: TextureRect = null
var _tape_top: TextureRect = null
var _tape_bot: TextureRect = null
var _skip_lbl: Label = null
var _ending_banner: PanelContainer = null
var _ending_banner_lbl: Label = null
var _banner_tween: Tween = null
var _trans_tween: Tween = null
var _dialogue_tween: Tween = null
var _sfx_player: AudioStreamPlayer = null
var _dialogue_voice_player: AudioStreamPlayer = null
var _dialogue_box: VBoxContainer = null
var _dialogue_speaker_lbl: Label = null
var _dialogue_text_lbl: Label = null

var _in_dialogue: bool = false
var _in_transition: bool = false
var _trans_elapsed: float = 0.0
var _reveal_elapsed: float = 0.0
var _pending_banner_text: String = ""
var _pending_is_perfect: bool = false
var _pending_is_good: bool = false


func _load_ui_tex_safe(res_path: String, fallback: Texture2D = null) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as Texture2D
		if loaded != null:
			return loaded
	if FileAccess.file_exists(res_path):
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(res_path)) == OK:
			return ImageTexture.create_from_image(img)
	return fallback


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_ensure_cinematic_layers()
	_build_ending_swipe_banner()
	if restart_button:
		restart_button.pressed.connect(_on_restart_pressed)
	if quit_button:
		quit_button.pressed.connect(_on_quit_pressed)


func _ensure_cinematic_layers() -> void:
	_black_curtain = ColorRect.new()
	_black_curtain.name = "EndingBlackCurtain"
	_black_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black_curtain.color = Color(0.01, 0.01, 0.01, 1.0)
	_black_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black_curtain)
	move_child(_black_curtain, 0)

	_bg_art = TextureRect.new()
	_bg_art.name = "EndingIllustrationBG"
	_bg_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_art)
	move_child(_bg_art, 1)

	_bg_tint = ColorRect.new()
	_bg_tint.name = "EndingIllustrationTint"
	_bg_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_tint.color = Color(0.03, 0.02, 0.01, 0.38)
	_bg_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_tint)
	move_child(_bg_tint, 2)

	# Ending 3 Transition: Giant Royal Cheese Wipe
	_cheese_wipe = TextureRect.new()
	_cheese_wipe.name = "RoyalCheeseWipe"
	_cheese_wipe.texture = _load_ui_tex_safe("res://assets/ui/cheese_wipe_royal.png", null)
	_cheese_wipe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cheese_wipe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cheese_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cheese_wipe.visible = false
	add_child(_cheese_wipe)

	# Ending 6 Transition: Dual Diagonal Crime Scene Police Tape Strips
	var tape_tex := _load_ui_tex_safe("res://assets/ui/police_tape_strip.png", null)
	_tape_top = TextureRect.new()
	_tape_top.name = "PoliceTapeTop"
	_tape_top.texture = tape_tex
	_tape_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tape_top.stretch_mode = TextureRect.STRETCH_SCALE
	_tape_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape_top.rotation_degrees = -9.0
	_tape_top.visible = false
	add_child(_tape_top)

	_tape_bot = TextureRect.new()
	_tape_bot.name = "PoliceTapeBot"
	_tape_bot.texture = tape_tex
	_tape_bot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tape_bot.stretch_mode = TextureRect.STRETCH_SCALE
	_tape_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape_bot.rotation_degrees = 8.0
	_tape_bot.visible = false
	add_child(_tape_bot)

	_skip_lbl = Label.new()
	_skip_lbl.name = "SkipHintLabel"
	_skip_lbl.text = "Press any key to skip"
	_skip_lbl.anchor_left = 1.0
	_skip_lbl.anchor_right = 1.0
	_skip_lbl.anchor_top = 1.0
	_skip_lbl.anchor_bottom = 1.0
	_skip_lbl.offset_left = -520.0
	_skip_lbl.offset_right = -32.0
	_skip_lbl.offset_top = -54.0
	_skip_lbl.offset_bottom = -20.0
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.add_theme_font_size_override("font_size", 17)
	_skip_lbl.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90, 0.86))
	_skip_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, 0.95))
	_skip_lbl.add_theme_constant_override("outline_size", 5)
	_skip_lbl.visible = false
	add_child(_skip_lbl)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "EndingScreenSFX"
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = 1.0
	add_child(_sfx_player)

	_dialogue_voice_player = AudioStreamPlayer.new()
	_dialogue_voice_player.name = "EndingDialogueVoice"
	_dialogue_voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_dialogue_voice_player.bus = &"Voice"
	_dialogue_voice_player.volume_db = 2.0
	add_child(_dialogue_voice_player)

	_dialogue_box = VBoxContainer.new()
	_dialogue_box.name = "PreEndingDialogueBox"
	_dialogue_box.anchor_left = 0.14
	_dialogue_box.anchor_right = 0.86
	_dialogue_box.anchor_top = 0.42
	_dialogue_box.anchor_bottom = 0.64
	_dialogue_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_dialogue_box.add_theme_constant_override("separation", 12)
	_dialogue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_box.visible = false
	add_child(_dialogue_box)

	_dialogue_speaker_lbl = Label.new()
	_dialogue_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialogue_speaker_lbl.add_theme_font_size_override("font_size", 22)
	_dialogue_speaker_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.28, 1.0))
	_dialogue_speaker_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_dialogue_speaker_lbl.add_theme_constant_override("outline_size", 5)
	_dialogue_box.add_child(_dialogue_speaker_lbl)

	_dialogue_text_lbl = Label.new()
	_dialogue_text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialogue_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text_lbl.add_theme_font_size_override("font_size", 32)
	_dialogue_text_lbl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.93, 1.0))
	_dialogue_text_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_dialogue_text_lbl.add_theme_constant_override("outline_size", 6)
	_dialogue_box.add_child(_dialogue_text_lbl)


func _build_ending_swipe_banner() -> void:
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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.04, 0.90)
	sb.border_color = Color(0.95, 0.72, 0.24, 0.95)
	sb.border_width_left = 6
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 26.0
	sb.content_margin_right = 32.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	_ending_banner.add_theme_stylebox_override("panel", sb)
	_ending_banner.visible = false
	add_child(_ending_banner)

	_ending_banner_lbl = Label.new()
	_ending_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ending_banner_lbl.add_theme_font_size_override("font_size", 34)
	_ending_banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_ending_banner.add_child(_ending_banner_lbl)


func _play_ending_wav(res_path: String) -> void:
	if _sfx_player == null or DisplayServer.get_name() == "headless":
		return
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		stream = load(res_path) as AudioStream
	if stream == null and FileAccess.file_exists(res_path):
		stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(res_path))
	if stream != null:
		_sfx_player.stop()
		_sfx_player.stream = stream
		_sfx_player.play()


func _play_voice_mp3(res_path: String) -> void:
	if _dialogue_voice_player == null or DisplayServer.get_name() == "headless":
		return
	if res_path.is_empty():
		_dialogue_voice_player.stop()
		return
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		stream = load(res_path) as AudioStream
	if stream == null and FileAccess.file_exists(res_path):
		stream = AudioStreamMP3.load_from_file(ProjectSettings.globalize_path(res_path))
	if stream != null:
		_dialogue_voice_player.stop()
		_dialogue_voice_player.stream = stream
		_dialogue_voice_player.play()


func _set_dialogue_line(speaker: String, text: String, voice_path: String) -> void:
	if _dialogue_box:
		_dialogue_box.visible = true
		_dialogue_box.move_to_front()
	if _dialogue_speaker_lbl:
		_dialogue_speaker_lbl.text = speaker
		if speaker == "SẾP":
			_dialogue_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36, 1.0))
		else:
			_dialogue_speaker_lbl.add_theme_color_override("font_color", Color(0.98, 0.80, 0.32, 1.0))
	if _dialogue_text_lbl:
		_dialogue_text_lbl.text = text
	_play_voice_mp3(voice_path)


func _start_pre_ending_dialogue(is_perfect: bool, is_good: bool) -> void:
	_pending_is_perfect = is_perfect
	_pending_is_good = is_good
	_in_dialogue = true
	_in_transition = true
	_trans_elapsed = 0.0
	if _dialogue_tween and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	if _trans_tween and _trans_tween.is_valid():
		_trans_tween.kill()

	var lines: Array[Dictionary] = []
	if is_perfect:
		lines = [
			{"speaker": "SẾP", "text": "\"Cậu nói gì cơ?!?! Một hồn ma đã tới ăn trộm đồ ư?\"", "voice": "res://assets/audio/voice/boss_perfect_1.mp3", "dur": 3.2},
			{"speaker": "ĐẦU BẾP", "text": "\"Dạ tôi không thấy gì hết ạ...\"", "voice": "res://assets/audio/voice/chef_perfect_2.mp3", "dur": 2.2},
			{"speaker": "SẾP", "text": "\"...\"", "voice": "", "dur": 1.0},
			{"speaker": "SẾP", "text": "\"Cậu bị sa thải!\"", "voice": "res://assets/audio/voice/boss_perfect_3.mp3", "dur": 1.9},
		]
	else:
		lines = [
			{"speaker": "SẾP", "text": "\"Thiệt hại trong nhà bếp cậu giải thích sao đây?\"", "voice": "res://assets/audio/voice/boss_act2_1.mp3", "dur": 2.8},
			{"speaker": "ĐẦU BẾP", "text": "\"Dạ thưa...\"", "voice": "res://assets/audio/voice/chef_act2_2.mp3", "dur": 1.6},
			{"speaker": "SẾP", "text": "\"Cậu bị sa thải!\"", "voice": "res://assets/audio/voice/boss_act2_3.mp3", "dur": 1.8},
			{"speaker": "ĐẦU BẾP", "text": "\"Con chuột chết tiệt!!\"", "voice": "res://assets/audio/voice/chef_act2_4.mp3", "dur": 2.1},
		]

	_dialogue_tween = create_tween()
	_dialogue_tween.tween_interval(0.35)
	for entry: Dictionary in lines:
		var spk := str(entry.get("speaker", ""))
		var txt := str(entry.get("text", ""))
		var vox := str(entry.get("voice", ""))
		var dur := float(entry.get("dur", 2.2))
		_dialogue_tween.tween_callback(_set_dialogue_line.bind(spk, txt, vox))
		_dialogue_tween.tween_interval(dur)
	_dialogue_tween.tween_callback(_begin_bespoke_transition)


func _begin_bespoke_transition() -> void:
	_in_dialogue = false
	if _dialogue_box:
		_dialogue_box.visible = false
	if _dialogue_voice_player:
		_dialogue_voice_player.stop()
	if _trans_tween and _trans_tween.is_valid():
		_trans_tween.kill()
	var vp_size := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 720)
	_trans_tween = create_tween()

	if _pending_is_perfect:
		# Ending 6: Crime Scene Police Tape zips diagonally across screen!
		_play_ending_wav("res://assets/audio/sfx/ending_6_perfect.wav")
		if _tape_top and _tape_bot:
			_tape_top.modulate.a = 1.0
			_tape_bot.modulate.a = 1.0
			_tape_top.visible = true
			_tape_bot.visible = true
			_tape_top.move_to_front()
			_tape_bot.move_to_front()
			_tape_top.size = Vector2(vp_size.x * 1.45, 118.0)
			_tape_bot.size = Vector2(vp_size.x * 1.45, 118.0)
			_tape_top.position = Vector2(-vp_size.x * 1.6, vp_size.y * 0.28)
			_tape_bot.position = Vector2(vp_size.x * 1.2, vp_size.y * 0.56)
			_trans_tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_trans_tween.tween_property(_tape_top, "position:x", -vp_size.x * 0.15, 0.55)
			_trans_tween.parallel().tween_property(_tape_bot, "position:x", -vp_size.x * 0.18, 0.62)
			_trans_tween.tween_interval(0.35)
			_trans_tween.tween_property(_bg_art, "modulate:a", 1.0, 0.55)
			_trans_tween.parallel().tween_property(_bg_tint, "modulate:a", 1.0, 0.55)
			_trans_tween.parallel().tween_property(_tape_top, "modulate:a", 0.0, 0.45)
			_trans_tween.parallel().tween_property(_tape_bot, "modulate:a", 0.0, 0.45)
			_trans_tween.tween_callback(_finish_transition_reveal)
	elif _pending_is_good:
		# Ending 3: Giant Royal Cheese wedge swipes horizontally across the screen!
		_play_ending_wav("res://assets/audio/sfx/ending_3_royal.wav")
		if _cheese_wipe:
			_cheese_wipe.visible = true
			_cheese_wipe.move_to_front()
			_cheese_wipe.size = Vector2(vp_size.y * 1.15, vp_size.y * 1.15)
			_cheese_wipe.position = Vector2(-vp_size.y * 1.25, -vp_size.y * 0.075)
			_trans_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			_trans_tween.tween_property(_cheese_wipe, "position:x", vp_size.x + 120.0, 1.15)
			_trans_tween.parallel().tween_property(_bg_art, "modulate:a", 1.0, 0.65).set_delay(0.35)
			_trans_tween.parallel().tween_property(_bg_tint, "modulate:a", 1.0, 0.65).set_delay(0.35)
			_trans_tween.tween_callback(_finish_transition_reveal)
	else:
		# Empty stomach fade from black
		_play_ending_wav("res://assets/audio/sfx/ending_1_dream.wav")
		_trans_tween.tween_interval(0.35)
		_trans_tween.tween_property(_bg_art, "modulate:a", 1.0, 0.65)
		_trans_tween.parallel().tween_property(_bg_tint, "modulate:a", 1.0, 0.65)
		_trans_tween.tween_callback(_finish_transition_reveal)


func _play_banner_swipe(text: String) -> void:
	if _ending_banner == null or _ending_banner_lbl == null:
		return
	_ending_banner_lbl.text = text
	_ending_banner.visible = true
	_ending_banner.reset_size()
	var target_w := maxf(_ending_banner.get_combined_minimum_size().x, 360.0)
	_ending_banner.offset_left = -target_w - 40.0
	_ending_banner.offset_right = -40.0
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.set_trans(Tween.TRANS_CUBIC)
	_banner_tween.set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(_ending_banner, "offset_left", 28.0, 0.55)
	_banner_tween.tween_property(_ending_banner, "offset_right", 28.0 + target_w, 0.55)


func _finish_transition_reveal() -> void:
	_in_dialogue = false
	_in_transition = false
	_reveal_elapsed = 0.0
	if _dialogue_tween and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	if _trans_tween and _trans_tween.is_valid():
		_trans_tween.kill()
	if _dialogue_box: _dialogue_box.visible = false
	if _dialogue_voice_player: _dialogue_voice_player.stop()
	if _cheese_wipe: _cheese_wipe.visible = false
	if _tape_top: _tape_top.visible = false
	if _tape_bot: _tape_bot.visible = false
	if _bg_art: _bg_art.modulate.a = 1.0
	if _bg_tint: _bg_tint.modulate.a = 0.15
	# Keep full-art cinematic view clean (NO legacy 2 buttons box!)
	if center_container:
		center_container.visible = false
	_play_banner_swipe(_pending_banner_text)
	if _skip_lbl:
		_skip_lbl.text = "[R] Retry Act   •   Press any key for Main Menu"
		_skip_lbl.visible = true
		_skip_lbl.move_to_front()


func _process(delta: float) -> void:
	if not visible:
		return
	if _in_transition:
		_trans_elapsed += delta
		if _skip_lbl and _trans_elapsed >= 0.45:
			_skip_lbl.text = "Press any key to skip"
			_skip_lbl.visible = true
	else:
		_reveal_elapsed += delta


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		if _in_transition:
			if _trans_elapsed >= 0.45:
				_finish_transition_reveal()
		elif _reveal_elapsed >= 0.55:
			var k := event as InputEventKey
			visible = false
			if get_tree():
				get_tree().paused = false
			if k.physical_keycode == KEY_R:
				retry_act_requested.emit()
			else:
				main_menu_requested.emit()


func show_ending(ending_id: String, stats: Dictionary) -> void:
	visible = true
	var is_perfect := ending_id == "PERFECT_CRIME"
	var is_good := ending_id == "GOOD_ENDING"
	if _bg_art:
		if is_perfect:
			_bg_art.texture = _load_ui_tex_safe("res://assets/ui/ending_6_perfect_crime.jpg", GOOD_ENDING_IMG)
		elif is_good:
			_bg_art.texture = _load_ui_tex_safe("res://assets/ui/ending_good.jpg", GOOD_ENDING_IMG)
		else:
			_bg_art.texture = _load_ui_tex_safe("res://assets/ui/ending_empty_stomach.jpg", BAD_ENDING_IMG)
		_bg_art.modulate.a = 0.0
	if _bg_tint:
		_bg_tint.modulate.a = 0.0
	if center_container:
		center_container.visible = false
		center_container.modulate.a = 0.0
	if _ending_banner:
		_ending_banner.visible = false

	_pending_banner_text = "Ending 6: Perfect Crime" if is_perfect else ("Ending 3: Royal Thief" if is_good else "Ending 2: Empty Stomach")

	var food := int(stats.get("food_count", 0))
	var quota := int(stats.get("good_ending_food_quota", 5))
	var cheese_ok := bool(stats.get("royal_cheese_secured", false))
	var blackouts := int(stats.get("blackout_count", 0))
	var grabs := int(stats.get("grab_count", 0))
	var incidents := int(stats.get("incident_count", 0))
	var time_sec := float(stats.get("survival_time", 0.0))
	var mins := int(time_sec) / 60
	var secs := int(time_sec) % 60

	if title_label:
		if is_perfect:
			title_label.text = "🕵️ PERFECT CRIME ENDING: VỤ TRỘM KHÔNG DẤU VẾT!"
			title_label.modulate = Color(0.75, 0.94, 1.0, 1.0)
		elif is_good:
			title_label.text = "👑 GOOD ENDING: VUA TRỘM BẾP HOÀN HẢO!"
			title_label.modulate = Color(1.0, 0.85, 0.25, 1.0)
		else:
			title_label.text = "🚪 BAD ENDING: THOÁT THÂN NHƯNG VẪN ĐÓI..."
			title_label.modulate = Color(1.0, 0.58, 0.28, 1.0)

	if subtitle_label:
		if is_perfect:
			subtitle_label.text = "Không một lần bị phát hiện từ đầu đến cuối! Két sắt trống trơn mà Công an cũng đành bó tay không tìm thấy bất kỳ dấu vết nào!"
		elif is_good:
			subtitle_label.text = "Bạn đã bảo toàn Phô Mai Hoàng Gia, gom đủ chỉ tiêu thức ăn và trốn thoát ngoạn mục!"
		else:
			var missing_parts: Array[String] = []
			if not cheese_ok:
				missing_parts.append("chưa lấy được Phô Mai Hoàng Gia")
			if food < quota:
				missing_parts.append("chưa đủ %d/%d thức ăn" % [food, quota])
			subtitle_label.text = "Chuột thoát được ra ngoài nhưng %s. Hãy thử lại để đạt kết thúc hoàn hảo!" % (", ".join(missing_parts) if not missing_parts.is_empty() else "vẫn còn đói")

	if stats_label:
		stats_label.text = "Phô Mai Hoàng Gia: %s  |  Thức ăn: %d / %d\nSố lần cúp điện: %d  |  Số lần bị tóm: %d  |  Sự cố: %d\nThời gian hoàn thành: %02d:%02d" % [
			"ĐÃ LẤY" if cheese_ok else "CHƯA CÓ", food, quota, blackouts, grabs, incidents, mins, secs
		]

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	# Play Black-Screen Pre-Ending Dialogue -> Bespoke Cinematic Transition!
	_start_pre_ending_dialogue(is_perfect, is_good)


func _on_restart_pressed() -> void:
	visible = false
	restart_requested.emit()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("reset_run"):
		gm.reset_run(DisplayServer.get_name() != "headless")


func _on_quit_pressed() -> void:
	quit_requested.emit()
	if DisplayServer.get_name() != "headless" and get_tree():
		get_tree().quit()


func _exit_tree() -> void:
	if _sfx_player and is_instance_valid(_sfx_player):
		_sfx_player.stop()
		_sfx_player.stream = null
	if _dialogue_voice_player and is_instance_valid(_dialogue_voice_player):
		_dialogue_voice_player.stop()
		_dialogue_voice_player.stream = null
