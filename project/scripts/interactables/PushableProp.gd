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
	linear_damp = 4.2 if is_step_crate else 1.2
	angular_damp = 6.5 if is_step_crate else 2.0
	if is_step_crate:
		# Keep step crates upright so the mouse can reliably push & jump on top of them
		axis_lock_angular_x = true
		axis_lock_angular_z = true
	body_entered.connect(_on_body_entered)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	# Hard-clamp horizontal speed so crates/props NEVER launch like rockets on CharacterBody3D contact!
	var max_horiz := 2.2 if is_step_crate else 4.2
	var horiz := Vector2(state.linear_velocity.x, state.linear_velocity.z)
	if horiz.length() > max_horiz:
		horiz = horiz.normalized() * max_horiz
		state.linear_velocity.x = horiz.x
		state.linear_velocity.z = horiz.y
	if state.linear_velocity.y > 3.0:
		state.linear_velocity.y = 3.0


func _physics_process(delta: float) -> void:
	if _spawn_grace > 0.0:
		_spawn_grace = maxf(_spawn_grace - delta, 0.0)
	if _noise_cooldown > 0.0:
		_noise_cooldown = maxf(_noise_cooldown - delta, 0.0)
	_last_speed = linear_velocity.length()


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
