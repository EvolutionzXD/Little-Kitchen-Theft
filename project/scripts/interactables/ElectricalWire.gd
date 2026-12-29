extends Node3D
class_name ElectricalWire
## Overhead curved wire (Path3D + CSGPolygon3D) supporting walkable bridges, periodic spark hazards, and chewable distraction switches.

enum WireType {
	WALKABLE_BRIDGE,
	SPARK_HAZARD,
	CHEWABLE_SWITCH,
}

signal prompt_changed(prompt_text: String)
signal wire_spark_triggered(origin: Vector3)
signal wire_chewed(wire: ElectricalWire)

@export var wire_type: WireType = WireType.WALKABLE_BRIDGE
@export var start_point: Vector3 = Vector3(0.0, 0.0, 0.0)
@export var end_point: Vector3 = Vector3(3.0, 0.0, 0.0)
@export var sag_amount: float = 0.25
@export var walkable_width: float = 0.26
@export var segment_count: int = 10
@export var end_overlap: float = 0.18
@export var end_surface_lift: float = 0.02
@export var heavy_weight_limit: float = 2.5

@export_group("Spark Hazard")
@export var spark_on_time: float = 1.4
@export var spark_off_time: float = 2.0
@export var spark_noise_radius: float = 14.0
@export var spark_noise_loudness: float = 3.0
@export var spark_knockback_speed: float = 3.6

@export_group("Chewable Switch")
@export var chew_duration: float = 1.6
@export var distraction_noise_radius: float = 14.0
@export var distraction_noise_loudness: float = 2.8
@export var target_light_path: NodePath

@onready var wire_path: Path3D = $WirePath
@onready var wire_mesh: CSGPolygon3D = $WirePath/WireMesh
@onready var walkable_body: StaticBody3D = $WalkableBody
@onready var hazard_area: Area3D = $HazardArea
@onready var spark_light: OmniLight3D = $SparkLight
@onready var spark_mesh: MeshInstance3D = $SparkMesh
@onready var interact_area: Area3D = $InteractArea

var is_sparking: bool = false
var is_chewed: bool = false
var _spark_timer: float = 0.0
var _chew_progress: float = 0.0
var _chew_noise_tick: float = 0.0
var _player_in_hazard: MouseController = null
var _player_in_interact: MouseController = null


func _ready() -> void:
	if walkable_body:
		walkable_body.add_to_group("camera_ignore")
		# Layer 6 (CameraIgnore = 32) + Layer 7 (HighTier = 64) for mouse footing without blocking 3.0m Chef
		walkable_body.collision_layer = 96
		walkable_body.collision_mask = 0

	rebuild_wire_geometry()
	_configure_mode()

	if hazard_area:
		hazard_area.body_entered.connect(_on_hazard_body_entered)
		hazard_area.body_exited.connect(_on_hazard_body_exited)
	if interact_area:
		interact_area.body_entered.connect(_on_interact_body_entered)
		interact_area.body_exited.connect(_on_interact_body_exited)


func get_world_endpoints() -> Dictionary:
	return {
		"start": to_global(start_point),
		"end": to_global(end_point),
	}


func rebuild_wire_geometry() -> void:
	if wire_path == null:
		return

	var curve := Curve3D.new()
	var mid := (start_point + end_point) * 0.5 + Vector3(0.0, -absf(sag_amount), 0.0)
	curve.add_point(start_point, Vector3.ZERO, (mid - start_point) * 0.45)
	curve.add_point(mid, (start_point - mid) * 0.35, (end_point - mid) * 0.35)
	curve.add_point(end_point, (mid - end_point) * 0.45, Vector3.ZERO)
	curve.bake_interval = 0.15
	wire_path.curve = curve

	if wire_mesh:
		wire_mesh.use_collision = false
		wire_mesh.path_node = wire_path.get_path()

	if walkable_body:
		for child in walkable_body.get_children():
			child.queue_free()

		var total_len := maxf(curve.get_baked_length(), 0.2)
		var count := maxi(segment_count, 4)
		var seg_step := total_len / float(count)

		for i in count:
			var d0 := float(i) * seg_step
			var d1 := float(i + 1) * seg_step
			var p0 := curve.sample_baked(d0)
			var p1 := curve.sample_baked(d1)
			var center := (p0 + p1) * 0.5
			var seg_vec := p1 - p0
			var seg_len := maxf(seg_vec.length(), 0.08)

			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(walkable_width, 0.055, seg_len + 0.04)
			col.shape = box

			var forward := seg_vec.normalized()
			var up_ref := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			var right := up_ref.cross(forward).normalized()
			var seg_up := forward.cross(right).normalized()
			col.transform = Transform3D(Basis(right, seg_up, forward), center)
			walkable_body.add_child(col)

		if wire_type != WireType.CHEWABLE_SWITCH:
			var h_vec := Vector3(end_point.x - start_point.x, 0.0, end_point.z - start_point.z)
			if h_vec.length() > 0.05:
				var h_dir := h_vec.normalized()
				var pad_right := Vector3.UP.cross(h_dir).normalized()
				var pad_basis := Basis(pad_right, Vector3.UP, h_dir)
				var pad_size := Vector3(maxf(walkable_width + 0.04, 0.28), 0.04, end_overlap + 0.14)

				var start_pad := CollisionShape3D.new()
				start_pad.name = "StartPad"
				var start_box := BoxShape3D.new()
				start_box.size = pad_size
				start_pad.shape = start_box
				start_pad.transform = Transform3D(
					pad_basis,
					start_point - h_dir * (end_overlap * 0.5) + Vector3(0.0, end_surface_lift - 0.02, 0.0)
				)
				walkable_body.add_child(start_pad)

				var end_pad := CollisionShape3D.new()
				end_pad.name = "EndPad"
				var end_box := BoxShape3D.new()
				end_box.size = pad_size
				end_pad.shape = end_box
				end_pad.transform = Transform3D(
					pad_basis,
					end_point + h_dir * (end_overlap * 0.5) + Vector3(0.0, end_surface_lift - 0.02, 0.0)
				)
				walkable_body.add_child(end_pad)

	var mid_pos := curve.sample_baked(curve.get_baked_length() * 0.5)
	if spark_light:
		spark_light.position = mid_pos + Vector3(0.0, 0.08, 0.0)
	if spark_mesh:
		spark_mesh.position = mid_pos
	if hazard_area:
		var span := end_point - start_point
		var span_len := maxf(span.length(), 0.4)
		var dir := span.normalized() if span.length_squared() > 0.0001 else Vector3.FORWARD
		var up_h := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		var right_h := up_h.cross(dir).normalized()
		var seg_up_h := dir.cross(right_h).normalized()
		hazard_area.transform = Transform3D(Basis(right_h, seg_up_h, dir), mid_pos)
		var haz_col := hazard_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if haz_col and haz_col.shape is BoxShape3D:
			var hbox := haz_col.shape.duplicate() as BoxShape3D
			hbox.size = Vector3(0.32, 0.34, span_len)
			haz_col.shape = hbox
	if interact_area:
		interact_area.position = start_point.lerp(end_point, 0.2)


func _configure_mode() -> void:
	is_sparking = (wire_type == WireType.SPARK_HAZARD)
	_spark_timer = spark_on_time if is_sparking else 0.0

	if hazard_area:
		hazard_area.monitoring = (wire_type == WireType.SPARK_HAZARD or wire_type == WireType.WALKABLE_BRIDGE)
	if interact_area:
		interact_area.monitoring = (wire_type == WireType.CHEWABLE_SWITCH)

	_sync_spark_visuals()


func _physics_process(delta: float) -> void:
	if is_chewed:
		return

	if wire_type == WireType.SPARK_HAZARD:
		_spark_timer -= delta
		if _spark_timer <= 0.0:
			is_sparking = not is_sparking
			_spark_timer = spark_on_time if is_sparking else spark_off_time
			_sync_spark_visuals()
			if is_sparking and _player_in_hazard != null:
				_shock_player(_player_in_hazard)
	elif wire_type == WireType.CHEWABLE_SWITCH and _player_in_interact != null:
		if Input.is_action_pressed("interact"):
			advance_chew(delta)
		elif _chew_progress > 0.0:
			_chew_progress = maxf(_chew_progress - delta * 0.5, 0.0)


func advance_chew(delta: float) -> bool:
	if is_chewed or wire_type != WireType.CHEWABLE_SWITCH:
		return false

	_chew_progress = minf(_chew_progress + delta, chew_duration)
	_chew_noise_tick += delta
	var pct := clampf((_chew_progress / maxf(chew_duration, 0.01)) * 100.0, 0.0, 100.0)
	var am_ew1 := get_node_or_null("/root/AudioManager")
	var pct_i := int(roundf(pct))
	prompt_changed.emit(str(am_ew1.call("tr_pair", "Đang gặm dây công tắc... %d%%" % pct_i, "Chewing power wire... %d%%" % pct_i)) if (am_ew1 and am_ew1.has_method("tr_pair")) else ("Đang gặm dây công tắc... %d%%" % pct_i))

	if _chew_noise_tick >= 0.45:
		_chew_noise_tick = 0.0
		var bus := get_node_or_null("/root/SoundEventBus")
		if bus and bus.has_method("emit_sound"):
			bus.emit_sound(global_position, 5.5, 1.3, "wire_chew")

	if _chew_progress >= chew_duration:
		complete_chew()
		return true
	return false


func complete_chew() -> void:
	if is_chewed:
		return
	is_chewed = true
	if wire_mesh:
		wire_mesh.visible = false
	for child in walkable_body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true

	if not target_light_path.is_empty():
		var light := get_node_or_null(target_light_path) as Light3D
		if light:
			light.visible = false

	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(global_position, distraction_noise_radius, distraction_noise_loudness, "wire_distraction")

	var am_ew2 := get_node_or_null("/root/AudioManager")
	prompt_changed.emit(str(am_ew2.call("tr_pair", "Đã gặm đứt dây! Đèn tắt & Đầu bếp bị đánh lạc hướng!", "Wire chewed! Lights out & the Chef is distracted!")) if (am_ew2 and am_ew2.has_method("tr_pair")) else "Đã gặm đứt dây! Đèn tắt & Đầu bếp bị đánh lạc hướng!")
	wire_chewed.emit(self)


func trigger_spark_now() -> void:
	if wire_type != WireType.SPARK_HAZARD:
		return
	is_sparking = true
	_spark_timer = spark_on_time
	_sync_spark_visuals()
	if _player_in_hazard != null:
		_shock_player(_player_in_hazard)


func _shock_player(mouse: MouseController) -> void:
	if mouse == null or is_chewed:
		return
	var away := mouse.global_position - (global_position + (start_point + end_point) * 0.5)
	away.y = 0.0
	if away.length_squared() < 0.001:
		away = Vector3(1.0, 0.0, 0.0)
	away = away.normalized()
	mouse.velocity = Vector3(away.x * spark_knockback_speed, 2.2, away.z * spark_knockback_speed)

	var bus := get_node_or_null("/root/SoundEventBus")
	if bus and bus.has_method("emit_sound"):
		bus.emit_sound(mouse.global_position, spark_noise_radius, spark_noise_loudness, "wire_spark")

	var am_ew3 := get_node_or_null("/root/AudioManager")
	prompt_changed.emit(str(am_ew3.call("tr_pair", "Bị giật điện trên dây! Tạo tiếng ồn lớn!", "Shocked by the live wire! Made a loud noise!")) if (am_ew3 and am_ew3.has_method("tr_pair")) else "Bị giật điện trên dây! Tạo tiếng ồn lớn!")
	wire_spark_triggered.emit(mouse.global_position)


func _sync_spark_visuals() -> void:
	var active := wire_type == WireType.SPARK_HAZARD and is_sparking and not is_chewed
	if spark_light:
		spark_light.visible = active
	if spark_mesh:
		spark_mesh.visible = active


func _on_hazard_body_entered(body: Node3D) -> void:
	if body is MouseController:
		_player_in_hazard = body as MouseController
		if wire_type == WireType.WALKABLE_BRIDGE:
			var gm := get_node_or_null("/root/GameManager")
			if gm and float(gm.get("carried_weight")) >= heavy_weight_limit:
				var am_ew4 := get_node_or_null("/root/AudioManager")
				var cw := float(gm.get("carried_weight"))
				prompt_changed.emit(str(am_ew4.call("tr_pair", "Đang mang đồ nặng (%.1fkg) — cẩn thận dây võng!" % cw, "Carrying heavy load (%.1fkg) — watch the sagging wire!" % cw)) if (am_ew4 and am_ew4.has_method("tr_pair")) else ("Đang mang đồ nặng (%.1fkg) — cẩn thận dây võng!" % cw))
		elif wire_type == WireType.SPARK_HAZARD and is_sparking:
			_shock_player(_player_in_hazard)


func _on_hazard_body_exited(body: Node3D) -> void:
	if body == _player_in_hazard:
		_player_in_hazard = null
		if wire_type != WireType.CHEWABLE_SWITCH:
			prompt_changed.emit("")


func _on_interact_body_entered(body: Node3D) -> void:
	if body is MouseController and wire_type == WireType.CHEWABLE_SWITCH and not is_chewed:
		_player_in_interact = body as MouseController
		var am_ew5 := get_node_or_null("/root/AudioManager")
		prompt_changed.emit(str(am_ew5.call("tr_pair", "[Giữ E] Gặm đứt dây điện đánh lạc hướng", "[Hold E] Chew wire to distract")) if (am_ew5 and am_ew5.has_method("tr_pair")) else "[Giữ E] Gặm đứt dây điện đánh lạc hướng")


func _on_interact_body_exited(body: Node3D) -> void:
	if body == _player_in_interact:
		_player_in_interact = null
		prompt_changed.emit("")
