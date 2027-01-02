extends Node
## Centralized AudioManager Autoload:
## - Manages Master, SFX, and BGM buses + persistent ConfigFile settings (user://settings.cfg)
## - Provides 16-node 3D spatial SFX pool hooked to SoundEventBus + 8-node 2D SFX pool
## - Provides Adaptive BGM crossfading (Patrol / Tension / Chase) and suspicion-driven Heartbeat
## - Loads real .ogg/.wav files from res://assets/audio/ when present, else generates clean procedural AudioStreamWAV fallbacks.

signal keybindings_changed
signal language_changed(lang: String)

const SETTINGS_PATH := "user://settings.cfg"
const SAMPLE_RATE := 22050
const SFX_POOL_3D_SIZE := 16
const SFX_POOL_2D_SIZE := 8

const KEYBIND_ACTIONS: Array[String] = [
	"move_forward",
	"move_back",
	"move_left",
	"move_right",
	"jump",
	"crouch",
	"sprint",
	"interact",
	"env_interact",
	"climb_wire",
]

const DEFAULT_KEYBINDINGS: Dictionary = {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"crouch": KEY_SHIFT,
	"sprint": KEY_CTRL,
	"interact": KEY_E,
	"env_interact": KEY_Q,
	"climb_wire": KEY_F,
}

const KEYBIND_LABELS_VI: Dictionary = {
	"move_forward": "Tiến lên",
	"move_back": "Lùi lại",
	"move_left": "Sang trái",
	"move_right": "Sang phải",
	"jump": "Nhảy",
	"crouch": "Cúi thấp",
	"sprint": "Chạy nhanh",
	"interact": "Tương tác / Nhặt",
	"env_interact": "Thả đồ / Kéo / Đọc",
	"climb_wire": "Leo dây",
}

const KEYBIND_LABELS_EN: Dictionary = {
	"move_forward": "Move Forward",
	"move_back": "Move Back",
	"move_left": "Move Left",
	"move_right": "Move Right",
	"jump": "Jump",
	"crouch": "Crouch",
	"sprint": "Sprint",
	"interact": "Interact / Grab",
	"env_interact": "Drop / Drag / Read",
	"climb_wire": "Climb Wire",
}

const KEYBIND_LABELS: Dictionary = KEYBIND_LABELS_VI

var _current_keybindings: Dictionary = {}
var _language: String = "vi"

var _stream_cache: Dictionary = {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d_idx: int = 0
var _pool_2d_idx: int = 0
var _tag_cooldowns: Dictionary = {}

var _bgm_players: Dictionary = {}
var _bgm_target_weights: Dictionary = {"patrol": 0.0, "tension": 0.0, "chase": 0.0}
var _bgm_current_weights: Dictionary = {"patrol": 0.0, "tension": 0.0, "chase": 0.0}
var _bgm_started: bool = false
var _adaptive_bgm_enabled: bool = false

var _heartbeat_timer: float = 0.0
var _cached_settings: Dictionary = {}
var _bus_linear_volumes: Dictionary = {"Master": 1.0, "SFX": 1.0, "BGM": 0.75}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_build_pools()
	_build_bgm_layers()
	load_settings()

	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_signal("sound_emitted") and not bus.sound_emitted.is_connected(_on_sound_event_emitted):
		bus.sound_emitted.connect(_on_sound_event_emitted)


func _ensure_audio_buses() -> void:
	var layout_path := "res://default_bus_layout.tres"
	if ResourceLoader.exists(layout_path) and AudioServer.get_bus_index("SFX") < 0:
		var layout := load(layout_path) as AudioBusLayout
		if layout:
			AudioServer.set_bus_layout(layout)

	for bus_name in ["SFX", "BGM"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _build_pools() -> void:
	var root_3d := Node.new()
	root_3d.name = "Pool3D"
	add_child(root_3d)
	for i in range(SFX_POOL_3D_SIZE):
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "SFX3D_%d" % i
		p3.bus = &"SFX"
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 2.4
		p3.max_distance = 20.0
		root_3d.add_child(p3)
		_pool_3d.append(p3)

	var root_2d := Node.new()
	root_2d.name = "Pool2D"
	add_child(root_2d)
	for i in range(SFX_POOL_2D_SIZE):
		var p2 := AudioStreamPlayer.new()
		p2.name = "SFX2D_%d" % i
		p2.bus = &"SFX"
		root_2d.add_child(p2)
		_pool_2d.append(p2)


func _build_bgm_layers() -> void:
	var bgm_root := Node.new()
	bgm_root.name = "AdaptiveBGM"
	add_child(bgm_root)

	var map_ids := {
		"patrol": "bgm_patrol",
		"tension": "bgm_tension",
		"chase": "bgm_chase",
	}
	for layer_key in map_ids.keys():
		var player := AudioStreamPlayer.new()
		player.name = "BGM_" + layer_key
		player.bus = &"BGM"
		player.volume_db = -80.0
		player.stream = _get_or_build_stream(map_ids[layer_key], true)
		bgm_root.add_child(player)
		_bgm_players[layer_key] = player


func set_bus_volume(bus_name: String, linear: float) -> void:
	var clamped := clampf(linear, 0.0, 1.0)
	_bus_linear_volumes[bus_name] = clamped
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.0001)))


func get_bus_volume(bus_name: String) -> float:
	if _bus_linear_volumes.has(bus_name):
		return clampf(float(_bus_linear_volumes[bus_name]), 0.0, 1.0)
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return 1.0
	if AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)


func set_bus_muted(bus_name: String, muted: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, muted)


func is_bus_muted(bus_name: String) -> bool:
	var idx := AudioServer.get_bus_index(bus_name)
	return AudioServer.is_bus_mute(idx) if idx >= 0 else false


func is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return bool(_cached_settings.get("fullscreen", true))
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func set_fullscreen(enabled: bool) -> void:
	_cached_settings["fullscreen"] = enabled
	if DisplayServer.get_name() == "headless":
		return
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		var target_size := Vector2i(mini(1280, usable.size.x - 40), mini(720, usable.size.y - 80))
		if target_size.x >= 640 and target_size.y >= 360:
			DisplayServer.window_set_size(target_size)
			var centered := usable.position + (usable.size - target_size) / 2
			DisplayServer.window_set_position(centered)


func save_settings(controls_dict: Dictionary = {}) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	for bus_name in ["Master", "SFX", "BGM"]:
		cfg.set_value("audio", bus_name.to_lower() + "_volume", get_bus_volume(bus_name))
		cfg.set_value("audio", bus_name.to_lower() + "_muted", is_bus_muted(bus_name))
	if controls_dict.has("voice_volume"):
		cfg.set_value("audio", "voice_volume", clampf(float(controls_dict["voice_volume"]), 0.0, 1.0))
	if controls_dict.has("mouse_sensitivity"):
		cfg.set_value("controls", "mouse_sensitivity", float(controls_dict["mouse_sensitivity"]))
	if controls_dict.has("camera_mode"):
		cfg.set_value("controls", "camera_mode", int(controls_dict["camera_mode"]))
	if controls_dict.has("camera_fov"):
		cfg.set_value("controls", "camera_fov", clampf(float(controls_dict["camera_fov"]), 70.0, 100.0))
	if controls_dict.has("camera_shake"):
		cfg.set_value("controls", "camera_shake", clampf(float(controls_dict["camera_shake"]), 0.0, 1.0))
	if controls_dict.has("fullscreen"):
		cfg.set_value("display", "fullscreen", bool(controls_dict["fullscreen"]))
	if controls_dict.has("graphics_preset"):
		cfg.set_value("graphics", "preset", clampi(int(controls_dict["graphics_preset"]), 0, 2))
	if controls_dict.has("render_distance"):
		cfg.set_value("graphics", "render_distance", clampf(float(controls_dict["render_distance"]), 15.0, 32.0))
	if controls_dict.has("detailed_meshes"):
		cfg.set_value("graphics", "detailed_meshes", bool(controls_dict["detailed_meshes"]))
	if controls_dict.has("shadows"):
		cfg.set_value("graphics", "shadows", bool(controls_dict["shadows"]))
	if controls_dict.has("glow"):
		cfg.set_value("graphics", "glow", bool(controls_dict["glow"]))
	if controls_dict.has("vsync"):
		cfg.set_value("graphics", "vsync", bool(controls_dict["vsync"]))
	if controls_dict.has("max_fps"):
		var raw_fps := int(controls_dict["max_fps"])
		cfg.set_value("graphics", "max_fps", clampi(raw_fps if raw_fps > 0 else 60, 24, 60))
	if controls_dict.has("render_scale"):
		cfg.set_value("graphics", "render_scale", clampf(float(controls_dict["render_scale"]), 0.60, 1.0))
	if controls_dict.has("ink_outlines"):
		cfg.set_value("graphics", "ink_outlines", bool(controls_dict["ink_outlines"]))
	if controls_dict.has("language"):
		var lang_v := str(controls_dict["language"]).to_lower()
		_language = "en" if lang_v == "en" else "vi"
	cfg.set_value("general", "language", _language)
	if not _current_keybindings.is_empty():
		for act in KEYBIND_ACTIONS:
			if _current_keybindings.has(act):
				cfg.set_value("keybindings", act, int(_current_keybindings[act]))
	cfg.save(SETTINGS_PATH)
	_cached_settings = _read_cfg_dict(cfg)


func load_settings() -> Dictionary:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err == OK:
		for bus_name in ["Master", "SFX", "BGM"]:
			var key_v: String = str(bus_name).to_lower() + "_volume"
			var key_m: String = str(bus_name).to_lower() + "_muted"
			var def_v: float = 0.75 if bus_name == "BGM" else 1.0
			var loaded_v: float = float(cfg.get_value("audio", key_v, def_v))
			var loaded_m: bool = bool(cfg.get_value("audio", key_m, false))
			# Auto-heal BGM if corrupted to 0.0 + muted by old Act 0 cricket-mute bug!
			if bus_name == "BGM" and loaded_v <= 0.001 and loaded_m:
				loaded_v = 0.75
				loaded_m = false
			set_bus_volume(bus_name, loaded_v)
			if loaded_m:
				set_bus_muted(bus_name, true)
		if cfg.has_section_key("audio", "voice_volume"):
			var v_val := clampf(float(cfg.get_value("audio", "voice_volume", 1.0)), 0.0, 1.0)
			var v_idx := AudioServer.get_bus_index("Voice")
			if v_idx >= 0:
				AudioServer.set_bus_mute(v_idx, v_val <= 0.001)
				AudioServer.set_bus_volume_db(v_idx, linear_to_db(maxf(v_val, 0.0001)))
		if cfg.has_section_key("display", "fullscreen") and DisplayServer.get_name() != "headless":
			var args := OS.get_cmdline_args()
			var forced_windowed := args.has("--windowed") or args.has("-w")
			if not forced_windowed:
				set_fullscreen(bool(cfg.get_value("display", "fullscreen", true)))
		if cfg.has_section_key("graphics", "vsync") and DisplayServer.get_name() != "headless":
			var vs := bool(cfg.get_value("graphics", "vsync", true))
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vs else DisplayServer.VSYNC_DISABLED)
		if cfg.has_section_key("general", "language"):
			var lv := str(cfg.get_value("general", "language", "vi")).to_lower()
			_language = "en" if lv == "en" else "vi"
	# Hard-enforced GPU ceiling from frame 1 (never uncapped FPS, max 60 FPS, max 0.85 3D render scale!)
	var raw_boot_fps := int(cfg.get_value("graphics", "max_fps", 60)) if err == OK else 60
	var boot_fps := clampi(raw_boot_fps if raw_boot_fps > 0 else 60, 24, 60)
	Engine.max_fps = boot_fps
	if DisplayServer.get_name() != "headless" and get_viewport() != null:
		var boot_scale := clampf(float(cfg.get_value("graphics", "render_scale", 1.0)) if err == OK else 1.0, 0.60, 1.0)
		get_viewport().scaling_3d_scale = boot_scale
	var loaded_kb: Dictionary = DEFAULT_KEYBINDINGS.duplicate(true)
	if err == OK and cfg.has_section("keybindings"):
		for act in KEYBIND_ACTIONS:
			if cfg.has_section_key("keybindings", act):
				var kc := int(cfg.get_value("keybindings", act, DEFAULT_KEYBINDINGS[act]))
				if kc > 0:
					loaded_kb[act] = kc
	apply_keybindings(loaded_kb)
	_cached_settings = _read_cfg_dict(cfg)
	return _cached_settings.duplicate(true)


func apply_keybindings(bindings: Dictionary) -> void:
	_current_keybindings = DEFAULT_KEYBINDINGS.duplicate(true)
	for act in KEYBIND_ACTIONS:
		var kc := int(bindings.get(act, DEFAULT_KEYBINDINGS[act]))
		if kc <= 0:
			kc = int(DEFAULT_KEYBINDINGS[act])
		_current_keybindings[act] = kc
	for act in KEYBIND_ACTIONS:
		_apply_single_action_key(act, int(_current_keybindings[act]))
	keybindings_changed.emit()


func _is_key_used_by_other_action(keycode_val: int, exclude_action: String) -> bool:
	for act in KEYBIND_ACTIONS:
		if act != exclude_action and int(_current_keybindings.get(act, 0)) == keycode_val:
			return true
	return false


func _apply_single_action_key(action_name: String, physical_keycode: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var existing := InputMap.action_get_events(action_name)
	for ev in existing:
		if ev is InputEventKey:
			InputMap.action_erase_event(action_name, ev)
	var kev := InputEventKey.new()
	kev.physical_keycode = physical_keycode as Key
	InputMap.action_add_event(action_name, kev)
	# Keep secondary C key for crouch ONLY when default Shift is bound AND no other action uses KEY_C!
	if action_name == "crouch" and physical_keycode == KEY_SHIFT and not _is_key_used_by_other_action(KEY_C, "crouch"):
		var alt_c := InputEventKey.new()
		alt_c.physical_keycode = KEY_C
		InputMap.action_add_event(action_name, alt_c)


func set_action_key(action_name: String, physical_keycode: int) -> void:
	if not DEFAULT_KEYBINDINGS.has(action_name) or physical_keycode <= 0:
		return
	var prev_kc := int(_current_keybindings.get(action_name, DEFAULT_KEYBINDINGS[action_name]))
	# Swap if another rebindable action already uses this key so no control becomes unbound!
	for other_act in KEYBIND_ACTIONS:
		if other_act != action_name and int(_current_keybindings.get(other_act, 0)) == physical_keycode:
			_current_keybindings[other_act] = prev_kc
			_apply_single_action_key(other_act, prev_kc)
	_current_keybindings[action_name] = physical_keycode
	_apply_single_action_key(action_name, physical_keycode)
	# Re-sync crouch secondary KEY_C whenever another action takes or releases KEY_C
	if action_name != "crouch" and int(_current_keybindings.get("crouch", KEY_SHIFT)) == KEY_SHIFT:
		_apply_single_action_key("crouch", KEY_SHIFT)
	save_settings()
	keybindings_changed.emit()


func reset_keybindings_to_default() -> void:
	apply_keybindings(DEFAULT_KEYBINDINGS)
	save_settings()


func get_keybindings() -> Dictionary:
	if _current_keybindings.is_empty():
		_current_keybindings = DEFAULT_KEYBINDINGS.duplicate(true)
	return _current_keybindings.duplicate(true)


func get_action_key_label(action_name: String) -> String:
	var kc := int(_current_keybindings.get(action_name, DEFAULT_KEYBINDINGS.get(action_name, 0)))
	if kc <= 0:
		return "?"
	var s := OS.get_keycode_string(kc as Key)
	return s if not s.is_empty() else str(kc)


func get_language() -> String:
	return _language


func is_english() -> bool:
	return _language == "en"


func set_language(lang: String) -> void:
	var norm := "en" if lang.to_lower() == "en" else "vi"
	if norm == _language:
		return
	_language = norm
	save_settings({"language": _language})
	language_changed.emit(_language)


func tr_pair(vi_text: String, en_text: String) -> String:
	return en_text if _language == "en" else vi_text


func get_keybind_label(action_name: String) -> String:
	var table: Dictionary = KEYBIND_LABELS_EN if _language == "en" else KEYBIND_LABELS_VI
	return str(table.get(action_name, action_name))


func localize_speaker(raw_speaker: String) -> String:
	var sp := raw_speaker.strip_edges()
	var low := sp.to_lower()
	if _language == "en":
		match low:
			"you", "bạn":
				return "You"
			"???":
				return "???"
			"đầu bếp", "đầu bếp / chef", "chef":
				return "CHEF"
			"đầu bếp (điện thoại)":
				return "Chef (Phone)"
			"đầu bếp (lẩm bẩm)":
				return "Chef (Muttering)"
			"sếp", "boss":
				return "BOSS"
			"sếp (loa ngoài)":
				return "Boss (Speakerphone)"
			"máy hút bụi wifi", "wifi vacuum":
				return "WIFI VACUUM"
		return sp
	else:
		match low:
			"you", "bạn":
				return "Bạn"
			"???":
				return "???"
			"đầu bếp", "đầu bếp / chef", "chef":
				return "ĐẦU BẾP"
			"đầu bếp (điện thoại)", "chef (phone)":
				return "Đầu bếp (Điện thoại)"
			"đầu bếp (lẩm bẩm)", "chef (muttering)":
				return "Đầu bếp (Lẩm bẩm)"
			"sếp", "boss":
				return "SẾP"
			"sếp (loa ngoài)", "boss (speakerphone)":
				return "Sếp (Loa ngoài)"
			"máy hút bụi wifi", "wifi vacuum":
				return "MÁY HÚT BỤI WIFI"
		return sp


func format_prompt_text(raw_text: String) -> String:
	## Two-pass safe key-label substitution so any hardcoded prompt ([E], [Q], [F], [Shift], [Ctrl], [Space], [W/S], [W/A/S/D])
	## dynamically reflects custom Settings keybindings without swap-collision!
	if raw_text.is_empty() or raw_text.find("[") < 0:
		return raw_text
	var k_fwd := get_action_key_label("move_forward")
	var k_back := get_action_key_label("move_back")
	var k_left := get_action_key_label("move_left")
	var k_right := get_action_key_label("move_right")
	var k_jump := get_action_key_label("jump")
	var k_crouch := get_action_key_label("crouch")
	var k_sprint := get_action_key_label("sprint")
	var k_interact := get_action_key_label("interact")
	var k_env := get_action_key_label("env_interact")
	var k_climb := get_action_key_label("climb_wire")

	# Pass 1: replace default tokens with unique placeholders so swapped keys (e.g. E <-> Q) never collide!
	var out := raw_text
	out = out.replace("[W/A/S/D]", "\u0001")
	out = out.replace("[W/S]", "\u0002")
	out = out.replace("[Space / F]", "\u0003")
	out = out.replace("[Giữ Q]", "\u0004")
	out = out.replace("[Hold Q]", "\u000F")
	out = out.replace("[Giữ E]", "\u0010")
	out = out.replace("[Hold E]", "\u0011")
	out = out.replace("[E]", "\u0005")
	out = out.replace("[Q]", "\u0006")
	out = out.replace("[F]", "\u0007")
	out = out.replace("[Shift]", "\u0008")
	out = out.replace("[Ctrl]", "\u000B")
	out = out.replace("[Space]", "\u000C")
	out = out.replace("[W]", "\u000E")

	# Pass 2: expand placeholders into live bound key labels
	out = out.replace("\u0001", "[%s/%s/%s/%s]" % [k_fwd, k_left, k_back, k_right])
	out = out.replace("\u0002", "[%s/%s]" % [k_fwd, k_back])
	out = out.replace("\u0003", "[%s / %s]" % [k_jump, k_climb])
	out = out.replace("\u0004", "[Giữ %s]" % k_env)
	out = out.replace("\u000F", "[Hold %s]" % k_env)
	out = out.replace("\u0010", "[Giữ %s]" % k_interact)
	out = out.replace("\u0011", "[Hold %s]" % k_interact)
	out = out.replace("\u0005", "[%s]" % k_interact)
	out = out.replace("\u0006", "[%s]" % k_env)
	out = out.replace("\u0007", "[%s]" % k_climb)
	out = out.replace("\u0008", "[%s]" % k_crouch)
	out = out.replace("\u000B", "[%s]" % k_sprint)
	out = out.replace("\u000C", "[%s]" % k_jump)
	out = out.replace("\u000E", "[%s]" % k_fwd)
	return out


func _read_cfg_dict(cfg: ConfigFile) -> Dictionary:
	return {
		"master_volume": float(cfg.get_value("audio", "master_volume", 1.0)),
		"sfx_volume": float(cfg.get_value("audio", "sfx_volume", 1.0)),
		"bgm_volume": float(cfg.get_value("audio", "bgm_volume", 0.75)),
		"voice_volume": float(cfg.get_value("audio", "voice_volume", 1.0)),
		"master_muted": bool(cfg.get_value("audio", "master_muted", false)),
		"sfx_muted": bool(cfg.get_value("audio", "sfx_muted", false)),
		"bgm_muted": bool(cfg.get_value("audio", "bgm_muted", false)),
		"mouse_sensitivity": float(cfg.get_value("controls", "mouse_sensitivity", 0.0025)),
		"camera_mode": int(cfg.get_value("controls", "camera_mode", 4)),
		"camera_fov": float(cfg.get_value("controls", "camera_fov", 82.0)),
		"camera_shake": float(cfg.get_value("controls", "camera_shake", 1.0)),
		"fullscreen": bool(cfg.get_value("display", "fullscreen", true)),
		"graphics_preset": int(cfg.get_value("graphics", "preset", 1)),
		"render_distance": clampf(float(cfg.get_value("graphics", "render_distance", 26.0)), 15.0, 32.0),
		"detailed_meshes": bool(cfg.get_value("graphics", "detailed_meshes", true)),
		"shadows": false,
		"glow": bool(cfg.get_value("graphics", "glow", false)),
		"ink_outlines": bool(cfg.get_value("graphics", "ink_outlines", false)),
		"max_fps": clampi(int(cfg.get_value("graphics", "max_fps", 60)) if int(cfg.get_value("graphics", "max_fps", 60)) > 0 else 60, 24, 60),
		"render_scale": clampf(float(cfg.get_value("graphics", "render_scale", 0.75)), 0.55, 0.85),
		"language": str(cfg.get_value("general", "language", _language)),
		"vsync": bool(cfg.get_value("graphics", "vsync", true)),
	}


var _saved_fps_before_unfocus: int = 60


func _notification(what: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_saved_fps_before_unfocus = Engine.max_fps if Engine.max_fps > 0 else 60
		# Drop GPU usage to near-zero while window is unfocused/alt-tabbed!
		Engine.max_fps = 12
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		var target := clampi(_saved_fps_before_unfocus if _saved_fps_before_unfocus > 0 else 60, 24, 60)
		Engine.max_fps = target


func get_cached_settings() -> Dictionary:
	return _cached_settings.duplicate(true)


func _on_sound_event_emitted(origin: Vector3, radius: float, loudness: float, source_tag: String) -> void:
	var is_mouse_step := source_tag in ["mouse_walk", "mouse_sprint", "mouse_crouch"]
	var cooldown := 0.28 if is_mouse_step else (0.14 if source_tag in ["mouse_climb", "heavy_drag", "chew_vent", "wire_chew"] else 0.04)
	var vol_db := clampf(linear_to_db(clampf(loudness * 0.45, 0.12, 1.4)), -20.0, 2.0)
	var pitch := randf_range(0.93, 1.08)
	if is_mouse_step:
		# Delicate tiny mouse paw pitter-patter
		if source_tag == "mouse_crouch":
			return
		vol_db = -11.0 if source_tag == "mouse_walk" else -7.5
		pitch = randf_range(0.92, 1.15)
	play_sfx_3d(source_tag, origin, maxf(radius * 1.35, 6.0), vol_db, cooldown, pitch)


func play_sfx_3d(sound_id: String, world_pos: Vector3, max_dist: float = 16.0, volume_db: float = 0.0, cooldown_sec: float = 0.05, pitch: float = 1.0) -> void:
	if _pool_3d.is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001
	var last_t := float(_tag_cooldowns.get("3d_" + sound_id, -999.0))
	if cooldown_sec > 0.0 and (now - last_t) < cooldown_sec:
		return
	_tag_cooldowns["3d_" + sound_id] = now

	var player: AudioStreamPlayer3D = _pool_3d[_pool_3d_idx]
	_pool_3d_idx = (_pool_3d_idx + 1) % _pool_3d.size()
	player.stop()
	player.stream = _get_or_build_stream(sound_id, false)
	player.global_position = world_pos
	player.max_distance = maxf(max_dist, 4.0)
	player.unit_size = clampf(max_dist * 0.16, 1.2, 4.5)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	if DisplayServer.get_name() != "headless":
		player.play()


func play_sfx_2d(sound_id: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _pool_2d.is_empty():
		return
	var player: AudioStreamPlayer = _pool_2d[_pool_2d_idx]
	_pool_2d_idx = (_pool_2d_idx + 1) % _pool_2d.size()
	player.stop()
	player.stream = _get_or_build_stream(sound_id, false)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	if DisplayServer.get_name() != "headless":
		player.play()


func play_chef_footstep(world_pos: Vector3, intensity: float = 1.0) -> void:
	var vol_db := clampf(linear_to_db(clampf(intensity * 0.85, 0.25, 1.2)), -12.0, 2.0)
	play_sfx_3d("chef_footstep", world_pos, 18.0, vol_db, 0.12, randf_range(0.88, 1.04))


func play_chef_mutter(world_pos: Vector3) -> void:
	play_sfx_3d("chef_mutter", world_pos, 11.0, -3.0, 0.6, randf_range(0.92, 1.05))


func play_blackout_transition(is_power_on: bool) -> void:
	play_sfx_2d("blackout_up" if is_power_on else "blackout_down", -1.5)


func attach_boiling_loop(target_node: Node3D) -> void:
	if target_node == null or not is_instance_valid(target_node):
		return
	if target_node.get_node_or_null("BoilingAudioLoop3D") != null:
		return
	var loop_player := AudioStreamPlayer3D.new()
	loop_player.name = "BoilingAudioLoop3D"
	loop_player.bus = &"SFX"
	loop_player.stream = _get_or_build_stream("boiling_pot", true)
	loop_player.unit_size = 1.8
	loop_player.max_distance = 7.5
	loop_player.volume_db = -9.0
	target_node.add_child(loop_player)
	if DisplayServer.get_name() != "headless":
		loop_player.play()


func update_heartbeat(suspicion: float, is_chasing: bool, delta: float) -> void:
	var intensity := 0.0
	if is_chasing or suspicion >= 100.0:
		intensity = 1.0
	elif suspicion >= 30.0:
		intensity = clampf((suspicion - 30.0) / 70.0, 0.0, 0.95)
	if intensity <= 0.02:
		_heartbeat_timer = 0.0
		return
	_heartbeat_timer -= delta
	if _heartbeat_timer <= 0.0:
		var interval := lerpf(0.92, 0.34, intensity)
		_heartbeat_timer = interval
		var vol_db := lerpf(-18.0, -2.5, intensity)
		play_sfx_2d("heartbeat", vol_db, lerpf(0.92, 1.16, intensity))


func set_adaptive_bgm_enabled(enabled: bool) -> void:
	_adaptive_bgm_enabled = enabled
	if not enabled:
		for key in _bgm_players.keys():
			_bgm_target_weights[key] = 0.0
			_bgm_current_weights[key] = 0.0
			var p: AudioStreamPlayer = _bgm_players[key]
			if p:
				p.volume_db = -80.0
				if p.playing:
					p.stop()
		_bgm_started = false


func update_adaptive_bgm(chef_state: String, game_state: int, delta: float) -> void:
	if not _adaptive_bgm_enabled:
		return
	if not _bgm_started and DisplayServer.get_name() != "headless":
		_bgm_started = true
		for p in _bgm_players.values():
			if p is AudioStreamPlayer and not p.playing:
				p.play()

	var is_dead := (game_state == 3 or game_state == 4) # DEAD / ESCAPED
	if is_dead:
		_bgm_target_weights["patrol"] = 0.0
		_bgm_target_weights["tension"] = 0.0
		_bgm_target_weights["chase"] = 0.0
	elif chef_state in ["CHASE", "GRAB_ATTEMPT", "HIGH_GRAB_ATTEMPT", "HOLDING_PLAYER"]:
		_bgm_target_weights["patrol"] = 0.0
		_bgm_target_weights["tension"] = 0.25
		_bgm_target_weights["chase"] = 1.0
	elif chef_state in ["INVESTIGATE", "SEARCH", "CROSS_ROOM_SEARCH", "CHECK_HIDESPOT", "TRAP_AMBUSH"]:
		_bgm_target_weights["patrol"] = 0.20
		_bgm_target_weights["tension"] = 1.0
		_bgm_target_weights["chase"] = 0.0
	else:
		_bgm_target_weights["patrol"] = 1.0
		_bgm_target_weights["tension"] = 0.0
		_bgm_target_weights["chase"] = 0.0

	var rate := delta * (3.5 if is_dead else 1.8)
	for key in _bgm_players.keys():
		var cur := float(_bgm_current_weights.get(key, 0.0))
		var tgt := float(_bgm_target_weights.get(key, 0.0))
		cur = move_toward(cur, tgt, rate)
		_bgm_current_weights[key] = cur
		var p: AudioStreamPlayer = _bgm_players[key]
		if p:
			p.volume_db = -80.0 if cur <= 0.005 else (linear_to_db(cur) - 11.0)


func _get_or_build_stream(sound_id: String, is_bgm: bool) -> AudioStream:
	var cache_key := ("bgm_" if is_bgm else "sfx_") + sound_id
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key]

	var folder := "bgm" if is_bgm else "sfx"
	for ext in ["ogg", "wav"]:
		var path := "res://assets/audio/%s/%s.%s" % [folder, sound_id, ext]
		if ResourceLoader.exists(path):
			var res := load(path) as AudioStream
			if res:
				_stream_cache[cache_key] = res
				return res

	var generated := _synthesize_procedural_wav(sound_id)
	_stream_cache[cache_key] = generated
	return generated


func _synthesize_procedural_wav(sound_id: String) -> AudioStreamWAV:
	match sound_id:
		"bgm_patrol":
			return _build_loop_pad([220.0, 277.18, 329.63], 2.4, 0.14)
		"bgm_tension":
			return _build_loop_pad([146.83, 174.61, 207.65], 2.0, 0.18)
		"bgm_chase":
			return _build_chase_pulse_loop(1.6, 0.24)
		"boiling_pot":
			return _build_noise_loop(1.4, 0.16)
		"chef_footstep":
			return _build_tone(68.0, 34.0, 0.22, 0.65, 0.28)
		"door_bang":
			return _build_tone(125.0, 38.0, 0.26, 0.92, 0.42)
		"heartbeat":
			return _build_double_thump(64.0, 0.26, 0.58)
		"prop_crash":
			return _build_tone(340.0, 95.0, 0.34, 0.52, 0.65)
		"creaky_wood":
			return _build_tone(290.0, 185.0, 0.28, 0.36, 0.18)
		"breaker_clack", "mouse_trap_snap", "mouse_trap_disarm":
			return _build_tone(520.0, 140.0, 0.16, 0.55, 0.42)
		"kitchen_timer":
			return _build_tone(1240.0, 1180.0, 0.42, 0.45, 0.04)
		"timer_tick":
			return _build_tone(920.0, 740.0, 0.05, 0.24, 0.12)
		"blackout_down":
			return _build_tone(240.0, 46.0, 0.52, 0.55, 0.22)
		"blackout_up":
			return _build_tone(190.0, 620.0, 0.30, 0.42, 0.10)
		"chef_alert":
			return _build_tone(520.0, 880.0, 0.24, 0.50, 0.05)
		"chef_mutter":
			return _build_tone(135.0, 96.0, 0.36, 0.35, 0.18)
		"note_flip":
			return _build_tone(680.0, 440.0, 0.10, 0.18, 0.68)
		"ui_click":
			return _build_tone(640.0, 480.0, 0.06, 0.22, 0.08)
		"struggle_tap":
			return _build_tone(380.0, 260.0, 0.07, 0.28, 0.15)
		"mouse_high_fall":
			return _build_tone(220.0, 72.0, 0.24, 0.46, 0.45)
		"heavy_drag", "chew_vent", "wire_chew":
			return _build_tone(210.0, 145.0, 0.14, 0.24, 0.48)
		"mouse_sprint", "mouse_climb":
			return _build_tone(420.0, 260.0, 0.07, 0.22, 0.35)
		_:
			return _build_tone(320.0, 220.0, 0.08, 0.18, 0.28)


func _build_mouse_paw_tap(is_sprint: bool) -> AudioStreamWAV:
	# Ultra-short delicate tiny mouse paw pitter-patter (no low-end heel thump!)
	var dur := 0.055 if is_sprint else 0.032
	var n := maxi(int(SAMPLE_RATE * dur), 128)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_noise := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		# Soft tiny double-pat for sprint, single delicate velvet pat for walk
		var env := 0.0
		if is_sprint:
			var e1 := sin(minf(t * 28.0, 1.0) * PI * 0.5) * pow(maxf(1.0 - t * 2.1, 0.0), 2.4)
			var t2 := maxf(t - 0.48, 0.0) * 2.0
			var e2 := sin(minf(t2 * 24.0, 1.0) * PI * 0.5) * pow(maxf(1.0 - t2, 0.0), 2.4) if t >= 0.48 else 0.0
			env = maxf(e1, e2 * 0.85)
		else:
			env = sin(minf(t * 18.0, 1.0) * PI * 0.5) * pow(1.0 - t, 2.8)
		# High-pass soft brush/patter (difference of random samples removes bass thump!)
		var raw := randf_range(-1.0, 1.0)
		var hp := (raw - prev_noise) * 0.55
		prev_noise = raw
		var s := hp * 0.72 + sin(TAU * 1350.0 * (float(i) / float(SAMPLE_RATE))) * 0.28
		var amp := 0.26 if is_sprint else 0.18
		var sample := clampi(int(s * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav


func _build_tone(f_start: float, f_end: float, dur: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var n := maxi(int(SAMPLE_RATE * dur), 128)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(minf(t * 14.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.45)
		var s := sin(phase) * (1.0 - noise_mix) + randf_range(-1.0, 1.0) * noise_mix
		var sample := clampi(int(s * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _build_double_thump(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(int(SAMPLE_RATE * dur), 128)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(n)
		var e1 := exp(-pow((t - 0.16) * 14.0, 2.0))
		var e2 := exp(-pow((t - 0.54) * 12.0, 2.0)) * 0.72
		var s := sin(TAU * freq * (float(i) / float(SAMPLE_RATE))) * (e1 + e2)
		var sample := clampi(int(s * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _build_loop_pad(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(int(SAMPLE_RATE * dur), 256)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t_sec := float(i) / float(SAMPLE_RATE)
		var norm := float(i) / float(n)
		var s := 0.0
		for f in freqs:
			var snapped_cycles := maxf(round(float(f) * dur), 1.0)
			var exact_f := snapped_cycles / dur
			s += sin(TAU * exact_f * t_sec)
		s /= float(maxi(freqs.size(), 1))
		var trem := 0.75 + 0.25 * sin(TAU * 2.0 * norm)
		var sample := clampi(int(s * trem * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav


func _build_chase_pulse_loop(dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(int(SAMPLE_RATE * dur), 256)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t_sec := float(i) / float(SAMPLE_RATE)
		var norm := float(i) / float(n)
		var pulse := 0.45 + 0.55 * maxf(sin(TAU * 4.0 * norm), 0.0)
		var f1: float = round(110.0 * dur) / dur
		var f2: float = round(220.0 * dur) / dur
		var s := (sin(TAU * f1 * t_sec) * 0.65 + sin(TAU * f2 * t_sec) * 0.35) * pulse
		var sample := clampi(int(s * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav


func _build_noise_loop(dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(int(SAMPLE_RATE * dur), 256)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in range(n):
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.12)
		var norm := float(i) / float(n)
		var bubble := 0.65 + 0.35 * sin(TAU * 3.0 * norm)
		var sample := clampi(int(lp * bubble * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav


func _exit_tree() -> void:
	for p in _bgm_players.values():
		if p and is_instance_valid(p):
			p.stop()
			p.stream = null
	for p in _pool_2d:
		if p and is_instance_valid(p):
			p.stop()
			p.stream = null
	for p in _pool_3d:
		if p and is_instance_valid(p):
			p.stop()
			p.stream = null
	_stream_cache.clear()
