extends Area3D
class_name HighShelfLoot
## High-shelf loot spot: 60% chance for super delicious food, 40% chance nothing good.

signal prompt_changed(prompt_text: String)
signal loot_interacted(message: String, was_delicious: bool)

@export_range(0.0, 1.0, 0.05) var delicious_chance: float = 0.60
@export var delicious_food_value: int = 2
@export var delicious_weight: float = 1.5
@export var delicious_item_name: String = "Phô mai Hoàng gia (Siêu ngon)"
@export var dull_item_name: String = "Vỏ hộp rỗng (Không có gì ngon)"

@onready var delicious_mesh: Node3D = get_node_or_null("DeliciousMesh") as Node3D
@onready var empty_mesh: Node3D = get_node_or_null("EmptyMesh") as Node3D

var is_delicious: bool = false
var is_consumed: bool = false
var _player_in_range: bool = false


func _ready() -> void:
	add_to_group("high_shelf_loots")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply_canonical_cheese_visual()
	roll_loot()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_loot):
		gm.run_reset.connect(reset_loot)


func reset_loot() -> void:
	_player_in_range = false
	roll_loot()


func _apply_canonical_cheese_visual() -> void:
	if delicious_mesh == null:
		return
	var cheese_gltf_path := "res://assets/models/cheese_wedge/scene.gltf"
	if not ResourceLoader.exists(cheese_gltf_path):
		return
	var model_scene := load(cheese_gltf_path) as PackedScene
	if model_scene == null:
		return
	var model_inst := model_scene.instantiate() as Node3D
	if model_inst == null:
		return
	model_inst.name = "CheeseWedgeModel"
	model_inst.scale = Vector3.ONE * 0.11
	if delicious_mesh is CSGBox3D:
		(delicious_mesh as CSGBox3D).size = Vector3(0.001, 0.001, 0.001)
	delicious_mesh.add_child(model_inst)


func roll_loot(forced_roll: float = -1.0) -> bool:
	var r := forced_roll if forced_roll >= 0.0 else randf()
	is_delicious = r < delicious_chance
	is_consumed = false
	_update_visuals()
	return is_delicious


func interact() -> String:
	if is_consumed:
		return "Kệ cao đã được kiểm tra."

	is_consumed = true
	var msg: String
	if is_delicious:
		var gm := get_node_or_null("/root/GameManager")
		if gm and gm.has_method("add_food"):
			var shelf_grams := float(gm.get("high_shelf_food_grams")) if gm.get("high_shelf_food_grams") != null else 20.0
			gm.add_food(delicious_weight, delicious_food_value, shelf_grams)
		msg = "Lấy được %s! (+%d đồ ăn)" % [delicious_item_name, delicious_food_value]
	else:
		msg = "Kệ cao: %s — không có gì ngon cả!" % dull_item_name

	_update_visuals()
	loot_interacted.emit(msg, is_delicious)
	if _player_in_range:
		prompt_changed.emit("")
	return msg


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range and not is_consumed and event.is_action_pressed("interact"):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		interact()


func _update_visuals() -> void:
	if delicious_mesh:
		delicious_mesh.visible = is_delicious and not is_consumed
	if empty_mesh:
		empty_mesh.visible = (not is_delicious) and not is_consumed


func _on_body_entered(body: Node3D) -> void:
	if body is MouseController:
		_player_in_range = true
		if not is_consumed:
			var am_hs := get_node_or_null("/root/AudioManager")
			prompt_changed.emit(str(am_hs.call("tr_pair", "[E] Kiểm tra / Lấy đồ trên kệ cao", "[E] Search / Grab high shelf loot")) if (am_hs and am_hs.has_method("tr_pair")) else "[E] Kiểm tra / Lấy đồ trên kệ cao")


func _on_body_exited(body: Node3D) -> void:
	if body is MouseController:
		_player_in_range = false
		prompt_changed.emit("")
