extends Node
class_name SubconsciousVoiceSystem
## ============================================================================
## SubconsciousVoiceSystem — Data-Driven JSON Voice & Minimalist Subtitle Player
## ============================================================================
## Reads all lines, speaker names ("???", "You", "auto"), and British MP3 voice
## paths from `res://data/dialogues.json` — ZERO hardcoded if/else chains!
## UI: Pure transparent (no fill, no border), white font + straight divider line.
## Audio: Loads MP3 bytes directly via FileAccess so it plays 100% reliably!
## ============================================================================

const DIALOGUES_JSON_PATH := "res://data/dialogues.json"

signal cue_finished(cue_id: String)
signal line_started(cue_id: String, line_idx: int)

var _cues: Dictionary = {}
var _stream_cache: Dictionary = {}
var _player: AudioStreamPlayer = null

var _ui_layer: CanvasLayer = null
var _speaker_lbl: Label = null
var _sub_lbl: Label = null

var _active_cue_id: String = ""
var _active_lines: Array = []
var _active_line_idx: int = -1
var _line_timer: float = 0.0
var _active_priority: int = 0
var _played_once: Dictionary = {}
var _identity_unlocked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("subconscious_voice")
	_ensure_voice_bus()
	_player = AudioStreamPlayer.new()
	_player.name = "SubconsciousVoicePlayer"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_player.bus = &"Voice"
	_player.volume_db = -0.5
	_player.finished.connect(_on_audio_finished)
	add_child(_player)

	load_dialogues_json()
	_build_minimalist_subtitle_ui()

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_cues):
		gm.run_reset.connect(reset_cues)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_signal("language_changed") and not am.language_changed.is_connected(_on_language_changed):
		am.language_changed.connect(_on_language_changed)


func _on_language_changed(_lang: String) -> void:
	if _active_line_idx >= 0 and _active_line_idx < _active_lines.size():
		_apply_line_labels(_active_lines[_active_line_idx] as Dictionary)


func is_subtitle_visible() -> bool:
	return _ui_layer != null and _ui_layer.visible


func is_playing_voice() -> bool:
	return (_active_line_idx >= 0) or (_player != null and _player.playing)


func unlock_identity() -> void:
	_identity_unlocked = true


func _ensure_voice_bus() -> void:
	# Dedicated clear "Voice" bus (crisp clarity, subtle room air — less reverb, clearer highs!)
	if AudioServer.get_bus_index("Voice") >= 0:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, "Voice")
	AudioServer.set_bus_send(idx, "Master")

	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 120.0
	AudioServer.add_bus_effect(idx, hp)

	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 8000.0
	AudioServer.add_bus_effect(idx, lp)

	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 2.6
	AudioServer.add_bus_effect(idx, comp)

	# Dedicated CCTV / Security Camera Intercom bus for SẾP (Boss) lines!
	if AudioServer.get_bus_index("BossCCTV") < 0:
		var b_idx := AudioServer.bus_count
		AudioServer.add_bus(b_idx)
		AudioServer.set_bus_name(b_idx, "BossCCTV")
		AudioServer.set_bus_send(b_idx, "Voice")
		var bhp := AudioEffectHighPassFilter.new()
		bhp.cutoff_hz = 420.0
		AudioServer.add_bus_effect(b_idx, bhp)
		var blp := AudioEffectLowPassFilter.new()
		blp.cutoff_hz = 2900.0
		AudioServer.add_bus_effect(b_idx, blp)
		var bdist := AudioEffectDistortion.new()
		bdist.mode = AudioEffectDistortion.MODE_OVERDRIVE
		bdist.drive = 0.22
		AudioServer.add_bus_effect(b_idx, bdist)


func _resolve_line_text(line: Dictionary) -> String:
	var am := get_node_or_null("/root/AudioManager")
	var is_en: bool = bool(am.call("is_english")) if (am and am.has_method("is_english")) else false
	var raw_txt := ""
	if is_en:
		raw_txt = str(line.get("voice_en", ""))
		if raw_txt.is_empty():
			raw_txt = str(line.get("text", ""))
	else:
		raw_txt = str(line.get("text", ""))
		if raw_txt.is_empty():
			raw_txt = str(line.get("voice_en", ""))
	if am and am.has_method("format_prompt_text"):
		return str(am.call("format_prompt_text", raw_txt))
	return raw_txt


func _apply_line_labels(line: Dictionary) -> void:
	var am := get_node_or_null("/root/AudioManager")
	var raw_speaker: String = str(line.get("speaker", "auto"))
	var display_speaker: String = raw_speaker
	if raw_speaker == "auto":
		display_speaker = "You" if _identity_unlocked else "???"
	if am and am.has_method("localize_speaker"):
		display_speaker = str(am.call("localize_speaker", display_speaker))
	if _speaker_lbl:
		_speaker_lbl.text = display_speaker
	if _sub_lbl:
		_sub_lbl.text = _resolve_line_text(line)


func get_line_text(cue_id: String, fallback: String = "") -> String:
	if _cues.has(cue_id):
		var cue: Dictionary = _cues[cue_id] as Dictionary
		var lines: Array = cue.get("lines", []) as Array
		if not lines.is_empty():
			var txt := _resolve_line_text(lines[0] as Dictionary)
			if not txt.is_empty():
				return txt
	return fallback


func load_dialogues_json() -> void:
	_cues.clear()
	if not FileAccess.file_exists(DIALOGUES_JSON_PATH):
		push_warning("SubconsciousVoiceSystem: missing %s" % DIALOGUES_JSON_PATH)
		return
	var raw := FileAccess.get_file_as_string(DIALOGUES_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_DICTIONARY:
		var root_dict := parsed as Dictionary
		if root_dict.has("cues") and typeof(root_dict["cues"]) == TYPE_DICTIONARY:
			_cues = root_dict["cues"] as Dictionary


func reset_cues() -> void:
	_played_once.clear()
	_identity_unlocked = false
	_active_cue_id = ""
	_active_lines.clear()
	_active_line_idx = -1
	_active_priority = 0
	_line_timer = 0.0
	if _player:
		_player.stop()
	if _ui_layer:
		_ui_layer.visible = false


func stop_current() -> void:
	if _player:
		_player.stop()
	_finish_sequence()


func play_event(cue_id: String, force_one_shot: bool = false) -> void:
	play_cue(cue_id, force_one_shot)


func show_transient_line(speaker: String, text: String, duration: float = 3.8, priority: int = 1, text_en: String = "") -> void:
	## Displays a single non-voiced subtitle line using the unified minimalist transparent UI.
	## Never interrupts an active higher-or-equal-priority voice/story cue!
	if text.is_empty() and text_en.is_empty():
		return
	var is_busy := (_active_line_idx >= 0) or (_player != null and _player.playing)
	if is_busy and priority <= _active_priority:
		return
	if _player and _player.playing:
		_player.stop()
	_active_priority = priority
	_active_lines = [{
		"speaker": speaker,
		"text": text,
		"voice_en": text_en if not text_en.is_empty() else text,
		"audio": "",
		"duration": maxf(duration, 1.5),
	}]
	_active_line_idx = 0
	_play_current_line()


func play_cue(cue_id: String, force_one_shot: bool = false) -> void:
	if not _cues.has(cue_id):
		return
	var cue: Dictionary = _cues[cue_id] as Dictionary
	var is_one_shot: bool = force_one_shot or bool(cue.get("one_shot", false))
	if is_one_shot and bool(_played_once.get(cue_id, false)):
		return

	var prio: int = int(cue.get("priority", 1))
	var is_busy := (_active_line_idx >= 0) or (_player != null and _player.playing)
	if is_busy and prio < _active_priority:
		return

	if is_one_shot:
		_played_once[cue_id] = true
	_active_cue_id = cue_id
	_active_priority = prio
	_active_lines = cue.get("lines", []) as Array
	if _active_lines.is_empty():
		return
	_active_line_idx = 0
	_play_current_line()


func advance_current_line() -> void:
	if _active_line_idx < 0:
		return
	if _player and _player.playing:
		_player.stop()
	_active_line_idx += 1
	_play_current_line()


func _play_current_line() -> void:
	if _active_line_idx < 0 or _active_line_idx >= _active_lines.size():
		_finish_sequence()
		return

	var line: Dictionary = _active_lines[_active_line_idx] as Dictionary
	if bool(line.get("unlocks_identity", false)):
		_identity_unlocked = true

	_apply_line_labels(line)
	line_started.emit(_active_cue_id, _active_line_idx)
	if _ui_layer:
		_ui_layer.visible = true

	var audio_path: String = str(line.get("audio", ""))
	var stream: AudioStream = _load_mp3_direct(audio_path)
	if _player:
		_player.stop()
		var spk_low := str(line.get("speaker", "")).to_lower()
		var is_boss := ("sếp" in spk_low) or ("boss" in spk_low)
		_player.bus = &"BossCCTV" if (is_boss and AudioServer.get_bus_index("BossCCTV") >= 0) else &"Voice"
		if stream != null and DisplayServer.get_name() != "headless":
			_player.stream = stream
			_player.play()
			# Wait for audio finished + small grace cushion (fallback timer in case audio is muted/headless)
			var stream_len := stream.get_length()
			_line_timer = maxf(stream_len + 0.55, float(line.get("duration", 4.0)))
		else:
			_line_timer = float(line.get("duration", 4.0))


func _on_audio_finished() -> void:
	if _active_line_idx < 0:
		return
	# Short natural pause after voice finishes, then advance to next beat!
	_line_timer = minf(_line_timer, 0.35)


func _process(delta: float) -> void:
	if _active_line_idx < 0:
		return
	_line_timer -= delta
	if _line_timer <= 0.0:
		_active_line_idx += 1
		_play_current_line()


func _finish_sequence() -> void:
	var finished_id := _active_cue_id
	_active_cue_id = ""
	_active_lines.clear()
	_active_line_idx = -1
	_active_priority = 0
	_line_timer = 0.0
	if _ui_layer:
		_ui_layer.visible = false
	if not finished_id.is_empty():
		cue_finished.emit(finished_id)


func _load_mp3_direct(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _stream_cache.has(res_path):
		return _stream_cache[res_path] as AudioStream

	# 1) Direct byte load via FileAccess works 100% even before Godot creates .import!
	var low := res_path.to_lower()
	if FileAccess.file_exists(res_path) and low.ends_with(".mp3"):
		var bytes := FileAccess.get_file_as_bytes(res_path)
		if bytes.size() > 64:
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			mp3.loop = false
			_stream_cache[res_path] = mp3
			return mp3
	if FileAccess.file_exists(res_path) and low.ends_with(".wav"):
		var wav := _parse_wav_bytes(FileAccess.get_file_as_bytes(res_path))
		if wav != null:
			_stream_cache[res_path] = wav
			return wav

	# 2) Standard ResourceLoader fallback (for exported PCK builds)
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as AudioStream
		if loaded != null:
			_stream_cache[res_path] = loaded
			return loaded
	return null


func _parse_wav_bytes(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var channels: int = 1
	var mix_rate: int = 44100
	var bits_per_sample: int = 16
	var pcm_data := PackedByteArray()
	var pos: int = 12
	while pos + 8 <= bytes.size():
		var chunk_id := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var chunk_size := bytes.decode_u32(pos + 4)
		var data_start := pos + 8
		if chunk_id == "fmt " and data_start + 16 <= bytes.size():
			channels = bytes.decode_u16(data_start + 2)
			mix_rate = bytes.decode_u32(data_start + 4)
			bits_per_sample = bytes.decode_u16(data_start + 14)
		elif chunk_id == "data" and data_start <= bytes.size():
			var end_idx := mini(data_start + int(chunk_size), bytes.size())
			pcm_data = bytes.slice(data_start, end_idx)
		pos = data_start + int(chunk_size) + (int(chunk_size) % 2)
	if pcm_data.is_empty():
		return null
	var wav := AudioStreamWAV.new()
	wav.data = pcm_data
	wav.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample == 16 else AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = mix_rate
	wav.stereo = (channels >= 2)
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


func _build_minimalist_subtitle_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_layer.layer = 30
	_ui_layer.visible = false
	add_child(_ui_layer)

	# Transparent bottom container positioned cleanly ABOVE CenterPrompt so subtitles & prompts NEVER overlap!
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -205.0
	box.offset_bottom = -88.0
	box.offset_left = 140.0
	box.offset_right = -140.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(box)

	_speaker_lbl = Label.new()
	_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_lbl.add_theme_font_size_override("font_size", 18)
	_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_speaker_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_speaker_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_speaker_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_speaker_lbl)

	# Crisp straight horizontal white line ("------")
	var line_holder := CenterContainer.new()
	line_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line_holder)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(240.0, 2.0)
	divider.color = Color(1.0, 1.0, 1.0, 0.92)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_holder.add_child(divider)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 20)
	_sub_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_sub_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_sub_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_sub_lbl)


func _exit_tree() -> void:
	if _player and is_instance_valid(_player):
		_player.stop()
		_player.stream = null
	_stream_cache.clear()
