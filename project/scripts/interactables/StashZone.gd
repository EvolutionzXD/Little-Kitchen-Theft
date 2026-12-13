extends Area3D
class_name StashZone
## Safe food collection drop-off zone near the Back Door Exit.
## Dragging or pushing HeavyFoodItem (Royal Cheese) here secures it and awards +3 Food safely.

signal item_stashed(item_name: String, food_value: int)
signal prompt_requested(text: String, duration: float)

@export var zone_name: String = "Vùng Tập Kết Đồ Ăn"


func _ready() -> void:
	collision_layer = 8
	collision_mask = 3
	add_to_group("stash_zones")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 0.7, 1.6)
		col.shape = box
		add_child(col)

	_build_visuals()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _build_visuals() -> void:
	if get_node_or_null("StashPad") != null:
		return
	var pad := MeshInstance3D.new()
	pad.name = "StashPad"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.45, 0.02, 1.45)
	pad.mesh = bm
	pad.position = Vector3(0.0, -0.23, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.20, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.72, 0.14)
	mat.emission_energy_multiplier = 0.85
	pad.material_override = mat
	add_child(pad)

	var label := Label3D.new()
	label.text = "TẬP KẾT"
	label.position = Vector3(0.0, 0.25, 0.0)
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(1.0, 0.90, 0.38, 0.92)
	add_child(label)


func _on_body_entered(body: Node3D) -> void:
	if body is HeavyFoodItem:
		secure_item(body as HeavyFoodItem)


func secure_item(item: HeavyFoodItem) -> bool:
	if item == null or item.is_secured:
		return false
	item.mark_secured(global_position)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("secure_royal_cheese"):
		gm.secure_royal_cheese(item.food_weight, item.food_value)
	item_stashed.emit(item.item_name, item.food_value)
	prompt_requested.emit("🧀 ĐÃ TẬP KẾT %s AN TOÀN (+%d Thức ăn)! Giờ tìm đường thoát!" % [item.item_name.to_upper(), item.food_value], 4.8)
	return true
