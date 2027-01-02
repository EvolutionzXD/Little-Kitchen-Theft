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
const ALLEY_PAPER_PROP_SCRIPT := preload("res://scripts/interactables/AlleyPaperProp.gd")

@export var interact_radius: float = 0.82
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
var _drawing_plan: bool = false
var _draw_timer: float = 0.0
var _mirror_placed: bool = false
var _ending2_triggered: bool = false
var _pen_comment_played: bool = false
var _in_range_best: bool = false

# Eye & Snatch state
var _t: float = 0.0
var _blink_timer: float = 3.0
var _blink_dur: float = 0.0
var _snatching: bool = false
var _snatch_t: float = 0.0
var _snatch_start_mouse_pos: Vector3 = Vector3.ZERO
var _death_fired: bool = false

# Ending 2 Cutscene state (Mirror Reflex Calculation -> Tentacle Grabs & Hurls Can -> Dust & Flowerpot Fall -> Vent Smash -> Ông Tí Già Comic Fight Cloud!)
var _cutscene_active: bool = false
var _cutscene_t: float = 0.0
var _padlock_smashed_in_cut: bool = false
var _shelf_hit_in_cut: bool = false
var _vent_smashed_in_cut: bool = false
var _rat_jumped_in_cut: bool = false
var _throw_can_mesh: MeshInstance3D = null
var _falling_pot_mesh: Node3D = null
var _tentacle_meshes: Array[MeshInstance3D] = []
var _tentacle_imms: Array[ImmediateMesh] = []
var _calc_lines_imm: ImmediateMesh = null
var _calc_lines_mesh: MeshInstance3D = null
var _shelf_dust_puffs: Array[MeshInstance3D] = []
var _mirror_viewport: SubViewport = null
var _mirror_cam: Camera3D = null
var _spawned_plan_paper: Node = null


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
	_padlock_smashed_in_cut = false
	_shelf_hit_in_cut = false
	_vent_smashed_in_cut = false
	_rat_jumped_in_cut = false
	_pen_given = false
	_drawing_plan = false
	_draw_timer = 0.0
	_mirror_placed = false
	_ending2_triggered = false
	_pen_comment_played = false
	_in_range_best = false
	if _eye_pivot:
		_eye_pivot.visible = true
	_set_plan_open(false)
	_cleanup_ending2_props()
	if _spawned_plan_paper and is_instance_valid(_spawned_plan_paper):
		_spawned_plan_paper.queue_free()
	_spawned_plan_paper = null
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
	if is_inside_tree() and get_tree():
		for pot_n in get_tree().get_nodes_in_group("basement_vent_flowerpot"):
			if pot_n is Node3D:
				(pot_n as Node3D).visible = true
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

	# Mounted Diamond Framed Standing Mirror RIGHT BESIDE THE ALLEY STAIRS with LIVE SubViewport Reflection!
	_placed_mirror_node = Node3D.new()
	_placed_mirror_node.position = Vector3(1.35, 0.0, 2.24)
	_placed_mirror_node.rotation_degrees = Vector3(0.0, 148.0, 0.0)
	_placed_mirror_node.visible = false
	add_child(_placed_mirror_node)

	# Real live reflection viewport camera peering from the mirror glass back toward the Basement Vent & Monster's eyes!
	_mirror_viewport = SubViewport.new()
	_mirror_viewport.name = "MirrorReflectionVP"
	_mirror_viewport.size = Vector2i(256, 256)
	_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_mirror_cam = Camera3D.new()
	_mirror_cam.name = "MirrorReflectionCam"
	_mirror_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mirror_cam.fov = 46.0
	_mirror_cam.near = 0.1
	_mirror_cam.far = 18.0
	_mirror_viewport.add_child(_mirror_cam)
	add_child(_mirror_viewport)

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.90, 0.96, 1.0)
	mat_glass.albedo_texture = _mirror_viewport.get_texture()
	mat_glass.metallic = 0.18
	mat_glass.roughness = 0.08
	mat_glass.emission_enabled = true
	mat_glass.emission = Color(0.85, 0.92, 1.0)
	mat_glass.emission_texture = _mirror_viewport.get_texture()
	mat_glass.emission_energy_multiplier = 0.55
	var mat_twig := StandardMaterial3D.new()
	mat_twig.albedo_color = Color(0.38, 0.25, 0.14)
	mat_twig.roughness = 0.90
	var mpane := _make_box(Vector3(0.32, 0.32, 0.024), mat_glass)
	mpane.position = Vector3(0.0, 0.25, 0.0)
	mpane.rotation_degrees = Vector3(-18.0, 0.0, 45.0)
	_placed_mirror_node.add_child(mpane)
	for fx in [-0.15, 0.15]:
		var mpost := _make_box(Vector3(0.026, 0.44, 0.026), mat_twig)
		mpost.position = Vector3(fx, 0.21, 0.0)
		mpost.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
		_placed_mirror_node.add_child(mpost)
	var mprop := _make_box(Vector3(0.024, 0.40, 0.024), mat_twig)
	mprop.position = Vector3(0.0, 0.17, -0.12)
	mprop.rotation_degrees = Vector3(32.0, 0.0, 0.0)
	_placed_mirror_node.add_child(mprop)

	# Solid StaticBody3D vent hitbox so Mouse cannot clip through the basement grate!
	var vent_body := StaticBody3D.new()
	vent_body.name = "BasementVentHitbox"
	vent_body.collision_layer = 1
	vent_body.collision_mask = 0
	var vent_col := CollisionShape3D.new()
	var vent_box := BoxShape3D.new()
	vent_box.size = Vector3(0.90, 0.44, 0.24)
	vent_col.shape = vent_box
	vent_col.position = Vector3(0.0, 0.22, 0.08)
	vent_body.add_child(vent_col)
	add_child(vent_body)

	# Prompt Label3D (unified golden-cream InteractableBase style!)
	_prompt_lbl = Label3D.new()
	_prompt_lbl.font_size = 30
	_prompt_lbl.pixel_size = 0.0028
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.modulate = Color(1.0, 0.92, 0.56, 0.95)
	_prompt_lbl.outline_modulate = Color(0.05, 0.05, 0.06, 1.0)
	_prompt_lbl.outline_size = 6
	_prompt_lbl.position = Vector3(0.0, 0.56, 0.18)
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


func _play_svs_cue(cue_id: String, force_one_shot: bool = false) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var svs := get_tree().get_first_node_in_group("subconscious_voice")
	if svs and svs.has_method("play_cue"):
		svs.call("play_cue", cue_id, force_one_shot)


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
		return
	if _in_range_best and not _drawing_plan and event.is_action_pressed("interact"):
		var vp2 := get_viewport()
		if vp2: vp2.set_input_as_handled()
		_handle_interact(_get_held_kind(), global_position + Vector3(0.0, 0.20, 0.25))


func _process(delta: float) -> void:
	_t += delta

	# Keep live mirror reflection camera aligned with the Basement Vent & Monster's eyes when placed!
	if _placed_mirror_node and _placed_mirror_node.visible and _mirror_cam:
		_mirror_cam.global_position = _placed_mirror_node.global_position + Vector3(0.0, 0.26, 0.0)
		_mirror_cam.look_at(global_position + Vector3(0.0, 0.26, 0.12), Vector3.UP)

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

	# Creature closed its eyes and vanished into the dark to draw the plan (~2.65s)!
	if _drawing_plan:
		_draw_timer -= delta
		if _draw_timer > 2.35:
			var close_u := clampf((_draw_timer - 2.35) / 0.30, 0.0, 1.0)
			if _eye_l: _eye_l.scale.y = close_u
			if _eye_r: _eye_r.scale.y = close_u
		else:
			if _eye_pivot: _eye_pivot.visible = false
		if _draw_timer <= 0.0:
			_drawing_plan = false
			if _eye_pivot: _eye_pivot.visible = true
			if _eye_l: _eye_l.scale.y = 1.0
			if _eye_r: _eye_r.scale.y = 1.0
			_toss_out_monster_plan()
		_in_range_best = false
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

	var raw_in_range := horiz_dist <= interact_radius and _mouse.global_position.y <= 0.60
	var in_range := raw_in_range and InteractableBase.report_prompt_candidate(self, horiz_dist)
	_in_range_best = in_range
	var held_kind := _get_held_kind()

	# Auto-detect dropped Stone Pen or pushed Framed Mirror right in front of the vent!
	if not _pen_given:
		_check_dropped_stone_pen(mouth_world)
	if not _mirror_placed:
		_check_pushed_mirror_near_vent(mouth_world)

	# Funny 'You' line when approaching the vent with the Stone Pen!
	if in_range and held_kind == "stone_pen" and not _pen_comment_played:
		_pen_comment_played = true
		_play_svs_cue("you_give_pen_question", false)

	if _prompt_lbl:
		_prompt_lbl.visible = in_range
		if in_range:
			var am_p := get_node_or_null("/root/AudioManager")
			var raw_p: String = _tr("[E] Tương tác", "[E] Interact")
			_prompt_lbl.text = str(am_p.call("format_prompt_text", raw_p)) if (am_p and am_p.has_method("format_prompt_text")) else raw_p


func _check_dropped_stone_pen(mouth_world: Vector3) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("carryable_items"):
		if not is_instance_valid(node) or node == CarryableItem._currently_carried:
			continue
		if node is AlleyQuestItem and (node as AlleyQuestItem).visible:
			var qi := node as AlleyQuestItem
			if qi.item_kind == "stone_pen":
				var d := Vector2(qi.global_position.x - mouth_world.x, qi.global_position.z - mouth_world.z).length()
				if d <= 1.05:
					_accept_stone_pen(qi)
					return


func _check_pushed_mirror_near_vent(mouth_world: Vector3) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var stairs_spot := global_position + Vector3(1.35, 0.0, 2.24)
	for node in get_tree().get_nodes_in_group("framed_mirror_pushable"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var mn := node as Node3D
		if not mn.visible:
			continue
		var d_stairs := Vector2(mn.global_position.x - stairs_spot.x, mn.global_position.z - stairs_spot.z).length()
		var d_vent := Vector2(mn.global_position.x - mouth_world.x, mn.global_position.z - mouth_world.z).length()
		if d_stairs <= 1.65 or d_vent <= 1.35:
			_mirror_placed = true
			mn.queue_free()
			if _placed_mirror_node:
				_placed_mirror_node.visible = true
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_3d"):
				am.play_sfx_3d("ui_click", stairs_spot, -1.0, 1.05)
			_play_svs_cue("you_mirror_stood_up", false)
			return


func _find_nearby_push_can(mouth_world: Vector3) -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	for node in get_tree().get_nodes_in_group("alley_push_can"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var cn := node as Node3D
		if not cn.visible:
			continue
		var d := Vector2(cn.global_position.x - mouth_world.x, cn.global_position.z - mouth_world.z).length()
		if d <= 1.85:
			return cn
	return null


func _accept_stone_pen(pen_node: Node) -> void:
	_pen_given = true
	_drawing_plan = true
	_draw_timer = 2.65
	if pen_node != null and is_instance_valid(pen_node) and pen_node.has_method("consume_item"):
		pen_node.call("consume_item")
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("ui_click", global_position + Vector3(0.0, 0.20, 0.22), -1.0, 0.72)
	# Creature closes its eyes and vanishes into the dark -> You immediately comments!
	_play_svs_cue("you_monster_vanished_with_pen", false)


func _toss_out_monster_plan() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("ui_click", global_position + Vector3(0.0, 0.20, 0.22), 0.0, 1.15)
	if _spawned_plan_paper and is_instance_valid(_spawned_plan_paper):
		_spawned_plan_paper.queue_free()
	var paper: Node3D = ALLEY_PAPER_PROP_SCRIPT.new()
	paper.set("paper_kind", "monster_plan")
	paper.set("image_path", MONSTER_PLAN_PATH)
	paper.name = "MonsterPlanPaperProp"
	get_parent().add_child(paper)
	if paper.has_method("bind_mouse") and _mouse:
		paper.call("bind_mouse", _mouse)
	if paper.has_method("launch_with_golden_trail"):
		paper.call("launch_with_golden_trail", global_position + Vector3(0.0, 0.22, 0.22), Vector3(0.35, 1.95, 1.55))
	_spawned_plan_paper = paper


func _get_held_kind() -> String:
	var held: Node = CarryableItem._currently_carried
	if held != null and is_instance_valid(held) and held is AlleyQuestItem:
		return str((held as AlleyQuestItem).item_kind)
	return ""


func _handle_interact(held_kind: String, mouth_world: Vector3) -> void:
	if held_kind == "stone_pen" and not _pen_given:
		_accept_stone_pen(CarryableItem._currently_carried)
		return

	if held_kind == "broken_mirror":
		_play_svs_cue("you_mirror_flops", false)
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
		_play_svs_cue("you_mirror_stood_up", false)
		return

	if _pen_given and _mirror_placed:
		var push_can := _find_nearby_push_can(mouth_world)
		if push_can != null:
			push_can.visible = false
			if push_can is RigidBody3D:
				(push_can as RigidBody3D).freeze = true
			_start_ending2_cutscene()
			return
		if held_kind == "throw_can":
			var held: Node = CarryableItem._currently_carried
			if held and held.has_method("consume_item"):
				held.call("consume_item")
			_start_ending2_cutscene()
			return

	if _pen_given:
		# Plan is viewed strictly via the physical AlleyPaperProp sheet on the ground (no modal popup on vent!)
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
	# Lunge realistic glossy dark tentacles out of the basement vent to grab & drag Mouse!
	_spawn_realistic_tentacles()
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("grab_impact", 2.0, 0.70)


func _step_snatch_sequence(delta: float) -> void:
	_snatch_t += delta
	var local_target := to_local(_snatch_start_mouse_pos)
	if _snatch_t < 0.22:
		var u := clampf(_snatch_t / 0.22, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		_update_tentacle_curve(0, local_target + Vector3(-0.08, 0.10, 0.0), ease_out, 0.18)
		_update_tentacle_curve(1, local_target + Vector3(0.08, 0.14, 0.0), ease_out, 0.22)
		_update_tentacle_curve(2, local_target + Vector3(0.0, 0.06, 0.0), ease_out * 0.85, 0.16)
		return
	if _snatch_t < 0.62:
		var u2 := clampf((_snatch_t - 0.22) / 0.40, 0.0, 1.0)
		var ease_in := u2 * u2
		var drag_local := Vector3(
			lerpf(local_target.x, 0.0, ease_in),
			lerpf(maxf(local_target.y, 0.10), 0.18, ease_in),
			lerpf(local_target.z, -0.25, ease_in)
		)
		_update_tentacle_curve(0, drag_local + Vector3(-0.06, 0.08, 0.0), 1.0 - ease_in * 0.65, 0.15)
		_update_tentacle_curve(1, drag_local + Vector3(0.06, 0.10, 0.0), 1.0 - ease_in * 0.65, 0.18)
		_update_tentacle_curve(2, drag_local, 1.0 - ease_in * 0.70, 0.12)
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
	_padlock_smashed_in_cut = false
	_shelf_hit_in_cut = false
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

	# Spawn tin can resting in front of the vent (waiting for Monster's tentacle to grab & hurl!)
	var mat_can := StandardMaterial3D.new()
	mat_can.albedo_color = Color(0.78, 0.56, 0.22)
	mat_can.metallic = 0.50
	mat_can.roughness = 0.38
	_throw_can_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085; cm.bottom_radius = 0.085; cm.height = 0.20
	_throw_can_mesh.mesh = cm
	_throw_can_mesh.material_override = mat_can
	_throw_can_mesh.position = Vector3(0.32, 0.11, 0.95)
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

	# 3D dashed calculation trajectory overlay (sightline Vent -> Mirror -> Flowerpot + Throw Arc!)
	_calc_lines_imm = ImmediateMesh.new()
	var mat_calc := StandardMaterial3D.new()
	mat_calc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_calc.albedo_color = Color(0.95, 0.98, 1.0, 0.95)
	mat_calc.emission_enabled = true
	mat_calc.emission = Color(0.82, 0.94, 1.0)
	mat_calc.emission_energy_multiplier = 1.8
	_calc_lines_mesh = MeshInstance3D.new()
	_calc_lines_mesh.mesh = _calc_lines_imm
	_calc_lines_mesh.material_override = mat_calc
	add_child(_calc_lines_mesh)

	if _cutscene_cam:
		# Frame the real reflective mirror beside the stairs + Basement Vent!
		_cutscene_cam.global_position = global_position + Vector3(0.35, 0.58, 1.25)
		_cutscene_cam.look_at(global_position + Vector3(1.35, 0.26, 2.24), Vector3.UP)
		_cutscene_cam.current = true


func _spawn_realistic_tentacles() -> void:
	_cleanup_tentacles_only()
	# Glossy wet obsidian-black organic material for continuous smooth extruded 3D tentacles!
	var mat_tent := StandardMaterial3D.new()
	mat_tent.albedo_color = Color(0.04, 0.035, 0.06)
	mat_tent.roughness = 0.14
	mat_tent.metallic = 0.18
	mat_tent.clearcoat_enabled = true
	mat_tent.clearcoat = 0.90
	mat_tent.clearcoat_roughness = 0.10
	mat_tent.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Build 3 continuous smooth tapered 3D extruded tube tentacles emerging HORIZONTALLY (+Z)!
	for t_idx in 3:
		var imm := ImmediateMesh.new()
		var mi := MeshInstance3D.new()
		mi.name = "ContinuousTentacle_%d" % t_idx
		mi.mesh = imm
		mi.material_override = mat_tent
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_tentacle_meshes.append(mi)
		_tentacle_imms.append(imm)


func _update_tentacle_curve(t_idx: int, end_local: Vector3, reach: float, whip_amp: float) -> void:
	if t_idx >= _tentacle_imms.size():
		return
	var imm := _tentacle_imms[t_idx]
	imm.clear_surfaces()
	var clamped_reach := clampf(reach, 0.05, 1.0)
	var base := Vector3(-0.16 + float(t_idx) * 0.16, 0.16, 0.02)
	var target := base.lerp(end_local, clamped_reach)
	# Horizontal emergence control point straight out of the vent mouth (+Z), low along the alley floor!
	var ctrl_out := base + Vector3(0.0, 0.0, maxf(0.45, target.z * 0.35))

	const RINGS := 16
	const SIDES := 8
	var spine: Array[Vector3] = []
	for i in RINGS:
		var u := float(i) / float(RINGS - 1)
		var inv := 1.0 - u
		# Quadratic Bezier starting horizontally along +Z from the vent mouth
		var p := (inv * inv) * base + (2.0 * inv * u) * ctrl_out + (u * u) * target
		var sway := sin(_t * 7.8 - u * 6.2 + float(t_idx) * 2.1) * whip_amp * sin(u * PI)
		var low_undulate := 0.05 * sin(u * PI) + 0.03 * cos(_t * 5.2 - u * 4.0 + float(t_idx)) * sin(u * PI)
		p.x += sway
		p.y = maxf(0.045, p.y + low_undulate)
		spine.append(p)

	var rings_pts: Array = []
	var rings_nrm: Array = []
	for i in RINGS:
		var u := float(i) / float(RINGS - 1)
		var tang: Vector3
		if i == 0:
			tang = (spine[1] - spine[0]).normalized()
		elif i == RINGS - 1:
			tang = (spine[i] - spine[i - 1]).normalized()
		else:
			tang = (spine[i + 1] - spine[i - 1]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3(0.0, 0.0, 1.0)
		var side_v := tang.cross(Vector3.UP)
		if side_v.length_squared() < 0.0001:
			side_v = Vector3.RIGHT
		side_v = side_v.normalized()
		var up_v := side_v.cross(tang).normalized()
		# Thick muscular base at vent mouth (0.21m) tapering organically to a dexterous tip (0.022m)!
		var rad := lerpf(0.21, 0.022, pow(u, 0.65))
		var rpts: Array[Vector3] = []
		var rnrm: Array[Vector3] = []
		for s in SIDES:
			var ang := (float(s) / float(SIDES)) * TAU
			var dir := side_v * cos(ang) + up_v * sin(ang)
			rpts.append(spine[i] + dir * rad)
			rnrm.append(dir.normalized())
		rings_pts.append(rpts)
		rings_nrm.append(rnrm)

	imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS - 1:
		var r0: Array = rings_pts[i]
		var r1: Array = rings_pts[i + 1]
		var n0: Array = rings_nrm[i]
		var n1: Array = rings_nrm[i + 1]
		for s in SIDES:
			var sn := (s + 1) % SIDES
			var p00: Vector3 = r0[s]
			var p01: Vector3 = r0[sn]
			var p10: Vector3 = r1[s]
			var p11: Vector3 = r1[sn]
			imm.surface_set_normal(n0[s]);  imm.surface_add_vertex(p00)
			imm.surface_set_normal(n1[s]);  imm.surface_add_vertex(p10)
			imm.surface_set_normal(n1[sn]); imm.surface_add_vertex(p11)

			imm.surface_set_normal(n0[s]);  imm.surface_add_vertex(p00)
			imm.surface_set_normal(n1[sn]); imm.surface_add_vertex(p11)
			imm.surface_set_normal(n0[sn]); imm.surface_add_vertex(p01)
	# Smooth tapered tip cap
	var tip_center: Vector3 = spine[RINGS - 1] + (spine[RINGS - 1] - spine[RINGS - 2]).normalized() * 0.035
	var last_r: Array = rings_pts[RINGS - 1]
	var last_n: Array = rings_nrm[RINGS - 1]
	var tip_n := (spine[RINGS - 1] - spine[RINGS - 2]).normalized()
	for s in SIDES:
		var sn := (s + 1) % SIDES
		imm.surface_set_normal(last_n[s]);  imm.surface_add_vertex(last_r[s])
		imm.surface_set_normal(tip_n);      imm.surface_add_vertex(tip_center)
		imm.surface_set_normal(last_n[sn]); imm.surface_add_vertex(last_r[sn])
	imm.surface_end()


func _animate_tentacles_idle() -> void:
	if _tentacle_imms.size() < 3:
		return
	var fight_local := to_local(Vector3(-4.8, 0.20, -15.3))
	_update_tentacle_curve(0, fight_local + Vector3(-0.2, 0.06, 0.0), 0.92, 0.22)
	_update_tentacle_curve(1, fight_local + Vector3(0.25, 0.10, 0.15), 0.88, 0.26)
	_update_tentacle_curve(2, fight_local + Vector3(0.0, 0.16, -0.1), 0.95, 0.28)


func _redraw_calculation_dashed_lines(progress: float) -> void:
	if _calc_lines_imm == null:
		return
	_calc_lines_imm.clear_surfaces()
	var eye_pt := Vector3(0.0, 0.24, 0.14)
	var mir_pt := Vector3(1.35, 0.28, 2.24)
	var pot_pt := Vector3(0.0, 1.85, 0.20)
	var can_pt := Vector3(0.32, 0.22, 0.95)
	_calc_lines_imm.surface_begin(Mesh.PRIMITIVE_LINES)
	# Segment 1: Monster eyes -> Mirror beside stairs (0.0..0.38)
	var u1 := clampf(progress / 0.38, 0.0, 1.0)
	for i in 12:
		var a0 := float(i) / 12.0
		var a1 := minf(a0 + 0.045, u1)
		if a0 < u1:
			_calc_lines_imm.surface_add_vertex(eye_pt.lerp(mir_pt, a0))
			_calc_lines_imm.surface_add_vertex(eye_pt.lerp(mir_pt, a1))
	# Segment 2: Mirror reflection -> Upper Flowerpot (0.35..0.72)
	if progress > 0.35:
		var u2 := clampf((progress - 0.35) / 0.37, 0.0, 1.0)
		for i in 14:
			var a0 := float(i) / 14.0
			var a1 := minf(a0 + 0.04, u2)
			if a0 < u2:
				_calc_lines_imm.surface_add_vertex(mir_pt.lerp(pot_pt, a0))
				_calc_lines_imm.surface_add_vertex(mir_pt.lerp(pot_pt, a1))
	# Segment 3: Parabolic throw calculation arc Can -> Flowerpot (0.68..1.0)
	if progress > 0.68:
		var u3 := clampf((progress - 0.68) / 0.32, 0.0, 1.0)
		var ctrl := Vector3(0.55, 2.35, 0.95)
		for i in 14:
			var a0 := float(i) / 14.0
			var a1 := minf(a0 + 0.04, u3)
			if a0 < u3:
				var p0 := (1.0 - a0) * (1.0 - a0) * can_pt + 2.0 * (1.0 - a0) * a0 * ctrl + a0 * a0 * pot_pt
				var p1 := (1.0 - a1) * (1.0 - a1) * can_pt + 2.0 * (1.0 - a1) * a1 * ctrl + a1 * a1 * pot_pt
				_calc_lines_imm.surface_add_vertex(p0)
				_calc_lines_imm.surface_add_vertex(p1)
	_calc_lines_imm.surface_end()


func _spawn_shelf_impact_dust() -> void:
	var mat_d := StandardMaterial3D.new()
	mat_d.albedo_color = Color(0.88, 0.85, 0.78, 0.95)
	mat_d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 12:
		var puff := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = randf_range(0.08, 0.17)
		sp.height = sp.radius * 2.0
		puff.mesh = sp
		puff.material_override = mat_d
		puff.position = Vector3(randf_range(-0.28, 0.28), 1.85 + randf_range(-0.12, 0.22), 0.22 + randf_range(-0.14, 0.18))
		add_child(puff)
		_shelf_dust_puffs.append(puff)


func _step_ending2_cutscene(delta: float) -> void:
	_cutscene_t += delta
	var am := get_node_or_null("/root/AudioManager")

	# Animate shelf dust puffs if spawned
	for i in _shelf_dust_puffs.size():
		var dp := _shelf_dust_puffs[i]
		if is_instance_valid(dp):
			dp.position.y += delta * 0.25
			dp.scale = dp.scale.lerp(Vector3.ONE * 0.01, minf(delta * 1.6, 1.0))

	# Phase 1 (0.0..1.85s): MIRROR REFLEX CALCULATION — camera frames live mirror reflection + dashed math lines!
	if _cutscene_t < 1.85:
		var u := clampf(_cutscene_t / 1.65, 0.0, 1.0)
		_redraw_calculation_dashed_lines(u)
		if _cutscene_cam:
			if _cutscene_t < 0.95:
				# Close-up on the real reflective mirror beside the stairs!
				_cutscene_cam.global_position = global_position + Vector3(0.42, 0.50, 1.32)
				_cutscene_cam.look_at(global_position + Vector3(1.35, 0.26, 2.24), Vector3.UP)
			else:
				# Pull back wide to show the full dashed mirror-bounce + parabolic calculation!
				var pu := clampf((_cutscene_t - 0.95) / 0.85, 0.0, 1.0)
				var cp := (global_position + Vector3(0.42, 0.50, 1.32)).lerp(global_position + Vector3(2.45, 1.35, 3.15), pu)
				_cutscene_cam.global_position = cp
				_cutscene_cam.look_at(global_position + Vector3(0.45, 0.95, 0.85), Vector3.UP)
		return

	# Spawn thick muscular tentacles at t = 1.85s to GRAB the Tin Can & HURL it!
	if _tentacle_meshes.is_empty():
		_spawn_realistic_tentacles()

	# Phase 2 (1.85..3.25s): TENTACLE GRABS CAN -> HURLS UP -> DUST EXPLOSION -> FLOWERPOT SMASHES PADLOCK!
	if _cutscene_t < 3.25:
		if _cutscene_t < 2.35:
			# Tentacle 0 snakes out, wraps around Tin Can & coils back!
			var gu := clampf((_cutscene_t - 1.85) / 0.50, 0.0, 1.0)
			var can_pos := Vector3(0.32, 0.14, 0.95)
			if gu > 0.55:
				var cu := (gu - 0.55) / 0.45
				can_pos = can_pos.lerp(Vector3(0.45, 0.42, 0.72), cu)
			_update_tentacle_curve(0, can_pos, minf(gu * 1.8, 1.0), 0.12)
			_update_tentacle_curve(1, Vector3(-0.18, 0.14, 0.35), 0.35, 0.08)
			_update_tentacle_curve(2, Vector3(0.18, 0.14, 0.30), 0.30, 0.08)
			if _throw_can_mesh and is_instance_valid(_throw_can_mesh):
				_throw_can_mesh.position = can_pos
		elif _cutscene_t < 2.80:
			# Tentacle whips upward and HURLS the Tin Can along the calculated arc into the Flowerpot shelf!
			var hu := clampf((_cutscene_t - 2.35) / 0.45, 0.0, 1.0)
			var start_p := Vector3(0.45, 0.42, 0.72)
			var ctrl_p := Vector3(0.55, 2.35, 0.95)
			var end_p := Vector3(0.0, 1.85, 0.20)
			var cur_can := (1.0 - hu) * (1.0 - hu) * start_p + 2.0 * (1.0 - hu) * hu * ctrl_p + hu * hu * end_p
			_update_tentacle_curve(0, Vector3(0.38, 0.75, 0.65), 0.75, 0.16)
			if _throw_can_mesh and is_instance_valid(_throw_can_mesh):
				_throw_can_mesh.position = cur_can
				_throw_can_mesh.rotation.x += delta * 18.0
		else:
			# Shelf HIT! Dust cloud puffs explode + Flowerpot tumbles down onto Padlock!
			if not _shelf_hit_in_cut:
				_shelf_hit_in_cut = true
				if _calc_lines_mesh and is_instance_valid(_calc_lines_mesh):
					_calc_lines_mesh.visible = false
				if _throw_can_mesh and is_instance_valid(_throw_can_mesh):
					_throw_can_mesh.visible = false
				_spawn_shelf_impact_dust()
				if am and am.has_method("play_sfx_2d"):
					am.play_sfx_2d("grab_impact", 1.5, 1.25)
				if is_inside_tree() and get_tree():
					for pot_n in get_tree().get_nodes_in_group("basement_vent_flowerpot"):
						if pot_n is Node3D:
							(pot_n as Node3D).visible = false
			var fu := clampf((_cutscene_t - 2.80) / 0.42, 0.0, 1.0)
			if _falling_pot_mesh and is_instance_valid(_falling_pot_mesh):
				_falling_pot_mesh.position.y = lerpf(1.85, 0.36, fu * fu)
				_falling_pot_mesh.rotation.z = fu * 1.6
		if _cutscene_cam:
			_cutscene_cam.global_position = global_position + Vector3(2.35, 1.25, 2.95)
			_cutscene_cam.look_at(global_position + Vector3(0.15, 0.95, 0.35), Vector3.UP)
		return

	# Padlock SHATTERS at t = 3.25s!
	if not _padlock_smashed_in_cut:
		_padlock_smashed_in_cut = true
		if _padlock_node: _padlock_node.visible = false
		if _bars_root: _bars_root.visible = false
		if _falling_pot_mesh and is_instance_valid(_falling_pot_mesh): _falling_pot_mesh.visible = false
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("grab_impact", 2.8, 0.85)
		_play_svs_cue("you_tentacle_not_a_rat", false)

	# Phase 3 (3.25..5.25s): Muscular Tentacles surge across alley & SMASH Kitchen Loose Vent + Betrayal!
	var vent_local := to_local(LOOSE_VENT_WORLD)
	var mouse_local := to_local(_mouse.global_position if (_mouse and is_instance_valid(_mouse)) else Vector3(-4.2, 0.2, -14.6))

	if _cutscene_t < 4.55:
		var u2 := clampf((_cutscene_t - 3.25) / 1.15, 0.0, 1.0)
		_update_tentacle_curve(0, vent_local + Vector3(-0.18, 0.0, 0.0), u2, 0.32)
		_update_tentacle_curve(1, vent_local + Vector3(0.22, 0.12, 0.0), u2, 0.36)
		_update_tentacle_curve(2, Vector3(0.2, 0.25, 1.2), u2 * 0.45, 0.16)
		if _cutscene_cam:
			var cp := Vector3(lerpf(-5.4, -3.5, u2), lerpf(1.45, 1.55, u2), lerpf(-13.8, -15.4, u2))
			_cutscene_cam.global_position = cp
			_cutscene_cam.look_at(Vector3(-2.6, 0.50, -13.2), Vector3.UP)
		if _cutscene_t >= 4.25 and not _vent_smashed_in_cut:
			_vent_smashed_in_cut = true
			if _alley_intro and is_instance_valid(_alley_intro) and _alley_intro.has_method("force_break_vent_from_monster"):
				_alley_intro.call("force_break_vent_from_monster")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("grab_impact", 3.5, 0.65)
		return

	if _cutscene_t < 5.45:
		var u3 := clampf((_cutscene_t - 4.55) / 0.85, 0.0, 1.0)
		_update_tentacle_curve(0, vent_local, 1.0 - u3 * 0.35, 0.28)
		_update_tentacle_curve(1, mouse_local + Vector3(0.2, 0.20, 0.0), u3 * 0.82, 0.30)
		_update_tentacle_curve(2, mouse_local + Vector3(-0.1, 0.28, 0.0), u3 * 0.90, 0.34)
		if _cutscene_cam:
			_cutscene_cam.global_position = Vector3(-2.2, 1.25, -13.9)
			_cutscene_cam.look_at(Vector3(-4.5, 0.38, -14.8), Vector3.UP)
		return

	# Phase 4 (5.45..7.85s): HEROIC RESCUE — Ông Tí Già leaps in (tent stays home!) creating HUGE comic fight dust cloud!
	if not _rat_jumped_in_cut:
		_rat_jumped_in_cut = true
		if _old_rat_npc and is_instance_valid(_old_rat_npc) and _old_rat_npc.has_method("enter_heroic_fight_mode"):
			_old_rat_npc.call("enter_heroic_fight_mode", Vector3(-4.85, 0.0, -15.25))
		_play_svs_cue("old_rat_hurry_rescue", false)
		if am and am.has_method("play_sfx_2d"):
			am.play_sfx_2d("grab_impact", 2.0, 1.15)

	_animate_tentacles_idle()
	if _cutscene_t >= 7.85:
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
	for m in _tentacle_meshes:
		if is_instance_valid(m):
			m.queue_free()
	_tentacle_meshes.clear()
	_tentacle_imms.clear()


func _cleanup_ending2_props() -> void:
	_cleanup_tentacles_only()
	if _throw_can_mesh and is_instance_valid(_throw_can_mesh):
		_throw_can_mesh.queue_free()
	_throw_can_mesh = null
	if _falling_pot_mesh and is_instance_valid(_falling_pot_mesh):
		_falling_pot_mesh.queue_free()
	_falling_pot_mesh = null
	if _calc_lines_mesh and is_instance_valid(_calc_lines_mesh):
		_calc_lines_mesh.queue_free()
	_calc_lines_mesh = null
	_calc_lines_imm = null
	for dp in _shelf_dust_puffs:
		if is_instance_valid(dp):
			dp.queue_free()
	_shelf_dust_puffs.clear()
