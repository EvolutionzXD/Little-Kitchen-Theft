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

const OLD_RAT_TEX_PATH := "res://assets/sprites/old_alley_rat_idle.png"
const FALLBACK_RAT_TEX := preload("res://assets/sprites/mouse_8dir.png")
const INWARD_OUTLINE_SHADER := preload("res://shaders/sprite_ink_outline.gdshader")

@export var interact_radius: float = 2.45

var _mouse: MouseController = null
var _alley_intro: Node = null
var _sprite: Sprite3D = null
var _prompt_lbl: Label3D = null
var _bubble_lbl: Label3D = null
var _alert_lbl: Label3D = null

var _anim_time: float = 0.0
var _talk_anim_timer: float = 0.0
var _bubble_timer: float = 0.0
var _has_talked: bool = false
var _intro_line_idx: int = 0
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
	# Cozy cardboard nest + warm tiny lantern glow beneath Ông Tí Già
	var nest_mi := MeshInstance3D.new()
	var nest_box := BoxMesh.new()
	nest_box.size = Vector3(0.68, 0.14, 0.54)
	nest_mi.mesh = nest_box
	nest_mi.position = Vector3(0.0, 0.07, 0.0)
	var nest_mat := StandardMaterial3D.new()
	nest_mat.albedo_color = Color(0.46, 0.34, 0.22)
	nest_mat.roughness = 0.92
	nest_mi.material_override = nest_mat
	add_child(nest_mi)

	var warm_light := OmniLight3D.new()
	warm_light.position = Vector3(0.0, 0.55, 0.25)
	warm_light.light_color = Color(1.0, 0.80, 0.44)
	warm_light.light_energy = 1.15
	warm_light.omni_range = 3.2
	warm_light.shadow_enabled = false
	add_child(warm_light)

	# 2D Hand-Drawn Sprite3D (Y-billboard) matching MousePlayer's ink-outline look
	_sprite = Sprite3D.new()
	_sprite.name = "OldRatSprite"
	_sprite.position = Vector3(0.0, 0.14, 0.0)
	_sprite.offset = Vector2(0.0, 120.0)
	_sprite.pixel_size = 0.00175
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.alpha_scissor_threshold = 0.45
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.modulate = Color(0.92, 0.88, 0.82, 1.0)

	var tex: Texture2D = null
	if ResourceLoader.exists(OLD_RAT_TEX_PATH):
		tex = load(OLD_RAT_TEX_PATH) as Texture2D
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
		_has_2x2_sheet = false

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

	# Gentle breathing / talking animation
	if _sprite:
		var breath := sin(_anim_time * 2.6) * 0.025
		_sprite.scale = Vector3(1.0 - breath * 0.4, 1.0 + breath, 1.0)
		if _has_2x2_sheet:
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
