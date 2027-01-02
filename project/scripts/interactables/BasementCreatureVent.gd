extends Node3D
class_name BasementCreatureVent
## ============================================================================
## BasementCreatureVent — Neighbor's Basement Creature (Act 0)
## ============================================================================
## Compact mouse-sized basement grate beside the Barrel (X = -7.35, Z = -16.82).
## - Walking near ONLY makes the two stark white eyes blink & stare/track Mouse!
## - Pressing [E] empty-handed -> Pitch-black arm snatches Mouse ->
##   "Ending: Monster Under The Bed" (pitch-black screen + 2 blinking white eyes).
## - Pressing [E] with Stone Pen -> Monster slides out hand-drawn monster_plan.png
##   ("Looks like he needs a mirror and a can...").
## - Place Framed Standing Mirror + Throw Can at the upper Flowerpot ->
##   ENDING 2 CUTSCENE: Realistic glossy tentacles smash the Kitchen Loose Vent,
##   turn on the Mouse, and Ông Tí Già leaps in fighting the tentacles shouting
##   "HURRY!!" before returning control so Mouse rushes into Act 1!
## ============================================================================

const MONSTER_PLAN_PATH := "res://assets/ui/monster_plan.png"
const LOOSE_VENT_WORLD := Vector3(-2.0, 0.35, -12.65)

@export var interact_radius: float = 1.65
@export var track_radius: float = 8.5

var _mouse: MouseController = null
var _act0_intro: Node = null
var _alley_intro: Node = null
var _old_rat_npc: Node = null

var _eye_pivot: Node3D = null
var _eye_l: MeshInstance3D = null
var _eye_r: MeshInstance3D = null
var _padlock_node: MeshInstance3D = null
var _bars_root: Node3D = null
var _arm_pivot: Node3D = null
var _placed_mirror_node: Node3D = null
var _prompt_lbl: Label3D = null
var _cutscene_cam: Camera3D = null

# Plan viewer + Ending 2 cutscene UI
var _ui_layer: CanvasLayer = null
var _plan_overlay: Control = null
var _plan_open: bool = false
var _letterbox_top: ColorRect = null
var _letterbox_bot: ColorRect = null
var _cut_sub_panel: PanelContainer = null
var _cut_speaker_lbl: Label = null
var _cut_text_lbl: Label = null

# Puzzle progression
var _pen_given: bool = false
var _mirror_placed: bool = false
var _ending2_triggered: bool = false
var _pen_comment_played: bool = false

# Eye & Snatch state
var _t: float = 0.0
var _blink_timer: float = 3.0
var _blink_dur: float = 0.0
var _snatching: bool = false
var _snatch_t: float = 0.0
var _snatch_start_mouse_pos: Vector3 = Vector3.ZERO
var _death_fired: bool = false

# Ending 2 Cutscene state (Can throw -> Flowerpot fall -> Realistic Tentacles -> Ông Tí Già rescue!)
var _cutscene_active: bool = false
var _cutscene_t: float = 0.0
var _vent_smashed_in_cut: bool = false
var _rat_jumped_in_cut: bool = false
var _throw_can_mesh: MeshInstance3D = null
var _falling_pot_mesh: Node3D = null
var _tentacle_roots: Array[Node3D] = []
var _tentacle_segments: Array = []


func bind_context(mouse: MouseController, act0_intro: Node = null, alley_intro: Node = null, old_rat: Node = null) -> void:
	_mouse = mouse
	_act0_intro = act0_intro
	_alley_intro = alley_intro
	_old_rat_npc = old_rat


func _ready() -> void:
	_build_compact_vent()
	_build_cutscene_camera()
	_build_ui()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_run_reset):
		gm.run_reset.connect(_on_run_reset)


func _on_run_reset() -> void:
	_snatching = false
	_snatch_t = 0.0
	_death_fired = false
	_cutscene_active = false
	_cutscene_t = 0.0
	_vent_smashed_in_cut = false
	_rat_jumped_in_cut = false
	_pen_given = false
	_mirror_placed = false
	_ending2_triggered = false
	_pen_comment_played = false
	_set_plan_open(false)
	_cleanup_ending2_props()
	if _cutscene_cam:
		_cutscene_cam.current = false
	if _letterbox_top: _letterbox_top.visible = false
	if _letterbox_bot: _letterbox_bot.visible = false
	if _cut_sub_panel: _cut_sub_panel.visible = false
	if _arm_pivot:
		_arm_pivot.visible = false
		_arm_pivot.position = Vector3(0.0, 0.18, -0.22)
	if _placed_mirror_node:
		_placed_mirror_node.visible = false
	if _padlock_node:
		_padlock_node.visible = true
	if _bars_root:
		_bars_root.visible = true
	if _eye_l: _eye_l.scale = Vector3.ONE
	if _eye_r: _eye_r.scale = Vector3.ONE
	if _mouse and is_instance_valid(_mouse):
		_mouse.visible = true
		_mouse.set_physics_process(true)


func _build_compact_vent() -> void:
	var mat_stone := StandardMaterial3D.new()
	mat_stone.albedo_color = Color(0.24, 0.24, 0.26)
	mat_stone.roughness = 0.94

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.14, 0.14, 0.16)
	mat_iron.roughness = 0.72
	mat_iron.metallic = 0.55

	var mat_lock := StandardMaterial3D.new()
	mat_lock.albedo_color = Color(0.68, 0.52, 0.20)
	mat_lock.metallic = 0.65
	mat_lock.roughness = 0.42

	var mat_void := StandardMaterial3D.new()
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.albedo_color = Color(0.008, 0.008, 0.012, 1.0)

	var mat_eye := StandardMaterial3D.new()
	mat_eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_eye.albedo_color = Color(0.97, 0.98, 1.0, 1.0)
	mat_eye.emission_enabled = true
	mat_eye.emission = Color(0.95, 0.97, 1.0)
	mat_eye.emission_energy_multiplier = 1.65

	# Compact mouse-sized stone basement grate (0.78m wide x 0.40m tall!)
	var sill := _make_box(Vector3(0.90, 0.06, 0.24), mat_stone)
	sill.position = Vector3(0.0, 0.03, 0.08)
	add_child(sill)
	var lintel := _make_box(Vector3(0.90, 0.07, 0.22), mat_stone)
	lintel.position = Vector3(0.0, 0.41, 0.07)
	add_child(lintel)
	for sx in [-0.41, 0.41]:
		var side := _make_box(Vector3(0.07, 0.40, 0.18), mat_iron)
		side.position = Vector3(sx, 0.22, 0.06)
		add_child(side)

	# Pitch-black recessed void interior
	var void_box := _make_box(Vector3(0.76, 0.34, 0.22), mat_void)
	void_box.position = Vector3(0.0, 0.22, -0.02)
	add_child(void_box)

	# Subtle cold basement rim glow
	var eerie_glow := OmniLight3D.new()
	eerie_glow.position = Vector3(0.0, 0.20, 0.18)
	eerie_glow.light_color = Color(0.45, 0.58, 0.78)
	eerie_glow.light_energy = 0.50
	eerie_glow.omni_range = 1.85
	eerie_glow.shadow_enabled = false
	add_child(eerie_glow)

	# Iron grate bars + visible brass padlock on top center!
	_bars_root = Node3D.new()
	add_child(_bars_root)
	for bx in [-0.26, -0.10, 0.10, 0.26]:
		var bar := _make_box(Vector3(0.022, 0.34, 0.022), mat_iron)
		bar.position = Vector3(bx, 0.22, 0.10)
		_bars_root.add_child(bar)

	_padlock_node = _make_box(Vector3(0.11, 0.12, 0.06), mat_lock)
	_padlock_node.position = Vector3(0.0, 0.36, 0.14)
	add_child(_padlock_node)

	# Two stark white eyes peering from the darkness
	_eye_pivot = Node3D.new()
	_eye_pivot.position = Vector3(0.0, 0.21, 0.085)
	add_child(_eye_pivot)

	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.036
	eye_mesh.height = 0.058
	eye_mesh.radial_segments = 12
	eye_mesh.rings = 8

	_eye_l = MeshInstance3D.new()
	_eye_l.mesh = eye_mesh
	_eye_l.material_override = mat_eye
	_eye_l.position = Vector3(-0.095, 0.0, 0.0)
	_eye_pivot.add_child(_eye_l)

	_eye_r = MeshInstance3D.new()
	_eye_r.mesh = eye_mesh
	_eye_r.material_override = mat_eye
	_eye_r.position = Vector3(0.095, 0.0, 0.0)
	_eye_pivot.add_child(_eye_r)

	# Shadowy Pitch-Black Snatching Arm (only triggered on [E] empty-handed!)
	_arm_pivot = Node3D.new()
	_arm_pivot.position = Vector3(0.0, 0.18, -0.22)
	_arm_pivot.visible = false
	add_child(_arm_pivot)
	var forearm := _make_box(Vector3(0.16, 0.12, 1.15), mat_void)
	forearm.position = Vector3(0.0, 0.0, -0.35)
	_arm_pivot.add_child(forearm)
	var palm := _make_box(Vector3(0.24, 0.11, 0.22), mat_void)
	palm.position = Vector3(0.0, 0.0, 0.28)
	_arm_pivot.add_child(palm)
	for f_idx in 4:
		var fx: float = -0.09 + float(f_idx) * 0.06
		var finger := _make_box(Vector3(0.038, 0.045, 0.26), mat_void)
		finger.position = Vector3(fx, -0.015, 0.48)
		finger.rotation_degrees = Vector3(22.0, fx * 40.0, 0.0)
		_arm_pivot.add_child(finger)

	# Mounted Framed Standing Mirror prop (unhidden when Mouse places FramedMirror!)
	_placed_mirror_node = Node3D.new()
	_placed_mirror_node.position = Vector3(0.45, 0.0, 0.62)
	_placed_mirror_node.rotation_degrees = Vector3(0.0, -145.0, 0.0)
	_placed_mirror_node.visible = false
	add_child(_placed_mirror_node)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.84, 0.94, 1.0)
	mat_glass.metallic = 0.92
	mat_glass.roughness = 0.08
	mat_glass.emission_enabled = true
	mat_glass.emission = Color(0.55, 0.75, 0.95)
	mat_glass.emission_energy_multiplier = 0.60
	var mat_twig := StandardMaterial3D.new()
	mat_twig.albedo_color = Color(0.38, 0.25, 0.14)
	mat_twig.roughness = 0.90
	var mpane := _make_box(Vector3(0.26, 0.32, 0.024), mat_glass)
	mpane.position = Vector3(0.0, 0.18, 0.0)
	mpane.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
	_placed_mirror_node.add_child(mpane)
	for fx in [-0.13, 0.13]:
		var mpost := _make_box(Vector3(0.026, 0.36, 0.026), mat_twig)
		mpost.position = Vector3(fx, 0.18, 0.0)
		mpost.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
		_placed_mirror_node.add_child(mpost)
	var mprop := _make_box(Vector3(0.024, 0.34, 0.024), mat_twig)
	mprop.position = Vector3(0.0, 0.14, -0.11)
	mprop.rotation_degrees = Vector3(32.0, 0.0, 0.0)
	_placed_mirror_node.add_child(mprop)

	# Prompt Label3D
	_prompt_lbl = Label3D.new()
	_prompt_lbl.font_size = 30
	_prompt_lbl.pixel_size = 0.0032
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.modulate = Color(0.95, 0.96, 1.0, 1.0)
	_prompt_lbl.outline_modulate = Color(0.03, 0.03, 0.05, 1.0)
	_prompt_lbl.outline_size = 8
	_prompt_lbl.position = Vector3(0.0, 0.62, 0.18)
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)


func _build_cutscene_camera() -> void:
	_cutscene_cam = Camera3D.new()
	_cutscene_cam.name = "BasementEnding2Cam"
	_cutscene_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cutscene_cam.fov = 58.0
	_cutscene_cam.current = false
	add_child(_cutscene_cam)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "BasementVentUILayer"
	_ui_layer.layer = 15
	add_child(_ui_layer)

	# 1. Monster Hand-Drawn Plan Viewer (non-Diffusion!)
	_plan_overlay = Control.new()
	_plan_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plan_overlay.visible = false
	_ui_layer.add_child(_plan_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.80)
	_plan_overlay.add_child(dim)

	var tex_rect := TextureRect.new()
	tex_rect.anchor_left = 0.14
	tex_rect.anchor_right = 0.86
	tex_rect.anchor_top = 0.10
	tex_rect.anchor_bottom = 0.84
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(MONSTER_PLAN_PATH):
		tex_rect.texture = load(MONSTER_PLAN_PATH) as Texture2D
	_plan_overlay.add_child(tex_rect)

	var hint := Label.new()
	hint.name = "PlanCloseHint"
	hint.anchor_left = 0.15
	hint.anchor_right = 0.85
	hint.anchor_top = 0.87
	hint.anchor_bottom = 0.94
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86, 0.92))
	hint.text = "[E / Space / Esc] Đóng tờ kế hoạch"
	_plan_overlay.add_child(hint)

	# 2. Ending 2 Letterbox + Cutscene Subtitle Bar
	_letterbox_top = ColorRect.new()
	_letterbox_top.anchor_left = 0.0; _letterbox_top.anchor_right = 1.0
	_letterbox_top.anchor_top = 0.0; _letterbox_top.anchor_bottom = 0.10
	_letterbox_top.color = Color(0.0, 0.0, 0.0, 1.0)
	_letterbox_top.visible = false
	_ui_layer.add_child(_letterbox_top)

	_letterbox_bot = ColorRect.new()
	_letterbox_bot.anchor_left = 0.0; _letterbox_bot.anchor_right = 1.0
	_letterbox_bot.anchor_top = 0.90; _letterbox_bot.anchor_bottom = 1.0
	_letterbox_bot.color = Color(0.0, 0.0, 0.0, 1.0)
	_letterbox_bot.visible = false
	_ui_layer.add_child(_letterbox_bot)

	_cut_sub_panel = PanelContainer.new()
	_cut_sub_panel.anchor_left = 0.16; _cut_sub_panel.anchor_right = 0.84
	_cut_sub_panel.anchor_top = 0.88; _cut_sub_panel.anchor_bottom = 0.88
	_cut_sub_panel.offset_top = -98.0; _cut_sub_panel.offset_bottom = -12.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.04, 0.88)
	sb.border_color = Color(0.92, 0.72, 0.30, 0.85)
	sb.border_width_top = 2
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 20.0; sb.content_margin_right = 20.0
	sb.content_margin_top = 10.0; sb.content_margin_bottom = 10.0
	_cut_sub_panel.add_theme_stylebox_override("panel", sb)
	_cut_sub_panel.visible = false
	_ui_layer.add_child(_cut_sub_panel)

	var vb := VBoxContainer.new()
	_cut_sub_panel.add_child(vb)
	_cut_speaker_lbl = Label.new()
	_cut_speaker_lbl.add_theme_font_size_override("font_size", 17)
	_cut_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36, 1.0))
	vb.add_child(_cut_speaker_lbl)
	_cut_text_lbl = Label.new()
	_cut_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cut_text_lbl.add_theme_font_size_override("font_size", 21)
	_cut_text_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92, 1.0))
	vb.add_child(_cut_text_lbl)


func _make_box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _tr(vi: String, en: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi, en))
	return vi


func _emit_you_comment(vi: String, en: String) -> void:
	if _alley_intro and is_instance_valid(_alley_intro) and _alley_intro.has_signal("prompt_requested"):
		_alley_intro.emit_signal("prompt_requested", _tr(vi, en), 5.2)


func _set_plan_open(open_now: bool) -> void:
	_plan_open = open_now
	if _plan_overlay:
		_plan_overlay.visible = open_now
		var h := _plan_overlay.get_node_or_null("PlanCloseHint") as Label
		if h:
			h.text = _tr("[E / Space / Esc] Đóng tờ kế hoạch của Quái Vật", "[E / Space / Esc] Close Monster's Plan")
	if _mouse and is_instance_valid(_mouse) and not _cutscene_active and not _snatching:
		_mouse.set_physics_process(not open_now)


func _unhandled_input(event: InputEvent) -> void:
	if _plan_open:
		if event is InputEventKey and event.pressed and not event.echo:
			var vp := get_viewport()
			if vp: vp.set_input_as_handled()
			var kc := (event as InputEventKey).physical_keycode
			if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
				_set_plan_open(false)
		return
	if _cutscene_active or _snatching:
		if event is InputEventKey:
			var vp := get_viewport()
			if vp: vp.set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta

	if _cutscene_active:
		_step_ending2_cutscene(delta)
		return

	if _snatching:
		_step_snatch_sequence(delta)
		return

	# Keep tentacles gently writhing in background if Ending 2 already broke the vent!
	if _ending2_triggered:
		_animate_tentacles_idle()
		if _prompt_lbl:
			_prompt_lbl.visible = false
		return

	# Blink animation for the two stark white eyes
	if _blink_dur > 0.0:
		_blink_dur = maxf(_blink_dur - delta, 0.0)
		var blink_sy := 0.08 if _blink_dur > 0.04 else 1.0
		if _eye_l: _eye_l.scale.y = blink_sy
		if _eye_r: _eye_r.scale.y = blink_sy
	else:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_dur = 0.14
			_blink_timer = randf_range(2.6, 5.2)

	if _mouse == null or not is_instance_valid(_mouse) or not _mouse.visible or _plan_open:
		if _prompt_lbl:
			_prompt_lbl.visible = false
		return

	if _act0_intro == null and get_tree() and get_tree().current_scene:
		_act0_intro = get_tree().current_scene.get_node_or_null("Act0IntroSequence")
	if _act0_intro and is_instance_valid(_act0_intro) and (_act0_intro.get("_playing") == true):
		if _prompt_lbl:
			_prompt_lbl.visible = false
		return

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.get("current_state") != null and int(gm.get("current_state")) == 3:
		return

	var mouth_world := global_position + Vector3(0.0, 0.20, 0.25)
	var to_mouse := _mouse.global_position - mouth_world
	var horiz_dist := Vector2(to_mouse.x, to_mouse.z).length()

	# Walking near ONLY makes the two white eyes stare/track creepily (NO auto-death!)
	if _eye_pivot and horiz_dist <= track_radius:
		var target_x := clampf(to_mouse.x * 0.055, -0.18, 0.18)
		var target_y := clampf(0.21 + (to_mouse.y - 0.22) * 0.04, 0.14, 0.28)
		_eye_pivot.position.x = lerpf(_eye_pivot.position.x, target_x, minf(delta * 5.0, 1.0))
		_eye_pivot.position.y = lerpf(_eye_pivot.position.y, target_y, minf(delta * 5.0, 1.0))

	var in_range := horiz_dist <= interact_radius and _mouse.global_position.y <= 0.60
	var held_kind := _get_held_kind()

	# Funny 'You' line when approaching the vent with the Stone Pen!
	if in_range and held_kind == "stone_pen" and not _pen_comment_played:
		_pen_comment_played = true
		_emit_you_comment(
			"You: \"Mày định đưa bút cho nó thật hả?\"",
			"You: \"You're really gonna give him a pen?\""
		)

	if _prompt_lbl:
		_prompt_lbl.visible = in_range
		if in_range:
			if held_kind == "stone_pen" and not _pen_given:
				_prompt_lbl.text = _tr("[E] Đưa Cây Bút Đá vào cống", "[E] Offer Stone Pen to the vent")
			elif held_kind == "broken_mirror":
				_prompt_lbl.text = _tr("[E] Thử đặt Mảnh Gương trước cống", "[E] Try placing Mirror by the vent")
			elif held_kind == "framed_mirror" and not _mirror_placed:
				_prompt_lbl.text = _tr("[E] Dựng Gương Khung Que trước cống", "[E] Stand Framed Mirror by the vent")
			elif held_kind == "throw_can" and _pen_given and _mirror_placed:
				_prompt_lbl.text = _tr("[E] Ném Lon lên kệ làm rơi Chậu Cây!", "[E] Throw Can at the upper Flowerpot!")
			elif _pen_given:
				_prompt_lbl.text = _tr("[E] Xem lại tờ kế hoạch của Quái Vật", "[E] Check Monster's scribbled plan")
			else:
				_prompt_lbl.text = _tr("[E] Nhìn vào trong cống tối", "[E] Peek into the dark vent")

	if in_range and Input.is_action_just_pressed("interact"):
		_handle_interact(held_kind)


func _get_held_kind() -> String:
	var held: Node = CarryableItem._currently_carried
	if held != null and is_instance_valid(held) and held is AlleyQuestItem:
		return str((held as AlleyQuestItem).item_kind)
	return ""


func _handle_interact(held_kind: String) -> void:
	if held_kind == "stone_pen" and not _pen_given:
		_pen_given = true
		var held: Node = CarryableItem._currently_carried
		if held and held.has_method("consume_item"):
			held.call("consume_item")
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("ui_click", -2.0, 0.72)
		_set_plan_open(true)
		_emit_you_comment(
			"You: \"Nhìn giống như nó cần một cái gương với cái lon... Khoan, cần gương làm gì?\"",
			"You: \"Looks like he needs a mirror and a can... Wait, why a mirror?\""
		)
		return

	if held_kind == "broken_mirror":
		_emit_you_comment(
			"You: \"Nó đổ kềnh ra rồi. Chắc ông chuột già có mấy cái que đóng khung hộ được.\"",
			"You: \"It just flops over. Maybe the old rat has some sticks to frame it.\""
		)
		return

	if held_kind == "framed_mirror" and not _mirror_placed:
		_mirror_placed = true
		var held: Node = CarryableItem._currently_carried
		if held and held.has_method("consume_item"):
			held.call("consume_item")
		if _placed_mirror_node:
			_placed_mirror_node.visible = true
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("ui_click", -2.0, 1.05)
		_emit_you_comment(
			"You: \"Đứng vững rồi! Giờ kiếm cái lon ném lên kệ làm rớt chậu cây xuống xem sao.\"",
			"You: \"Stands right up! Now toss a can at that upper shelf to knock the flowerpot down.\""
		)
		return

	if held_kind == "throw_can" and _pen_given and _mirror_placed:
		var held: Node = CarryableItem._currently_carried
		if held and held.has_method("consume_item"):
			held.call("consume_item")
		_start_ending2_cutscene()
		return

	if _pen_given:
		_set_plan_open(true)
		return

	# Empty-handed [E] curiosity -> Snatch -> Ending: Monster Under The Bed!
	_begin_snatch()


func _begin_snatch() -> void:
	_snatching = true
	_snatch_t = 0.0
	_death_fired = false
	_snatch_start_mouse_pos = _mouse.global_position
	if _prompt_lbl:
		_prompt_lbl.visible = false
	_mouse.set_physics_process(false)
	_mouse.velocity = Vector3.ZERO
	if _eye_l: _eye_l.scale = Vector3(1.5, 1.6, 1.0)
	if _eye_r: _eye_r.scale = Vector3(1.5, 1.6, 1.0)
	if _arm_pivot:
		_arm_pivot.visible = true
		_arm_pivot.position = Vector3(0.0, 0.18, -0.22)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("grab_impact", 2.0, 0.70)


func _step_snatch_sequence(delta: float) -> void:
	_snatch_t += delta
	var local_target := to_local(_snatch_start_mouse_pos)
	if _snatch_t < 0.18:
		var u := clampf(_snatch_t / 0.18, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		if _arm_pivot:
			_arm_pivot.position = Vector3(
				lerpf(0.0, local_target.x, ease_out),
				lerpf(0.18, maxf(local_target.y + 0.10, 0.14), ease_out),
				lerpf(-0.22, local_target.z - 0.30, ease_out)
			)
		return
	if _snatch_t < 0.56:
		var u2 := clampf((_snatch_t - 0.18) / 0.38, 0.0, 1.0)
		var ease_in := u2 * u2
		var drag_local := Vector3(
			lerpf(local_target.x, 0.0, ease_in),
			lerpf(maxf(local_target.y, 0.10), 0.18, ease_in),
			lerpf(local_target.z, -0.28, ease_in)
		)
		if _arm_pivot:
			_arm_pivot.position = drag_local + Vector3(0.0, 0.06, -0.22)
		if _mouse and is_instance_valid(_mouse):
			_mouse.global_position = to_global(drag_local)
			if u2 > 0.76:
				_mouse.visible = false
		return
	if not _death_fired:
		_death_fired = true
		var gm := get_node_or_null("/root/GameManager")
		if gm and gm.has_method("trigger_death"):
			gm.trigger_death("ENDING_9_MONSTER_UNDER_BED")


# ============================================================================
# ENDING 2 CINEMATIC CUTSCENE: Can -> Flowerpot Smash -> Realistic Tentacles
# Smash Kitchen Vent -> Betrayal -> Ông Tí Già Heroic Rescue ("HURRY!!")
# ============================================================================

func _start_ending2_cutscene() -> void:
	_ending2_triggered = true
	_cutscene_active = true
	_cutscene_t = 0.0
	_vent_smashed_in_cut = false
	_rat_jumped_in_cut = false
	if _prompt_lbl:
		_prompt_lbl.visible = false
	if _mouse and is_instance_valid(_mouse):
		_mouse.set_physics_process(false)
		_mouse.velocity = Vector3.ZERO
		_mouse.global_position = Vector3(-4.2, 0.12, -14.6)

	if _letterbox_top: _letterbox_top.visible = true
	if _letterbox_bot: _letterbox_bot.visible = true
	if _cut_sub_panel: _cut_sub_panel.visible = false

	# Spawn flying throw can & falling flowerpot props for the smash beat
	var mat_can := StandardMaterial3D.new()
	mat_can.albedo_color = Color(0.76, 0.24, 0.18)
	mat_can.metallic = 0.45
	mat_can.roughness = 0.42
	_throw_can_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = 0.16
	_throw_can_mesh.mesh = cm
	_throw_can_mesh.material_override = mat_can
	_throw_can_mesh.position = Vector3(0.4, 0.25, 1.35)
	add_child(_throw_can_mesh)

	_falling_pot_mesh = Node3D.new()
	var mat_pot := StandardMaterial3D.new()
	mat_pot.albedo_color = Color(0.72, 0.34, 0.18)
	mat_pot.roughness = 0.80
	var pm := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.17; pc.bottom_radius = 0.12; pc.height = 0.24
	pm.mesh = pc
	pm.material_override = mat_pot
	_falling_pot_mesh.add_child(pm)
	_falling_pot_mesh.position = Vector3(0.0, 1.85, 0.20)
	add_child(_falling_pot_mesh)

	if _cutscene_cam:
		_cutscene_cam.global_position = global_position + Vector3(1.9, 1.25, 2.85)
		_cutscene_cam.look_at(global_position + Vector3(0.0, 0.95, 0.15), Vector3.UP)
		_cutscene_cam.current = true


func _spawn_realistic_tentacles() -> void:
	_cleanup_tentacles_only()
	# Glossy wet obsidian-black organic material for realistic writhing tentacles!
	var mat_tent := StandardMaterial3D.new()
	mat_tent.albedo_color = Color(0.05, 0.04, 0.07)
	mat_tent.roughness = 0.16
	mat_tent.metallic = 0.18
	mat_tent.clearcoat_enabled = true
	mat_tent.clearcoat = 0.85
	mat_tent.clearcoat_roughness = 0.12

	var mat_sucker := StandardMaterial3D.new()
	mat_sucker.albedo_color = Color(0.24, 0.16, 0.22)
	mat_sucker.roughness = 0.32

	# Build 3 multi-segment organic tentacles (2 smash Kitchen Vent, 1 attacks Mouse!)
	for t_idx in 3:
		var root := Node3D.new()
		root.position = Vector3(-0.18 + float(t_idx) * 0.18, 0.20, 0.08)
		add_child(root)
		_tentacle_roots.append(root)
		var segs: Array[MeshInstance3D] = []
		var count := 18
		for s in count:
			var frac := float(s) / float(count - 1)
			var r := lerpf(0.115, 0.024, frac)
			var mi := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = r
			sph.height = r * 2.2
			sph.radial_segments = 12
			sph.rings = 8
			mi.mesh = sph
			mi.material_override = mat_tent
			if s % 2 == 1 and s > 2:
				var suck := MeshInstance3D.new()
				var sc := CylinderMesh.new()
				sc.top_radius = r * 0.42
				sc.bottom_radius = r * 0.34
				sc.height = r * 0.30
				suck.mesh = sc
				suck.position = Vector3(0.0, -r * 0.85, 0.0)
				suck.material_override = mat_sucker
				mi.add_child(suck)
			root.add_child(mi)
			segs.append(mi)
		_tentacle_segments.append(segs)


func _update_tentacle_curve(t_idx: int, end_local: Vector3, reach: float, whip_amp: float) -> void:
	if t_idx >= _tentacle_segments.size():
		return
	var segs: Array = _tentacle_segments[t_idx]
	var n := segs.size()
	for s in n:
		var u := (float(s) / float(n - 1)) * clampf(reach, 0.02, 1.0)
		var p := Vector3.ZERO.lerp(end_local, u)
		var wave := sin(_t * 8.5 - float(s) * 0.55 + float(t_idx) * 2.1) * whip_amp * sin(u * PI)
		var lift := sin(u * PI) * (0.45 + 0.12 * cos(_t * 5.0 + float(t_idx)))
		p.x += wave
		p.y += lift
		var mi: MeshInstance3D = segs[s]
		if is_instance_valid(mi):
			mi.position = p


func _animate_tentacles_idle() -> void:
	if _tentacle_segments.size() < 3:
		return
	var fight_local := to_local(Vector3(-4.8, 0.30, -15.3))
	_update_tentacle_curve(0, fight_local + Vector3(-0.2, 0.1, 0.0), 0.92, 0.24)
	_update_tentacle_curve(1, fight_local + Vector3(0.25, 0.2, 0.15), 0.88, 0.28)
	_update_tentacle_curve(2, fight_local + Vector3(0.0, 0.35, -0.1), 0.95, 0.32)


func _step_ending2_cutscene(delta: float) -> void:
	_cutscene_t += delta
	var am := get_node_or_null("/root/AudioManager")

	# Phase 1 (0.0..0.75s): Can flies up -> hits Flowerpot -> Pot falls onto Padlock!
	if _cutscene_t < 0.75:
		var u := clampf(_cutscene_t / 0.42, 0.0, 1.0)
		if _throw_can_mesh and is_instance_valid(_throw_can_mesh):
			_throw_can_mesh.position = Vector3(
				lerpf(0.4, 0.0, u),
				lerpf(0.25, 1.85, u) + sin(u * PI) * 0.55,
				lerpf(1.35, 0.20, u)
			)
			_throw_can_mesh.rotation.x += delta * 14.0
		if _cutscene_t >= 0.40:
			var fu := clampf((_cutscene_t - 0.40) / 0.34, 0.0, 1.0)
			if _falling_pot_mesh and is_instance_valid(_falling_pot_mesh):
				_falling_pot_mesh.position.y = lerpf(1.85, 0.36, fu * fu)
				_falling_pot_mesh.rotation.z = fu * 1.4
		return

	# Smash Padlock & spawn Realistic Tentacles at t = 0.75s!
	if _tentacle_roots.is_empty():
		if _padlock_node: _padlock_node.visible = false
		if _bars_root: _bars_root.visible = false
		if _throw_can_mesh and is_instance_valid(_throw_can_mesh): _throw_can_mesh.visible = false
		if _falling_pot_mesh and is_instance_valid(_falling_pot_mesh): _falling_pot_mesh.visible = false
		_spawn_realistic_tentacles()
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("grab_impact", 2.5, 0.85)
		_set_cutscene_sub("You", "You",
			"Ối—cái đó CHẮC CHẮN không phải chuột. CHẠY MAU!",
			"Oh—that's definitely NOT a rat. RUN!")

	# Phase 2 (0.75..3.25s): Realistic Tentacles slither across alley & SMASH Kitchen Loose Vent!
	var vent_local := to_local(LOOSE_VENT_WORLD)
	var mouse_local := to_local(_mouse.global_position if (_mouse and is_instance_valid(_mouse)) else Vector3(-4.2, 0.2, -14.6))

	if _cutscene_t < 3.25:
		var u2 := clampf((_cutscene_t - 0.75) / 1.75, 0.0, 1.0)
		_update_tentacle_curve(0, vent_local + Vector3(-0.18, 0.0, 0.0), u2, 0.35)
		_update_tentacle_curve(1, vent_local + Vector3(0.22, 0.12, 0.0), u2, 0.40)
		_update_tentacle_curve(2, Vector3(0.2, 0.4, 1.2), u2 * 0.4, 0.18)
		if _cutscene_cam:
			var cp := Vector3(lerpf(-5.4, -3.5, u2), lerpf(1.45, 1.55, u2), lerpf(-13.8, -15.4, u2))
			_cutscene_cam.global_position = cp
			_cutscene_cam.look_at(Vector3(-2.6, 0.50, -13.2), Vector3.UP)
		if _cutscene_t >= 2.45 and not _vent_smashed_in_cut:
			_vent_smashed_in_cut = true
			if _alley_intro and is_instance_valid(_alley_intro) and _alley_intro.has_method("force_break_vent_from_monster"):
				_alley_intro.call("force_break_vent_from_monster")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("grab_impact", 3.5, 0.65)
		return

	# Phase 3 (3.25..4.55s): BETRAYAL — 3rd Tentacle whips around & lunges at Mouse!
	if _cutscene_t < 4.55:
		var u3 := clampf((_cutscene_t - 3.25) / 1.15, 0.0, 1.0)
		_update_tentacle_curve(0, vent_local, 1.0 - u3 * 0.35, 0.28)
		_update_tentacle_curve(1, mouse_local + Vector3(0.2, 0.25, 0.0), u3 * 0.82, 0.32)
		_update_tentacle_curve(2, mouse_local + Vector3(-0.1, 0.35, 0.0), u3 * 0.90, 0.38)
		if _cutscene_cam:
			_cutscene_cam.global_position = Vector3(-2.2, 1.25, -13.9)
			_cutscene_cam.look_at(Vector3(-4.5, 0.38, -14.8), Vector3.UP)
		return

	# Phase 4 (4.55..6.85s): HEROIC RESCUE — Ông Tí Già leaps in fighting the tentacles shouting "HURRY!!"
	if not _rat_jumped_in_cut:
		_rat_jumped_in_cut = true
		if _old_rat_npc and is_instance_valid(_old_rat_npc) and _old_rat_npc.has_method("enter_heroic_fight_mode"):
			_old_rat_npc.call("enter_heroic_fight_mode", Vector3(-4.85, 0.0, -15.25))
		_set_cutscene_sub("Ông Tí Già", "Old Rat",
			"CHẠY MAU VÀO BẾP ĐI NHÓC!! ĐỂ ĐÓ CHO TA!! HoHoHo—ÁI!!",
			"HURRY!! GET INTO THE KITCHEN!! I'VE GOT THIS!! HoHo—OW!!")
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("grab_impact", 2.0, 1.15)

	_animate_tentacles_idle()
	if _cutscene_t >= 6.85:
		_finish_ending2_cutscene()


func _set_cutscene_sub(sp_vi: String, sp_en: String, vi: String, en: String) -> void:
	if _cut_sub_panel: _cut_sub_panel.visible = true
	if _cut_speaker_lbl: _cut_speaker_lbl.text = _tr(sp_vi, sp_en)
	if _cut_text_lbl: _cut_text_lbl.text = _tr(vi, en)


func _finish_ending2_cutscene() -> void:
	_cutscene_active = false
	if _letterbox_top: _letterbox_top.visible = false
	if _letterbox_bot: _letterbox_bot.visible = false
	if _cut_sub_panel: _cut_sub_panel.visible = false
	if _cutscene_cam: _cutscene_cam.current = false
	if _mouse and is_instance_valid(_mouse):
		_mouse.set_physics_process(true)
		if _mouse.camera_rig and _mouse.camera_rig.camera:
			_mouse.camera_rig.camera.current = true
			if _mouse.camera_rig.has_method("focus_toward_world_pos"):
				_mouse.camera_rig.focus_toward_world_pos(LOOSE_VENT_WORLD, 0.6, -10.0, false)


func _cleanup_tentacles_only() -> void:
	for r in _tentacle_roots:
		if is_instance_valid(r):
			r.queue_free()
	_tentacle_roots.clear()
	_tentacle_segments.clear()


func _cleanup_ending2_props() -> void:
	_cleanup_tentacles_only()
	if _throw_can_mesh and is_instance_valid(_throw_can_mesh):
		_throw_can_mesh.queue_free()
	_throw_can_mesh = null
	if _falling_pot_mesh and is_instance_valid(_falling_pot_mesh):
		_falling_pot_mesh.queue_free()
	_falling_pot_mesh = null
