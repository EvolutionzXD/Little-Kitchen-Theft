extends Node3D
class_name AlleyPaperProp
## ============================================================================
## AlleyPaperProp — Physical 3D 2-Sided Banana Yellowprint / Monster Plan Sheet
## ============================================================================
## Tossed out in a parabolic arc with a glowing golden afterimage trail!
## - "banana_yellowprint": rectangular thin sheet, outer side = yellow speckled
##   banana skin, inner top side = creamy banana peel etched with Yellowprint!
## - "monster_plan": torn grimy scrap paper slid out of the basement vent!
## Pressing [E] opens the fullscreen viewer (with [E / B / Esc] to close).
## ============================================================================

@export var paper_kind: String = "banana_yellowprint"
@export var image_path: String = "res://assets/ui/banana_blueprint.jpg"
@export var interact_radius: float = 0.85

var is_open: bool = false
var _mouse: MouseController = null
var _prompt_lbl: Label3D = null
var _ui_layer: CanvasLayer = null
var _overlay: Control = null
var _in_range_best: bool = false
var _toggle_cooldown: float = 0.0
var _you_commented: bool = false

# Parabolic toss + golden afterimage trail state
var _tossing: bool = false
var _vel: Vector3 = Vector3.ZERO
var _trail_pts: Array[Vector3] = []
var _trail_imm: ImmediateMesh = null
var _trail_inst: MeshInstance3D = null
var _trail_fade: float = 0.0


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func _ready() -> void:
	add_to_group("paper_viewers")
	_build_visuals()
	_build_golden_trail()
	_build_viewer_ui()


func launch_with_golden_trail(world_start: Vector3, launch_vel: Vector3) -> void:
	global_position = world_start
	_vel = launch_vel
	_tossing = true
	_trail_pts.clear()
	_trail_pts.append(world_start)
	_trail_fade = 1.0
	if _trail_inst:
		_trail_inst.visible = true


func _build_visuals() -> void:
	var sheet_w := 0.38 if paper_kind == "banana_yellowprint" else 0.34
	var sheet_d := 0.25 if paper_kind == "banana_yellowprint" else 0.24

	if paper_kind == "banana_yellowprint":
		# Outer/bottom face: rich golden-yellow banana skin with brown spots
		var mat_outer := StandardMaterial3D.new()
		mat_outer.albedo_color = Color(0.92, 0.76, 0.16)
		mat_outer.roughness = 0.62
		var outer_mi := MeshInstance3D.new()
		var ob := BoxMesh.new()
		ob.size = Vector3(sheet_w, 0.010, sheet_d)
		outer_mi.mesh = ob
		outer_mi.position = Vector3(0.0, 0.005, 0.0)
		outer_mi.material_override = mat_outer
		add_child(outer_mi)

		# Inner/top face: pale creamy banana peel displaying the etched Yellowprint!
		var mat_inner := StandardMaterial3D.new()
		mat_inner.albedo_color = Color(1.0, 0.96, 0.80)
		mat_inner.roughness = 0.72
		if ResourceLoader.exists(image_path):
			mat_inner.albedo_texture = load(image_path) as Texture2D
		var inner_mi := MeshInstance3D.new()
		var iq := QuadMesh.new()
		iq.size = Vector2(sheet_w - 0.016, sheet_d - 0.016)
		inner_mi.mesh = iq
		inner_mi.position = Vector3(0.0, 0.012, 0.0)
		inner_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		inner_mi.material_override = mat_inner
		add_child(inner_mi)
	else:
		# Torn parchment scrap paper for Monster's scribbled plan
		var mat_paper := StandardMaterial3D.new()
		mat_paper.albedo_color = Color(0.92, 0.88, 0.78)
		mat_paper.roughness = 0.88
		if ResourceLoader.exists(image_path):
			mat_paper.albedo_texture = load(image_path) as Texture2D
		var paper_mi := MeshInstance3D.new()
		var pq := QuadMesh.new()
		pq.size = Vector2(sheet_w, sheet_d)
		paper_mi.mesh = pq
		paper_mi.position = Vector3(0.0, 0.012, 0.0)
		paper_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		paper_mi.material_override = mat_paper
		add_child(paper_mi)

	_prompt_lbl = Label3D.new()
	_prompt_lbl.text = "[E] Xem"
	_prompt_lbl.font_size = 30
	_prompt_lbl.pixel_size = 0.0028
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.modulate = Color(1.0, 0.92, 0.56, 0.95)
	_prompt_lbl.outline_size = 6
	_prompt_lbl.position = Vector3(0.0, 0.24, 0.0)
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)


func _build_golden_trail() -> void:
	_trail_imm = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 0.88, 0.34, 0.88)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.80, 0.22)
	mat.emission_energy_multiplier = 1.4
	_trail_inst = MeshInstance3D.new()
	_trail_inst.top_level = true
	_trail_inst.mesh = _trail_imm
	_trail_inst.material_override = mat
	_trail_inst.visible = false
	add_child(_trail_inst)


func _build_viewer_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 16
	add_child(_ui_layer)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_ui_layer.add_child(_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.78)
	_overlay.add_child(dim)

	var tr := TextureRect.new()
	tr.anchor_left = 0.12; tr.anchor_right = 0.88
	tr.anchor_top = 0.10; tr.anchor_bottom = 0.85
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(image_path):
		tr.texture = load(image_path) as Texture2D
	_overlay.add_child(tr)

	var hint := Label.new()
	hint.anchor_left = 0.15; hint.anchor_right = 0.85
	hint.anchor_top = 0.88; hint.anchor_bottom = 0.94
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76, 0.92))
	hint.text = "[E / Esc / Space]"
	_overlay.add_child(hint)


func _set_open(open_now: bool) -> void:
	is_open = open_now
	_toggle_cooldown = 0.22
	if _overlay:
		_overlay.visible = open_now
	if _prompt_lbl and open_now:
		_prompt_lbl.visible = false
	if _mouse and is_instance_valid(_mouse):
		_mouse.set_physics_process(not open_now)
		if open_now:
			_mouse.velocity = Vector3.ZERO
	# Trigger You's commentary on first view of Yellowprint / Monster Plan!
	if open_now and not _you_commented:
		_you_commented = true
		if is_inside_tree() and get_tree() != null:
			var svs := get_tree().get_first_node_in_group("subconscious_voice")
			if svs and svs.has_method("play_cue"):
				var cue := "you_banana_yellowprint" if paper_kind == "banana_yellowprint" else "you_monster_plan_mirror_can"
				svs.call("play_cue", cue, false)


func _unhandled_input(event: InputEvent) -> void:
	if _toggle_cooldown > 0.0:
		if is_open and event is InputEventKey:
			var vp_c := get_viewport()
			if vp_c: vp_c.set_input_as_handled()
		return
	if is_open:
		if event is InputEventKey and event.pressed and not event.echo:
			var vp := get_viewport()
			if vp: vp.set_input_as_handled()
			var kc := (event as InputEventKey).physical_keycode
			if kc in [KEY_E, KEY_B, KEY_SPACE, KEY_ENTER, KEY_ESCAPE] or event.is_action_pressed("interact") or event.is_action_pressed("pause"):
				_set_open(false)
		elif event is InputEventMouseButton and event.pressed:
			var vp2 := get_viewport()
			if vp2: vp2.set_input_as_handled()
			_set_open(false)
		return
	if _in_range_best and not _tossing and event.is_action_pressed("interact"):
		var vp3 := get_viewport()
		if vp3: vp3.set_input_as_handled()
		_set_open(true)


func _process(delta: float) -> void:
	if _toggle_cooldown > 0.0:
		_toggle_cooldown = maxf(_toggle_cooldown - delta, 0.0)
	if _tossing:
		_vel.y -= 9.8 * delta
		global_position += _vel * delta
		rotation.y += delta * 4.5
		_trail_pts.append(global_position + Vector3(0.0, 0.03, 0.0))
		if _trail_pts.size() > 18:
			_trail_pts.pop_front()
		if global_position.y <= 0.015:
			global_position.y = 0.015
			_tossing = false
			_vel = Vector3.ZERO
	elif _trail_fade > 0.0:
		_trail_fade = maxf(_trail_fade - delta * 2.2, 0.0)
		if _trail_fade <= 0.0 and _trail_inst:
			_trail_inst.visible = false

	if _trail_inst and _trail_inst.visible:
		_redraw_golden_trail()

	if _tossing or is_open or _mouse == null or not is_instance_valid(_mouse) or not _mouse.visible:
		_in_range_best = false
		if _prompt_lbl:
			_prompt_lbl.visible = false
		return

	var dist := Vector2(_mouse.global_position.x - global_position.x, _mouse.global_position.z - global_position.z).length()
	var in_range := dist <= interact_radius and InteractableBase.report_prompt_candidate(self, dist)
	_in_range_best = in_range
	if _prompt_lbl:
		if in_range:
			var am := get_node_or_null("/root/AudioManager")
			var raw_p: String = str(am.call("tr_pair", "[E] Xem", "[E] View")) if (am and am.has_method("tr_pair")) else "[E] Xem"
			_prompt_lbl.text = str(am.call("format_prompt_text", raw_p)) if (am and am.has_method("format_prompt_text")) else raw_p
		_prompt_lbl.visible = in_range


func _redraw_golden_trail() -> void:
	_trail_imm.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	_trail_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _trail_pts.size()
	for i in n:
		var u := float(i) / float(n - 1)
		var w := lerpf(0.01, 0.075, u) * _trail_fade
		var a := u * 0.85 * _trail_fade
		var c := Color(1.0, 0.90, 0.36, a)
		var p := _trail_pts[i]
		_trail_imm.surface_set_color(c)
		_trail_imm.surface_add_vertex(p + Vector3(0.0, w, 0.0))
		_trail_imm.surface_set_color(c)
		_trail_imm.surface_add_vertex(p - Vector3(0.0, w, 0.0))
	_trail_imm.surface_end()
