extends Node3D
class_name RoomDoor
## House of Mouse stylized doorway (1.3m wide, 2.4m top height with configurable bottom crawl gap)
## that swings smoothly away from approaching Chef AI in any state without blocking NavMesh paths.

signal door_state_changed(is_open: bool)

@export_range(0.0, 0.50, 0.01) var bottom_gap_height: float = 0.0:
	set(value):
		bottom_gap_height = clampf(value, 0.0, 0.50)
		if is_node_ready():
			_apply_door_style()

@export var door_top_height: float = 2.40:
	set(value):
		door_top_height = maxf(value, bottom_gap_height + 0.6)
		if is_node_ready():
			_apply_door_style()

@export var door_width: float = 1.80:
	set(value):
		door_width = clampf(value, 1.0, 3.0)
		if is_node_ready():
			_apply_door_style()

@export var is_double_swing: bool = false:
	set(value):
		is_double_swing = value
		if is_node_ready():
			_apply_door_style()

@export var open_angle_deg: float = 90.0
@export var tween_duration: float = 0.35
@export var close_delay: float = 2.2
@export var door_sound_radius: float = 12.0
@export var door_sound_loudness: float = 2.0
@export var chef_only: bool = true
@export var is_jammed: bool = false

var is_smashed: bool = false

@onready var hinge_left: Node3D = $HingePivotLeft
@onready var hinge_right: Node3D = $HingePivotRight
@onready var leaf_left: AnimatableBody3D = $HingePivotLeft/DoorLeafLeft
@onready var leaf_right: AnimatableBody3D = $HingePivotRight/DoorLeafRight
@onready var left_collision: CollisionShape3D = $HingePivotLeft/DoorLeafLeft/CollisionShape3D
@onready var right_collision: CollisionShape3D = $HingePivotRight/DoorLeafRight/CollisionShape3D
@onready var left_visual_single: Node3D = $HingePivotLeft/DoorLeafLeft/SingleVisual
@onready var left_visual_double: Node3D = $HingePivotLeft/DoorLeafLeft/DoubleVisual
@onready var right_visual_double: Node3D = $HingePivotRight/DoorLeafRight/DoubleVisual
@onready var front_detector: Area3D = $FrontDetector
@onready var back_detector: Area3D = $BackDetector
@onready var audio_player: AudioStreamPlayer3D = $AudioStreamPlayer3D

var is_open: bool = false
var current_swing_dir: float = -1.0

var _front_bodies: Array[Node3D] = []
var _back_bodies: Array[Node3D] = []
var _excepted_bodies: Array[PhysicsBody3D] = []
var _close_timer: float = 0.0
var _active_tween: Tween = null
var _smash_debris: Array[Node] = []


func _ready() -> void:
	add_to_group("room_doors")
	if name == "Door_Restroom_Right":
		is_jammed = true
	_apply_door_style()
	if front_detector:
		front_detector.body_entered.connect(_on_front_body_entered)
		front_detector.body_exited.connect(_on_front_body_exited)
	if back_detector:
		back_detector.body_entered.connect(_on_back_body_entered)
		back_detector.body_exited.connect(_on_back_body_exited)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_door):
		gm.run_reset.connect(reset_door)


func reset_door() -> void:
	is_smashed = false
	is_jammed = (name == "Door_Restroom_Right")
	is_open = false
	_close_timer = 0.0
	_front_bodies.clear()
	_back_bodies.clear()
	_clear_all_pass_exceptions()
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null
	for d in _smash_debris:
		if is_instance_valid(d):
			d.queue_free()
	_smash_debris.clear()
	if leaf_left:
		leaf_left.visible = true
		leaf_left.collision_layer = 1
		leaf_left.collision_mask = 0
	if leaf_right:
		leaf_right.visible = is_double_swing
		leaf_right.collision_layer = 1 if is_double_swing else 0
		leaf_right.collision_mask = 0
	if left_collision:
		left_collision.disabled = false
	if right_collision:
		right_collision.disabled = not is_double_swing
	if hinge_left:
		hinge_left.rotation_degrees.y = 0.0
	if hinge_right:
		hinge_right.rotation_degrees.y = 0.0
	_apply_door_style()


func _process(delta: float) -> void:
	_prune_invalid(_front_bodies)
	_prune_invalid(_back_bodies)
	if is_open and not is_smashed and _front_bodies.is_empty() and _back_bodies.is_empty():
		_close_timer -= delta
		if _close_timer <= 0.0:
			_close_door()


func play_door_bang_hit() -> void:
	## Heavy pounding impact against a jammed/closed wooden door (visual rattle + deep 3D thud SFX!).
	if is_smashed:
		return
	if hinge_left:
		var tw := create_tween()
		tw.tween_property(hinge_left, "rotation_degrees:y", 6.5, 0.06).set_trans(Tween.TRANS_SINE)
		tw.tween_property(hinge_left, "rotation_degrees:y", -4.0, 0.07).set_trans(Tween.TRANS_SINE)
		tw.tween_property(hinge_left, "rotation_degrees:y", 0.0, 0.08).set_trans(Tween.TRANS_SINE)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("door_bang", global_position, 22.0, 4.0, 0.02, randf_range(0.86, 1.06))
		am.play_sfx_3d("prop_crash", global_position, 18.0, -3.0, 0.02, randf_range(0.58, 0.72))
	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, 16.0, 2.6, "door_bang")


func smash_door_open() -> void:
	# Violently shatters a jammed door into flying wooden splinters (used when nauseous Chef busts Men's WC!)
	if is_smashed:
		return
	is_jammed = false
	is_smashed = true
	is_open = true
	if leaf_left:
		leaf_left.visible = false
		leaf_left.collision_layer = 0
		leaf_left.collision_mask = 0
	if leaf_right:
		leaf_right.visible = false
		leaf_right.collision_layer = 0
		leaf_right.collision_mask = 0
	if left_collision:
		left_collision.disabled = true
	if right_collision:
		right_collision.disabled = true

	# Immediately carve this smashed doorway open on Chef's 2D A* pathfinder grid!
	if is_inside_tree() and get_tree() != null:
		var chef := get_tree().get_first_node_in_group("chef")
		if chef != null and "_grid_pathfinder" in chef and chef._grid_pathfinder != null and chef._grid_pathfinder.has_method("carve_door"):
			chef._grid_pathfinder.carve_door(self)

	# Jagged broken wood stubs anchored directly into the left & right doorframe jambs (no floating planks!)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.42, 0.25, 0.12)
	wood_mat.roughness = 0.85
	var jamb_x := door_width * 0.50 - 0.06
	var stubs := [
		{ "pos": Vector3(-jamb_x, 0.42, 0.0), "sz": Vector3(0.14, 0.34, 0.07), "rot": Vector3(0, 0, -6) },
		{ "pos": Vector3(-jamb_x, 1.52, 0.0), "sz": Vector3(0.12, 0.30, 0.07), "rot": Vector3(0, 0, 8) },
		{ "pos": Vector3(jamb_x, 1.05, 0.0),  "sz": Vector3(0.13, 0.32, 0.07), "rot": Vector3(0, 0, -9) },
	]
	for st in stubs:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = st["sz"] as Vector3
		mi.mesh = bm
		mi.position = st["pos"] as Vector3
		mi.rotation_degrees = st["rot"] as Vector3
		mi.material_override = wood_mat
		add_child(mi)
		_smash_debris.append(mi)

	# Burst of flying wooden planks & dust particles!
	var p := CPUParticles3D.new()
	p.position = Vector3(0.0, 1.2, 0.0)
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = 22
	p.lifetime = 1.15
	p.direction = Vector3(0.0, 0.35, 1.0)
	p.spread = 58.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.5
	p.gravity = Vector3(0.0, -9.8, 0.0)
	var shard_m := BoxMesh.new()
	shard_m.size = Vector3(0.22, 0.06, 0.08)
	shard_m.material = wood_mat
	p.mesh = shard_m
	add_child(p)
	p.emitting = true
	_smash_debris.append(p)

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_crash", global_position, 22.0, 4.0, 0.05, 0.72)
	door_state_changed.emit(true)


func _apply_door_style() -> void:
	var leaf_height := maxf(door_top_height - bottom_gap_height, 0.5)
	var leaf_center_y := bottom_gap_height + leaf_height * 0.5
	var half_w := door_width * 0.5

	var door_frame := get_node_or_null("DoorFrame")
	if door_frame:
		var left_jamb := door_frame.get_node_or_null("LeftJamb") as Node3D
		if left_jamb:
			left_jamb.position.x = -(half_w + 0.05)
		var right_jamb := door_frame.get_node_or_null("RightJamb") as Node3D
		if right_jamb:
			right_jamb.position.x = half_w + 0.05
		var trim_top := door_frame.get_node_or_null("BrassTrimTop") as CSGBox3D
		if trim_top:
			trim_top.size.x = door_width + 0.18
		var thresh := door_frame.get_node_or_null("CrawlThresholdMarker") as CSGBox3D
		if thresh:
			thresh.size.x = door_width
		var arch_l := door_frame.get_node_or_null("DecoArchL") as Node3D
		if arch_l:
			arch_l.position.x = -half_w * 0.52
		var arch_r := door_frame.get_node_or_null("DecoArchR") as Node3D
		if arch_r:
			arch_r.position.x = half_w * 0.52

	if hinge_left:
		hinge_left.position.x = -half_w
	if hinge_right:
		hinge_right.position.x = half_w

	if left_visual_single:
		left_visual_single.visible = not is_double_swing
		var panel := left_visual_single.get_node_or_null("Panel") as CSGBox3D
		if panel:
			panel.size = Vector3(door_width, leaf_height, 0.08)
			panel.position = Vector3(half_w, leaf_center_y, 0.0)
		var brass_inlay := left_visual_single.get_node_or_null("BrassInlay") as CSGBox3D
		var inner_inset := left_visual_single.get_node_or_null("InnerInset") as CSGBox3D
		var inlay_h := clampf(leaf_height - 0.36, 0.3, 1.75)
		if brass_inlay:
			brass_inlay.size = Vector3(maxf(door_width - 0.20, 0.4), inlay_h, 0.095)
			brass_inlay.position = Vector3(half_w, leaf_center_y + 0.04, 0.0)
		if inner_inset:
			inner_inset.size = Vector3(maxf(door_width - 0.30, 0.3), maxf(inlay_h - 0.1, 0.2), 0.1)
			inner_inset.position = Vector3(half_w, leaf_center_y + 0.04, 0.0)
		var knob := left_visual_single.get_node_or_null("Knob") as CSGCylinder3D
		if knob:
			knob.position.x = maxf(door_width - 0.16, 0.4)
			knob.position.y = maxf(bottom_gap_height + 0.72, 1.1)

	var leaf_w := half_w - 0.01
	if left_visual_double:
		left_visual_double.visible = is_double_swing
		var panel_l := left_visual_double.get_node_or_null("PanelL") as CSGBox3D
		if panel_l:
			panel_l.size = Vector3(leaf_w, leaf_height, 0.07)
			panel_l.position = Vector3(leaf_w * 0.5, leaf_center_y, 0.0)
		var push_l := left_visual_double.get_node_or_null("PushPlateL") as CSGBox3D
		if push_l:
			push_l.position.x = leaf_w * 0.72
			push_l.position.y = maxf(bottom_gap_height + 0.72, 1.12)
		var ring_l := left_visual_double.get_node_or_null("PortholeRingL") as Node3D
		if ring_l:
			ring_l.position.x = leaf_w * 0.5
		var glass_l := left_visual_double.get_node_or_null("PortholeGlassL") as Node3D
		if glass_l:
			glass_l.position.x = leaf_w * 0.5

	if right_visual_double:
		right_visual_double.visible = is_double_swing
		var panel_r := right_visual_double.get_node_or_null("PanelR") as CSGBox3D
		if panel_r:
			panel_r.size = Vector3(leaf_w, leaf_height, 0.07)
			panel_r.position = Vector3(-leaf_w * 0.5, leaf_center_y, 0.0)
		var push_r := right_visual_double.get_node_or_null("PushPlateR") as CSGBox3D
		if push_r:
			push_r.position.x = -leaf_w * 0.72
			push_r.position.y = maxf(bottom_gap_height + 0.72, 1.12)
		var ring_r := right_visual_double.get_node_or_null("PortholeRingR") as Node3D
		if ring_r:
			ring_r.position.x = -leaf_w * 0.5
		var glass_r := right_visual_double.get_node_or_null("PortholeGlassR") as Node3D
		if glass_r:
			glass_r.position.x = -leaf_w * 0.5

	if hinge_right:
		hinge_right.visible = is_double_swing
	if right_collision:
		right_collision.disabled = not is_double_swing
		if right_collision.shape is BoxShape3D:
			var rbox := right_collision.shape.duplicate() as BoxShape3D
			rbox.size = Vector3(leaf_w, leaf_height, 0.07)
			right_collision.shape = rbox
			right_collision.position = Vector3(-leaf_w * 0.5, leaf_center_y, 0.0)

	if left_collision and left_collision.shape is BoxShape3D:
		var box := left_collision.shape.duplicate() as BoxShape3D
		if is_double_swing:
			box.size = Vector3(leaf_w, leaf_height, 0.07)
			left_collision.position = Vector3(leaf_w * 0.5, leaf_center_y, 0.0)
		else:
			box.size = Vector3(door_width, leaf_height, 0.08)
			left_collision.position = Vector3(half_w, leaf_center_y, 0.0)
		left_collision.shape = box

	for det in [front_detector, back_detector]:
		if det:
			var dcol := det.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if dcol and dcol.shape is BoxShape3D:
				var dbox := dcol.shape.duplicate() as BoxShape3D
				dbox.size.x = door_width + 0.6
				dcol.shape = dbox


func _is_valid_opener(body: Node3D) -> bool:
	if body == null:
		return false
	if chef_only:
		return (body.collision_layer & 4) != 0 or body is ChefController
	return (body.collision_layer & 4) != 0 or body is ChefController or body is MouseController


func _set_chef_pass_exception(body: Node3D, allow_pass: bool) -> void:
	if not (body is PhysicsBody3D):
		return
	var phys := body as PhysicsBody3D
	if allow_pass:
		if not _excepted_bodies.has(phys):
			_excepted_bodies.append(phys)
		if leaf_left:
			phys.add_collision_exception_with(leaf_left)
		if leaf_right:
			phys.add_collision_exception_with(leaf_right)
	else:
		_excepted_bodies.erase(phys)
		if is_instance_valid(phys):
			if leaf_left:
				phys.remove_collision_exception_with(leaf_left)
			if leaf_right:
				phys.remove_collision_exception_with(leaf_right)


func _clear_all_pass_exceptions() -> void:
	for phys in _excepted_bodies:
		if is_instance_valid(phys):
			if leaf_left:
				phys.remove_collision_exception_with(leaf_left)
			if leaf_right:
				phys.remove_collision_exception_with(leaf_right)
	_excepted_bodies.clear()


func _on_front_body_entered(body: Node3D) -> void:
	if is_jammed or is_smashed or not _is_valid_opener(body):
		return
	if not _front_bodies.has(body):
		_front_bodies.append(body)
	_set_chef_pass_exception(body, true)
	if not is_open:
		_open_door_away_from(true)
	else:
		_close_timer = close_delay


func _on_front_body_exited(body: Node3D) -> void:
	_front_bodies.erase(body)
	if not _back_bodies.has(body):
		_set_chef_pass_exception(body, false)
	if _front_bodies.is_empty() and _back_bodies.is_empty():
		_close_timer = close_delay


func _on_back_body_entered(body: Node3D) -> void:
	if is_jammed or is_smashed or not _is_valid_opener(body):
		return
	if not _back_bodies.has(body):
		_back_bodies.append(body)
	_set_chef_pass_exception(body, true)
	if not is_open:
		_open_door_away_from(false)
	else:
		_close_timer = close_delay


func _on_back_body_exited(body: Node3D) -> void:
	_back_bodies.erase(body)
	if not _front_bodies.has(body):
		_set_chef_pass_exception(body, false)
	if _front_bodies.is_empty() and _back_bodies.is_empty():
		_close_timer = close_delay


func _open_door_away_from(from_front: bool) -> void:
	# FrontDetector sits on +Z side -> swing door toward -Z (-1.0).
	# BackDetector sits on -Z side -> swing door toward +Z (+1.0).
	current_swing_dir = -1.0 if from_front else 1.0
	is_open = true
	_close_timer = close_delay

	var angle_rad := deg_to_rad(open_angle_deg)
	var target_left_y := -current_swing_dir * angle_rad
	var target_right_y := current_swing_dir * angle_rad
	_animate_hinges(target_left_y, target_right_y)
	_emit_door_audio_and_bus()
	door_state_changed.emit(true)


func _close_door() -> void:
	if not is_open:
		return
	is_open = false
	_clear_all_pass_exceptions()
	_animate_hinges(0.0, 0.0)
	_emit_door_audio_and_bus()
	door_state_changed.emit(false)


func _animate_hinges(target_left_y: float, target_right_y: float) -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	if not is_inside_tree():
		if hinge_left:
			hinge_left.rotation.y = target_left_y
		if hinge_right and is_double_swing:
			hinge_right.rotation.y = target_right_y
		return

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.set_trans(Tween.TRANS_CUBIC)
	_active_tween.set_ease(Tween.EASE_OUT)
	if hinge_left:
		_active_tween.tween_property(hinge_left, "rotation:y", target_left_y, tween_duration)
	if hinge_right and is_double_swing:
		_active_tween.tween_property(hinge_right, "rotation:y", target_right_y, tween_duration)


func _emit_door_audio_and_bus() -> void:
	if audio_player and audio_player.stream != null:
		audio_player.play()
	var sound_bus := get_node_or_null("/root/SoundEventBus")
	if sound_bus and sound_bus.has_method("emit_sound"):
		sound_bus.emit_sound(global_position, door_sound_radius, door_sound_loudness, "chef_door")


func force_open_door(from_front: bool = true) -> void:
	_open_door_away_from(from_front)
	_close_timer = 15.0


func force_close_door(slam: bool = false) -> void:
	is_open = false
	_clear_all_pass_exceptions()
	var prev_dur := tween_duration
	if slam:
		tween_duration = 0.12
	_animate_hinges(0.0, 0.0)
	tween_duration = prev_dur
	_emit_door_audio_and_bus()
	door_state_changed.emit(false)


func _prune_invalid(list: Array[Node3D]) -> void:
	for i in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[i]):
			list.remove_at(i)
