extends Node3D
## ============================================================================
## Act0IntroSequence — First-Person Awakening + Vent-to-Mouse Scent Ribbon
## ============================================================================
## Plays ONLY on NEW GAME (skipped on CONTINUE & headless tests):
## 1) Pitch black + bottom-left "Act 0" banner swiping Left -> Right.
## 2) Realistic parabolic eyelid blink shader (blurry -> blink -> clear) in 1st-Person!
## 3) Slow, cinematic storytelling pace (waits for each line to finish + 1.9s pause!).
## 4) Close-up cute Mouse Paws rise near bottom-center on "you are a mouse".
## 5) Reveals ??? -> You, pans left to Restaurant, and spawns a continuous wavy
##    golden smoke scent ribbon connecting the Loose Vent directly to the Mouse!
## 6) Once Mouse walks close to the Loose Vent (<= 2.6m), the scent ribbon smoothly
##    dissolves and You says "The source of the smell..." (Line 2 stays on [E]!).
## ============================================================================

signal act0_finished

const EYELID_SHADER := preload("res://shaders/eyelid_wakeup.gdshader")
const CAR_TIRES_SFX_PATH := "res://assets/audio/sfx/car_pass_tires.wav"
const LOOSE_VENT_POS := Vector3(-2.0, 0.36, -12.75)
const ALLEY_BEND_POS := Vector3(-2.0, 0.42, -14.50)
const SPAWN_SCENT_END := Vector3(5.2, 0.36, -14.50)
const THREAD_SEGMENTS: int = 56
const PRELUDE_SHOT1_END: float = 5.8
const PRELUDE_SHOT2_END: float = 10.6
const PRELUDE_TOTAL_DURATION: float = 12.0

var _mouse: MouseController = null
var _voice: Node = null

var _playing: bool = false
var _prelude_active: bool = false
var _prelude_t: float = 0.0
var _t: float = 0.0
var _step: int = 0
var _beat_wait: float = 0.0
var _paws_target_y: float = 720.0
var _paws_wiggle_active: bool = false
var _cam_base_yaw: float = 0.0
var _cam_target_yaw: float = 0.0
var _cam_target_pitch: float = -0.05

var _fp_cam: Camera3D = null
var _ui_layer: CanvasLayer = null
var _eyelid_rect: ColorRect = null
var _eyelid_mat: ShaderMaterial = null
var _paws_rect: TextureRect = null
var _act_banner: PanelContainer = null
var _skip_lbl: Label = null
var _letterbox_top: ColorRect = null
var _letterbox_bot: ColorRect = null
var _prelude_fade: ColorRect = null
var _car_root: Node3D = null
var _car_wheels: Array[Node3D] = []
var _car_sfx_player: AudioStreamPlayer = null

# Dynamic Vent -> Alley Bend -> Spawn thin thread-like golden cheese scent ribbon!
var _scent_mesh_inst: MeshInstance3D = null
var _scent_imm: ImmediateMesh = null
var _scent_mat: StandardMaterial3D = null
var _scent_time: float = 0.0
var _scent_alpha: float = 0.0
var _scent_target_alpha: float = 0.0
var _scent_dissolved: bool = false
var _smell_source_played: bool = false


func bind_targets(mouse: MouseController, voice_sys: Node) -> void:
	_mouse = mouse
	_voice = voice_sys


func _ready() -> void:
	_build_fp_camera()
	_build_act0_overlay_ui()
	_build_vent_to_mouse_scent_ribbon()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_act0):
		gm.run_reset.connect(reset_act0)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_signal("language_changed") and not am.language_changed.is_connected(_refresh_skip_label):
		am.language_changed.connect(_refresh_skip_label)
	_refresh_skip_label("")


func _refresh_skip_label(_lang: String = "") -> void:
	if _skip_lbl == null:
		return
	var am := get_node_or_null("/root/AudioManager")
	_skip_lbl.text = str(am.call("tr_pair", "[Enter] Bỏ qua", "[Enter] Skip")) if (am and am.has_method("tr_pair")) else "[Enter] Bỏ qua"


func _exit_tree() -> void:
	_cleanup_cinematic_prelude()


func reset_act0() -> void:
	var was_playing := _playing
	_playing = false
	_prelude_active = false
	_prelude_t = 0.0
	_t = 0.0
	_step = 0
	_beat_wait = 0.0
	_scent_dissolved = false
	_smell_source_played = false
	_scent_alpha = 0.0
	_scent_target_alpha = 0.0
	_cleanup_cinematic_prelude()
	if _ui_layer:
		_ui_layer.visible = false
	if _scent_mesh_inst:
		_scent_mesh_inst.visible = false
	if _fp_cam:
		_fp_cam.current = false
	if was_playing and _mouse and is_instance_valid(_mouse):
		_mouse.process_mode = Node.PROCESS_MODE_INHERIT
		_mouse.visible = true
		_mouse.set_physics_process(true)


func _build_fp_camera() -> void:
	_fp_cam = Camera3D.new()
	_fp_cam.name = "Act0FirstPersonCam"
	_fp_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fp_cam.fov = 72.0
	_fp_cam.current = false
	add_child(_fp_cam)


func _build_act0_overlay_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "Act0OverlayLayer"
	_ui_layer.layer = 16
	_ui_layer.visible = false
	add_child(_ui_layer)

	# 1. Curved Eyelid + Blur-to-Clear Fullscreen Shader
	_eyelid_rect = ColorRect.new()
	_eyelid_rect.name = "EyelidWakeupRect"
	_eyelid_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_eyelid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelid_mat = ShaderMaterial.new()
	_eyelid_mat.shader = EYELID_SHADER
	_eyelid_mat.set_shader_parameter("openness", 0.0)
	_eyelid_mat.set_shader_parameter("blur_amount", 1.0)
	_eyelid_mat.set_shader_parameter("darkness", 0.82)
	_eyelid_rect.material = _eyelid_mat
	_ui_layer.add_child(_eyelid_rect)

	# 2. Full-Frame Zoomed Pixelated Mouse Paws Overlay (fits screen width cleanly!)
	_paws_rect = TextureRect.new()
	_paws_rect.name = "MouseFirstPersonPaws"
	_paws_rect.anchor_left = 0.0
	_paws_rect.anchor_right = 1.0
	_paws_rect.anchor_top = 0.0
	_paws_rect.anchor_bottom = 1.0
	_paws_rect.offset_top = 720.0
	_paws_rect.offset_bottom = 720.0
	_paws_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paws_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_paws_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Crisp retro pixelation (160x90) + Parisian Night Alley ambient shading, wrist depth shadow & warm lamp rim!
	var pix_sh := Shader.new()
	pix_sh.code = """shader_type canvas_item;
uniform vec2 pixel_grid = vec2(160.0, 90.0);
uniform vec3 night_ambient = vec3(0.56, 0.60, 0.70);
uniform vec3 lamp_rim = vec3(1.0, 0.82, 0.50);
void fragment() {
	vec2 q_uv = floor(UV * pixel_grid) / pixel_grid;
	vec4 tex = texture(TEXTURE, q_uv);
	// Soft depth shadow darkening lower wrists toward chest + subtle warm top streetlamp rim on fingertips
	float wrist_shadow = mix(1.04, 0.42, smoothstep(0.45, 0.96, q_uv.y));
	float top_rim = (1.0 - smoothstep(0.18, 0.64, q_uv.y)) * 0.24;
	vec3 shaded = tex.rgb * night_ambient * wrist_shadow + tex.rgb * lamp_rim * top_rim;
	COLOR = vec4(shaded, tex.a);
}
"""
	var pix_mat := ShaderMaterial.new()
	pix_mat.shader = pix_sh
	_paws_rect.material = pix_mat
	_reload_paws_texture()
	_ui_layer.add_child(_paws_rect)

	# 3. Bottom-Left 2x-Sized "Act 0 / Act 1" Black Banner (swipes Left -> Right!)
	_act_banner = PanelContainer.new()
	_act_banner.name = "Act0SwipeBanner"
	_act_banner.anchor_left = 0.0
	_act_banner.anchor_right = 0.0
	_act_banner.anchor_top = 1.0
	_act_banner.anchor_bottom = 1.0
	_act_banner.offset_left = -520.0
	_act_banner.offset_right = -20.0
	_act_banner.offset_top = -152.0
	_act_banner.offset_bottom = -38.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.02, 0.02, 0.02, 0.94)
	bsb.content_margin_left = 48.0
	bsb.content_margin_right = 56.0
	bsb.content_margin_top = 18.0
	bsb.content_margin_bottom = 18.0
	_act_banner.add_theme_stylebox_override("panel", bsb)
	_ui_layer.add_child(_act_banner)

	var act_lbl := Label.new()
	act_lbl.name = "ActBannerLabel"
	act_lbl.text = "Act 0"
	act_lbl.add_theme_font_size_override("font_size", 52)
	act_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_act_banner.add_child(act_lbl)

	# 4. Cinematic Prelude Letterbox Bars (2.39:1) + Fade-to-Black Curtain
	_letterbox_top = ColorRect.new()
	_letterbox_top.name = "LetterboxTop"
	_letterbox_top.anchor_left = 0.0
	_letterbox_top.anchor_right = 1.0
	_letterbox_top.anchor_top = 0.0
	_letterbox_top.anchor_bottom = 0.11
	_letterbox_top.color = Color(0.0, 0.0, 0.0, 1.0)
	_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letterbox_top.visible = false
	_ui_layer.add_child(_letterbox_top)

	_letterbox_bot = ColorRect.new()
	_letterbox_bot.name = "LetterboxBottom"
	_letterbox_bot.anchor_left = 0.0
	_letterbox_bot.anchor_right = 1.0
	_letterbox_bot.anchor_top = 0.89
	_letterbox_bot.anchor_bottom = 1.0
	_letterbox_bot.color = Color(0.0, 0.0, 0.0, 1.0)
	_letterbox_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letterbox_bot.visible = false
	_ui_layer.add_child(_letterbox_bot)

	_prelude_fade = ColorRect.new()
	_prelude_fade.name = "PreludeFadeCurtain"
	_prelude_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_prelude_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_prelude_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prelude_fade.visible = false
	_ui_layer.add_child(_prelude_fade)

	# 5. Subtle Skip Hint top-right (unified with Prologue!)
	_skip_lbl = Label.new()
	_skip_lbl.text = "[Enter] Bỏ qua"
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


func _reload_paws_texture() -> void:
	if _paws_rect == null:
		return
	var paws_abs := ProjectSettings.globalize_path("res://assets/ui/mouse_fp_paws.png")
	if FileAccess.file_exists(paws_abs):
		var img := Image.new()
		if img.load(paws_abs) == OK:
			_paws_rect.texture = ImageTexture.create_from_image(img)
			return
	if ResourceLoader.exists("res://assets/ui/mouse_fp_paws.png"):
		_paws_rect.texture = load("res://assets/ui/mouse_fp_paws.png") as Texture2D


func _build_vent_to_mouse_scent_ribbon() -> void:
	# Ultra-thin delicate golden incense-smoke thread following VENT -> (-2.0, -14.5) -> SPAWN!
	_scent_imm = ImmediateMesh.new()
	_scent_mat = StandardMaterial3D.new()
	_scent_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_scent_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_scent_mat.vertex_color_use_as_albedo = true
	_scent_mat.albedo_color = Color(1.0, 0.90, 0.45, 0.85)
	_scent_mat.emission_enabled = true
	_scent_mat.emission = Color(1.0, 0.84, 0.32)
	_scent_mat.emission_energy_multiplier = 0.65

	_scent_mesh_inst = MeshInstance3D.new()
	_scent_mesh_inst.name = "CheeseScentThreadMesh"
	_scent_mesh_inst.mesh = _scent_imm
	_scent_mesh_inst.material_override = _scent_mat
	_scent_mesh_inst.visible = false
	add_child(_scent_mesh_inst)


func _sample_scent_path(u: float) -> Vector3:
	# Smoothly curved 2-segment route matching user's sketch:
	# 0.00..0.22: VENT (-2.0, -12.75) -> ALLEY_BEND (-2.0, -14.50)
	# 0.22..1.00: ALLEY_BEND (-2.0, -14.50) -> SPAWN (5.2, -14.50)
	var split := 0.22
	var base_p: Vector3
	if u < split:
		var t1 := u / split
		base_p = LOOSE_VENT_POS.lerp(ALLEY_BEND_POS, t1)
	else:
		var t2 := (u - split) / (1.0 - split)
		base_p = ALLEY_BEND_POS.lerp(SPAWN_SCENT_END, t2)
	# Soft corner rounding around the 90-degree bend + delicate wispy thread wave
	var bend_dist := absf(u - split)
	if bend_dist < 0.08:
		var corner_u := 1.0 - (bend_dist / 0.08)
		base_p.x += corner_u * 0.28
		base_p.z += corner_u * 0.22
	var wave_y := sin(u * TAU * 3.5 - _scent_time * 2.4) * 0.055 + sin(u * PI) * 0.06
	var wave_z := cos(u * TAU * 2.5 - _scent_time * 1.9) * 0.045
	return base_p + Vector3(0.0, wave_y, wave_z)


func start_act0() -> void:
	if DisplayServer.get_name() == "headless":
		_enable_scent_trail()
		act0_finished.emit()
		return
	_playing = true
	_prelude_active = true
	_prelude_t = 0.0
	_refresh_skip_label("")
	_t = 0.0
	_step = 0
	_beat_wait = 0.0
	_scent_dissolved = false
	_smell_source_played = false
	_scent_alpha = 0.0
	_scent_target_alpha = 0.0
	_paws_target_y = 720.0
	_paws_wiggle_active = false
	_reload_paws_texture()
	if _paws_rect:
		_paws_rect.offset_top = 720.0
		_paws_rect.offset_bottom = 720.0

	# Keep Mouse sprite strictly HIDDEN throughout the entire cinematic opening & wake-up!
	if _mouse and is_instance_valid(_mouse):
		_mouse.process_mode = Node.PROCESS_MODE_DISABLED
		_mouse.set_physics_process(false)
		_mouse.visible = false

	# Ensure Act 0 banner stays off-screen during the street/alley prelude
	if _act_banner:
		_act_banner.offset_left = -520.0
		_act_banner.offset_right = -20.0

	# Hide eyelid shader during exterior prelude; enable letterbox + fade curtain
	if _eyelid_rect:
		_eyelid_rect.visible = false
	if _letterbox_top:
		_letterbox_top.visible = true
	if _letterbox_bot:
		_letterbox_bot.visible = true
	if _prelude_fade:
		_prelude_fade.visible = true
		_prelude_fade.color = Color(0.0, 0.0, 0.0, 1.0)
	if _ui_layer:
		_ui_layer.visible = true

	# Spawn temporary passing sedan & start realistic tire-on-asphalt pass-by audio
	_spawn_cinematic_car()
	_play_car_tires_sfx()

	# Place cinematic camera across the night street facing the MAD KITCHEN exterior facade
	_fp_cam.fov = 56.0
	_fp_cam.global_position = Vector3(25.6, 2.05, 1.2)
	_fp_cam.look_at(Vector3(16.0, 2.15, 2.0), Vector3.UP)
	_fp_cam.current = true


func _begin_wakeup_phase() -> void:
	_prelude_active = false
	_cleanup_cinematic_prelude()
	_t = 0.0
	_step = 0
	_beat_wait = 0.0

	if _letterbox_top:
		_letterbox_top.visible = false
	if _letterbox_bot:
		_letterbox_bot.visible = false
	if _prelude_fade:
		_prelude_fade.visible = false

	if _mouse and is_instance_valid(_mouse):
		_mouse.visible = false
		_fp_cam.global_position = _mouse.global_position + Vector3(0.0, 0.25, 0.0)
	else:
		_fp_cam.global_position = Vector3(5.4, 0.35, -14.5)

	_fp_cam.fov = 72.0
	_cam_base_yaw = deg_to_rad(68.0)
	_cam_target_yaw = _cam_base_yaw
	_cam_target_pitch = deg_to_rad(-6.0)
	_fp_cam.rotation = Vector3(_cam_target_pitch, _cam_base_yaw, 0.0)
	_fp_cam.current = true

	if _eyelid_rect:
		_eyelid_rect.visible = true
	if _eyelid_mat:
		_eyelid_mat.set_shader_parameter("openness", 0.0)
		_eyelid_mat.set_shader_parameter("blur_amount", 1.0)
		_eyelid_mat.set_shader_parameter("darkness", 0.85)

	# Swipe 2x-Sized "Act 0" banner from Left -> Right!
	if _act_banner:
		var lbl := _act_banner.get_node_or_null("ActBannerLabel") as Label
		if lbl:
			lbl.text = "Act 0"
		_act_banner.offset_left = -520.0
		_act_banner.offset_right = -20.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(_act_banner, "offset_left", 28.0, 0.65)
		tw.tween_property(_act_banner, "offset_right", 390.0, 0.65)


func _spawn_cinematic_car() -> void:
	_cleanup_cinematic_prelude()
	_car_root = Node3D.new()
	_car_root.name = "CinematicPreludeCar"
	_car_root.position = Vector3(21.6, 0.0, 21.0)
	add_child(_car_root)

	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_color = Color(0.08, 0.10, 0.14)
	mat_body.roughness = 0.28
	mat_body.metallic = 0.55

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.04, 0.06, 0.09)
	mat_glass.roughness = 0.12
	mat_glass.metallic = 0.75

	var mat_tire := StandardMaterial3D.new()
	mat_tire.albedo_color = Color(0.05, 0.05, 0.06)
	mat_tire.roughness = 0.92

	var mat_rim := StandardMaterial3D.new()
	mat_rim.albedo_color = Color(0.70, 0.72, 0.76)
	mat_rim.metallic = 0.8
	mat_rim.roughness = 0.3

	var mat_headlight := StandardMaterial3D.new()
	mat_headlight.albedo_color = Color(1.0, 0.96, 0.82)
	mat_headlight.emission_enabled = true
	mat_headlight.emission = Color(1.0, 0.92, 0.68)
	mat_headlight.emission_energy_multiplier = 4.5

	var mat_taillight := StandardMaterial3D.new()
	mat_taillight.albedo_color = Color(1.0, 0.14, 0.10)
	mat_taillight.emission_enabled = true
	mat_taillight.emission = Color(1.0, 0.10, 0.08)
	mat_taillight.emission_energy_multiplier = 4.0

	# Lower chassis + upper cabin (car faces -Z so it drives Left -> Right across camera)
	var body_mi := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(1.88, 0.76, 4.45)
	body_mi.mesh = body_box
	body_mi.material_override = mat_body
	body_mi.position = Vector3(0.0, 0.68, 0.0)
	_car_root.add_child(body_mi)

	var cabin_mi := MeshInstance3D.new()
	var cabin_box := BoxMesh.new()
	cabin_box.size = Vector3(1.62, 0.64, 2.25)
	cabin_mi.mesh = cabin_box
	cabin_mi.material_override = mat_body
	cabin_mi.position = Vector3(0.0, 1.32, 0.18)
	_car_root.add_child(cabin_mi)

	var glass_mi := MeshInstance3D.new()
	var glass_box := BoxMesh.new()
	glass_box.size = Vector3(1.66, 0.46, 1.95)
	glass_mi.mesh = glass_box
	glass_mi.material_override = mat_glass
	glass_mi.position = Vector3(0.0, 1.30, 0.18)
	_car_root.add_child(glass_mi)

	# 4 Spinning Wheels
	_car_wheels.clear()
	for wx in [-0.92, 0.92]:
		for wz in [-1.38, 1.38]:
			var pivot := Node3D.new()
			pivot.position = Vector3(wx, 0.34, wz)
			var wmi := MeshInstance3D.new()
			var wcyl := CylinderMesh.new()
			wcyl.top_radius = 0.34
			wcyl.bottom_radius = 0.34
			wcyl.height = 0.24
			wcyl.radial_segments = 16
			wmi.mesh = wcyl
			wmi.material_override = mat_tire
			wmi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			pivot.add_child(wmi)
			var rmi := MeshInstance3D.new()
			var rcyl := CylinderMesh.new()
			rcyl.top_radius = 0.18
			rcyl.bottom_radius = 0.18
			rcyl.height = 0.26
			rcyl.radial_segments = 10
			rmi.mesh = rcyl
			rmi.material_override = mat_rim
			rmi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			pivot.add_child(rmi)
			_car_root.add_child(pivot)
			_car_wheels.append(pivot)

	# Front Headlights (at -Z) + Real SpotLight3D beams sweeping across wet asphalt
	for hx in [-0.66, 0.66]:
		var hl := MeshInstance3D.new()
		var hbox := BoxMesh.new()
		hbox.size = Vector3(0.32, 0.16, 0.08)
		hl.mesh = hbox
		hl.material_override = mat_headlight
		hl.position = Vector3(hx, 0.72, -2.23)
		_car_root.add_child(hl)

		var beam := SpotLight3D.new()
		beam.position = Vector3(hx, 0.72, -2.30)
		beam.rotation_degrees = Vector3(-11.0, 0.0, 0.0)
		beam.light_color = Color(1.0, 0.94, 0.76)
		beam.light_energy = 7.5
		beam.spot_range = 24.0
		beam.spot_angle = 36.0
		beam.shadow_enabled = false
		_car_root.add_child(beam)

		# Rear Red Taillights (at +Z)
		var tl := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.36, 0.14, 0.08)
		tl.mesh = tbox
		tl.material_override = mat_taillight
		tl.position = Vector3(hx, 0.76, 2.23)
		_car_root.add_child(tl)


func _play_car_tires_sfx() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not ResourceLoader.exists(CAR_TIRES_SFX_PATH):
		return
	var stream := load(CAR_TIRES_SFX_PATH) as AudioStream
	if stream == null:
		return
	_car_sfx_player = AudioStreamPlayer.new()
	_car_sfx_player.name = "PreludeCarTiresAudio"
	_car_sfx_player.bus = &"SFX"
	_car_sfx_player.volume_db = -1.5
	_car_sfx_player.stream = stream
	add_child(_car_sfx_player)
	_car_sfx_player.play()


func _cleanup_cinematic_prelude() -> void:
	_car_wheels.clear()
	if _car_root != null and is_instance_valid(_car_root):
		_car_root.queue_free()
	_car_root = null
	if _car_sfx_player != null and is_instance_valid(_car_sfx_player):
		_car_sfx_player.stop()
		_car_sfx_player.stream = null
		_car_sfx_player.queue_free()
	_car_sfx_player = null


func _step_cinematic_prelude(delta: float) -> void:
	_prelude_t += delta

	# Keep Mouse strictly invisible during the entire prelude
	if _mouse and is_instance_valid(_mouse) and _mouse.visible:
		_mouse.visible = false

	# Shot 1 (0.0 .. 5.8s): Car drives Left->Right, camera lingers/glances at MAD KITCHEN storefront, then pans smoothly right to Alley Mouth!
	if _prelude_t < PRELUDE_SHOT1_END:
		var car_speed := 10.6
		if _car_root and is_instance_valid(_car_root):
			_car_root.position.z = 22.0 - _prelude_t * car_speed
			var wheel_spin := -(_prelude_t * car_speed) / 0.34
			for w in _car_wheels:
				if is_instance_valid(w):
					w.rotation.x = wheel_spin

		# 2-phase cinematic pan:
		# 0.0..3.3s: gentle glance across MAD KITCHEN storefront (Z: +0.6 -> -2.6) as car sweeps past
		# 3.3..5.8s: smooth right-pan from storefront (Z: -2.6) to the dark Alley Mouth (Z: -14.6)
		var glance_u := smoothstep(0.0, 3.3, _prelude_t)
		var alley_pan_u := smoothstep(3.15, 5.55, _prelude_t)
		var cam_z := lerpf(1.4, -0.6, glance_u) + lerpf(0.0, -4.6, alley_pan_u)
		var look_z := lerpf(0.6, -2.6, glance_u) + lerpf(0.0, -12.0, alley_pan_u)
		var look_y := lerpf(2.35, 2.20, glance_u) + lerpf(0.0, -0.65, alley_pan_u)
		_fp_cam.global_position = Vector3(25.6, 2.05, cam_z)
		_fp_cam.look_at(Vector3(16.0, look_y, look_z), Vector3.UP)

		# Fade-in at start (0..0.65s) and gentle dark dip into Shot 2 (5.45..5.8s)
		var fade_a := 0.0
		if _prelude_t < 0.65:
			fade_a = 1.0 - smoothstep(0.0, 0.65, _prelude_t)
		elif _prelude_t > PRELUDE_SHOT1_END - 0.35:
			fade_a = smoothstep(PRELUDE_SHOT1_END - 0.35, PRELUDE_SHOT1_END, _prelude_t)
		if _prelude_fade:
			_prelude_fade.color = Color(0.0, 0.0, 0.0, fade_a)
		return

	# Shot 2 (5.8 .. 10.6s — 4.8s slow atmospheric push-in into Dark Trash Alley, Mouse sprite HIDDEN!)
	if _prelude_t < PRELUDE_SHOT2_END:
		var t2 := _prelude_t - PRELUDE_SHOT1_END
		var dur2 := PRELUDE_SHOT2_END - PRELUDE_SHOT1_END
		var u2 := clampf(t2 / dur2, 0.0, 1.0)
		var ease2 := smoothstep(0.0, 1.0, u2)
		_fp_cam.fov = 58.0
		var alley_pos := Vector3(lerpf(14.5, 10.4, ease2), lerpf(1.48, 1.05, ease2), -14.62)
		var alley_look := Vector3(1.5, lerpf(0.88, 0.58, ease2), -14.48)
		_fp_cam.global_position = alley_pos
		_fp_cam.look_at(alley_look, Vector3.UP)

		var fade_a := 0.0
		if t2 < 0.50:
			fade_a = 1.0 - smoothstep(0.0, 0.50, t2)
		if _prelude_fade:
			_prelude_fade.color = Color(0.0, 0.0, 0.0, fade_a)
		return

	# Shot 3 (10.6 .. 12.0s): Slow Fade to Pitch Black -> Transition cleanly to Mouse Wake-Up!
	var t3 := _prelude_t - PRELUDE_SHOT2_END
	var fade_out := clampf(smoothstep(0.0, 0.90, t3), 0.0, 1.0)
	if _prelude_fade:
		_prelude_fade.color = Color(0.0, 0.0, 0.0, fade_out)
	if _prelude_t >= PRELUDE_TOTAL_DURATION:
		_begin_wakeup_phase()


func show_standalone_act_banner(act_title: String) -> void:
	## Reusable 2x-sized bottom-left swipe banner for Act 1 / Act 2 transitions!
	if DisplayServer.get_name() == "headless":
		return
	var tmp_layer := CanvasLayer.new()
	tmp_layer.layer = 19
	add_child(tmp_layer)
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
	tmp_layer.add_child(pan)
	var lbl := Label.new()
	lbl.text = act_title
	lbl.add_theme_font_size_override("font_size", 52)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	pan.add_child(lbl)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(pan, "offset_left", 28.0, 0.60)
	tw.parallel().tween_property(pan, "offset_right", 390.0, 0.60)
	tw.tween_interval(2.4)
	tw.tween_property(pan, "offset_left", -520.0, 0.55)
	tw.parallel().tween_property(pan, "offset_right", -20.0, 0.55)
	tw.tween_callback(tmp_layer.queue_free)


func _play_cue(cue_id: String) -> void:
	if _voice and is_instance_valid(_voice) and _voice.has_method("play_cue"):
		_voice.call("play_cue", cue_id, false)


func _is_voice_busy() -> bool:
	if _voice and is_instance_valid(_voice) and _voice.has_method("is_playing_voice"):
		return bool(_voice.call("is_playing_voice"))
	return false


func _enable_scent_trail() -> void:
	_scent_dissolved = false
	_scent_target_alpha = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if not _playing:
		return
	if event is InputEventKey:
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		if event.pressed and not event.echo:
			if event.physical_keycode == KEY_SPACE or event.physical_keycode == KEY_ENTER:
				_finish_act0(true)


func _process(delta: float) -> void:
	_update_vent_to_mouse_scent_ribbon(delta)

	if not _playing:
		return

	if _prelude_active:
		_step_cinematic_prelude(delta)
		return

	_t += delta
	_step_eyelid_animation()
	_step_camera_and_paws(delta)
	_step_cinematic_beats(delta)


func _update_vent_to_mouse_scent_ribbon(delta: float) -> void:
	# Dissolve scent trail & play ONLY "The source of the smell..." when Mouse walks near Loose Vent!
	if _scent_target_alpha > 0.0 and not _scent_dissolved and not _playing:
		if _mouse and is_instance_valid(_mouse):
			var dist_vent := Vector2(_mouse.global_position.x - LOOSE_VENT_POS.x, _mouse.global_position.z - LOOSE_VENT_POS.z).length()
			if dist_vent <= 2.6:
				_scent_dissolved = true
				_scent_target_alpha = 0.0
				if not _smell_source_played:
					_smell_source_played = true
					_play_cue("act0_smell_source")

	_scent_alpha = move_toward(_scent_alpha, _scent_target_alpha, delta * 0.90)
	if _scent_mesh_inst == null or _scent_imm == null:
		return
	if _scent_alpha <= 0.005:
		_scent_mesh_inst.visible = false
		return

	_scent_time += delta
	_scent_mesh_inst.visible = true
	_scent_imm.clear_surfaces()
	_scent_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	# Delicate thin thread (~4cm wide) with gentle traveling shimmer pulses from Vent -> Spawn!
	var half_w := 0.022
	for i in range(THREAD_SEGMENTS + 1):
		var u := float(i) / float(THREAD_SEGMENTS)
		var p := _sample_scent_path(u)
		var edge_a := sin(u * PI)
		var shimmer := 0.55 + 0.45 * sin(u * TAU * 4.0 - _scent_time * 3.2)
		var a := clampf(0.72 * edge_a * shimmer * _scent_alpha, 0.0, 0.85)
		var col := Color(1.0, 0.90, 0.46, a)
		_scent_imm.surface_set_color(col)
		_scent_imm.surface_add_vertex(p + Vector3(0.0, half_w, 0.0))
		_scent_imm.surface_set_color(col)
		_scent_imm.surface_add_vertex(p + Vector3(0.0, -half_w, 0.0))
	_scent_imm.surface_end()


func _step_eyelid_animation() -> void:
	if _eyelid_mat == null:
		return
	var open_v := 0.0
	var blur_v := 1.0
	var dark_v := 0.85
	if _t < 1.8:
		open_v = 0.0
	elif _t < 2.9:
		var u := (_t - 1.8) / 1.1
		open_v = lerpf(0.0, 0.36, u * u * (3.0 - 2.0 * u))
		blur_v = lerpf(1.0, 0.68, u)
		dark_v = lerpf(0.85, 0.45, u)
	elif _t < 3.4:
		var u := (_t - 2.9) / 0.5
		open_v = lerpf(0.36, 0.06, u)
		blur_v = 0.62
		dark_v = 0.42
	elif _t < 4.9:
		var u := (_t - 3.4) / 1.5
		var ease_u := 1.0 - pow(1.0 - u, 3.0)
		open_v = lerpf(0.06, 1.0, ease_u)
		blur_v = lerpf(0.62, 0.0, ease_u)
		dark_v = lerpf(0.42, 0.0, ease_u)
	else:
		open_v = 1.0
		blur_v = 0.0
		dark_v = 0.0
	_eyelid_mat.set_shader_parameter("openness", open_v)
	_eyelid_mat.set_shader_parameter("blur_amount", blur_v)
	_eyelid_mat.set_shader_parameter("darkness", dark_v)


func _step_camera_and_paws(delta: float) -> void:
	if _fp_cam:
		_fp_cam.rotation.y = lerp_angle(_fp_cam.rotation.y, _cam_target_yaw, 1.0 - exp(-2.6 * delta))
		_fp_cam.rotation.x = lerpf(_fp_cam.rotation.x, _cam_target_pitch, 1.0 - exp(-2.6 * delta))
	if _paws_rect:
		# Smooth steady rise + ultra-faint breathing sine bob (1.5px, slow 1.4 rad/s) when raised!
		var cur_y := lerpf(_paws_rect.offset_top, _paws_target_y, 1.0 - exp(-4.5 * delta))
		var gentle_sin := sin(_t * 1.4) * 1.5 if _paws_target_y < 180.0 else 0.0
		_paws_rect.offset_top = cur_y + gentle_sin
		_paws_rect.offset_bottom = cur_y + gentle_sin


func _step_cinematic_beats(delta: float) -> void:
	# Wait cleanly until previous voice finishes + generous breathing pause between beats!
	if _step >= 2:
		if _is_voice_busy():
			return
		_beat_wait -= delta
		if _beat_wait > 0.0:
			return

	match _step:
		0:
			if _t >= 2.6:
				_step = 1
				if _act_banner:
					var tw := create_tween()
					tw.set_parallel(true)
					tw.tween_property(_act_banner, "offset_left", -360.0, 0.50)
					tw.tween_property(_act_banner, "offset_right", -20.0, 0.50)
		1:
			if _t >= 4.9:
				_step = 2
				_play_cue("act0_awake")
				_beat_wait = 1.2
		2:
			_step = 3
			# Look around FIRST: turn head LEFT
			_cam_target_yaw = _cam_base_yaw + deg_to_rad(48.0)
			_cam_target_pitch = deg_to_rad(4.0)
			_beat_wait = 1.35
		3:
			_step = 4
			# Then turn head RIGHT looking around in confusion
			_cam_target_yaw = _cam_base_yaw - deg_to_rad(48.0)
			_cam_target_pitch = deg_to_rad(3.0)
			_beat_wait = 1.35
		4:
			_step = 5
			# Return toward center & NOW narrator speaks "Confused? Why is everything so massive?"
			_cam_target_yaw = _cam_base_yaw
			_cam_target_pitch = deg_to_rad(-4.0)
			_play_cue("act0_confused")
			_beat_wait = 1.6
		5:
			_step = 6
			# NOW raise the two Mouse Paws smoothly & steadily (lower Y offset so wrists stay grounded at bottom edge!)
			_cam_target_pitch = deg_to_rad(-8.0)
			_paws_target_y = 115.0
			_play_cue("act0_mouse_realize")
			_beat_wait = 1.9
		6:
			_step = 7
			_play_cue("act0_always")
			_beat_wait = 1.8
		7:
			_step = 8
			_play_cue("act0_who_am_i")
			_beat_wait = 2.0
		8:
			_step = 9
			if _voice and is_instance_valid(_voice) and _voice.has_method("unlock_identity"):
				_voice.call("unlock_identity")
			_play_cue("act0_subconscious")
			_beat_wait = 2.0
		9:
			_step = 10
			_paws_target_y = 320.0
			var to_vent := LOOSE_VENT_POS - _fp_cam.global_position
			_cam_target_yaw = atan2(-to_vent.x, -to_vent.z)
			_cam_target_pitch = deg_to_rad(1.5)
			_play_cue("act0_house_left")
			_beat_wait = 1.9
		10:
			_step = 11
			# Spawn fixed golden cheese scent trail from Loose Vent to Spawn!
			_enable_scent_trail()
			_play_cue("act0_scent")
			_beat_wait = 2.1
		11:
			_step = 12
			_paws_target_y = 720.0
			_play_cue("act0_hungry_cheese")
			_beat_wait = 2.0
		12:
			_finish_act0(false)


func _finish_act0(skipped: bool) -> void:
	if not _playing:
		return
	_playing = false
	_prelude_active = false
	_cleanup_cinematic_prelude()
	if _letterbox_top:
		_letterbox_top.visible = false
	if _letterbox_bot:
		_letterbox_bot.visible = false
	if _prelude_fade:
		_prelude_fade.visible = false
	if _ui_layer:
		_ui_layer.visible = false
	if _fp_cam:
		_fp_cam.current = false
	if _voice and is_instance_valid(_voice):
		if _voice.has_method("unlock_identity"):
			_voice.call("unlock_identity")
		if skipped and _voice.has_method("stop_current"):
			_voice.call("stop_current")
	_enable_scent_trail()

	if _mouse and is_instance_valid(_mouse):
		_mouse.process_mode = Node.PROCESS_MODE_INHERIT
		_mouse.visible = true
		_mouse.set_physics_process(true)
		if _mouse.camera_rig and _mouse.camera_rig.camera:
			# Align third-person CameraRig yaw/pitch with the ending Act 0 FP camera to prevent 1-frame snap!
			if _fp_cam and is_instance_valid(_fp_cam):
				_mouse.camera_rig.set("_yaw", _fp_cam.rotation.y)
				_mouse.camera_rig.set("_pitch", clampf(_fp_cam.rotation.x, deg_to_rad(-45.0), deg_to_rad(40.0)))
				_mouse.camera_rig.global_position = _mouse.global_position + Vector3(0.0, _mouse.camera_rig.standing_height, 0.0)
				_mouse.camera_rig.rotation = Vector3(0.0, _fp_cam.rotation.y, 0.0)
			_mouse.camera_rig.camera.current = true
			if _mouse.camera_rig.has_method("focus_toward_world_pos"):
				_mouse.camera_rig.focus_toward_world_pos(LOOSE_VENT_POS, 0.85, -14.0, false)
	act0_finished.emit()
