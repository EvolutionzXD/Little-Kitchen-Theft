extends Node3D
## ============================================================================
## PrologueLightSequence — First-Person "Follow the Light" Tutorial & Lore Twist
## ============================================================================
## Plays ONLY on NEW GAME right before Act0IntroSequence:
## 1) Pitch-black void, 1st-person human height (1.60m), soft light ring under feet.
## 2) "???": "Hello... do you hear what I say?" -> Minimalist Frosted-Blur
##    Audio Calibration overlay (Master Volume + Narrator & Voice Volume) synced
##    directly with AudioManager & PauseMenu Settings!
## 3) Glowing Light Orb (SphereMesh + OmniLight3D) with Squash-and-Stretch oval
##    compression while moving, cute beep SFX, and sparkling firefly trail,
##    surrounded by ~170 ambient floating fireflies across a 118m dark journey.
## 4) 5 friendly tutorial stages: [WASD] Move -> [Space] 5-Step Easy Parkour ->
##    [Shift] Long Crouch Tunnel -> [Ctrl] Sprint Gap (instant respawn + random
##    encouragement) -> Manual Push Box to Climb Tall Wall.
## 5) Long upper-corridor chase -> Light stops -> Player stops ->
##    3-beat 2.45s Car Crash Twist (Silence -> Horn + Lock Right -> Blinding
##    Headlights rush from 54m with shake -> Impact -> Blackout -> Act 0!).
## ============================================================================

signal prologue_finished

const BLUR_SHADER: Shader = preload("res://shaders/ui_blur_dark.gdshader")
const ARENA_ORIGIN := Vector3(0.0, 0.0, -240.0)
const STAND_EYE_Y: float = 1.60
const CROUCH_EYE_Y: float = 0.84
const WALK_SPEED: float = 4.8
const SPRINT_SPEED: float = 7.6
const CROUCH_SPEED: float = 2.9
const JUMP_VEL: float = 7.65
const GRAVITY: float = 19.5

enum Phase {
	FIREFLY_AWAKEN,
	VOICE_CHECK,
	CALIBRATE_UI,
	MISSION_INTRO,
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
var _foot_light: SpotLight3D = null
var _foot_ring: MeshInstance3D = null
var _foot_ring_mat: StandardMaterial3D = null
var _platform_edge_mat: StandardMaterial3D = null
var _yaw: float = 0.0
var _pitch: float = 0.0
var _is_crouching: bool = false
var _checkpoint_pos: Vector3 = Vector3(0.0, 0.12, 0.0)
var _in_sprint_gap_zone: bool = false

# Light Orb ("LightWisp")
var _wisp_root: Node3D = null
var _wisp_mesh: MeshInstance3D = null
var _wisp_light: OmniLight3D = null
var _wisp_target: Vector3 = Vector3(0.0, 1.45, -4.0)
var _wisp_speed: float = 8.5
var _wisp_bob_t: float = 0.0
var _wisp_trail_timer: float = 0.0
var _zigzag_idx: int = 0
var _zigzag_pts: Array[Vector3] = []

# Stage progression (0=WASD, 1=Space, 2=Shift, 3=Ctrl, 4=PushBox, 5=FinalChase, 6=Stopped)
var _stage: int = 0
var _push_box: StaticBody3D = null
var _push_box_sfx_cd: float = 0.0
var _push_hint_lbl: Label = null

# Fireflies (ambient parallax + orb trail)
var _ambient_flies: Array[Dictionary] = []
var _trail_flies: Array[Dictionary] = []
var _fly_sphere_mesh: SphereMesh = null

# Car Crash Twist props (3-beat 2.45s cinematic!)
var _car_root: Node3D = null
var _car_horn_fired: bool = false
var _car_impact_fired: bool = false
var _crash_start_yaw: float = 0.0
var _crash_start_pitch: float = 0.0

# Minimalist UI & Audio
var _ui_layer: CanvasLayer = null
var _calib_root: Control = null
var _master_slider: HSlider = null
var _master_val_lbl: Label = null
var _voice_slider: HSlider = null
var _voice_val_lbl: Label = null
var _black_curtain: ColorRect = null
var _flash_rect: ColorRect = null
var _skip_lbl: Label = null
var _beep_player: AudioStreamPlayer = null
var _horn_player: AudioStreamPlayer = null
var _impact_player: AudioStreamPlayer = null
var _void_env: WorldEnvironment = null
var _prev_world_env: WorldEnvironment = null
var _prev_env_res: Environment = null


func bind_voice(voice_sys: Node) -> void:
	_voice = voice_sys


func _ready() -> void:
	position = ARENA_ORIGIN
	_build_audio_players()
	_build_void_arena()
	_build_player()
	_build_light_orb()
	_build_ambient_fireflies()
	_build_car_prop()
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
	_is_crouching = false
	_car_horn_fired = false
	_car_impact_fired = false
	_checkpoint_pos = Vector3(0.0, 0.12, 0.0)
	if _player:
		_player.position = _checkpoint_pos
		_player.velocity = Vector3.ZERO
	if _push_box:
		_push_box.position = Vector3(0.0, 0.55, -65.5)
	if _fp_cam:
		_fp_cam.current = true
		_fp_cam.h_offset = 0.0
		_fp_cam.v_offset = 0.0
	if _foot_light:
		_foot_light.light_energy = 0.0
	if _foot_ring_mat:
		_foot_ring_mat.albedo_color.a = 0.0
		_foot_ring_mat.emission_energy_multiplier = 0.0
	for f: Dictionary in _ambient_flies:
		var fn := f["node"] as MeshInstance3D
		if is_instance_valid(fn):
			fn.visible = false
	if _ui_layer:
		_ui_layer.visible = true
	if _black_curtain:
		_black_curtain.visible = false
		_black_curtain.color = Color(0.0, 0.0, 0.0, 0.0)
	if _calib_root:
		_calib_root.visible = false
	if _wisp_root:
		_wisp_root.visible = false
	if _car_root:
		_car_root.visible = false

	# Temporarily swap out restaurant WorldEnvironment so the void is truly pitch-black!
	if get_tree() and get_tree().current_scene:
		for n in get_tree().current_scene.find_children("*", "WorldEnvironment", true, false):
			if n != _void_env and n is WorldEnvironment:
				_prev_world_env = n as WorldEnvironment
				_prev_env_res = _prev_world_env.environment
				_prev_world_env.environment = null
				break

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _play_voice_cue(cue_id: String) -> void:
	if _voice and is_instance_valid(_voice) and _voice.has_method("play_cue"):
		_voice.call("play_cue", cue_id, false)


func _is_voice_busy() -> bool:
	if _voice and is_instance_valid(_voice) and _voice.has_method("is_playing_voice"):
		return bool(_voice.call("is_playing_voice"))
	return false


func _play_wisp_beep(pitch_scale: float = 1.0) -> void:
	if _beep_player == null or DisplayServer.get_name() == "headless":
		return
	if _beep_player.stream != null:
		_beep_player.pitch_scale = clampf(pitch_scale, 0.78, 1.38)
		_beep_player.play()


func _build_audio_players() -> void:
	_beep_player = AudioStreamPlayer.new()
	_beep_player.name = "PrologueWispBeep"
	_beep_player.bus = &"SFX"
	_beep_player.volume_db = -3.0
	_beep_player.stream = _load_audio_safe("res://assets/audio/sfx/prologue_wisp_beep.wav")
	add_child(_beep_player)

	_horn_player = AudioStreamPlayer.new()
	_horn_player.name = "PrologueCarHorn"
	_horn_player.bus = &"SFX"
	_horn_player.volume_db = 3.5
	_horn_player.stream = _load_audio_safe("res://assets/audio/sfx/prologue_car_horn.wav")
	add_child(_horn_player)

	_impact_player = AudioStreamPlayer.new()
	_impact_player.name = "PrologueCarImpact"
	_impact_player.bus = &"SFX"
	_impact_player.volume_db = 4.0
	_impact_player.stream = _load_audio_safe("res://assets/audio/sfx/heavy_throw_impact.ogg")
	add_child(_impact_player)


func _load_audio_safe(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var s := load(res_path) as AudioStream
		if s != null:
			return s
	if FileAccess.file_exists(res_path) and res_path.to_lower().ends_with(".wav"):
		return AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(res_path))
	return null


func _make_dark_mat(col: Color, rough: float = 0.88) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _add_platform(pos: Vector3, sz: Vector3, mat: Material, add_edge_outline: bool = true) -> StaticBody3D:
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
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	if add_edge_outline and _platform_edge_mat != null:
		# Whisper-thin glowing perimeter outline along top edges of pitch-black platform!
		var top_y := sz.y * 0.5 + 0.012
		var t := 0.024
		var edges := [
			[Vector3(0.0, top_y, -sz.z * 0.5), Vector3(sz.x, t, t)],
			[Vector3(0.0, top_y, sz.z * 0.5), Vector3(sz.x, t, t)],
			[Vector3(-sz.x * 0.5, top_y, 0.0), Vector3(t, t, sz.z)],
			[Vector3(sz.x * 0.5, top_y, 0.0), Vector3(t, t, sz.z)],
		]
		for e in edges:
			var em := MeshInstance3D.new()
			var ebm := BoxMesh.new()
			ebm.size = e[1] as Vector3
			em.mesh = ebm
			em.position = e[0] as Vector3
			em.material_override = _platform_edge_mat
			sb.add_child(em)
	return sb


func _build_void_arena() -> void:
	_void_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.004, 0.006, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.01, 0.01, 0.015, 1.0)
	env.ambient_light_energy = 0.06
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.25
	_void_env.environment = env
	add_child(_void_env)

	_platform_edge_mat = StandardMaterial3D.new()
	_platform_edge_mat.albedo_color = Color(0.86, 0.76, 0.48, 0.78)
	_platform_edge_mat.emission_enabled = true
	_platform_edge_mat.emission = Color(0.90, 0.78, 0.46)
	_platform_edge_mat.emission_energy_multiplier = 0.42
	_platform_edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Pure pitch-black platforms blending seamlessly into the void (defined by whisper-thin gold edges!)
	var mat_floor := _make_dark_mat(Color(0.012, 0.012, 0.015), 0.94)
	var mat_step := _make_dark_mat(Color(0.015, 0.014, 0.018), 0.92)
	var mat_wall := _make_dark_mat(Color(0.012, 0.012, 0.015), 0.94)

	# Stage 1: Longer Starting Walkway (22m, Z: +3.0 -> -19.0, Y = 0.0)
	_add_platform(Vector3(0.0, -0.25, -8.0), Vector3(5.4, 0.5, 22.0), mat_floor, true)

	# Stage 2: 5-Step Easy Forgiving Parkour Platforms (Z: -20.2 -> -37.2)
	_add_platform(Vector3(0.0, 0.18, -21.2), Vector3(4.4, 0.36, 2.8), mat_step, true)
	_add_platform(Vector3(0.0, 0.54, -24.6), Vector3(4.4, 0.36, 2.8), mat_step, true)
	_add_platform(Vector3(0.0, 0.90, -28.0), Vector3(4.4, 0.36, 2.8), mat_step, true)
	_add_platform(Vector3(0.0, 1.26, -31.6), Vector3(4.4, 0.36, 3.0), mat_step, true)
	_add_platform(Vector3(0.0, 0.82, -35.4), Vector3(4.4, 0.36, 3.2), mat_step, true)

	# Stage 3: Longer Crouch Tunnel + Sprint Runway (Z: -38.0 -> -53.8, Y = 0.0)
	_add_platform(Vector3(0.0, -0.25, -45.9), Vector3(4.8, 0.5, 15.8), mat_floor, true)
	# Long low arch ceiling (Z: -41.5 -> -48.5, bottom clearance Y = 1.18m!)
	var arch := _add_platform(Vector3(0.0, 2.08, -45.0), Vector3(5.0, 1.80, 7.0), mat_wall, false)
	# Subtle thin gold edge along the bottom lip of the crouch arch so player sees they must duck!
	var arch_lip := MeshInstance3D.new()
	var albm := BoxMesh.new()
	albm.size = Vector3(5.0, 0.026, 0.026)
	arch_lip.mesh = albm
	arch_lip.position = Vector3(0.0, -0.90, 3.5)
	arch_lip.material_override = _platform_edge_mat
	arch.add_child(arch_lip)

	# Stage 4: Wide Sprint Gap (3.2m open void between Z = -53.8 and Z = -57.0)
	# Stage 5: Spacious Push-Box Courtyard (Z: -57.0 -> -74.0, Y = 0.0)
	_add_platform(Vector3(0.0, -0.25, -65.5), Vector3(5.4, 0.5, 17.0), mat_floor, true)

	# Stage 5 Tall Vertical Wall (Z = -74.0, top Y = 2.00m) + Long 44m Upper Chase Corridor (Z: -74.0 -> -118.0)
	_add_platform(Vector3(0.0, 1.00, -96.0), Vector3(5.8, 2.0, 44.0), mat_wall, true)

	# Stage 5 Manual Pushable Wooden Box (starts at Z = -65.5, player manually pushes it to Z = -73.35!)
	_push_box = StaticBody3D.new()
	_push_box.name = "ProloguePushBox"
	_push_box.collision_layer = 1
	_push_box.collision_mask = 0
	_push_box.position = Vector3(0.0, 0.55, -65.5)
	add_child(_push_box)
	var bmesh := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(1.20, 1.10, 1.20)
	bmesh.mesh = bbm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.52, 0.36, 0.20)
	bmat.emission_enabled = true
	bmat.emission = Color(0.88, 0.72, 0.35)
	bmat.emission_energy_multiplier = 0.28
	bmat.roughness = 0.75
	bmesh.material_override = bmat
	_push_box.add_child(bmesh)
	var bcol := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(1.20, 1.10, 1.20)
	bcol.shape = bbs
	_push_box.add_child(bcol)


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

	_fp_cam = Camera3D.new()
	_fp_cam.name = "PrologueFirstPersonCam"
	_fp_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fp_cam.fov = 74.0
	_fp_cam.position = Vector3(0.0, STAND_EYE_Y, 0.0)
	_player.add_child(_fp_cam)

	_foot_light = SpotLight3D.new()
	_foot_light.position = Vector3(0.0, 2.35, 0.0)
	_foot_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_foot_light.light_color = Color(1.0, 0.90, 0.68)
	_foot_light.light_energy = 2.6
	_foot_light.spot_range = 6.2
	_foot_light.spot_angle = 44.0
	_foot_light.spot_attenuation = 1.4
	_player.add_child(_foot_light)

	_foot_ring = MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.92
	rcyl.bottom_radius = 0.92
	rcyl.height = 0.015
	rcyl.radial_segments = 24
	_foot_ring.mesh = rcyl
	_foot_ring.position = Vector3(0.0, 0.02, 0.0)
	_foot_ring_mat = StandardMaterial3D.new()
	_foot_ring_mat.albedo_color = Color(1.0, 0.88, 0.56, 0.16)
	_foot_ring_mat.emission_enabled = true
	_foot_ring_mat.emission = Color(1.0, 0.86, 0.52)
	_foot_ring_mat.emission_energy_multiplier = 0.55
	_foot_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foot_ring.material_override = _foot_ring_mat
	_player.add_child(_foot_ring)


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
	wmat.albedo_color = Color(1.0, 0.96, 0.80)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.88, 0.50)
	wmat.emission_energy_multiplier = 3.2
	wmat.roughness = 0.12
	_wisp_mesh.material_override = wmat
	_wisp_root.add_child(_wisp_mesh)

	_wisp_light = OmniLight3D.new()
	_wisp_light.light_color = Color(1.0, 0.88, 0.55)
	_wisp_light.light_energy = 3.6
	_wisp_light.omni_range = 10.5
	_wisp_light.omni_attenuation = 1.3
	_wisp_root.add_child(_wisp_light)


func _build_ambient_fireflies() -> void:
	_fly_sphere_mesh = SphereMesh.new()
	_fly_sphere_mesh.radius = 0.042
	_fly_sphere_mesh.height = 0.084
	_fly_sphere_mesh.radial_segments = 6
	_fly_sphere_mesh.rings = 4

	for i in 170:
		var mi := MeshInstance3D.new()
		mi.mesh = _fly_sphere_mesh
		var fmat := StandardMaterial3D.new()
		var warm := randf_range(0.80, 1.0)
		fmat.albedo_color = Color(1.0, warm, 0.48, 0.88)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, warm * 0.92, 0.42)
		fmat.emission_energy_multiplier = randf_range(1.6, 3.0)
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = fmat
		var base_p := Vector3(randf_range(-8.0, 8.0), randf_range(0.35, 5.4), randf_range(-122.0, 5.0))
		mi.position = base_p
		var sc := randf_range(0.55, 1.35)
		mi.scale = Vector3.ONE * sc
		mi.visible = false
		add_child(mi)
		_ambient_flies.append({
			"node": mi,
			"mat": fmat,
			"base": base_p,
			"phase": randf() * TAU,
			"freq": randf_range(0.8, 2.2),
			"spawn_delay": randf_range(0.55, 2.65),
		})


func _spawn_wisp_trail_firefly(origin: Vector3) -> void:
	if _trail_flies.size() >= 56:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _fly_sphere_mesh
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.92, 0.56, 0.92)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.88, 0.48)
	fmat.emission_energy_multiplier = 2.8
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = fmat
	mi.position = origin + Vector3(randf_range(-0.14, 0.14), randf_range(-0.14, 0.14), randf_range(-0.14, 0.14))
	mi.scale = Vector3.ONE * randf_range(0.65, 1.15)
	add_child(mi)
	_trail_flies.append({
		"node": mi,
		"mat": fmat,
		"vel": Vector3(randf_range(-0.22, 0.22), randf_range(0.18, 0.48), randf_range(-0.22, 0.22)),
		"t": 0.0,
		"dur": randf_range(1.6, 2.4),
	})


func _build_car_prop() -> void:
	_car_root = Node3D.new()
	_car_root.name = "PrologueTwistCar"
	_car_root.visible = false
	add_child(_car_root)

	var body := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(2.4, 1.55, 4.6)
	body.mesh = bbm
	body.position = Vector3(0.0, 0.95, 0.0)
	body.material_override = _make_dark_mat(Color(0.03, 0.03, 0.04), 0.35)
	_car_root.add_child(body)

	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.99, 0.95)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.98, 0.90)
	hmat.emission_energy_multiplier = 15.0
	for hz in [-0.72, 0.72]:
		var lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		lamp.mesh = sm
		lamp.position = Vector3(-1.22, 0.98, hz)
		lamp.material_override = hmat
		_car_root.add_child(lamp)

		var beam := SpotLight3D.new()
		beam.position = Vector3(-1.30, 0.98, hz)
		beam.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		beam.light_color = Color(1.0, 0.98, 0.90)
		beam.light_energy = 24.0
		beam.spot_range = 62.0
		beam.spot_angle = 36.0
		_car_root.add_child(beam)


func _make_minimal_btn(label_text: String, accent_gold: bool = false) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(175, 40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 17)
	var col := Color(0.85, 0.76, 0.48, 0.98) if accent_gold else Color(0.92, 0.91, 0.88, 0.90)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.96, 0.84, 1.0))

	var norm := StyleBoxEmpty.new()
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(0.02, 0.02, 0.03, 0.72)
	hov.border_color = Color(0.85, 0.76, 0.48, 0.55)
	hov.border_width_bottom = 2
	hov.content_margin_left = 14.0
	hov.content_margin_right = 14.0
	b.add_theme_stylebox_override("normal", norm)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _make_minimal_slider(init_val: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = init_val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1.0, 1.0, 1.0, 0.16)
	track.set_corner_radius_all(2)
	track.content_margin_top = 2.0
	track.content_margin_bottom = 2.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.76, 0.48, 0.92)
	fill.set_corner_radius_all(2)
	fill.content_margin_top = 2.0
	fill.content_margin_bottom = 2.0
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	return s


func _build_minimalist_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "PrologueUILayer"
	_ui_layer.layer = 18
	_ui_layer.visible = false
	add_child(_ui_layer)

	# Fullscreen Minimalist Dark Frosted-Blur Calibration Overlay (zero bulky boxes — matches PauseMenu!)
	_calib_root = Control.new()
	_calib_root.name = "MinimalistAudioCalibration"
	_calib_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_calib_root.visible = false
	_ui_layer.add_child(_calib_root)

	var blur_bg := ColorRect.new()
	blur_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bmat := ShaderMaterial.new()
	bmat.shader = BLUR_SHADER
	bmat.set_shader_parameter("blur_amount", 2.4)
	bmat.set_shader_parameter("darkness", 0.62)
	blur_bg.material = bmat
	_calib_root.add_child(blur_bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_calib_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(520.0, 0.0)
	vb.add_theme_constant_override("separation", 20)
	center.add_child(vb)

	var title := Label.new()
	title.text = "AUDIO CALIBRATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88, 1.0))
	vb.add_child(title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.85, 0.76, 0.48, 0.45)
	vb.add_child(divider)

	var init_master := 1.0
	var init_voice := 1.0
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("get_cached_settings"):
		var cfg: Dictionary = am.get_cached_settings()
		init_master = clampf(float(cfg.get("master_volume", 1.0)), 0.0, 1.0)
		init_voice = clampf(float(cfg.get("voice_volume", 1.0)), 0.0, 1.0)

	# Row 1: Master Volume
	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 18)
	vb.add_child(m_row)
	var m_lbl := Label.new()
	m_lbl.text = "Master Volume"
	m_lbl.custom_minimum_size = Vector2(180.0, 0.0)
	m_lbl.add_theme_font_size_override("font_size", 16)
	m_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86, 0.92))
	m_row.add_child(m_lbl)
	_master_slider = _make_minimal_slider(init_master)
	_master_slider.value_changed.connect(_on_master_slider_changed)
	m_row.add_child(_master_slider)
	_master_val_lbl = Label.new()
	_master_val_lbl.text = "%d%%" % int(roundf(init_master * 100.0))
	_master_val_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	_master_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_master_val_lbl.add_theme_font_size_override("font_size", 15)
	_master_val_lbl.add_theme_color_override("font_color", Color(0.85, 0.76, 0.48, 0.95))
	m_row.add_child(_master_val_lbl)

	# Row 2: Narrator & Voice Volume
	var v_row := HBoxContainer.new()
	v_row.add_theme_constant_override("separation", 18)
	vb.add_child(v_row)
	var v_lbl := Label.new()
	v_lbl.text = "Narrator & Voices"
	v_lbl.custom_minimum_size = Vector2(180.0, 0.0)
	v_lbl.add_theme_font_size_override("font_size", 16)
	v_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86, 0.92))
	v_row.add_child(v_lbl)
	_voice_slider = _make_minimal_slider(init_voice)
	_voice_slider.value_changed.connect(_on_voice_slider_changed)
	v_row.add_child(_voice_slider)
	_voice_val_lbl = Label.new()
	_voice_val_lbl.text = "%d%%" % int(roundf(init_voice * 100.0))
	_voice_val_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	_voice_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_voice_val_lbl.add_theme_font_size_override("font_size", 15)
	_voice_val_lbl.add_theme_color_override("font_color", Color(0.85, 0.76, 0.48, 0.95))
	v_row.add_child(_voice_val_lbl)

	var sub := Label.new()
	sub.text = "Synced directly with Settings"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.75, 0.72, 0.66, 0.72))
	vb.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 8.0)
	vb.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 28)
	vb.add_child(btn_row)

	var test_btn := _make_minimal_btn("TEST VOICE", false)
	test_btn.pressed.connect(func():
		_play_voice_cue("prologue_test_voice")
	)
	btn_row.add_child(test_btn)

	var ok_btn := _make_minimal_btn("CONTINUE  ▸", true)
	ok_btn.pressed.connect(_on_calibration_confirmed)
	btn_row.add_child(ok_btn)

	# Prompt for Manual Push Box
	_push_hint_lbl = Label.new()
	_push_hint_lbl.text = "Hold [W] or [E] to Push Box"
	_push_hint_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_push_hint_lbl.offset_left = -180.0
	_push_hint_lbl.offset_right = 180.0
	_push_hint_lbl.offset_top = 48.0
	_push_hint_lbl.offset_bottom = 84.0
	_push_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_push_hint_lbl.add_theme_font_size_override("font_size", 18)
	_push_hint_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.80, 0.92))
	_push_hint_lbl.visible = false
	_ui_layer.add_child(_push_hint_lbl)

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

	_skip_lbl = Label.new()
	_skip_lbl.text = "[F8] Skip Prologue"
	_skip_lbl.anchor_left = 1.0
	_skip_lbl.anchor_right = 1.0
	_skip_lbl.anchor_top = 1.0
	_skip_lbl.anchor_bottom = 1.0
	_skip_lbl.offset_left = -220.0
	_skip_lbl.offset_right = -24.0
	_skip_lbl.offset_top = -42.0
	_skip_lbl.offset_bottom = -14.0
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.add_theme_font_size_override("font_size", 14)
	_skip_lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.74, 0.50))
	_ui_layer.add_child(_skip_lbl)


func _on_master_slider_changed(val: float) -> void:
	var v := clampf(val, 0.0, 1.0)
	if _master_val_lbl:
		_master_val_lbl.text = "%d%%" % int(roundf(v * 100.0))
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("set_master_volume"):
		am.set_master_volume(v)
	else:
		var m_idx := AudioServer.get_bus_index("Master")
		if m_idx >= 0:
			AudioServer.set_bus_mute(m_idx, v <= 0.001)
			AudioServer.set_bus_volume_db(m_idx, linear_to_db(maxf(v, 0.0001)))
	if am and am.has_method("save_settings"):
		am.save_settings({"master_volume": v})


func _on_voice_slider_changed(val: float) -> void:
	var v := clampf(val, 0.0, 1.0)
	if _voice_val_lbl:
		_voice_val_lbl.text = "%d%%" % int(roundf(v * 100.0))
	var v_idx := AudioServer.get_bus_index("Voice")
	if v_idx >= 0:
		AudioServer.set_bus_mute(v_idx, v <= 0.001)
		AudioServer.set_bus_volume_db(v_idx, linear_to_db(maxf(v, 0.0001)))
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("save_settings"):
		am.save_settings({"voice_volume": v})


func _on_calibration_confirmed() -> void:
	if _phase != Phase.CALIBRATE_UI:
		return
	if _calib_root:
		_calib_root.visible = false
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_phase = Phase.MISSION_INTRO
	_phase_t = 0.0
	_play_voice_cue("prologue_mission")


func _unhandled_input(event: InputEvent) -> void:
	if not _active or _finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_F8:
			var vp := get_viewport()
			if vp:
				vp.set_input_as_handled()
			_finish_prologue_and_enter_act0()
			return
		# Block stray gameplay/debug keys during locked cutscene beats (AGENTS.md)
		if _phase != Phase.PLAYING_TUTORIAL:
			var vp_lock := get_viewport()
			if vp_lock:
				vp_lock.set_input_as_handled()
			return
	if _phase == Phase.PLAYING_TUTORIAL or _phase == Phase.ZIGZAG_SHOW or _phase == Phase.MISSION_INTRO:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var mm := event as InputEventMouseMotion
			_yaw = wrapf(_yaw - mm.relative.x * 0.0024, -PI, PI)
			_pitch = clampf(_pitch - mm.relative.y * 0.0024, deg_to_rad(-65.0), deg_to_rad(65.0))
		elif event is InputEventMouseButton and event.pressed and _phase == Phase.PLAYING_TUTORIAL:
			if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _set_wisp_target(new_target: Vector3, speed: float = 8.5, beep_pitch: float = 1.0) -> void:
	_wisp_target = new_target
	_wisp_speed = speed
	_play_wisp_beep(beep_pitch)


func _update_fireflies(delta: float) -> void:
	_wisp_bob_t += delta
	_prologue_elapsed += delta
	for f: Dictionary in _ambient_flies:
		var n := f["node"] as MeshInstance3D
		if not is_instance_valid(n):
			continue
		var delay := float(f.get("spawn_delay", 0.0))
		if _prologue_elapsed < delay:
			n.visible = false
			continue
		n.visible = true
		var fade_in := clampf((_prologue_elapsed - delay) / 0.95, 0.0, 1.0)
		var bp: Vector3 = f["base"]
		var ph: float = float(f["phase"])
		var fr: float = float(f["freq"])
		n.position = bp + Vector3(
			sin(_wisp_bob_t * fr + ph) * 0.35,
			cos(_wisp_bob_t * fr * 0.8 + ph) * 0.25,
			sin(_wisp_bob_t * fr * 0.6 + ph * 1.3) * 0.30
		)
		var mat := f["mat"] as StandardMaterial3D
		if mat:
			mat.albedo_color.a = fade_in * (0.45 + 0.45 * (0.5 + 0.5 * sin(_wisp_bob_t * (fr * 2.4) + ph)))

	for i in range(_trail_flies.size() - 1, -1, -1):
		var tf: Dictionary = _trail_flies[i]
		var tn := tf["node"] as MeshInstance3D
		if not is_instance_valid(tn):
			_trail_flies.remove_at(i)
			continue
		tf["t"] = float(tf["t"]) + delta
		var u := clampf(float(tf["t"]) / float(tf["dur"]), 0.0, 1.0)
		tn.position += (tf["vel"] as Vector3) * delta
		var tmat := tf["mat"] as StandardMaterial3D
		if tmat:
			tmat.albedo_color.a = 0.90 * (1.0 - u)
		tn.scale = Vector3.ONE * lerpf(1.0, 0.15, u)
		if u >= 1.0:
			tn.queue_free()
			_trail_flies.remove_at(i)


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
			_wisp_trail_timer = 0.06
			_spawn_wisp_trail_firefly(_wisp_root.position)
	else:
		_wisp_root.position.y = _wisp_target.y + sin(_wisp_bob_t * 3.2) * 0.09
		if _wisp_mesh:
			_wisp_mesh.scale = _wisp_mesh.scale.lerp(Vector3.ONE, minf(delta * 10.0, 1.0))


func _process(delta: float) -> void:
	if not _active or _finished:
		return
	_phase_t += delta
	_update_fireflies(delta)
	_update_wisp(delta)

	if _fp_cam:
		_fp_cam.rotation = Vector3(_pitch, _yaw, 0.0)

	match _phase:
		Phase.FIREFLY_AWAKEN:
			# 0.0-0.6s pure pitch black -> 0.6-3.0s fireflies & foot light bloom in -> 3.4s narrator speaks!
			var foot_u := clampf((_phase_t - 0.85) / 1.85, 0.0, 1.0)
			if _foot_light:
				_foot_light.light_energy = 2.6 * foot_u
			if _foot_ring_mat:
				_foot_ring_mat.albedo_color.a = 0.16 * foot_u
				_foot_ring_mat.emission_energy_multiplier = 0.55 * foot_u
			if _phase_t >= 3.40:
				_phase = Phase.VOICE_CHECK
				_phase_t = 0.0
				_play_voice_cue("prologue_hear_me")

		Phase.VOICE_CHECK:
			if _phase_t >= 0.85 and not _is_voice_busy():
				_phase = Phase.CALIBRATE_UI
				_phase_t = 0.0
				if _calib_root:
					_calib_root.visible = true
				if DisplayServer.get_name() != "headless":
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

		Phase.MISSION_INTRO:
			if _phase_t >= 2.2 and _wisp_root and not _wisp_root.visible:
				_wisp_root.visible = true
				_wisp_root.position = Vector3(0.0, 1.45, -3.5)
				_wisp_target = Vector3(0.0, 1.45, -3.5)
				_play_wisp_beep(1.0)
			if _phase_t >= 2.5 and not _is_voice_busy():
				_phase = Phase.ZIGZAG_SHOW
				_phase_t = 0.0
				_zigzag_idx = 0
				_zigzag_pts = [
					Vector3(-1.8, 1.65, -5.0),
					Vector3(1.7, 1.35, -7.2),
					Vector3(-1.5, 1.75, -9.8),
					Vector3(0.0, 1.45, -15.5),
				]
				_set_wisp_target(_zigzag_pts[0], 9.5, 1.05)

		Phase.ZIGZAG_SHOW:
			if _wisp_root.position.distance_to(_wisp_target) <= 0.16:
				_zigzag_idx += 1
				if _zigzag_idx < _zigzag_pts.size():
					_set_wisp_target(_zigzag_pts[_zigzag_idx], 10.2, 1.05 + float(_zigzag_idx) * 0.08)
				else:
					_phase = Phase.PLAYING_TUTORIAL
					_phase_t = 0.0
					_stage = 0
					_play_voice_cue("prologue_wasd")

		Phase.CAR_CRASH_TWIST:
			# 3-Beat 2.45s Cinematic Car Crash:
			# Beat 1 (0.00 - 0.50s): Eerie stillness as Light & Player stop.
			# Beat 2 (0.50 - 1.25s): Loud car horn blares! Camera locks & whips smoothly RIGHT (-90 deg) seeing blazing headlights from 54m away!
			# Beat 3 (1.25 - 2.45s): Car screams from X=54m -> X=1.2m with rising shake & blinding glare -> IMPACT -> Blackout!
			if _phase_t >= 0.50 and not _car_horn_fired:
				_car_horn_fired = true
				if _car_root:
					_car_root.visible = true
					_car_root.position = Vector3(54.0, 2.0, _player.position.z)
				if _horn_player and DisplayServer.get_name() != "headless" and _horn_player.stream != null:
					_horn_player.play()

			if _phase_t >= 0.50:
				var whip_u := clampf((_phase_t - 0.50) / 0.55, 0.0, 1.0)
				var ease_u := 1.0 - pow(1.0 - whip_u, 3.0)
				_yaw = lerp_angle(_crash_start_yaw, -PI * 0.5, ease_u)
				_pitch = lerpf(_crash_start_pitch, -0.02, ease_u)

				var rush_u := clampf((_phase_t - 0.55) / 1.90, 0.0, 1.0)
				if _car_root:
					_car_root.position = Vector3(lerpf(54.0, 1.25, pow(rush_u, 1.85)), 2.0, _player.position.z)
				if _fp_cam:
					var shake := pow(rush_u, 2.2) * 0.14
					_fp_cam.h_offset = randf_range(-shake, shake)
					_fp_cam.v_offset = randf_range(-shake, shake)
				if _flash_rect:
					_flash_rect.color.a = clampf((rush_u - 0.62) / 0.36, 0.0, 0.96)

			if _phase_t >= 2.45 and not _car_impact_fired:
				_car_impact_fired = true
				if _fp_cam:
					_fp_cam.h_offset = 0.0
					_fp_cam.v_offset = 0.0
				if _impact_player and DisplayServer.get_name() != "headless" and _impact_player.stream != null:
					_impact_player.play()
				if _horn_player:
					_horn_player.stop()
				if _flash_rect:
					_flash_rect.color.a = 0.0
				if _black_curtain:
					_black_curtain.visible = true
					_black_curtain.color = Color(0.0, 0.0, 0.0, 1.0)
				_phase = Phase.BLACKOUT_END
				_phase_t = 0.0

		Phase.BLACKOUT_END:
			if _phase_t >= 3.20:
				_finish_prologue_and_enter_act0()


func _physics_process(delta: float) -> void:
	if not _active or _finished or _player == null:
		return
	if _phase != Phase.PLAYING_TUTORIAL:
		return

	if _push_box_sfx_cd > 0.0:
		_push_box_sfx_cd = maxf(_push_box_sfx_cd - delta, 0.0)

	var raw_in := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("move_forward"):
		raw_in.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("move_back"):
		raw_in.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("move_left"):
		raw_in.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("move_right"):
		raw_in.x += 1.0

	var want_crouch := Input.is_physical_key_pressed(KEY_SHIFT) or (InputMap.has_action("crouch") and Input.is_action_pressed("crouch"))
	var want_sprint := Input.is_physical_key_pressed(KEY_CTRL) or (InputMap.has_action("sprint") and Input.is_action_pressed("sprint"))
	_is_crouching = want_crouch
	if _player_capsule and _player_col:
		var target_h := 0.96 if _is_crouching else 1.72
		_player_capsule.height = lerpf(_player_capsule.height, target_h, minf(delta * 14.0, 1.0))
		_player_col.position.y = _player_capsule.height * 0.5
	if _fp_cam:
		var target_eye := CROUCH_EYE_Y if _is_crouching else STAND_EYE_Y
		_fp_cam.position.y = lerpf(_fp_cam.position.y, target_eye, minf(delta * 14.0, 1.0))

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
		if Input.is_physical_key_pressed(KEY_SPACE) or (InputMap.has_action("jump") and Input.is_action_pressed("jump")):
			_player.velocity.y = JUMP_VEL

	_player.move_and_slide()

	# Stage 5: TRUE MANUAL BOX PUSH (only moves while player actively presses [W] against it or holds [E]!)
	if _stage >= 4 and _push_box and _push_box.position.z > -73.32:
		var dx := absf(_player.position.x - _push_box.position.x)
		var dz := _player.position.z - _push_box.position.z # positive when player is behind the box (+Z side)
		var near_back := dx <= 1.05 and dz >= 0.45 and dz <= 1.75 and _player.position.y < 0.75
		if _push_hint_lbl:
			_push_hint_lbl.visible = near_back
		var pushing := near_back and (Input.is_physical_key_pressed(KEY_E) or (dz <= 1.18 and move_dir.z < -0.35))
		if pushing:
			_push_box.position.z = maxf(_push_box.position.z - 2.45 * delta, -73.32)
			if _push_box_sfx_cd <= 0.0:
				_push_box_sfx_cd = 0.48
				var am := get_node_or_null("/root/AudioManager")
				if am and am.has_method("play_sfx_2d"):
					am.play_sfx_2d("heavy_drag", -6.0, randf_range(0.92, 1.08))
	elif _push_hint_lbl:
		_push_hint_lbl.visible = false

	# Fall-into-void instant checkpoint respawn + random encouraging narrator cue!
	if _player.position.y < -2.4:
		_player.position = _checkpoint_pos
		_player.velocity = Vector3.ZERO
		if _in_sprint_gap_zone:
			_play_voice_cue("prologue_retry_%d" % ((randi() % 4) + 1))
		else:
			_play_voice_cue("prologue_retry_1")
		return

	_advance_tutorial_stages()


func _advance_tutorial_stages() -> void:
	var pz := _player.position.z
	var py := _player.position.y

	# Stage 0 -> Stage 1 (5-Step Easy Parkour)
	if _stage == 0 and pz <= -14.5:
		_stage = 1
		_checkpoint_pos = Vector3(0.0, 0.15, -17.5)
		_set_wisp_target(Vector3(0.0, 2.35, -31.6), 9.5, 1.12)
		_play_voice_cue("prologue_space")

	# Stage 1 -> Stage 2 (Long Crouch Tunnel)
	elif _stage == 1 and pz <= -31.0 and py >= 0.85:
		_stage = 2
		_checkpoint_pos = Vector3(0.0, 0.15, -39.5)
		_set_wisp_target(Vector3(0.0, 0.72, -51.0), 8.8, 1.16)
		_play_voice_cue("prologue_shift")

	# Stage 2 -> Stage 3 (Sprint Jump across 3.2m gap)
	elif _stage == 2 and pz <= -49.0:
		_stage = 3
		_checkpoint_pos = Vector3(0.0, 0.15, -51.5)
		_in_sprint_gap_zone = true
		_set_wisp_target(Vector3(0.0, 1.45, -60.5), 11.5, 1.22)
		_play_voice_cue("prologue_ctrl")

	# Stage 3 -> Stage 4 (Manual Push Box to Climb Tall Wall)
	elif _stage == 3 and pz <= -57.5:
		_stage = 4
		_in_sprint_gap_zone = false
		_checkpoint_pos = Vector3(0.0, 0.15, -59.0)
		_set_wisp_target(Vector3(0.0, 3.35, -75.8), 9.0, 1.18)
		_play_voice_cue("prologue_push_box")

	# Stage 4 -> Stage 5 (Climbed onto upper wall -> "Finally... catch that light!" + Long 38m Chase!)
	elif _stage == 4 and pz <= -74.2 and py >= 1.85:
		_stage = 5
		_checkpoint_pos = Vector3(0.0, 2.15, -75.5)
		_set_wisp_target(Vector3(0.0, 3.30, -111.5), 5.2, 1.25)
		_play_voice_cue("prologue_final_chase")

	# Stage 5 -> Light stops dead -> Player catches up -> 3-Beat 2.45s CAR CRASH TWIST!!
	elif _stage == 5 and pz <= -107.0:
		_stage = 6
		_player.velocity = Vector3.ZERO
		_crash_start_yaw = _yaw
		_crash_start_pitch = _pitch
		_phase = Phase.CAR_CRASH_TWIST
		_phase_t = 0.0
		_car_horn_fired = false
		_car_impact_fired = false


func _finish_prologue_and_enter_act0() -> void:
	if _finished:
		return
	_finished = true
	_active = false
	if _voice and is_instance_valid(_voice) and _voice.has_method("stop_current"):
		_voice.call("stop_current")
	if _fp_cam:
		_fp_cam.current = false
	if _ui_layer:
		_ui_layer.visible = false
	if _void_env:
		_void_env.environment = null
	if _prev_world_env and is_instance_valid(_prev_world_env) and _prev_env_res != null:
		_prev_world_env.environment = _prev_env_res
		_prev_env_res = null
	prologue_finished.emit()
	queue_free()


func _exit_tree() -> void:
	if _prev_world_env and is_instance_valid(_prev_world_env) and _prev_env_res != null:
		_prev_world_env.environment = _prev_env_res
		_prev_env_res = null
	for ap: AudioStreamPlayer in [_beep_player, _horn_player, _impact_player]:
		if ap and is_instance_valid(ap):
			ap.stop()
			ap.stream = null
