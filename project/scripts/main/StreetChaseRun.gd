extends Node3D
## ============================================================================
## StreetChaseRun — Act 2 Parisian Night Treadmill Chase Sequence
## ============================================================================
## - Uses the REAL MousePlayer.tscn (exact same WASD/Space/Ctrl/Shift controls
##   and exact same CameraRig zoom/FOV/pitch as Act 0 & Act 1!).
## - Treadmill mechanic: Parisian street, streetlamps, obstacles & cars scroll
##   past along +Z while Mouse runs on the sidewalk with a gentle +Z belt drift.
## - Exact lighting, night_sky_vintage shader, and Noir textures copied from
##   Kitchen_Greybox.tscn & RestaurantMapBuilder.gd.
## - Scripted Chef chases behind Mouse (behind CameraRig -> NEVER blocks view!).
## - Real 3D meshes (KayKit crate & stool, trash can, potted plant, barrel,
##   vintage Parisian cars with working SpotLight3D headlights).
## ============================================================================

signal chase_won
signal chase_lost(reason: String)

const MOUSE_PLAYER_SCENE: PackedScene = preload("res://scenes/player/MousePlayer.tscn")
const NIGHT_SKY_SHADER: Shader = preload("res://shaders/night_sky_vintage.gdshader")
const INWARD_OUTLINE_SHADER: Shader = preload("res://shaders/sprite_ink_outline.gdshader")

enum ChasePhase {
	PREP_FREE,       # 5.0s free orientation on Parisian sidewalk (belt stopped, Chef hidden)
	CHEF_APPEAR,     # 2.2s camera locked behind Mouse -> Chef slides out yelling "HEYYY!!"
	RUN_FLASH,       # 0.85s red screen strobe + giant "RUN!!" + camera whips forward
	GRACE_RUN,       # 5.0s head-start ramp-up (cannot die to Chef during these 5s!)
	ACTIVE_CHASE,    # 26.0s full treadmill chase!
	VICTORY_OUTRO,   # Bright flash -> dark screen -> Chef exhausted panting -> Ending!
}

const PREP_DURATION: float = 5.0
const CHEF_APPEAR_DURATION: float = 2.75
const CHEF_IDLE_BEAT_DURATION: float = 0.95
const RUN_FLASH_DURATION: float = 0.65
const GRACE_RUN_DURATION: float = 5.0
const RUN_DURATION: float = 26.0
const BASE_SCROLL_SPEED: float = 6.2
const MAX_SCROLL_SPEED: float = 8.4
const BASE_TREADMILL_DRIFT: float = 2.05
const MAX_TREADMILL_DRIFT: float = 2.60

const SIDEWALK_MIN_X: float = -1.95
const CAR_LANE_X: float = 1.78
const INSTANT_TRAFFIC_X: float = 2.25
const MOUSE_MIN_Z: float = -3.4
const MOUSE_MAX_Z: float = 3.6

var _phase: ChasePhase = ChasePhase.PREP_FREE
var _phase_t: float = 0.0
var _elapsed: float = 0.0
var _active: bool = false
var _ended: bool = false
var _anim_t: float = 0.0
var _footstep_timer: float = 0.0
var _saved_cam_yaw: float = 0.0

var _mouse: MouseController = null
var _chef_sprite: Sprite3D = null
var _chef_z: float = 8.5
var _chef_x: float = 0.0
var _hit_invuln: float = 0.0

var _tiles: Array[Node3D] = []
var _obstacles: Array[Node3D] = []
var _cars: Array[Node3D] = []
var _thrown_items: Array[Dictionary] = []
var _bouncing_debris: Array[Dictionary] = []
var _smoke_puffs: Array[Dictionary] = []
var _obs_spawn_timer: float = 1.15
var _trash_wall_timer: float = 6.2
var _car_spawn_timer: float = 0.65
var _throw_timer: float = 2.6

var _hud_layer: CanvasLayer = null
var _progress_bar: ProgressBar = null
var _stamina_title_lbl: Label = null
var _hint_lbl: Label = null
var _danger_vignette: ColorRect = null
var _border_rects: Array[ColorRect] = []
var _run_flash_rect: ColorRect = null
var _outro_fade_rect: ColorRect = null
var _center_shout_lbl: Label = null
var _voice_player: AudioStreamPlayer = null
var _chase_bgm_player: AudioStreamPlayer = null
var _impact_sfx_player: AudioStreamPlayer = null
var _impact_sfx_stream: AudioStream = null
var _outro_voice_fired: bool = false
var _chef_run_cols: int = 4
var _chef_idle_tex: Texture2D = null
var _chef_run_tex: Texture2D = null
var _chef_mat: ShaderMaterial = null
var _chef_charge_started: bool = false

# Shared Parisian Noir materials (copied from RestaurantMapBuilder.gd)
var _mat_sidewalk: StandardMaterial3D
var _mat_road: StandardMaterial3D
var _mat_brick: StandardMaterial3D
var _mat_roof: StandardMaterial3D
var _mat_curb: StandardMaterial3D
var _mat_stripe: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_wood_warm: StandardMaterial3D
var _mat_cast_iron: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_bulb_glow: StandardMaterial3D
var _mat_win_glow: StandardMaterial3D
var _mat_win_dark: StandardMaterial3D
var _mat_trash_can: StandardMaterial3D
var _mat_trash_bag: StandardMaterial3D
var _mat_terracotta: StandardMaterial3D
var _mat_leaf: StandardMaterial3D
var _mat_tire: StandardMaterial3D
var _mat_hubcap: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_headlight: StandardMaterial3D
var _mat_taillight: StandardMaterial3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if get_tree():
		get_tree().paused = false
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state") and int(gm.get("current_state")) != gm.GameState.PLAYING:
		gm.set_state(gm.GameState.PLAYING)
	_init_materials()
	_build_chase_environment()
	_build_static_treadmill_colliders()
	_build_looping_street()
	_build_real_mouse_and_chef()
	_build_chase_hud()
	_active = true


func _make_tex_mat(tex_path: String, tint: Color, roughness: float, metallic: float, triplanar_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex:
			m.albedo_texture = tex
			m.uv1_triplanar = true
			m.uv1_world_triplanar = false
			m.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
	return m


func _make_mat(col: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	return m


func _init_materials() -> void:
	_mat_sidewalk = _make_tex_mat("res://assets/textures/sidewalk_stone_grey.png", Color(0.92, 0.94, 0.96), 0.86, 0.0, 0.55)
	_mat_road = _make_tex_mat("res://assets/textures/alley_asphalt_noir.png", Color(0.78, 0.80, 0.85), 0.90, 0.0, 0.28)
	_mat_brick = _make_tex_mat("res://assets/textures/alley_brick_noir.png", Color(0.92, 0.93, 0.96), 0.88, 0.0, 0.52)
	_mat_roof = _make_tex_mat("res://assets/textures/roof_slate_dark.png", Color(0.94, 0.95, 0.98), 0.84, 0.05, 0.65)
	_mat_curb = _make_mat(Color(0.56, 0.57, 0.59), 0.88, 0.0)
	_mat_stripe = _make_mat(Color(0.82, 0.80, 0.68), 0.70, 0.0)
	_mat_wood_dark = _make_mat(Color(0.22, 0.14, 0.09), 0.84, 0.0)
	_mat_wood_warm = _make_mat(Color(0.45, 0.28, 0.16), 0.80, 0.0)
	_mat_cast_iron = _make_mat(Color(0.14, 0.15, 0.17), 0.50, 0.72)
	_mat_brass = _make_mat(Color(0.68, 0.54, 0.26), 0.35, 0.78)

	_mat_bulb_glow = _make_mat(Color(1.0, 0.92, 0.65), 0.20, 0.0)
	_mat_bulb_glow.emission_enabled = true
	_mat_bulb_glow.emission = Color(1.0, 0.86, 0.48)
	_mat_bulb_glow.emission_energy_multiplier = 2.6

	_mat_win_glow = _make_mat(Color(0.92, 0.80, 0.52), 0.25, 0.0)
	_mat_win_glow.emission_enabled = true
	_mat_win_glow.emission = Color(0.90, 0.76, 0.45)
	_mat_win_glow.emission_energy_multiplier = 0.85

	_mat_win_dark = _make_mat(Color(0.08, 0.09, 0.13), 0.20, 0.15)
	_mat_trash_can = _make_mat(Color(0.34, 0.36, 0.40), 0.45, 0.72)
	_mat_trash_bag = _make_mat(Color(0.08, 0.08, 0.10), 0.42, 0.08)
	_mat_terracotta = _make_mat(Color(0.72, 0.34, 0.18), 0.78, 0.0)
	_mat_leaf = _make_mat(Color(0.22, 0.46, 0.18), 0.72, 0.0)
	_mat_tire = _make_mat(Color(0.07, 0.07, 0.08), 0.90, 0.0)
	_mat_hubcap = _make_mat(Color(0.76, 0.78, 0.82), 0.30, 0.85)
	_mat_glass = _make_mat(Color(0.14, 0.20, 0.28), 0.12, 0.45)

	_mat_headlight = _make_mat(Color(1.0, 0.96, 0.78), 0.15, 0.0)
	_mat_headlight.emission_enabled = true
	_mat_headlight.emission = Color(1.0, 0.94, 0.68)
	_mat_headlight.emission_energy_multiplier = 3.2

	_mat_taillight = _make_mat(Color(0.95, 0.14, 0.12), 0.15, 0.0)
	_mat_taillight.emission_enabled = true
	_mat_taillight.emission = Color(1.0, 0.16, 0.12)
	_mat_taillight.emission_energy_multiplier = 2.4


func _build_chase_environment() -> void:
	# Reuse Kitchen_Greybox's identical Parisian Night WorldEnvironment when hosted inside Main.tscn
	# (avoids Godot's duplicate-WorldEnvironment warning); create it if running StreetChaseRun standalone!
	if get_tree() == null or get_tree().root.find_child("WorldEnvironment", true, false) == null:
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

		var e := Environment.new()
		e.background_mode = Environment.BG_SKY
		e.sky = sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.24, 0.27, 0.34, 1.0)
		e.ambient_light_energy = 0.36
		e.tonemap_mode = Environment.TONE_MAPPER_ACES
		e.glow_enabled = true
		e.glow_intensity = 0.72
		e.glow_bloom = 0.22
		e.fog_enabled = true
		e.fog_mode = Environment.FOG_MODE_DEPTH
		e.fog_light_color = Color(0.06, 0.07, 0.10, 1.0)
		e.fog_density = 0.40
		e.fog_sky_affect = 0.06
		e.fog_depth_begin = 14.0
		e.fog_depth_end = 52.0
		if OS.has_feature("web"):
			e.background_energy_multiplier = 0.22
			e.ambient_light_energy = 0.16
			e.fog_light_color = Color(0.012, 0.015, 0.024, 1.0)
			e.tonemap_exposure = 0.85

		var env := WorldEnvironment.new()
		env.name = "ChaseWorldEnvironment"
		env.environment = e
		add_child(env)

	# Exact copy of Kitchen_Greybox.tscn's Moonlight DirectionalLight3D!
	var dir_l := DirectionalLight3D.new()
	dir_l.name = "ChaseMoonLight"
	dir_l.position = Vector3(0.0, 14.0, 0.0)
	dir_l.basis = Basis(
		Vector3(0.866025, 0.0, -0.5),
		Vector3(-0.353553, 0.707107, -0.612372),
		Vector3(0.353553, 0.707107, 0.612372)
	)
	dir_l.light_color = Color(0.58, 0.66, 0.84, 1.0)
	dir_l.light_energy = 0.34
	dir_l.shadow_enabled = true
	dir_l.shadow_bias = 0.06
	dir_l.directional_shadow_max_distance = 55.0
	add_child(dir_l)

func _build_static_treadmill_colliders() -> void:
	# Rock-solid static floor & left building wall so MousePlayer runs & jumps with real physics!
	var floor_body := StaticBody3D.new()
	floor_body.name = "TreadmillFloorCollider"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var fshape := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(14.0, 0.4, 24.0)
	fshape.shape = fbox
	fshape.position = Vector3(3.0, -0.2, 0.0)
	floor_body.add_child(fshape)

	# Left Parisian wall collider (keeps Mouse on sidewalk)
	var lwall := CollisionShape3D.new()
	var lwbox := BoxShape3D.new()
	lwbox.size = Vector3(0.5, 5.0, 24.0)
	lwall.shape = lwbox
	lwall.position = Vector3(-2.35, 2.5, 0.0)
	floor_body.add_child(lwall)

	add_child(floor_body)


func _add_vbox(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_vcyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_looping_street() -> void:
	# 8 seamless 12m Parisian night street segments (96m loop!)
	for i in 8:
		var seg := Node3D.new()
		seg.name = "StreetSeg_%d" % i
		seg.position = Vector3(0.0, 0.0, 12.0 - float(i) * 12.0)
		add_child(seg)

		# 1. Stone Sidewalk (X: -2.15 .. +1.70, top Y = 0.0)
		_add_vbox(seg, Vector3(-0.22, -0.11, 0.0), Vector3(3.86, 0.22, 12.02), _mat_sidewalk)
		# Clean stone curb separating sidewalk from asphalt road
		_add_vbox(seg, Vector3(1.74, -0.09, 0.0), Vector3(0.16, 0.22, 12.02), _mat_curb)

		# 2. Night Street Asphalt (X: +1.80 .. +9.80, slightly lower than sidewalk)
		_add_vbox(seg, Vector3(5.80, -0.18, 0.0), Vector3(8.0, 0.20, 12.02), _mat_road)
		# Dashed road center lines
		for sz_off: float in [-4.0, 0.0, 4.0]:
			_add_vbox(seg, Vector3(5.40, -0.075, sz_off), Vector3(0.20, 0.015, 2.1), _mat_stripe)

		# 3. Across-Street Sidewalk & Noir Parisian Buildings (X > +9.8)
		_add_vbox(seg, Vector3(10.55, -0.09, 0.0), Vector3(1.5, 0.22, 12.02), _mat_sidewalk)
		var bh_right := 7.2 + float(i % 2) * 1.1
		_add_vbox(seg, Vector3(13.6, bh_right * 0.5, 0.0), Vector3(4.8, bh_right, 11.75), _mat_brick)
		_add_vbox(seg, Vector3(13.2, bh_right + 0.30, 0.0), Vector3(5.4, 0.32, 12.0), _mat_roof, Vector3(0.0, 0.0, 12.0))
		for wz_r: float in [-3.4, 0.0, 3.4]:
			for wy_r: float in [2.35, 4.75]:
				var lit_r := ((i + int(wy_r) + int(wz_r)) % 2 == 0)
				_add_vbox(seg, Vector3(11.18, wy_r, wz_r), Vector3(0.10, 1.32, 1.12), _mat_wood_dark)
				_add_vbox(seg, Vector3(11.14, wy_r, wz_r), Vector3(0.06, 1.10, 0.92), _mat_win_glow if lit_r else _mat_win_dark)

		# 4. Left Restaurant / Parisian Building Facade (X = -2.35) with Timber Pilasters, Windows & Roof Eave!
		_add_vbox(seg, Vector3(-3.85, 3.1, 0.0), Vector3(3.4, 6.2, 12.02), _mat_brick)
		_add_vbox(seg, Vector3(-2.35, 5.95, 0.0), Vector3(1.65, 0.22, 12.04), _mat_roof, Vector3(0.0, 0.0, -18.0))
		for pz: float in [-4.0, 0.0, 4.0]:
			_add_vbox(seg, Vector3(-2.12, 3.1, pz), Vector3(0.14, 6.2, 0.24), _mat_wood_dark)
		for wz_l: float in [-3.0, 3.0]:
			var lit_l := ((i + (1 if wz_l > 0.0 else 0)) % 2 == 0)
			for wy_l: float in [2.3, 4.35]:
				_add_vbox(seg, Vector3(-2.12, wy_l, wz_l), Vector3(0.08, 1.30, 1.14), _mat_wood_dark)
				_add_vbox(seg, Vector3(-2.09, wy_l, wz_l), Vector3(0.05, 1.10, 0.94), _mat_win_glow if lit_l else _mat_win_dark)
				_add_vbox(seg, Vector3(-2.04, wy_l - 0.67, wz_l), Vector3(0.18, 0.09, 1.24), _mat_wood_warm)

		# 5. Tall Vintage Parisian Streetlamp on the Sidewalk Edge (copied from RestaurantMapBuilder!)
		_add_vcyl(seg, Vector3(1.42, 2.25, 0.0), 0.055, 0.095, 4.5, _mat_cast_iron)
		_add_vbox(seg, Vector3(1.68, 4.42, 0.0), Vector3(0.68, 0.08, 0.08), _mat_cast_iron)
		_add_vcyl(seg, Vector3(1.96, 4.28, 0.0), 0.10, 0.28, 0.22, _mat_brass)
		_add_vcyl(seg, Vector3(1.96, 4.15, 0.0), 0.085, 0.085, 0.12, _mat_bulb_glow)

		# Warm SpotLight3D illuminating BOTH the sidewalk AND the asphalt road!
		var lamp_spot := SpotLight3D.new()
		lamp_spot.position = Vector3(1.82, 4.08, 0.0)
		lamp_spot.rotation_degrees = Vector3(-86.0, 0.0, 0.0)
		lamp_spot.light_color = Color(1.0, 0.80, 0.38)
		lamp_spot.light_energy = 5.4
		lamp_spot.spot_range = 16.5
		lamp_spot.spot_angle = 78.0
		lamp_spot.spot_attenuation = 1.15
		lamp_spot.shadow_enabled = false
		seg.add_child(lamp_spot)

		# Soft warm sidewalk fill light on alternating segments so obstacles pop clearly
		if i % 2 == 0:
			var fill := OmniLight3D.new()
			fill.position = Vector3(-0.35, 2.55, 2.5)
			fill.light_color = Color(1.0, 0.84, 0.54)
			fill.light_energy = 1.65
			fill.omni_range = 7.5
			fill.omni_attenuation = 1.35
			fill.shadow_enabled = false
			seg.add_child(fill)

		_tiles.append(seg)


func _build_real_mouse_and_chef() -> void:
	# 1. Instantiate REAL MousePlayer.tscn — exact same controls, zoom & CameraRig as Act 0 & Act 1!
	var mp := MOUSE_PLAYER_SCENE.instantiate() as MouseController
	mp.name = "ChaseMousePlayer"
	mp.position = Vector3(-0.15, 0.06, 0.0)
	# Belt starts STOPPED during the 5s free orientation phase!
	mp.treadmill_drift_z = 0.0
	mp.infinite_sprint_stamina = true
	mp.enable_landing_brake = false
	add_child(mp)
	_mouse = mp

	# Aim MousePlayer's CameraRig straight down the street (-Z) keeping exact Act 0/1 zoom & pitch!
	if _mouse.billboard_sprite:
		_mouse.billboard_sprite.facing_angle_rad = PI
	if _mouse.camera_rig:
		_mouse.camera_rig._yaw = 0.0
		_mouse.camera_rig._pitch = deg_to_rad(_mouse.camera_rig.fixed_pitch_deg)
		if _mouse.camera_rig.camera:
			_mouse.camera_rig.camera.current = true
		if _mouse.camera_rig.has_method("reset_input_locks"):
			_mouse.camera_rig.reset_input_locks()
		if _mouse.camera_rig.has_method("sync_mouse_capture_state"):
			_mouse.camera_rig.call_deferred("sync_mouse_capture_state")

	# 2. Scripted Chasing Chef using real chef_idle_8dir.png + chef_run_5dir.png grounded FLUSH at Y = 0.0!
	_chef_sprite = Sprite3D.new()
	_chef_sprite.name = "ScriptedChasingChef"
	_chef_z = 11.5
	_chef_x = -0.15
	_chef_sprite.position = Vector3(_chef_x, 0.0, _chef_z)
	_chef_sprite.offset = Vector2(0.0, 248.0)
	_chef_sprite.pixel_size = 0.0074
	_chef_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_chef_sprite.shaded = false
	_chef_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_chef_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_chef_sprite.visible = false
	var idle_tex_path := "res://assets/sprites/chef_idle_8dir.png"
	if ResourceLoader.exists(idle_tex_path):
		_chef_idle_tex = load(idle_tex_path) as Texture2D
	var run_tex_path := "res://assets/sprites/chef_run_5dir.png"
	if not ResourceLoader.exists(run_tex_path):
		run_tex_path = "res://assets/sprites/chef_walk_5dir.png"
	if ResourceLoader.exists(run_tex_path):
		_chef_run_tex = load(run_tex_path) as Texture2D
		if _chef_run_tex:
			var sz := _chef_run_tex.get_size()
			_chef_run_cols = clampi(int(roundf(sz.x / maxf(sz.y / 5.0, 1.0))), 4, 8)
	_chef_mat = ShaderMaterial.new()
	_chef_mat.shader = INWARD_OUTLINE_SHADER
	_chef_mat.set_shader_parameter("inward_px", 1.85)
	_chef_mat.set_shader_parameter("modulate_color", Color.WHITE)
	_chef_sprite.material_override = _chef_mat
	_set_chef_sprite_mode(false)
	add_child(_chef_sprite)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "ChefHeyVoicePlayer"
	_voice_player.bus = &"Voice"
	_voice_player.volume_db = 3.0
	add_child(_voice_player)

	_chase_bgm_player = AudioStreamPlayer.new()
	_chase_bgm_player.name = "ChaseTenseBGMPlayer"
	_chase_bgm_player.bus = &"BGM"
	_chase_bgm_player.volume_db = -4.5
	add_child(_chase_bgm_player)

	_impact_sfx_player = AudioStreamPlayer.new()
	_impact_sfx_player.name = "HeavyImpactSFXPlayer"
	_impact_sfx_player.bus = &"SFX"
	_impact_sfx_player.volume_db = 1.5
	add_child(_impact_sfx_player)
	var impact_ogg := "res://assets/audio/sfx/heavy_throw_impact.ogg"
	if ResourceLoader.exists(impact_ogg):
		_impact_sfx_stream = load(impact_ogg) as AudioStream
	elif FileAccess.file_exists(impact_ogg):
		_impact_sfx_stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(impact_ogg))

	call_deferred("_play_subconscious_cue", "act2_street_prep")


func _play_subconscious_cue(cue_id: String) -> void:
	var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
	if svs == null and get_tree() and get_tree().root:
		svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
	if svs and svs.has_method("play_cue"):
		svs.call("play_cue", cue_id, false)


func _start_chase_bgm() -> void:
	if _chase_bgm_player == null or DisplayServer.get_name() == "headless":
		return
	var epic_mp3 := "res://assets/audio/bgm/chase_bgm_epic.mp3"
	if ResourceLoader.exists(epic_mp3):
		var s := load(epic_mp3) as AudioStreamMP3
		if s != null:
			s.loop = true
			_chase_bgm_player.stream = s
			_chase_bgm_player.play()
			return
	if FileAccess.file_exists(epic_mp3):
		var mp3 := AudioStreamMP3.load_from_file(ProjectSettings.globalize_path(epic_mp3))
		if mp3 != null:
			mp3.loop = true
			_chase_bgm_player.stream = mp3
			_chase_bgm_player.play()
			return
	var wav_path := "res://assets/audio/bgm/chase_bgm_tense.wav"
	if ResourceLoader.exists(wav_path):
		var sw := load(wav_path) as AudioStreamWAV
		if sw != null:
			sw.loop_mode = AudioStreamWAV.LOOP_FORWARD
			_chase_bgm_player.stream = sw
			_chase_bgm_player.play()
			return
	if FileAccess.file_exists(wav_path):
		var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(wav_path))
		if wav != null:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
			_chase_bgm_player.stream = wav
			_chase_bgm_player.play()


func _play_heavy_impact_sfx(pitch: float = 1.0, vol_offset: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _impact_sfx_player != null and _impact_sfx_stream != null:
		_impact_sfx_player.stream = _impact_sfx_stream
		_impact_sfx_player.pitch_scale = pitch
		_impact_sfx_player.volume_db = 1.5 + vol_offset
		_impact_sfx_player.play()
		return
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("prop_crash", -1.5 + vol_offset, pitch)


func _play_chef_hey_voice() -> void:
	if _voice_player == null:
		return
	var res_path := "res://assets/audio/voice/chef_chase_hey.mp3"
	if FileAccess.file_exists(res_path):
		var mp3 := AudioStreamMP3.load_from_file(ProjectSettings.globalize_path(res_path))
		if mp3 != null:
			_voice_player.stream = mp3
			if DisplayServer.get_name() != "headless":
				_voice_player.play()
			return
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("chef_alert", -1.0, 1.0)


func _build_chase_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 18
	add_child(_hud_layer)

	# Subtle red edge vignette when Chef closes in
	_danger_vignette = ColorRect.new()
	_danger_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_vignette.color = Color(0.85, 0.05, 0.05, 0.0)
	_hud_layer.add_child(_danger_vignette)

	# Crimson strobe overlay for the "RUN!!" flash phase
	_run_flash_rect = ColorRect.new()
	_run_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_run_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_run_flash_rect.color = Color(0.92, 0.04, 0.04, 0.0)
	_hud_layer.add_child(_run_flash_rect)

	# Big dramatic center label for "HEYYY!!" and "RUN!!"
	_center_shout_lbl = Label.new()
	_center_shout_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_center_shout_lbl.offset_left = -420.0
	_center_shout_lbl.offset_right = 420.0
	_center_shout_lbl.offset_top = -90.0
	_center_shout_lbl.offset_bottom = 90.0
	_center_shout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_shout_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_shout_lbl.add_theme_font_size_override("font_size", 86)
	_center_shout_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82, 1.0))
	_center_shout_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.01, 0.01, 1.0))
	_center_shout_lbl.add_theme_constant_override("outline_size", 14)
	_center_shout_lbl.visible = false
	_hud_layer.add_child(_center_shout_lbl)

	# 4 Pulsing Crimson Screen Border Strips (dramatic heartbeat flash during Active Chase!)
	_border_rects.clear()
	var border_specs := [
		[0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 26.0],   # Top
		[0.0, 1.0, 1.0, 1.0, 0.0, 0.0, -26.0, 0.0],  # Bottom
		[0.0, 0.0, 0.0, 1.0, 0.0, 26.0, 0.0, 0.0],   # Left
		[1.0, 1.0, 0.0, 1.0, -26.0, 0.0, 0.0, 0.0],  # Right
	]
	for bs in border_specs:
		var br := ColorRect.new()
		br.anchor_left = float(bs[0])
		br.anchor_right = float(bs[1])
		br.anchor_top = float(bs[2])
		br.anchor_bottom = float(bs[3])
		br.offset_left = float(bs[4])
		br.offset_right = float(bs[5])
		br.offset_top = float(bs[6])
		br.offset_bottom = float(bs[7])
		br.mouse_filter = Control.MOUSE_FILTER_IGNORE
		br.color = Color(0.92, 0.04, 0.04, 0.0)
		_hud_layer.add_child(br)
		_border_rects.append(br)

	# Victory Outro Bright -> Pitch-Black Fade Overlay
	_outro_fade_rect = ColorRect.new()
	_outro_fade_rect.name = "VictoryOutroFadeRect"
	_outro_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_outro_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outro_fade_rect.color = Color(1.0, 0.99, 0.95, 0.0)
	_outro_fade_rect.visible = false
	_hud_layer.add_child(_outro_fade_rect)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	vbox.offset_left = 180
	vbox.offset_right = -180
	vbox.offset_top = 20
	vbox.offset_bottom = 110
	vbox.add_theme_constant_override("separation", 4)
	_hud_layer.add_child(vbox)

	_hint_lbl = Label.new()
	_hint_lbl.text = ""
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 16)
	_hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65, 1.0))
	vbox.add_child(_hint_lbl)

	_stamina_title_lbl = Label.new()
	_stamina_title_lbl.text = "CHEF STAMINA"
	_stamina_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamina_title_lbl.add_theme_font_size_override("font_size", 14)
	_stamina_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.34, 0.95))
	_stamina_title_lbl.visible = false
	vbox.add_child(_stamina_title_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = RUN_DURATION
	_progress_bar.value = RUN_DURATION
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 16)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.92, 0.24, 0.16, 0.95)
	fill_sb.set_corner_radius_all(4)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.08, 0.08, 0.10, 0.72)
	bg_sb.set_corner_radius_all(4)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.visible = false
	vbox.add_child(_progress_bar)

	# 2x-Sized Bottom-Left "Act 2" Black Banner swiping Left -> Right!
	var pan := PanelContainer.new()
	pan.anchor_left = 0.0
	pan.anchor_right = 0.0
	pan.anchor_top = 1.0
	pan.anchor_bottom = 1.0
	pan.offset_left = -520.0
	pan.offset_right = -20.0
	pan.offset_top = -152.0
	pan.offset_bottom = -38.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.02, 0.02, 0.02, 0.94)
	bsb.content_margin_left = 48.0
	bsb.content_margin_right = 56.0
	bsb.content_margin_top = 18.0
	bsb.content_margin_bottom = 18.0
	pan.add_theme_stylebox_override("panel", bsb)
	_hud_layer.add_child(pan)
	var act2_lbl := Label.new()
	act2_lbl.text = "Act 2"
	act2_lbl.add_theme_font_size_override("font_size", 52)
	act2_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	pan.add_child(act2_lbl)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(pan, "offset_left", 28.0, 0.60)
	tw.parallel().tween_property(pan, "offset_right", 390.0, 0.60)
	tw.tween_interval(2.5)
	tw.tween_property(pan, "offset_left", -520.0, 0.55)
	tw.parallel().tween_property(pan, "offset_right", -20.0, 0.55)


func _set_chef_sprite_mode(is_running: bool) -> void:
	if _chef_sprite == null:
		return
	if is_running and _chef_run_tex != null:
		_chef_sprite.texture = _chef_run_tex
		_chef_sprite.hframes = _chef_run_cols
		_chef_sprite.vframes = 5
		_chef_sprite.frame_coords = Vector2i(0, 0)
		if _chef_mat:
			_chef_mat.set_shader_parameter("sprite_tex", _chef_run_tex)
	elif _chef_idle_tex != null:
		_chef_sprite.texture = _chef_idle_tex
		_chef_sprite.hframes = 4
		_chef_sprite.vframes = 2
		_chef_sprite.frame_coords = Vector2i(0, 0)
		if _chef_mat:
			_chef_mat.set_shader_parameter("sprite_tex", _chef_idle_tex)
	elif _chef_run_tex != null:
		_chef_sprite.texture = _chef_run_tex
		_chef_sprite.hframes = _chef_run_cols
		_chef_sprite.vframes = 5
		_chef_sprite.frame_coords = Vector2i(0, 0)
		if _chef_mat:
			_chef_mat.set_shader_parameter("sprite_tex", _chef_run_tex)


func _enter_phase(next_phase: ChasePhase) -> void:
	_phase = next_phase
	_phase_t = 0.0
	match _phase:
		ChasePhase.CHEF_APPEAR:
			# Lock Mouse & CameraRig, swing camera behind Mouse: Beat 1 Chef stands IDLE far back, Beat 2 charges close yelling "HEYYY!!"
			_chef_charge_started = false
			_mouse.velocity = Vector3.ZERO
			_mouse.treadmill_drift_z = 0.0
			_mouse.set_physics_process(false)
			if _mouse.camera_rig:
				_saved_cam_yaw = _mouse.camera_rig._yaw
				_mouse.camera_rig.set_process_input(false)
			if _chef_sprite:
				_chef_sprite.visible = true
				_chef_x = clampf(_mouse.position.x, -1.35, 1.15)
				_chef_z = _mouse.position.z + 11.5
				_chef_sprite.position = Vector3(_chef_x, 0.0, _chef_z)
				_set_chef_sprite_mode(false)
				_chef_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
			if _center_shout_lbl:
				_center_shout_lbl.visible = false
			if _hint_lbl:
				_hint_lbl.text = ""
		ChasePhase.RUN_FLASH:
			# Red strobe + giant "RUN!!" + whip camera forward and unlock Mouse!
			if _center_shout_lbl:
				_center_shout_lbl.text = "RUN!!"
				_center_shout_lbl.add_theme_color_override("font_color", Color(1.0, 0.16, 0.14, 1.0))
				_center_shout_lbl.visible = true
			if _hint_lbl:
				var am_h1 := get_node_or_null("/root/AudioManager")
				var raw_h1: String = str(am_h1.call("tr_pair",
					"🏃 CHẠY NGAY!!  [W] + [Ctrl] Nước rút  •  [Space] Nhảy qua vật cản  •  TRÁNH LÀN XE!",
					"🏃 RUN NOW!!  [W] + [Ctrl] Sprint  •  [Space] Jump obstacles  •  AVOID CARS!"
				)) if (am_h1 and am_h1.has_method("tr_pair")) else "🏃 CHẠY NGAY!!  [W] + [Ctrl] Nước rút  •  [Space] Nhảy qua vật cản  •  TRÁNH LÀN XE!"
				_hint_lbl.text = str(am_h1.call("format_prompt_text", raw_h1)) if (am_h1 and am_h1.has_method("format_prompt_text")) else raw_h1
			if _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.55)
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("chef_alert", -2.0, 1.05)
		ChasePhase.GRACE_RUN:
			# Unlock full Mouse control + 5.0s head-start grace period!
			if _run_flash_rect:
				_run_flash_rect.color.a = 0.0
			if _center_shout_lbl:
				_center_shout_lbl.visible = false
			if _progress_bar:
				_progress_bar.visible = true
				_progress_bar.value = RUN_DURATION
			if _stamina_title_lbl:
				_stamina_title_lbl.visible = true
			_mouse.set_physics_process(true)
			if _mouse.camera_rig:
				_mouse.camera_rig._yaw = 0.0
				_mouse.camera_rig.set_process_input(true)
			_obs_spawn_timer = 1.6
		ChasePhase.ACTIVE_CHASE:
			if _hint_lbl:
				var am_h2 := get_node_or_null("/root/AudioManager")
				var raw_h2: String = str(am_h2.call("tr_pair",
					"🏃 ĐẦU BẾP ĐANG ĐUỔI SÁT LƯNG!!  [W/A/S/D] Chạy  •  [Ctrl] Nước rút  •  [Space] Nhảy  •  NÉ NGÔI SAO ĐỎ!",
					"🏃 THE CHEF IS RIGHT BEHIND YOU!!  [W/A/S/D] Run  •  [Ctrl] Sprint  •  [Space] Jump  •  DODGE RED STARS!"
				)) if (am_h2 and am_h2.has_method("tr_pair")) else "🏃 ĐẦU BẾP ĐANG ĐUỔI SÁT LƯNG!!  [W/A/S/D] Chạy  •  [Ctrl] Nước rút  •  [Space] Nhảy  •  NÉ NGÔI SAO ĐỎ!"
				_hint_lbl.text = str(am_h2.call("format_prompt_text", raw_h2)) if (am_h2 and am_h2.has_method("format_prompt_text")) else raw_h2
		ChasePhase.VICTORY_OUTRO:
			_outro_voice_fired = false
			_mouse.velocity = Vector3.ZERO
			_mouse.treadmill_drift_z = 0.0
			_mouse.set_physics_process(false)
			if _mouse.camera_rig:
				_mouse.camera_rig.set_process_input(false)
			if _chase_bgm_player and _chase_bgm_player.playing:
				_chase_bgm_player.stop()
			if _progress_bar: _progress_bar.visible = false
			if _stamina_title_lbl: _stamina_title_lbl.visible = false
			if _hint_lbl: _hint_lbl.text = ""
			for br in _border_rects:
				br.color.a = 0.0
			if _danger_vignette: _danger_vignette.color.a = 0.0
			if _outro_fade_rect:
				_outro_fade_rect.visible = true
				_outro_fade_rect.color = Color(1.0, 0.99, 0.95, 0.0)
				_outro_fade_rect.move_to_front()


func _physics_process(delta: float) -> void:
	if not _active or _ended or not is_instance_valid(_mouse):
		return

	_anim_t += delta
	_phase_t += delta
	if _hit_invuln > 0.0:
		_hit_invuln = maxf(_hit_invuln - delta, 0.0)

	# Keep Mouse bounded cleanly inside the sidewalk zone
	if _mouse.position.x < SIDEWALK_MIN_X:
		_mouse.position.x = SIDEWALK_MIN_X
	if _mouse.position.z < MOUSE_MIN_Z:
		_mouse.position.z = MOUSE_MIN_Z
		if _mouse.velocity.z < 0.0:
			_mouse.velocity.z = 0.0
	if _mouse.position.z > MOUSE_MAX_Z:
		_mouse.position.z = MOUSE_MAX_Z

	# Ambient Parisian traffic drives by in EVERY phase!
	_car_spawn_timer -= delta
	if _car_spawn_timer <= 0.0:
		_car_spawn_timer = randf_range(0.90, 1.75)
		_spawn_vintage_car()
	for j in range(_cars.size() - 1, -1, -1):
		var c := _cars[j]
		if not is_instance_valid(c):
			_cars.remove_at(j)
			continue
		var c_speed := float(c.get_meta("car_speed", 18.0))
		c.position.z += c_speed * delta
		if _phase == ChasePhase.GRACE_RUN or _phase == ChasePhase.ACTIVE_CHASE:
			var car_dz := absf(_mouse.position.z - c.position.z)
			var car_dx := absf(_mouse.position.x - c.position.x)
			if car_dz < 2.15 and car_dx < 1.15 and _mouse.position.x >= CAR_LANE_X:
				_play_car_hit_sfx()
				_finish_lost("ENDING_4_NO_RETURN")
				return
			elif car_dz < 1.8 and car_dx < 2.2 and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
				_mouse.camera_rig.add_trauma(0.05 * delta * 60.0)
		if c.position.z > 24.0 or c.position.z < -76.0:
			c.queue_free()
			_cars.remove_at(j)

	# === PHASE 1: 5.0s FREE ORIENTATION ===
	if _phase == ChasePhase.PREP_FREE:
		_mouse.treadmill_drift_z = 0.0
		if _mouse.position.x >= CAR_LANE_X - 0.12:
			_mouse.position.x = CAR_LANE_X - 0.12
		if _phase_t >= PREP_DURATION:
			_enter_phase(ChasePhase.CHEF_APPEAR)
		return

	# === PHASE 2: LOCK CAMERA BEHIND MOUSE -> BEAT 1 IDLE FAR -> BEAT 2 FULL SPRINT CLOSE + "HEYYY!!" ===
	if _phase == ChasePhase.CHEF_APPEAR:
		if _mouse.camera_rig:
			_mouse.camera_rig._yaw = lerp_angle(_mouse.camera_rig._yaw, PI, minf(delta * 9.5, 1.0))
			_mouse.camera_rig._pitch = lerpf(_mouse.camera_rig._pitch, deg_to_rad(-8.5), minf(delta * 7.0, 1.0))
		if _phase_t < CHEF_IDLE_BEAT_DURATION:
			# Beat 1: Chef stands completely stationary in true IDLE pose at far distance (zero running-in-place!)
			if _chef_sprite:
				_chef_z = _mouse.position.z + 11.5
				_chef_sprite.position = Vector3(_chef_x, 0.0, _chef_z)
		else:
			# Beat 2: Switch to RUN sprite and sprint continuously all the way to Z + 2.35 (never stops early!)
			if not _chef_charge_started:
				_chef_charge_started = true
				_set_chef_sprite_mode(true)
				if _center_shout_lbl:
					_center_shout_lbl.text = "HEYYY!!"
					_center_shout_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
					_center_shout_lbl.visible = true
				if _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
					_mouse.camera_rig.add_trauma(0.45)
				_play_chef_hey_voice()
				_start_chase_bgm()
				_play_subconscious_cue("act2_chef_behind")
			var charge_u := clampf((_phase_t - CHEF_IDLE_BEAT_DURATION) / maxf(CHEF_APPEAR_DURATION - CHEF_IDLE_BEAT_DURATION, 0.1), 0.0, 1.0)
			if _chef_sprite:
				_chef_z = lerpf(_mouse.position.z + 11.5, _mouse.position.z + 2.35, pow(charge_u, 1.12))
				_chef_sprite.position = Vector3(_chef_x, 0.0, _chef_z)
				_chef_sprite.frame_coords = Vector2i(int(_anim_t * 14.0) % _chef_run_cols, 0)
			_footstep_timer -= delta
			if _footstep_timer <= 0.0:
				_footstep_timer = 0.24
				var am_step := get_node_or_null("/root/AudioManager")
				if am_step and am_step.has_method("play_sfx_2d"):
					am_step.play_sfx_2d("chef_footstep", -4.0, randf_range(0.95, 1.08))
		if _phase_t >= CHEF_APPEAR_DURATION:
			_enter_phase(ChasePhase.RUN_FLASH)
		return

	# === PHASE 3: RED STROBE "RUN!!" + WHIP CAMERA FORWARD ===
	if _phase == ChasePhase.RUN_FLASH:
		var t_r := clampf(_phase_t / RUN_FLASH_DURATION, 0.0, 1.0)
		if _mouse.camera_rig:
			_mouse.camera_rig._yaw = lerp_angle(_mouse.camera_rig._yaw, 0.0, minf(delta * 14.0, 1.0))
			_mouse.camera_rig._pitch = lerpf(_mouse.camera_rig._pitch, deg_to_rad(_mouse.camera_rig.fixed_pitch_deg), minf(delta * 12.0, 1.0))
		if _chef_sprite:
			_chef_z = move_toward(_chef_z, _mouse.position.z + 2.05, delta * 0.65)
			_chef_sprite.position = Vector3(_chef_x, 0.0, _chef_z)
			_chef_sprite.frame_coords = Vector2i(int(_anim_t * 14.0) % _chef_run_cols, 0)
		if _run_flash_rect:
			var strobe := 0.42 if int(_phase_t * 14.0) % 2 == 0 else 0.10
			_run_flash_rect.color.a = strobe * (1.0 - t_r * 0.4)
		if _phase_t >= RUN_FLASH_DURATION:
			_enter_phase(ChasePhase.GRACE_RUN)
		return

	# === PHASE 6: VICTORY OUTRO (Bright White -> Pitch Black -> Chef Exhausted Panting -> Ending!) ===
	if _phase == ChasePhase.VICTORY_OUTRO:
		if _outro_fade_rect:
			if _phase_t < 1.1:
				var u := clampf(_phase_t / 1.1, 0.0, 1.0)
				_outro_fade_rect.color = Color(1.0, 0.99, 0.95, u)
			elif _phase_t < 2.0:
				var d := clampf((_phase_t - 1.1) / 0.9, 0.0, 1.0)
				_outro_fade_rect.color = Color(1.0 - d * 0.99, 0.99 - d * 0.98, 0.95 - d * 0.94, 1.0)
			else:
				_outro_fade_rect.color = Color(0.01, 0.01, 0.01, 1.0)
		if _phase_t >= 2.0 and not _outro_voice_fired:
			_outro_voice_fired = true
			_play_subconscious_cue("act2_chef_exhausted")
		if _phase_t >= 6.4:
			_ended = true
			_active = false
			chase_won.emit()
		return

	# === PHASE 4 (5.0s GRACE RUN) & PHASE 5 (ACTIVE 26.0s CHASE) ===
	var is_grace := (_phase == ChasePhase.GRACE_RUN)
	var scroll_speed := BASE_SCROLL_SPEED
	if is_grace:
		var ramp := clampf(_phase_t / GRACE_RUN_DURATION, 0.0, 1.0)
		scroll_speed = lerpf(1.8, BASE_SCROLL_SPEED, ramp)
		_mouse.treadmill_drift_z = lerpf(0.0, BASE_TREADMILL_DRIFT, ramp * ramp)
		if _hint_lbl:
			var left_s := maxi(ceili(GRACE_RUN_DURATION - _phase_t), 1)
			var am_h3 := get_node_or_null("/root/AudioManager")
			var raw_h3: String = str(am_h3.call("tr_pair",
				"🏃 CHẠY ĐI!! (%ds chuẩn bị)  [W] + [Ctrl] Nước rút  •  [Space] Nhảy  •  TRÁNH LÀN XE!" % left_s,
				"🏃 RUN!! (%ds head start)  [W] + [Ctrl] Sprint  •  [Space] Jump  •  AVOID CARS!" % left_s
			)) if (am_h3 and am_h3.has_method("tr_pair")) else ("🏃 CHẠY ĐI!! (%ds chuẩn bị)  [W] + [Ctrl] Nước rút  •  [Space] Nhảy  •  TRÁNH LÀN XE!" % left_s)
			_hint_lbl.text = str(am_h3.call("format_prompt_text", raw_h3)) if (am_h3 and am_h3.has_method("format_prompt_text")) else raw_h3
		if _phase_t >= GRACE_RUN_DURATION:
			_enter_phase(ChasePhase.ACTIVE_CHASE)
	else:
		_elapsed += delta
		# Depleting CHEF STAMINA bar (100% -> 0%)!
		if _progress_bar:
			_progress_bar.value = maxf(RUN_DURATION - _elapsed, 0.0)
		var progress_ratio := clampf(_elapsed / RUN_DURATION, 0.0, 1.0)
		scroll_speed = lerpf(BASE_SCROLL_SPEED, MAX_SCROLL_SPEED, progress_ratio)
		_mouse.treadmill_drift_z = lerpf(BASE_TREADMILL_DRIFT, MAX_TREADMILL_DRIFT, progress_ratio)

		# Chef periodically throws kitchen objects with flashing 8-point red star "!" + pip-pip-pip!
		_throw_timer -= delta
		if _throw_timer <= 0.0:
			_throw_timer = randf_range(3.0, 4.4)
			_spawn_chef_throw()

	if _update_thrown_items(delta, scroll_speed):
		return

	# 1. Stepping deep into the Car Lane = Instant hit!
	if _mouse.position.x >= INSTANT_TRAFFIC_X:
		_play_car_hit_sfx()
		_finish_lost("ENDING_4_NO_RETURN")
		return

	# 2. Scroll looping Parisian street segments
	for seg in _tiles:
		seg.position.z += scroll_speed * delta
		if seg.position.z > 18.0:
			seg.position.z -= 96.0

	# 3. Spawn & scroll real-mesh sidewalk obstacles + Multi-Tier Parkour Box Clusters + Periodic Full-Sidewalk Trash Pile Barricades!
	if not is_grace:
		_trash_wall_timer -= delta
		if _trash_wall_timer <= 0.0:
			_trash_wall_timer = randf_range(7.5, 9.5)
			_spawn_trash_pile_parkour()
			_obs_spawn_timer = maxf(_obs_spawn_timer, 1.95)

	_obs_spawn_timer -= delta
	if _obs_spawn_timer <= 0.0:
		_obs_spawn_timer = randf_range(1.25, 1.95) if is_grace else randf_range(1.15, 1.75)
		if not is_grace and randf() < 0.20:
			_spawn_parkour_box_cluster()
		else:
			_spawn_obstacle()

	for i in range(_obstacles.size() - 1, -1, -1):
		var ob := _obstacles[i]
		if not is_instance_valid(ob):
			_obstacles.remove_at(i)
			continue
		ob.position.z += scroll_speed * delta
		var dz := _mouse.position.z - ob.position.z
		var dx := absf(_mouse.position.x - ob.position.x)
		var ob_h := float(ob.get_meta("obs_height", 0.55))
		var ob_r := float(ob.get_meta("obs_radius", 0.42))
		if absf(dz) < ob_r + 0.14 and dx < ob_r + 0.10 and _mouse.position.y < ob_h - 0.08:
			_mouse.position.z += scroll_speed * delta * 0.85
			if _hit_invuln <= 0.0:
				_hit_invuln = 0.65
				if not is_grace:
					_chef_z = maxf(_chef_z - 0.65, _mouse.position.z + 0.55)
				if _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
					_mouse.camera_rig.add_trauma(0.32)
				_play_heavy_impact_sfx(randf_range(0.88, 1.02), -2.5)
		if ob.position.z > 10.0:
			ob.queue_free()
			_obstacles.remove_at(i)

	# 4. Update Scripted Chasing Chef (grounded FLUSH at Y = 0.0, closer & more menacing!)
	var desired_chef_z := clampf(_mouse.position.z + 2.25, 1.55, 4.40)
	if is_grace:
		_chef_z = move_toward(_chef_z, maxf(desired_chef_z, _mouse.position.z + 2.15), delta * 2.0)
	elif _mouse.position.z > 1.55:
		_chef_z = move_toward(_chef_z, _mouse.position.z + 0.45, delta * 1.95)
	else:
		_chef_z = move_toward(_chef_z, desired_chef_z, delta * 1.15)
	_chef_x = lerpf(_chef_x, clampf(_mouse.position.x, -1.55, 1.35), delta * 4.5)

	var gap := _chef_z - _mouse.position.z
	if not is_grace and gap <= 0.72:
		_finish_lost("ENDING_4_NO_RETURN")
		return

	if _chef_sprite:
		_chef_sprite.position = Vector3(_chef_x, 0.0, _chef_z)
		var cam := _mouse.camera_rig.camera if _mouse.camera_rig else null
		if cam:
			var cam_local_z := to_local(cam.global_position).z
			var row := 0 if cam_local_z < _chef_z else 4
			_chef_sprite.frame_coords = Vector2i(int(_anim_t * 13.0) % _chef_run_cols, row)
			var cam_dist := cam.global_position.distance_to(_chef_sprite.global_position + Vector3(0.0, 1.2, 0.0))
			var alpha := clampf((cam_dist - 0.65) / 0.85, 0.12, 1.0)
			_chef_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)

	_footstep_timer -= delta
	if _footstep_timer <= 0.0:
		_footstep_timer = 0.24
		var am_f := get_node_or_null("/root/AudioManager")
		if am_f and am_f.has_method("play_sfx_2d"):
			am_f.play_sfx_2d("chef_footstep", clampf(-12.0 + (3.0 - gap) * 3.0, -14.0, -2.0), randf_range(0.98, 1.12))

	# Pulsing Red Screen Border + Danger Vignette during Active Chase!
	var danger := 0.0 if is_grace else clampf((2.20 - gap) / 1.45, 0.0, 1.0)
	var border_pulse := 0.0 if is_grace else (0.18 + danger * 0.34) * (0.55 + 0.45 * sin(_anim_t * (8.5 + danger * 8.0)))
	for br in _border_rects:
		br.color.a = border_pulse
	if _danger_vignette:
		_danger_vignette.color.a = danger * (0.14 + 0.08 * sin(_anim_t * 14.0))

	# 5. Chef Stamina depleted -> Victory Outro Cutscene!
	if not is_grace and _elapsed >= RUN_DURATION:
		_enter_phase(ChasePhase.VICTORY_OUTRO)


func _spawn_chef_throw() -> void:
	# Spawn flashing 8-Pointed Red Star "!" FAR ahead so it scrolls toward Mouse like an obstacle!
	var tx := clampf(_mouse.position.x + randf_range(-0.55, 0.55), -1.35, 1.15)
	var start_z := -24.0

	var star := Node3D.new()
	star.name = "RedStarWarning"
	star.position = Vector3(tx, 0.03, start_z)
	add_child(star)

	var mat_star := StandardMaterial3D.new()
	mat_star.albedo_color = Color(1.0, 0.12, 0.10, 0.92)
	mat_star.emission_enabled = true
	mat_star.emission = Color(1.0, 0.14, 0.10)
	mat_star.emission_energy_multiplier = 2.6
	mat_star.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_star.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 8-pointed star = two crossed glowing red squares rotated 0° and 45°!
	for deg: float in [0.0, 45.0]:
		var sq := MeshInstance3D.new()
		var qm := BoxMesh.new()
		qm.size = Vector3(0.88, 0.02, 0.88)
		sq.mesh = qm
		sq.rotation_degrees = Vector3(0.0, deg, 0.0)
		sq.material_override = mat_star
		star.add_child(sq)

	var excl := Label3D.new()
	excl.text = "!"
	excl.position = Vector3(0.0, 0.44, 0.0)
	excl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	excl.font_size = 78
	excl.outline_size = 12
	excl.modulate = Color(1.0, 0.92, 0.22, 1.0)
	excl.outline_modulate = Color(0.55, 0.02, 0.02, 1.0)
	star.add_child(excl)

	_thrown_items.append({
		"star": star,
		"star_mat": mat_star,
		"excl": excl,
		"proj": null,
		"thrown": false,
		"start": Vector3.ZERO,
		"age": 0.0,
		"fly_t": 0.0,
		"fly_dur": 0.95,
		"beeps": 0,
	})


func _spawn_projectile_mesh(start_pos: Vector3) -> Node3D:
	var proj := Node3D.new()
	proj.name = "ChefThrownProp"
	proj.position = start_pos
	add_child(proj)
	var pkind := randi() % 3
	if pkind == 0:
		_attach_gltf(proj, "res://assets/models/kaykit_restaurant/cuttingboard.gltf", 0.98)
	elif pkind == 1:
		_attach_gltf(proj, "res://assets/models/kaykit_restaurant/knife.gltf", 1.38)
	else:
		_add_vcyl(proj, Vector3.ZERO, 0.25, 0.25, 0.06, _mat_cast_iron)
		_add_vbox(proj, Vector3(0.0, 0.0, 0.34), Vector3(0.06, 0.04, 0.34), _mat_wood_dark)
	return proj


func _spawn_impact_smoke(origin: Vector3, intensity: float = 1.0) -> void:
	var count := maxi(int(roundf(14.0 * intensity)), 5)
	for _k in count:
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.11, 0.20) * lerpf(0.65, 1.0, intensity)
		sm.height = sm.radius * 2.0
		sm.radial_segments = 8
		sm.rings = 5
		puff.mesh = sm

		var shade := randf_range(0.66, 0.84)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(shade, shade * 0.98, shade * 0.94, 0.84)
		mat.roughness = 0.96
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.material_override = mat

		var angle := randf() * TAU
		var radial := randf_range(0.45, 1.55) * lerpf(0.65, 1.0, intensity)
		puff.position = origin + Vector3(cos(angle) * 0.14, randf_range(0.02, 0.12), sin(angle) * 0.14)
		add_child(puff)

		_smoke_puffs.append({
			"node": puff,
			"mat": mat,
			"vel": Vector3(cos(angle) * radial, randf_range(1.15, 2.55) * lerpf(0.65, 1.0, intensity), sin(angle) * radial),
			"t": 0.0,
			"dur": randf_range(0.55, 0.88),
		})


func _update_bouncing_debris(delta: float, scroll_speed: float) -> void:
	for i in range(_bouncing_debris.size() - 1, -1, -1):
		var d: Dictionary = _bouncing_debris[i]
		var proj := d["node"] as Node3D
		if not is_instance_valid(proj):
			_bouncing_debris.remove_at(i)
			continue
		var vel: Vector3 = d["vel"]
		vel.y -= 23.0 * delta
		proj.position += vel * delta
		proj.position.z += scroll_speed * 0.35 * delta
		proj.rotation_degrees += (d["spin"] as Vector3) * delta
		if proj.position.y <= 0.12 and vel.y < 0.0:
			proj.position.y = 0.12
			var bounces: int = int(d["bounces"])
			if bounces > 0:
				d["bounces"] = bounces - 1
				var bounce_scale := 0.65 if bounces == 3 else (0.45 if bounces == 2 else 0.30)
				_spawn_impact_smoke(Vector3(proj.position.x, 0.08, proj.position.z), bounce_scale)
				_play_heavy_impact_sfx(1.08 + float(3 - bounces) * 0.14, -4.5 - float(3 - bounces) * 3.5)
				vel.y = maxf(absf(vel.y) * 0.56, 1.8)
				vel.x *= 0.82
				d["spin"] = (d["spin"] as Vector3) * 0.72
			else:
				vel.y = 0.0
				vel.x *= maxf(1.0 - delta * 4.0, 0.0)
				d["spin"] = (d["spin"] as Vector3) * maxf(1.0 - delta * 3.5, 0.0)
		d["vel"] = vel
		d["age"] = float(d["age"]) + delta
		if proj.position.z > 12.0 or float(d["age"]) > 3.2:
			proj.queue_free()
			_bouncing_debris.remove_at(i)


func _update_smoke_puffs(delta: float, scroll_speed: float) -> void:
	for i in range(_smoke_puffs.size() - 1, -1, -1):
		var p: Dictionary = _smoke_puffs[i]
		var node := p["node"] as MeshInstance3D
		if not is_instance_valid(node):
			_smoke_puffs.remove_at(i)
			continue
		p["t"] = float(p["t"]) + delta
		var u := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
		var vel: Vector3 = p["vel"]
		node.position += vel * delta
		node.position.z += scroll_speed * delta
		p["vel"] = vel * maxf(1.0 - delta * 2.4, 0.0)
		var sc := lerpf(0.75, 2.35, u)
		node.scale = Vector3(sc, sc * 0.92, sc)
		var mat := p["mat"] as StandardMaterial3D
		if mat:
			mat.albedo_color.a = 0.82 * (1.0 - u)
		if u >= 1.0:
			node.queue_free()
			_smoke_puffs.remove_at(i)


func _update_thrown_items(delta: float, scroll_speed: float) -> bool:
	_update_smoke_puffs(delta, scroll_speed)
	_update_bouncing_debris(delta, scroll_speed)
	for i in range(_thrown_items.size() - 1, -1, -1):
		var item: Dictionary = _thrown_items[i]
		var star := item["star"] as Node3D
		var star_mat := item["star_mat"] as StandardMaterial3D
		var excl := item["excl"] as Label3D
		var proj := item["proj"] as Node3D
		if not is_instance_valid(star):
			if proj and is_instance_valid(proj): proj.queue_free()
			_thrown_items.remove_at(i)
			continue

		# Scroll the red star "!" along +Z at treadmill speed just like an obstacle!
		star.position.z += scroll_speed * delta
		item["age"] = float(item["age"]) + delta
		var age: float = float(item["age"])
		var is_thrown: bool = bool(item["thrown"])

		# Trigger Chef's FAST throw so the object lands right IN FRONT OF MOUSE (Z = mouse.z - 1.25)!
		if not is_thrown and star.position.z >= -8.8:
			is_thrown = true
			item["thrown"] = true
			item["fly_t"] = 0.0
			var target_land_z := clampf(_mouse.position.z - 1.25, -3.1, 0.4)
			var dist_to_land := maxf(target_land_z - star.position.z, 3.8)
			item["fly_dur"] = clampf(dist_to_land / maxf(scroll_speed * 1.45, 9.2), 0.42, 0.60)
			var start_pos := Vector3(_chef_x, 1.78, _chef_z)
			item["start"] = start_pos
			proj = _spawn_projectile_mesh(start_pos)
			item["proj"] = proj

		var fly_u := 0.0
		if is_thrown:
			item["fly_t"] = float(item["fly_t"]) + delta
			fly_u = clampf(float(item["fly_t"]) / float(item["fly_dur"]), 0.0, 1.0)

		var approach_u := clampf((star.position.z + 24.0) / 15.2, 0.0, 1.0) * 0.5 + fly_u * 0.5

		# 3 ascending "pip - pip - pip" warning beeps as the star scrolls closer!
		var beeps: int = int(item["beeps"])
		if (beeps == 0 and star.position.z >= -19.5) or (beeps == 1 and star.position.z >= -13.5) or (beeps == 2 and is_thrown and fly_u >= 0.40):
			item["beeps"] = beeps + 1
			var am_b := get_node_or_null("/root/AudioManager")
			if am_b and am_b.has_method("play_sfx_2d"):
				am_b.play_sfx_2d("timer_tick", -2.5, 1.05 + float(beeps) * 0.22)

		# Rapid flashing ("chớp chớp chớp") on 8-point red star + "!"
		var flash_hz := lerpf(9.0, 26.0, approach_u)
		var blink_on := sin(age * flash_hz) >= 0.0
		if star_mat:
			star_mat.albedo_color.a = 0.94 if blink_on else 0.22
			star_mat.emission_energy_multiplier = 3.2 if blink_on else 0.6
		if excl:
			excl.visible = blink_on
		var sc := lerpf(0.78, 1.16, approach_u)
		star.scale = Vector3(sc, 1.0, sc)

		# Fast parabolic 3D throw trajectory landing right in front of Mouse!
		if is_thrown and proj and is_instance_valid(proj):
			var s_pos: Vector3 = item["start"]
			var end_pos := Vector3(star.position.x, 0.14, star.position.z)
			var p := s_pos.lerp(end_pos, fly_u)
			p.y += sin(fly_u * PI) * 2.95
			proj.position = p
			proj.rotation_degrees += Vector3(680.0, 520.0, 440.0) * delta

			# Primary Impact check -> then launch into 3-bounce debris with dust on EVERY bounce!
			if fly_u >= 1.0:
				var impact_pos := Vector3(star.position.x, 0.12, star.position.z)
				_play_heavy_impact_sfx(randf_range(0.92, 1.08), 0.5)
				_spawn_impact_smoke(impact_pos, 1.0)
				if _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
					_mouse.camera_rig.add_trauma(0.38)
				var hit_d := Vector2(_mouse.position.x - impact_pos.x, _mouse.position.z - impact_pos.z).length()
				star.queue_free()
				_thrown_items.remove_at(i)
				if hit_d <= 0.68:
					proj.queue_free()
					_finish_lost("ENDING_4_NO_RETURN")
					return true
				# Hand off projectile to multi-bounce physics!
				proj.position = impact_pos
				_bouncing_debris.append({
					"node": proj,
					"vel": Vector3(randf_range(-1.25, 1.25), randf_range(4.6, 5.6), scroll_speed * 0.55),
					"spin": Vector3(540.0, 420.0, 360.0),
					"bounces": 3,
					"age": 0.0,
				})
				continue

		if not is_thrown and star.position.z > 8.0:
			star.queue_free()
			_thrown_items.remove_at(i)
	return false


func _add_solid_wooden_box(parent: Node3D, sz: Vector3) -> void:
	## Solid closed wooden crate (flat top + dark wood trim) so Mouse can parkour cleanly on top!
	_add_vbox(parent, Vector3(0.0, sz.y * 0.5, 0.0), sz, _mat_wood_warm)
	var trim_h := 0.045
	_add_vbox(parent, Vector3(0.0, sz.y - trim_h * 0.5, 0.0), Vector3(sz.x + 0.03, trim_h, sz.z + 0.03), _mat_wood_dark)
	_add_vbox(parent, Vector3(0.0, trim_h * 0.5, 0.0), Vector3(sz.x + 0.03, trim_h, sz.z + 0.03), _mat_wood_dark)
	_add_vbox(parent, Vector3(0.0, sz.y + 0.006, 0.0), Vector3(sz.x * 0.92, 0.012, 0.06), _mat_wood_dark)


func _spawn_trash_pile_parkour() -> void:
	## Periodic Full-Sidewalk 3-Tier Trash Pile Parkour Barricade:
	## Solid closed wooden boxes IN FRONT OF the trash cans/dumpster so Mouse hops onto boxes (0.38m) -> OVER trash cans & dumpster (0.76m) -> DOWN solid boxes (0.40m)!
	var base_z := -56.0
	# Tier 1: 2 Solid Closed Wooden Boxes IN FRONT OF the trash cans (clean step-up!)
	for bx in [-0.78, 0.42]:
		var step := StaticBody3D.new()
		step.collision_layer = 1
		step.collision_mask = 0
		step.position = Vector3(bx, 0.0, base_z + 1.06)
		add_child(step)
		_add_solid_wooden_box(step, Vector3(0.76, 0.38, 0.72))
		var col := CollisionShape3D.new()
		var cbox := BoxShape3D.new()
		cbox.size = Vector3(0.76, 0.38, 0.72)
		col.position = Vector3(0.0, 0.19, 0.0)
		col.shape = cbox
		step.add_child(col)
		step.set_meta("obs_height", 0.38)
		step.set_meta("obs_radius", 0.36)
		_obstacles.append(step)

	# Tier 2: Full-width high Trash Can & Green Mini-Dumpster Wall (0.76m high)
	var dumpster_mat := StandardMaterial3D.new()
	dumpster_mat.albedo_color = Color(0.16, 0.34, 0.22, 1.0)
	dumpster_mat.roughness = 0.72
	dumpster_mat.metallic = 0.15

	var center_dump := StaticBody3D.new()
	center_dump.collision_layer = 1
	center_dump.collision_mask = 0
	center_dump.position = Vector3(-0.20, 0.0, base_z)
	add_child(center_dump)
	_add_vbox(center_dump, Vector3(0.0, 0.36, 0.0), Vector3(1.55, 0.72, 0.88), dumpster_mat)
	_add_vbox(center_dump, Vector3(0.0, 0.74, 0.0), Vector3(1.62, 0.06, 0.94), _mat_cast_iron)
	var dcol := CollisionShape3D.new()
	var dbox := BoxShape3D.new()
	dbox.size = Vector3(1.60, 0.76, 0.92)
	dcol.position = Vector3(0.0, 0.38, 0.0)
	dcol.shape = dbox
	center_dump.add_child(dcol)
	center_dump.set_meta("obs_height", 0.76)
	center_dump.set_meta("obs_radius", 0.46)
	_obstacles.append(center_dump)

	for cx in [-1.42, 1.02]:
		var can := StaticBody3D.new()
		can.collision_layer = 1
		can.collision_mask = 0
		can.position = Vector3(cx, 0.0, base_z)
		add_child(can)
		_add_vcyl(can, Vector3(0.0, 0.35, 0.0), 0.34, 0.29, 0.70, _mat_trash_can)
		_add_vcyl(can, Vector3(0.0, 0.72, 0.0), 0.37, 0.37, 0.05, _mat_cast_iron)
		var ccol := CollisionShape3D.new()
		var ccbox := BoxShape3D.new()
		ccbox.size = Vector3(0.76, 0.75, 0.76)
		ccol.position = Vector3(0.0, 0.375, 0.0)
		ccol.shape = ccbox
		can.add_child(ccol)
		can.set_meta("obs_height", 0.75)
		can.set_meta("obs_radius", 0.38)
		_obstacles.append(can)

	# Tier 3: 2 Landing step-down solid boxes behind the trash wall (0.40m high)
	for lx in [-0.65, 0.55]:
		var land := StaticBody3D.new()
		land.collision_layer = 1
		land.collision_mask = 0
		land.position = Vector3(lx, 0.0, base_z - 1.02)
		add_child(land)
		_add_solid_wooden_box(land, Vector3(0.74, 0.40, 0.70))
		var lcol := CollisionShape3D.new()
		var lbox := BoxShape3D.new()
		lbox.size = Vector3(0.74, 0.40, 0.70)
		lcol.position = Vector3(0.0, 0.20, 0.0)
		lcol.shape = lbox
		land.add_child(lcol)
		land.set_meta("obs_height", 0.40)
		land.set_meta("obs_radius", 0.35)
		_obstacles.append(land)


func _spawn_parkour_box_cluster() -> void:
	# Multi-tier climbable solid wooden box cluster for running Parkour!
	var lane_xs: Array[float] = [-1.15, -0.10, 0.85]
	var base_x: float = lane_xs[randi() % lane_xs.size()]
	var steps := [
		{"dx": 0.0, "dz": 0.0, "scale": 0.56, "h": 0.38},
		{"dx": 0.0, "dz": -1.15, "scale": 0.78, "h": 0.56},
		{"dx": 0.0, "dz": -2.35, "scale": 0.64, "h": 0.44},
	]
	for st in steps:
		var ob := StaticBody3D.new()
		ob.collision_layer = 1
		ob.collision_mask = 0
		ob.position = Vector3(base_x + float(st["dx"]), 0.0, -56.0 + float(st["dz"]))
		add_child(ob)
		var h: float = float(st["h"])
		_add_solid_wooden_box(ob, Vector3(0.68, h, 0.68))
		var col := CollisionShape3D.new()
		var cbox := BoxShape3D.new()
		cbox.size = Vector3(0.68, h, 0.68)
		col.position = Vector3(0.0, h * 0.5, 0.0)
		col.shape = cbox
		ob.add_child(col)
		ob.set_meta("obs_height", h)
		ob.set_meta("obs_radius", 0.35)
		_obstacles.append(ob)


func _spawn_obstacle() -> void:
	var lane_xs: Array[float] = [-1.25, -0.15, 0.92]
	var ox: float = lane_xs[randi() % lane_xs.size()]
	var kind := randi() % 5

	var ob := StaticBody3D.new()
	ob.collision_layer = 1
	ob.collision_mask = 0
	ob.position = Vector3(ox, 0.0, -56.0)
	add_child(ob)

	var col := CollisionShape3D.new()
	var cbox := BoxShape3D.new()

	match kind:
		0:
			# Solid Closed Wooden Box (jumpable!)
			_add_solid_wooden_box(ob, Vector3(0.64, 0.44, 0.64))
			cbox.size = Vector3(0.64, 0.44, 0.64)
			col.position = Vector3(0.0, 0.22, 0.0)
			ob.set_meta("obs_height", 0.44)
			ob.set_meta("obs_radius", 0.36)
		1:
			# Real KayKit Chair Stool tipped over on sidewalk (low jumpable!)
			_attach_gltf(ob, "res://assets/models/kaykit_restaurant/chair_stool.gltf", 0.78, Vector3(72.0, randf_range(-40.0, 40.0), 0.0), Vector3(0.0, 0.22, 0.0))
			cbox.size = Vector3(0.54, 0.36, 0.54)
			col.position = Vector3(0.0, 0.18, 0.0)
			ob.set_meta("obs_height", 0.36)
			ob.set_meta("obs_radius", 0.32)
		2:
			# Alley Metal Trash Can + Lid + Glossy Black Trash Bag
			_add_vcyl(ob, Vector3(0.0, 0.24, 0.0), 0.28, 0.24, 0.48, _mat_trash_can)
			_add_vcyl(ob, Vector3(0.0, 0.50, 0.0), 0.31, 0.31, 0.04, _mat_cast_iron)
			var bag := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.34
			bag.mesh = sm
			bag.position = Vector3(0.32, 0.16, 0.12)
			bag.material_override = _mat_trash_bag
			ob.add_child(bag)
			cbox.size = Vector3(0.60, 0.52, 0.58)
			col.position = Vector3(0.05, 0.26, 0.0)
			ob.set_meta("obs_height", 0.52)
			ob.set_meta("obs_radius", 0.36)
		3:
			# Low-Poly Terracotta Potted Plant (frustum pot + foliage crown)
			_add_vcyl(ob, Vector3(0.0, 0.19, 0.0), 0.24, 0.16, 0.38, _mat_terracotta)
			for loff: Vector3 in [Vector3(0.0, 0.48, 0.0), Vector3(0.14, 0.42, 0.08), Vector3(-0.14, 0.43, -0.06)]:
				var leaf := MeshInstance3D.new()
				var lm := SphereMesh.new()
				lm.radius = 0.19
				lm.height = 0.34
				lm.radial_segments = 8
				lm.rings = 5
				leaf.mesh = lm
				leaf.position = loff
				leaf.material_override = _mat_leaf
				ob.add_child(leaf)
			cbox.size = Vector3(0.50, 0.54, 0.50)
			col.position = Vector3(0.0, 0.27, 0.0)
			ob.set_meta("obs_height", 0.54)
			ob.set_meta("obs_radius", 0.32)
		_:
			# Vintage Wooden Barrel with Cast-Iron Hoops
			_add_vcyl(ob, Vector3(0.0, 0.30, 0.0), 0.30, 0.28, 0.60, _mat_wood_dark)
			_add_vcyl(ob, Vector3(0.0, 0.16, 0.0), 0.315, 0.315, 0.05, _mat_cast_iron)
			_add_vcyl(ob, Vector3(0.0, 0.46, 0.0), 0.315, 0.315, 0.05, _mat_cast_iron)
			cbox.size = Vector3(0.62, 0.60, 0.62)
			col.position = Vector3(0.0, 0.30, 0.0)
			ob.set_meta("obs_height", 0.60)
			ob.set_meta("obs_radius", 0.36)

	col.shape = cbox
	ob.add_child(col)
	_obstacles.append(ob)


func _attach_gltf(parent: Node3D, res_path: String, scale_val: float, rot_deg: Vector3 = Vector3.ZERO, offset: Vector3 = Vector3.ZERO) -> void:
	if ResourceLoader.exists(res_path):
		var ps := load(res_path) as PackedScene
		if ps:
			var inst := ps.instantiate() as Node3D
			if inst:
				inst.scale = Vector3(scale_val, scale_val, scale_val)
				inst.rotation_degrees = rot_deg
				inst.position = offset
				parent.add_child(inst)
				return
	# Fallback crate if gltf missing
	_add_vbox(parent, Vector3(0.0, 0.22, 0.0), Vector3(0.56, 0.44, 0.56), _mat_wood_warm)


func _spawn_vintage_car() -> void:
	var car := Node3D.new()
	var near_lane := (randi() % 100) < 62
	var lane_x := 3.45 if near_lane else 7.25
	var start_z := -64.0 if near_lane else 18.0
	var speed := randf_range(17.5, 23.0) if near_lane else randf_range(-19.0, -14.0)
	car.position = Vector3(lane_x, -0.05, start_z)
	if not near_lane:
		car.rotation_degrees.y = 180.0
	car.set_meta("car_speed", speed)
	add_child(car)

	var paint_palette: Array[Color] = [
		Color(0.14, 0.22, 0.38), # Midnight Navy
		Color(0.48, 0.13, 0.14), # Parisian Burgundy
		Color(0.76, 0.72, 0.60), # Vintage Cream
		Color(0.16, 0.30, 0.22), # Classic Forest Green
		Color(0.28, 0.30, 0.34), # Charcoal Slate
	]
	var mat_paint := _make_mat(paint_palette[randi() % paint_palette.size()], 0.35, 0.35)

	# Lower chassis body
	_add_vbox(car, Vector3(0.0, 0.52, 0.0), Vector3(1.72, 0.62, 3.85), mat_paint)
	# Upper passenger cabin + reflective windows
	_add_vbox(car, Vector3(0.0, 1.06, -0.18), Vector3(1.48, 0.54, 1.95), mat_paint)
	_add_vbox(car, Vector3(0.0, 1.06, -0.18), Vector3(1.52, 0.40, 1.72), _mat_glass)
	_add_vbox(car, Vector3(0.0, 1.06, -0.18), Vector3(1.34, 0.40, 1.99), _mat_glass)
	# Front & Rear chrome bumpers
	_add_vbox(car, Vector3(0.0, 0.28, 1.96), Vector3(1.78, 0.14, 0.12), _mat_hubcap)
	_add_vbox(car, Vector3(0.0, 0.28, -1.96), Vector3(1.78, 0.14, 0.12), _mat_hubcap)

	# 4 Wheels + Silver Hubcaps
	for wx: float in [-0.84, 0.84]:
		for wz: float in [-1.18, 1.18]:
			_add_vcyl(car, Vector3(wx, 0.30, wz), 0.30, 0.30, 0.22, _mat_tire, Vector3(0.0, 0.0, 90.0))
			_add_vcyl(car, Vector3(wx + (0.11 if wx > 0.0 else -0.11), 0.30, wz), 0.16, 0.16, 0.04, _mat_hubcap, Vector3(0.0, 0.0, 90.0))

	# 2 Glowing Round Headlights (+Z front) + 2 Red Taillights (-Z rear)
	for lx: float in [-0.58, 0.58]:
		_add_vcyl(car, Vector3(lx, 0.56, 1.93), 0.11, 0.11, 0.08, _mat_headlight, Vector3(90.0, 0.0, 0.0))
		_add_vbox(car, Vector3(lx, 0.54, -1.93), Vector3(0.24, 0.12, 0.06), _mat_taillight)

	# Working SpotLight3D headlight beam lighting up the asphalt ahead of the car!
	var beam := SpotLight3D.new()
	beam.position = Vector3(0.0, 0.58, 1.98)
	beam.rotation_degrees = Vector3(-12.0, 180.0, 0.0)
	beam.light_color = Color(1.0, 0.94, 0.72)
	beam.light_energy = 6.5
	beam.spot_range = 16.0
	beam.spot_angle = 48.0
	beam.shadow_enabled = false
	car.add_child(beam)

	_cars.append(car)


func _play_car_hit_sfx() -> void:
	_play_heavy_impact_sfx(0.75, 2.5)


func _finish_lost(reason: String) -> void:
	_ended = true
	_active = false
	chase_lost.emit(reason)


func _exit_tree() -> void:
	if _voice_player and is_instance_valid(_voice_player):
		_voice_player.stop()
		_voice_player.stream = null
	if _chase_bgm_player and is_instance_valid(_chase_bgm_player):
		_chase_bgm_player.stop()
		_chase_bgm_player.stream = null
	if _impact_sfx_player and is_instance_valid(_impact_sfx_player):
		_impact_sfx_player.stop()
		_impact_sfx_player.stream = null
	_impact_sfx_stream = null
