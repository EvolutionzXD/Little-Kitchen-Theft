extends Area3D
class_name AmbientNoiseZone
## Environmental masking zone (e.g. boiling soup pot on the gas stove) that attenuates
## sound loudness & radius transmitted to the Chef AI inside its radius.

@export var zone_name: String = "Nồi nước sôi (Tạp âm che tiếng)"
@export var masking_radius: float = 3.0
@export_range(0.1, 1.0, 0.05) var noise_mask_multiplier: float = 0.50
@export var build_steam_visual: bool = true


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	add_to_group("ambient_noise_zones")

	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cyl := CylinderShape3D.new()
		cyl.radius = masking_radius
		cyl.height = 2.6
		col.shape = cyl
		add_child(col)

	if build_steam_visual and get_node_or_null("BoilingSteamParticles") == null:
		_build_steam_particles()

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr and audio_mgr.has_method("attach_boiling_loop"):
		audio_mgr.attach_boiling_loop(self)


func contains_world_point(world_pos: Vector3) -> bool:
	var dist_xz := Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length()
	return dist_xz <= masking_radius


func _build_steam_particles() -> void:
	var steam := GPUParticles3D.new()
	steam.name = "BoilingSteamParticles"
	steam.position = Vector3(0.0, 0.58, 0.0)
	steam.amount = 28
	steam.lifetime = 2.1
	steam.preprocess = 1.0

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.18
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 22.0
	pmat.initial_velocity_min = 0.35
	pmat.initial_velocity_max = 0.72
	pmat.gravity = Vector3(0.0, 0.12, 0.0)
	pmat.scale_min = 0.6
	pmat.scale_max = 1.5
	pmat.color = Color(0.95, 0.88, 0.72, 0.38)
	steam.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(0.96, 0.90, 0.76, 0.34)
	quad.material = mat
	steam.draw_pass_1 = quad
	steam.emitting = true
	add_child(steam)
