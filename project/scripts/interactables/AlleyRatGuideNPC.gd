extends Node3D
class_name AlleyRatGuideNPC
## ============================================================================
## AlleyRatGuideNPC — "Ông Tí Già" (Old Alley Rat Mentor in Act 0)
## ============================================================================
## Sits warmly near the North Alley entrance, eliminates player loneliness,
## warns about the mysterious Neighbor's Basement Creature Vent, and gives
## crystal-clear progressive hints for the Paint Can + Pebble Vent puzzle.
## ============================================================================

signal talked_once

const OLD_RAT_8DIR_PATH := "res://assets/sprites/old_alley_rat_8dir.png"
const OLD_RAT_TEX_PATH := "res://assets/sprites/old_alley_rat_idle.png"
const FALLBACK_RAT_TEX := preload("res://assets/sprites/mouse_8dir.png")
const INWARD_OUTLINE_SHADER := preload("res://shaders/sprite_ink_outline.gdshader")

@export var interact_radius: float = 2.45
@export var facing_angle_rad: float = 3.58  # ~205 deg: faces SW toward Mouse spawn in the alley

var _mouse: MouseController = null
var _alley_intro: Node = null
var _sprite: Sprite3D = null
var _warm_light: OmniLight3D = null
var _prompt_lbl: Label3D = null
var _bubble_lbl: Label3D = null
var _alert_lbl: Label3D = null

var _anim_time: float = 0.0
var _talk_anim_timer: float = 0.0
var _bubble_timer: float = 0.0
var _has_talked: bool = false
var _intro_line_idx: int = 0
var _is_8dir_sheet: bool = false
var _has_2x2_sheet: bool = false


func bind_context(mouse: MouseController, alley_intro: Node) -> void:
	_mouse = mouse
	_alley_intro = alley_intro


func _ready() -> void:
	_build_visuals()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_run_reset):
		gm.run_reset.connect(_on_run_reset)


func _on_run_reset() -> void:
	_has_talked = false
	_intro_line_idx = 0
	_talk_anim_timer = 0.0
	_bubble_timer = 0.0
	if _bubble_lbl:
		_bubble_lbl.visible = false
	if _alert_lbl:
		_alert_lbl.visible = true


func _build_visuals() -> void:
	# Cozy miniature Alley Rat Hideout: cardboard shelter + cloth cushion + flickering tin-can candle!
	var mat_cardboard := StandardMaterial3D.new()
	mat_cardboard.albedo_color = Color(0.44, 0.32, 0.20)
	mat_cardboard.roughness = 0.94

	var mat_cloth := StandardMaterial3D.new()
	mat_cloth.albedo_color = Color(0.42, 0.16, 0.14)
	mat_cloth.roughness = 0.92

	var mat_tin := StandardMaterial3D.new()
	mat_tin.albedo_color = Color(0.55, 0.56, 0.58)
	mat_tin.metallic = 0.72
	mat_tin.roughness = 0.38

	var mat_flame := StandardMaterial3D.new()
	mat_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_flame.albedo_color = Color(1.0, 0.86, 0.38)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(1.0, 0.72, 0.20)
	mat_flame.emission_energy_multiplier = 3.2

	# Base cardboard floor mat + cozy red rag cushion
	var nest_mi := MeshInstance3D.new()
	var nest_box := BoxMesh.new()
	nest_box.size = Vector3(0.92, 0.10, 0.74)
	nest_mi.mesh = nest_box
	nest_mi.position = Vector3(0.0, 0.05, 0.0)
	nest_mi.material_override = mat_cardboard
	add_child(nest_mi)

	var cushion := MeshInstance3D.new()
	var cush_cyl := CylinderMesh.new()
	cush_cyl.top_radius = 0.28
	cush_cyl.bottom_radius = 0.32
	cush_cyl.height = 0.07
	cushion.mesh = cush_cyl
	cushion.position = Vector3(0.0, 0.12, 0.0)
	cushion.material_override = mat_cloth
	add_child(cushion)

	# Tilted open cardboard shelter walls & roof leaning against the Kitchen wall (+Z)
	var back_wall := MeshInstance3D.new()
	var bw_box := BoxMesh.new()
	bw_box.size = Vector3(0.96, 0.68, 0.06)
	back_wall.mesh = bw_box
	back_wall.position = Vector3(0.0, 0.39, 0.36)
	back_wall.material_override = mat_cardboard
	add_child(back_wall)

	var roof_flap := MeshInstance3D.new()
	var rf_box := BoxMesh.new()
	rf_box.size = Vector3(1.02, 0.05, 0.76)
	roof_flap.mesh = rf_box
	roof_flap.position = Vector3(0.0, 0.72, 0.06)
	roof_flap.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
	roof_flap.material_override = mat_cardboard
	add_child(roof_flap)

	# Tiny warm tin-can candle lantern beside Ông Tí Già
	var tin := MeshInstance3D.new()
	var tin_cyl := CylinderMesh.new()
	tin_cyl.top_radius = 0.065
	tin_cyl.bottom_radius = 0.065
	tin_cyl.height = 0.11
	tin.mesh = tin_cyl
	tin.position = Vector3(-0.36, 0.15, -0.22)
	tin.material_override = mat_tin
	add_child(tin)

	var flame := MeshInstance3D.new()
	var fl_sph := SphereMesh.new()
	fl_sph.radius = 0.036
	fl_sph.height = 0.085
	flame.mesh = fl_sph
	flame.position = Vector3(-0.36, 0.24, -0.22)
	flame.material_override = mat_flame
	add_child(flame)

	_warm_light = OmniLight3D.new()
	_warm_light.position = Vector3(-0.34, 0.42, -0.22)
	_warm_light.light_color = Color(1.0, 0.78, 0.38)
	_warm_light.light_energy = 1.45
	_warm_light.omni_range = 3.8
	_warm_light.shadow_enabled = false
	add_child(_warm_light)

	# 2D Hand-Drawn Sprite3D (8-direction static Y-billboard just like MousePlayer!)
	_sprite = Sprite3D.new()
	_sprite.name = "OldRatSprite"
	_sprite.position = Vector3(0.0, 0.15, 0.0)
	_sprite.offset = Vector2(0.0, 120.0)
	_sprite.pixel_size = 0.00175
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
		_has_2x2_sheet = false
	else:
		var tex: Texture2D = load(OLD_RAT_TEX_PATH) as Texture2D if ResourceLoader.exists(OLD_RAT_TEX_PATH) else null
		if tex != null:
			_sprite.texture = tex
			_sprite.hframes = 2
			_sprite.vframes = 2
			_sprite.frame = 0
			_has_2x2_sheet = true
		else:
			_sprite.texture = FALLBACK_RAT_TEX
			_sprite.hframes = 4
			_sprite.vframes = 2
			_sprite.frame = 0
			_is_8dir_sheet = true

	var mat := ShaderMaterial.new()
	mat.shader = INWARD_OUTLINE_SHADER
	mat.set_shader_parameter("sprite_tex", _sprite.texture)
	mat.set_shader_parameter("inward_px", 1.85)
	mat.set_shader_parameter("modulate_color", _sprite.modulate)
	_sprite.material_override = mat
	add_child(_sprite)

	# Floating "!" quest indicator before first conversation
	_alert_lbl = Label3D.new()
	_alert_lbl.text = "!"
	_alert_lbl.font_size = 64
	_alert_lbl.pixel_size = 0.0048
	_alert_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_lbl.no_depth_test = true
	_alert_lbl.modulate = Color(1.0, 0.86, 0.25, 1.0)
	_alert_lbl.outline_modulate = Color(0.12, 0.07, 0.02, 1.0)
	_alert_lbl.outline_size = 10
	_alert_lbl.position = Vector3(0.0, 0.82, 0.0)
	add_child(_alert_lbl)

	# Interaction prompt "[E] Nói chuyện với Ông Tí Già"
	_prompt_lbl = Label3D.new()
	_prompt_lbl.font_size = 34
	_prompt_lbl.pixel_size = 0.0036
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.modulate = Color(1.0, 0.96, 0.84, 1.0)
	_prompt_lbl.outline_modulate = Color(0.05, 0.05, 0.06, 1.0)
	_prompt_lbl.outline_size = 8
	_prompt_lbl.position = Vector3(0.0, 0.68, 0.0)
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)

	# Diegetic floating speech bubble above Ông Tí Già
	_bubble_lbl = Label3D.new()
	_bubble_lbl.font_size = 30
	_bubble_lbl.pixel_size = 0.0034
	_bubble_lbl.width = 620.0
	_bubble_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_lbl.no_depth_test = true
	_bubble_lbl.modulate = Color(1.0, 0.94, 0.78, 1.0)
	_bubble_lbl.outline_modulate = Color(0.04, 0.04, 0.05, 1.0)
	_bubble_lbl.outline_size = 9
	_bubble_lbl.position = Vector3(0.0, 1.08, 0.0)
	_bubble_lbl.visible = false
	add_child(_bubble_lbl)


func _tr(vi: String, en: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi, en))
	return vi


func _process(delta: float) -> void:
	_anim_time += delta
	if _talk_anim_timer > 0.0:
		_talk_anim_timer = maxf(_talk_anim_timer - delta, 0.0)
	if _bubble_timer > 0.0:
		_bubble_timer = maxf(_bubble_timer - delta, 0.0)
		if _bubble_timer <= 0.0 and _bubble_lbl:
			_bubble_lbl.visible = false

	# Cozy candle flicker
	if _warm_light:
		_warm_light.light_energy = 1.38 + sin(_anim_time * 9.5) * 0.12 + cos(_anim_time * 16.0) * 0.06

	# 8-direction static billboard + gentle paper-3D breathing/talking squash
	if _sprite:
		var talk_bob := absf(sin(_anim_time * 10.0)) * 0.05 if _talk_anim_timer > 0.0 else 0.0
		var breath := sin(_anim_time * 2.6) * 0.022 + talk_bob
		_sprite.scale = Vector3(1.0 - breath * 0.4, 1.0 + breath, 1.0)
		if _is_8dir_sheet:
			_sprite.frame = _compute_8dir_sector()
		elif _has_2x2_sheet:
			if _talk_anim_timer > 0.0:
				_sprite.frame = 1 + (int(floor(_anim_time * 5.5)) % 3)
			else:
				_sprite.frame = 0 if sin(_anim_time * 1.4) > -0.6 else 1

	if _alert_lbl and _alert_lbl.visible:
		_alert_lbl.position.y = 0.82 + sin(_anim_time * 4.2) * 0.05

	if _mouse == null or not is_instance_valid(_mouse) or not _mouse.visible:
		if _prompt_lbl:
			_prompt_lbl.visible = false
		return

	var dist := global_position.distance_to(_mouse.global_position)
	var in_range := dist <= interact_radius
	if _prompt_lbl:
		_prompt_lbl.visible = in_range
		if in_range:
			_prompt_lbl.text = _tr("[E] Nói chuyện — Ông Tí Già", "[E] Talk — Old Rat Barnaby")

	if in_range and Input.is_action_just_pressed("interact"):
		_trigger_dialogue()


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


func _trigger_dialogue() -> void:
	var was_first := not _has_talked
	_has_talked = true
	if _alert_lbl:
		_alert_lbl.visible = false
	if was_first:
		talked_once.emit()

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("ui_click", -4.0, randf_range(0.95, 1.15))

	var line := _pick_progressive_line()
	_talk_anim_timer = 3.2
	_bubble_timer = 6.2
	if _bubble_lbl:
		_bubble_lbl.text = line
		_bubble_lbl.visible = true

	# Also mirror cleanly onto HUD prompt bar so it's readable from any angle
	if _alley_intro and is_instance_valid(_alley_intro) and _alley_intro.has_signal("prompt_requested"):
		_alley_intro.emit_signal("prompt_requested", line, 5.8)


func _pick_progressive_line() -> String:
	var cur_phase: int = 0
	var cur_weight: float = 0.0
	if _alley_intro and is_instance_valid(_alley_intro):
		cur_phase = int(_alley_intro.get("phase"))
		cur_weight = float(_alley_intro.get("_stored_weight"))

	# Phase 3+ = Vent is broken!
	if cur_phase >= 3:
		return _tr(
			"Ông Tí Già: \"Nắp thông gió bung rồi! Chui vào bếp mau kẻo lão Đầu Bếp ra thấy đó nhóc!\"",
			"Old Rat: \"The vent is busted open! Crawl into the kitchen fast before the Chef spots you!\""
		)

	# First 3 sequential intro/guide lines so player gets full story + basement warning + puzzle clarity
	if _intro_line_idx == 0:
		_intro_line_idx = 1
		return _tr(
			"Ông Tí Già: \"Chào tân binh! Đói bụng à? Trong bếp MAD KITCHEN đêm nay có mùi Phô Mai thơm nức mũi...\"",
			"Old Rat: \"Hey rookie! Hungry? Something smells heavenly inside MAD KITCHEN tonight...\""
		)
	if _intro_line_idx == 1:
		_intro_line_idx = 2
		return _tr(
			"Ông Tí Già: \"NHƯNG CẨN THẬN ô thông gió tầng hầm nhà bên cạnh! Thấy hai con mắt trắng dã trong bóng tối đó không? Lại gần là nó ngoạm tụt xuống luôn đấy!\"",
			"Old Rat: \"WATCH OUT for the neighbor's basement vent across the alley! See those two white eyes in the dark? Get too close and something drags you under!\""
		)
	if _intro_line_idx == 2:
		_intro_line_idx = 3
		return _tr(
			"Ông Tí Già: \"Muốn vào bếp: nhặt sỏi/đá bỏ đầy vào cái Lon Sơn trên kệ cao cho nặng trịch, rồi đẩy [E] cho nó rơi đập bung cửa thông gió nhà bếp!\"",
			"Old Rat: \"To break in: collect pebbles & stones, drop them [Q] into the Paint Can on the high ledge until heavy, then push [E] to smash the kitchen vent!\""
		)

	# Dynamic progress reminders after intro lines
	if cur_weight >= 5.0:
		return _tr(
			"Ông Tí Già: \"Cái lon sơn nặng trịch rồi đó! Leo lên đẩy [E] một phát là nắp thông gió bếp văng liền!\"",
			"Old Rat: \"That paint can is heavy enough now! Hop up and push [E] to smash the kitchen vent open!\""
		)
	var remaining := maxi(1, int(ceilf(5.0 - cur_weight)))
	return _tr(
		"Ông Tí Già: \"Bỏ thêm khoảng %d viên sỏi nữa vào Lon Sơn trên kệ nhé — nhớ né xa hai con mắt trắng dưới tầng hầm nhà bên cạnh!\"",
		"Old Rat: \"Drop about %d more pebble-weight into the Paint Can on the shelf — and stay clear of those white eyes in the neighbor's basement!\""
	) % remaining
