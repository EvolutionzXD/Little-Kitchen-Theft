extends Area3D
class_name CheeseCollectible
## Randomly spawned collectible cheese wedge using the canonical 3D cheese_wedge model.

const CHEESE_MODEL_PATH: String = "res://assets/models/cheese_wedge/scene.gltf"

signal prompt_requested(text: String, duration: float)
signal cheese_collected(cheese: CheeseCollectible, world_pos: Vector3)

@export var item_name: String = "Phô Mai Vàng"
@export var food_value: int = 1
@export var food_weight: float = 0.6
@export var food_grams: float = 10.0
@export var interact_radius: float = 0.95

var is_collected: bool = false
var _mouse: MouseController = null
var _showing_prompt: bool = false
var _visual_root: Node3D = null
var _bob_time: float = 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	add_to_group("random_cheese_collectibles")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var sph := SphereShape3D.new()
		sph.radius = 0.36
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
	if get_node_or_null("CheeseVisual") != null:
		return
	_visual_root = Node3D.new()
	_visual_root.name = "CheeseVisual"
	add_child(_visual_root)

	var model_scene := load(CHEESE_MODEL_PATH) as PackedScene if ResourceLoader.exists(CHEESE_MODEL_PATH) else null
	if model_scene != null:
		var model_inst := model_scene.instantiate() as Node3D
		if model_inst:
			model_inst.name = "CheeseWedgeModel"
			model_inst.position = Vector3(0.0, 0.07, 0.0)
			model_inst.scale = Vector3.ONE * 0.10
			_visual_root.add_child(model_inst)
	else:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.10
		cm.bottom_radius = 0.11
		cm.height = 0.10
		cm.radial_segments = 3
		mi.mesh = cm
		mi.position = Vector3(0.0, 0.05, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.85, 0.22)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.74, 0.16)
		mat.emission_energy_multiplier = 1.0
		mi.material_override = mat
		_visual_root.add_child(mi)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 0.18, 0.0)
	glow.light_color = Color(1.0, 0.84, 0.28)
	glow.light_energy = 0.45
	glow.omni_range = 1.4
	glow.set_meta("keep_on_in_blackout", true)
	_visual_root.add_child(glow)


func _process(delta: float) -> void:
	if is_collected:
		return
	if _visual_root:
		_bob_time += delta
		_visual_root.rotation.y += 0.9 * delta
		_visual_root.position.y = sin(_bob_time * 2.4) * 0.025

	if _mouse == null or not is_instance_valid(_mouse) or _mouse.is_caught or _mouse.is_struggling:
		_clear_prompt()
		return

	if _mouse.global_position.distance_to(global_position) <= interact_radius:
		_showing_prompt = true
		prompt_requested.emit("[E] Nhặt %s (+%d Thức ăn)" % [item_name, food_value], 0.0)
		if Input.is_action_just_pressed("interact"):
			collect()
	else:
		_clear_prompt()


func collect() -> bool:
	if is_collected:
		return false
	is_collected = true
	_clear_prompt()
	visible = false
	monitoring = false

	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("add_food"):
		gm.add_food(food_weight, food_value, food_grams)

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("food_pickup", -3.0, randf_range(0.95, 1.08))

	cheese_collected.emit(self, global_position)
	prompt_requested.emit("🧀 Đã nhặt %s! (+%d Thức ăn)" % [item_name, food_value], 1.8)
	return true


func _clear_prompt() -> void:
	if _showing_prompt:
		_showing_prompt = false
		prompt_requested.emit("", 0.0)


func _on_body_entered(body: Node3D) -> void:
	if not is_collected and body is MouseController:
		_mouse = body as MouseController


func _on_body_exited(body: Node3D) -> void:
	if body == _mouse:
		_clear_prompt()
