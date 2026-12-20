extends RigidBody3D
class_name PushableProp
## Physics-driven kitchen prop (wooden step crate, spice jar, tin can, ceramic plate).
## Can be pushed by the mouse; falling/crashing emits loud noise on SoundEventBus to lure the Chef!

signal prop_crashed(world_pos: Vector3, prop_name: String)

@export var prop_display_name: String = "Đồ vật"
@export var push_mass: float = 1.4
@export var impact_speed_threshold: float = 1.25
@export var impact_noise_radius: float = 16.0
@export var impact_loudness: float = 3.0
@export var is_step_crate: bool = false
@export var max_crate_horiz_speed: float = 2.0
@export var max_prop_horiz_speed: float = 3.4
@export var max_upward_speed: float = 0.8

var _noise_cooldown: float = 0.0
var _last_speed: float = 0.0
var _spawn_grace: float = 0.6


func _ready() -> void:
	mass = maxf(push_mass, 0.35)
	collision_layer = 1
	collision_mask = 3
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp = 4.5 if is_step_crate else 1.5
	angular_damp = 6.0 if is_step_crate else 2.2
	if is_step_crate:
		# Keep step crates upright so the mouse can reliably push & jump on top of them
		axis_lock_angular_x = true
		axis_lock_angular_z = true
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _spawn_grace > 0.0:
		_spawn_grace = maxf(_spawn_grace - delta, 0.0)
	if _noise_cooldown > 0.0:
		_noise_cooldown = maxf(_noise_cooldown - delta, 0.0)
	_last_speed = linear_velocity.length()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var v := state.linear_velocity
	var max_h := max_crate_horiz_speed if is_step_crate else max_prop_horiz_speed
	var h := Vector2(v.x, v.z)
	if h.length() > max_h:
		var clamped := h.normalized() * max_h
		v.x = clamped.x
		v.z = clamped.y
	if v.y > max_upward_speed:
		v.y = max_upward_speed
	state.linear_velocity = v


func _on_body_entered(body: Node) -> void:
	if _spawn_grace > 0.0 or _noise_cooldown > 0.0:
		return
	if body is MouseController:
		return
	var impact := maxf(_last_speed, linear_velocity.length())
	if impact < impact_speed_threshold:
		return

	_noise_cooldown = 0.75
	var sound_bus := get_node_or_null("/root/SoundEventBus")
	if sound_bus and sound_bus.has_method("emit_sound"):
		sound_bus.emit_sound(global_position, impact_noise_radius, impact_loudness, "prop_crash")
	prop_crashed.emit(global_position, prop_display_name)
