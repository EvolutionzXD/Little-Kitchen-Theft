extends Node3D
class_name VirtualMouse
## OOP 'Virtual Mouse' (Chuột ảo) used by Chef AI to track and predict the mouse when out of sight.
## - When Chef sees the real mouse: VirtualMouse == RealMouse (synced position & velocity).
## - When Chef loses sight: VirtualMouse detaches and keeps moving in a straight line along the last (vx, vz) velocity for up to 6s!

@export var max_simulation_seconds: float = 6.0
@export var detached_velocity_drag: float = 0.55
@export var show_debug_marker: bool = false

var is_synced_to_real: bool = true
var is_active: bool = false
var simulated_velocity: Vector3 = Vector3.ZERO
var elapsed_detached_time: float = 0.0
var stopped_at_wall: bool = false
var went_into_low_gap: bool = false

var _debug_mesh: MeshInstance3D = null


func _ready() -> void:
	_build_debug_marker()


func _build_debug_marker() -> void:
	_debug_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	_debug_mesh.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.2, 0.9, 1.0, 0.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_debug_mesh.material_override = mat
	_debug_mesh.position = Vector3(0.0, 0.14, 0.0)
	_debug_mesh.visible = false
	add_child(_debug_mesh)


func sync_with_real_mouse(real_mouse: MouseController) -> void:
	if real_mouse == null:
		return
	is_active = true
	is_synced_to_real = true
	elapsed_detached_time = 0.0
	stopped_at_wall = false
	went_into_low_gap = real_mouse.is_hidden_in_hide_zone()
	global_position = real_mouse.global_position
	simulated_velocity = Vector3(real_mouse.velocity.x, 0.0, real_mouse.velocity.z)
	if _debug_mesh:
		_debug_mesh.visible = false


func detach_from_real_mouse(last_pos: Vector3, last_vel_xz: Vector3, entered_low_gap: bool = false) -> void:
	is_active = true
	is_synced_to_real = false
	elapsed_detached_time = 0.0
	stopped_at_wall = false
	went_into_low_gap = entered_low_gap
	global_position = last_pos
	simulated_velocity = Vector3(last_vel_xz.x, 0.0, last_vel_xz.z)
	if _debug_mesh:
		_debug_mesh.visible = show_debug_marker


func deactivate() -> void:
	is_active = false
	is_synced_to_real = false
	elapsed_detached_time = 0.0
	if _debug_mesh:
		_debug_mesh.visible = false


func place_at_sound_origin(sound_pos: Vector3) -> void:
	redirect_to_sound(sound_pos, true)


func redirect_to_sound(estimated_pos: Vector3, _is_high_priority: bool = false) -> void:
	is_active = true
	is_synced_to_real = false
	elapsed_detached_time = 0.0
	stopped_at_wall = true
	went_into_low_gap = false
	global_position = Vector3(estimated_pos.x, maxf(estimated_pos.y, 0.05), estimated_pos.z)
	simulated_velocity = Vector3.ZERO
	if _debug_mesh:
		_debug_mesh.visible = show_debug_marker


func stop_at_tunnel_entrance(entry_pos: Vector3) -> void:
	is_active = true
	is_synced_to_real = false
	elapsed_detached_time = 0.0
	stopped_at_wall = true
	went_into_low_gap = true
	global_position = Vector3(entry_pos.x, 0.05, entry_pos.z)
	simulated_velocity = Vector3.ZERO
	if _debug_mesh:
		_debug_mesh.visible = show_debug_marker


func step_simulation(delta: float, world_3d: World3D) -> void:
	if not is_active or is_synced_to_real:
		return

	elapsed_detached_time += delta
	if _debug_mesh:
		_debug_mesh.visible = show_debug_marker

	if is_expired():
		simulated_velocity = Vector3.ZERO
		return

	simulated_velocity *= maxf(1.0 - detached_velocity_drag * delta, 0.0)

	if stopped_at_wall or simulated_velocity.length_squared() < 0.001:
		return

	var step_vec := simulated_velocity * delta
	var next_pos := global_position + step_vec

	# Stop cleanly if the straight-line virtual mouse hits a solid wall/furniture on Layer 1
	if world_3d != null:
		var space := world_3d.direct_space_state
		if space != null:
			var from_pt := global_position + Vector3(0.0, 0.16, 0.0)
			var to_pt := next_pos + Vector3(0.0, 0.16, 0.0)
			var q := PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1)
			q.collide_with_areas = false
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit["position"]
				global_position = Vector3(hit_pos.x, global_position.y, hit_pos.z) - simulated_velocity.normalized() * 0.14
				stopped_at_wall = true
				return

	global_position = next_pos


func is_expired() -> bool:
	return (not is_synced_to_real) and elapsed_detached_time >= max_simulation_seconds
