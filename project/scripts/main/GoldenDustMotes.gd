extends GPUParticles3D
class_name GoldenDustMotes
## Floating vintage golden dust motes inside the cozy Kitchen/Dining Hall
## + shimmering moonlit night fireflies floating above the outdoor North Alley.


func _ready() -> void:
	# 1) Warm golden motes inside Kitchen & Dining Hall (Z: -9.5..+12.5)
	amount = 130
	lifetime = 7.0
	preprocess = 4.0
	visibility_aabb = AABB(Vector3(-18, 0, -14), Vector3(36, 6, 28))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(15.0, 2.0, 10.5)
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

	# 2) Shimmering moonlit fireflies / night sparkles drifting above the Noir North Alley!
	var alley_motes := GPUParticles3D.new()
	alley_motes.name = "AlleyNightFireflies"
	alley_motes.position = Vector3(2.8, 3.0, -14.8)
	alley_motes.amount = 95
	alley_motes.lifetime = 8.0
	alley_motes.preprocess = 4.0
	alley_motes.visibility_aabb = AABB(Vector3(-16, -3, -5), Vector3(36, 9, 10))

	var amat := ParticleProcessMaterial.new()
	amat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	amat.emission_box_extents = Vector3(13.5, 2.6, 2.4)
	amat.direction = Vector3(0.15, 0.35, 0.05)
	amat.spread = 180.0
	amat.initial_velocity_min = 0.04
	amat.initial_velocity_max = 0.14
	amat.gravity = Vector3(0.0, 0.01, 0.0)
	amat.scale_min = 0.6
	amat.scale_max = 1.5
	amat.color = Color(0.84, 0.92, 1.0, 0.75)
	alley_motes.process_material = amat

	var aquad := QuadMesh.new()
	aquad.size = Vector2(0.045, 0.045)
	var ashader := StandardMaterial3D.new()
	ashader.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ashader.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ashader.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ashader.albedo_color = Color(0.88, 0.94, 1.0, 0.80)
	ashader.emission_enabled = true
	ashader.emission = Color(0.76, 0.88, 1.0, 1.0)
	ashader.emission_energy_multiplier = 1.8
	aquad.material = ashader
	alley_motes.draw_pass_1 = aquad
	alley_motes.emitting = true
	add_child(alley_motes)
