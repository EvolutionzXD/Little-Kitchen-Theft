extends CanvasLayer
class_name AtmosphereDarknessController
## Controls two atmospheric stealth darkness effects:
## 1) Under-Cabinet Darkness: Smooth dark sepia-ink vignette + dim overlay when the mouse hides under furniture/cabinets.
## 2) Room Blackout: Turns off all room/pendant lights when the Power Breaker is flipped, leaving only dim mouse night-vision.

@export var hide_darkness_speed: float = 5.5
@export var blackout_transition_speed: float = 8.0

var _mouse: MouseController = null
var _kitchen_level: Node3D = null
var _world_env: WorldEnvironment = null
var _dir_light: DirectionalLight3D = null
var _room_lights: Array[Light3D] = []
var _room_light_base_energies: Dictionary = {}
var _mouse_night_light: OmniLight3D = null

var _hide_vignette_rect: ColorRect = null
var _hide_shader_mat: ShaderMaterial = null

var _is_blackout: bool = false
var _hide_factor: float = 0.0
var _blackout_factor: float = 0.0

var _base_ambient_energy: float = 0.20
var _base_dir_energy: float = 0.18
var _base_fog_color: Color = Color(0.14, 0.09, 0.04, 1.0)
var _base_fog_end: float = 13.5


func setup(mouse: MouseController, kitchen_level: Node3D) -> void:
	_mouse = mouse
	_kitchen_level = kitchen_level
	layer = 5
	_build_vignette_overlay()
	_cache_level_lights()
	_attach_mouse_night_light()
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_atmosphere):
		gm.run_reset.connect(reset_atmosphere)


func reset_atmosphere() -> void:
	_is_blackout = false
	_blackout_factor = 0.0
	_hide_factor = 0.0
	if _hide_shader_mat:
		_hide_shader_mat.set_shader_parameter("hide_amount", 0.0)
		_hide_shader_mat.set_shader_parameter("blackout_amount", 0.0)
	for l in _room_lights:
		if is_instance_valid(l):
			var id := l.get_instance_id()
			if _room_light_base_energies.has(id):
				l.light_energy = float(_room_light_base_energies[id])
	if _world_env and _world_env.environment:
		_world_env.environment.ambient_light_energy = _base_ambient_energy
		_world_env.environment.fog_light_color = _base_fog_color
		_world_env.environment.fog_depth_end = _base_fog_end
	if _dir_light:
		_dir_light.light_energy = _base_dir_energy
	if _mouse_night_light:
		_mouse_night_light.light_energy = 0.0


func set_blackout(active: bool) -> void:
	_is_blackout = active
	refresh_level_lights()


func refresh_level_lights() -> void:
	if _kitchen_level == null:
		return
	_collect_new_lights_recursive(_kitchen_level)


func _collect_new_lights_recursive(node: Node) -> void:
	if node is OmniLight3D or node is SpotLight3D:
		var l := node as Light3D
		if bool(l.get_meta("keep_on_in_blackout", false)):
			return
		var id := l.get_instance_id()
		if not _room_light_base_energies.has(id):
			_room_lights.append(l)
			_room_light_base_energies[id] = l.light_energy
	for child in node.get_children():
		_collect_new_lights_recursive(child)


func is_blackout() -> bool:
	return _is_blackout


func _build_vignette_overlay() -> void:
	_hide_vignette_rect = ColorRect.new()
	_hide_vignette_rect.name = "UnderCoverVignette"
	_hide_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hide_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide_vignette_rect.color = Color(0.0, 0.0, 0.0, 0.0)

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float hide_amount : hint_range(0.0, 1.0) = 0.0;
uniform float blackout_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv) * 1.4142;

	// Under-cabinet shadow: strong dark sepia vignette + subtle center dim
	float hide_edge = smoothstep(0.18, 0.92, dist);
	float hide_alpha = hide_amount * clamp(0.28 + hide_edge * 0.66, 0.0, 0.92);

	// Blackout: heavy darkness around screen edges, tiny faint visibility in center
	float black_edge = smoothstep(0.10, 0.78, dist);
	float black_alpha = blackout_amount * clamp(0.22 + black_edge * 0.68, 0.0, 0.90);

	float final_alpha = clamp(max(hide_alpha, black_alpha) + min(hide_alpha, black_alpha) * 0.25, 0.0, 0.95);
	COLOR = vec4(0.03, 0.02, 0.01, final_alpha);
}
"""
	_hide_shader_mat = ShaderMaterial.new()
	_hide_shader_mat.shader = shader
	_hide_vignette_rect.material = _hide_shader_mat
	add_child(_hide_vignette_rect)


func _cache_level_lights() -> void:
	_room_lights.clear()
	_room_light_base_energies.clear()
	if _kitchen_level == null:
		return

	_world_env = _kitchen_level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if _world_env and _world_env.environment:
		_base_ambient_energy = _world_env.environment.ambient_light_energy
		_base_fog_color = _world_env.environment.fog_light_color
		_base_fog_end = _world_env.environment.fog_depth_end

	_dir_light = _kitchen_level.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if _dir_light:
		_base_dir_energy = _dir_light.light_energy

	_collect_lights_recursive(_kitchen_level)


func _collect_lights_recursive(node: Node) -> void:
	if node is OmniLight3D or node is SpotLight3D:
		var l := node as Light3D
		if bool(l.get_meta("keep_on_in_blackout", false)):
			return
		_room_lights.append(l)
		_room_light_base_energies[l.get_instance_id()] = l.light_energy
	for child in node.get_children():
		_collect_lights_recursive(child)


func _attach_mouse_night_light() -> void:
	if _mouse == null:
		return
	_mouse_night_light = OmniLight3D.new()
	_mouse_night_light.name = "MouseNightVisionLight"
	_mouse_night_light.position = Vector3(0.0, 0.24, 0.0)
	_mouse_night_light.light_color = Color(0.88, 0.72, 0.46)
	_mouse_night_light.light_energy = 0.0
	_mouse_night_light.omni_range = 2.05
	_mouse_night_light.omni_attenuation = 2.5
	_mouse_night_light.shadow_enabled = false
	_mouse.add_child(_mouse_night_light)


func _process(delta: float) -> void:
	var target_hide := 0.0
	if _mouse != null and not _mouse.is_caught and _mouse.is_hidden_in_hide_zone():
		target_hide = 1.0

	var target_blackout := 1.0 if _is_blackout else 0.0
	# When Mouse is inside the unlit Dining Hall (X < 2.0, Z > -12.5) while dining lights are OFF, dim the room visibly!
	if not _is_blackout and _mouse != null and is_instance_valid(_mouse):
		var mp := _mouse.global_position
		var in_janitor := mp.x >= -4.85 and mp.x < 2.0 and mp.z > -12.5 and mp.z <= -9.45
		if in_janitor and is_inside_tree() and get_tree() != null:
			var janitor_lit := false
			for jl in get_tree().get_nodes_in_group("janitor_closet_lights"):
				if is_instance_valid(jl) and jl is Node3D and (jl as Node3D).visible:
					janitor_lit = true
					break
			if not janitor_lit:
				target_blackout = 0.22
		elif mp.x < 2.0 and mp.z > -12.5 and is_inside_tree() and get_tree() != null:
			var dining_lit := false
			for dl in get_tree().get_nodes_in_group("dining_hall_lights"):
				if is_instance_valid(dl) and dl is Node3D and (dl as Node3D).visible:
					dining_lit = true
					break
			if not dining_lit:
				target_blackout = 0.62

	_hide_factor = lerpf(_hide_factor, target_hide, 1.0 - exp(-hide_darkness_speed * delta))
	_blackout_factor = lerpf(_blackout_factor, target_blackout, 1.0 - exp(-blackout_transition_speed * delta))

	if _hide_vignette_rect:
		var show_vig := _hide_factor > 0.005 or _blackout_factor > 0.005
		_hide_vignette_rect.visible = show_vig
		if show_vig and _hide_shader_mat:
			_hide_shader_mat.set_shader_parameter("hide_amount", _hide_factor)
			_hide_shader_mat.set_shader_parameter("blackout_amount", _blackout_factor)

	_apply_world_lighting()


func _apply_world_lighting() -> void:
	# Combine blackout (pitch black) + under-cabinet dim (darker ambient when tucked under furniture)
	var light_scale := clampf(1.0 - _blackout_factor * 0.96, 0.0, 1.0)
	var hide_ambient_scale := clampf(1.0 - _hide_factor * 0.55, 0.35, 1.0)

	if _world_env and _world_env.environment:
		var env := _world_env.environment
		env.ambient_light_energy = lerpf(_base_ambient_energy * hide_ambient_scale, 0.018, _blackout_factor)
		env.fog_light_color = _base_fog_color.lerp(Color(0.015, 0.01, 0.006, 1.0), maxf(_blackout_factor, _hide_factor * 0.45))
		env.fog_depth_end = lerpf(_base_fog_end, 6.2, _blackout_factor)

	if _dir_light:
		_dir_light.light_energy = _base_dir_energy * light_scale * lerpf(1.0, 0.65, _hide_factor)

	for l in _room_lights:
		if not is_instance_valid(l):
			continue
		var base_e := float(_room_light_base_energies.get(l.get_instance_id(), 1.0))
		l.light_energy = base_e * light_scale

	if _mouse_night_light and is_instance_valid(_mouse_night_light):
		# Warm amber night-vision ONLY during blackout (disabled completely when lit to save GPU shading!)
		_mouse_night_light.visible = _blackout_factor > 0.01
		_mouse_night_light.light_energy = 0.16 * _blackout_factor

	if _mouse and is_instance_valid(_mouse) and _mouse.billboard_sprite and _mouse.billboard_sprite.has_method("set_environment_tint"):
		_mouse.billboard_sprite.set_environment_tint(_hide_factor, _blackout_factor)

	var parent_node := get_parent()
	if parent_node:
		var chef_bb := parent_node.get_node_or_null("ChefAI/ChefBillboard")
		if chef_bb and chef_bb.has_method("set_blackout_tint"):
			chef_bb.set_blackout_tint(_blackout_factor)
