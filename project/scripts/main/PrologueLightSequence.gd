extends Node3D
## ============================================================================
## PrologueLightSequence — Limbo Mirror-Water & Guiding Light Prologue
## ============================================================================
## Plays ONLY on NEW GAME right before Act0IntroSequence (100% Show, Don't Tell):
## - Vast dark reflective shallow water plane stretching into Limbo mist;
##   every step & jump landing spawns expanding concentric water ripples.
## - Pitch-black abyssal chasm at the [Ctrl] sprint gap (ZERO water, ZERO ripples).
## - Monolithic dark obsidian blocks rising out of the water for Jump, Crouch,
##   Push Box ([E] discrete 1.35m pushes only), and the Tall Wall.
## - Celestial Light Orb (halo + soft vertical beam + squash-and-stretch oval
##   + cute chime beep + firefly trail) guiding toward a distant towering Pillar
##   of Heaven's Light down the horizon...
## - Final twist: Light stops -> Player stops -> Loud car horn + camera locks
##   RIGHT -> Detailed vintage sedan rushes in with real kinematic velocity &
##   acceleration (v0 = 22 m/s, a = +7.5 m/s²) & blinding headlights ->
##   Impact -> 3.2s pitch-black silence -> Wakes up as Mouse in Act 0!
## ============================================================================

signal prologue_finished

const BLUR_SHADER: Shader = preload("res://shaders/ui_blur_dark.gdshader")
const ARENA_ORIGIN := Vector3(0.0, 0.0, -240.0)
const STAND_EYE_Y: float = 1.60
const CROUCH_EYE_Y: float = 0.84
const WALK_SPEED: float = 4.8
const SPRINT_SPEED: float = 7.6
const CROUCH_SPEED: float = 2.9
const JUMP_VEL: float = 7.7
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
var _yaw: float = 0.0
var _pitch: float = 0.0
var _is_crouching: bool = false
var _was_on_floor: bool = true
var _ripple_step_cd: float = 0.0
var _checkpoint_pos: Vector3 = Vector3(0.0, 0.12, 0.0)
var _in_sprint_gap_zone: bool = false

# Water Ripples pool
var _ripples: Array[Dictionary] = []
var _ripple_torus: TorusMesh = null

# Light Orb ("LightWisp") + Distant Heaven Pillar
var _wisp_root: Node3D = null
var _wisp_mesh: MeshInstance3D = null
var _wisp_halo: MeshInstance3D = null
var _wisp_light: OmniLight3D = null
var _wisp_target: Vector3 = Vector3(0.0, 1.45, -4.0)
var _wisp_speed: float = 8.5
var _wisp_bob_t: float = 0.0
var _wisp_trail_timer: float = 0.0
var _zigzag_idx: int = 0
var _zigzag_pts: Array[Vector3] = []
var _heaven_pillar: Node3D = null

# Stage progression (0=WASD, 1=Space, 2=Shift, 3=Ctrl, 4=PushBox, 5=FinalChase, 6=Stopped)
var _stage: int = 0
var _push_box: StaticBody3D = null
var _push_box_sliding: bool = false
var _push_hint_lbl: Label = null
var _edge_mat: StandardMaterial3D = null

# Fireflies (ambient parallax + orb trail)
var _ambient_flies: Array[Dictionary] = []
var _trail_flies: Array[Dictionary] = []
var _fly_sphere_mesh: SphereMesh = null

# Kinematic Vintage Sedan Car Twist (real velocity & acceleration!)
var _car_root: Node3D = null
var _car_wheels: Array[Node3D] = []
var _car_x: float = 62.0
var _car_vel: float = 22.0
const CAR_INIT_X: float = 62.0
const CAR_INIT_VEL: float = 22.0
const CAR_ACCEL: float = 7.5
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
	_ripple_torus = TorusMesh.new()
	_ripple_torus.inner_radius = 0.88
	_ripple_torus.outer_radius = 1.00
	_ripple_torus.rings = 28
	_ripple_torus.ring_segments = 8

	_build_audio_players()
	_build_limbo_water_world()
	_build_player()
	_build_light_orb()
	_build_distant_heaven_pillar()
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
	_is_crouching = false
	_was_on_floor = true
	_car_horn_fired = false
	_car_impact_fired = false
	_car_x = CAR_INIT_X
	_car_vel = CAR_INIT_VEL
	_push_box_sliding = false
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

	# Swap out restaurant WorldEnvironment so Limbo is purely dark & misty!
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


func _make_dark_mat(col: Color, rough: float = 0.88, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_solid_block(pos: Vector3, sz: Vector3, mat: Material, add_top_trim: bool = true) -> StaticBody3D:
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
	if add_top_trim and _edge_mat != null:
		var top_y := sz.y * 0.5 + 0.01
		var t := 0.022
		for e in [
			[Vector3(0.0, top_y, -sz.z * 0.5), Vector3(sz.x, t, t)],
			[Vector3(0.0, top_y, sz.z * 0.5), Vector3(sz.x, t, t)],
			[Vector3(-sz.x * 0.5, top_y, 0.0), Vector3(t, t, sz.z)],
			[Vector3(sz.x * 0.5, top_y, 0.0), Vector3(t, t, sz.z)],
		]:
			var em := MeshInstance3D.new()
			var ebm := BoxMesh.new()
			ebm.size = e[1] as Vector3
			em.mesh = ebm
			em.position = e[0] as Vector3
			em.material_override = _edge_mat
			sb.add_child(em)
	return sb


func _build_limbo_water_world() -> void:
	_void_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.005, 0.009, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.015, 0.018, 0.028, 1.0)
	env.ambient_light_energy = 0.14
	env.fog_enabled = true
	env.fog_light_color = Color(0.008, 0.010, 0.018, 1.0)
	env.fog_density = 0.018
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.30
	_void_env.environment = env
	add_child(_void_env)

	_edge_mat = StandardMaterial3D.new()
	_edge_mat.albedo_color = Color(0.86, 0.78, 0.54, 0.62)
	_edge_mat.emission_enabled = true
	_edge_mat.emission = Color(0.90, 0.80, 0.52)
	_edge_mat.emission_energy_multiplier = 0.36
	_edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Mirror-like dark Limbo water material (subtle glossy specular catching fireflies & Light Orb!)
	var mat_water := StandardMaterial3D.new()
	mat_water.albedo_color = Color(0.014, 0.018, 0.026, 1.0)
	mat_water.roughness = 0.07
	mat_water.metallic = 0.28
	mat_water.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	# Pure pitch-black obsidian stone blocks rising straight out of the water
	var mat_monolith := _make_dark_mat(Color(0.015, 0.015, 0.020), 0.88, 0.04)

	# 1. Vast Lower Limbo Water Plane BEFORE the Pitch-Black Chasm (Z: +16.0 -> -53.8, width 90m!)
	_add_solid_block(Vector3(0.0, -0.25, -18.9), Vector3(90.0, 0.5, 69.8), mat_water, false)

	# 2. PITCH-BLACK ABYSSAL CHASM (Z: -53.8 -> -57.0): NO water, NO reflection, pure black void!
	var abyss_mat := StandardMaterial3D.new()
	abyss_mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	abyss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var abyss_visual := MeshInstance3D.new()
	var abm := BoxMesh.new()
	abm.size = Vector3(90.0, 0.05, 3.2)
	abyss_visual.mesh = abm
	abyss_visual.position = Vector3(0.0, -2.9, -55.4)
	abyss_visual.material_override = abyss_mat
	add_child(abyss_visual)

	# 3. Vast Lower Limbo Water Plane AFTER the Chasm (Z: -57.0 -> -74.0, width 90m!)
	_add_solid_block(Vector3(0.0, -0.25, -65.5), Vector3(90.0, 0.5, 17.0), mat_water, false)

	# Subtle water-edge shimmer lines framing the pitch-black chasm banks
	for cz in [-53.82, -56.98]:
		var bank := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(9.0, 0.02, 0.04)
		bank.mesh = bbm
		bank.position = Vector3(0.0, 0.012, cz)
		bank.material_override = _edge_mat
		add_child(bank)

	# 4. Stage 2: 5 Monolithic Obsidian Stone Blocks rising straight OUT of the water (easy parkour!)
	var step_specs := [
		[Vector2(0.0, -21.2), 0.42, 2.8],
		[Vector2(0.0, -24.6), 0.84, 2.8],
		[Vector2(0.0, -28.0), 1.26, 2.8],
		[Vector2(0.0, -31.6), 1.62, 3.0],
		[Vector2(0.0, -35.4), 1.06, 3.2],
	]
	for sp in step_specs:
		var xz: Vector2 = sp[0]
		var top_h: float = float(sp[1])
		var dz: float = float(sp[2])
		var total_h := top_h + 1.2
		_add_solid_block(Vector3(xz.x, top_h - total_h * 0.5, xz.y), Vector3(4.2, total_h, dz), mat_monolith, true)

	# 5. Stage 3: Massive Obsidian Stone Crouch Arch rising out of the water (Z: -41.5 -> -48.5, clearance 1.18m!)
	var arch := _add_solid_block(Vector3(0.0, 2.18, -45.0), Vector3(5.2, 2.00, 7.0), mat_monolith, false)
	# Two side stone pillars holding the crouch arch into the water
	_add_solid_block(Vector3(-2.75, 1.0, -45.0), Vector3(0.55, 3.4, 7.0), mat_monolith, false)
	_add_solid_block(Vector3(2.75, 1.0, -45.0), Vector3(0.55, 3.4, 7.0), mat_monolith, false)
	var arch_lip := MeshInstance3D.new()
	var albm := BoxMesh.new()
	albm.size = Vector3(5.0, 0.025, 0.025)
	arch_lip.mesh = albm
	arch_lip.position = Vector3(0.0, -1.00, 3.5)
	arch_lip.material_override = _edge_mat
	arch.add_child(arch_lip)

	# 6. Stage 5: Tall Monolith Wall (Z = -74.0, top Y = 2.00m) + Upper Mirror-Water Terrace (Z: -74.0 -> -128.0, width 90m!)
	_add_solid_block(Vector3(0.0, 0.75, -101.0), Vector3(90.0, 2.5, 54.0), mat_monolith, false)
	# Mirror water sheen across the upper terrace (Y = 2.005)
	var upper_water := MeshInstance3D.new()
	var uwm := BoxMesh.new()
	uwm.size = Vector3(90.0, 0.02, 54.0)
	upper_water.mesh = uwm
	upper_water.position = Vector3(0.0, 2.005, -101.0)
	upper_water.material_override = mat_water
	add_child(upper_water)
	# Whisper-thin gold lip along the top front edge of the tall wall
	var wall_lip := MeshInstance3D.new()
	var wlbm := BoxMesh.new()
	wlbm.size = Vector3(10.0, 0.025, 0.03)
	wall_lip.mesh = wlbm
	wall_lip.position = Vector3(0.0, 2.02, -74.0)
	wall_lip.material_override = _edge_mat
	add_child(wall_lip)

	# 7. Stage 5 Pushable Monolith Block ([E] ONLY — discrete 1.35m pushes!)
	_push_box = StaticBody3D.new()
	_push_box.name = "ProloguePushBox"
	_push_box.collision_layer = 1
	_push_box.collision_mask = 0
	_push_box.position = Vector3(0.0, 0.55, -65.5)
	add_child(_push_box)
	var bmesh := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(1.22, 1.10, 1.22)
	bmesh.mesh = bbm
	var bmat := _make_dark_mat(Color(0.06, 0.055, 0.05), 0.72, 0.12)
	bmat.emission_enabled = true
	bmat.emission = Color(0.86, 0.74, 0.42)
	bmat.emission_energy_multiplier = 0.14
	bmesh.material_override = bmat
	_push_box.add_child(bmesh)
	# Gold outline on top of the pushable block
	for e in [
		[Vector3(0.0, 0.56, -0.61), Vector3(1.22, 0.024, 0.024)],
		[Vector3(0.0, 0.56, 0.61), Vector3(1.22, 0.024, 0.024)],
		[Vector3(-0.61, 0.56, 0.0), Vector3(0.024, 0.024, 1.22)],
		[Vector3(0.61, 0.56, 0.0), Vector3(0.024, 0.024, 1.22)],
	]:
		var be := MeshInstance3D.new()
		var bebm := BoxMesh.new()
		bebm.size = e[1] as Vector3
		be.mesh = bebm
		be.position = e[0] as Vector3
		be.material_override = _edge_mat
		_push_box.add_child(be)
	var bcol := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(1.22, 1.10, 1.22)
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
	_foot_light.light_color = Color(1.0, 0.92, 0.72)
	_foot_light.light_energy = 2.6
	_foot_light.spot_range = 6.5
	_foot_light.spot_angle = 46.0
	_foot_light.spot_attenuation = 1.35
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
	_foot_ring_mat.albedo_color = Color(1.0, 0.90, 0.62, 0.15)
	_foot_ring_mat.emission_enabled = true
	_foot_ring_mat.emission = Color(1.0, 0.88, 0.56)
	_foot_ring_mat.emission_energy_multiplier = 0.50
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
	wmat.albedo_color = Color(1.0, 0.98, 0.88)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.92, 0.62)
	wmat.emission_energy_multiplier = 3.6
	wmat.roughness = 0.10
	_wisp_mesh.material_override = wmat
	_wisp_root.add_child(_wisp_mesh)

	# Soft celestial outer halo ring around the guiding orb
	_wisp_halo = MeshInstance3D.new()
	var htor := TorusMesh.new()
	htor.inner_radius = 0.36
	htor.outer_radius = 0.42
	htor.rings = 24
	htor.ring_segments = 8
	_wisp_halo.mesh = htor
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.95, 0.78, 0.42)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.92, 0.65)
	hmat.emission_energy_multiplier = 1.8
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wisp_halo.material_override = hmat
	_wisp_root.add_child(_wisp_halo)

	# Delicate thin celestial shaft shining down from above onto the orb
	var shaft := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.06
	scyl.bottom_radius = 0.55
	scyl.height = 14.0
	scyl.radial_segments = 14
	shaft.mesh = scyl
	shaft.position = Vector3(0.0, 6.8, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.95, 0.78, 0.07)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.92, 0.68)
	smat.emission_energy_multiplier = 1.2
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft.material_override = smat
	_wisp_root.add_child(shaft)

	_wisp_light = OmniLight3D.new()
	_wisp_light.light_color = Color(1.0, 0.92, 0.66)
	_wisp_light.light_energy = 3.8
	_wisp_light.omni_range = 11.5
	_wisp_light.omni_attenuation = 1.25
	_wisp_root.add_child(_wisp_light)


func _build_distant_heaven_pillar() -> void:
	## Pure environmental storytelling (ZERO text!): a serene towering pillar of warm white-gold
	## light descending from the sky far down the Limbo horizon at Z = -114m.
	_heaven_pillar = Node3D.new()
	_heaven_pillar.name = "DistantHeavenPillar"
	_heaven_pillar.position = Vector3(0.0, 2.0, -114.0)
	add_child(_heaven_pillar)

	# Inner bright celestial core beam
	var core := MeshInstance3D.new()
	var ccyl := CylinderMesh.new()
	ccyl.top_radius = 1.6
	ccyl.bottom_radius = 2.6
	ccyl.height = 46.0
	ccyl.radial_segments = 20
	core.mesh = ccyl
	core.position = Vector3(0.0, 23.0, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.97, 0.86, 0.22)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.96, 0.82)
	cmat.emission_energy_multiplier = 3.2
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cmat.fog_enabled = false
	core.material_override = cmat
	_heaven_pillar.add_child(core)

	# Outer wide ethereal aura cone
	var aura := MeshInstance3D.new()
	var acyl := CylinderMesh.new()
	acyl.top_radius = 3.2
	acyl.bottom_radius = 6.2
	acyl.height = 46.0
	acyl.radial_segments = 20
	aura.mesh = acyl
	aura.position = Vector3(0.0, 23.0, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(1.0, 0.93, 0.72, 0.08)
	amat.emission_enabled = true
	amat.emission = Color(1.0, 0.90, 0.64)
	amat.emission_energy_multiplier = 1.6
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	amat.cull_mode = BaseMaterial3D.CULL_DISABLED
	amat.fog_enabled = false
	aura.material_override = amat
	_heaven_pillar.add_child(aura)

	var hlight := OmniLight3D.new()
	hlight.position = Vector3(0.0, 4.0, 0.0)
	hlight.light_color = Color(1.0, 0.95, 0.80)
	hlight.light_energy = 5.0
	hlight.omni_range = 24.0
	_heaven_pillar.add_child(hlight)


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
		var base_p := Vector3(randf_range(-9.5, 9.5), randf_range(0.35, 5.4), randf_range(-122.0, 5.0))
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


func _spawn_water_ripple(world_xz: Vector3, water_y: float, max_radius: float = 2.1, alpha_peak: float = 0.62) -> void:
	if _ripples.size() >= 28 or _ripple_torus == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _ripple_torus
	mi.position = Vector3(world_xz.x, water_y + 0.018, world_xz.z)
	mi.scale = Vector3(0.24, 0.08, 0.24)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.88, 0.68, alpha_peak)
	mat.emission_enabled = true
	mat.emission = Color(0.96, 0.86, 0.58)
	mat.emission_energy_multiplier = 0.72
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	add_child(mi)
	_ripples.append({
		"node": mi,
		"mat": mat,
		"t": 0.0,
		"dur": 1.15,
		"max_r": max_radius,
		"alpha": alpha_peak,
	})


func _update_ripples(delta: float) -> void:
	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		var n := r["node"] as MeshInstance3D
		if not is_instance_valid(n):
			_ripples.remove_at(i)
			continue
		r["t"] = float(r["t"]) + delta
		var u := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.2)
		var rad := lerpf(0.24, float(r["max_r"]), ease_u)
		n.scale = Vector3(rad, 0.06, rad)
		var mat := r["mat"] as StandardMaterial3D
		if mat:
			mat.albedo_color.a = float(r["alpha"]) * (1.0 - u)
		if u >= 1.0:
			n.queue_free()
			_ripples.remove_at(i)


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


func _build_kinematic_sedan() -> void:
	## Detailed multi-part Noir Parisian Sedan (faces -X rushing toward player at X=0!)
	## Automatically loads external CC0 res://assets/models/car_sedan.glb if present.
	_car_root = Node3D.new()
	_car_root.name = "PrologueKinematicSedan"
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
		var mat_chassis := _make_dark_mat(Color(0.04, 0.045, 0.06), 0.22, 0.55)
		var mat_glass := _make_dark_mat(Color(0.02, 0.03, 0.05), 0.08, 0.75)
		var mat_chrome := _make_dark_mat(Color(0.72, 0.74, 0.78), 0.18, 0.90)
		var mat_tire := _make_dark_mat(Color(0.02, 0.02, 0.025), 0.92, 0.0)

		# Lower chassis + long front hood (facing -X)
		for part in [
			[Vector3(0.0, 0.58, 0.0), Vector3(4.5, 0.62, 1.92), mat_chassis],      # Main lower body
			[Vector3(0.35, 1.15, 0.0), Vector3(2.25, 0.58, 1.66), mat_chassis],    # Passenger cabin roof
			[Vector3(-0.78, 1.12, 0.0), Vector3(0.14, 0.52, 1.54), mat_glass],     # Windshield
			[Vector3(-2.28, 0.42, 0.0), Vector3(0.16, 0.22, 1.98), mat_chrome],    # Front chrome bumper
			[Vector3(-2.26, 0.68, 0.0), Vector3(0.08, 0.30, 0.95), mat_chrome],    # Radiator grille
		]:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[1] as Vector3
			m.mesh = bm
			m.position = part[0] as Vector3
			m.material_override = part[2] as Material
			_car_root.add_child(m)

		# 4 spinning wheels with chrome rims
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

	# Twin blazing white headlights + volumetric cones at the front (-X)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.99, 0.96)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.98, 0.92)
	hmat.emission_energy_multiplier = 16.0

	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.98, 0.90, 0.14)
	cone_mat.emission_enabled = true
	cone_mat.emission = Color(1.0, 0.97, 0.88)
	cone_mat.emission_energy_multiplier = 1.6
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for hz in [-0.68, 0.68]:
		var lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		lamp.mesh = sm
		lamp.position = Vector3(-2.26, 0.72, hz)
		lamp.material_override = hmat
		_car_root.add_child(lamp)

		var cone := MeshInstance3D.new()
		var ccyl := CylinderMesh.new()
		ccyl.top_radius = 0.22
		ccyl.bottom_radius = 2.4
		ccyl.height = 11.5
		ccyl.radial_segments = 14
		cone.mesh = ccyl
		cone.position = Vector3(-8.0, 0.68, hz)
		cone.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		cone.material_override = cone_mat
		_car_root.add_child(cone)

		var beam := SpotLight3D.new()
		beam.position = Vector3(-2.35, 0.74, hz)
		beam.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		beam.light_color = Color(1.0, 0.98, 0.92)
		beam.light_energy = 26.0
		beam.spot_range = 68.0
		beam.spot_angle = 38.0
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

	# Prompt for [E] Push Box (short discrete push!)
	_push_hint_lbl = Label.new()
	_push_hint_lbl.text = "[E] Đẩy hộp"
	_push_hint_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_push_hint_lbl.offset_left = -160.0
	_push_hint_lbl.offset_right = 160.0
	_push_hint_lbl.offset_top = 48.0
	_push_hint_lbl.offset_bottom = 84.0
	_push_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_push_hint_lbl.add_theme_font_size_override("font_size", 19)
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


func _try_push_box_short_step() -> void:
	if _push_box == null or _push_box_sliding or _player == null or _push_box.position.z <= -73.30:
		return
	var dx := absf(_player.position.x - _push_box.position.x)
	var dz := _player.position.z - _push_box.position.z
	if dx <= 1.25 and dz >= 0.40 and dz <= 2.10 and _player.position.y < 0.75:
		_push_box_sliding = true
		var next_z := maxf(_push_box.position.z - 1.35, -73.32)
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("heavy_drag", -4.5, randf_range(0.94, 1.08))
		_spawn_water_ripple(_push_box.position, 0.0, 2.5, 0.55)
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_push_box, "position:z", next_z, 0.28)
		tw.tween_callback(func():
			_push_box_sliding = false
			if _push_box:
				_spawn_water_ripple(_push_box.position, 0.0, 2.2, 0.45)
		)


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
		if k.physical_keycode == KEY_E:
			_try_push_box_short_step()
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
	if _wisp_halo:
		_wisp_halo.rotation.y += delta * 1.6
		_wisp_halo.rotation.x = sin(_wisp_bob_t * 1.4) * 0.35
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
	_update_ripples(delta)
	_update_wisp(delta)

	if _fp_cam:
		_fp_cam.rotation = Vector3(_pitch, _yaw, 0.0)

	match _phase:
		Phase.FIREFLY_AWAKEN:
			var foot_u := clampf((_phase_t - 0.85) / 1.85, 0.0, 1.0)
			if _foot_light:
				_foot_light.light_energy = 2.6 * foot_u
			if _foot_ring_mat:
				_foot_ring_mat.albedo_color.a = 0.15 * foot_u
				_foot_ring_mat.emission_energy_multiplier = 0.50 * foot_u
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
			# Beat 1 (0.00 - 0.50s): Stillness as Light & Player stop beneath the Heaven Pillar.
			# Beat 2 (0.50s+): Loud horn! Camera locks & whips RIGHT (-90 deg); real kinematic sedan
			# accelerates from X = +62m (v0 = 22 m/s, a = +7.5 m/s²) straight into player!
			if _phase_t >= 0.50 and not _car_horn_fired:
				_car_horn_fired = true
				_car_x = CAR_INIT_X
				_car_vel = CAR_INIT_VEL
				if _car_root:
					_car_root.visible = true
					_car_root.position = Vector3(_car_x, 2.01, _player.position.z)
				if _horn_player and DisplayServer.get_name() != "headless" and _horn_player.stream != null:
					_horn_player.play()

			if _phase_t >= 0.50 and not _car_impact_fired:
				var whip_u := clampf((_phase_t - 0.50) / 0.52, 0.0, 1.0)
				var ease_u := 1.0 - pow(1.0 - whip_u, 3.0)
				_yaw = lerp_angle(_crash_start_yaw, -PI * 0.5, ease_u)
				_pitch = lerpf(_crash_start_pitch, -0.02, ease_u)

				# Real kinematic physics: v = v0 + a*t, x -= v*dt!
				_car_vel += CAR_ACCEL * delta
				_car_x -= _car_vel * delta
				if _car_root:
					var susp_bob := sin(_phase_t * 34.0) * 0.03
					_car_root.position = Vector3(_car_x, 2.01 + susp_bob, _player.position.z)
				var wheel_spin := (_car_vel / 0.36) * delta
				for w in _car_wheels:
					if is_instance_valid(w):
						w.rotation.z += wheel_spin

				var proximity := clampf(1.0 - (_car_x / CAR_INIT_X), 0.0, 1.0)
				if _fp_cam:
					var shake := pow(proximity, 2.4) * 0.16
					_fp_cam.h_offset = randf_range(-shake, shake)
					_fp_cam.v_offset = randf_range(-shake, shake)
				if _flash_rect:
					_flash_rect.color.a = clampf((proximity - 0.68) / 0.30, 0.0, 0.96)

				if _car_x <= 2.45:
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


func _is_standing_on_water() -> bool:
	if _player == null or not _player.is_on_floor():
		return false
	var py := _player.position.y
	var pz := _player.position.z
	# Pitch-black chasm has NO water!
	if pz < -53.8 and pz > -57.0:
		return false
	# Lower mirror water (Y ~ 0.0) or Upper mirror water deck (Y ~ 2.0)
	return (absf(py) < 0.22) or (absf(py - 2.0) < 0.22 and pz <= -74.0)


func _physics_process(delta: float) -> void:
	if not _active or _finished or _player == null:
		return
	if _phase != Phase.PLAYING_TUTORIAL:
		return

	if _ripple_step_cd > 0.0:
		_ripple_step_cd = maxf(_ripple_step_cd - delta, 0.0)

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

	# Spawn luminous water ripples on every step & landing on the Limbo water!
	var on_floor_now := _player.is_on_floor()
	var on_water := _is_standing_on_water()
	var water_y := 2.01 if _player.position.y > 1.2 else 0.0
	if not _was_on_floor and on_floor_now and on_water:
		_spawn_water_ripple(_player.position, water_y, 2.7, 0.72)
	elif on_water and Vector2(_player.velocity.x, _player.velocity.z).length() > 0.6 and _ripple_step_cd <= 0.0:
		_ripple_step_cd = 0.28 if want_sprint else 0.42
		_spawn_water_ripple(_player.position, water_y, 1.95 if want_sprint else 1.55, 0.54)
	_was_on_floor = on_floor_now

	# Stage 5: Show "[E] Đẩy hộp" prompt ONLY (NO [W] auto-push!)
	if _stage >= 4 and _push_box and _push_box.position.z > -73.30:
		var dx := absf(_player.position.x - _push_box.position.x)
		var dz := _player.position.z - _push_box.position.z
		var near_back := dx <= 1.25 and dz >= 0.40 and dz <= 2.10 and _player.position.y < 0.75
		if _push_hint_lbl:
			_push_hint_lbl.visible = near_back
	elif _push_hint_lbl:
		_push_hint_lbl.visible = false

	# Keep player gently within playable corridor width so they don't wander off forever into the water
	_player.position.x = clampf(_player.position.x, -6.5, 6.5)

	# Fall into pitch-black abyss -> instant respawn + random encouraging narrator cue!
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

	if _stage == 0 and pz <= -14.5:
		_stage = 1
		_checkpoint_pos = Vector3(0.0, 0.15, -17.5)
		_set_wisp_target(Vector3(0.0, 2.55, -31.6), 9.5, 1.12)
		_play_voice_cue("prologue_space")

	elif _stage == 1 and pz <= -31.0 and py >= 0.95:
		_stage = 2
		_checkpoint_pos = Vector3(0.0, 0.15, -39.5)
		_set_wisp_target(Vector3(0.0, 0.72, -51.0), 8.8, 1.16)
		_play_voice_cue("prologue_shift")

	elif _stage == 2 and pz <= -49.0:
		_stage = 3
		_checkpoint_pos = Vector3(0.0, 0.15, -51.5)
		_in_sprint_gap_zone = true
		_set_wisp_target(Vector3(0.0, 1.45, -60.5), 11.5, 1.22)
		_play_voice_cue("prologue_ctrl")

	elif _stage == 3 and pz <= -57.5:
		_stage = 4
		_in_sprint_gap_zone = false
		_checkpoint_pos = Vector3(0.0, 0.15, -59.0)
		_set_wisp_target(Vector3(0.0, 3.35, -75.8), 9.0, 1.18)
		_play_voice_cue("prologue_push_box")

	elif _stage == 4 and pz <= -74.2 and py >= 1.85:
		_stage = 5
		_checkpoint_pos = Vector3(0.0, 2.15, -75.5)
		_set_wisp_target(Vector3(0.0, 3.30, -112.0), 5.2, 1.25)
		_play_voice_cue("prologue_final_chase")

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
