extends GPUParticles3D
class_name GoldenDustMotes
## Floating vintage golden dust motes (Ratatouille x Bendy warm amber kitchen atmosphere).


func _ready() -> void:
	amount = 140
	lifetime = 7.0
	preprocess = 4.0
	visibility_aabb = AABB(Vector3(-18, 0, -15), Vector3(36, 6, 30))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(15.5, 2.2, 12.0)
	pmat.direction = Vector3(0.1, 0.4, 0.05)
	pmat.spread = 180.0
	pmat.initial_velocity_min = 0.03
	pmat.initial_velocity_max = 0.11
	pmat.gravity = Vector3(0.0, 0.015, 0.0)
	pmat.scale_min = 0.5
	pmat.scale_max = 1.3
	pmat.color = Color(1.0, 0.85, 0.45, 0.55)
	process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.88, 0.52, 0.65)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.32, 1.0)
	mat.emission_energy_multiplier = 1.2
	quad.material = mat
	draw_pass_1 = quad

	emitting = true
