extends Node3D
class_name KitchenDoor
## Reusable restaurant door with a 0.28m mouse crawl gap underneath and automatic swing-open for Chef AI.

signal door_opened(door_name: String)
signal door_closed(door_name: String)

@export var door_name: String = "Cửa Bếp"
@export var door_width: float = 1.4
@export var door_height: float = 2.32
@export var door_thickness: float = 0.12
@export var mouse_gap_height: float = 0.28
@export var is_locked: bool = false
@export var open_angle_deg: float = 95.0
@export var open_speed: float = 5.5
@export var auto_close_delay: float = 2.4
@export var door_color: Color = Color(0.42, 0.26, 0.16, 1.0)

@onready var hinge_pivot: Node3D = $HingePivot
@onready var door_panel: CSGBox3D = $HingePivot/DoorPanel
@onready var chef_detector: Area3D = $ChefDetector

var is_open: bool = false
var _target_angle_rad: float = 0.0
var _close_timer: float = 0.0
var _chefs_in_zone: int = 0


func _ready() -> void:
	_rebuild_door_geometry()
	if chef_detector:
		chef_detector.body_entered.connect(_on_detector_body_entered)
		chef_detector.body_exited.connect(_on_detector_body_exited)


func _rebuild_door_geometry() -> void:
	if door_panel == null:
		return
	door_panel.size = Vector3(door_width, door_height, door_thickness)
	# Hinge at local x = -door_width * 0.5; panel extends to +X; bottom sits at mouse_gap_height
	hinge_pivot.position = Vector3(-door_width * 0.5, 0.0, 0.0)
	door_panel.position = Vector3(door_width * 0.5, mouse_gap_height + door_height * 0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = door_color
	door_panel.material = mat


func _physics_process(delta: float) -> void:
	if hinge_pivot:
		hinge_pivot.rotation.y = lerpf(hinge_pivot.rotation.y, _target_angle_rad, minf(open_speed * delta, 1.0))

	if is_open and _chefs_in_zone <= 0:
		_close_timer -= delta
		if _close_timer <= 0.0:
			close_door()


func open_door(swing_sign: float = 1.0) -> void:
	if is_locked:
		return
	var was_open := is_open
	is_open = true
	_close_timer = auto_close_delay
	_target_angle_rad = deg_to_rad(open_angle_deg * (1.0 if swing_sign >= 0.0 else -1.0))
	if door_panel:
		door_panel.use_collision = false
	if not was_open:
		door_opened.emit(door_name)


func close_door() -> void:
	if not is_open:
		return
	is_open = false
	_target_angle_rad = 0.0
	if door_panel:
		door_panel.use_collision = true
	door_closed.emit(door_name)


func _on_detector_body_entered(body: Node3D) -> void:
	if body is ChefController or body.collision_layer & 4:
		_chefs_in_zone += 1
		if not is_locked:
			# Swing away from the Chef's approach side
			var local_pos := to_local(body.global_position)
			var swing_sign := -1.0 if local_pos.z >= 0.0 else 1.0
			open_door(swing_sign)


func _on_detector_body_exited(body: Node3D) -> void:
	if body is ChefController or body.collision_layer & 4:
		_chefs_in_zone = maxi(_chefs_in_zone - 1, 0)
		if _chefs_in_zone == 0:
			_close_timer = auto_close_delay
