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
const LOOSE_VENT_POS := Vector3(-2.0, 0.36, -12.75)
const ALLEY_BEND_POS := Vector3(-2.0, 0.42, -14.50)
const SPAWN_SCENT_END := Vector3(5.2, 0.36, -14.50)
const THREAD_SEGMENTS: int = 56

var _mouse: MouseController = null
var _voice: Node = null

var _playing: bool = false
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


func reset_act0() -> void:
	var was_playing := _playing
	_playing = false
	_t = 0.0
	_step = 0
	_beat_wait = 0.0
	_scent_dissolved = false
	_smell_source_played = false
	_scent_alpha = 0.0
	_scent_target_alpha = 0.0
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

	# 4. Subtle Skip Hint top-right (unified with Prologue!)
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
		_paws_rect.offset_top = 520.0
		_paws_rect.offset_bottom = 520.0

	if _mouse and is_instance_valid(_mouse):
		_mouse.process_mode = Node.PROCESS_MODE_DISABLED
		_mouse.set_physics_process(false)
		_mouse.visible = false
		_fp_cam.global_position = _mouse.global_position + Vector3(0.0, 0.25, 0.0)
	else:
		_fp_cam.global_position = Vector3(5.4, 0.35, -14.5)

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
