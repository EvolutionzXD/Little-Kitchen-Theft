extends "res://scripts/interactables/CarryableItem.gd"
class_name AlleyQuestItem
## ============================================================================
## AlleyQuestItem — Act 0 Carryable Quest Props (Banana Peel, Stone Pen,
## Broken Mirror, Framed Standing Mirror, Throw Can)
## ============================================================================

@export var item_kind: String = "banana_peel"

var _sparkle_light: OmniLight3D = null
var _sparkle_t: float = 0.0
var _toss_active: bool = false
var _toss_vel: Vector3 = Vector3.ZERO
var _trail_pts: Array[Vector3] = []
var _trail_imm: ImmediateMesh = null
var _trail_inst: MeshInstance3D = null
var _trail_fade: float = 0.0


func _ready() -> void:
	match item_kind:
		"banana_peel":
			hud_icon = "🍌"
			display_name = "Vỏ chuối"
			item_weight = 0.4
			floor_rest_y = 0.045
		"stone_pen":
			hud_icon = "✏️"
			display_name = "Cây bút đá"
			item_weight = 0.5
			floor_rest_y = 0.05
		"broken_mirror":
			hud_icon = "🪞"
			display_name = "Mảnh gương vỡ"
			item_weight = 0.6
			floor_rest_y = 0.014
		"framed_mirror":
			hud_icon = "🪞"
			display_name = "Gương khung que"
			item_weight = 0.9
			floor_rest_y = 0.016
		"throw_can":
			hud_icon = "🥫"
			display_name = "Lon rỗng"
			item_weight = 0.8
			floor_rest_y = 0.08
	interact_radius = 0.68
	respawn_delay = 0.0
	super._ready()


func _process(delta: float) -> void:
	if _toss_active:
		_toss_vel.y -= 9.8 * delta
		global_position += _toss_vel * delta
		rotation.y += delta * 5.0
		_trail_pts.append(global_position + Vector3(0.0, 0.03, 0.0))
		if _trail_pts.size() > 16:
			_trail_pts.pop_front()
		if global_position.y <= floor_rest_y:
			global_position.y = floor_rest_y
			_toss_active = false
			_toss_vel = Vector3.ZERO
	elif _trail_fade > 0.0:
		_trail_fade = maxf(_trail_fade - delta * 2.2, 0.0)
		if _trail_fade <= 0.0 and _trail_inst:
			_trail_inst.visible = false
	if _trail_inst and _trail_inst.visible:
		_redraw_golden_trail()
	super._process(delta)
	if _sparkle_light and is_instance_valid(_sparkle_light):
		_sparkle_t += delta
		_sparkle_light.light_energy = 0.45 + 0.35 * absf(sin(_sparkle_t * 3.4))


func launch_with_golden_trail(world_start: Vector3, launch_vel: Vector3) -> void:
	global_position = world_start
	_toss_vel = launch_vel
	_toss_active = true
	_trail_pts.clear()
	_trail_pts.append(world_start)
	_trail_fade = 1.0
	if _trail_inst == null:
		_trail_imm = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(1.0, 0.88, 0.34, 0.88)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.80, 0.22)
		mat.emission_energy_multiplier = 1.4
		_trail_inst = MeshInstance3D.new()
		_trail_inst.top_level = true
		_trail_inst.mesh = _trail_imm
		_trail_inst.material_override = mat
		add_child(_trail_inst)
	_trail_inst.visible = true


func _redraw_golden_trail() -> void:
	if _trail_imm == null:
		return
	_trail_imm.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	_trail_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _trail_pts.size()
	for i in n:
		var u := float(i) / float(n - 1)
		var w := lerpf(0.01, 0.065, u) * _trail_fade
		var c := Color(1.0, 0.90, 0.36, u * 0.85 * _trail_fade)
		var p := _trail_pts[i]
		_trail_imm.surface_set_color(c)
		_trail_imm.surface_add_vertex(p + Vector3(0.0, w, 0.0))
		_trail_imm.surface_set_color(c)
		_trail_imm.surface_add_vertex(p - Vector3(0.0, w, 0.0))
	_trail_imm.surface_end()


func _build_item_visual() -> void:
	match item_kind:
		"banana_peel":
			var mat_y := make_ink_material(Color(0.95, 0.80, 0.18), 0.55, 0.0)
			var mat_stem := make_ink_material(Color(0.32, 0.22, 0.10), 0.85, 0.0)
			var stem := MeshInstance3D.new()
			var sc := CylinderMesh.new()
			sc.top_radius = 0.018
			sc.bottom_radius = 0.024
			sc.height = 0.07
			stem.mesh = sc
			stem.position = Vector3(0.0, 0.055, 0.0)
			stem.material_override = mat_stem
			add_child(stem)
			for i in 3:
				var ang := float(i) * (TAU / 3.0)
				var petal := MeshInstance3D.new()
				var pb := BoxMesh.new()
				pb.size = Vector3(0.065, 0.018, 0.17)
				petal.mesh = pb
				petal.position = Vector3(sin(ang) * 0.075, 0.022, cos(ang) * 0.075)
				petal.rotation = Vector3(deg_to_rad(22.0), ang, 0.0)
				petal.material_override = mat_y
				add_child(petal)

		"stone_pen":
			# Chunky, hand-carved rustic stone pen with circus-block faceted silhouette & red-gold cloth wrap!
			var mat_stone := make_ink_material(Color(0.42, 0.40, 0.44), 0.82, 0.05)
			var mat_stone_dark := make_ink_material(Color(0.28, 0.27, 0.30), 0.88, 0.05)
			var mat_tip := make_ink_material(Color(0.10, 0.10, 0.12), 0.50, 0.15)
			var mat_circus_red := make_ink_material(Color(0.84, 0.20, 0.18), 0.65, 0.0)
			var mat_circus_gold := make_ink_material(Color(0.95, 0.76, 0.22), 0.52, 0.25)

			# Chunky 6-sided chiseled stone body (tapered circus-block feel)
			var shaft := MeshInstance3D.new()
			var shc := CylinderMesh.new()
			shc.top_radius = 0.032
			shc.bottom_radius = 0.044
			shc.height = 0.24
			shc.radial_segments = 6
			shaft.mesh = shc
			shaft.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			shaft.material_override = mat_stone
			add_child(shaft)

			# Chiseled rocky pommel chunk at the back end
			var pommel := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.065, 0.075, 0.075)
			pommel.mesh = pb
			pommel.position = Vector3(-0.135, 0.0, 0.0)
			pommel.rotation_degrees = Vector3(24.0, 12.0, 18.0)
			pommel.material_override = mat_stone_dark
			add_child(pommel)

			# Rough carved charcoal cone tip
			var tip := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.004
			tc.bottom_radius = 0.032
			tc.height = 0.095
			tc.radial_segments = 6
			tip.mesh = tc
			tip.position = Vector3(0.165, 0.0, 0.0)
			tip.rotation_degrees = Vector3(0.0, 0.0, -90.0)
			tip.material_override = mat_tip
			add_child(tip)

			# Circus-striped red & gold cloth wrap bands near the collar!
			for bi in 3:
				var band := MeshInstance3D.new()
				var bc := CylinderMesh.new()
				bc.top_radius = 0.040
				bc.bottom_radius = 0.040
				bc.height = 0.022
				bc.radial_segments = 6
				band.mesh = bc
				band.position = Vector3(0.04 + float(bi) * 0.024, 0.0, 0.0)
				band.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				band.material_override = mat_circus_red if (bi % 2 == 0) else mat_circus_gold
				add_child(band)

		"broken_mirror":
			# Diamond-shaped (45 deg) cracked mirror shard lying completely flush on the asphalt!
			var mat_glass := StandardMaterial3D.new()
			mat_glass.albedo_color = Color(0.84, 0.93, 0.99)
			mat_glass.metallic = 0.92
			mat_glass.roughness = 0.08
			mat_glass.emission_enabled = true
			mat_glass.emission = Color(0.42, 0.58, 0.72)
			mat_glass.emission_energy_multiplier = 0.32
			var mat_back := make_ink_material(Color(0.24, 0.21, 0.19), 0.88, 0.1)
			var shard := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.22, 0.014, 0.22)
			shard.mesh = sb
			shard.scale = Vector3(1.15, 1.0, 0.85)
			shard.rotation_degrees = Vector3(0.0, 45.0, 0.0)
			shard.material_override = mat_glass
			add_child(shard)
			var backing := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.23, 0.010, 0.23)
			backing.mesh = bb
			backing.position = Vector3(0.0, -0.008, 0.0)
			backing.scale = Vector3(1.15, 1.0, 0.85)
			backing.rotation_degrees = Vector3(0.0, 45.0, 0.0)
			backing.material_override = mat_back
			add_child(backing)
			_sparkle_light = OmniLight3D.new()
			_sparkle_light.position = Vector3(0.0, 0.08, 0.0)
			_sparkle_light.light_color = Color(0.76, 0.90, 1.0)
			_sparkle_light.light_energy = 0.28
			_sparkle_light.omni_range = 1.05
			_sparkle_light.shadow_enabled = false
			add_child(_sparkle_light)

		"framed_mirror":
			# Diamond-shaped standing mirror strapped to a rustic wooden twig tripod stand!
			var mat_glass := StandardMaterial3D.new()
			mat_glass.albedo_color = Color(0.84, 0.94, 1.0)
			mat_glass.metallic = 0.92
			mat_glass.roughness = 0.08
			mat_glass.emission_enabled = true
			mat_glass.emission = Color(0.55, 0.72, 0.90)
			mat_glass.emission_energy_multiplier = 0.45
			var mat_twig := make_ink_material(Color(0.38, 0.25, 0.14), 0.90, 0.0)
			var pane := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.24, 0.24, 0.022)
			pane.mesh = pb
			pane.position = Vector3(0.0, 0.20, 0.0)
			pane.rotation_degrees = Vector3(-20.0, 0.0, 45.0)
			pane.material_override = mat_glass
			add_child(pane)
			for fx in [-0.12, 0.12]:
				var post := MeshInstance3D.new()
				var pc := CylinderMesh.new()
				pc.top_radius = 0.013
				pc.bottom_radius = 0.015
				pc.height = 0.36
				post.mesh = pc
				post.position = Vector3(fx, 0.17, 0.0)
				post.rotation_degrees = Vector3(-20.0, 0.0, 0.0)
				post.material_override = mat_twig
				add_child(post)
			var prop_stick := MeshInstance3D.new()
			var psc := CylinderMesh.new()
			psc.top_radius = 0.012
			psc.bottom_radius = 0.014
			psc.height = 0.34
			prop_stick.mesh = psc
			prop_stick.position = Vector3(0.0, 0.14, -0.10)
			prop_stick.rotation_degrees = Vector3(32.0, 0.0, 0.0)
			prop_stick.material_override = mat_twig
			add_child(prop_stick)

		"throw_can":
			var mat_can := make_ink_material(Color(0.76, 0.24, 0.18), 0.42, 0.48)
			var mat_rim := make_ink_material(Color(0.72, 0.74, 0.78), 0.30, 0.80)
			var body := MeshInstance3D.new()
			var bc := CylinderMesh.new()
			bc.top_radius = 0.068
			bc.bottom_radius = 0.068
			bc.height = 0.155
			body.mesh = bc
			body.material_override = mat_can
			add_child(body)
			for ry in [-0.078, 0.078]:
				var rim := MeshInstance3D.new()
				var rc := CylinderMesh.new()
				rc.top_radius = 0.072
				rc.bottom_radius = 0.072
				rc.height = 0.012
				rim.mesh = rc
				rim.position = Vector3(0.0, ry, 0.0)
				rim.material_override = mat_rim
				add_child(rim)
