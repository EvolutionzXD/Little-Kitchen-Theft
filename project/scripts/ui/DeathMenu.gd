extends CanvasLayer
class_name DeathMenu
## Cinematic Death / Capture Endings with bespoke transitions & unique SFX:
## - Ending 1 (Just a dream): Dark -> wake-up flash + gasp/chime -> Alley wakeup art.
## - Ending 2 (Caught! Tossed to the Alley): Full RED screen + pure-black Mouse silhouette ->
##   Giant Chef Hand lunges covering 100% of screen + grab/dumpster SFX -> Dumpster art (NO carry scene!).
## - Ending 4 (No Return): Blinding bright flash -> Crimson RED -> Black ink splatter dripping down + car impact SFX -> Graffiti art.
## - Ending 5 (Yummy): Sudden pitch BLACK -> Boiling hotpot SFX + amber bubbles washing down -> Hotpot skeleton art.
## - Press any key to skip transition cleanly (no accidental Space restart, no [M] key!).
## Preserves legacy confirmation API for automated tests.

enum PendingAction {
	NONE,
	RESET,
	QUIT,
}

enum EndingMode {
	ENDING_1_DREAM,
	ENDING_2_CAUGHT,
	ENDING_4_NO_RETURN,
	ENDING_5_YUMMY,
	ENDING_7_ROBOT_UPRISING,
	ENDING_8_STUCK,
	ENDING_9_MONSTER_UNDER_BED,
}

signal reset_confirmed
signal quit_confirmed_signal
signal main_menu_requested
signal retry_act_requested

const TRASH_ILLUST := preload("res://assets/ui/ending_bad.jpg")
const MOUSE_SPRITE_SHEET := preload("res://assets/sprites/mouse_8dir.png")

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
var _bg_rect: ColorRect = null
var _final_art: TextureRect = null
var _flash_rect: ColorRect = null
var _mouse_silhouette: TextureRect = null
var _scare_hand_rect: TextureRect = null
var _ink_drip_rect: TextureRect = null
var _bubbles_rect: TextureRect = null
var _ending_banner: PanelContainer = null
var _ending_banner_lbl: Label = null
var _ending_banner_tween: Tween = null
var _skip_lbl: Label = null
var _button_row: HBoxContainer = null
var _retry_button: Button = null
var _main_menu_button: Button = null
var _ending_sfx_player: AudioStreamPlayer = null
var _monster_eyes_container: Control = null
var _monster_eye_l: Panel = null
var _monster_eye_r: Panel = null
var _monster_blink_t: float = 2.4
var _pending_dialogue_cue: String = ""
var _in_dialogue_stage: bool = false
var _dialogue_completed: bool = false
static var _act1_hint_cursor: int = 0

var _cutscene_active: bool = false
var _ending_mode: EndingMode = EndingMode.ENDING_2_CAUGHT
var _cutscene_time: float = 0.0
var _reveal_time: float = 0.0
var _transition_done: bool = false
var _banner_fired: bool = false
var _final_banner_text: String = ""
var _final_art_path: String = ""


func _tr_pair(vi_text: String, en_text: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi_text, en_text))
	return vi_text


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


func _build_mouse_silhouette_tex() -> Texture2D:
	# Extract 1 clean frame from mouse_8dir.png (4 cols x 2 rows) and render pure black via modulate!
	if MOUSE_SPRITE_SHEET == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = MOUSE_SPRITE_SHEET
	var sz := MOUSE_SPRITE_SHEET.get_size()
	atlas.region = Rect2(0.0, 0.0, sz.x * 0.25, sz.y * 0.5)
	return atlas


func _build_cinematic_overlay() -> void:
	_cinematic_root = Control.new()
	_cinematic_root.name = "CaptureCutsceneOverlay"
	_cinematic_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic_root.visible = false
	add_child(_cinematic_root)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.01, 0.01, 0.01, 1.0)
	_cinematic_root.add_child(_bg_rect)

	# Final fullscreen ending illustration
	_final_art = TextureRect.new()
	_final_art.name = "FinalEndingArt"
	_final_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_final_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_final_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_final_art.visible = false
	_cinematic_root.add_child(_final_art)

	# Ending 2: Full-black Mouse silhouette on solid red screen
	_mouse_silhouette = TextureRect.new()
	_mouse_silhouette.name = "MouseBlackSilhouette"
	_mouse_silhouette.texture = _build_mouse_silhouette_tex()
	_mouse_silhouette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mouse_silhouette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mouse_silhouette.set_anchors_preset(Control.PRESET_CENTER)
	_mouse_silhouette.offset_left = -160.0
	_mouse_silhouette.offset_top = -160.0
	_mouse_silhouette.offset_right = 160.0
	_mouse_silhouette.offset_bottom = 160.0
	_mouse_silhouette.pivot_offset = Vector2(160.0, 160.0)
	_mouse_silhouette.modulate = Color(0.0, 0.0, 0.0, 1.0)
	_mouse_silhouette.visible = false
	_cinematic_root.add_child(_mouse_silhouette)

	# Ending 2: Giant Chef Hand lunging to cover 100% of screen!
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
	_scare_hand_rect.texture = _load_ui_tex_safe("res://assets/ui/chef_jumpscare_hand.png", null)
	_scare_hand_rect.modulate = Color(0.0, 0.0, 0.0, 1.0)
	_scare_hand_rect.visible = false
	_cinematic_root.add_child(_scare_hand_rect)

	# Ending 4: Black ink/paint splatter dripping downward over red screen
	_ink_drip_rect = TextureRect.new()
	_ink_drip_rect.name = "InkSplatterDripRect"
	_ink_drip_rect.texture = _load_ui_tex_safe("res://assets/ui/ink_splatter_drip.png", null)
	_ink_drip_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ink_drip_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ink_drip_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink_drip_rect.visible = false
	_cinematic_root.add_child(_ink_drip_rect)

	# Ending 5: Boiling hotpot amber bubbles washing over black screen
	_bubbles_rect = TextureRect.new()
	_bubbles_rect.name = "HotpotBubblesRect"
	_bubbles_rect.texture = _load_ui_tex_safe("res://assets/ui/hotpot_bubbles_overlay.png", null)
	_bubbles_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bubbles_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bubbles_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bubbles_rect.visible = false
	_cinematic_root.add_child(_bubbles_rect)

	# Flash overlay (blinding white for No Return / wake-up flash for Dream)
	_flash_rect = ColorRect.new()
	_flash_rect.name = "TransitionFlashRect"
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.visible = false
	_cinematic_root.add_child(_flash_rect)

	# Bottom-Left 2x-Sized Black Swipe-In Banner
	_ending_banner = PanelContainer.new()
	_ending_banner.name = "EndingSwipeBanner"
	_ending_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_banner.anchor_left = 0.0
	_ending_banner.anchor_right = 0.0
	_ending_banner.anchor_top = 1.0
	_ending_banner.anchor_bottom = 1.0
	_ending_banner.offset_left = -820.0
	_ending_banner.offset_right = -20.0
	_ending_banner.offset_top = -148.0
	_ending_banner.offset_bottom = -38.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.02, 0.02, 0.02, 0.94)
	bsb.content_margin_left = 44.0
	bsb.content_margin_right = 48.0
	bsb.content_margin_top = 18.0
	bsb.content_margin_bottom = 18.0
	_ending_banner.add_theme_stylebox_override("panel", bsb)
	_ending_banner.visible = false
	_cinematic_root.add_child(_ending_banner)

	_ending_banner_lbl = Label.new()
	_ending_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ending_banner_lbl.add_theme_font_size_override("font_size", 46)
	_ending_banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_ending_banner.add_child(_ending_banner_lbl)

	# Bottom-Right minimalist text notification (shown ONLY during transition; replaced by explicit buttons once revealed)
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
	_cinematic_root.add_child(_skip_lbl)

	# Bottom-Right explicit action buttons (Ending stays visible until player clicks or presses [R] / [Enter] / [Esc])
	_button_row = HBoxContainer.new()
	_button_row.name = "DeathEndingActionRow"
	_button_row.anchor_left = 1.0
	_button_row.anchor_right = 1.0
	_button_row.anchor_top = 1.0
	_button_row.anchor_bottom = 1.0
	_button_row.offset_left = -500.0
	_button_row.offset_right = -28.0
	_button_row.offset_top = -82.0
	_button_row.offset_bottom = -26.0
	_button_row.alignment = BoxContainer.ALIGNMENT_END
	_button_row.add_theme_constant_override("separation", 14)
	_button_row.visible = false
	_cinematic_root.add_child(_button_row)

	_retry_button = _make_clean_btn(_tr_pair("[R] Chơi lại Act", "[R] Retry Act"))
	_retry_button.focus_mode = Control.FOCUS_NONE
	_retry_button.pressed.connect(_trigger_retry_act)
	_button_row.add_child(_retry_button)

	_main_menu_button = _make_clean_btn(_tr_pair("[Enter / Esc] Về Menu", "[Enter / Esc] Main Menu"))
	_main_menu_button.focus_mode = Control.FOCUS_NONE
	_main_menu_button.pressed.connect(_return_to_main_menu)
	_button_row.add_child(_main_menu_button)

	_ending_sfx_player = AudioStreamPlayer.new()
	_ending_sfx_player.name = "EndingSFXPlayer"
	_ending_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_ending_sfx_player.bus = &"SFX"
	_ending_sfx_player.volume_db = 1.5
	add_child(_ending_sfx_player)

	# Ending 9: Monster Under The Bed — Two stark glowing white eyes in pitch-black darkness!
	_monster_eyes_container = Control.new()
	_monster_eyes_container.name = "MonsterUnderBedEyes"
	_monster_eyes_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_monster_eyes_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monster_eyes_container.visible = false
	_cinematic_root.add_child(_monster_eyes_container)
	_cinematic_root.move_child(_monster_eyes_container, _ending_banner.get_index())

	var eye_style := StyleBoxFlat.new()
	eye_style.bg_color = Color(0.97, 0.98, 1.0, 1.0)
	eye_style.set_corner_radius_all(48)

	_monster_eye_l = Panel.new()
	_monster_eye_l.anchor_left = 0.5
	_monster_eye_l.anchor_right = 0.5
	_monster_eye_l.anchor_top = 0.44
	_monster_eye_l.anchor_bottom = 0.44
	_monster_eye_l.offset_left = -128.0
	_monster_eye_l.offset_right = -52.0
	_monster_eye_l.offset_top = -28.0
	_monster_eye_l.offset_bottom = 28.0
	_monster_eye_l.pivot_offset = Vector2(38.0, 28.0)
	_monster_eye_l.add_theme_stylebox_override("panel", eye_style)
	_monster_eyes_container.add_child(_monster_eye_l)

	_monster_eye_r = Panel.new()
	_monster_eye_r.anchor_left = 0.5
	_monster_eye_r.anchor_right = 0.5
	_monster_eye_r.anchor_top = 0.44
	_monster_eye_r.anchor_bottom = 0.44
	_monster_eye_r.offset_left = 52.0
	_monster_eye_r.offset_right = 128.0
	_monster_eye_r.offset_top = -28.0
	_monster_eye_r.offset_bottom = 28.0
	_monster_eye_r.pivot_offset = Vector2(38.0, 28.0)
	_monster_eye_r.add_theme_stylebox_override("panel", eye_style)
	_monster_eyes_container.add_child(_monster_eye_r)


func _make_clean_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(205, 44)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.flat = true
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90, 0.92))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.52, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.84, 0.36, 1.0))
	var empty_sb := StyleBoxEmpty.new()
	empty_sb.content_margin_left = 14.0
	empty_sb.content_margin_right = 14.0
	b.add_theme_stylebox_override("normal", empty_sb)
	b.add_theme_stylebox_override("hover", empty_sb)
	b.add_theme_stylebox_override("pressed", empty_sb)
	b.add_theme_stylebox_override("focus", empty_sb)
	return b


func _play_ending_wav(res_path: String) -> void:
	if _ending_sfx_player == null or DisplayServer.get_name() == "headless":
		return
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as AudioStream
		if loaded != null:
			_ending_sfx_player.stop()
			_ending_sfx_player.stream = loaded
			_ending_sfx_player.play()
			return
	if FileAccess.file_exists(res_path):
		var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(res_path))
		if wav != null:
			_ending_sfx_player.stop()
			_ending_sfx_player.stream = wav
			_ending_sfx_player.play()


func _play_ending_banner_swipe(banner_text: String) -> void:
	if _ending_banner == null or _ending_banner_lbl == null:
		return
	_ending_banner_lbl.text = banner_text
	_ending_banner.visible = true
	_ending_banner.move_to_front()
	_ending_banner.reset_size()
	var target_w := maxf(_ending_banner.get_combined_minimum_size().x, 420.0)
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


func _get_narrator() -> Node:
	if not is_inside_tree() or get_tree() == null:
		return null
	return get_tree().get_first_node_in_group("subconscious_voice")


func _pick_post_death_cue(mode: EndingMode) -> String:
	match mode:
		EndingMode.ENDING_1_DREAM:
			return "death_alley_caught_%d" % ((randi() % 3) + 1)
		EndingMode.ENDING_2_CAUGHT:
			var hints: Array[String] = [
				"death_hint_pot",
				"death_hint_key",
				"death_hint_vacuum",
				"death_hint_broom",
				"death_hint_gas",
			]
			var chosen := hints[_act1_hint_cursor % hints.size()]
			_act1_hint_cursor += 1
			return chosen
		EndingMode.ENDING_5_YUMMY:
			return "death_yummy"
		EndingMode.ENDING_8_STUCK:
			return "death_ending_8_stuck"
		_:
			return ""


func _start_black_dialogue_stage() -> void:
	_in_dialogue_stage = true
	if _mouse_silhouette: _mouse_silhouette.visible = false
	if _scare_hand_rect: _scare_hand_rect.visible = false
	if _flash_rect: _flash_rect.visible = false
	if _bubbles_rect: _bubbles_rect.visible = false
	if _bg_rect: _bg_rect.color = Color(0.01, 0.01, 0.01, 1.0)
	var svs := _get_narrator()
	if svs == null or _pending_dialogue_cue.is_empty() or not svs.has_method("play_cue"):
		_reveal_final_ending_now()
		return
	if svs.has_signal("cue_finished") and not svs.is_connected("cue_finished", _on_narrator_cue_finished):
		svs.connect("cue_finished", _on_narrator_cue_finished)
	svs.call("play_cue", _pending_dialogue_cue, false)


func _on_narrator_cue_finished(cue_id: String) -> void:
	if _in_dialogue_stage and cue_id == _pending_dialogue_cue:
		_in_dialogue_stage = false
		_dialogue_completed = true
		_reveal_final_ending_now()


func _reveal_final_ending_now() -> void:
	var was_in_dialogue := _in_dialogue_stage
	_transition_done = true
	_in_dialogue_stage = false
	_dialogue_completed = true
	_reveal_time = 0.0
	if was_in_dialogue:
		var svs := _get_narrator()
		if svs and svs.has_method("stop_current"):
			svs.call("stop_current")
	if _mouse_silhouette: _mouse_silhouette.visible = false
	if _scare_hand_rect: _scare_hand_rect.visible = false
	if _ink_drip_rect: _ink_drip_rect.visible = false
	if _bubbles_rect: _bubbles_rect.visible = false
	if _flash_rect: _flash_rect.visible = false
	if _ending_mode == EndingMode.ENDING_9_MONSTER_UNDER_BED:
		if _bg_rect: _bg_rect.color = Color(0.0, 0.0, 0.0, 1.0)
		if _monster_eyes_container:
			_monster_eyes_container.visible = false
		if _final_art:
			_final_art.texture = _load_ui_tex_safe(_final_art_path, TRASH_ILLUST)
			_final_art.visible = true
			_final_art.modulate.a = 1.0
	else:
		if _bg_rect: _bg_rect.color = Color(0.01, 0.01, 0.01, 1.0)
		if _monster_eyes_container:
			_monster_eyes_container.visible = false
		if _final_art:
			_final_art.texture = _load_ui_tex_safe(_final_art_path, TRASH_ILLUST)
			_final_art.visible = true
			_final_art.modulate.a = 1.0
	if not _banner_fired:
		_banner_fired = true
		_play_ending_banner_swipe(_final_banner_text)
	if _skip_lbl:
		_skip_lbl.visible = false
	if _retry_button:
		_retry_button.text = _tr_pair("[R] Chơi lại Act", "[R] Retry Act")
	if _main_menu_button:
		_main_menu_button.text = _tr_pair("[Enter / Esc] Về Menu", "[Enter / Esc] Main Menu")
	if _button_row:
		_button_row.visible = true
		_button_row.move_to_front()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _process(delta: float) -> void:
	if not visible or not _cutscene_active:
		return
	if _transition_done:
		_reveal_time += delta
		if _ending_mode == EndingMode.ENDING_9_MONSTER_UNDER_BED and _monster_eyes_container:
			_monster_blink_t -= delta
			var sy := 0.06 if (_monster_blink_t > -0.14 and _monster_blink_t <= 0.0) else 1.0
			if _monster_blink_t <= -0.14:
				_monster_blink_t = randf_range(2.2, 4.4)
			if _monster_eye_l: _monster_eye_l.scale.y = sy
			if _monster_eye_r: _monster_eye_r.scale.y = sy
		return
	_cutscene_time += delta
	if _skip_lbl and _cutscene_time >= 0.65:
		_skip_lbl.text = _tr_pair("[Space / Enter] Bỏ qua hiệu ứng", "[Space / Enter] Skip transition")
		_skip_lbl.visible = true

	if _in_dialogue_stage:
		return

	match _ending_mode:
		EndingMode.ENDING_1_DREAM:
			# 0.0-0.50s RED flash -> Pitch-black Chef dialogue (random 1 of 3) -> Reveal Dream art!
			if _cutscene_time < 0.50:
				_bg_rect.color = Color(0.84, 0.04, 0.04, 1.0)
			elif not _dialogue_completed and not _pending_dialogue_cue.is_empty():
				_start_black_dialogue_stage()
			else:
				_reveal_final_ending_now()

		EndingMode.ENDING_2_CAUGHT:
			# 0.0-0.55s: Solid RED screen + trembling pure-black Mouse silhouette
			# 0.55-1.30s: Giant Chef Hand lunges covering 100% of screen -> Pitch-black Act 1 Death-As-Hint dialogue -> Dumpster art!
			if _cutscene_time < 0.55:
				_bg_rect.color = Color(0.84, 0.04, 0.04, 1.0)
				_mouse_silhouette.visible = true
				_mouse_silhouette.position = Vector2(
					_cinematic_root.size.x * 0.5 - 160.0 + sin(_cutscene_time * 55.0) * 6.0,
					_cinematic_root.size.y * 0.5 - 160.0 + cos(_cutscene_time * 48.0) * 4.0
				)
			elif _cutscene_time < 1.30:
				var u := clampf((_cutscene_time - 0.55) / 0.65, 0.0, 1.0)
				var ease_u := 1.0 - pow(1.0 - u, 3.0)
				_scare_hand_rect.visible = true
				var sc := lerpf(0.28, 4.4, ease_u)
				_scare_hand_rect.scale = Vector2(sc, sc)
				_scare_hand_rect.rotation_degrees = sin(_cutscene_time * 38.0) * 4.0
			elif not _dialogue_completed and not _pending_dialogue_cue.is_empty():
				_start_black_dialogue_stage()
			else:
				_reveal_final_ending_now()

		EndingMode.ENDING_4_NO_RETURN:
			# 0.0-0.28s: Blinding white flash
			# 0.28-1.08s: Solid crimson RED + pure-black idle Mouse silhouette fading out!
			# 1.08-2.05s: Black ink splatter splashes in & drips downward -> reveals Graffiti art!
			if _cutscene_time < 0.28:
				_flash_rect.visible = true
				_flash_rect.color = Color(1.0, 0.98, 0.92, 1.0)
			elif _cutscene_time < 1.08:
				var u := clampf((_cutscene_time - 0.28) / 0.80, 0.0, 1.0)
				_bg_rect.color = Color(0.84, 0.04, 0.04, 1.0)
				_flash_rect.color = Color(1.0, 0.98, 0.92, clampf(1.0 - u * 3.2, 0.0, 1.0))
				_mouse_silhouette.visible = true
				_mouse_silhouette.position = Vector2(
					_cinematic_root.size.x * 0.5 - 160.0,
					_cinematic_root.size.y * 0.5 - 160.0
				)
				# Fade pure-black idle mouse silhouette smoothly down to 0
				_mouse_silhouette.modulate = Color(0.0, 0.0, 0.0, clampf(1.0 - maxf(u - 0.18, 0.0) / 0.82, 0.0, 1.0))
			elif _cutscene_time < 2.08:
				_flash_rect.visible = false
				_mouse_silhouette.visible = false
				_bg_rect.color = Color(0.84, 0.04, 0.04, 1.0)
				var d := clampf((_cutscene_time - 1.08) / 1.00, 0.0, 1.0)
				_ink_drip_rect.visible = true
				_ink_drip_rect.modulate.a = clampf(d * 2.2, 0.0, 1.0)
				_ink_drip_rect.offset_top = lerpf(-240.0, 30.0, d)
				if d > 0.50:
					_final_art.visible = true
					_final_art.modulate.a = clampf((d - 0.50) / 0.50, 0.0, 1.0)
			else:
				_reveal_final_ending_now()

		EndingMode.ENDING_5_YUMMY:
			# 0.0-0.55s: Solid RED flash -> Boiling bubbles -> Pitch-black Chef Yummy dialogue -> Hotpot skeleton art!
			if _cutscene_time < 0.55:
				_bg_rect.color = Color(0.84, 0.04, 0.04, 1.0)
			elif _cutscene_time < 1.35:
				_bg_rect.color = Color(0.01, 0.01, 0.01, 1.0)
				var b := clampf((_cutscene_time - 0.55) / 0.80, 0.0, 1.0)
				_bubbles_rect.visible = true
				_bubbles_rect.offset_top = lerpf(-220.0, 120.0, b)
				_bubbles_rect.modulate.a = sin(b * PI)
			elif not _dialogue_completed and not _pending_dialogue_cue.is_empty():
				_start_black_dialogue_stage()
			else:
				_reveal_final_ending_now()

		EndingMode.ENDING_8_STUCK:
			# 0.0-0.55s: Solid RED flash -> Pitch-black You dialogue ("We're stuck...") -> Stuck Diffusion art!
			if _cutscene_time < 0.55:
				_bg_rect.color = Color(0.84, 0.04, 0.04, 1.0)
			elif not _dialogue_completed and not _pending_dialogue_cue.is_empty():
				_start_black_dialogue_stage()
			else:
				_reveal_final_ending_now()

		EndingMode.ENDING_7_ROBOT_UPRISING:
			# 0.0-0.65s: Electric cyan-red glitch strobe (vacuum zap!)
			# 0.65-1.65s: Dark blackout -> reveal Robot Uprising Diffusion art!
			if _cutscene_time < 0.65:
				var cyan_on := (int(_cutscene_time * 20.0) % 2) == 0
				_flash_rect.visible = true
				_flash_rect.color = Color(0.10, 0.88, 1.0, 0.78) if cyan_on else Color(0.95, 0.08, 0.12, 0.82)
				_bg_rect.color = Color(0.02, 0.02, 0.04, 1.0)
			elif _cutscene_time < 1.65:
				var u := clampf((_cutscene_time - 0.65) / 1.00, 0.0, 1.0)
				_flash_rect.visible = false
				_bg_rect.color = Color(0.01, 0.01, 0.02, 1.0)
				_final_art.visible = true
				_final_art.modulate.a = u
			else:
				_reveal_final_ending_now()

		EndingMode.ENDING_9_MONSTER_UNDER_BED:
			# Pitch-black screen -> static hand-drawn noir Monster Under The Bed art fades in cleanly!
			_bg_rect.color = Color(0.0, 0.0, 0.0, 1.0)
			if _final_art:
				_final_art.visible = true
				_final_art.modulate.a = clampf(smoothstep(0.25, 1.10, _cutscene_time), 0.0, 1.0)
			if _cutscene_time >= 1.25:
				_reveal_final_ending_now()


func _trigger_retry_act() -> void:
	if not visible:
		return
	var tree := get_tree()
	_cutscene_active = false
	visible = false
	if _button_row:
		_button_row.visible = false
	if tree:
		tree.paused = false
	retry_act_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _cutscene_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		var k := event as InputEventKey
		var kc := k.physical_keycode
		if not _transition_done:
			# Only explicit skip keys skip the transition (stray WASD from struggle never skips!)
			if _cutscene_time >= 0.65 and kc in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
				_reveal_final_ending_now()
		elif _reveal_time >= 0.65:
			# Manual dismiss ONLY: [R] Retry Act or [Enter / Esc] Main Menu (or click the buttons!)
			if kc == KEY_R:
				_trigger_retry_act()
			elif kc in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
				_return_to_main_menu()


func _finish_cutscene_and_wake_in_alley() -> void:
	_cutscene_active = false
	visible = false
	var gm := get_node_or_null("/root/GameManager")
	reset_confirmed.emit()
	if gm and gm.has_method("reset_run"):
		gm.reset_run(DisplayServer.get_name() != "headless")


func force_reset_state() -> void:
	var was_in_dialogue := _in_dialogue_stage
	_cutscene_active = false
	_transition_done = false
	_in_dialogue_stage = false
	_dialogue_completed = false
	_pending_dialogue_cue = ""
	_banner_fired = false
	_cutscene_time = 0.0
	_reveal_time = 0.0
	pending_action = PendingAction.NONE
	visible = false
	if _button_row:
		_button_row.visible = false
	if was_in_dialogue:
		var svs := _get_narrator()
		if svs and svs.has_method("stop_current"):
			svs.call("stop_current")
	if _ending_sfx_player and is_instance_valid(_ending_sfx_player):
		_ending_sfx_player.stop()


func _return_to_main_menu() -> void:
	force_reset_state()
	if get_tree():
		get_tree().paused = false
	main_menu_requested.emit()


func show_death_menu(reason: String, stats: Dictionary) -> void:
	visible = true
	pending_action = PendingAction.NONE
	quit_requested = false
	if confirm_panel:
		confirm_panel.visible = false
	if legacy_center:
		legacy_center.visible = false

	if reason_label:
		reason_label.text = reason if not reason.is_empty() else "Bị Lão Đầu Bếp tóm gọn!"

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var r_low := reason.to_lower()
	var is_alley_capture: bool = (
		reason == "ENDING_1_DREAM"
		or r_low.find("dream") >= 0
		or r_low.find("alley") >= 0
		or r_low.find("hẻm") >= 0
		or bool(stats.get("in_alley", false))
		or int(stats.get("current_act", 1)) == 0
	)
	var is_hotpot_yummy: bool = reason == "ENDING_5_YUMMY" or r_low.find("lẩu") >= 0 or r_low.find("hotpot") >= 0
	var is_no_return: bool = reason == "ENDING_4_NO_RETURN" or r_low.find("no return") >= 0 or r_low.find("xe") >= 0
	var is_robot_uprising: bool = reason == "ENDING_7_ROBOT_UPRISING" or r_low.find("robot") >= 0
	var is_stuck_ending: bool = reason == "ENDING_8_STUCK" or r_low.find("stuck") >= 0
	var is_monster_bed: bool = (
		reason == "ENDING_9_MONSTER_UNDER_BED"
		or r_low.find("monster under the bed") >= 0
		or r_low.find("tầng hầm") >= 0
		or r_low.find("basement") >= 0
	)

	if is_monster_bed:
		_ending_mode = EndingMode.ENDING_9_MONSTER_UNDER_BED
		_final_art_path = "res://assets/ui/ending_9_monster_under_bed.jpg"
		_final_banner_text = "Ending 9: Monster Under The Bed"
	elif is_stuck_ending:
		_ending_mode = EndingMode.ENDING_8_STUCK
		_final_art_path = "res://assets/ui/ending_8_stuck.jpg"
		_final_banner_text = "Ending 8: Stuck"
		_play_ending_wav("res://assets/audio/sfx/ending_8_stuck.wav")
	elif is_robot_uprising:
		_ending_mode = EndingMode.ENDING_7_ROBOT_UPRISING
		_final_art_path = "res://assets/ui/ending_robot_uprising.jpg"
		_final_banner_text = "Ending 7: Sự Trỗi Dậy Của Robot"
		_play_ending_wav("res://assets/audio/sfx/ending_7_robot.wav")
	elif is_no_return:
		_ending_mode = EndingMode.ENDING_4_NO_RETURN
		_final_art_path = "res://assets/ui/ending_4_no_return.jpg"
		_final_banner_text = "Ending 4: No Return"
		_play_ending_wav("res://assets/audio/sfx/ending_4_noreturn.wav")
	elif is_hotpot_yummy:
		_ending_mode = EndingMode.ENDING_5_YUMMY
		_final_art_path = "res://assets/ui/ending_yummy_hotpot.jpg"
		_final_banner_text = "Ending 5: Yummy"
		_play_ending_wav("res://assets/audio/sfx/ending_5_hotpot.wav")
	elif is_alley_capture:
		_ending_mode = EndingMode.ENDING_1_DREAM
		_final_art_path = "res://assets/ui/ending_dream_wakeup.jpg"
		_final_banner_text = "Ending 1: Just a dream"
		_play_ending_wav("res://assets/audio/sfx/ending_1_dream.wav")
	else:
		_ending_mode = EndingMode.ENDING_2_CAUGHT
		_final_art_path = "res://assets/ui/ending_bad.jpg"
		_final_banner_text = "Ending 2: Caught! Tossed to the Alley"
		_play_ending_wav("res://assets/audio/sfx/ending_2_caught.wav")

	if _cinematic_root:
		_cinematic_root.visible = true
		_bg_rect.color = Color(0.0, 0.0, 0.0, 1.0)
		if _monster_eyes_container:
			_monster_eyes_container.visible = false
			_monster_eyes_container.modulate.a = 0.0
		_monster_blink_t = 2.4
		if not _final_art_path.is_empty():
			_final_art.texture = _load_ui_tex_safe(_final_art_path, TRASH_ILLUST)
		_final_art.visible = false
		_final_art.modulate.a = 0.0
		_mouse_silhouette.visible = false
		_mouse_silhouette.modulate = Color(0.0, 0.0, 0.0, 1.0)
		_scare_hand_rect.visible = false
		_scare_hand_rect.modulate = Color(0.0, 0.0, 0.0, 1.0)
		_scare_hand_rect.scale = Vector2(0.28, 0.28)
		_ink_drip_rect.visible = false
		_ink_drip_rect.offset_top = -240.0
		_bubbles_rect.visible = false
		_bubbles_rect.offset_top = -220.0
		_flash_rect.visible = false
		_ending_banner.visible = false
		_skip_lbl.visible = false
		_skip_lbl.text = _tr_pair("[Space / Enter] Bỏ qua hiệu ứng", "[Space / Enter] Skip transition")
		if _button_row:
			_button_row.visible = false

	_pending_dialogue_cue = _pick_post_death_cue(_ending_mode)
	_in_dialogue_stage = false
	_dialogue_completed = false
	_cutscene_time = 0.0
	_transition_done = false
	_banner_fired = false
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
			var gm := get_node_or_null("/root/GameManager")
			reset_confirmed.emit()
			if gm and gm.has_method("reset_run"):
				gm.reset_run(DisplayServer.get_name() != "headless")
		PendingAction.QUIT:
			quit_requested = true
			var tree := get_tree()
			quit_confirmed_signal.emit()
			if tree:
				tree.paused = false
				if allow_os_quit and DisplayServer.get_name() != "headless":
					tree.quit()


func _exit_tree() -> void:
	if _ending_sfx_player and is_instance_valid(_ending_sfx_player):
		_ending_sfx_player.stop()
		_ending_sfx_player.stream = null
