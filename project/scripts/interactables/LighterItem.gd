extends "res://scripts/interactables/CarryableItem.gd"
class_name LighterItem
## ============================================================================
## LighterItem — Single-Slot Mouth-Carried Brass Zippo Lighter (from Boss Safe!)
## ============================================================================
## Spawned inside the unlocked Boss Safe alongside the Royal Cheese.
## Mouse carries it in its mouth (1-slot CarryableItem) to legitimately ignite
## the Gas Canister beside the Storage Door or East Back Door!
## ============================================================================

var _visual_root: Node3D = null
var _flame_mesh: MeshInstance3D = null
var _flame_light: OmniLight3D = null
var _flicker_t: float = 0.0
var _pickup_joke_played: bool = false


func pickup_by_mouse() -> void:
	super.pickup_by_mouse()
	if carry_state == CarryState.CARRIED and not _pickup_joke_played:
		_pickup_joke_played = true
		var svs := get_node_or_null("/root/SubconsciousVoiceSystem")
		if svs == null and is_inside_tree() and get_tree() != null and get_tree().root != null:
			svs = get_tree().root.find_child("SubconsciousVoiceSystem", true, false)
		if svs and svs.has_method("play_cue"):
			svs.call("play_cue", "lighter_pickup_joke", false)


func _ready() -> void:
	hud_icon = "🔥"
	display_name = "Bật Lửa"
	item_weight = 0.25
	floor_rest_y = 0.05
	interact_radius = 1.15
	max_height_diff = 0.80
	super._ready()
	add_to_group("lighter_items")
	call_deferred("_auto_resolve_mouse")


func _auto_resolve_mouse() -> void:
	if _mouse != null and is_instance_valid(_mouse):
		return
	if not is_inside_tree() or get_tree() == null:
		return
	var mp := get_tree().get_first_node_in_group("player")
	if mp is MouseController:
		bind_mouse(mp as MouseController)


func _build_item_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "LighterVisualRoot"
	add_child(_visual_root)

	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_color = Color(0.86, 0.22, 0.14)
	mat_body.metallic = 0.55
	mat_body.roughness = 0.28
	if _shared_outline_mat != null:
		mat_body.next_pass = _shared_outline_mat

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.95, 0.74, 0.22)
	mat_brass.metallic = 0.90
	mat_brass.roughness = 0.22

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.085, 0.13, 0.048)
	body.mesh = bm
	body.position = Vector3(0.0, 0.065, 0.0)
	body.material_override = mat_body
	_visual_root.add_child(body)

	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.088, 0.048, 0.050)
	lid.mesh = lm
	lid.position = Vector3(-0.045, 0.145, 0.0)
	lid.rotation_degrees = Vector3(0.0, 0.0, 58.0)
	lid.material_override = mat_brass
	_visual_root.add_child(lid)

	var chimney := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.042, 0.036, 0.036)
	chimney.mesh = cm
	chimney.position = Vector3(0.01, 0.145, 0.0)
	chimney.material_override = mat_brass
	_visual_root.add_child(chimney)

	_flame_mesh = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.024
	fm.height = 0.065
	fm.radial_segments = 8
	fm.rings = 5
	_flame_mesh.mesh = fm
	_flame_mesh.position = Vector3(0.01, 0.195, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.72, 0.16)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.56, 0.08)
	fmat.emission_energy_multiplier = 3.2
	_flame_mesh.material_override = fmat
	_visual_root.add_child(_flame_mesh)

	_flame_light = OmniLight3D.new()
	_flame_light.position = Vector3(0.01, 0.21, 0.0)
	_flame_light.light_color = Color(1.0, 0.64, 0.18)
	_flame_light.light_energy = 1.05
	_flame_light.omni_range = 2.6
	_visual_root.add_child(_flame_light)


func _process(delta: float) -> void:
	if not visible and carry_state != CarryState.CONSUMED:
		set_tiny_prompt_visible(false)
		_is_mouse_near = false
		return
	if _mouse == null or not is_instance_valid(_mouse):
		_auto_resolve_mouse()
	super._process(delta)
	_flicker_t += delta * 14.0
	if _flame_mesh:
		var fscale := 0.88 + 0.18 * sin(_flicker_t)
		_flame_mesh.scale = Vector3(fscale, 0.95 + 0.20 * cos(_flicker_t * 1.3), fscale)
	if _flame_light:
		_flame_light.light_energy = 0.95 + 0.25 * sin(_flicker_t * 1.1)
	if carry_state == CarryState.CARRIED and _mouse and is_instance_valid(_mouse):
		var fwd := _get_mouse_forward_xz()
		if fwd.length_squared() > 0.001:
			rotation.y = atan2(fwd.x, fwd.z)
			global_position = _mouse.global_position + fwd * 0.24 + Vector3(0.0, 0.10, 0.0)


func reveal_at_world_pos(world_pos: Vector3) -> void:
	visible = true
	carry_state = CarryState.ON_GROUND
	global_position = world_pos
	_spawn_pos = world_pos
