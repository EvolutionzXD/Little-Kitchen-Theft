extends Node
class_name SubconsciousVoiceSystem
## ============================================================================
## SubconsciousVoiceSystem — British-Accented "Tiềm Thức" Companion Narrator
## ============================================================================
## Plays expressive British English voice clips (en-GB-RyanNeural) with synced
## bilingual subtitles for witty hints, vent inspection, and urgent hide calls.
## ============================================================================

const VOICE_CUES := {
	"parkour_barrel_hint": {
		"path": "res://assets/audio/voice/subconscious_parkour_hint.mp3",
		"subtitle": "Nếu thấy quá khó thì thử chạy bằng [Ctrl] xem! ...Sao? Không biết tui là ai hả? Tiềm thức của bạn đó! Jooo bạn đồng hành!",
		"duration": 9.2,
		"priority": 1,
	},
	"vent_inspect": {
		"path": "res://assets/audio/voice/subconscious_vent_inspect.mp3",
		"subtitle": "Nó trông có vẻ yếu, sẽ bị bung ra nếu bị vật nặng rơi vào.",
		"duration": 5.0,
		"priority": 2,
	},
	"hide_alley_now": {
		"path": "res://assets/audio/voice/subconscious_hide_alley.mp3",
		"subtitle": "Này! Ổng đang bước ra kìa! Mau chạy vào chỗ sáng cạnh cầu thang TRỐN NGAY!!",
		"duration": 4.8,
		"priority": 3,
	},
	"hide_janitor_now": {
		"path": "res://assets/audio/voice/subconscious_hide_janitor.mp3",
		"subtitle": "Suỵt! Tiếng bước chân kìa! Chui ngay xuống gầm tủ góc tường trốn mau!!",
		"duration": 4.5,
		"priority": 3,
	},
}

var _player: AudioStreamPlayer = null
var _ui_layer: CanvasLayer = null
var _panel: PanelContainer = null
var _speaker_lbl: Label = null
var _sub_lbl: Label = null
var _hide_timer: float = 0.0
var _active_priority: int = 0
var _played_once: Dictionary = {}
var _streams: Dictionary = {}


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "SubconsciousVoicePlayer"
	_player.volume_db = 2.0
	add_child(_player)

	for cue_id in VOICE_CUES.keys():
		var p: String = str(VOICE_CUES[cue_id]["path"])
		if ResourceLoader.exists(p):
			var stream := load(p) as AudioStream
			if stream != null:
				_streams[cue_id] = stream

	_build_subtitle_ui()

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_cues):
		gm.run_reset.connect(reset_cues)


func reset_cues() -> void:
	_played_once.clear()
	_active_priority = 0
	_hide_timer = 0.0
	if _player:
		_player.stop()
	if _ui_layer:
		_ui_layer.visible = false


func play_cue(cue_id: String, one_shot_per_run: bool = false) -> void:
	if not VOICE_CUES.has(cue_id):
		return
	if one_shot_per_run and bool(_played_once.get(cue_id, false)):
		return
	var spec: Dictionary = VOICE_CUES[cue_id]
	var prio: int = int(spec.get("priority", 1))
	if _player and _player.playing and prio < _active_priority:
		return

	if one_shot_per_run:
		_played_once[cue_id] = true
	_active_priority = prio

	var stream: AudioStream = _streams.get(cue_id, null) as AudioStream
	if stream == null:
		var p: String = str(spec["path"])
		if ResourceLoader.exists(p):
			stream = load(p) as AudioStream
			if stream != null:
				_streams[cue_id] = stream
	if _player and stream != null:
		_player.stream = stream
		_player.play()

	if _speaker_lbl:
		_speaker_lbl.text = "TIỀM THỨC (Subconscious)"
	if _sub_lbl:
		_sub_lbl.text = "“%s”" % str(spec["subtitle"])
	if _ui_layer:
		_ui_layer.visible = true
	_hide_timer = float(spec.get("duration", 5.0))


func _process(delta: float) -> void:
	if _hide_timer > 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0:
			_active_priority = 0
			if _ui_layer:
				_ui_layer.visible = false


func _build_subtitle_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 19
	_ui_layer.visible = false
	add_child(_ui_layer)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_top = -196.0
	_panel.offset_bottom = -112.0
	_panel.offset_left = 150.0
	_panel.offset_right = -150.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.11, 0.86)
	sb.border_color = Color(0.62, 0.82, 1.0, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", sb)
	_ui_layer.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)

	_speaker_lbl = Label.new()
	_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_lbl.add_theme_font_size_override("font_size", 14)
	_speaker_lbl.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0))
	vb.add_child(_speaker_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 18)
	_sub_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	vb.add_child(_sub_lbl)
