extends Node3D
class_name AlleyRatGuideNPC
## ============================================================================
## AlleyRatGuideNPC — "Ông Tí Già" (Old Alley Rat Mentor in Act 0)
## ============================================================================
## - Small mouse-sized 8-dir static turnaround billboard (old_alley_rat_8dir.png).
## - Raggedy camp: crooked straw mat + flimsy tilted cardboard roof propped on
##   two thin wooden sticks + tiny glowing candle stub.
## - Cinematic close-up Camera3D lock + official Subtitle Bar dialogue UI!
## - Energetic "HoHoHo!" double-bounce squash-and-stretch on every spoken line!
## - Generation-gap yapping ("Back in my day..."), "Follow your passion",
##   sworn '98 feud with the Basement Monster, and 3 Cartoon Dust-Storm trades:
##     1) Banana Peel -> "You received: Blueprint!" (Banana Blueprint viewer [B])
##     2) Pebble -> Crafted "Stone Pen" ("My enemy used to write with a pen...")
##     3) Broken Mirror -> Crafted "Framed Standing Mirror" (twig tripod stand!)
## ============================================================================

const OLD_RAT_8DIR_PATH := "res://assets/sprites/old_alley_rat_8dir.png"
const OLD_RAT_TEX_PATH := "res://assets/sprites/old_alley_rat_idle.png"
const FALLBACK_RAT_TEX := preload("res://assets/sprites/mouse_8dir.png")
const INWARD_OUTLINE_SHADER := preload("res://shaders/sprite_ink_outline.gdshader")
const BANANA_BLUEPRINT_PATH := "res://assets/ui/banana_blueprint.jpg"
const ALLEY_QUEST_ITEM_SCRIPT := preload("res://scripts/interactables/AlleyQuestItem.gd")

@export var interact_radius: float = 2.15
@export var facing_angle_rad: float = 3.58  # ~205 deg: faces SW toward alley & Mouse spawn

var _mouse: MouseController = null
var _alley_intro: Node = null
var _sprite: Sprite3D = null
var _warm_light: OmniLight3D = null
var _prompt_lbl: Label3D = null
var _dialogue_cam: Camera3D = null

# Dialogue UI (Subtitle Bar matching game narrator style + Blueprint Viewer + Toast)
var _ui_layer: CanvasLayer = null
var _sub_panel: PanelContainer = null
var _speaker_lbl: Label = null
var _sub_text_lbl: Label = null
var _sub_hint_lbl: Label = null
var _receive_banner: PanelContainer = null
var _receive_lbl: Label = null
var _blueprint_overlay: Control = null
var _blueprint_tex_rect: TextureRect = null
var _blueprint_open: bool = false
var _has_blueprint: bool = false

# Dialogue & animation state
var _anim_time: float = 0.0
var _bounce_t: float = 0.0
var _in_dialogue: bool = false
var _dialogue_queue: Array[Dictionary] = []
var _dialogue_idx: int = 0
var _yap_cursor: int = 0
var _is_8dir_sheet: bool = false
var _greeted_by_you: bool = false

# Cartoon Dust Storm crafting state
var _dust_active: bool = false
var _dust_timer: float = 0.0
var _dust_puffs: Array[MeshInstance3D] = []
var _pending_craft_kind: String = ""
var _spawned_crafted_items: Array[Node] = []

# Heroic Ending 2 fight state (leaps in to fight tentacles!)
var _heroic_fighting: bool = false
var _home_pos: Vector3 = Vector3.ZERO
var _fight_dust_timer: float = 0.0


func bind_context(mouse: MouseController, alley_intro: Node) -> void:
	_mouse = mouse
	_alley_intro = alley_intro


func _ready() -> void:
	_home_pos = position
	_build_ragged_camp_and_sprite()
	_build_dialogue_camera()
	_build_ui()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_run_reset):
		gm.run_reset.connect(_on_run_reset)


func _on_run_reset() -> void:
	_close_dialogue(true)
	_set_blueprint_open(false)
	_clear_dust_puffs()
	_dust_active = false
	_pending_craft_kind = ""
	_heroic_fighting = false
	_has_blueprint = false
	_yap_cursor = 0
	_greeted_by_you = false
	position = _home_pos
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

	# 1. Ragged crooked woven straw mat ("cái chiếu rách") lying flat on alley floor
	var mat_mesh := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(0.84, 0.016, 0.62)
	mat_mesh.mesh = mb
	mat_mesh.position = Vector3(0.0, 0.008, 0.0)
	mat_mesh.rotation_degrees = Vector3(0.0, 7.0, 0.0)
	mat_mesh.material_override = mat_straw
	add_child(mat_mesh)

	# Torn frayed patches & edge strips on the mat
	for fi in 3:
		var fray := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.24, 0.018, 0.12)
		fray.mesh = fb
		fray.position = Vector3(-0.34 + float(fi) * 0.32, 0.010, -0.26 if fi % 2 == 0 else 0.25)
		fray.rotation_degrees = Vector3(0.0, -14.0 + float(fi) * 18.0, 0.0)
		fray.material_override = mat_straw_fray
		add_child(fray)

	# 2. Flimsy crooked lean-to scrap roof ("cái mái dỏm") tilted awkwardly + patched scrap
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

	# 3. Two thin crooked wooden sticks ("chống gậy bằng cái que") propping up the flimsy roof!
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

	# 4. Tiny melted candle stub on the corner of the mat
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

	# 5. Small Mouse-Sized 8-Direction Static Billboard Sprite!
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

	# Compact interaction prompt (NO "!" icon above head!)
	_prompt_lbl = Label3D.new()
	_prompt_lbl.font_size = 32
	_prompt_lbl.pixel_size = 0.0032
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.modulate = Color(1.0, 0.96, 0.84, 1.0)
	_prompt_lbl.outline_modulate = Color(0.05, 0.05, 0.06, 1.0)
	_prompt_lbl.outline_size = 8
	_prompt_lbl.position = Vector3(0.0, 0.56, 0.0)
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)


func _build_dialogue_camera() -> void:
	_dialogue_cam = Camera3D.new()
	_dialogue_cam.name = "OldRatDialogueCam"
	_dialogue_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dialogue_cam.fov = 48.0
	_dialogue_cam.current = false
	add_child(_dialogue_cam)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "OldRatDialogueLayer"
	_ui_layer.layer = 14
	add_child(_ui_layer)

	# 1. Official Bottom-Center Narrator Subtitle Bar
	_sub_panel = PanelContainer.new()
	_sub_panel.anchor_left = 0.14
	_sub_panel.anchor_right = 0.86
	_sub_panel.anchor_top = 1.0
	_sub_panel.anchor_bottom = 1.0
	_sub_panel.offset_top = -152.0
	_sub_panel.offset_bottom = -26.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.035, 0.035, 0.88)
	sb.border_color = Color(0.86, 0.68, 0.30, 0.85)
	sb.border_width_top = 2
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 24.0
	sb.content_margin_right = 24.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 12.0
	_sub_panel.add_theme_stylebox_override("panel", sb)
	_sub_panel.visible = false
	_ui_layer.add_child(_sub_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_sub_panel.add_child(vb)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 18)
	_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36, 1.0))
	vb.add_child(_speaker_lbl)

	_sub_text_lbl = Label.new()
	_sub_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_text_lbl.add_theme_font_size_override("font_size", 21)
	_sub_text_lbl.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 1.0))
	vb.add_child(_sub_text_lbl)

	_sub_hint_lbl = Label.new()
	_sub_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sub_hint_lbl.add_theme_font_size_override("font_size", 14)
	_sub_hint_lbl.add_theme_color_override("font_color", Color(0.78, 0.76, 0.70, 0.80))
	vb.add_child(_sub_hint_lbl)

	# 2. "You received: Blueprint!" Toast Banner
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

	# 3. Banana Blueprint Fullscreen Viewer Overlay (press [B] anytime after receiving!)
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
	bp_hint.text = "[B / Esc / E] Đóng Bản Vẽ Vỏ Chuối"
	_blueprint_overlay.add_child(bp_hint)


func _tr(vi: String, en: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi, en))
	return vi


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
				_close_dialogue(false)
			elif kc in [KEY_E, KEY_SPACE, KEY_ENTER]:
				_advance_dialogue()
		elif event is InputEventMouseButton and event.pressed:
			var vp := get_viewport()
			if vp: vp.set_input_as_handled()
			if not _dust_active:
				_advance_dialogue()
		return

	# Allow reopening Banana Blueprint anytime in Act 0 with [B]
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

	# Cozy candle flicker
	if _warm_light:
		_warm_light.light_energy = 1.18 + sin(_anim_time * 9.5) * 0.12 + cos(_anim_time * 16.0) * 0.06

	# Cartoon Dust Storm crafting animation!
	if _dust_active:
		_step_dust_storm(delta)

	# Heroic Ending 2 fight loop!
	if _heroic_fighting:
		_fight_dust_timer += delta
		if _sprite:
			var hop := absf(sin(_anim_time * 18.0)) * 0.24
			_sprite.position.y = 0.018 + hop
			_sprite.position.x = sin(_anim_time * 26.0) * 0.18
			_sprite.scale = Vector3(1.0 + sin(_anim_time * 22.0) * 0.20, 1.0 - sin(_anim_time * 22.0) * 0.18, 1.0)
			if _is_8dir_sheet:
				_sprite.frame = _compute_8dir_sector()
		_step_fight_dust(delta)
		return

	# 8-dir static turnaround + energetic double-bounce when speaking!
	if _sprite:
		var sx := 1.0
		var sy := 1.0
		var hop_y := 0.0
		if _bounce_t > 0.0:
			var u := 1.0 - (_bounce_t / 0.55)
			var wave := absf(sin(u * PI * 2.0))
			hop_y = wave * 0.14
			sy = 1.0 + (wave * 0.28) - ((1.0 - wave) * 0.14)
			sx = 1.0 / sqrt(maxf(sy, 0.5))
		else:
			var breath := sin(_anim_time * 2.6) * 0.022
			sx = 1.0 - breath * 0.4
			sy = 1.0 + breath
		_sprite.scale = Vector3(sx, sy, 1.0)
		_sprite.position.y = 0.018 + hop_y
		if _is_8dir_sheet:
			_sprite.frame = _compute_8dir_sector()

	if _in_dialogue or _blueprint_open or _mouse == null or not is_instance_valid(_mouse) or not _mouse.visible:
		if _prompt_lbl:
			_prompt_lbl.visible = false
		return

	var dist := global_position.distance_to(_mouse.global_position)
	var in_range := dist <= interact_radius
	if _prompt_lbl:
		_prompt_lbl.visible = in_range
		if in_range:
			var held := _get_held_trade_kind()
			match held:
				"banana_peel":
					_prompt_lbl.text = _tr("[E] Đưa Vỏ Chuối cho Ông Tí Già", "[E] Give Banana Peel to Old Rat")
				"pebble":
					_prompt_lbl.text = _tr("[E] Đưa Cục Đá cho Ông Tí Già", "[E] Give Pebble to Old Rat")
				"broken_mirror":
					_prompt_lbl.text = _tr("[E] Nhờ Ông Tí Già đóng khung Gương", "[E] Ask Old Rat to frame Mirror")
				_:
					_prompt_lbl.text = _tr("[E] Nói chuyện — Ông Tí Già", "[E] Talk — Old Rat")

	# Funny first-time 'You' reaction upon seeing Ông Tí Già's stick-roof camp
	if in_range and not _greeted_by_you:
		_greeted_by_you = true
		_emit_you_comment(
			"You: \"Một ông chuột già sống dưới cái mái chống que? Bất động sản hạng sang đây rồi.\"",
			"You: \"An old rat living under a crooked stick? Peak real estate.\""
		)

	if in_range and Input.is_action_just_pressed("interact"):
		_start_interaction()


func _get_held_trade_kind() -> String:
	var held: Node = CarryableItem._currently_carried
	if held == null or not is_instance_valid(held):
		return ""
	if held is AlleyQuestItem:
		var k := str((held as AlleyQuestItem).item_kind)
		if k in ["banana_peel", "broken_mirror"]:
			return k
	if held is PebbleItem:
		return "pebble"
	return ""


func _start_interaction() -> void:
	var trade_kind := _get_held_trade_kind()
	_dialogue_queue.clear()

	if trade_kind == "banana_peel":
		_pending_craft_kind = "banana_peel"
		_dialogue_queue.append({
			"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
			"vi": "HoHoHo!! Một chiếc vỏ chuối?! Cái này giúp ta chế ra thứ hay ho lắm đây! HoHoHo!",
			"en": "HoHoHo!! A banana peel?! This could help me build something! HoHoHo!",
			"trigger_dust": true
		})
	elif trade_kind == "pebble":
		_pending_craft_kind = "pebble"
		_dialogue_queue.append({
			"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
			"vi": "HoHoHo! Cục đá đẹp đấy nhóc! Đưa đây ta mài cho một món đồ nghề xịn...",
			"en": "HoHoHo! Nice sturdy rock, kid! Hand it over — let me carve you something...",
			"trigger_dust": true
		})
	elif trade_kind == "broken_mirror":
		_pending_craft_kind = "broken_mirror"
		_dialogue_queue.append({
			"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
			"vi": "HoHoHo! Gương vỡ mà không đứng được à? Để ta lấy mấy cái que đóng khung cho! HoHoHo!",
			"en": "HoHoHo! A cracked mirror that won't stand up? Give me a few sticks! HoHoHo!",
			"trigger_dust": true
		})
	else:
		_pending_craft_kind = ""
		_fill_yap_dialogue_queue()

	_open_dialogue_lock()
	_dialogue_idx = 0
	_show_current_line()


func _fill_yap_dialogue_queue() -> void:
	var pool: Array[Array] = [
		[
			{
				"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
				"vi": "HoHoHo! Follow your passion đi nhóc! Kể cả đam mê của cháu là đi chôm phô mai lúc 2 giờ sáng!",
				"en": "HoHoHo! Follow your passion, young one! Even if your passion is stealing cheese at 2 AM!"
			},
			{
				"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
				"vi": "Hồi xưa thời ta, tụi ta phải đi bộ leo dốc mười cây số giữa bão tuyết—CẢ ĐI LẪN VỀ—chỉ để ngửi ké mẩu vụn bánh mì khô! Chuột trẻ bây giờ có mỗi cái ống thông gió mà cũng kêu ca... HoHoHo!",
				"en": "Back in my day, we used to walk ten miles uphill in a blizzard—BOTH WAYS—just to sniff a dry breadcrumb! Kids these days complain about one little vent... HoHoHo!"
			},
			{
				"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
				"vi": "Mang cho ta thứ gì hay ho để đổi lấy Trí Tuệ nhé! Vỏ chuối, cục đá, gì cũng được... HoHoHo!",
				"en": "Bring me something useful for wisdom! A banana peel, a nice rock, anything shiny... HoHoHo!"
			}
		],
		[
			{
				"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
				"vi": "Thấy cái cống nhỏ cạnh thùng gỗ đằng kia không? Ta với cái thứ hai con mắt trắng dưới đó không đội trời chung từ năm 98!",
				"en": "See that little basement grate by the barrel? Me and that two-eyed freak down there are sworn enemies since '98!"
			},
			{
				"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
				"vi": "Nó từng ngoạm mất cái nón đẹp nhất của ta! Đừng có dại mà thò mũi tương tác vào đó nhé... HoHoHo!",
				"en": "It stole my finest hat! Don't you dare poke your nose in there... HoHoHo!"
			}
		],
		[
			{
				"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
				"vi": "Hồi xưa thời ta làm gì có 'bản vẽ' với 'lén lút'! Tụi ta lấy răng sữa gặm xuyên tường bê tông rồi còn quay lại cảm ơn ông đầu bếp cơ! HoHoHo!",
				"en": "Back in my day, we didn't have fancy 'blueprints' or 'stealth'! We chewed straight through solid concrete with our baby teeth and thanked the chef afterward! HoHoHo!"
			},
			{
				"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
				"vi": "Hồi xưa thời ta, một cái que chống với mảnh chiếu rách đã là biệt thự hạng sang rồi! Mang cho ta thứ gì đi để ta truyền Trí Tuệ cho! HoHoHo!",
				"en": "Back in my day, a crooked stick and a torn straw mat was a luxury penthouse! Bring me something for wisdom! HoHoHo!"
			}
		],
	]
	var chosen: Array = pool[_yap_cursor % pool.size()]
	_yap_cursor += 1
	for item in chosen:
		_dialogue_queue.append(item)


func _open_dialogue_lock() -> void:
	_in_dialogue = true
	if _prompt_lbl:
		_prompt_lbl.visible = false
	if _mouse and is_instance_valid(_mouse):
		_mouse.set_physics_process(false)
		_mouse.velocity = Vector3.ZERO
	# Frame Ông Tí Già cleanly in 3/4 close-up!
	if _dialogue_cam:
		var cam_world := global_position + Vector3(-0.78, 0.42, -1.08)
		var look_world := global_position + Vector3(0.0, 0.24, 0.0)
		_dialogue_cam.global_position = cam_world
		_dialogue_cam.look_at(look_world, Vector3.UP)
		_dialogue_cam.current = true
	if _sub_panel:
		_sub_panel.visible = true


func _close_dialogue(silent: bool) -> void:
	if not _in_dialogue and not silent:
		return
	_in_dialogue = false
	if _sub_panel:
		_sub_panel.visible = false
	if _dialogue_cam:
		_dialogue_cam.current = false
	if _mouse and is_instance_valid(_mouse):
		_mouse.set_physics_process(true)
		if _mouse.camera_rig and _mouse.camera_rig.camera:
			_mouse.camera_rig.camera.current = true


func _show_current_line() -> void:
	if _dialogue_idx >= _dialogue_queue.size():
		_close_dialogue(false)
		return
	var line: Dictionary = _dialogue_queue[_dialogue_idx]
	_bounce_t = 0.55
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -2.5, randf_range(0.76, 0.94))

	if _speaker_lbl:
		_speaker_lbl.text = _tr(str(line.get("speaker_vi", "Ông Tí Già")), str(line.get("speaker_en", "Old Rat")))
	if _sub_text_lbl:
		_sub_text_lbl.text = _tr(str(line.get("vi", "")), str(line.get("en", "")))
	if _sub_hint_lbl:
		_sub_hint_lbl.text = _tr("[E / Space] Tiếp tục  •  [Esc] Đóng", "[E / Space] Continue  •  [Esc] Close")


func _advance_dialogue() -> void:
	if _dialogue_idx < _dialogue_queue.size():
		var cur: Dictionary = _dialogue_queue[_dialogue_idx]
		if bool(cur.get("trigger_dust", false)) and not _pending_craft_kind.is_empty():
			_begin_cartoon_dust_craft(_pending_craft_kind)
			return
	_dialogue_idx += 1
	if _dialogue_idx >= _dialogue_queue.size():
		_close_dialogue(false)
	else:
		_show_current_line()


func _begin_cartoon_dust_craft(kind: String) -> void:
	# Consume the held item and spam a HUGE cartoon dust cloud covering Ông Tí Già completely!
	var held: Node = CarryableItem._currently_carried
	if held != null and is_instance_valid(held) and held.has_method("consume_item"):
		held.call("consume_item")

	_dust_active = true
	_dust_timer = 1.65
	if _sub_panel:
		_sub_panel.visible = false
	_spawn_cartoon_dust_storm()

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("footstep_heavy", -1.0, 1.35)


func _spawn_cartoon_dust_storm() -> void:
	_clear_dust_puffs()
	var mat_dust := StandardMaterial3D.new()
	mat_dust.albedo_color = Color(0.88, 0.85, 0.78, 0.96)
	mat_dust.roughness = 1.0
	mat_dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 18 overlapping cartoon dust puffs completely engulfing Ông Tí Già!
	for i in 18:
		var puff := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = randf_range(0.14, 0.28)
		sp.height = sp.radius * 2.0
		sp.radial_segments = 10
		sp.rings = 6
		puff.mesh = sp
		puff.material_override = mat_dust
		puff.position = Vector3(randf_range(-0.36, 0.36), randf_range(0.08, 0.48), randf_range(-0.30, 0.30))
		add_child(puff)
		_dust_puffs.append(puff)


func _step_dust_storm(delta: float) -> void:
	_dust_timer -= delta
	for i in _dust_puffs.size():
		var p := _dust_puffs[i]
		if not is_instance_valid(p):
			continue
		var jitter := sin(_anim_time * 24.0 + float(i) * 1.7) * 0.08
		var sc := 0.85 + 0.45 * absf(sin(_anim_time * 16.0 + float(i)))
		if _dust_timer < 0.35:
			sc *= clampf(_dust_timer / 0.35, 0.0, 1.0)
		p.scale = Vector3.ONE * sc
		p.position.x += jitter * delta * 3.5
		p.position.y += absf(cos(_anim_time * 18.0 + float(i))) * delta * 0.22

	if _dust_timer <= 0.0:
		_dust_active = false
		_clear_dust_puffs()
		_complete_craft(_pending_craft_kind)
		_pending_craft_kind = ""


func _clear_dust_puffs() -> void:
	for p in _dust_puffs:
		if is_instance_valid(p):
			p.queue_free()
	_dust_puffs.clear()


func _complete_craft(kind: String) -> void:
	match kind:
		"banana_peel":
			_has_blueprint = true
			_close_dialogue(false)
			_show_receive_toast(_tr("Bạn nhận được: Bản Vẽ Vỏ Chuối! (Bấm [B] xem lại)", "You received: Blueprint! (Press [B] to view)"))
			_set_blueprint_open(true)
			_emit_you_comment(
				"You: \"Ổng vừa... vẽ bản thiết kế kỹ thuật lên vỏ chuối thật luôn hả?\"",
				"You: \"Did he just... draw an engineering blueprint on a banana peel?\""
			)
		"pebble":
			_spawn_crafted_item_in_front("stone_pen")
			_dialogue_queue = [
				{
					"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
					"vi": "HoHoHo! Xong rồi — một Cây Bút Đá sắc nét! Kẻ thù cũ của ta hồi xưa hay dùng bút viết lắm... đừng mang nó tới gần cái cống đó nhé! HoHoHo!",
					"en": "HoHoHo! Done — a sharp Stone Pen! My enemy used to write with a pen... don't bring it anywhere near that basement grate! HoHoHo!"
				}
			]
			_dialogue_idx = 0
			if _sub_panel:
				_sub_panel.visible = true
			_show_current_line()
			_show_receive_toast(_tr("Bạn nhận được: Cây Bút Đá!", "You received: Stone Pen!"))
		"broken_mirror":
			_spawn_crafted_item_in_front("framed_mirror")
			_dialogue_queue = [
				{
					"speaker_vi": "Ông Tí Già", "speaker_en": "Old Rat",
					"vi": "HoHoHo! Vài cái que là xong ngay — giờ cái gương đứng vững rồi đó! Follow your passion đi nhóc! HoHoHo!",
					"en": "HoHoHo! A few sticks and—voilà! Now the mirror stands up straight! Follow your passion, kid! HoHoHo!"
				}
			]
			_dialogue_idx = 0
			if _sub_panel:
				_sub_panel.visible = true
			_show_current_line()
			_show_receive_toast(_tr("Bạn nhận được: Gương Khung Que!", "You received: Framed Standing Mirror!"))


func _spawn_crafted_item_in_front(item_kind: String) -> void:
	var item: AlleyQuestItem = ALLEY_QUEST_ITEM_SCRIPT.new()
	item.item_kind = item_kind
	item.name = "Crafted_%s_%d" % [item_kind, _spawned_crafted_items.size()]
	var drop_world := global_position + Vector3(-0.42, 0.12, -0.58)
	get_parent().add_child(item)
	item.global_position = drop_world
	if item.has_method("bind_mouse") and _mouse:
		item.call("bind_mouse", _mouse)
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
			hint.text = _tr("[B / Esc / E] Đóng Bản Vẽ Vỏ Chuối", "[B / Esc / E] Close Banana Blueprint")
	if _mouse and is_instance_valid(_mouse) and not _in_dialogue:
		_mouse.set_physics_process(not open_now)


func _emit_you_comment(vi: String, en: String) -> void:
	if _alley_intro and is_instance_valid(_alley_intro) and _alley_intro.has_signal("prompt_requested"):
		_alley_intro.emit_signal("prompt_requested", _tr(vi, en), 4.6)


func enter_heroic_fight_mode(fight_world_pos: Vector3) -> void:
	## Called by BasementCreatureVent during Ending 2 Cutscene!
	_close_dialogue(true)
	_set_blueprint_open(false)
	_heroic_fighting = true
	global_position = fight_world_pos
	_spawn_cartoon_dust_storm()


func _step_fight_dust(delta: float) -> void:
	for i in _dust_puffs.size():
		var p := _dust_puffs[i]
		if not is_instance_valid(p):
			continue
		var ang := _anim_time * 5.0 + float(i) * 0.7
		p.position = Vector3(cos(ang) * 0.42, 0.25 + absf(sin(ang * 1.4)) * 0.35, sin(ang) * 0.42)
		p.scale = Vector3.ONE * (0.9 + 0.45 * absf(sin(_anim_time * 12.0 + float(i))))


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
