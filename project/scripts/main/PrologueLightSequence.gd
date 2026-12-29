extends Node3D
## ============================================================================
## PrologueLightSequence — Silent Limbo Ink-Mirror & Guiding Light Prologue
## ============================================================================
## 100% Silent atmospheric opening (NO narrator voice, NO popups):
## - Deep Forward+ Volumetric Fog & Depth Mist so monoliths emerge only when near.
## - Obsidian sumi-ink mirror water with organic fBM ink-blot ripples + echoing
##   cavernous shallow-water footsteps ("nháp - nháp - nháp... vang") & aimless
##   Limbo ambient BGM.
## - Minimalist softly pulsing key prompts ([W A S D] Move, [Space] Jump,
##   [Shift] Crouch, [Ctrl] Sprint, [E] Push) — completely hidden on the final stretch.
## - Stray-from-the-Light Void Static: wandering off the path ramps up full-screen
##   film static + refined "FOLLOW  THE  LIGHT" text + rising static audio ->
##   snaps back to checkpoint facing the light.
## - Real shadowed SpotLight3D volumetric car headlights + split-second pre-impact
##   slow-mo -> Impact -> 3.2s total pitch-black silence -> Act 0!
## ============================================================================

signal prologue_finished

const NIGHT_SKY_SHADER: Shader = preload("res://shaders/night_sky_vintage.gdshader")
const STATIC_SHADER: Shader = preload("res://shaders/limbo_void_static.gdshader")
const INK_OUTLINE_SHADER: Shader = preload("res://shaders/ink_outline.gdshader")

const ARENA_ORIGIN := Vector3(0.0, 0.0, -240.0)
const STAND_EYE_Y: float = 1.38
const CROUCH_EYE_Y: float = 0.84
const WALK_SPEED: float = 4.8
const SPRINT_SPEED: float = 7.6
const CROUCH_SPEED: float = 2.9
const JUMP_VEL: float = 7.7
const GRAVITY: float = 19.5

enum Phase {
	FIREFLY_AWAKEN,
	ZIGZAG_SHOW,
	PLAYING_TUTORIAL,
	CAR_CRASH_TWIST,
	BLACKOUT_END,
}

var _voice: Node = null
var _phase: Phase = Phase.FIREFLY_AWAKEN
var _phase_t: float = 0.0
var _prologue_elapsed: float = 0.0
var _active: bool = false
var _finished: bool = false

# First-person human body & camera
var _player: CharacterBody3D = null
var _player_col: CollisionShape3D = null
var _player_capsule: CapsuleShape3D = null
var _fp_cam: Camera3D = null
var _yaw: float = 0.0
var _pitch: float = 0.0
var _cam_eye_y: float = STAND_EYE_Y
var _mouse_sensitivity: float = 0.0025
var _base_fov: float = 74.0
var _camera_shake_scale: float = 1.0
var _shake_time: float = 0.0
var _is_crouching: bool = false
var _was_on_floor: bool = true
var _want_sprint_cached: bool = false
var _horiz_speed_cached: float = 0.0
var _ripple_step_cd: float = 0.0
var _bob_phase: float = 0.0
var _land_dip: float = 0.0
var _checkpoint_pos: Vector3 = Vector3(0.0, 0.12, 0.0)
var _in_sprint_gap_zone: bool = false

# Stray-from-the-light void static
var _void_static: float = 0.0
var _void_static_mat: ShaderMaterial = null
var _follow_light_lbl: Label = null
var _respawn_fade: float = 0.0

# Act 0 Exact Materials (StandardMaterial3D + triplanar + ink_outline 0.015)
var _road_mat: StandardMaterial3D = null
var _curb_mat: StandardMaterial3D = null
var _fence_mat: StandardMaterial3D = null
var _crate_mat: StandardMaterial3D = null
var _void_black_mat: StandardMaterial3D = null
var _outline_pass: ShaderMaterial = null
var _ripple_slots: Array[Vector4] = []
var _ripple_write_idx: int = 0

# Surreal Monochrome Glitch Flash + Final Reality Street Snap Climax
var _env_starry: Environment = null
var _env_void_limbo: Environment = null
var _moon_light: DirectionalLight3D = null
var _limbo_lamps_root: Node3D = null
var _trench_props_root: Node3D = null
var _glitch_rift_visual: MeshInstance3D = null
var _glitch_swap_meshes: Array[Dictionary] = []
var _limbo_glitch_active: bool = false
var _glitch_state_initialized: bool = false
var _limbo_glitch_timer: float = 0.0
var _limbo_glitch_cd: float = 9.5
var _limbo_glitch_double: bool = false
var _reality_street_root: Node3D = null
var _reality_snapped: bool = false
var _snap_glitch_t: float = 0.0
var _opening_orb_shown: bool = false
var _opening_forest_root: Node3D = null
var _limbo_trees_root: Node3D = null
var _limbo_trees: Array[Node3D] = []
var _limbo_trees_vanished: int = 0
var _limbo_glitch_count: int = 0
var _opening_flicker_step: int = -1
var _opening_step_snd_1: bool = false
var _opening_step_snd_2: bool = false

# Light Orb ("LightWisp") — clean original glowing golden-white sphere
var _wisp_root: Node3D = null
var _wisp_mesh: MeshInstance3D = null
var _wisp_light: OmniLight3D = null
var _wisp_target: Vector3 = Vector3(0.0, 1.45, -4.0)
var _wisp_path_queue: Array[Vector3] = []
var _wisp_speed: float = 8.5
var _wisp_bob_t: float = 0.0
var _wisp_trail_timer: float = 0.0
var _wisp_idle_trail_timer: float = 0.0
var _zigzag_idx: int = 0
var _zigzag_pts: Array[Vector3] = []

# Stage progression (0=WASD, 1=Space, 2=Shift, 3=Ctrl, 4=PushCrate, 5=FinalChase, 6=Stopped)
var _stage: int = 0
var _push_box: StaticBody3D = null
var _push_box_sliding: bool = false

# Moonlight dust fireflies & fine dense orb trail (batched via MultiMeshInstance3D -> 2 draw calls!)
var _ambient_flies: Array[Dictionary] = []
var _trail_flies: Array[Dictionary] = []
var _fly_sphere_mesh: SphereMesh = null
var _trail_sphere_mesh: SphereMesh = null
var _ambient_mm_inst: MultiMeshInstance3D = null
var _ambient_mm: MultiMesh = null
var _trail_mm_inst: MultiMeshInstance3D = null
var _trail_mm: MultiMesh = null
const MAX_TRAIL_FLIES: int = 80

# Kinematic Vintage Sedan Car Twist (fast, visceral real acceleration!)
var _car_root: Node3D = null
var _car_wheels: Array[Node3D] = []
var _car_x: float = 46.0
var _car_vel: float = 34.0
var _car_lane_z: float = -108.6
const CAR_INIT_X: float = 46.0
const CAR_INIT_VEL: float = 34.0
const CAR_ACCEL: float = 18.0
var _car_horn_fired: bool = false
var _car_impact_fired: bool = false
var _horn_blast_count: int = 0
var _flicker_step_applied: int = -1
var _crash_start_yaw: float = 0.0
var _crash_start_pitch: float = 0.0

# Minimalist UI & Audio
var _ui_layer: CanvasLayer = null
var _prompt_lbl: Label = null
var _static_rect: ColorRect = null
var _black_curtain: ColorRect = null
var _flash_rect: ColorRect = null
var _skip_lbl: Label = null

var _beep_player: AudioStreamPlayer = null
var _horn_player: AudioStreamPlayer = null
var _impact_player: AudioStreamPlayer = null
var _water_step_players: Array[AudioStreamPlayer] = []
var _water_land_player: AudioStreamPlayer = null
var _jump_player: AudioStreamPlayer = null
var _crate_push_player: AudioStreamPlayer = null
var _ambient_bgm_player: AudioStreamPlayer = null
var _static_player: AudioStreamPlayer = null
var _heartbeat_player: AudioStreamPlayer = null
var _last_step_idx: int = -1

var _void_env: WorldEnvironment = null
var _prev_world_env: WorldEnvironment = null
var _prev_env_res: Environment = null


func bind_voice(voice_sys: Node) -> void:
	_voice = voice_sys


func _ready() -> void:
	position = ARENA_ORIGIN
	_ripple_slots.clear()
	for _i in 8:
		_ripple_slots.append(Vector4(0.0, 0.0, 99.0, 0.0))

	_build_audio_players()
	_build_limbo_water_world()
	_build_player()
	_build_light_orb()
	_build_ambient_fireflies()
	_build_kinematic_sedan()
	_build_minimalist_ui()


func start_prologue() -> void:
	_active = true
	_finished = false
	_stage = 0
	_phase = Phase.FIREFLY_AWAKEN
	_phase_t = 0.0
	_prologue_elapsed = 0.0
	_yaw = 0.0
	_pitch = -0.04
	_cam_eye_y = STAND_EYE_Y
	_shake_time = 0.0
	_want_sprint_cached = false
	_horiz_speed_cached = 0.0
	_sync_settings_from_audio_manager()
	_is_crouching = false
	_was_on_floor = true
	_bob_phase = 0.0
	_land_dip = 0.0
	_void_static = 0.0
	_respawn_fade = 0.0
	_limbo_glitch_active = false
	_glitch_state_initialized = false
	_limbo_glitch_timer = 0.0
	_limbo_glitch_cd = randf_range(8.5, 13.5)
	_limbo_glitch_double = false
	_reality_snapped = false
	_snap_glitch_t = 0.0
	_opening_orb_shown = false
	_opening_flicker_step = -1
	_opening_step_snd_1 = false
	_opening_step_snd_2 = false
	_limbo_trees_vanished = 0
	_limbo_glitch_count = 0
	_car_lane_z = -108.6
	_wisp_path_queue.clear()
	_trail_flies.clear()
	if _trail_mm:
		_trail_mm.visible_instance_count = 0
	# Opening: awaken surrounded 360° by the Midnight Cartoon-Noir Forest under Act 0's starry sky!
	_set_surreal_glitch_state(false)
	if _opening_forest_root:
		_opening_forest_root.visible = true
	if _limbo_trees_root:
		_limbo_trees_root.visible = false
	for lt in _limbo_trees:
		if is_instance_valid(lt):
			lt.visible = true
	if _limbo_lamps_root:
		_limbo_lamps_root.visible = false
	if _reality_street_root:
		_reality_street_root.visible = false
	_car_horn_fired = false
	_car_impact_fired = false
	_horn_blast_count = 0
	_flicker_step_applied = -1
	_car_x = CAR_INIT_X
	_car_vel = CAR_INIT_VEL
	_push_box_sliding = false
	_checkpoint_pos = Vector3(0.0, 0.12, 0.0)
	if _player:
		_player.position = _checkpoint_pos
		_player.velocity = Vector3.ZERO
		_player.reset_physics_interpolation()
	if _push_box:
		_push_box.position = Vector3(0.0, 0.55, -65.5)
	if _fp_cam:
		_fp_cam.current = true
		_fp_cam.fov = _base_fov
		_fp_cam.h_offset = 0.0
		_fp_cam.v_offset = 0.0
		if _player:
			_fp_cam.global_position = _player.global_position + Vector3(0.0, _cam_eye_y, 0.0)
		_fp_cam.rotation = Vector3(_pitch, _yaw, 0.0)
	for i in _ripple_slots.size():
		_ripple_slots[i] = Vector4(0.0, 0.0, 99.0, 0.0)
	if _void_static_mat:
		_void_static_mat.set_shader_parameter("intensity", 0.0)
	if _follow_light_lbl:
		_follow_light_lbl.modulate.a = 0.0
	if _prompt_lbl:
		_prompt_lbl.text = ""
		_prompt_lbl.modulate.a = 0.0
	if _ambient_mm:
		_ambient_mm.visible_instance_count = 0
	if _ui_layer:
		_ui_layer.visible = true
	if _black_curtain:
		_black_curtain.visible = false
		_black_curtain.color = Color(0.0, 0.0, 0.0, 0.0)
	if _wisp_root:
		_wisp_root.visible = false
	if _car_root:
		_car_root.visible = false

	# Swap out restaurant WorldEnvironment so Limbo Volumetric Fog & ACES take full effect!
	if get_tree() and get_tree().current_scene:
		for n in get_tree().current_scene.find_children("*", "WorldEnvironment", true, false):
			if n != _void_env and n is WorldEnvironment:
				_prev_world_env = n as WorldEnvironment
				_prev_env_res = _prev_world_env.environment
				_prev_world_env.environment = null
				break

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		if _ambient_bgm_player and _ambient_bgm_player.stream != null:
			_ambient_bgm_player.volume_db = -30.0
			_ambient_bgm_player.play()


func _sync_settings_from_audio_manager() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null or not am.has_method("get_cached_settings"):
		return
	var cfg: Dictionary = am.get_cached_settings()
	_mouse_sensitivity = clampf(float(cfg.get("mouse_sensitivity", 0.0025)), 0.001, 0.006)
	_base_fov = clampf(float(cfg.get("camera_fov", 74.0)), 68.0, 100.0)
	_camera_shake_scale = clampf(float(cfg.get("camera_shake", 1.0)), 0.0, 1.0)


func restore_mouse_capture() -> void:
	_sync_settings_from_audio_manager()
	if _fp_cam and is_instance_valid(_fp_cam) and _stage != 5:
		_fp_cam.fov = _base_fov
	if _active and not _finished and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _is_action_active(action_name: String, fallback_key: Key) -> bool:
	if InputMap.has_action(action_name):
		return Input.is_action_pressed(action_name)
	return Input.is_physical_key_pressed(fallback_key)


func _get_key_lbl(action_name: String, fallback_lbl: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("get_action_key_label"):
		var lbl := str(am.call("get_action_key_label", action_name))
		if not lbl.is_empty() and lbl != "?":
			return lbl
	return fallback_lbl


func _tr_pair(vi_text: String, en_text: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi_text, en_text))
	return vi_text


func _smootherstep(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return c * c * c * (c * (c * 6.0 - 15.0) + 10.0)


func _apply_smooth_shake(amp: float) -> void:
	if _fp_cam == null:
		return
	var scaled := amp * _camera_shake_scale
	if scaled <= 0.0005:
		_fp_cam.h_offset = 0.0
		_fp_cam.v_offset = 0.0
		return
	# Smooth multi-frequency wave shake (eliminates jarring 1-frame white-noise snaps!)
	var hx := sin(_shake_time * 31.0) * 0.65 + sin(_shake_time * 53.0 + 1.3) * 0.35
	var vy := cos(_shake_time * 27.0 + 0.7) * 0.65 + sin(_shake_time * 47.0 + 2.4) * 0.35
	_fp_cam.h_offset = hx * scaled
	_fp_cam.v_offset = vy * scaled


func _play_wisp_beep(pitch_scale: float = 1.0) -> void:
	if _beep_player == null or DisplayServer.get_name() == "headless":
		return
	if _beep_player.stream != null:
		_beep_player.pitch_scale = clampf(pitch_scale, 0.78, 1.38)
		_beep_player.play()


func _make_loop_wav(res_path: String, fallback_secs: float) -> AudioStream:
	var s := _load_audio_safe(res_path)
	if s is AudioStreamWAV:
		var wav := s as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		if wav.loop_end <= 0 and wav.mix_rate > 0:
			wav.loop_end = int(fallback_secs * float(wav.mix_rate))
	return s


func _build_audio_players() -> void:
	_beep_player = AudioStreamPlayer.new()
	_beep_player.name = "PrologueWispBeep"
	_beep_player.bus = &"SFX"
	_beep_player.volume_db = -4.0
	_beep_player.stream = _load_audio_safe("res://assets/audio/sfx/prologue_wisp_beep.wav")
	add_child(_beep_player)

	_horn_player = AudioStreamPlayer.new()
	_horn_player.name = "PrologueCarHorn"
	_horn_player.bus = &"SFX"
	_horn_player.volume_db = 4.0
	_horn_player.stream = _load_audio_safe("res://assets/audio/sfx/prologue_car_horn.wav")
	add_child(_horn_player)

	_impact_player = AudioStreamPlayer.new()
	_impact_player.name = "PrologueCarImpact"
	_impact_player.bus = &"SFX"
	_impact_player.volume_db = 4.5
	_impact_player.stream = _load_audio_safe("res://assets/audio/sfx/heavy_throw_impact.ogg")
	add_child(_impact_player)

	_water_step_players.clear()
	for i in range(1, 4):
		var wsp := AudioStreamPlayer.new()
		wsp.name = "PrologueWaterStep_%d" % i
		wsp.bus = &"SFX"
		wsp.volume_db = -1.5
		wsp.stream = _load_audio_safe("res://assets/audio/sfx/prologue_water_step_%d.wav" % i)
		add_child(wsp)
		_water_step_players.append(wsp)

	_water_land_player = AudioStreamPlayer.new()
	_water_land_player.name = "PrologueWaterLand"
	_water_land_player.bus = &"SFX"
	_water_land_player.volume_db = -1.0
	_water_land_player.stream = _load_audio_safe("res://assets/audio/sfx/prologue_land.ogg")
	add_child(_water_land_player)

	_jump_player = AudioStreamPlayer.new()
	_jump_player.name = "PrologueJumpPushOff"
	_jump_player.bus = &"SFX"
	_jump_player.volume_db = -5.5
	_jump_player.stream = _load_audio_safe("res://assets/audio/sfx/prologue_jump.ogg")
	add_child(_jump_player)

	_crate_push_player = AudioStreamPlayer.new()
	_crate_push_player.name = "PrologueCratePush"
	_crate_push_player.bus = &"SFX"
	_crate_push_player.volume_db = -1.5
	_crate_push_player.stream = _load_audio_safe("res://assets/audio/sfx/prologue_crate_push.wav")
	add_child(_crate_push_player)

	_ambient_bgm_player = AudioStreamPlayer.new()
	_ambient_bgm_player.name = "PrologueLimboAmbient"
	_ambient_bgm_player.bus = &"BGM"
	_ambient_bgm_player.volume_db = -30.0
	_ambient_bgm_player.stream = _make_loop_wav("res://assets/audio/bgm/prologue_limbo_ambient.wav", 24.0)
	add_child(_ambient_bgm_player)

	_static_player = AudioStreamPlayer.new()
	_static_player.name = "PrologueVoidStatic"
	_static_player.bus = &"SFX"
	_static_player.volume_db = -42.0
	_static_player.stream = _make_loop_wav("res://assets/audio/sfx/prologue_void_static.wav", 6.0)
	add_child(_static_player)

	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.name = "PrologueHeartbeat"
	_heartbeat_player.bus = &"SFX"
	_heartbeat_player.volume_db = -36.0
	_heartbeat_player.stream = _make_loop_wav("res://assets/audio/sfx/prologue_heartbeat.wav", 1.2)
	add_child(_heartbeat_player)


func _play_water_step(heavy: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if heavy:
		if _water_land_player and _water_land_player.stream != null:
			_water_land_player.pitch_scale = randf_range(0.92, 1.06)
			_water_land_player.play()
		return
	if _water_step_players.is_empty():
		return
	var idx := randi() % _water_step_players.size()
	if idx == _last_step_idx and _water_step_players.size() > 1:
		idx = (idx + 1) % _water_step_players.size()
	_last_step_idx = idx
	var p := _water_step_players[idx]
	if p and p.stream != null:
		p.pitch_scale = randf_range(0.92, 1.08)
		p.play()


func _load_audio_safe(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var s := load(res_path) as AudioStream
		if s != null:
			return s
	if FileAccess.file_exists(res_path) and res_path.to_lower().ends_with(".wav"):
		return AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(res_path))
	return null


func _make_dark_mat(col: Color, rough: float = 0.88, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_solid_block(pos: Vector3, sz: Vector3, mat: Material, track_glitch: bool = false) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	add_child(sb)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	if track_glitch:
		_glitch_swap_meshes.append({"mesh": mi, "normal": mat})
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	return sb


func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var t := ResourceLoader.load(res_path) as Texture2D
		if t != null:
			return t
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


func _make_ink_outline_pass(width: float = 0.018, col: Color = Color(0.76, 0.80, 0.88, 1.0)) -> ShaderMaterial:
	var om := ShaderMaterial.new()
	om.shader = INK_OUTLINE_SHADER
	om.set_shader_parameter("outline_color", col)
	om.set_shader_parameter("outline_width", width)
	return om


func _make_act0_tex_mat(res_path: String, col: Color, rough: float, metal: float, triplanar_scale: float = 0.5, with_outline: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	var tex := _load_tex_safe(res_path)
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if with_outline and _outline_pass != null:
		m.next_pass = _outline_pass
	return m


func _build_limbo_water_world() -> void:
	# Exact Act 0 Starry Night Sky + Moon (copied from Kitchen_Greybox.tscn Env_HouseOfMouse!)
	_void_env = WorldEnvironment.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = NIGHT_SKY_SHADER
	sky_mat.set_shader_parameter("zenith_color", Color(0.014, 0.022, 0.055, 1.0))
	sky_mat.set_shader_parameter("mid_sky_color", Color(0.03, 0.044, 0.095, 1.0))
	sky_mat.set_shader_parameter("horizon_color", Color(0.075, 0.088, 0.125, 1.0))
	sky_mat.set_shader_parameter("ground_color", Color(0.02, 0.022, 0.028, 1.0))
	sky_mat.set_shader_parameter("moon_dir", Vector3(0.42, 0.62, -0.66))
	sky_mat.set_shader_parameter("moon_color", Color(0.95, 0.96, 1.0, 1.0))
	var sky := Sky.new()
	sky.sky_material = sky_mat

	_env_starry = Environment.new()
	_env_starry.background_mode = Environment.BG_SKY
	_env_starry.sky = sky
	_env_starry.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env_starry.ambient_light_color = Color(0.24, 0.27, 0.34, 1.0)
	_env_starry.ambient_light_energy = 0.38
	_env_starry.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env_starry.glow_enabled = true
	_env_starry.glow_intensity = 0.72
	_env_starry.glow_bloom = 0.22
	_env_starry.fog_enabled = true
	_env_starry.fog_mode = Environment.FOG_MODE_DEPTH
	_env_starry.fog_light_color = Color(0.06, 0.07, 0.10, 1.0)
	_env_starry.fog_density = 0.45
	_env_starry.fog_sky_affect = 0.06
	_env_starry.fog_depth_begin = 8.0
	_env_starry.fog_depth_end = 30.0
	if OS.has_feature("web"):
		# WebGL2 (Compatibility) renders sRGB directly -> pull sky, ambient & fog back to deep Parisian midnight!
		_env_starry.background_energy_multiplier = 0.22
		_env_starry.ambient_light_energy = 0.16
		_env_starry.fog_light_color = Color(0.012, 0.015, 0.024, 1.0)
		_env_starry.tonemap_exposure = 0.85

	# Alternate Subliminal Glitch Environment: Stark Cold Surreal Monochrome Limbo Void!
	_env_void_limbo = Environment.new()
	_env_void_limbo.background_mode = Environment.BG_COLOR
	_env_void_limbo.background_color = Color(0.012, 0.014, 0.022, 1.0)
	_env_void_limbo.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env_void_limbo.ambient_light_color = Color(0.05, 0.06, 0.09, 1.0)
	_env_void_limbo.ambient_light_energy = 0.14
	_env_void_limbo.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env_void_limbo.glow_enabled = true
	_env_void_limbo.glow_intensity = 0.90
	_env_void_limbo.glow_bloom = 0.32
	_env_void_limbo.fog_enabled = true
	_env_void_limbo.fog_mode = Environment.FOG_MODE_DEPTH
	_env_void_limbo.fog_light_color = Color(0.012, 0.014, 0.022, 1.0)
	_env_void_limbo.fog_density = 1.0
	_env_void_limbo.fog_depth_begin = 2.0
	_env_void_limbo.fog_depth_end = 15.0

	_void_env.environment = _env_starry
	add_child(_void_env)

	# Exact Act 0 Moonlight DirectionalLight3D
	_moon_light = DirectionalLight3D.new()
	_moon_light.name = "Act0Moonlight"
	_moon_light.rotation_degrees = Vector3(-45.0, -30.0, 0.0)
	_moon_light.light_color = Color(0.58, 0.66, 0.84, 1.0)
	_moon_light.light_energy = 0.36
	add_child(_moon_light)

	# Exact Act 0 Ink Outline & Materials (from RestaurantMapBuilder.gd!)
	var dark_ink := Color(0.06, 0.04, 0.03, 1.0)
	_outline_pass = _make_ink_outline_pass(0.015, dark_ink)

	_road_mat = _make_act0_tex_mat("res://assets/textures/alley_asphalt_noir.png", Color(0.92, 0.93, 0.96), 0.90, 0.0, 0.36, false)
	_curb_mat = _make_act0_tex_mat("res://assets/textures/sidewalk_stone_grey.png", Color(0.92, 0.94, 0.96), 0.86, 0.0, 0.55, true)
	_fence_mat = _make_act0_tex_mat("res://assets/textures/wood_plank_amber.png", Color(0.42, 0.30, 0.20), 0.78, 0.0, 0.65, true)
	_crate_mat = _make_act0_tex_mat("res://assets/textures/wood_plank_amber.png", Color(0.84, 0.72, 0.58), 0.66, 0.0, 0.65, true)

	_void_black_mat = StandardMaterial3D.new()
	_void_black_mat.albedo_color = Color(0.008, 0.009, 0.014, 1.0)
	_void_black_mat.roughness = 0.12
	_void_black_mat.metallic = 0.25
	_void_black_mat.next_pass = _outline_pass

	_glitch_swap_meshes.clear()

	# Open Limbo Ground using Act 0's EXACT Asphalt Texture (NO buildings on left/right — wide open Limbo horizon!)
	_add_solid_block(Vector3(0.0, -0.25, -16.9), Vector3(160.0, 0.5, 73.8), _road_mat, true)

	# PARISIAN STREET ROADWORK TRENCH (Z: -53.8 -> -57.0): dark excavated pit + striped barriers & amber lanterns!
	var trench_mat := _make_dark_mat(Color(0.06, 0.045, 0.035), 0.95, 0.0)
	var trench_floor := MeshInstance3D.new()
	var tfm := BoxMesh.new()
	tfm.size = Vector3(160.0, 0.15, 3.22)
	trench_floor.mesh = tfm
	trench_floor.position = Vector3(0.0, -2.8, -55.4)
	trench_floor.material_override = trench_mat
	add_child(trench_floor)
	for tz in [-53.82, -56.98]:
		var pit_wall := MeshInstance3D.new()
		var pwm := BoxMesh.new()
		pwm.size = Vector3(160.0, 2.8, 0.08)
		pit_wall.mesh = pwm
		pit_wall.position = Vector3(0.0, -1.42, tz)
		pit_wall.material_override = _curb_mat
		add_child(pit_wall)

	# Roadwork amber warning barriers & blinking amber lanterns framing the sprint gap!
	_trench_props_root = Node3D.new()
	_trench_props_root.name = "TrenchBarriersRoot"
	add_child(_trench_props_root)

	var bar_amber := _make_dark_mat(Color(0.92, 0.68, 0.16), 0.55, 0.05)
	bar_amber.next_pass = _outline_pass
	var bar_dark := _make_dark_mat(Color(0.10, 0.08, 0.07), 0.70, 0.1)
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color(1.0, 0.72, 0.18)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.64, 0.14)
	lantern_mat.emission_energy_multiplier = 4.2
	for bx in [-4.2, 4.2]:
		for bz in [-53.45, -57.35]:
			var rail := MeshInstance3D.new()
			var rlm := BoxMesh.new()
			rlm.size = Vector3(2.4, 0.24, 0.10)
			rail.mesh = rlm
			rail.position = Vector3(bx, 0.72, bz)
			rail.material_override = bar_amber
			_trench_props_root.add_child(rail)
			for lx_off in [-0.95, 0.95]:
				var leg := MeshInstance3D.new()
				var lgm := BoxMesh.new()
				lgm.size = Vector3(0.10, 0.85, 0.10)
				leg.mesh = lgm
				leg.position = Vector3(bx + lx_off, 0.42, bz)
				leg.material_override = bar_dark
				_trench_props_root.add_child(leg)
			var lant := MeshInstance3D.new()
			var lsm := SphereMesh.new()
			lsm.radius = 0.11
			lsm.height = 0.22
			lant.mesh = lsm
			lant.position = Vector3(bx, 0.94, bz)
			lant.material_override = lantern_mat
			_trench_props_root.add_child(lant)
			if bz == -53.45:
				var al := OmniLight3D.new()
				al.position = Vector3(bx, 1.05, -55.4)
				al.light_color = Color(1.0, 0.72, 0.28)
				al.light_energy = 2.8
				al.omni_range = 9.0
				_trench_props_root.add_child(al)

	# Blinding pure-white Surreal Light Rift (hidden normally; flashes ON during subliminal glitch!)
	var glitch_rift_mat := StandardMaterial3D.new()
	glitch_rift_mat.albedo_color = Color(1.0, 0.99, 0.96, 1.0)
	glitch_rift_mat.emission_enabled = true
	glitch_rift_mat.emission = Color(1.0, 0.98, 0.94)
	glitch_rift_mat.emission_energy_multiplier = 8.0
	glitch_rift_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glitch_rift_mat.disable_fog = true
	_glitch_rift_visual = MeshInstance3D.new()
	var grbm := BoxMesh.new()
	grbm.size = Vector3(220.0, 0.08, 3.22)
	_glitch_rift_visual.mesh = grbm
	_glitch_rift_visual.position = Vector3(0.0, -0.18, -55.4)
	_glitch_rift_visual.material_override = glitch_rift_mat
	_glitch_rift_visual.visible = false
	add_child(_glitch_rift_visual)

	# Lonely Vintage Streetlamps standing out in the open starry Limbo void (NO side buildings!)
	_limbo_lamps_root = Node3D.new()
	_limbo_lamps_root.name = "LimboStreetlampsRoot"
	add_child(_limbo_lamps_root)
	var iron_mat := _make_dark_mat(Color(0.12, 0.08, 0.05), 0.72, 0.45)
	iron_mat.next_pass = _outline_pass
	var lamp_glow := StandardMaterial3D.new()
	lamp_glow.albedo_color = Color(1.0, 0.86, 0.45)
	lamp_glow.emission_enabled = true
	lamp_glow.emission = Color(1.0, 0.78, 0.30)
	lamp_glow.emission_energy_multiplier = 3.0

	for lspec in [
		[Vector3(-6.2, 0.0, -7.0)],
		[Vector3(6.2, 0.0, -23.0)],
		[Vector3(-6.2, 0.0, -39.0)],
		[Vector3(6.2, 0.0, -64.0)],
		[Vector3(-6.2, 2.0, -82.0)],
		[Vector3(6.2, 2.0, -102.0)],
	]:
		var lp: Vector3 = lspec[0]
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.13
		pm.height = 4.6
		pole.mesh = pm
		pole.position = lp + Vector3(0.0, 2.3, 0.0)
		pole.material_override = iron_mat
		_limbo_lamps_root.add_child(pole)
		var head := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.22
		hm.height = 0.38
		head.mesh = hm
		head.position = lp + Vector3(0.0, 4.72, 0.0)
		head.material_override = lamp_glow
		_limbo_lamps_root.add_child(head)
		var sl := OmniLight3D.new()
		sl.position = lp + Vector3(0.0, 4.5, 0.0)
		sl.light_color = Color(1.0, 0.82, 0.48)
		sl.light_energy = 2.6
		sl.omni_range = 15.0
		sl.omni_attenuation = 1.25
		_limbo_lamps_root.add_child(sl)

	# Open Limbo Asphalt AFTER the trench (Z: -57.0 -> -74.0, width 160m)
	_add_solid_block(Vector3(0.0, -0.25, -65.5), Vector3(160.0, 0.5, 17.0), _road_mat, true)

	# Stage 1 ([Space] Jump): Tall Parisian Curb Steps & Wooden Crates (0.95m -> 3.75m peak, JUMP_VEL=7.7 unchanged!)
	var step_specs := [
		[Vector2(0.0, -21.2), 0.95, 2.8, 4.2, false],
		[Vector2(0.0, -24.8), 1.90, 2.8, 3.9, true],
		[Vector2(0.0, -28.4), 2.85, 2.8, 4.0, false],
		[Vector2(0.0, -32.2), 3.75, 3.0, 3.8, true],
		[Vector2(0.0, -36.2), 2.20, 3.2, 4.2, false],
	]
	for sp in step_specs:
		var xz: Vector2 = sp[0]
		var top_h: float = float(sp[1])
		var dz: float = float(sp[2])
		var wx: float = float(sp[3])
		var is_crate_step: bool = bool(sp[4])
		var total_h := top_h + 1.2
		var mat_use: Material = _crate_mat if is_crate_step else _curb_mat
		_add_solid_block(Vector3(xz.x, top_h - total_h * 0.5, xz.y), Vector3(wx, total_h, dz), mat_use, true)
		var curb_base := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(wx + 0.28, 0.14, dz + 0.28)
		curb_base.mesh = cbm
		curb_base.position = Vector3(xz.x, 0.02, xz.y)
		curb_base.material_override = _curb_mat
		add_child(curb_base)

	# Stage 2 ([Shift] Crouch): Full-Width 64m Parisian Wooden Fence with a BROKEN CRAWL HOLE in the center!
	_add_solid_block(Vector3(0.0, 2.88, -45.0), Vector3(64.0, 3.40, 7.0), _fence_mat, true)
	_add_solid_block(Vector3(-17.0, 1.10, -45.0), Vector3(30.2, 3.6, 7.2), _fence_mat, true)
	_add_solid_block(Vector3(17.0, 1.10, -45.0), Vector3(30.2, 3.6, 7.2), _fence_mat, true)
	# Vertical wooden fence posts + splintered broken planks framing the crawl hole (Z = -41.45 & -48.55)
	for fz in [-41.45, -48.55]:
		for fx in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
			var post := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(0.24, 4.7, 0.24)
			post.mesh = pbm
			post.position = Vector3(fx, 2.30, fz)
			post.material_override = _fence_mat
			add_child(post)
		# Splintered broken boards jutting slightly around the top corners of the broken fence hole
		for bspec in [
			[Vector3(-1.55, 1.24, fz), Vector3(0.22, 0.52, 0.08), Vector3(0.0, 0.0, 16.0)],
			[Vector3(1.52, 1.22, fz), Vector3(0.20, 0.48, 0.08), Vector3(0.0, 0.0, -14.0)],
			[Vector3(-0.75, 1.28, fz), Vector3(0.24, 0.34, 0.08), Vector3(0.0, 0.0, 8.0)],
			[Vector3(0.85, 1.26, fz), Vector3(0.22, 0.38, 0.08), Vector3(0.0, 0.0, -10.0)],
		]:
			var spl := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = bspec[1] as Vector3
			spl.mesh = sbm
			spl.position = bspec[0] as Vector3
			spl.rotation_degrees = bspec[2] as Vector3
			spl.material_override = _fence_mat
			add_child(spl)

	# Childlike wax-crayon drawing of two stick-figures holding hands pinned inside the crouch tunnel!
	var crayon_tex := _load_tex_safe("res://assets/textures/prologue_crayon_holding_hands.png")
	if crayon_tex:
		var cmat := StandardMaterial3D.new()
		cmat.albedo_texture = crayon_tex
		cmat.roughness = 0.92
		cmat.emission_enabled = true
		cmat.emission_texture = crayon_tex
		cmat.emission_energy_multiplier = 0.35
		var paper := MeshInstance3D.new()
		var pq := QuadMesh.new()
		pq.size = Vector2(0.96, 0.64)
		paper.mesh = pq
		paper.position = Vector3(1.86, 0.66, -45.0)
		paper.rotation_degrees = Vector3(0.0, -90.0, -3.5)
		paper.material_override = cmat
		add_child(paper)
		var clight := OmniLight3D.new()
		clight.position = Vector3(1.25, 0.78, -45.0)
		clight.light_color = Color(1.0, 0.90, 0.68)
		clight.light_energy = 0.95
		clight.omni_range = 3.4
		add_child(clight)

	# Stage 4-5 ([E] Push Crate): Tall 64m Parisian Fence Wall (Z = -74.0, Y = 2.00m) + Upper Rain-Wet Road!
	_add_solid_block(Vector3(0.0, 0.75, -101.0), Vector3(160.0, 2.5, 54.0), _fence_mat)
	# Fence posts & top horizontal rail along the Z = -74.0 fence face
	for rx in [-10.5, -7.0, -3.5, 0.0, 3.5, 7.0, 10.5]:
		var fpost := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(0.22, 2.12, 0.22)
		fpost.mesh = rbm
		fpost.position = Vector3(rx, 1.04, -73.94)
		fpost.material_override = _fence_mat
		add_child(fpost)
	var top_rail := MeshInstance3D.new()
	var trm := BoxMesh.new()
	trm.size = Vector3(26.0, 0.14, 0.18)
	top_rail.mesh = trm
	top_rail.position = Vector3(0.0, 1.94, -73.94)
	top_rail.material_override = _fence_mat
	add_child(top_rail)

	# Upper Asphalt Road surface (Y = 2.005)
	var upper_water := MeshInstance3D.new()
	var uwm := BoxMesh.new()
	uwm.size = Vector3(160.0, 0.02, 54.0)
	upper_water.mesh = uwm
	upper_water.position = Vector3(0.0, 2.005, -101.0)
	upper_water.material_override = _road_mat
	add_child(upper_water)
	_glitch_swap_meshes.append({"mesh": upper_water, "normal": _road_mat})

	# Stage 4: Vintage Wooden Crate ([E]-only 1.35m pushes against the Fence!)
	_push_box = StaticBody3D.new()
	_push_box.name = "PrologueParisWoodenCrate"
	_push_box.collision_layer = 1
	_push_box.collision_mask = 0
	_push_box.position = Vector3(0.0, 0.55, -65.5)
	add_child(_push_box)

	var bmesh := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(1.22, 1.10, 1.22)
	bmesh.mesh = bbm
	bmesh.material_override = _crate_mat
	_push_box.add_child(bmesh)
	_glitch_swap_meshes.append({"mesh": bmesh, "normal": _crate_mat})

	var bcol := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(1.22, 1.10, 1.22)
	bcol.shape = bbs
	_push_box.add_child(bcol)

	_build_opening_forest()
	_build_limbo_trees()
	_build_reality_street_overlay(iron_mat, lamp_glow)


func _build_opening_forest() -> void:
	## 360-degree Stylized Low-Poly Midnight Cartoon-Noir Forest surrounding the player at start!
	## Uses faceted low-poly pines, oaks, mossy boulders & bushes wrapped in Act 0's 0.015 black ink outline.
	_opening_forest_root = Node3D.new()
	_opening_forest_root.name = "OpeningMidnightForest"
	_opening_forest_root.visible = true
	add_child(_opening_forest_root)

	var mat_pine_a := _make_dark_mat(Color(0.09, 0.19, 0.13), 0.86, 0.0)
	mat_pine_a.next_pass = _outline_pass
	var mat_pine_b := _make_dark_mat(Color(0.06, 0.14, 0.10), 0.88, 0.0)
	mat_pine_b.next_pass = _outline_pass
	var mat_oak := _make_dark_mat(Color(0.12, 0.21, 0.12), 0.85, 0.0)
	mat_oak.next_pass = _outline_pass
	var mat_rock := _make_dark_mat(Color(0.22, 0.23, 0.25), 0.90, 0.02)
	mat_rock.next_pass = _outline_pass
	var mat_bush := _make_dark_mat(Color(0.08, 0.17, 0.11), 0.88, 0.0)
	mat_bush.next_pass = _outline_pass

	# Soft moonbeam lights illuminating the midnight forest clearing (auto-hidden when forest vanishes into Limbo!)
	for ml_pos in [Vector3(0.0, 6.8, -2.5), Vector3(0.0, 6.2, 7.5)]:
		var mlight := OmniLight3D.new()
		mlight.position = ml_pos
		mlight.light_color = Color(0.74, 0.82, 0.98)
		mlight.light_energy = 2.6
		mlight.omni_range = 26.0
		mlight.omni_attenuation = 1.15
		_opening_forest_root.add_child(mlight)

	# Dense 360-degree ring of 68 low-poly trees completely enclosing (0, 0, 0) inside the midnight fog (optimized draw calls!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9042
	for ti in 68:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(3.8, 10.5) if ti < 34 else rng.randf_range(10.0, 22.0)
		var tx := cos(ang) * rad
		var tz := sin(ang) * rad - 4.0
		# Keep the immediate clearing path directly in front of the player open for the Light Orb!
		if absf(tx) < 3.0 and tz > -14.0 and tz < 3.2:
			tx = (3.3 + rng.randf_range(0.2, 2.4)) * (1.0 if tx >= 0.0 else -1.0)
		var sc := rng.randf_range(0.85, 1.55)
		var tree := Node3D.new()
		tree.position = Vector3(tx, 0.0, tz)
		tree.rotation.y = rng.randf_range(0.0, TAU)
		tree.scale = Vector3.ONE * sc
		_opening_forest_root.add_child(tree)

		var trunk := MeshInstance3D.new()
		var tcm := CylinderMesh.new()
		tcm.top_radius = 0.16
		tcm.bottom_radius = 0.28
		tcm.height = 2.6
		tcm.radial_segments = 6
		trunk.mesh = tcm
		trunk.position = Vector3(0.0, 1.3, 0.0)
		trunk.material_override = _fence_mat
		tree.add_child(trunk)

		if rng.randf() < 0.72:
			# Multi-tier low-poly pine tree (3 stacked 6-sided cones!)
			var pmat := mat_pine_a if rng.randf() < 0.5 else mat_pine_b
			for tier in [
				[2.3, 1.65, 2.5],
				[3.7, 1.30, 2.2],
				[5.0, 0.90, 1.9],
			]:
				var cone := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.03
				cm.bottom_radius = float(tier[1])
				cm.height = float(tier[2])
				cm.radial_segments = 6
				cone.mesh = cm
				cone.position = Vector3(0.0, float(tier[0]), 0.0)
				cone.rotation.y = rng.randf_range(0.0, 0.6)
				cone.material_override = pmat
				tree.add_child(cone)
		else:
			# Stylized low-poly oak cluster (3 faceted spheres)
			for cl in [
				[Vector3(0.0, 3.4, 0.0), 1.35],
				[Vector3(-0.75, 2.9, 0.4), 0.95],
				[Vector3(0.75, 3.0, -0.35), 1.00],
			]:
				var fol := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = float(cl[1])
				sm.height = float(cl[1]) * 1.7
				sm.radial_segments = 7
				sm.rings = 4
				fol.mesh = sm
				fol.position = cl[0] as Vector3
				fol.material_override = mat_oak
				tree.add_child(fol)

	# Low-poly mossy boulders & forest bushes framing the clearing (28 props — optimized draw calls!)
	for _j in 28:
		var bang := rng.randf_range(0.0, TAU)
		var brad := rng.randf_range(3.4, 16.5)
		var bx := cos(bang) * brad
		var bz := sin(bang) * brad - 2.0
		if absf(bx) < 2.2 and bz > -7.0 and bz < 2.4:
			continue
		var prop := MeshInstance3D.new()
		var psm := SphereMesh.new()
		var pr := rng.randf_range(0.35, 0.85)
		psm.radius = pr
		psm.height = pr * rng.randf_range(1.1, 1.6)
		psm.radial_segments = 6
		psm.rings = 3
		prop.mesh = psm
		prop.position = Vector3(bx, pr * 0.42, bz)
		prop.scale = Vector3(rng.randf_range(0.9, 1.4), rng.randf_range(0.7, 1.1), rng.randf_range(0.9, 1.4))
		prop.rotation.y = rng.randf_range(0.0, TAU)
		prop.material_override = mat_rock if rng.randf() < 0.45 else mat_bush
		_opening_forest_root.add_child(prop)


func _build_limbo_trees() -> void:
	## Residual Midnight Forest trees scattered along both sides of the Limbo corridor (Z: -12..-96).
	## Each time a Surreal Monochrome glitch fires, another batch of trees permanently vanishes!
	_limbo_trees_root = Node3D.new()
	_limbo_trees_root.name = "LimboResidualTrees"
	_limbo_trees_root.visible = false
	add_child(_limbo_trees_root)
	_limbo_trees.clear()

	var mat_pine_a := _make_dark_mat(Color(0.08, 0.17, 0.12), 0.88, 0.0)
	mat_pine_a.next_pass = _outline_pass
	var mat_pine_b := _make_dark_mat(Color(0.05, 0.12, 0.09), 0.90, 0.0)
	mat_pine_b.next_pass = _outline_pass
	var mat_oak := _make_dark_mat(Color(0.11, 0.19, 0.11), 0.86, 0.0)
	mat_oak.next_pass = _outline_pass

	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	for i in 42:
		var side := -1.0 if (i % 2 == 0) else 1.0
		var tz := lerpf(-12.0, -96.0, float(i) / 41.0) + rng.randf_range(-2.2, 2.2)
		# Keep well clear of the central Limbo path, chasm, fence & wooden crate!
		var tx := side * rng.randf_range(5.6, 17.5)
		var base_y := 2.0 if tz <= -74.0 else 0.0
		var sc := rng.randf_range(0.85, 1.48)

		var tree := Node3D.new()
		tree.position = Vector3(tx, base_y, tz)
		tree.rotation.y = rng.randf_range(0.0, TAU)
		tree.scale = Vector3.ONE * sc
		_limbo_trees_root.add_child(tree)
		_limbo_trees.append(tree)

		var trunk := MeshInstance3D.new()
		var tcm := CylinderMesh.new()
		tcm.top_radius = 0.16
		tcm.bottom_radius = 0.28
		tcm.height = 2.6
		tcm.radial_segments = 6
		trunk.mesh = tcm
		trunk.position = Vector3(0.0, 1.3, 0.0)
		trunk.material_override = _fence_mat
		tree.add_child(trunk)
		_glitch_swap_meshes.append({"mesh": trunk, "normal": _fence_mat})

		if rng.randf() < 0.72:
			var pmat := mat_pine_a if rng.randf() < 0.5 else mat_pine_b
			for tier in [
				[2.3, 1.65, 2.5],
				[3.7, 1.30, 2.2],
				[5.0, 0.90, 1.9],
			]:
				var cone := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.03
				cm.bottom_radius = float(tier[1])
				cm.height = float(tier[2])
				cm.radial_segments = 6
				cone.mesh = cm
				cone.position = Vector3(0.0, float(tier[0]), 0.0)
				cone.rotation.y = rng.randf_range(0.0, 0.6)
				cone.material_override = pmat
				tree.add_child(cone)
				_glitch_swap_meshes.append({"mesh": cone, "normal": pmat})
		else:
			for cl in [
				[Vector3(0.0, 3.4, 0.0), 1.35],
				[Vector3(-0.75, 2.9, 0.4), 0.95],
				[Vector3(0.75, 3.0, -0.35), 1.00],
			]:
				var fol := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = float(cl[1])
				sm.height = float(cl[1]) * 1.7
				sm.radial_segments = 7
				sm.rings = 4
				fol.mesh = sm
				fol.position = cl[0] as Vector3
				fol.material_override = mat_oak
				tree.add_child(fol)
				_glitch_swap_meshes.append({"mesh": fol, "normal": mat_oak})

	# Deterministic Fisher-Yates shuffle so trees disappear organically across the horizon!
	for i in range(_limbo_trees.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := _limbo_trees[i]
		_limbo_trees[i] = _limbo_trees[j]
		_limbo_trees[j] = tmp


func _vanish_limbo_trees_on_glitch() -> void:
	if _limbo_trees.is_empty():
		return
	_limbo_glitch_count += 1
	var prog := clampf(-_player.position.z / 96.0, 0.0, 1.0) if _player else 0.0
	var ratio := clampf(prog * 0.88 + float(_limbo_glitch_count) * 0.09, 0.0, 0.98)
	var target_vanished := mini(
		_limbo_trees.size(),
		maxi(_limbo_trees_vanished + randi_range(4, 7), int(round(float(_limbo_trees.size()) * ratio)))
	)
	for i in range(_limbo_trees_vanished, target_vanished):
		var t := _limbo_trees[i]
		if is_instance_valid(t):
			t.visible = false
	_limbo_trees_vanished = target_vanished


func _build_reality_street_overlay(iron_mat: Material, lamp_glow: Material) -> void:
	## Pre-built Act 0 Midnight Parisian Street & Zebra Crosswalk (hidden until the Reality Snap-Glitch!).
	_reality_street_root = Node3D.new()
	_reality_street_root.name = "RealityParisianStreet"
	_reality_street_root.visible = false
	add_child(_reality_street_root)

	var mat_stripe := _make_dark_mat(Color(0.84, 0.82, 0.72), 0.68, 0.0)
	var mat_brick := _make_act0_tex_mat("res://assets/textures/alley_brick_noir.png", Color(0.92, 0.93, 0.96), 0.88, 0.0, 0.52, true)
	var mat_win_glow := _make_dark_mat(Color(0.90, 0.78, 0.52), 0.25, 0.0)
	mat_win_glow.emission_enabled = true
	mat_win_glow.emission = Color(0.88, 0.74, 0.44)
	mat_win_glow.emission_energy_multiplier = 0.85
	var mat_win_dark := _make_dark_mat(Color(0.08, 0.09, 0.12), 0.20, 0.15)
	var mat_trash := _make_dark_mat(Color(0.32, 0.34, 0.37), 0.45, 0.72)
	mat_trash.next_pass = _outline_pass

	# 1. White Zebra Crosswalk right beneath the player's feet (Z: -109.5..-104.5, X: -2.2..+2.2)
	for cz in [-109.0, -108.0, -107.0, -106.0, -105.0]:
		var zb := MeshInstance3D.new()
		var zbm := BoxMesh.new()
		zbm.size = Vector3(3.4, 0.018, 0.46)
		zb.mesh = zbm
		zb.position = Vector3(0.0, 2.025, cz)
		zb.material_override = mat_stripe
		_reality_street_root.add_child(zb)

	# 2. Dashed white avenue center-line running East-West (X: -52..+62) right down the car's lane!
	for ix in range(-52, 64, 5):
		if absf(float(ix)) < 3.5:
			continue
		var dash := MeshInstance3D.new()
		var dbm := BoxMesh.new()
		dbm.size = Vector3(2.4, 0.018, 0.18)
		dash.mesh = dbm
		dash.position = Vector3(float(ix), 2.025, -107.0)
		dash.material_override = mat_stripe
		_reality_street_root.add_child(dash)

	# 3. North & South Raised Sidewalk Curbs (Act 0 sidewalk_stone_grey.png) framing the 2-lane avenue
	for sz in [-112.4, -101.6]:
		var sw := MeshInstance3D.new()
		var swm := BoxMesh.new()
		swm.size = Vector3(120.0, 0.24, 3.8)
		sw.mesh = swm
		sw.position = Vector3(4.0, 2.12, sz)
		sw.material_override = _curb_mat
		_reality_street_root.add_child(sw)

	# 4a. Act 0-Style Parisian Brick Building Facades ("Nhà đối diện") along the North sidewalk (Z = -116.2)!
	for bx in range(-42, 60, 12):
		var bh := 7.2 + float((absi(bx) / 12) % 3) * 1.4
		var bldg := MeshInstance3D.new()
		var bbm_r := BoxMesh.new()
		bbm_r.size = Vector3(11.4, bh, 3.4)
		bldg.mesh = bbm_r
		bldg.position = Vector3(float(bx), 2.0 + bh * 0.5, -116.2)
		bldg.material_override = mat_brick
		_reality_street_root.add_child(bldg)
		for wx_off in [-3.2, 0.0, 3.2]:
			for wy in [4.2, 6.8]:
				var wframe := MeshInstance3D.new()
				var wfm := BoxMesh.new()
				wfm.size = Vector3(1.22, 1.38, 0.12)
				wframe.mesh = wfm
				wframe.position = Vector3(float(bx) + wx_off, wy, -114.48)
				wframe.material_override = _fence_mat
				_reality_street_root.add_child(wframe)
				var wpane := MeshInstance3D.new()
				var wpm := BoxMesh.new()
				wpm.size = Vector3(0.98, 1.14, 0.08)
				wpane.mesh = wpm
				wpane.position = Vector3(float(bx) + wx_off, wy, -114.42)
				wpane.material_override = mat_win_glow if ((absi(bx) + int(wy) + int(wx_off)) % 2 == 0) else mat_win_dark
				_reality_street_root.add_child(wpane)

	# 4b. South Row of Parisian Brick Buildings BEHIND the player (Z = -97.6, leaving a small alley gap at X = 0)!
	for bx in [-42, -30, -18, -8, 8, 18, 30, 42, 54]:
		var bw := 8.8 if absi(bx) == 8 else 11.4
		var bh := 7.0 + float((absi(bx) / 8) % 3) * 1.4
		var sbldg := MeshInstance3D.new()
		var sbbm := BoxMesh.new()
		sbbm.size = Vector3(bw, bh, 3.4)
		sbldg.mesh = sbbm
		sbldg.position = Vector3(float(bx), 2.0 + bh * 0.5, -97.6)
		sbldg.material_override = mat_brick
		_reality_street_root.add_child(sbldg)
		for wx_off in [-2.6, 2.6]:
			for wy in [4.2, 6.8]:
				var swf := MeshInstance3D.new()
				var swfm := BoxMesh.new()
				swfm.size = Vector3(1.22, 1.38, 0.12)
				swf.mesh = swfm
				swf.position = Vector3(float(bx) + wx_off, wy, -99.32)
				swf.material_override = _fence_mat
				_reality_street_root.add_child(swf)
				var swp := MeshInstance3D.new()
				var swpm := BoxMesh.new()
				swpm.size = Vector3(0.98, 1.14, 0.08)
				swp.mesh = swpm
				swp.position = Vector3(float(bx) + wx_off, wy, -99.38)
				swp.material_override = mat_win_glow if ((absi(bx) + int(wy) + int(wx_off)) % 2 == 1) else mat_win_dark
				_reality_street_root.add_child(swp)

	# 5. Act 0-Matched Parisian Streetlamps & Metal Trash Cans along North & South Curbs!
	for lx in [-18.0, -6.0, 6.0, 18.0, 32.0, 46.0]:
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.13
		pm.height = 4.6
		pole.mesh = pm
		pole.position = Vector3(lx, 4.42, -111.0)
		pole.material_override = iron_mat
		_reality_street_root.add_child(pole)
		var head := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.22
		hm.height = 0.38
		head.mesh = hm
		head.position = Vector3(lx, 6.84, -111.0)
		head.material_override = lamp_glow
		_reality_street_root.add_child(head)
		var sl := OmniLight3D.new()
		sl.position = Vector3(lx, 6.4, -110.2)
		sl.light_color = Color(1.0, 0.80, 0.44)
		sl.light_energy = 1.85
		sl.omni_range = 12.5
		_reality_street_root.add_child(sl)
		if absf(lx) < 25.0:
			var bin := MeshInstance3D.new()
			var bcm := CylinderMesh.new()
			bcm.top_radius = 0.26
			bcm.bottom_radius = 0.22
			bcm.height = 0.78
			bin.mesh = bcm
			bin.position = Vector3(lx + 1.1, 2.62, -111.0)
			bin.material_override = mat_trash
			_reality_street_root.add_child(bin)


func _set_surreal_glitch_state(enabled: bool) -> void:
	## Instantly flips the world into the stark Surreal Monochrome Liminal style (black void + crisp white 3D ink outlines + blinding white rift!).
	if _glitch_state_initialized and _limbo_glitch_active == enabled:
		return
	_glitch_state_initialized = true
	_limbo_glitch_active = enabled
	if _void_env:
		_void_env.environment = _env_void_limbo if enabled else _env_starry
	if _moon_light:
		_moon_light.visible = not enabled
	if _limbo_lamps_root:
		_limbo_lamps_root.visible = not enabled
	if _trench_props_root:
		_trench_props_root.visible = not enabled
	if _glitch_rift_visual:
		_glitch_rift_visual.visible = enabled
	if _outline_pass:
		_outline_pass.set_shader_parameter("outline_color", Color(0.86, 0.90, 0.96, 1.0) if enabled else Color(0.06, 0.04, 0.03, 1.0))
		_outline_pass.set_shader_parameter("outline_width", 0.022 if enabled else 0.015)
	for entry: Dictionary in _glitch_swap_meshes:
		var mi := entry["mesh"] as MeshInstance3D
		if is_instance_valid(mi) and (not enabled or mi.is_visible_in_tree()):
			mi.material_override = _void_black_mat if enabled else (entry["normal"] as Material)


func _build_player() -> void:
	_player = CharacterBody3D.new()
	_player.name = "PrologueHumanPlayer"
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.position = Vector3(0.0, 0.12, 0.0)
	add_child(_player)

	_player_col = CollisionShape3D.new()
	_player_capsule = CapsuleShape3D.new()
	_player_capsule.radius = 0.34
	_player_capsule.height = 1.72
	_player_col.shape = _player_capsule
	_player_col.position = Vector3(0.0, 0.86, 0.0)
	_player.add_child(_player_col)

	# Decoupled top_level Camera3D synced in _process() to _player.get_global_transform_interpolated() -> zero 60Hz stutter!
	_fp_cam = Camera3D.new()
	_fp_cam.name = "PrologueFirstPersonCam"
	_fp_cam.top_level = true
	_fp_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fp_cam.fov = _base_fov
	add_child(_fp_cam)
	_fp_cam.global_position = _player.global_position + Vector3(0.0, STAND_EYE_Y, 0.0)


func _build_light_orb() -> void:
	_wisp_root = Node3D.new()
	_wisp_root.name = "PrologueLightOrb"
	_wisp_root.position = Vector3(0.0, 1.45, -3.5)
	_wisp_root.visible = false
	add_child(_wisp_root)

	_wisp_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	sm.radial_segments = 18
	sm.rings = 12
	_wisp_mesh.mesh = sm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(1.0, 0.98, 0.88)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.92, 0.62)
	wmat.emission_energy_multiplier = 3.8
	wmat.roughness = 0.10
	wmat.disable_fog = true
	_wisp_mesh.material_override = wmat
	_wisp_root.add_child(_wisp_mesh)

	_wisp_light = OmniLight3D.new()
	_wisp_light.light_color = Color(1.0, 0.92, 0.66)
	_wisp_light.light_energy = 4.2
	_wisp_light.omni_range = 14.5
	_wisp_light.omni_attenuation = 1.15
	# Disable 6-face dynamic Omni cubemap shadows on moving orb to prevent heavy GPU frame drops!
	_wisp_light.shadow_enabled = false
	_wisp_light.light_volumetric_fog_energy = 2.2
	_wisp_root.add_child(_wisp_light)


func _build_ambient_fireflies() -> void:
	# Batched MultiMeshInstance3D dust motes & orb trails (2 draw calls total instead of 400+ MeshInstance3Ds!)
	_fly_sphere_mesh = SphereMesh.new()
	_fly_sphere_mesh.radius = 0.018
	_fly_sphere_mesh.height = 0.036
	_fly_sphere_mesh.radial_segments = 6
	_fly_sphere_mesh.rings = 4

	var amb_mat := StandardMaterial3D.new()
	amb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amb_mat.vertex_color_use_as_albedo = true
	amb_mat.albedo_color = Color(1.0, 0.90, 0.66, 1.0)
	amb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amb_mat.disable_fog = true
	_fly_sphere_mesh.material = amb_mat

	_ambient_mm = MultiMesh.new()
	_ambient_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ambient_mm.use_colors = true
	_ambient_mm.mesh = _fly_sphere_mesh
	_ambient_mm.instance_count = 160
	_ambient_mm.visible_instance_count = 0

	_ambient_mm_inst = MultiMeshInstance3D.new()
	_ambient_mm_inst.name = "AmbientFirefliesMultiMesh"
	_ambient_mm_inst.multimesh = _ambient_mm
	_ambient_mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ambient_mm_inst)

	_ambient_flies.clear()
	for _i in 160:
		var zp := randf_range(-122.0, 6.0)
		if zp < -53.2 and zp > -57.6:
			zp -= 6.0
		var base_p := Vector3(randf_range(-10.5, 10.5), randf_range(0.35, 5.2), zp)
		_ambient_flies.append({
			"base": base_p,
			"scale": randf_range(0.65, 1.35),
			"phase": randf() * TAU,
			"freq": randf_range(0.55, 1.35),
			"spawn_delay": randf_range(0.35, 2.20),
		})

	_trail_sphere_mesh = SphereMesh.new()
	_trail_sphere_mesh.radius = 0.016
	_trail_sphere_mesh.height = 0.032
	_trail_sphere_mesh.radial_segments = 6
	_trail_sphere_mesh.rings = 4

	var tr_mat := StandardMaterial3D.new()
	tr_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tr_mat.vertex_color_use_as_albedo = true
	tr_mat.albedo_color = Color(1.0, 0.94, 0.62, 1.0)
	tr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tr_mat.disable_fog = true
	_trail_sphere_mesh.material = tr_mat

	_trail_mm = MultiMesh.new()
	_trail_mm.transform_format = MultiMesh.TRANSFORM_3D
	_trail_mm.use_colors = true
	_trail_mm.mesh = _trail_sphere_mesh
	_trail_mm.instance_count = MAX_TRAIL_FLIES
	_trail_mm.visible_instance_count = 0

	_trail_mm_inst = MultiMeshInstance3D.new()
	_trail_mm_inst.name = "WispTrailMultiMesh"
	_trail_mm_inst.multimesh = _trail_mm
	_trail_mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_mm_inst)


func _spawn_water_ripple(_local_xz: Vector3, _water_y: float = 0.0, _max_radius: float = 2.0, _strength: float = 0.95) -> void:
	pass


func _update_ripples(_delta: float) -> void:
	pass


func _spawn_wisp_trail_firefly(origin: Vector3) -> void:
	if _trail_flies.size() >= MAX_TRAIL_FLIES or _trail_mm == null:
		return
	var pos := origin + Vector3(randf_range(-0.055, 0.055), randf_range(-0.055, 0.055), randf_range(-0.055, 0.055))
	var sc := randf_range(0.55, 0.95)
	_trail_flies.append({
		"pos": pos,
		"base_scale": sc,
		"vel": Vector3(randf_range(-0.045, 0.045), randf_range(0.02, 0.09), randf_range(-0.045, 0.045)),
		"t": 0.0,
		"dur": randf_range(1.15, 1.85),
	})


func _build_kinematic_sedan() -> void:
	## Detailed Noir Parisian Sedan with REAL shadowed SpotLight3D volumetric headlights
	## (ZERO fake plastic cone meshes!). Automatically loads res://assets/models/car_sedan.glb if present.
	_car_root = Node3D.new()
	_car_root.name = "PrologueKinematicSedan"
	_car_root.scale = Vector3.ONE * 1.92
	_car_root.visible = false
	add_child(_car_root)
	_car_wheels.clear()

	var car_glb_path := "res://assets/models/car_sedan.glb"
	if ResourceLoader.exists(car_glb_path):
		var scn := ResourceLoader.load(car_glb_path) as PackedScene
		if scn:
			var inst := scn.instantiate() as Node3D
			if inst:
				inst.scale = Vector3.ONE * 1.45
				inst.rotation_degrees = Vector3(0.0, -90.0, 0.0)
				_car_root.add_child(inst)
	else:
		var mat_chassis := _make_dark_mat(Color(0.06, 0.065, 0.085), 0.28, 0.45)
		mat_chassis.next_pass = _outline_pass
		var mat_glass := _make_dark_mat(Color(0.02, 0.025, 0.04), 0.08, 0.80)
		mat_glass.next_pass = _outline_pass
		var mat_chrome := _make_dark_mat(Color(0.72, 0.75, 0.80), 0.16, 0.92)
		mat_chrome.next_pass = _outline_pass
		var mat_tire := _make_dark_mat(Color(0.02, 0.02, 0.025), 0.92, 0.0)
		mat_tire.next_pass = _outline_pass

		for part in [
			[Vector3(0.0, 0.58, 0.0), Vector3(4.5, 0.62, 1.92), mat_chassis],
			[Vector3(0.35, 1.15, 0.0), Vector3(2.25, 0.58, 1.66), mat_chassis],
			[Vector3(-0.78, 1.12, 0.0), Vector3(0.14, 0.52, 1.54), mat_glass],
			[Vector3(-2.28, 0.42, 0.0), Vector3(0.16, 0.22, 1.98), mat_chrome],
			[Vector3(-2.26, 0.68, 0.0), Vector3(0.08, 0.28, 0.92), mat_chrome],
			[Vector3(2.28, 0.42, 0.0), Vector3(0.14, 0.20, 1.94), mat_chrome],
		]:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[1] as Vector3
			m.mesh = bm
			m.position = part[0] as Vector3
			m.material_override = part[2] as Material
			_car_root.add_child(m)

		for wx in [-1.38, 1.38]:
			for wz in [-0.96, 0.96]:
				var w_pivot := Node3D.new()
				w_pivot.position = Vector3(wx, 0.36, wz)
				_car_root.add_child(w_pivot)
				var tire := MeshInstance3D.new()
				var tcyl := CylinderMesh.new()
				tcyl.top_radius = 0.36
				tcyl.bottom_radius = 0.36
				tcyl.height = 0.24
				tcyl.radial_segments = 16
				tire.mesh = tcyl
				tire.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				tire.material_override = mat_tire
				w_pivot.add_child(tire)
				var rim := MeshInstance3D.new()
				var rcyl := CylinderMesh.new()
				rcyl.top_radius = 0.20
				rcyl.bottom_radius = 0.20
				rcyl.height = 0.26
				rcyl.radial_segments = 10
				rim.mesh = rcyl
				rim.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				rim.material_override = mat_chrome
				w_pivot.add_child(rim)
				_car_wheels.append(w_pivot)

	# Sleek recessed rectangular headlamp lenses + REAL shadowed volumetric SpotLight3D beams!
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.98, 0.92)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.96, 0.86)
	hmat.emission_energy_multiplier = 8.5

	for hz in [-0.66, 0.66]:
		var lens := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.06, 0.16, 0.34)
		lens.mesh = lbm
		lens.position = Vector3(-2.26, 0.70, hz)
		lens.material_override = hmat
		_car_root.add_child(lens)

		var beam := SpotLight3D.new()
		beam.position = Vector3(-2.34, 0.72, hz)
		beam.rotation_degrees = Vector3(-2.5, 90.0, 0.0)
		beam.light_color = Color(1.0, 0.97, 0.88)
		beam.light_energy = 34.0
		beam.light_volumetric_fog_energy = 5.5
		beam.spot_range = 76.0
		beam.spot_angle = 36.0
		beam.spot_attenuation = 1.15
		beam.shadow_enabled = true
		_car_root.add_child(beam)


func _build_minimalist_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "PrologueMinimalUI"
	_ui_layer.layer = 16
	_ui_layer.visible = false
	add_child(_ui_layer)

	# 1. Full-screen Void Static overlay (ramps up when straying from the Light!)
	_static_rect = ColorRect.new()
	_static_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_static_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_void_static_mat = ShaderMaterial.new()
	_void_static_mat.shader = STATIC_SHADER
	_void_static_mat.set_shader_parameter("intensity", 0.0)
	_static_rect.material = _void_static_mat
	_ui_layer.add_child(_static_rect)

	# 2. Bold uppercase surreal typography: "ĐI THEO ÁNH SÁNG" / "FOLLOW THE LIGHT"
	_follow_light_lbl = Label.new()
	_follow_light_lbl.text = _tr_pair("ĐI THEO ÁNH SÁNG", "FOLLOW THE LIGHT")
	_follow_light_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_follow_light_lbl.offset_left = -360.0
	_follow_light_lbl.offset_right = 360.0
	_follow_light_lbl.offset_top = -38.0
	_follow_light_lbl.offset_bottom = 38.0
	_follow_light_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_follow_light_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if ResourceLoader.exists("res://assets/fonts/Anton-Regular.ttf"):
		var anton := load("res://assets/fonts/Anton-Regular.ttf") as Font
		if anton:
			_follow_light_lbl.add_theme_font_override("font", anton)
	_follow_light_lbl.add_theme_font_size_override("font_size", 42)
	_follow_light_lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94, 0.98))
	_follow_light_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_follow_light_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_follow_light_lbl.add_theme_constant_override("shadow_offset_y", 3)
	_follow_light_lbl.modulate.a = 0.0
	_ui_layer.add_child(_follow_light_lbl)

	# 3. Minimalist pulsing key prompt at bottom-center (NO frame, NO narrator!)
	_prompt_lbl = Label.new()
	_prompt_lbl.text = ""
	_prompt_lbl.anchor_left = 0.5
	_prompt_lbl.anchor_right = 0.5
	_prompt_lbl.anchor_top = 1.0
	_prompt_lbl.anchor_bottom = 1.0
	_prompt_lbl.offset_left = -260.0
	_prompt_lbl.offset_right = 260.0
	_prompt_lbl.offset_top = -92.0
	_prompt_lbl.offset_bottom = -54.0
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 18)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.92, 0.93, 0.95, 0.88))
	_prompt_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_prompt_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_prompt_lbl.modulate.a = 0.0
	_ui_layer.add_child(_prompt_lbl)

	# 4. Headlight blinding flash & pitch-black curtain
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.98, 0.92, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_flash_rect)

	_black_curtain = ColorRect.new()
	_black_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black_curtain.color = Color(0.0, 0.0, 0.0, 0.0)
	_black_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black_curtain.visible = false
	_ui_layer.add_child(_black_curtain)

	# Subtle Skip Hint top-right — pixel-matched to Act0IntroSequence!
	_skip_lbl = Label.new()
	_skip_lbl.text = _tr_pair("[Enter] Bỏ qua", "[Enter] Skip")
	_skip_lbl.anchor_left = 1.0
	_skip_lbl.anchor_right = 1.0
	_skip_lbl.anchor_top = 0.0
	_skip_lbl.anchor_bottom = 0.0
	_skip_lbl.offset_left = -165.0
	_skip_lbl.offset_right = -18.0
	_skip_lbl.offset_top = 18.0
	_skip_lbl.offset_bottom = 44.0
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.add_theme_font_size_override("font_size", 14)
	_skip_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 0.65))
	_ui_layer.add_child(_skip_lbl)


func _try_push_box_short_step() -> void:
	if _push_box == null or _push_box_sliding or _player == null or _push_box.position.z <= -73.30:
		return
	var dx := absf(_player.position.x - _push_box.position.x)
	var dz := _player.position.z - _push_box.position.z
	if dx <= 1.30 and dz >= 0.40 and dz <= 2.15 and _player.position.y < 0.75:
		_push_box_sliding = true
		var next_z := maxf(_push_box.position.z - 1.35, -73.32)
		if DisplayServer.get_name() != "headless" and _crate_push_player and _crate_push_player.stream != null:
			_crate_push_player.pitch_scale = randf_range(0.92, 1.04)
			_crate_push_player.play()
		_spawn_water_ripple(_push_box.position, 0.0, 2.5, 1.25)
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_push_box, "position:z", next_z, 0.30)
		tw.tween_callback(func():
			_push_box_sliding = false
			if _push_box:
				_spawn_water_ripple(_push_box.position, 0.0, 2.2, 0.95)
		)


func _unhandled_input(event: InputEvent) -> void:
	if not _active or _finished:
		return
	var vp := get_viewport()
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER or k.physical_keycode == KEY_F8:
				if vp:
					vp.set_input_as_handled()
				_finish_prologue_and_enter_act0()
				return
			var pressed_interact: bool = (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (not InputMap.has_action("interact") and k.physical_keycode == KEY_E)
			if _phase == Phase.PLAYING_TUTORIAL and pressed_interact:
				if vp:
					vp.set_input_as_handled()
				_try_push_box_short_step()
				return
		# Swallow all non-Escape keys so ZERO input leaks to Act 0 / Kitchen / Debug keys!
		if k.physical_keycode != KEY_ESCAPE:
			if vp:
				vp.set_input_as_handled()
		return
	if _phase == Phase.PLAYING_TUTORIAL or _phase == Phase.ZIGZAG_SHOW:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var mm := event as InputEventMouseMotion
			_yaw = wrapf(_yaw - mm.relative.x * _mouse_sensitivity, -PI, PI)
			_pitch = clampf(_pitch - mm.relative.y * _mouse_sensitivity, deg_to_rad(-65.0), deg_to_rad(65.0))
			if vp:
				vp.set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			if vp:
				vp.set_input_as_handled()


func _set_wisp_target(new_target: Vector3, speed: float = 8.5, beep_pitch: float = 1.0) -> void:
	_wisp_path_queue.clear()
	_wisp_target = new_target
	_wisp_speed = speed
	_play_wisp_beep(beep_pitch)


func _set_wisp_zigzag_path(pts: Array[Vector3], speed: float = 9.5, start_pitch: float = 1.04) -> void:
	if pts.is_empty():
		return
	_wisp_target = pts[0]
	_wisp_path_queue.clear()
	for i in range(1, pts.size()):
		_wisp_path_queue.append(pts[i])
	_wisp_speed = speed
	_play_wisp_beep(start_pitch)


func _update_fireflies(delta: float) -> void:
	_wisp_bob_t += delta
	_prologue_elapsed += delta
	var hide_flies := (_phase == Phase.BLACKOUT_END)

	if _ambient_mm != null:
		if hide_flies:
			_ambient_mm.visible_instance_count = 0
		else:
			var vis_idx := 0
			for f: Dictionary in _ambient_flies:
				var delay := float(f.get("spawn_delay", 0.0))
				if _prologue_elapsed < delay:
					continue
				var fade_in := clampf((_prologue_elapsed - delay) / 1.1, 0.0, 1.0)
				var bp: Vector3 = f["base"]
				var ph: float = float(f["phase"])
				var fr: float = float(f["freq"])
				var sc: float = float(f["scale"])
				var rise := fmod(_wisp_bob_t * 0.14 + ph, 3.2) * 0.35
				var pos := bp + Vector3(
					sin(_wisp_bob_t * fr + ph) * 0.24,
					rise + cos(_wisp_bob_t * fr * 0.7 + ph) * 0.16,
					sin(_wisp_bob_t * fr * 0.5 + ph * 1.3) * 0.22 - 0.18 * sin(_wisp_bob_t * 0.3 + ph)
				)
				var a := fade_in * (0.32 + 0.45 * (0.5 + 0.5 * sin(_wisp_bob_t * (fr * 2.0) + ph)))
				_ambient_mm.set_instance_transform(vis_idx, Transform3D(Basis.from_scale(Vector3.ONE * sc), pos))
				_ambient_mm.set_instance_color(vis_idx, Color(1.0, 0.90, 0.66, a))
				vis_idx += 1
			_ambient_mm.visible_instance_count = vis_idx

	if _trail_mm != null:
		for i in range(_trail_flies.size() - 1, -1, -1):
			var tf: Dictionary = _trail_flies[i]
			tf["t"] = float(tf["t"]) + delta
			var u := clampf(float(tf["t"]) / float(tf["dur"]), 0.0, 1.0)
			if u >= 1.0:
				_trail_flies.remove_at(i)
			else:
				tf["pos"] = (tf["pos"] as Vector3) + (tf["vel"] as Vector3) * delta
		if hide_flies:
			_trail_mm.visible_instance_count = 0
		else:
			var t_count := mini(_trail_flies.size(), MAX_TRAIL_FLIES)
			for i in t_count:
				var tf: Dictionary = _trail_flies[i]
				var u := clampf(float(tf["t"]) / float(tf["dur"]), 0.0, 1.0)
				var bs := float(tf.get("base_scale", 0.75))
				var sc := lerpf(bs, 0.10, u)
				_trail_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * sc), tf["pos"] as Vector3))
				_trail_mm.set_instance_color(i, Color(1.0, 0.94, 0.62, 0.88 * (1.0 - u)))
			_trail_mm.visible_instance_count = t_count


func _update_wisp(delta: float) -> void:
	if _wisp_root == null or not _wisp_root.visible:
		return
	var cur := _wisp_root.position
	var to_t := _wisp_target - cur
	var dist := to_t.length()
	if dist > 0.04:
		var step := minf(_wisp_speed * delta, dist)
		var dir := to_t / dist
		_wisp_root.position = cur + dir * step
		var vel := dir * (step / maxf(delta, 0.001))
		if _wisp_mesh:
			var speed_ratio := clampf(vel.length() / 7.0, 0.0, 1.0)
			var target_scale := Vector3(
				lerpf(1.0, 0.64, speed_ratio),
				lerpf(1.0, 0.64, speed_ratio),
				lerpf(1.0, 1.62, speed_ratio)
			)
			_wisp_mesh.scale = _wisp_mesh.scale.lerp(target_scale, minf(delta * 14.0, 1.0))
			if dir.length_squared() > 0.001 and absf(dir.dot(Vector3.UP)) < 0.98:
				_wisp_mesh.look_at(_wisp_root.global_position + dir, Vector3.UP)
		_wisp_trail_timer -= delta
		if _wisp_trail_timer <= 0.0:
			_wisp_trail_timer = 0.022
			for _k in 2:
				_spawn_wisp_trail_firefly(_wisp_root.position)
	else:
		if not _wisp_path_queue.is_empty():
			_wisp_target = _wisp_path_queue.pop_front()
			_play_wisp_beep(randf_range(1.02, 1.24))
			return
		_wisp_root.position.y = _wisp_target.y + sin(_wisp_bob_t * 3.2) * 0.09
		if _wisp_mesh:
			_wisp_mesh.scale = _wisp_mesh.scale.lerp(Vector3.ONE, minf(delta * 10.0, 1.0))
		_wisp_idle_trail_timer -= delta
		if _wisp_idle_trail_timer <= 0.0:
			_wisp_idle_trail_timer = 0.085
			_spawn_wisp_trail_firefly(_wisp_root.position)


func _update_void_static_and_prompts(delta: float) -> void:
	# 1. Stray-from-the-light static + Subliminal Surreal Monochrome Glitch Flickers!
	var target_static := 0.0
	if _phase == Phase.PLAYING_TUTORIAL and _player != null:
		var pz := _player.position.z
		var py := _player.position.y
		var lat_limit := 2.6 if (_stage == 1 and py < 0.65 and pz < -19.5) else 4.6
		var lat_stray := maxf(0.0, absf(_player.position.x) - lat_limit) / (4.2 if lat_limit < 4.0 else 6.2)
		var back_stray := maxf(0.0, (pz - _checkpoint_pos.z) - 8.0) / 7.5
		# Going around Parkour Stage 1 on the ground instead of climbing toward the Light!
		var parkour_bypass := 0.0
		if _stage == 1 and pz < -22.0 and py < 0.65:
			parkour_bypass = clampf((-22.0 - pz) / 6.5, 0.0, 1.0)
		# Going over the Crouch wall instead of crouching through the hole!
		var crouch_bypass := 0.0
		if _stage == 2 and pz < -40.5 and py > 1.80:
			crouch_bypass = clampf((-40.5 - pz) / 3.5, 0.0, 1.0)
		# Walking past the Light's current stage destination without completing the stage (prevents soft-lock!)
		var forward_stray := 0.0
		if _stage >= 0 and _stage <= 4:
			var wisp_end_z: float = _wisp_path_queue.back().z if not _wisp_path_queue.is_empty() else _wisp_target.z
			if pz < wisp_end_z - 2.0:
				forward_stray = clampf(((wisp_end_z - 2.0) - pz) / 4.5, 0.0, 1.0)
		target_static = clampf(maxf(maxf(lat_stray, back_stray), maxf(maxf(parkour_bypass, crouch_bypass), forward_stray)), 0.0, 1.0)

		# Pure forward-progress escalation: the further you advance (0..108.5m),
		# the MORE FREQUENT (11..15s -> 0.65..1.45s) and LONGER (0.13..0.19s -> 0.45..0.80s) each glitch lasts!
		var glitch_prog := clampf(-_player.position.z / 108.5, 0.0, 1.0)
		var cd_min := lerpf(11.0, 0.65, pow(glitch_prog, 1.15))
		var cd_max := lerpf(15.0, 1.45, pow(glitch_prog, 1.15))
		var dur_min := lerpf(0.13, 0.45, glitch_prog)
		var dur_max := lerpf(0.19, 0.80, glitch_prog)

		if _limbo_glitch_active:
			_limbo_glitch_timer -= delta
			if _limbo_glitch_timer <= 0.0:
				_set_surreal_glitch_state(false)
				if _limbo_glitch_double:
					_limbo_glitch_double = false
					_limbo_glitch_cd = 0.11
				else:
					_limbo_glitch_cd = randf_range(cd_min, cd_max)
		elif target_static < 0.25:
			# Clamp remaining cooldown as player gets closer so escalation feels immediate!
			_limbo_glitch_cd = minf(_limbo_glitch_cd, cd_max)
			_limbo_glitch_cd -= delta
			if _limbo_glitch_cd <= 0.0:
				_set_surreal_glitch_state(true)
				_vanish_limbo_trees_on_glitch()
				_limbo_glitch_timer = randf_range(dur_min, dur_max)
				_limbo_glitch_double = (randf() < lerpf(0.22, 0.68, glitch_prog)) and (_limbo_glitch_cd > -0.05)

	if _snap_glitch_t > 0.0:
		_snap_glitch_t = maxf(_snap_glitch_t - delta, 0.0)

	_void_static = lerpf(_void_static, target_static, minf(delta * (3.2 if target_static > _void_static else 4.5), 1.0))
	var display_static := _void_static
	if _limbo_glitch_active:
		display_static = maxf(display_static, 0.42)
	if _snap_glitch_t > 0.0:
		display_static = maxf(display_static, clampf((_snap_glitch_t / 0.22) * 0.88, 0.0, 0.90))
	if _void_static_mat:
		_void_static_mat.set_shader_parameter("intensity", display_static)

	if _follow_light_lbl:
		var lbl_a := 0.0
		if _phase == Phase.FIREFLY_AWAKEN:
			# Show "FOLLOW THE LIGHT" ONLY during the Forest -> Limbo glitch burst (5.80s..6.90s)!
			if _phase_t >= 5.80:
				var fi := clampf((_phase_t - 5.80) / 0.18, 0.0, 1.0)
				var fo := 1.0 - clampf((_phase_t - 6.60) / 0.30, 0.0, 1.0)
				lbl_a = fi * fo
				var jit0 := 3.5
				_follow_light_lbl.offset_left = -360.0 + randf_range(-jit0, jit0)
				_follow_light_lbl.offset_right = 360.0 + randf_range(-jit0, jit0)
				_follow_light_lbl.offset_top = -34.0 + randf_range(-jit0 * 0.5, jit0 * 0.5)
				_follow_light_lbl.offset_bottom = 34.0 + randf_range(-jit0 * 0.5, jit0 * 0.5)
		else:
			lbl_a = clampf((_void_static - 0.14) / 0.65, 0.0, 1.0)
			if lbl_a > 0.02:
				var jit := _void_static * 4.5
				_follow_light_lbl.offset_left = -360.0 + randf_range(-jit, jit)
				_follow_light_lbl.offset_right = 360.0 + randf_range(-jit, jit)
				_follow_light_lbl.offset_top = -34.0 + randf_range(-jit * 0.6, jit * 0.6)
				_follow_light_lbl.offset_bottom = 34.0 + randf_range(-jit * 0.6, jit * 0.6)
		_follow_light_lbl.modulate.a = lbl_a

	if _static_player and DisplayServer.get_name() != "headless" and _static_player.stream != null:
		if display_static > 0.02 and _phase != Phase.BLACKOUT_END:
			if not _static_player.playing:
				_static_player.play()
			var st_db := lerpf(-38.0, -1.5, pow(_void_static, 0.85))
			if _limbo_glitch_active:
				st_db = maxf(st_db, -14.0)
			if _snap_glitch_t > 0.0:
				st_db = maxf(st_db, -4.0)
			_static_player.volume_db = st_db
		elif _static_player.playing:
			_static_player.stop()

	# If strayed too far -> snap blackout & return to checkpoint facing the Light!
	if _void_static >= 0.96 and _player != null and _phase == Phase.PLAYING_TUTORIAL:
		_player.position = _checkpoint_pos
		_player.velocity = Vector3.ZERO
		_player.reset_physics_interpolation()
		_yaw = 0.0
		_pitch = -0.04
		_void_static = 0.0
		_respawn_fade = 1.0

	# Brief silent dark fade on abyss fall / void snap-back
	if _respawn_fade > 0.0 and _phase == Phase.PLAYING_TUTORIAL:
		_respawn_fade = maxf(_respawn_fade - delta * 2.2, 0.0)
		if _black_curtain:
			_black_curtain.visible = _respawn_fade > 0.01
			_black_curtain.color = Color(0.0, 0.0, 0.0, _respawn_fade)

	# 2. Minimalist softly pulsing key prompt (dynamically reflects Settings language & keybindings!)
	if _follow_light_lbl:
		_follow_light_lbl.text = _tr_pair("ĐI THEO ÁNH SÁNG", "FOLLOW THE LIGHT")
	if _skip_lbl:
		_skip_lbl.text = _tr_pair("[Enter] Bỏ qua", "[Enter] Skip")
	if _prompt_lbl:
		var txt := ""
		if _phase == Phase.PLAYING_TUTORIAL and _void_static < 0.25:
			match _stage:
				0:
					txt = "[ %s %s %s %s ]   %s" % [
						_get_key_lbl("move_forward", "W"),
						_get_key_lbl("move_left", "A"),
						_get_key_lbl("move_back", "S"),
						_get_key_lbl("move_right", "D"),
						_tr_pair("Di chuyển", "Move"),
					]
				1:
					txt = "[ %s ]   %s" % [_get_key_lbl("jump", "Space"), _tr_pair("Nhảy", "Jump")]
				2:
					txt = "[ %s ]   %s" % [_get_key_lbl("crouch", "Shift"), _tr_pair("Cúi thấp", "Crouch")]
				3:
					txt = "[ %s ]   %s" % [_get_key_lbl("sprint", "Ctrl"), _tr_pair("Chạy nhanh", "Sprint")]
				4:
					if _push_box and _player and _push_box.position.z > -73.30:
						var dx := absf(_player.position.x - _push_box.position.x)
						var dz := _player.position.z - _push_box.position.z
						if dx <= 1.30 and dz >= 0.40 and dz <= 2.15 and _player.position.y < 0.75:
							txt = "[ %s ]   %s" % [_get_key_lbl("interact", "E"), _tr_pair("Đẩy", "Push")]
				_:
					txt = ""
		_prompt_lbl.text = txt
		var target_a := (0.42 + 0.46 * (0.5 + 0.5 * sin(_wisp_bob_t * 2.6))) if txt != "" else 0.0
		_prompt_lbl.modulate.a = lerpf(_prompt_lbl.modulate.a, target_a, minf(delta * 6.0, 1.0))

	# 3. Vintage wooden crate subtle warm highlight pulse when standing near it
	if _push_box and _player and _crate_mat:
		var near_box := _stage == 4 and _push_box.position.z > -73.30 and _player.position.distance_to(_push_box.position) < 2.6
		var pulse := 0.5 + 0.5 * sin(_wisp_bob_t * 3.0)
		_crate_mat.emission_enabled = near_box
		if near_box:
			_crate_mat.emission = Color(0.85, 0.72, 0.45)
			_crate_mat.emission_energy_multiplier = 0.14 + 0.12 * pulse


func _process(delta: float) -> void:
	if not _active or _finished:
		return
	_phase_t += delta
	_shake_time += delta
	_update_fireflies(delta)
	_update_ripples(delta)
	_update_wisp(delta)
	_update_void_static_and_prompts(delta)

	# Smoothly fade in clearly audible aimless Limbo ambient BGM (-2.5 dB!)
	if _ambient_bgm_player and _ambient_bgm_player.playing and _phase != Phase.BLACKOUT_END:
		_ambient_bgm_player.volume_db = lerpf(_ambient_bgm_player.volume_db, -2.5, minf(delta * 0.85, 1.0))

	# Final stretch (Stage 5): subtle FOV tunnel & rising deep heartbeat!
	if _phase == Phase.PLAYING_TUTORIAL and _stage == 5 and _player != null:
		var stretch_u := clampf((-74.5 - _player.position.z) / 32.5, 0.0, 1.0)
		if _fp_cam:
			_fp_cam.fov = lerpf(_fp_cam.fov, lerpf(_base_fov, maxf(_base_fov - 8.0, 62.0), stretch_u), 1.0 - exp(-2.5 * delta))
		if _heartbeat_player and DisplayServer.get_name() != "headless" and _heartbeat_player.stream != null:
			if not _heartbeat_player.playing:
				_heartbeat_player.play()
			_heartbeat_player.volume_db = lerpf(-30.0, -5.5, stretch_u)

	match _phase:
		Phase.FIREFLY_AWAKEN:
			# 0.00 - 1.15s: Quiet stillness pause taking in the moonlit 360° forest before looking around!
			if _phase_t < 1.15:
				_yaw = 0.0
				_pitch = -0.02
				_cam_eye_y = STAND_EYE_Y
				_apply_smooth_shake(0.0)
			# 1.15 - 4.75s: Smooth C1-continuous 4-direction look-around in the 360° Midnight Forest:
			#   Left (+58 deg) -> Right (-62 deg) -> Behind (+168 deg) -> Back Forward (0 deg)!
			elif _phase_t < 2.00:
				var u := _smootherstep((_phase_t - 1.15) / 0.85)
				_yaw = lerpf(0.0, deg_to_rad(58.0), u)
				_pitch = lerpf(-0.02, 0.04, u)
			elif _phase_t < 2.95:
				var u := _smootherstep((_phase_t - 2.00) / 0.95)
				_yaw = lerpf(deg_to_rad(58.0), deg_to_rad(-62.0), u)
				_pitch = lerpf(0.04, 0.02, u)
			elif _phase_t < 4.00:
				var u := _smootherstep((_phase_t - 2.95) / 1.05)
				_yaw = lerp_angle(deg_to_rad(-62.0), deg_to_rad(168.0), u)
				_pitch = lerpf(0.02, -0.02, u)
			elif _phase_t < 4.75:
				var u := _smootherstep((_phase_t - 4.00) / 0.75)
				_yaw = lerp_angle(deg_to_rad(168.0), 0.0, u)
				_pitch = lerpf(-0.02, 0.0, u)
			# 4.75 - 5.80s: Golden Light Orb pops right in front -> startled human stumbles 2 quick steps back!
			elif _phase_t < 5.80:
				if not _opening_orb_shown:
					_opening_orb_shown = true
					if _wisp_root:
						_wisp_root.visible = true
						_wisp_root.position = Vector3(0.0, 1.45, -3.8)
						_wisp_target = Vector3(0.0, 1.45, -3.8)
					_play_wisp_beep(1.08)
				var st_u := clampf((_phase_t - 4.75) / 0.72, 0.0, 1.0)
				var ease_back := _smootherstep(st_u)
				if _player:
					_player.position.z = lerpf(0.0, 1.65, ease_back)
					_player.reset_physics_interpolation()
				if not _opening_step_snd_1 and _phase_t >= 4.89:
					_opening_step_snd_1 = true
					_play_water_step(false)
				if not _opening_step_snd_2 and _phase_t >= 5.19:
					_opening_step_snd_2 = true
					_play_water_step(false)
				_yaw = sin(st_u * PI * 3.0) * (1.0 - st_u) * 0.032
				_pitch = lerpf(0.0, 0.09, ease_back)
				var stumble_dip := absf(sin(st_u * PI * 2.0)) * 0.075 * (1.0 - st_u * 0.55)
				_cam_eye_y = STAND_EYE_Y - stumble_dip
				_apply_smooth_shake((1.0 - st_u) * 0.022)
			# 5.80 - 6.90s: 4-beat CRT glitch shatters the Midnight Forest into Surreal Monochrome Limbo + "FOLLOW THE LIGHT"!
			elif _phase_t < 6.90:
				var ostep := mini(int((_phase_t - 5.80) / 0.14), 4)
				if ostep != _opening_flicker_step:
					_opening_flicker_step = ostep
					_snap_glitch_t = 0.14
					if ostep == 0 or ostep == 2 or ostep >= 4:
						_set_surreal_glitch_state(true)
						if _opening_forest_root:
							_opening_forest_root.visible = false
					else:
						_set_surreal_glitch_state(false)
						if _limbo_lamps_root:
							_limbo_lamps_root.visible = false
						if _opening_forest_root:
							_opening_forest_root.visible = true
				_cam_eye_y = STAND_EYE_Y
				_apply_smooth_shake(0.032)
			else:
				_apply_smooth_shake(0.0)
				_cam_eye_y = STAND_EYE_Y
				if _opening_forest_root:
					_opening_forest_root.visible = false
				if _limbo_trees_root:
					_limbo_trees_root.visible = true
				_snap_glitch_t = 0.18
				_set_surreal_glitch_state(false)
				_phase = Phase.ZIGZAG_SHOW
				_phase_t = 0.0
				_zigzag_idx = 0
				_zigzag_pts = [
					Vector3(-2.6, 1.90, -5.5),
					Vector3(2.4, 1.20, -7.8),
					Vector3(-2.2, 2.05, -10.2),
					Vector3(2.0, 1.35, -12.6),
					Vector3(-1.4, 1.85, -14.2),
					Vector3(0.0, 1.50, -16.0),
				]
				_set_wisp_target(_zigzag_pts[0], 10.5, 1.04)

		Phase.ZIGZAG_SHOW:
			_apply_smooth_shake(0.0)
			if _wisp_root.position.distance_to(_wisp_target) <= 0.16:
				_zigzag_idx += 1
				if _zigzag_idx < _zigzag_pts.size():
					_set_wisp_target(_zigzag_pts[_zigzag_idx], 10.0, 1.04 + float(_zigzag_idx) * 0.08)
				else:
					_phase = Phase.PLAYING_TUTORIAL
					_phase_t = 0.0
					_stage = 0

		Phase.PLAYING_TUTORIAL:
			_apply_smooth_shake(0.0)
			# Frame-rate-independent head-bob & crouch eye smoothing in _process() -> silky smooth at any Hz!
			if _player != null:
				var on_floor_now := _player.is_on_floor()
				if on_floor_now and _horiz_speed_cached > 0.6:
					_bob_phase += delta * (10.5 if _want_sprint_cached else 7.2)
				_land_dip = lerpf(_land_dip, 0.0, 1.0 - exp(-9.0 * delta))
				var base_eye := CROUCH_EYE_Y if _is_crouching else STAND_EYE_Y
				var bob_y := sin(_bob_phase) * (0.032 if _want_sprint_cached else 0.020) * clampf(_horiz_speed_cached / WALK_SPEED, 0.0, 1.0) if on_floor_now else 0.0
				_cam_eye_y = lerpf(_cam_eye_y, base_eye + bob_y - _land_dip, 1.0 - exp(-14.0 * delta))

		Phase.CAR_CRASH_TWIST:
			# Beat 1 (0.00 - 0.60s): 6-beat rapid strobe across ALL 3 WORLDS
			# (Surreal Monochrome <-> Real Parisian Street <-> Starry Limbo) -> locks onto Real Street!
			if _phase_t < 0.60:
				if _limbo_trees_root:
					_limbo_trees_root.visible = false
				var fstep := mini(int(_phase_t / 0.10), 5)
				if fstep != _flicker_step_applied:
					_flicker_step_applied = fstep
					_snap_glitch_t = 0.12
					if fstep == 0 or fstep == 3 or fstep == 5:
						_set_surreal_glitch_state(true)
						if _reality_street_root:
							_reality_street_root.visible = false
					elif fstep == 1 or fstep == 4:
						_set_surreal_glitch_state(false)
						if _limbo_lamps_root:
							_limbo_lamps_root.visible = false
						if _reality_street_root:
							_reality_street_root.visible = true
					else:
						_set_surreal_glitch_state(false)
						if _reality_street_root:
							_reality_street_root.visible = false
				_apply_smooth_shake(0.038)

			# Beat 2 (0.60 - 1.45s): Lock permanently onto Real Parisian Street (0.85s realization pause!)
			elif not _reality_snapped:
				_reality_snapped = true
				_set_surreal_glitch_state(false)
				if _limbo_lamps_root:
					_limbo_lamps_root.visible = false
				if _wisp_root:
					_wisp_root.visible = false
				if _reality_street_root:
					_reality_street_root.visible = true
				if _ambient_bgm_player:
					_ambient_bgm_player.stop()
				if _heartbeat_player:
					_heartbeat_player.stop()
				_apply_smooth_shake(0.0)

			# Beat 3 (1.45s+): Frantic 3-blast panic horn! Startled whip RIGHT (-90 deg) ->
			# bigger ink-outlined sedan rockets down the NORTH LANE (correct right-hand traffic!) -> instant cut-to-black!
			if _phase_t >= 1.45 and not _car_horn_fired:
				_car_horn_fired = true
				_horn_blast_count = 1
				_car_x = CAR_INIT_X
				_car_vel = CAR_INIT_VEL
				if _car_root:
					_car_root.visible = true
					_car_root.position = Vector3(_car_x, 2.01, _car_lane_z)
				if _horn_player and DisplayServer.get_name() != "headless" and _horn_player.stream != null:
					_horn_player.pitch_scale = 1.0
					_horn_player.play()

			if _car_horn_fired and not _car_impact_fired:
				# Driver panicking too: 2nd & 3rd rapid frantic horn blasts!
				if _horn_blast_count == 1 and _phase_t >= 1.74:
					_horn_blast_count = 2
					if _horn_player and DisplayServer.get_name() != "headless" and _horn_player.stream != null:
						_horn_player.pitch_scale = 1.06
						_horn_player.play()
				elif _horn_blast_count == 2 and _phase_t >= 2.02:
					_horn_blast_count = 3
					if _horn_player and DisplayServer.get_name() != "headless" and _horn_player.stream != null:
						_horn_player.pitch_scale = 1.12
						_horn_player.play()

				var ease_u := _smootherstep((_phase_t - 1.45) / 0.36)
				_yaw = lerp_angle(_crash_start_yaw, -PI * 0.5, ease_u)
				_pitch = lerpf(_crash_start_pitch, -0.02, ease_u)

				_car_vel += CAR_ACCEL * delta
				_car_x -= _car_vel * delta
				if _car_root:
					var susp_bob := sin(_phase_t * 36.0) * 0.028
					_car_root.position = Vector3(_car_x, 2.01 + susp_bob, _car_lane_z)
				var wheel_spin := (_car_vel / 0.36) * delta
				for w in _car_wheels:
					if is_instance_valid(w):
						w.rotation.z += wheel_spin

				var proximity := clampf(1.0 - (_car_x / CAR_INIT_X), 0.0, 1.0)
				_apply_smooth_shake(pow(proximity, 2.2) * 0.095)
				if _flash_rect:
					_flash_rect.color.a = clampf((proximity - 0.72) / 0.26, 0.0, 0.94)

				if _car_x <= 4.35:
					_car_impact_fired = true
					_apply_smooth_shake(0.0)
					# Instant cinema cut-to-black in total silence (NO post-impact rattling SFX!)
					if _horn_player:
						_horn_player.stop()
					if _ambient_bgm_player:
						_ambient_bgm_player.stop()
					if _heartbeat_player:
						_heartbeat_player.stop()
					if _static_player:
						_static_player.stop()
					if _flash_rect:
						_flash_rect.color.a = 0.0
					if _black_curtain:
						_black_curtain.visible = true
						_black_curtain.color = Color(0.0, 0.0, 0.0, 1.0)
					_phase = Phase.BLACKOUT_END
					_phase_t = 0.0

		Phase.BLACKOUT_END:
			if _phase_t >= 2.40:
				_finish_prologue_and_enter_act0()

	# Final unified camera transform update AFTER phase logic -> zero 1-frame lag, zero physics interpolation jitter!
	if _fp_cam and _player:
		var base_origin: Vector3 = _player.get_global_transform_interpolated().origin if _phase == Phase.PLAYING_TUTORIAL else _player.global_position
		_fp_cam.global_position = base_origin + Vector3(0.0, _cam_eye_y, 0.0)
		_fp_cam.rotation = Vector3(_pitch, _yaw, 0.0)


func _is_standing_on_water() -> bool:
	if _player == null or not _player.is_on_floor():
		return false
	var py := _player.position.y
	var pz := _player.position.z
	if pz < -53.8 and pz > -57.0:
		return false
	return (absf(py) < 0.22) or (absf(py - 2.0) < 0.22 and pz <= -74.0)


func _physics_process(delta: float) -> void:
	if not _active or _finished or _player == null:
		return
	if _phase != Phase.PLAYING_TUTORIAL:
		return

	if _ripple_step_cd > 0.0:
		_ripple_step_cd = maxf(_ripple_step_cd - delta, 0.0)

	var raw_in := Vector2.ZERO
	if _is_action_active("move_forward", KEY_W):
		raw_in.y -= 1.0
	if _is_action_active("move_back", KEY_S):
		raw_in.y += 1.0
	if _is_action_active("move_left", KEY_A):
		raw_in.x -= 1.0
	if _is_action_active("move_right", KEY_D):
		raw_in.x += 1.0

	var want_crouch := _is_action_active("crouch", KEY_SHIFT)
	var want_sprint := _is_action_active("sprint", KEY_CTRL)
	_want_sprint_cached = want_sprint
	# Auto-hold crouch whenever there is a low ceiling / broken fence directly overhead!
	var forced_crouch := _has_low_ceiling_above()
	_is_crouching = want_crouch or forced_crouch
	if _player_capsule and _player_col:
		var target_h := 0.96 if _is_crouching else 1.72
		_player_capsule.height = lerpf(_player_capsule.height, target_h, minf(delta * 14.0, 1.0))
		_player_col.position.y = _player_capsule.height * 0.5

	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var move_dir := (right * raw_in.x - fwd * raw_in.y)
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()

	var spd := CROUCH_SPEED if _is_crouching else (SPRINT_SPEED if want_sprint else WALK_SPEED)
	_player.velocity.x = move_dir.x * spd
	_player.velocity.z = move_dir.z * spd

	if not _player.is_on_floor():
		_player.velocity.y -= GRAVITY * delta
	else:
		_player.velocity.y = 0.0
		if _is_action_active("jump", KEY_SPACE):
			_player.velocity.y = JUMP_VEL
			if DisplayServer.get_name() != "headless" and _jump_player and _jump_player.stream != null:
				_jump_player.pitch_scale = randf_range(0.94, 1.08)
				_jump_player.play()

	_player.move_and_slide()

	# Synced footsteps & landing dip (camera eye height itself is smoothed in _process() at full display Hz!)
	var on_floor_now := _player.is_on_floor()
	var on_water := _is_standing_on_water()
	var horiz_spd := Vector2(_player.velocity.x, _player.velocity.z).length()
	_horiz_speed_cached = horiz_spd
	var water_y := 2.01 if _player.position.y > 1.2 else 0.0

	if not _was_on_floor and on_floor_now:
		_land_dip = 0.12
		if on_water:
			_spawn_water_ripple(_player.position, water_y, 2.7, 1.40)
		_play_water_step(true)
	elif on_floor_now and horiz_spd > 0.6:
		if on_water and _ripple_step_cd <= 0.0:
			_ripple_step_cd = 0.30 if want_sprint else 0.44
			_spawn_water_ripple(_player.position, water_y, 1.95 if want_sprint else 1.55, 1.15 if want_sprint else 0.90)
			_play_water_step(false)

	_was_on_floor = on_floor_now

	# Fall into pitch-black abyss -> silent instant respawn with dark blink!
	if _player.position.y < -2.4:
		_player.position = _checkpoint_pos
		_player.velocity = Vector3.ZERO
		_player.reset_physics_interpolation()
		_respawn_fade = 1.0
		return

	_advance_tutorial_stages()


func _has_low_ceiling_above() -> bool:
	if _player == null:
		return false
	# Fast tunnel bounds check for the broken fence (Z: -48.65..-41.35)
	if _player.position.z <= -41.35 and _player.position.z >= -48.65 and _player.position.y < 1.30:
		return true
	# Physical upward raycast check for any overhead static geometry (< 1.80m above feet)
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var origin := _player.global_position + Vector3(0.0, 0.25, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(0.0, 1.60, 0.0), 1)
	var hit := space.intersect_ray(query)
	return not hit.is_empty()


func _advance_tutorial_stages() -> void:
	var pz := _player.position.z
	var py := _player.position.y

	if _stage == 0 and pz <= -14.5:
		_stage = 1
		_checkpoint_pos = Vector3(0.0, 0.15, -17.5)
		_set_wisp_zigzag_path([
			Vector3(-2.2, 2.10, -21.5),
			Vector3(2.2, 3.10, -26.5),
			Vector3(-1.8, 4.30, -29.8),
			Vector3(0.0, 4.75, -32.2),
		], 10.5, 1.08)

	elif _stage == 1 and pz <= -31.5 and py >= 3.20:
		_stage = 2
		_checkpoint_pos = Vector3(0.0, 0.15, -39.5)
		_set_wisp_zigzag_path([
			Vector3(1.8, 2.55, -37.2),
			Vector3(0.0, 0.72, -40.8),
			Vector3(0.0, 0.68, -45.0),
			Vector3(0.0, 0.72, -51.0),
		], 9.8, 1.14)

	elif _stage == 2 and pz <= -49.0:
		_stage = 3
		_checkpoint_pos = Vector3(0.0, 0.15, -51.5)
		_in_sprint_gap_zone = true
		_set_wisp_zigzag_path([
			Vector3(-2.0, 1.95, -54.5),
			Vector3(1.8, 1.75, -57.5),
			Vector3(0.0, 1.45, -60.5),
		], 11.8, 1.20)

	elif _stage == 3 and pz <= -57.5:
		_stage = 4
		_in_sprint_gap_zone = false
		_checkpoint_pos = Vector3(0.0, 0.15, -59.0)
		_set_wisp_zigzag_path([
			Vector3(2.2, 2.20, -66.0),
			Vector3(-2.0, 3.10, -71.5),
			Vector3(0.0, 3.35, -75.8),
		], 9.8, 1.18)

	elif _stage == 4 and pz <= -74.2 and py >= 1.85:
		_stage = 5
		_checkpoint_pos = Vector3(0.0, 2.15, -75.5)
		_set_wisp_zigzag_path([
			Vector3(-2.4, 3.60, -84.0),
			Vector3(2.4, 3.10, -93.0),
			Vector3(-1.8, 3.50, -102.0),
			Vector3(0.0, 3.30, -112.0),
		], 6.2, 1.24)

	elif _stage == 5 and pz <= -108.5:
		_stage = 6
		_player.velocity = Vector3.ZERO
		_car_lane_z = clampf(_player.position.z, -110.2, -107.6)
		_crash_start_yaw = _yaw
		_crash_start_pitch = _pitch
		_phase = Phase.CAR_CRASH_TWIST
		_phase_t = 0.0
		_reality_snapped = false
		_flicker_step_applied = -1
		_horn_blast_count = 0
		_car_horn_fired = false
		_car_impact_fired = false


func _cleanup_prologue_visuals_and_audio() -> void:
	if _voice and is_instance_valid(_voice) and _voice.has_method("stop_current"):
		_voice.call("stop_current")
	if _fp_cam and is_instance_valid(_fp_cam):
		_fp_cam.current = false
	if _ui_layer and is_instance_valid(_ui_layer):
		_ui_layer.visible = false
	if _void_env and is_instance_valid(_void_env):
		_void_env.environment = null
	if _prev_world_env and is_instance_valid(_prev_world_env) and _prev_env_res != null:
		_prev_world_env.environment = _prev_env_res
		_prev_env_res = null
	for ap: AudioStreamPlayer in [
		_beep_player, _horn_player, _impact_player, _water_land_player,
		_jump_player, _crate_push_player,
		_ambient_bgm_player, _static_player, _heartbeat_player,
	]:
		if ap and is_instance_valid(ap):
			ap.stop()
	for wsp: AudioStreamPlayer in _water_step_players:
		if wsp and is_instance_valid(wsp):
			wsp.stop()


func abort_prologue_silent() -> void:
	## Cleanly tears down Prologue (e.g. ESC -> Main Menu / Restart) without emitting prologue_finished.
	if _finished:
		return
	_finished = true
	_active = false
	_cleanup_prologue_visuals_and_audio()
	queue_free()


func _finish_prologue_and_enter_act0() -> void:
	if _finished:
		return
	_finished = true
	_active = false
	_cleanup_prologue_visuals_and_audio()
	prologue_finished.emit()
	queue_free()


func _exit_tree() -> void:
	if _prev_world_env and is_instance_valid(_prev_world_env) and _prev_env_res != null:
		_prev_world_env.environment = _prev_env_res
		_prev_env_res = null
	for ap: AudioStreamPlayer in [
		_beep_player, _horn_player, _impact_player, _water_land_player,
		_jump_player, _crate_push_player,
		_ambient_bgm_player, _static_player, _heartbeat_player,
	]:
		if ap and is_instance_valid(ap):
			ap.stop()
			ap.stream = null
	for wsp: AudioStreamPlayer in _water_step_players:
		if wsp and is_instance_valid(wsp):
			wsp.stop()
			wsp.stream = null
	_water_step_players.clear()
