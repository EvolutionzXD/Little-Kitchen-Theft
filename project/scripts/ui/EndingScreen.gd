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
var _action_row: HBoxContainer = null
var _retry_btn: Button = null
var _menu_btn: Button = null
var _banner_tween: Tween = null
var _trans_tween: Tween = null
var _sfx_player: AudioStreamPlayer = null

var _in_dialogue: bool = false
var _in_transition: bool = false
var _trans_elapsed: float = 0.0
var _reveal_elapsed: float = 0.0
var _pending_banner_text: String = ""
var _pending_dialogue_cue: String = ""
var _pending_is_perfect: bool = false
var _pending_is_good: bool = false
var _pending_is_secret_lore: bool = false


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


func _tr_pair(vi_text: String, en_text: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi_text, en_text))
	return vi_text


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
	_skip_lbl.text = _tr_pair("[Space / Enter] Bỏ qua hiệu ứng", "[Space / Enter] Skip transition")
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

	# Bottom-Right explicit action buttons (Ending ONLY closes on explicit click or [R] / [Enter] / [Esc])
	_action_row = HBoxContainer.new()
	_action_row.name = "EndingActionRow"
	_action_row.anchor_left = 1.0
	_action_row.anchor_right = 1.0
	_action_row.anchor_top = 1.0
	_action_row.anchor_bottom = 1.0
	_action_row.offset_left = -500.0
	_action_row.offset_right = -28.0
	_action_row.offset_top = -82.0
	_action_row.offset_bottom = -26.0
	_action_row.alignment = BoxContainer.ALIGNMENT_END
	_action_row.add_theme_constant_override("separation", 14)
	_action_row.visible = false
	add_child(_action_row)

	_retry_btn = _make_action_btn(_tr_pair("[R] Chơi lại Act", "[R] Retry Act"))
	_retry_btn.pressed.connect(_trigger_retry_act)
	_action_row.add_child(_retry_btn)

	_menu_btn = _make_action_btn(_tr_pair("[Enter / Esc] Về Menu", "[Enter / Esc] Main Menu"))
	_menu_btn.pressed.connect(_trigger_main_menu)
	_action_row.add_child(_menu_btn)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "EndingScreenSFX"
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = 1.0
	add_child(_sfx_player)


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
	if ResourceLoader.exists("res://assets/fonts/Anton-Regular.ttf"):
		var anton := load("res://assets/fonts/Anton-Regular.ttf") as Font
		if anton:
			_ending_banner_lbl.add_theme_font_override("font", anton)
	_ending_banner_lbl.add_theme_font_size_override("font_size", 36)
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


func _get_narrator() -> Node:
	if not is_inside_tree() or get_tree() == null:
		return null
	return get_tree().get_first_node_in_group("subconscious_voice")


func _start_pre_ending_dialogue(is_perfect: bool, is_good: bool, is_secret_lore: bool = false) -> void:
	_pending_is_perfect = is_perfect
	_pending_is_good = is_good
	_pending_is_secret_lore = is_secret_lore
	if is_secret_lore:
		_pending_dialogue_cue = "ending_secret_lore_intro"
	else:
		_pending_dialogue_cue = "ending_perfect_crime_intro" if is_perfect else "ending_act2_victory_intro"
	_in_dialogue = true
	_in_transition = true
	_trans_elapsed = 0.0
	if _trans_tween and _trans_tween.is_valid():
		_trans_tween.kill()

	var svs := _get_narrator()
	if svs == null or not svs.has_method("play_cue"):
		_begin_bespoke_transition()
		return
	if svs.has_signal("cue_finished") and not svs.is_connected("cue_finished", _on_narrator_cue_finished):
		svs.connect("cue_finished", _on_narrator_cue_finished)
	svs.call("play_cue", _pending_dialogue_cue, false)


func _on_narrator_cue_finished(cue_id: String) -> void:
	if _in_dialogue and cue_id == _pending_dialogue_cue:
		_begin_bespoke_transition()


func _begin_bespoke_transition() -> void:
	_in_dialogue = false
	if _trans_tween and _trans_tween.is_valid():
		_trans_tween.kill()
	var vp_size := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 720)
	_trans_tween = create_tween()

	if _pending_is_secret_lore:
		# Ending 9 (Secret Lore): Surreal white-to-gold awakening flash echoing Prologue!
		_play_ending_wav("res://assets/audio/sfx/ending_6_perfect.wav")
		if _black_curtain:
			_black_curtain.color = Color(0.96, 0.96, 0.98, 1.0)
			_trans_tween.tween_property(_black_curtain, "color", Color(0.02, 0.02, 0.03, 1.0), 0.55)
		_trans_tween.tween_property(_bg_art, "modulate:a", 1.0, 0.85)
		_trans_tween.parallel().tween_property(_bg_tint, "modulate:a", 1.0, 0.85)
		_trans_tween.tween_callback(_finish_transition_reveal)
	elif _pending_is_perfect:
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


func _make_action_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(210, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.96, 0.95, 0.90, 0.98))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.90)
	sb.border_color = Color(0.95, 0.78, 0.35, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	var hsb := sb.duplicate() as StyleBoxFlat
	hsb.bg_color = Color(0.15, 0.13, 0.09, 0.96)
	hsb.border_color = Color(1.0, 0.88, 0.48, 0.95)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hsb)
	b.add_theme_stylebox_override("pressed", hsb)
	return b


func _trigger_retry_act() -> void:
	if not visible:
		return
	var tree := get_tree()
	visible = false
	if _action_row:
		_action_row.visible = false
	if tree:
		tree.paused = false
	retry_act_requested.emit()


func _trigger_main_menu() -> void:
	if not visible:
		return
	var tree := get_tree()
	visible = false
	if _action_row:
		_action_row.visible = false
	if tree:
		tree.paused = false
	main_menu_requested.emit()


func _finish_transition_reveal() -> void:
	var was_in_dialogue := _in_dialogue
	_in_dialogue = false
	_in_transition = false
	_reveal_elapsed = 0.0
	if _trans_tween and _trans_tween.is_valid():
		_trans_tween.kill()
	if was_in_dialogue:
		var svs := _get_narrator()
		if svs and svs.has_method("stop_current"):
			svs.call("stop_current")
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
		_skip_lbl.visible = false
	if _retry_btn:
		_retry_btn.text = _tr_pair("[R] Chơi lại Act", "[R] Retry Act")
	if _menu_btn:
		_menu_btn.text = _tr_pair("[Enter / Esc] Về Menu", "[Enter / Esc] Main Menu")
	if _action_row:
		_action_row.visible = true
		_action_row.move_to_front()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _process(delta: float) -> void:
	if not visible:
		return
	if _in_transition:
		_trans_elapsed += delta
		if _skip_lbl and _trans_elapsed >= 0.45:
			_skip_lbl.text = _tr_pair("[Space / Enter] Bỏ qua hiệu ứng", "[Space / Enter] Skip transition")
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
		var k := event as InputEventKey
		var kc := k.physical_keycode
		if _in_transition:
			# Only explicit skip keys advance past the transition (stray WASD never skips!)
			if _trans_elapsed >= 0.45 and kc in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
				_finish_transition_reveal()
		elif _reveal_elapsed >= 0.65:
			# Manual dismiss ONLY: [R] Retry Act or [Enter / Esc] Main Menu (or click the buttons!)
			if kc == KEY_R:
				_trigger_retry_act()
			elif kc in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
				_trigger_main_menu()


func show_ending(ending_id: String, stats: Dictionary) -> void:
	visible = true
	var is_secret_lore := ending_id == "SECRET_LORE_ENDING"
	var is_perfect := ending_id == "PERFECT_CRIME"
	var is_good := ending_id == "GOOD_ENDING"
	if _bg_art:
		if is_secret_lore:
			_bg_art.texture = _load_ui_tex_safe("res://assets/textures/prologue_crayon_holding_hands.png", GOOD_ENDING_IMG)
		elif is_perfect:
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
	if _action_row:
		_action_row.visible = false
	if _skip_lbl:
		_skip_lbl.visible = false

	if is_secret_lore:
		_pending_banner_text = _tr_pair("Ending 9: Tiếng Nói Bên Trong (Secret Lore)", "Ending 9: The Voice Within (Secret Lore)")
	elif is_perfect:
		_pending_banner_text = "Ending 6: Perfect Crime"
	elif is_good:
		_pending_banner_text = "Ending 3: Royal Thief"
	else:
		_pending_banner_text = "Ending 2: Empty Stomach"

	var food := int(stats.get("food_count", 0))
	var quota := int(stats.get("good_ending_food_quota", 5))
	var cheese_ok := bool(stats.get("royal_cheese_secured", false))
	var memories := int(stats.get("memory_echoes_collected", 0))
	var blackouts := int(stats.get("blackout_count", 0))
	var grabs := int(stats.get("grab_count", 0))
	var incidents := int(stats.get("incident_count", 0))
	var time_sec := float(stats.get("survival_time", 0.0))
	var mins := int(time_sec) / 60
	var secs := int(time_sec) % 60

	if title_label:
		if is_secret_lore:
			title_label.text = _tr_pair("✨ SECRET LORE ENDING: TIẾNG NÓI BÊN TRONG", "✨ SECRET LORE ENDING: THE VOICE WITHIN")
			title_label.modulate = Color(0.95, 0.94, 0.80, 1.0)
		elif is_perfect:
			title_label.text = "🕵️ PERFECT CRIME ENDING: VỤ TRỘM KHÔNG DẤU VẾT!"
			title_label.modulate = Color(0.75, 0.94, 1.0, 1.0)
		elif is_good:
			title_label.text = "👑 GOOD ENDING: VUA TRỘM BẾP HOÀN HẢO!"
			title_label.modulate = Color(1.0, 0.85, 0.25, 1.0)
		else:
			title_label.text = "🚪 BAD ENDING: THOÁT THÂN NHƯNG VẪN ĐÓI..."
			title_label.modulate = Color(1.0, 0.58, 0.28, 1.0)

	if subtitle_label:
		if is_secret_lore:
			subtitle_label.text = _tr_pair(
				"Mọi mảnh ký ức đã ghép lại: giọng nói 'Bạn' chính là phần linh hồn con người còn sót lại sau đêm tai nạn phố Paris, dẫn đường cho thân xác mới tìm về sự tự do.",
				"Every fragment clicked into place: the voice called 'You' was the last spark of your human soul after the Parisian crosswalk crash, guiding your new body home."
			)
		elif is_perfect:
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
		stats_label.text = "Ký ức: %d/4  |  Phô Mai Hoàng Gia: %s  |  Thức ăn: %d / %d\nSố lần cúp điện: %d  |  Số lần bị tóm: %d  |  Sự cố: %d\nThời gian hoàn thành: %02d:%02d" % [
			memories, "ĐÃ LẤY" if cheese_ok else "CHƯA CÓ", food, quota, blackouts, grabs, incidents, mins, secs
		]

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	# Play Black-Screen Pre-Ending Dialogue -> Bespoke Cinematic Transition!
	_start_pre_ending_dialogue(is_perfect, is_good, is_secret_lore)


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
