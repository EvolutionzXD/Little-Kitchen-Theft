extends Area3D
class_name BaitFoodProp
## Attractive morsel dropped near a MouseTrapProp by Chef AI at Annoyed Level 9+.
## Lures the player into collecting it with [E] unless they disarm the nearby trap first.

signal prompt_requested(text: String, duration: float)
signal bait_collected(world_pos: Vector3, grams: float)

@export var bait_name: String = "Mẩu Phô Mai Mồi"
@export var food_grams: float = 10.0
@export var food_value: int = 1
@export var food_weight: float = 0.5
@export var interact_radius: float = 0.72

var is_collected: bool = false
var _mouse: MouseController = null
var _showing_prompt: bool = false


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	add_to_group("bait_food_props")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var sph := SphereShape3D.new()
		sph.radius = 0.34
		col.shape = sph
		col.position = Vector3(0.0, 0.10, 0.0)
		add_child(col)

	_build_visuals()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func bind_mouse(mouse: MouseController) -> void:
	_mouse = mouse


func _build_visuals() -> void:
	if get_node_or_null("BaitVisual") != null:
		return
	var vis := Node3D.new()
	vis.name = "BaitVisual"
	add_child(vis)

	var cheese_gltf_path := "res://assets/models/cheese_wedge/scene.gltf"
	var model_scene := load(cheese_gltf_path) as PackedScene if ResourceLoader.exists(cheese_gltf_path) else null
	if model_scene != null:
		var cheese_model := model_scene.instantiate() as Node3D
		if cheese_model:
			cheese_model.name = "CheeseWedgeModel"
			cheese_model.position = Vector3(0.0, 0.05, 0.0)
			cheese_model.scale = Vector3.ONE * 0.085
			vis.add_child(cheese_model)
	else:
		var cheese_mat := StandardMaterial3D.new()
		cheese_mat.albedo_color = Color(1.0, 0.85, 0.22)
		cheese_mat.roughness = 0.32
		cheese_mat.emission_enabled = true
		cheese_mat.emission = Color(1.0, 0.75, 0.16)
		cheese_mat.emission_energy_multiplier = 1.15

		var morsel := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.09
		cm.bottom_radius = 0.10
		cm.height = 0.08
		cm.radial_segments = 3
		morsel.mesh = cm
		morsel.position = Vector3(0.0, 0.04, 0.0)
		morsel.material_override = cheese_mat
		vis.add_child(morsel)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 0.14, 0.0)
	glow.light_color = Color(1.0, 0.82, 0.28)
	glow.light_energy = 0.42
	glow.omni_range = 1.35
	glow.set_meta("keep_on_in_blackout", true)
	vis.add_child(glow)


func _process(_delta: float) -> void:
	if is_collected:
		_clear_prompt()
		return
	if _mouse == null or not is_instance_valid(_mouse) or _mouse.is_caught or _mouse.is_struggling:
		_clear_prompt()
		return
	if _mouse.global_position.distance_to(global_position) <= interact_radius:
		_showing_prompt = true
		var am_bf := get_node_or_null("/root/AudioManager")
		prompt_requested.emit(str(am_bf.call("tr_pair", "[E] Nhặt %s (+%.0fg)" % [bait_name, food_grams], "[E] Grab %s (+%.0fg)" % [bait_name, food_grams])) if (am_bf and am_bf.has_method("tr_pair")) else ("[E] Nhặt %s (+%.0fg)" % [bait_name, food_grams]), 0.0)
		if Input.is_action_just_pressed("interact"):
			collect()
	else:
		_clear_prompt()


func collect() -> bool:
	if is_collected:
		return false
	is_collected = true
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("add_food"):
		gm.add_food(food_weight, food_value, food_grams)
	_clear_prompt()
	bait_collected.emit(global_position, food_grams)
	queue_free()
	return true


func _clear_prompt() -> void:
	if _showing_prompt:
		_showing_prompt = false
		prompt_requested.emit("", 0.0)


func _on_body_entered(body: Node3D) -> void:
	if body is MouseController:
		_mouse = body as MouseController


func _on_body_exited(body: Node3D) -> void:
	if body == _mouse:
		_clear_prompt()
