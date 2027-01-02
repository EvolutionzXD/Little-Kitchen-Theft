extends Node3D
class_name BasementCreatureVent
## ============================================================================
## BasementCreatureVent — Neighbor's Basement Creature Hazard (Act 0)
## ============================================================================
## A recessed ground-level basement vent on the opposite neighbor's wall.
## Inside the pitch-black void sit TWO stark white eyes that blink and smoothly
## track the Mouse. Walking too close on the ground triggers a sudden pitch-black
## shadow arm/claw lunging out to snatch the Mouse into the darkness (instant death)!
## ============================================================================

@export var snatch_radius: float = 1.38
@export var max_ground_y: float = 0.48
@export var track_radius: float = 8.5

var _mouse: MouseController = null
var _act0_intro: Node = null

var _eye_pivot: Node3D = null
var _eye_l: MeshInstance3D = null
var _eye_r: MeshInstance3D = null
var _arm_pivot: Node3D = null

var _t: float = 0.0
var _blink_timer: float = 3.2
var _blink_dur: float = 0.0
var _snatching: bool = false
var _snatch_t: float = 0.0
var _snatch_start_mouse_pos: Vector3 = Vector3.ZERO
var _death_fired: bool = false
var _growl_cooldown: float = 0.0


func bind_context(mouse: MouseController, act0_intro: Node = null) -> void:
	_mouse = mouse
	_act0_intro = act0_intro


func _ready() -> void:
	_build_vent_and_creature()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(_on_run_reset):
		gm.run_reset.connect(_on_run_reset)


func _on_run_reset() -> void:
	_snatching = false
	_snatch_t = 0.0
	_death_fired = false
	_growl_cooldown = 0.0
	if _arm_pivot:
		_arm_pivot.visible = false
		_arm_pivot.position = Vector3(0.0, 0.24, -0.35)
		_arm_pivot.scale = Vector3.ONE
	if _eye_l:
		_eye_l.scale = Vector3.ONE
	if _eye_r:
		_eye_r.scale = Vector3.ONE


func _build_vent_and_creature() -> void:
	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.14, 0.14, 0.16)
	mat_iron.roughness = 0.72
	mat_iron.metallic = 0.55

	var mat_void := StandardMaterial3D.new()
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.albedo_color = Color(0.01, 0.01, 0.015, 1.0)

	var mat_eye := StandardMaterial3D.new()
	mat_eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_eye.albedo_color = Color(0.97, 0.98, 1.0, 1.0)
	mat_eye.emission_enabled = true
	mat_eye.emission = Color(0.95, 0.97, 1.0)
	mat_eye.emission_energy_multiplier = 1.65

	# Concrete basement window-well curb & eerie cold rim glow from deep underground
	var mat_stone := StandardMaterial3D.new()
	mat_stone.albedo_color = Color(0.24, 0.24, 0.26)
	mat_stone.roughness = 0.94

	var sill := _make_box(Vector3(1.66, 0.10, 0.42), mat_stone)
	sill.position = Vector3(0.0, 0.05, 0.14)
	add_child(sill)
	var lintel := _make_box(Vector3(1.66, 0.14, 0.34), mat_stone)
	lintel.position = Vector3(0.0, 0.72, 0.10)
	add_child(lintel)

	var eerie_glow := OmniLight3D.new()
	eerie_glow.position = Vector3(0.0, 0.28, 0.22)
	eerie_glow.light_color = Color(0.45, 0.58, 0.78)
	eerie_glow.light_energy = 0.65
	eerie_glow.omni_range = 2.4
	eerie_glow.shadow_enabled = false
	add_child(eerie_glow)

	# Heavy recessed basement vent frame facing +Z (out into the alley from Z = -16.82)
	var frame_top := _make_box(Vector3(1.42, 0.09, 0.22), mat_iron)
	frame_top.position = Vector3(0.0, 0.62, 0.06)
	add_child(frame_top)
	var frame_bot := _make_box(Vector3(1.42, 0.08, 0.24), mat_iron)
	frame_bot.position = Vector3(0.0, 0.04, 0.07)
	add_child(frame_bot)
	for sx in [-0.67, 0.67]:
		var side := _make_box(Vector3(0.09, 0.64, 0.22), mat_iron)
		side.position = Vector3(sx, 0.33, 0.06)
		add_child(side)

	# Pitch-black basement void opening
	var void_box := _make_box(Vector3(1.26, 0.52, 0.26), mat_void)
	void_box.position = Vector3(0.0, 0.33, -0.02)
	add_child(void_box)

	# Subtle dark stain on alley floor right in front of the vent (fair visual danger cue!)
	var mat_stain := StandardMaterial3D.new()
	mat_stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_stain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_stain.albedo_color = Color(0.02, 0.02, 0.03, 0.58)
	var stain := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 1.28
	scyl.bottom_radius = 1.28
	scyl.height = 0.01
	scyl.radial_segments = 20
	stain.mesh = scyl
	stain.material_override = mat_stain
	stain.position = Vector3(0.0, 0.012, 0.55)
	add_child(stain)

	# Rusty broken iron bars (middle bars snapped/bent outward so the arm can lunge through!)
	for bx in [-0.46, -0.24, 0.26, 0.48]:
		var bar := _make_box(Vector3(0.032, 0.54, 0.032), mat_iron)
		bar.position = Vector3(bx, 0.33, 0.13)
		if absf(bx) < 0.30:
			bar.rotation_degrees = Vector3(14.0, 0.0, -10.0 if bx < 0.0 else 12.0)
		add_child(bar)

	# Two stark white eyes peering from the darkness
	_eye_pivot = Node3D.new()
	_eye_pivot.position = Vector3(0.0, 0.31, 0.115)
	add_child(_eye_pivot)

	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.056
	eye_mesh.height = 0.088
	eye_mesh.radial_segments = 14
	eye_mesh.rings = 8

	_eye_l = MeshInstance3D.new()
	_eye_l.mesh = eye_mesh
	_eye_l.material_override = mat_eye
	_eye_l.position = Vector3(-0.145, 0.0, 0.0)
	_eye_pivot.add_child(_eye_l)

	_eye_r = MeshInstance3D.new()
	_eye_r.mesh = eye_mesh
	_eye_r.material_override = mat_eye
	_eye_r.position = Vector3(0.145, 0.0, 0.0)
	_eye_pivot.add_child(_eye_r)

	# Shadowy Pitch-Black Lunging Arm & 4-Fingered Claw (hidden inside void until snatch!)
	_arm_pivot = Node3D.new()
	_arm_pivot.position = Vector3(0.0, 0.24, -0.35)
	_arm_pivot.visible = false
	add_child(_arm_pivot)

	var forearm := _make_box(Vector3(0.22, 0.16, 1.45), mat_void)
	forearm.position = Vector3(0.0, 0.0, -0.45)
	_arm_pivot.add_child(forearm)

	var palm := _make_box(Vector3(0.32, 0.14, 0.28), mat_void)
	palm.position = Vector3(0.0, 0.0, 0.36)
	_arm_pivot.add_child(palm)

	for f_idx in 4:
		var fx: float = -0.12 + float(f_idx) * 0.08
		var finger := _make_box(Vector3(0.05, 0.06, 0.34), mat_void)
		finger.position = Vector3(fx, -0.02, 0.62)
		finger.rotation_degrees = Vector3(22.0, (fx * 35.0), 0.0)
		_arm_pivot.add_child(finger)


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


func _process(delta: float) -> void:
	_t += delta
	if _growl_cooldown > 0.0:
		_growl_cooldown = maxf(_growl_cooldown - delta, 0.0)

	if _snatching:
		_step_snatch_sequence(delta)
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

	if _mouse == null or not is_instance_valid(_mouse) or not _mouse.visible:
		return

	# Ignore while Act 0 cinematic cutscene is playing
	if _act0_intro == null and get_tree() and get_tree().current_scene:
		_act0_intro = get_tree().current_scene.get_node_or_null("Act0IntroSequence")
	if _act0_intro and is_instance_valid(_act0_intro) and (_act0_intro.get("_playing") == true):
		return

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.get("current_state") != null and int(gm.get("current_state")) == 3:
		return

	var mouth_world := global_position + Vector3(0.0, 0.24, 0.35)
	var to_mouse := _mouse.global_position - mouth_world
	var horiz_dist := Vector2(to_mouse.x, to_mouse.z).length()

	# Eyes smoothly track Mouse inside the dark vent!
	if _eye_pivot and horiz_dist <= track_radius:
		var target_x := clampf(to_mouse.x * 0.085, -0.32, 0.32)
		var target_y := clampf(0.31 + (to_mouse.y - 0.25) * 0.06, 0.22, 0.42)
		_eye_pivot.position.x = lerpf(_eye_pivot.position.x, target_x, minf(delta * 5.0, 1.0))
		_eye_pivot.position.y = lerpf(_eye_pivot.position.y, target_y, minf(delta * 5.0, 1.0))

		# Subtle tense warning sound when approaching within 3.2m
		if horiz_dist < 3.2 and _growl_cooldown <= 0.0:
			_growl_cooldown = 4.5
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_3d"):
				am.play_sfx_3d("footstep_heavy", global_position, -8.0, 0.55)

	# Instant-Snatch Hazard if Mouse walks too close on the ground!
	if horiz_dist <= snatch_radius and _mouse.global_position.y <= max_ground_y and to_mouse.z >= -0.35:
		_begin_snatch()


func _begin_snatch() -> void:
	_snatching = true
	_snatch_t = 0.0
	_death_fired = false
	_snatch_start_mouse_pos = _mouse.global_position

	# Freeze Mouse so it gets visibly yanked into the dark vent
	_mouse.set_physics_process(false)
	_mouse.velocity = Vector3.ZERO

	# Snap eyes wide open & unhide shadow arm
	if _eye_l: _eye_l.scale = Vector3(1.45, 1.55, 1.0)
	if _eye_r: _eye_r.scale = Vector3(1.45, 1.55, 1.0)
	if _arm_pivot:
		_arm_pivot.visible = true
		_arm_pivot.position = Vector3(0.0, 0.22, -0.25)

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("grab_impact", 2.0, 0.72)


func _step_snatch_sequence(delta: float) -> void:
	_snatch_t += delta
	var local_target := to_local(_snatch_start_mouse_pos)

	# 0.00..0.18s: Shadow arm lunges rapidly out to Mouse
	if _snatch_t < 0.18:
		var u := clampf(_snatch_t / 0.18, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		if _arm_pivot:
			_arm_pivot.position = Vector3(
				lerpf(0.0, local_target.x, ease_out),
				lerpf(0.24, maxf(local_target.y + 0.12, 0.16), ease_out),
				lerpf(-0.25, local_target.z - 0.35, ease_out)
			)
		return

	# 0.18..0.56s: Arm drags Mouse swiftly backward into the pitch-black basement vent!
	if _snatch_t < 0.56:
		var u2 := clampf((_snatch_t - 0.18) / 0.38, 0.0, 1.0)
		var ease_in := u2 * u2
		var drag_local := Vector3(
			lerpf(local_target.x, 0.0, ease_in),
			lerpf(maxf(local_target.y, 0.10), 0.20, ease_in),
			lerpf(local_target.z, -0.35, ease_in)
		)
		if _arm_pivot:
			_arm_pivot.position = drag_local + Vector3(0.0, 0.08, -0.25)
		if _mouse and is_instance_valid(_mouse):
			_mouse.global_position = to_global(drag_local)
			if u2 > 0.78:
				_mouse.visible = false
		return

	# 0.56s+: Trigger instant Game Over with custom Basement Creature death reason!
	if not _death_fired:
		_death_fired = true
		var gm := get_node_or_null("/root/GameManager")
		if gm and gm.has_method("trigger_death"):
			gm.trigger_death(_tr(
				"Bị thứ gì đó dưới tầng hầm nhà hàng xóm kéo tụt vào bóng tối...",
				"Dragged into the darkness beneath the neighbor's basement..."
			))
