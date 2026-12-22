extends CanvasLayer
class_name EndingScreen
## Summary screen shown on GameManager.game_escaped displaying Good vs Bad Ending, full run stats, and Reset/Quit.

signal restart_requested
signal quit_requested

const GOOD_ENDING_IMG := preload("res://assets/ui/ending_good.jpg")
const BAD_ENDING_IMG := preload("res://assets/ui/ending_bad.jpg")

@onready var title_label: Label = $CenterContainer/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $CenterContainer/Panel/VBox/SubtitleLabel
@onready var stats_label: Label = $CenterContainer/Panel/VBox/StatsLabel
@onready var restart_button: Button = $CenterContainer/Panel/VBox/ButtonRow/RestartButton
@onready var quit_button: Button = $CenterContainer/Panel/VBox/ButtonRow/QuitButton

var _bg_art: TextureRect = null
var _bg_tint: ColorRect = null
var _ending_banner: PanelContainer = null
var _ending_banner_lbl: Label = null
var _banner_tween: Tween = null


func _load_ui_tex_safe(res_path: String, fallback: Texture2D) -> Texture2D:
	if FileAccess.file_exists(res_path):
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(res_path)) == OK:
			return ImageTexture.create_from_image(img)
	return fallback


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_ensure_cinematic_backdrop()
	_build_ending_swipe_banner()
	if restart_button:
		restart_button.pressed.connect(_on_restart_pressed)
	if quit_button:
		quit_button.pressed.connect(_on_quit_pressed)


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


func _ensure_cinematic_backdrop() -> void:
	_bg_art = TextureRect.new()
	_bg_art.name = "EndingIllustrationBG"
	_bg_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_art)
	move_child(_bg_art, 0)

	_bg_tint = ColorRect.new()
	_bg_tint.name = "EndingIllustrationTint"
	_bg_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_tint.color = Color(0.03, 0.02, 0.01, 0.42)
	_bg_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_tint)
	move_child(_bg_tint, 1)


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
			_bg_art.texture = _load_ui_tex_safe("res://assets/ui/ending_bad.jpg", BAD_ENDING_IMG)
	if is_perfect:
		_play_banner_swipe("Ending 6: Perfect Crime")
	elif is_good:
		_play_banner_swipe("Ending 3: Royal Thief")
	else:
		_play_banner_swipe("Ending 2: Empty Stomach")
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
			subtitle_label.text = "Bạn đã bảo toàn Phô Mai Hoàng Gia, gom đủ chỉ tiêu thức ăn và trốn thoát ngoạn mục qua Ống Thông Gió trên cao!"
		else:
			var missing_parts: Array[String] = []
			if not cheese_ok:
				missing_parts.append("chưa kéo Phô Mai Hoàng Gia về Vùng Tập Kết")
			if food < quota:
				missing_parts.append("chưa đủ %d/%d thức ăn" % [food, quota])
			if not bool(stats.get("is_secret_exit", false)):
				missing_parts.append("thoát bằng khe cửa sau thay vì Ống Thông Gió trên cao")
			subtitle_label.text = "Chuột thoát được ra ngoài nhưng %s. Hãy đọc kỹ ghi chú lịch trình và thử tận dụng cầu dao!" % ", ".join(missing_parts)

	if stats_label:
		var cheese_text := "Đã bảo toàn (+3)" if cheese_ok else "Chưa lấy"
		stats_label.text = (
			"⏱ Thời gian: %02d:%02d   |   🧀 Đồ ăn: %d / %d\n" +
			"👑 Phô Mai Hoàng Gia: %s   |   ⚡ Số lần ngắt điện: %d\n" +
			"🐾 Số lần bị tóm: %d   |   ⚠ Số lần khả nghi: %d"
		) % [mins, secs, food, quota, cheese_text, blackouts, grabs, incidents]

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_restart_pressed() -> void:
	visible = false
	restart_requested.emit()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("reset_run"):
		gm.reset_run(DisplayServer.get_name() != "headless")


func _on_quit_pressed() -> void:
	quit_requested.emit()
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		get_tree().quit()
