extends Node3D
## ============================================================================
## Act0IntroSequence — First-Person Awakening Cutscene + Dissolving Cheese Scent
## ============================================================================
## Plays ONLY on NEW GAME (skipped on CONTINUE & headless tests):
## 1) Pitch black + bottom-left "Act 0" banner swiping Left -> Right.
## 2) Realistic parabolic eyelid blink shader (blurry -> blink -> clear) in 1st-Person!
## 3) Looks Right, then Left -> Two cute Mouse Paws rise up in front of camera!
## 4) Reveals ??? -> You ("Tiềm thức của bạn"), pans to the Restaurant on the left.
## 5) Golden cheese-scent wispy smoke drifts out from the Loose Vent (X=-2.0, Z=-12.65)
##    and smoothly dissolves when Mouse walks close (<= 2.6m) during gameplay!
## 6) Smoothly returns to 3rd-Person CameraRig & unlocks controls. [Space] to skip!
## ============================================================================

signal act0_finished

const EYELID_SHADER := preload("res://shaders/eyelid_wakeup.gdshader")
const LOOSE_VENT_POS := Vector3(-2.0, 0.34, -12.75)

var _mouse: MouseController = null
var _voice: Node = null

var _playing: bool = false
var _t: float = 0.0
var _step: int = 0
var _paws_target_y: float = 420.0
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

var _scent_particles: GPUParticles3D = null
var _scent_active: bool = false
var _scent_dissolved: bool = false


func bind_targets(mouse: MouseController, voice_sys: Node) -> void:
	_mouse = mouse
	_voice = voice_sys


func _ready() -> void:
	_build_fp_camera()
	_build_act0_overlay_ui()
	_build_cheese_scent_smoke()


func _build_fp_camera() -> void:
	_fp_cam = Camera3D.new()
	_fp_cam.name = "Act0FirstPersonCam"
	_fp_cam.fov = 74.0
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
	_eyelid_mat.set_shader_parameter("darkness", 0.80)
	_eyelid_rect.material = _eyelid_mat
	_ui_layer.add_child(_eyelid_rect)

	# 2. First-Person Cute Mouse Paws Overlay (rises from bottom!)
	_paws_rect = TextureRect.new()
	_paws_rect.name = "MouseFirstPersonPaws"
	_paws_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paws_rect.offset_top = 420.0
	_paws_rect.offset_bottom = 420.0
	_paws_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paws_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_paws_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paws_abs := ProjectSettings.globalize_path("res://assets/ui/mouse_fp_paws.png")
	if FileAccess.file_exists(paws_abs):
		var img := Image.new()
		if img.load(paws_abs) == OK:
			_paws_rect.texture = ImageTexture.create_from_image(img)
	_ui_layer.add_child(_paws_rect)

	# 3. Bottom-Left "Act 0" Black Banner (swipes Left -> Right!)
	_act_banner = PanelContainer.new()
	_act_banner.name = "Act0SwipeBanner"
	_act_banner.anchor_left = 0.0
	_act_banner.anchor_right = 0.0
	_act_banner.anchor_top = 1.0
	_act_banner.anchor_bottom = 1.0
	_act_banner.offset_left = -360.0
	_act_banner.offset_right = -20.0
	_act_banner.offset_top = -104.0
	_act_banner.offset_bottom = -38.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.02, 0.02, 0.02, 0.94)
	bsb.content_margin_left = 28.0
	bsb.content_margin_right = 28.0
	bsb.content_margin_top = 10.0
	bsb.content_margin_bottom = 10.0
	_act_banner.add_theme_stylebox_override("panel", bsb)
	_ui_layer.add_child(_act_banner)

	var act_lbl := Label.new()
	act_lbl.text = "Act 0"
	act_lbl.add_theme_font_size_override("font_size", 28)
	act_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_act_banner.add_child(act_lbl)

	# 4. Subtle Skip Hint top-right
	_skip_lbl = Label.new()
	_skip_lbl.text = "[Space] Bỏ qua"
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


func _build_cheese_scent_smoke() -> void:
	# Soft wispy golden cheese aroma drifting out of the Loose Vent into the Alley!
	_scent_particles = GPUParticles3D.new()
	_scent_particles.name = "CheeseScentSmokeTrail"
	_scent_particles.position = LOOSE_VENT_POS
	_scent_particles.amount = 42
	_scent_particles.lifetime = 3.8
	_scent_particles.preprocess = 0.5
	_scent_particles.emitting = false

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(0.28, 0.14, 0.10)
	pmat.direction = Vector3(0.72, 0.24, -0.65)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 0.75
	pmat.initial_velocity_max = 1.35
	pmat.gravity = Vector3(0.0, 0.12, 0.0)
	pmat.damping_min = 0.15
	pmat.damping_max = 0.30
	pmat.scale_min = 0.35
	pmat.scale_max = 0.95
	pmat.color = Color(1.0, 0.86, 0.36, 0.42)
	_scent_particles.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.68, 0.68)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color(1.0, 0.88, 0.42, 0.36)
	# Soft radial puff texture generated procedurally in RAM (zero external asset needed!)
	var puff_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2((float(x) - 31.5) / 31.5, (float(y) - 31.5) / 31.5).length()
			var a := clampf(pow(maxf(1.0 - d, 0.0), 2.1), 0.0, 1.0)
			puff_img.set_pixel(x, y, Color(1.0, 0.92, 0.55, a))
	smat.albedo_texture = ImageTexture.create_from_image(puff_img)
	quad.material = smat
	_scent_particles.draw_pass_1 = quad
	add_child(_scent_particles)


func start_act0() -> void:
	if DisplayServer.get_name() == "headless":
		_enable_scent_trail()
		act0_finished.emit()
		return
	_playing = true
	_t = 0.0
	_step = 0
	_scent_dissolved = false
	_scent_active = false
	if _scent_particles:
		_scent_particles.emitting = false
	_paws_target_y = 440.0
	_paws_wiggle_active = false
	if _paws_rect:
		_paws_rect.offset_top = 440.0
		_paws_rect.offset_bottom = 440.0
		var paws_abs := ProjectSettings.globalize_path("res://assets/ui/mouse_fp_paws.png")
		if _paws_rect.texture == null and FileAccess.file_exists(paws_abs):
			var img := Image.new()
			if img.load(paws_abs) == OK:
				_paws_rect.texture = ImageTexture.create_from_image(img)

	if _mouse and is_instance_valid(_mouse):
		_mouse.set_physics_process(false)
		_mouse.visible = false
		_fp_cam.global_position = _mouse.global_position + Vector3(0.0, 0.25, 0.0)
	else:
		_fp_cam.global_position = Vector3(5.4, 0.35, -14.5)

	# Face straight down the alley (-X / +Z slightly)
	_cam_base_yaw = deg_to_rad(68.0)
	_cam_target_yaw = _cam_base_yaw
	_cam_target_pitch = deg_to_rad(-6.0)
	_fp_cam.rotation = Vector3(_cam_target_pitch, _cam_base_yaw, 0.0)
	_fp_cam.current = true

	if _eyelid_mat:
		_eyelid_mat.set_shader_parameter("openness", 0.0)
		_eyelid_mat.set_shader_parameter("blur_amount", 1.0)
		_eyelid_mat.set_shader_parameter("darkness", 0.85)
	if _ui_layer:
		_ui_layer.visible = true

	# Swipe "Act 0" banner from Left -> Right!
	if _act_banner:
		_act_banner.offset_left = -360.0
		_act_banner.offset_right = -20.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(_act_banner, "offset_left", 24.0, 0.55)
		tw.tween_property(_act_banner, "offset_right", 240.0, 0.55)


func _play_cue(cue_id: String) -> void:
	if _voice and is_instance_valid(_voice) and _voice.has_method("play_cue"):
		_voice.call("play_cue", cue_id, false)


func _enable_scent_trail() -> void:
	_scent_active = true
	_scent_dissolved = false
	if _scent_particles:
		_scent_particles.emitting = true


func _unhandled_input(event: InputEvent) -> void:
	if not _playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE or event.physical_keycode == KEY_ENTER:
			_finish_act0(true)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# After Act 0: dissolve the cheese scent smoke smoothly once Mouse walks close to the Loose Vent!
	if _scent_active and not _scent_dissolved and not _playing:
		if _mouse and is_instance_valid(_mouse):
			var dist_vent := Vector2(_mouse.global_position.x - LOOSE_VENT_POS.x, _mouse.global_position.z - LOOSE_VENT_POS.z).length()
			if dist_vent <= 2.6:
				_scent_dissolved = true
				_scent_active = false
				if _scent_particles:
					_scent_particles.emitting = false

	if not _playing:
		return

	_t += delta
	_step_eyelid_animation()
	_step_camera_and_paws(delta)
	_step_timeline_beats()


func _step_eyelid_animation() -> void:
	if _eyelid_mat == null:
		return
	var open_v := 0.0
	var blur_v := 1.0
	var dark_v := 0.85
	if _t < 1.5:
		open_v = 0.0
	elif _t < 2.35:
		# First groggy half-open squint
		var u := (_t - 1.5) / 0.85
		open_v = lerpf(0.0, 0.36, u * u * (3.0 - 2.0 * u))
		blur_v = lerpf(1.0, 0.68, u)
		dark_v = lerpf(0.85, 0.45, u)
	elif _t < 2.75:
		# Natural quick blink shut
		var u := (_t - 2.35) / 0.40
		open_v = lerpf(0.36, 0.06, u)
		blur_v = 0.62
		dark_v = 0.42
	elif _t < 3.95:
		# Smoothly open wide & vision clears up!
		var u := (_t - 2.75) / 1.20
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
		_fp_cam.rotation.y = lerp_angle(_fp_cam.rotation.y, _cam_target_yaw, 1.0 - exp(-3.2 * delta))
		_fp_cam.rotation.x = lerpf(_fp_cam.rotation.x, _cam_target_pitch, 1.0 - exp(-3.2 * delta))
	if _paws_rect:
		var cur_y := lerpf(_paws_rect.offset_top, _paws_target_y, 1.0 - exp(-5.5 * delta))
		var wig := sin(_t * 6.5) * 14.0 if _paws_wiggle_active else 0.0
		_paws_rect.offset_top = cur_y + wig
		_paws_rect.offset_bottom = cur_y + wig


func _step_timeline_beats() -> void:
	if _step == 0 and _t >= 2.2:
		_step = 1
		# Slide Act 0 banner back out
		if _act_banner:
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(_act_banner, "offset_left", -360.0, 0.45)
			tw.tween_property(_act_banner, "offset_right", -20.0, 0.45)
	elif _step == 1 and _t >= 3.8:
		_step = 2
		_play_cue("act0_awake")
	elif _step == 2 and _t >= 6.4:
		_step = 3
		# Surprised look RIGHT
		_cam_target_yaw = _cam_base_yaw - deg_to_rad(46.0)
		_cam_target_pitch = deg_to_rad(4.0)
		_play_cue("act0_confused")
	elif _step == 3 and _t >= 8.2:
		_step = 4
		# Surprised look LEFT
		_cam_target_yaw = _cam_base_yaw + deg_to_rad(44.0)
	elif _step == 4 and _t >= 10.4:
		_step = 5
		# Center view & RAISE TWO MOUSE PAWS!
		_cam_target_yaw = _cam_base_yaw
		_cam_target_pitch = deg_to_rad(-10.0)
		_paws_target_y = 26.0
		_paws_wiggle_active = true
		_play_cue("act0_mouse_realize")
	elif _step == 5 and _t >= 13.7:
		_step = 6
		_play_cue("act0_always")
	elif _step == 6 and _t >= 15.9:
		_step = 7
		_play_cue("act0_who_am_i")
	elif _step == 7 and _t >= 18.3:
		_step = 8
		# Unlock ??? -> You RIGHT HERE!
		if _voice and is_instance_valid(_voice) and _voice.has_method("unlock_identity"):
			_voice.call("unlock_identity")
		_play_cue("act0_subconscious")
	elif _step == 8 and _t >= 20.6:
		_step = 9
		# Lower paws slightly & pan camera toward the Restaurant & Loose Vent on the left!
		_paws_target_y = 160.0
		_paws_wiggle_active = false
		var to_vent := LOOSE_VENT_POS - _fp_cam.global_position
		_cam_target_yaw = atan2(-to_vent.x, -to_vent.z)
		_cam_target_pitch = deg_to_rad(2.0)
		_play_cue("act0_house_left")
	elif _step == 9 and _t >= 23.2:
		_step = 10
		# Golden Cheese Scent Smoke begins drifting from Loose Vent!
		_enable_scent_trail()
		_play_cue("act0_scent")
	elif _step == 10 and _t >= 26.4:
		_step = 11
		_paws_target_y = 440.0
		_play_cue("act0_hungry_cheese")
	elif _step == 11 and _t >= 31.8:
		_finish_act0(false)


func _finish_act0(skipped: bool) -> void:
	if not _playing:
		return
	_playing = false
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

	# Return seamlessly to 3rd-Person Mouse CameraRig & unlock controls!
	if _mouse and is_instance_valid(_mouse):
		_mouse.visible = true
		_mouse.set_physics_process(true)
		if _mouse.camera_rig and _mouse.camera_rig.camera:
			_mouse.camera_rig.camera.current = true
			if _mouse.camera_rig.has_method("focus_toward_world_pos"):
				_mouse.camera_rig.focus_toward_world_pos(LOOSE_VENT_POS, 0.85, -14.0, false)
	act0_finished.emit()
