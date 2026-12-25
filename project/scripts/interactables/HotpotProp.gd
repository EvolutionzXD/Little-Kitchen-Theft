extends Node3D
## ============================================================================
## HotpotProp — Boiling Kitchen Hotpot (Trash Sabotage + Ending 5: Yummy)
## ============================================================================
## Sits on the Kitchen stove counter (Y = 1.00m).
## - Accepts ANY dropped CarryableItem (Pebble, Paper, Banana Peel, etc.) that
##   lands inside/on the pot rim -> consumes it, sets hotpot_sabotaged = true,
##   and turns the rich orange broth into bubbling toxic green soup!
## - If the Mouse accidentally falls into the boiling hotpot -> triggers
##   Ending 5: Yummy ("ENDING_5_YUMMY")!
## ============================================================================

signal hotpot_sabotaged_changed(sabotaged: bool)

const INK_OUTLINE_SHADER := preload("res://shaders/ink_outline.gdshader")

var hotpot_sabotaged: bool = false
var _broth_mat: StandardMaterial3D = null
var _bubbles: Array[MeshInstance3D] = []
var _bubble_phase: float = 0.0
var _triggered_yummy: bool = false
var _near_joke_played: bool = false


func _ready() -> void:
	add_to_group("kitchen_hotpot")
	_build_hotpot_mesh()
	_build_stove_counter_warning_hitbox()


func _build_stove_counter_warning_hitbox() -> void:
	## Dedicated Area3D hitbox sitting strictly ON TOP of the Kitchen stove counter (Kitchen side only!).
	## Prevents the "careful hot!" joke from ever firing through the wall while Mouse is in Storage!
	var area := Area3D.new()
	area.name = "StoveCounterWarningZone"
	area.collision_layer = 0
	area.collision_mask = 2 | 1
	area.monitoring = true
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.60, 0.85, 0.88)
	shape.shape = box
	# Offset +0.18 along +Z (into Kitchen) so the box never crosses the Kitchen<->Storage wall at Z = -6.5!
	shape.position = Vector3(0.0, 0.42, 0.18)
	area.add_child(shape)
	area.body_entered.connect(_on_stove_warning_body_entered)
	add_child(area)


func _on_stove_warning_body_entered(body: Node3D) -> void:
	if _near_joke_played or body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("player"):
		return
	# Extra safety guard: Mouse must be on the Kitchen side (Z > -6.30) and climbed up onto the stove counter (Y >= 0.85)
	if body.global_position.z <= -6.30 or body.global_position.y < 0.85:
		return
	_near_joke_played = true
	var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
	if svs == null and get_tree() and get_tree().root != null:
		svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
	if svs and svs.has_method("play_cue"):
		svs.call("play_cue", "hotpot_near_first_time", false)


func _build_hotpot_mesh() -> void:
	var outline := ShaderMaterial.new()
	outline.shader = INK_OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", Color(0.06, 0.04, 0.02, 1.0))
	outline.set_shader_parameter("outline_width", 0.015)

	var mat_copper := StandardMaterial3D.new()
	mat_copper.albedo_color = Color(0.76, 0.42, 0.20)
	mat_copper.roughness = 0.34
	mat_copper.metallic = 0.78
	mat_copper.next_pass = outline

	var mat_handle := StandardMaterial3D.new()
	mat_handle.albedo_color = Color(0.18, 0.16, 0.15)
	mat_handle.roughness = 0.55
	mat_handle.metallic = 0.65

	_broth_mat = StandardMaterial3D.new()
	_broth_mat.albedo_color = Color(0.92, 0.44, 0.12)
	_broth_mat.roughness = 0.22
	_broth_mat.emission_enabled = true
	_broth_mat.emission = Color(0.85, 0.34, 0.06)
	_broth_mat.emission_energy_multiplier = 0.45

	# Wide copper cauldron ring (hollow visual rim so mouse can visibly fall in!)
	var pot_wall := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.36
	pcyl.bottom_radius = 0.31
	pcyl.height = 0.34
	pcyl.radial_segments = 12
	pot_wall.mesh = pcyl
	pot_wall.position = Vector3(0.0, 0.17, 0.0)
	pot_wall.material_override = mat_copper
	add_child(pot_wall)

	# Side handles
	for sx in [-0.38, 0.38]:
		var h := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.09, 0.05, 0.14)
		h.mesh = hb
		h.position = Vector3(sx, 0.28, 0.0)
		h.material_override = mat_handle
		add_child(h)

	# Boiling broth surface near top of pot
	var broth := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.32
	bcyl.bottom_radius = 0.32
	bcyl.height = 0.04
	bcyl.radial_segments = 12
	broth.mesh = bcyl
	broth.position = Vector3(0.0, 0.33, 0.0)
	broth.material_override = _broth_mat
	add_child(broth)

	# 5 rising simmering soup bubbles
	for i in 5:
		var b := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.032 + float(i % 2) * 0.014
		bs.height = bs.radius * 2.0
		bs.radial_segments = 6
		bs.rings = 4
		b.mesh = bs
		var ang := float(i) * TAU / 5.0
		b.position = Vector3(cos(ang) * 0.14, 0.36, sin(ang) * 0.14)
		b.material_override = _broth_mat
		add_child(b)
		_bubbles.append(b)


func _process(delta: float) -> void:
	_bubble_phase += delta * (4.5 if hotpot_sabotaged else 2.6)
	for i in _bubbles.size():
		var b := _bubbles[i]
		if is_instance_valid(b):
			var wave := fmod(_bubble_phase + float(i) * 0.7, 1.0)
			b.position.y = 0.34 + wave * 0.14
			var s := sin(wave * PI) * 1.15
			b.scale = Vector3.ONE * maxf(s, 0.05)

	if not is_inside_tree() or get_tree() == null:
		return

	# 1. Detect ANY dropped CarryableItem (Pebble, Paper, Banana Peel, etc.) landing in the hotpot!
	for item in get_tree().get_nodes_in_group("carryable_items"):
		if not is_instance_valid(item) or not (item is Node3D):
			continue
		if "carry_state" in item and int(item.carry_state) in [1, 3, 4]:
			continue
		var ipos: Vector3 = (item as Node3D).global_position
		var dist_xz := Vector2(ipos.x - global_position.x, ipos.z - global_position.z).length()
		var dy := ipos.y - global_position.y
		if dist_xz <= 0.44 and dy >= -0.05 and dy <= 0.65:
			_consume_trash_into_hotpot(item)

	# 2. Detect Mouse accidentally falling INTO the boiling hotpot -> ENDING_5_YUMMY!
	if not _triggered_yummy:
		var mouse := get_tree().get_first_node_in_group("player") as Node3D
		if mouse != null and is_instance_valid(mouse):
			var mpos := mouse.global_position
			var mdist_xz := Vector2(mpos.x - global_position.x, mpos.z - global_position.z).length()
			var mdy := mpos.y - global_position.y
			if mdist_xz <= 0.30 and mdy >= 0.05 and mdy <= 0.42:
				_triggered_yummy = true
				var gm := get_node_or_null("/root/GameManager")
				if gm and gm.has_method("trigger_player_death"):
					gm.trigger_player_death("ENDING_5_YUMMY")


func _consume_trash_into_hotpot(item: Node) -> void:
	if is_instance_valid(item):
		if item.has_method("consume_item"):
			item.call("consume_item")
		else:
			item.queue_free()
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_3d"):
		am.play_sfx_3d("prop_push", global_position, 8.0, -2.0, 0.05, 0.85)
	if not hotpot_sabotaged:
		hotpot_sabotaged = true
		if _broth_mat != null:
			_broth_mat.albedo_color = Color(0.32, 0.72, 0.22)
			_broth_mat.emission = Color(0.24, 0.65, 0.14)
			_broth_mat.emission_energy_multiplier = 0.75
		hotpot_sabotaged_changed.emit(true)


func is_sabotaged() -> bool:
	return hotpot_sabotaged


func consume_sabotage_after_taste() -> void:
	hotpot_sabotaged = false
	if _broth_mat != null:
		_broth_mat.albedo_color = Color(0.92, 0.44, 0.12)
		_broth_mat.emission = Color(0.85, 0.34, 0.06)
		_broth_mat.emission_energy_multiplier = 0.45
	hotpot_sabotaged_changed.emit(false)


func reset_hotpot() -> void:
	_triggered_yummy = false
	_near_joke_played = false
	consume_sabotage_after_taste()
