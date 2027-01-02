extends Node3D
class_name AlleyRatGuideNPC
## ============================================================================
## AlleyRatGuideNPC — "Ông Tí Già" (Old Alley Rat Mentor in Act 0)
## ============================================================================
## - Small mouse-sized 8-dir static turnaround billboard (old_alley_rat_8dir.png).
## - Raggedy camp: crooked straw mat + flimsy tilted scrap roof propped on two
##   thin wooden sticks + tiny glowing candle stub.
## - Uses the game's unified SubconsciousVoiceSystem + res://data/dialogues.json
##   (ZERO hardcoded subtitle boxes!), with close-up zoom-in Camera3D lock!
## - Energetic "HoHoHo!" double-bounce triggered automatically on every new line!
## - Full cartoon dust-cloud spam on EVERY item trade:
##     1) Banana Peel -> "You received: Yellowprint!" (flat banana-peel schematic [B])
##     2) Pebble -> Crafted "Stone Pen"
##     3) Broken Mirror -> Crafted "Framed Standing Mirror"
## ============================================================================

const OLD_RAT_8DIR_PATH := "res://assets/sprites/old_alley_rat_8dir.png"
const OLD_RAT_TEX_PATH := "res://assets/sprites/old_alley_rat_idle.png"
const FALLBACK_RAT_TEX := preload("res://assets/sprites/mouse_8dir.png")
const INWARD_OUTLINE_SHADER := preload("res://shaders/sprite_ink_outline.gdshader")
const BANANA_BLUEPRINT_PATH := "res://assets/ui/banana_blueprint.jpg"
const OLD_RAT_BLIP_PATH := "res://assets/audio/sfx/old_rat_blip.wav"
const WORKSHOP_CRAFT_SFX_PATH := "res://assets/audio/sfx/old_rat_workshop_craft.wav"
const ALLEY_QUEST_ITEM_SCRIPT := preload("res://scripts/interactables/AlleyQuestItem.gd")
const ALLEY_PAPER_PROP_SCRIPT := preload("res://scripts/interactables/AlleyPaperProp.gd")
const PUSHABLE_MIRROR_SCRIPT := preload("res://scripts/interactables/PushableMirrorProp.gd")

@export var interact_radius: float = 0.88
@export var facing_angle_rad: float = 3.58  # ~205 deg: faces SW toward alley & Mouse spawn

var _mouse: MouseController = null
var _alley_intro: Node = null
var _chef: Node3D = null
var _sprite: Sprite3D = null
var _warm_light: OmniLight3D = null
var _prompt_lbl: Label3D = null
var _dialogue_cam: Camera3D = null
var _blip_player: AudioStreamPlayer = null
var _craft_sfx_3d: AudioStreamPlayer3D = null
var _dust_tex: ImageTexture = null

# Minimal UI layer ONLY for Yellowprint viewer & receive toast (subtitles use SubconsciousVoiceSystem!)
var _ui_layer: CanvasLayer = null
var _receive_banner: PanelContainer = null
var _receive_lbl: Label = null
var _blueprint_overlay: Control = null
var _blueprint_tex_rect: TextureRect = null
var _blueprint_open: bool = false
var _has_blueprint: bool = false

# Dialogue, 1st-person zoom, side-to-side wobble & E-spam guard
var _anim_time: float = 0.0
var _bounce_t: float = 0.0
var _in_dialogue: bool = false
var _active_cue_id: String = ""
var _cam_zoom_t: float = 0.0
var _fp_start_pos: Vector3 = Vector3.ZERO
var _interact_cooldown: float = 0.0
var _yap_cursor: int = 0
var _is_8dir_sheet: bool = false
var _greeted_by_you: bool = false
var _svs_connected: bool = false

# Cartoon Dust Storm crafting state (100% diegetic — NO camera lock, NO cutscene freeze!)
var _dust_active: bool = false
var _dust_timer: float = 0.0
var _craft_sfx_timer: float = 0.0
var _dust_puffs: Array[Node3D] = []
var _pending_craft_kind: String = ""
var _spawned_crafted_items: Array[Node] = []

# Chef-avoidance hiding state ("trốn khi Đầu Bếp ra hẻm, sau đó chém gió back in my day!")
var _hiding_from_chef: bool = false
var _hide_reappear_timer: float = 0.0
var _saw_chef_in_alley: bool = false
var _bragged_about_chef: bool = false
var _in_range_best: bool = false

# Heroic Ending 2 fight state (tent stays stationary at _home_pos!)
var _heroic_fighting: bool = false
var _home_pos: Vector3 = Vector3.ZERO
var _fight_cloud_root: Node3D = null
var _fight_puffs: Array[MeshInstance3D] = []
var _fight_icons: Array[Label3D] = []


func bind_context(mouse: MouseController, alley_intro: Node, chef: Node3D = null) -> void:
	_mouse = mouse
	_alley_intro = alley_intro
	_chef = chef


func _ready() -> void:
	_home_pos = position
	_build_ragged_camp_and_sprite()
	_build_dialogue_camera()
	_build_ui()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_run_reset):
		gm.run_reset.connect(_on_run_reset)


func _get_svs() -> Node:
	if not is_inside_tree() or get_tree() == null:
		return null
	var svs := get_tree().get_first_node_in_group("subconscious_voice")
	if svs != null and not _svs_connected:
		_svs_connected = true
		if svs.has_signal("line_started") and not svs.is_connected("line_started", _on_svs_line_started):
			svs.connect("line_started", _on_svs_line_started)
		if svs.has_signal("cue_finished") and not svs.is_connected("cue_finished", _on_svs_cue_finished):
			svs.connect("cue_finished", _on_svs_cue_finished)
	return svs


func _exit_tree() -> void:
	if _blip_player and is_instance_valid(_blip_player):
		_blip_player.stop()
		_blip_player.stream = null
	if _craft_sfx_3d and is_instance_valid(_craft_sfx_3d):
		_craft_sfx_3d.stop()
		_craft_sfx_3d.stream = null


func _on_run_reset() -> void:
	_close_dialogue(true)
	_set_blueprint_open(false)
	_clear_dust_puffs()
	_clear_fight_cloud()
	_dust_active = false
	_pending_craft_kind = ""
	_heroic_fighting = false
	_hiding_from_chef = false
	_hide_reappear_timer = 0.0
	_saw_chef_in_alley = false
	_bragged_about_chef = false
	_in_range_best = false
	_has_blueprint = false
	_yap_cursor = 0
	_greeted_by_you = false
	_interact_cooldown = 0.0
	position = _home_pos
	if _sprite:
		_sprite.visible = true
		_sprite.position = Vector3(0.0, 0.018, 0.0)
		_sprite.rotation = Vector3.ZERO
		_sprite.scale = Vector3.ONE
	for it in _spawned_crafted_items:
		if is_instance_valid(it):
			if CarryableItem._currently_carried == it:
				CarryableItem._currently_carried = null
			it.queue_free()
	_spawned_crafted_items.clear()


func _build_ragged_camp_and_sprite() -> void:
	var mat_straw := StandardMaterial3D.new()
	mat_straw.albedo_color = Color(0.56, 0.45, 0.28)
	mat_straw.roughness = 0.96

	var mat_straw_fray := StandardMaterial3D.new()
	mat_straw_fray.albedo_color = Color(0.42, 0.33, 0.20)
	mat_straw_fray.roughness = 0.98

	var mat_scrap_roof := StandardMaterial3D.new()
	mat_scrap_roof.albedo_color = Color(0.36, 0.28, 0.21)
	mat_scrap_roof.roughness = 0.95

	var mat_patch := StandardMaterial3D.new()
	mat_patch.albedo_color = Color(0.52, 0.46, 0.36)
	mat_patch.roughness = 0.94

	var mat_stick := StandardMaterial3D.new()
	mat_stick.albedo_color = Color(0.30, 0.20, 0.12)
	mat_stick.roughness = 0.92

	var mat_candle := StandardMaterial3D.new()
	mat_candle.albedo_color = Color(0.88, 0.82, 0.68)
	mat_candle.roughness = 0.80

	var mat_flame := StandardMaterial3D.new()
	mat_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_flame.albedo_color = Color(1.0, 0.86, 0.38)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(1.0, 0.72, 0.20)
	mat_flame.emission_energy_multiplier = 3.2

	# 1. Ragged crooked woven straw mat ("cái chiếu rách")
	var mat_mesh := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(0.84, 0.016, 0.62)
	mat_mesh.mesh = mb
	mat_mesh.position = Vector3(0.0, 0.008, 0.0)
	mat_mesh.rotation_degrees = Vector3(0.0, 7.0, 0.0)
	mat_mesh.material_override = mat_straw
	add_child(mat_mesh)

	for fi in 3:
		var fray := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.24, 0.018, 0.12)
		fray.mesh = fb
		fray.position = Vector3(-0.34 + float(fi) * 0.32, 0.010, -0.26 if fi % 2 == 0 else 0.25)
		fray.rotation_degrees = Vector3(0.0, -14.0 + float(fi) * 18.0, 0.0)
		fray.material_override = mat_straw_fray
		add_child(fray)

	# 2. Flimsy crooked scrap roof ("cái mái dỏm") propped on two thin wooden sticks
	var roof := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.96, 0.026, 0.72)
	roof.mesh = rb
	roof.position = Vector3(0.02, 0.56, 0.04)
	roof.rotation_degrees = Vector3(-20.0, 4.0, -7.5)
	roof.material_override = mat_scrap_roof
	add_child(roof)

	var patch := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.36, 0.030, 0.28)
	patch.mesh = pb
	patch.position = Vector3(-0.20, 0.59, -0.02)
	patch.rotation_degrees = Vector3(-20.0, 14.0, -7.5)
	patch.material_override = mat_patch
	add_child(patch)

	var stick_specs := [
		{ "pos": Vector3(-0.38, 0.31, -0.22), "rot": Vector3(8.0, 0.0, -9.0), "h": 0.66 },
		{ "pos": Vector3(0.38, 0.27, -0.20), "rot": Vector3(6.0, 0.0, 11.0), "h": 0.58 },
	]
	for sp in stick_specs:
		var stick := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.011
		sc.bottom_radius = 0.015
		sc.height = float(sp["h"])
		sc.radial_segments = 7
		stick.mesh = sc
		stick.position = sp["pos"] as Vector3
		stick.rotation_degrees = sp["rot"] as Vector3
		stick.material_override = mat_stick
		add_child(stick)

	# 3. Tiny melted candle stub + cozy bread crust prop + dark Mouse-Hole archway in brick wall behind him!
	var mat_void_hole := StandardMaterial3D.new()
	mat_void_hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void_hole.albedo_color = Color(0.015, 0.012, 0.012)
	var mat_arch := StandardMaterial3D.new()
	mat_arch.albedo_color = Color(0.24, 0.18, 0.13)
	mat_arch.roughness = 0.94

	# Mouse-hole arch on wall behind Ông Tí Già (+Z wall at Z = +0.34)
	var hole_arch := MeshInstance3D.new()
	var ha_cyl := CylinderMesh.new()
	ha_cyl.top_radius = 0.22; ha_cyl.bottom_radius = 0.22; ha_cyl.height = 0.08
	hole_arch.mesh = ha_cyl
	hole_arch.position = Vector3(0.0, 0.22, 0.33)
	hole_arch.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	hole_arch.material_override = mat_arch
	add_child(hole_arch)
	var hole_inner := MeshInstance3D.new()
	var hi_cyl := CylinderMesh.new()
	hi_cyl.top_radius = 0.17; hi_cyl.bottom_radius = 0.17; hi_cyl.height = 0.10
	hole_inner.mesh = hi_cyl
	hole_inner.position = Vector3(0.0, 0.20, 0.31)
	hole_inner.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	hole_inner.material_override = mat_void_hole
	add_child(hole_inner)
	var hole_base := MeshInstance3D.new()
	var hb_box := BoxMesh.new()
	hb_box.size = Vector3(0.34, 0.20, 0.10)
	hole_base.mesh = hb_box
	hole_base.position = Vector3(0.0, 0.10, 0.31)
	hole_base.material_override = mat_void_hole
	add_child(hole_base)

	# Solid StaticBody3D shelter collision box so Mouse CANNOT clip inside Ông Tí Già's tent!
	var tent_col_body := StaticBody3D.new()
	tent_col_body.name = "OldRatTentCollision"
	tent_col_body.collision_layer = 1
	tent_col_body.collision_mask = 0
	var tent_col := CollisionShape3D.new()
	var tent_box := BoxShape3D.new()
	tent_box.size = Vector3(0.92, 0.72, 0.70)
	tent_col.shape = tent_box
	tent_col.position = Vector3(0.0, 0.36, 0.04)
	tent_col_body.add_child(tent_col)
	add_child(tent_col_body)

	# Tiny stale bread crust & tin-can candle stub on the mat
	var mat_bread := StandardMaterial3D.new()
	mat_bread.albedo_color = Color(0.76, 0.56, 0.30)
	mat_bread.roughness = 0.92
	var bread := MeshInstance3D.new()
	var br_box := BoxMesh.new()
	br_box.size = Vector3(0.11, 0.045, 0.08)
	bread.mesh = br_box
	bread.position = Vector3(0.24, 0.038, -0.14)
	bread.rotation_degrees = Vector3(0.0, 22.0, 0.0)
	bread.material_override = mat_bread
	add_child(bread)

	var candle := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.026
	cc.bottom_radius = 0.032
	cc.height = 0.075
	candle.mesh = cc
	candle.position = Vector3(-0.32, 0.045, -0.18)
	candle.material_override = mat_candle
	add_child(candle)

	var flame := MeshInstance3D.new()
	var fl_sph := SphereMesh.new()
	fl_sph.radius = 0.024
	fl_sph.height = 0.056
	flame.mesh = fl_sph
	flame.position = Vector3(-0.32, 0.105, -0.18)
	flame.material_override = mat_flame
	add_child(flame)

	_warm_light = OmniLight3D.new()
	_warm_light.position = Vector3(-0.28, 0.32, -0.22)
	_warm_light.light_color = Color(1.0, 0.78, 0.38)
	_warm_light.light_energy = 1.25
	_warm_light.omni_range = 3.2
	_warm_light.shadow_enabled = false
	add_child(_warm_light)

	# 4. Small Mouse-Sized 8-Direction Static Billboard Sprite!
	_sprite = Sprite3D.new()
	_sprite.name = "OldRatSprite"
	_sprite.position = Vector3(0.0, 0.018, 0.0)
	_sprite.offset = Vector2(0.0, 120.0)
	_sprite.pixel_size = 0.00142
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.alpha_scissor_threshold = 0.45
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.modulate = Color(0.94, 0.90, 0.84, 1.0)

	var tex8: Texture2D = load(OLD_RAT_8DIR_PATH) as Texture2D if ResourceLoader.exists(OLD_RAT_8DIR_PATH) else null
	if tex8 != null:
		_sprite.texture = tex8
		_sprite.hframes = 4
		_sprite.vframes = 2
		_sprite.frame = 0
		_is_8dir_sheet = true
	else:
		var tex: Texture2D = load(OLD_RAT_TEX_PATH) as Texture2D if ResourceLoader.exists(OLD_RAT_TEX_PATH) else null
		_sprite.texture = tex if tex != null else FALLBACK_RAT_TEX
		_sprite.hframes = 2 if tex != null else 4
		_sprite.vframes = 2
		_sprite.frame = 0
		_is_8dir_sheet = (tex == null)

	var mat := ShaderMaterial.new()
	mat.shader = INWARD_OUTLINE_SHADER
	mat.set_shader_parameter("sprite_tex", _sprite.texture)
	mat.set_shader_parameter("inward_px", 1.85)
	mat.set_shader_parameter("modulate_color", _sprite.modulate)
	_sprite.material_override = mat
	add_child(_sprite)

	_prompt_lbl = Label3D.new()
	_prompt_lbl.font_size = 30
	_prompt_lbl.pixel_size = 0.0028
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.modulate = Color(1.0, 0.92, 0.56, 0.95)
	_prompt_lbl.outline_modulate = Color(0.05, 0.05, 0.06, 1.0)
	_prompt_lbl.outline_size = 6
	_prompt_lbl.position = Vector3(-0.42, 0.24, -0.18)
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)


func _build_dialogue_camera() -> void:
	_dialogue_cam = Camera3D.new()
	_dialogue_cam.name = "OldRatDialogueCam"
	_dialogue_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dialogue_cam.fov = 38.0
	_dialogue_cam.current = false
	add_child(_dialogue_cam)

	_blip_player = AudioStreamPlayer.new()
	_blip_player.name = "OldRatVoiceBlip"
	_blip_player.bus = &"SFX"
	_blip_player.volume_db = -3.0
	if ResourceLoader.exists(OLD_RAT_BLIP_PATH):
		_blip_player.stream = load(OLD_RAT_BLIP_PATH) as AudioStream
	add_child(_blip_player)

	_craft_sfx_3d = AudioStreamPlayer3D.new()
	_craft_sfx_3d.name = "OldRatWorkshopSFX3D"
	_craft_sfx_3d.bus = &"SFX"
	_craft_sfx_3d.unit_size = 2.8
	_craft_sfx_3d.max_distance = 14.0
	_craft_sfx_3d.volume_db = 0.5
	if ResourceLoader.exists(WORKSHOP_CRAFT_SFX_PATH):
		_craft_sfx_3d.stream = load(WORKSHOP_CRAFT_SFX_PATH) as AudioStream
	elif FileAccess.file_exists(WORKSHOP_CRAFT_SFX_PATH):
		_craft_sfx_3d.stream = _load_wav_direct(WORKSHOP_CRAFT_SFX_PATH)
	add_child(_craft_sfx_3d)


func _load_wav_direct(res_path: String) -> AudioStreamWAV:
	var bytes := FileAccess.get_file_as_bytes(res_path)
	if bytes.size() < 44:
		return null
	var channels := bytes.decode_u16(22)
	var sample_rate := bytes.decode_u32(24)
	var bits := bytes.decode_u16(34)
	var pos := 12
	while pos + 8 <= bytes.size():
		var cid := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var csz := bytes.decode_u32(pos + 4)
		pos += 8
		if cid == "data":
			var wav := AudioStreamWAV.new()
			wav.data = bytes.slice(pos, mini(pos + csz, bytes.size()))
			wav.mix_rate = sample_rate
			wav.stereo = (channels >= 2)
			wav.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
			return wav
		pos += csz + (csz % 2)
	return null


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "OldRatItemLayer"
	_ui_layer.layer = 14
	add_child(_ui_layer)

	# 1. "You received: Yellowprint!" Toast Banner
	_receive_banner = PanelContainer.new()
	_receive_banner.anchor_left = 0.28
	_receive_banner.anchor_right = 0.72
	_receive_banner.anchor_top = 0.14
	_receive_banner.anchor_bottom = 0.14
	_receive_banner.offset_top = 0.0
	_receive_banner.offset_bottom = 54.0
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(0.08, 0.06, 0.04, 0.92)
	rsb.border_color = Color(1.0, 0.84, 0.32, 0.95)
	rsb.set_border_width_all(2)
	rsb.set_corner_radius_all(6)
	rsb.content_margin_left = 18.0
	rsb.content_margin_right = 18.0
	rsb.content_margin_top = 10.0
	rsb.content_margin_bottom = 10.0
	_receive_banner.add_theme_stylebox_override("panel", rsb)
	_receive_banner.visible = false
	_ui_layer.add_child(_receive_banner)

	_receive_lbl = Label.new()
	_receive_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_receive_lbl.add_theme_font_size_override("font_size", 22)
	_receive_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
	_receive_banner.add_child(_receive_lbl)

	# 2. Full-Bleed Banana Yellowprint Viewer (press [B] anytime after receiving!)
	_blueprint_overlay = Control.new()
	_blueprint_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blueprint_overlay.visible = false
	_ui_layer.add_child(_blueprint_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.78)
	_blueprint_overlay.add_child(dim)

	_blueprint_tex_rect = TextureRect.new()
	_blueprint_tex_rect.anchor_left = 0.12
	_blueprint_tex_rect.anchor_right = 0.88
	_blueprint_tex_rect.anchor_top = 0.10
	_blueprint_tex_rect.anchor_bottom = 0.84
	_blueprint_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_blueprint_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(BANANA_BLUEPRINT_PATH):
		_blueprint_tex_rect.texture = load(BANANA_BLUEPRINT_PATH) as Texture2D
	_blueprint_overlay.add_child(_blueprint_tex_rect)

	var bp_hint := Label.new()
	bp_hint.name = "BlueprintCloseHint"
	bp_hint.anchor_left = 0.15
	bp_hint.anchor_right = 0.85
	bp_hint.anchor_top = 0.87
	bp_hint.anchor_bottom = 0.94
	bp_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bp_hint.add_theme_font_size_override("font_size", 18)
	bp_hint.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76, 0.92))
	bp_hint.text = "[B / Esc / E] Đóng Yellowprint Vỏ Chuối"
	_blueprint_overlay.add_child(bp_hint)


func _tr(vi: String, en: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi, en))
	return vi


func _on_svs_line_started(cue_id: String, _line_idx: int) -> void:
	if not cue_id.begins_with("old_rat_"):
		return
	# Energetic Paper-Mario side-to-side rocking wobble + warm voice blip on every line!
	_bounce_t = 0.65
	if _blip_player and _blip_player.stream != null and DisplayServer.get_name() != "headless":
		_blip_player.pitch_scale = randf_range(0.88, 1.12)
		_blip_player.play()


func _on_svs_cue_finished(_cue_id: String) -> void:
	_active_cue_id = ""


func _unhandled_input(event: InputEvent) -> void:
	if _blueprint_open:
		if event is InputEventKey and event.pressed and not event.echo:
			var vp := get_viewport()
			if vp: vp.set_input_as_handled()
			var kc := (event as InputEventKey).physical_keycode
			if kc in [KEY_B, KEY_ESCAPE, KEY_E, KEY_SPACE, KEY_ENTER]:
				_set_blueprint_open(false)
		return

	if _in_dialogue:
		if event is InputEventKey and event.pressed and not event.echo:
			var vp := get_viewport()
			if vp: vp.set_input_as_handled()
			if _dust_active:
				return
			var kc := (event as InputEventKey).physical_keycode
			if kc == KEY_ESCAPE:
				var svs := _get_svs()
				if svs and svs.has_method("stop_current"):
					svs.call("stop_current")
				_pending_craft_kind = ""
				_close_dialogue(false)
			elif kc in [KEY_E, KEY_SPACE, KEY_ENTER]:
				var svs := _get_svs()
				if svs and svs.has_method("advance_current_line"):
					svs.call("advance_current_line")
		elif event is InputEventMouseButton and event.pressed:
			var vp := get_viewport()
			if vp: vp.set_input_as_handled()
			if not _dust_active:
				var svs := _get_svs()
				if svs and svs.has_method("advance_current_line"):
					svs.call("advance_current_line")
		return

	if _in_range_best and not _hiding_from_chef and not _dust_active and _interact_cooldown <= 0.0 and event.is_action_pressed("interact"):
		var vp_i := get_viewport()
		if vp_i: vp_i.set_input_as_handled()
		_start_interaction()
		return

	if _has_blueprint and event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_B:
			if _mouse and is_instance_valid(_mouse) and _mouse.visible and _mouse.global_position.z <= -11.5:
				var vp := get_viewport()
				if vp: vp.set_input_as_handled()
				_set_blueprint_open(true)


func _process(delta: float) -> void:
	_anim_time += delta
	if _bounce_t > 0.0:
		_bounce_t = maxf(_bounce_t - delta, 0.0)
	if _interact_cooldown > 0.0:
		_interact_cooldown = maxf(_interact_cooldown - delta, 0.0)

	if _warm_light:
		_warm_light.light_energy = 1.18 + sin(_anim_time * 9.5) * 0.12 + cos(_anim_time * 16.0) * 0.06

	# First-Person Mouse POV dialogue camera zooming gently straight onto Ông Tí Già!
	if _in_dialogue and _dialogue_cam:
		_cam_zoom_t = minf(_cam_zoom_t + delta * 3.2, 1.0)
		var ez := 1.0 - pow(1.0 - _cam_zoom_t, 3.0)
		_dialogue_cam.fov = lerpf(56.0, 38.0, ez)
		var target_face := global_position + Vector3(0.0, 0.21, 0.0)
		var dir_to_mouse := (_fp_start_pos - target_face)
		dir_to_mouse.y = 0.0
		if dir_to_mouse.length_squared() < 0.01:
			dir_to_mouse = Vector3(-0.3, 0.0, -1.0)
		dir_to_mouse = dir_to_mouse.normalized()
		var close_pos := target_face + dir_to_mouse * 0.72 + Vector3(0.0, 0.05, 0.0)
		_dialogue_cam.global_position = _fp_start_pos.lerp(close_pos, ez)
		_dialogue_cam.look_at(target_face, Vector3.UP)
		# Safety guard against E-spam / SVS busy lock: never leave Mouse frozen!
		if not _dust_active and not _active_cue_id.is_empty():
			var svs := _get_svs()
			if svs != null and svs.has_method("is_playing_voice") and not bool(svs.call("is_playing_voice")):
				_on_svs_cue_finished(_active_cue_id)

	if _dust_active:
		_step_dust_storm(delta)
	elif not _heroic_fighting:
		_update_chef_hide_state(delta)
		if not _hiding_from_chef:
			_check_dropped_items_in_tent()

	if _heroic_fighting:
		_step_fight_dust(delta)
		return

	if _sprite:
		var sx := 1.0
		var sy := 1.0
		var hop_y := 0.0
		var tilt_z := 0.0
		if _bounce_t > 0.0:
			# Iconic side-to-side rocking / tilting talking wobble + bouncy hop!
			var u := 1.0 - (_bounce_t / 0.65)
			var decay := 1.0 - u * 0.55
			var wave := absf(sin(u * PI * 3.0))
			hop_y = wave * 0.12 * decay
			sy = 1.0 + (wave * 0.22 - (1.0 - wave) * 0.10) * decay
			sx = 1.0 / sqrt(maxf(sy, 0.5))
			tilt_z = sin(u * TAU * 2.5) * deg_to_rad(13.5) * decay
		else:
			var breath := sin(_anim_time * 2.6) * 0.022
			sx = 1.0 - breath * 0.4
			sy = 1.0 + breath
		_sprite.scale = Vector3(sx, sy, 1.0)
		_sprite.position = Vector3(0.0, 0.018 + hop_y, 0.0)
		_sprite.rotation.z = tilt_z
		if _is_8dir_sheet:
			_sprite.frame = _compute_8dir_sector()

	if _in_dialogue or _blueprint_open or _hiding_from_chef or _mouse == null or not is_instance_valid(_mouse) or not _mouse.visible:
		_in_range_best = false
		if _prompt_lbl:
			_prompt_lbl.visible = false
		return

	var dist := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	var in_range := dist <= interact_radius and InteractableBase.report_prompt_candidate(self, dist)
	_in_range_best = in_range
	if _prompt_lbl:
		_prompt_lbl.visible = in_range
		if in_range:
			var am_p := get_node_or_null("/root/AudioManager")
			var raw_p: String = _tr("[E] Tương tác", "[E] Interact")
			_prompt_lbl.text = str(am_p.call("format_prompt_text", raw_p)) if (am_p and am_p.has_method("format_prompt_text")) else raw_p

	if in_range and not _greeted_by_you:
		_greeted_by_you = true
		var svs := _get_svs()
		if svs and svs.has_method("play_cue"):
			svs.call("play_cue", "you_old_rat_camp", false)


func _is_chef_in_alley() -> bool:
	if _chef != null and is_instance_valid(_chef) and _chef.visible and _chef.global_position.z < -12.15:
		return true
	return false


func _update_chef_hide_state(delta: float) -> void:
	var chef_here := _is_chef_in_alley()
	if chef_here:
		_saw_chef_in_alley = true
		_hide_reappear_timer = 1.25
		if not _hiding_from_chef:
			_hiding_from_chef = true
			if _sprite:
				_sprite.visible = false
			if _prompt_lbl:
				_prompt_lbl.visible = false
	elif _hiding_from_chef:
		_hide_reappear_timer -= delta
		if _hide_reappear_timer <= 0.0:
			_hiding_from_chef = false
			if _sprite:
				_sprite.visible = true
			_bounce_t = 0.50


func _get_held_trade_kind() -> String:
	var held: Node = CarryableItem._currently_carried
	if held == null or not is_instance_valid(held):
		return ""
	if held is BananaPeelProp:
		return "banana_peel"
	if held is AlleyQuestItem:
		var k := str((held as AlleyQuestItem).item_kind)
		if k in ["banana_peel", "broken_mirror"]:
			return k
	if held is PebbleItem:
		return "pebble"
	return ""


func _start_interaction() -> void:
	_interact_cooldown = 0.45
	var trade_kind := _get_held_trade_kind()
	if not trade_kind.is_empty() and not _dust_active:
		_start_diegetic_tent_craft(trade_kind, CarryableItem._currently_carried)
		return
	# If Chef came out to the alley earlier and Ông Tí Già hid, brag about how easy Chef is!
	if _saw_chef_in_alley and not _bragged_about_chef:
		_bragged_about_chef = true
		_play_rat_cue("old_rat_chef_easy")
		return
	# 100% diegetic chat — NO camera lock, NO cutscene freeze!
	var yaps := ["old_rat_yap_1", "old_rat_yap_2", "old_rat_yap_3"]
	var cue_id: String = yaps[_yap_cursor % yaps.size()]
	_yap_cursor += 1
	_play_rat_cue(cue_id)


func _check_dropped_items_in_tent() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("carryable_items"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		if node == CarryableItem._currently_carried:
			continue
		var n3 := node as Node3D
		if not n3.visible:
			continue
		var dx := n3.global_position.x - global_position.x
		var dz := n3.global_position.z - global_position.z
		if (dx * dx + dz * dz) > (1.45 * 1.45):
			continue
		var kind := ""
		if n3 is BananaPeelProp:
			kind = "banana_peel"
		elif n3 is AlleyQuestItem:
			var k := str((n3 as AlleyQuestItem).item_kind)
			if k in ["banana_peel", "broken_mirror"]:
				kind = k
		elif n3 is PebbleItem:
			kind = "pebble"
		if not kind.is_empty():
			_start_diegetic_tent_craft(kind, n3)
			return


func _start_diegetic_tent_craft(kind: String, item_node: Node) -> void:
	if item_node != null and is_instance_valid(item_node) and item_node.has_method("consume_item"):
		item_node.call("consume_item")
	_pending_craft_kind = kind
	_dust_active = true
	_dust_timer = 1.65
	_craft_sfx_timer = 0.0
	_spawn_cartoon_dust_storm()
	if kind == "banana_peel":
		_play_rat_cue("old_rat_banana_intro")
	elif kind == "pebble":
		_play_rat_cue("old_rat_pebble_intro")
	elif kind == "broken_mirror":
		_play_rat_cue("old_rat_mirror_intro")
	if _craft_sfx_3d and _craft_sfx_3d.stream != null and DisplayServer.get_name() != "headless":
		_craft_sfx_3d.pitch_scale = randf_range(0.95, 1.08)
		_craft_sfx_3d.play()


func _play_rat_cue(cue_id: String) -> void:
	_active_cue_id = cue_id
	var svs := _get_svs()
	if svs and svs.has_method("play_cue"):
		if svs.has_method("stop_current"):
			svs.call("stop_current")
		svs.call("play_cue", cue_id, false)


func _open_dialogue_lock() -> void:
	_in_dialogue = true
	_cam_zoom_t = 0.0
	if _prompt_lbl:
		_prompt_lbl.visible = false
	if _mouse and is_instance_valid(_mouse):
		_fp_start_pos = _mouse.global_position + Vector3(0.0, 0.24, 0.0)
		_mouse.set_physics_process(false)
		_mouse.velocity = Vector3.ZERO
		_mouse.visible = false
	else:
		_fp_start_pos = global_position + Vector3(-0.45, 0.26, -0.95)
	if _dialogue_cam:
		_dialogue_cam.fov = 56.0
		_dialogue_cam.global_position = _fp_start_pos
		_dialogue_cam.look_at(global_position + Vector3(0.0, 0.21, 0.0), Vector3.UP)
		_dialogue_cam.current = true


func _close_dialogue(silent: bool) -> void:
	if not _in_dialogue and not silent:
		return
	_in_dialogue = false
	_active_cue_id = ""
	_interact_cooldown = 0.35
	if _dialogue_cam:
		_dialogue_cam.current = false
	if _mouse and is_instance_valid(_mouse):
		_mouse.visible = true
		_mouse.set_physics_process(true)
		if _mouse.camera_rig and _mouse.camera_rig.camera:
			_mouse.camera_rig.camera.current = true


func _begin_cartoon_dust_craft(kind: String) -> void:
	var held: Node = CarryableItem._currently_carried
	if held != null and is_instance_valid(held) and held.has_method("consume_item"):
		held.call("consume_item")

	_dust_active = true
	_dust_timer = 1.65
	_spawn_cartoon_dust_storm()

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("footstep_heavy", -1.0, 1.35)


func _get_soft_dust_texture() -> ImageTexture:
	if _dust_tex != null:
		return _dust_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var wobble := 0.14 * sin(atan2(dy, dx) * 5.0) + 0.08 * cos(atan2(dy, dx) * 3.0)
			var d := clampf(1.0 - (r / maxf(0.85 + wobble, 0.2)), 0.0, 1.0)
			var a := pow(d, 1.65) * 0.88
			var shade := lerpf(0.76, 0.96, d)
			img.set_pixel(x, y, Color(shade, shade * 0.96, shade * 0.88, a))
	_dust_tex = ImageTexture.create_from_image(img)
	return _dust_tex


func _spawn_cartoon_dust_storm() -> void:
	_clear_dust_puffs()
	# Chunky matte 3D cartoon cloud puffs hugging LOW over Ông Tí Già's mat (classic cloud cluster!)
	var mat_cloud := StandardMaterial3D.new()
	mat_cloud.albedo_color = Color(0.90, 0.87, 0.80, 0.96)
	mat_cloud.roughness = 0.98
	mat_cloud.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	for i in 18:
		var puff := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = randf_range(0.11, 0.22)
		sp.height = sp.radius * 1.65
		sp.radial_segments = 12
		sp.rings = 7
		puff.mesh = sp
		puff.material_override = mat_cloud
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = Vector3(randf_range(-0.34, 0.34), randf_range(0.06, 0.26), randf_range(-0.26, 0.24))
		add_child(puff)
		_dust_puffs.append(puff)


func _step_dust_storm(delta: float) -> void:
	_dust_timer -= delta
	for i in _dust_puffs.size():
		var p := _dust_puffs[i]
		if not is_instance_valid(p):
			continue
		var ang := _anim_time * 12.0 + float(i) * 1.5
		var sc := 0.82 + 0.38 * absf(sin(_anim_time * 14.0 + float(i)))
		if _dust_timer < 0.38:
			sc *= clampf(_dust_timer / 0.38, 0.0, 1.0)
		p.scale = Vector3.ONE * sc
		p.position.x += cos(ang) * delta * 0.28
		p.position.y = clampf(p.position.y + sin(ang * 1.3) * delta * 0.14, 0.05, 0.32)
		p.position.z += sin(ang) * delta * 0.20

	if _dust_timer <= 0.0:
		_dust_active = false
		_clear_dust_puffs()
		var done_kind := _pending_craft_kind
		_pending_craft_kind = ""
		_complete_craft(done_kind)


func _clear_dust_puffs() -> void:
	for p in _dust_puffs:
		if is_instance_valid(p):
			p.queue_free()
	_dust_puffs.clear()


func _complete_craft(kind: String) -> void:
	var launch_origin := global_position + Vector3(-0.10, 0.26, -0.36)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("ui_click", launch_origin, 0.0, 1.18)

	match kind:
		"banana_peel":
			_has_blueprint = true
			var sheet: Node3D = ALLEY_PAPER_PROP_SCRIPT.new()
			sheet.set("paper_kind", "banana_yellowprint")
			sheet.set("image_path", BANANA_BLUEPRINT_PATH)
			sheet.name = "Crafted_Yellowprint_%d" % _spawned_crafted_items.size()
			get_parent().add_child(sheet)
			if sheet.has_method("bind_mouse") and _mouse:
				sheet.call("bind_mouse", _mouse)
			if sheet.has_method("launch_with_golden_trail"):
				sheet.call("launch_with_golden_trail", launch_origin, Vector3(-0.62, 2.35, -1.65))
			_spawned_crafted_items.append(sheet)
		"pebble":
			_spawn_crafted_item_in_front("stone_pen", launch_origin, Vector3(-0.45, 2.45, -1.72))
			_play_rat_cue("old_rat_pebble_done")
		"broken_mirror":
			var mirror: Node3D = PUSHABLE_MIRROR_SCRIPT.new()
			mirror.name = "Crafted_PushableMirror_%d" % _spawned_crafted_items.size()
			get_parent().add_child(mirror)
			if mirror.has_method("bind_mouse") and _mouse:
				mirror.call("bind_mouse", _mouse)
			if mirror.has_method("launch_with_golden_trail"):
				mirror.call("launch_with_golden_trail", launch_origin + Vector3(0.0, 0.08, -0.10), Vector3(-0.55, 2.25, -1.65))
			_spawned_crafted_items.append(mirror)
			_play_rat_cue("old_rat_mirror_done")


func _spawn_crafted_item_in_front(item_kind: String, launch_origin: Vector3, launch_vel: Vector3) -> void:
	var item: AlleyQuestItem = ALLEY_QUEST_ITEM_SCRIPT.new()
	item.item_kind = item_kind
	item.name = "Crafted_%s_%d" % [item_kind, _spawned_crafted_items.size()]
	get_parent().add_child(item)
	if item.has_method("bind_mouse") and _mouse:
		item.call("bind_mouse", _mouse)
	if item.has_method("launch_with_golden_trail"):
		item.call("launch_with_golden_trail", launch_origin, launch_vel)
	else:
		item.global_position = global_position + Vector3(-0.42, 0.12, -0.58)
	_spawned_crafted_items.append(item)


func _show_receive_toast(msg: String) -> void:
	if _receive_banner == null or _receive_lbl == null:
		return
	_receive_lbl.text = msg
	_receive_banner.visible = true
	_receive_banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(_receive_banner, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func():
		if _receive_banner:
			_receive_banner.visible = false
	)


func _set_blueprint_open(open_now: bool) -> void:
	_blueprint_open = open_now
	if _blueprint_overlay:
		_blueprint_overlay.visible = open_now
		var hint := _blueprint_overlay.get_node_or_null("BlueprintCloseHint") as Label
		if hint:
			hint.text = _tr("[B / Esc / E] Đóng Yellowprint Vỏ Chuối", "[B / Esc / E] Close Banana Yellowprint")
	if _mouse and is_instance_valid(_mouse) and not _in_dialogue:
		_mouse.set_physics_process(not open_now)


func _clear_fight_cloud() -> void:
	if _fight_cloud_root and is_instance_valid(_fight_cloud_root):
		_fight_cloud_root.queue_free()
	_fight_cloud_root = null
	_fight_puffs.clear()
	_fight_icons.clear()


func enter_heroic_fight_mode(fight_world_pos: Vector3) -> void:
	# Keep Ông Tí Già's tent 100% stationary at _home_pos! Only spawn the massive cartoon brawl cloud at fight_world_pos!
	_close_dialogue(true)
	_set_blueprint_open(false)
	_clear_dust_puffs()
	_clear_fight_cloud()
	_heroic_fighting = true
	if _sprite:
		_sprite.visible = false
	if _prompt_lbl:
		_prompt_lbl.visible = false

	_fight_cloud_root = Node3D.new()
	_fight_cloud_root.name = "CartoonBrawlCloudRoot"
	_fight_cloud_root.top_level = true
	add_child(_fight_cloud_root)
	_fight_cloud_root.global_position = fight_world_pos

	# 26 dense overlapping cartoon dust cloud spheres completely hiding both Ông Tí Già & the tentacles!
	var mat_brawl := StandardMaterial3D.new()
	mat_brawl.albedo_color = Color(0.89, 0.85, 0.77, 0.98)
	mat_brawl.roughness = 0.96
	for i in 26:
		var puff := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = randf_range(0.20, 0.38)
		sp.height = sp.radius * 1.8
		sp.radial_segments = 12
		sp.rings = 7
		puff.mesh = sp
		puff.material_override = mat_brawl
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := float(i) * (TAU / 26.0)
		var rad := randf_range(0.10, 0.56)
		puff.position = Vector3(cos(a) * rad, randf_range(0.18, 0.72), sin(a) * rad)
		_fight_cloud_root.add_child(puff)
		_fight_puffs.append(puff)

	# 10 popping comic brawl icons (!, ?, 💀, #, $, @, ★, ⚡, 💢, 💥) flying & flashing around the cloud!
	var symbols := ["!", "?", "💀", "#", "$", "@", "★", "⚡", "!", "#$!"]
	var colors := [
		Color(1.0, 0.88, 0.20),
		Color(1.0, 0.32, 0.22),
		Color(1.0, 0.96, 0.92),
		Color(1.0, 0.62, 0.16),
	]
	for idx in symbols.size():
		var lbl := Label3D.new()
		lbl.text = symbols[idx]
		lbl.font_size = 56
		lbl.pixel_size = 0.0046
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.modulate = colors[idx % colors.size()]
		lbl.outline_modulate = Color(0.06, 0.04, 0.04, 1.0)
		lbl.outline_size = 10
		_fight_cloud_root.add_child(lbl)
		_fight_icons.append(lbl)


func _step_fight_dust(_delta: float) -> void:
	if _fight_cloud_root == null or not is_instance_valid(_fight_cloud_root):
		return
	for i in _fight_puffs.size():
		var p := _fight_puffs[i]
		if not is_instance_valid(p):
			continue
		var ang := _anim_time * 6.5 + float(i) * 0.85
		var rad := 0.22 + 0.38 * absf(sin(_anim_time * 3.8 + float(i) * 0.6))
		p.position = Vector3(cos(ang) * rad, 0.24 + absf(sin(ang * 1.3)) * 0.48, sin(ang) * rad)
		p.scale = Vector3.ONE * (0.92 + 0.42 * absf(sin(_anim_time * 11.0 + float(i))))

	for i in _fight_icons.size():
		var ic := _fight_icons[i]
		if not is_instance_valid(ic):
			continue
		var phase := fposmod(_anim_time * 2.1 + float(i) * 0.37, 1.0)
		var ang := float(i) * (TAU / float(_fight_icons.size())) + _anim_time * 1.4
		var pop_r := lerpf(0.42, 1.05, phase)
		var pop_y := 0.35 + sin(phase * PI) * 0.72 + (float(i % 3) * 0.14)
		ic.position = Vector3(cos(ang) * pop_r, pop_y, sin(ang) * pop_r)
		var sc := sin(phase * PI) * 1.25
		ic.scale = Vector3.ONE * maxf(sc, 0.01)
		ic.visible = phase > 0.06 and phase < 0.94


func _compute_8dir_sector() -> int:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		return 0
	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.0001:
		return 0
	cam_fwd = cam_fwd.normalized()
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()
	var char_fwd := Vector3(sin(facing_angle_rad), 0.0, cos(facing_angle_rad))
	var angle := atan2(char_fwd.dot(cam_right), char_fwd.dot(-cam_fwd))
	return posmod(int(round(angle / (PI / 4.0))), 8)
