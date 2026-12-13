extends CanvasLayer
class_name MouseSenseUI
## Directional threat arc & arrow around the screen center pointing toward ChefAI on the XZ plane.
## Colors transition smoothly: Cream (near & calm <= 12m) -> Amber/Orange (? / ?!) -> Crimson (! / CHASE).

@export var hide_distance_m: float = 14.0
@export var near_calm_distance_m: float = 12.0
@export var indicator_radius_px: float = 165.0

var _mouse: MouseController = null
var _chef: ChefController = null
var _suspicion: ChefSuspicion = null

var _draw_ctrl: Control = null
var _rel_angle_rad: float = 0.0
var _color: Color = Color(0.96, 0.91, 0.80, 1.0)
var _alpha: float = 0.0
var _pulse_time: float = 0.0
var _arc_thickness: float = 4.0
var _is_chasing: bool = false


func _ready() -> void:
	layer = 6
	_draw_ctrl = get_node_or_null("SenseCanvas") as Control
	if _draw_ctrl == null:
		_draw_ctrl = Control.new()
		_draw_ctrl.name = "SenseCanvas"
		_draw_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
		_draw_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_draw_ctrl)
	if not _draw_ctrl.draw.is_connected(_on_canvas_draw):
		_draw_ctrl.draw.connect(_on_canvas_draw)


func bind_targets(mouse: MouseController, chef: ChefController, suspicion: ChefSuspicion) -> void:
	_mouse = mouse
	_chef = chef
	_suspicion = suspicion


func _process(delta: float) -> void:
	force_refresh(delta)


func force_refresh(delta: float = 0.016) -> void:
	_pulse_time += delta
	if _mouse == null or _chef == null or not is_instance_valid(_mouse) or not is_instance_valid(_chef):
		_alpha = 0.0
		if _draw_ctrl:
			_draw_ctrl.queue_redraw()
		return

	_rel_angle_rad = compute_relative_angle_rad()
	var dist := Vector2(_chef.global_position.x - _mouse.global_position.x, _chef.global_position.z - _mouse.global_position.z).length()
	var susp := _suspicion.suspicion if _suspicion else 0.0
	var chef_state := _chef.get_state_name() if _chef.has_method("get_state_name") else "PATROL"
	_is_chasing = chef_state in ["CHASE", "GRAB_ATTEMPT", "HIGH_GRAB_ATTEMPT", "HOLDING_PLAYER", "CHECK_HIDESPOT"] or susp >= 100.0

	var target_alpha := 0.0
	var target_color := Color(0.96, 0.91, 0.80, 1.0)
	var target_thick := 3.5

	if _is_chasing:
		target_color = Color(0.96, 0.16, 0.14, 1.0)
		var pulse := 0.72 + 0.28 * sin(_pulse_time * 13.0)
		target_alpha = pulse
		target_thick = 7.0
	elif susp >= 75.0:
		target_color = Color(1.0, 0.48, 0.14, 1.0)
		var pulse := 0.65 + 0.25 * sin(_pulse_time * 8.0)
		target_alpha = pulse
		target_thick = 5.5
	elif susp >= 30.0:
		target_color = Color(0.96, 0.78, 0.22, 1.0)
		var pulse := 0.55 + 0.22 * sin(_pulse_time * 5.0)
		target_alpha = pulse
		target_thick = 4.5
	elif dist <= near_calm_distance_m:
		target_color = Color(0.96, 0.91, 0.80, 1.0)
		var proximity := clampf(1.0 - (dist / hide_distance_m), 0.18, 0.85)
		var pulse := 0.80 + 0.20 * sin(_pulse_time * 2.5)
		target_alpha = proximity * 0.65 * pulse
		target_thick = 3.5
	elif dist <= hide_distance_m:
		target_color = Color(0.96, 0.91, 0.80, 1.0)
		target_alpha = 0.20 * clampf((hide_distance_m - dist) / maxf(hide_distance_m - near_calm_distance_m, 0.1), 0.0, 1.0)
		target_thick = 3.0
	else:
		target_alpha = 0.0

	_color = _color.lerp(target_color, minf(delta * 10.0, 1.0))
	_alpha = move_toward(_alpha, target_alpha, delta * 6.0)
	_arc_thickness = lerpf(_arc_thickness, target_thick, minf(delta * 10.0, 1.0))

	if _draw_ctrl:
		_draw_ctrl.queue_redraw()


func compute_relative_angle_rad() -> float:
	if _mouse == null or _chef == null:
		return 0.0
	var to_chef := Vector2(_chef.global_position.x - _mouse.global_position.x, _chef.global_position.z - _mouse.global_position.z)
	if to_chef.length_squared() < 0.0001:
		return 0.0
	to_chef = to_chef.normalized()

	var fwd_3d := Vector3(0.0, 0.0, -1.0)
	var right_3d := Vector3(1.0, 0.0, 0.0)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() else null
	if cam != null:
		fwd_3d = -cam.global_transform.basis.z
		right_3d = cam.global_transform.basis.x
	elif _mouse.has_node("BillboardSprite"):
		var f_rad := float(_mouse.get_node("BillboardSprite").get("facing_angle_rad"))
		fwd_3d = Vector3(sin(f_rad), 0.0, cos(f_rad))
		right_3d = Vector3(fwd_3d.z, 0.0, -fwd_3d.x)

	var fwd_xz := Vector2(fwd_3d.x, fwd_3d.z)
	var right_xz := Vector2(right_3d.x, right_3d.z)
	if fwd_xz.length_squared() < 0.0001 or right_xz.length_squared() < 0.0001:
		return 0.0
	fwd_xz = fwd_xz.normalized()
	right_xz = right_xz.normalized()
	# Angle where 0 = top of screen (-Y in 2D), +PI/2 = right (+X), -PI/2 = left (-X)
	return atan2(to_chef.dot(right_xz), to_chef.dot(fwd_xz))


func get_indicator_color() -> Color:
	return _color


func get_indicator_alpha() -> float:
	return _alpha


func _on_canvas_draw() -> void:
	if _draw_ctrl == null or _alpha <= 0.015:
		return
	var rect := _draw_ctrl.get_viewport_rect()
	var center := rect.size * 0.5
	var r := minf(indicator_radius_px, minf(rect.size.x, rect.size.y) * 0.34)
	var draw_col := Color(_color.r, _color.g, _color.b, _alpha)

	# Screen-space angle: -PI/2 is up (top of screen)
	var screen_angle := -PI * 0.5 + _rel_angle_rad
	var half_span := 0.42 if _is_chasing else 0.32
	_draw_ctrl.draw_arc(center, r, screen_angle - half_span, screen_angle + half_span, 24, draw_col, _arc_thickness, true)

	# Outer arrowhead pointing toward Chef
	var dir := Vector2(cos(screen_angle), sin(screen_angle))
	var perp := Vector2(-dir.y, dir.x)
	var tip := center + dir * (r + 16.0)
	var base_l := center + dir * (r + 3.0) - perp * 8.0
	var base_r := center + dir * (r + 3.0) + perp * 8.0
	_draw_ctrl.draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), draw_col)

	if _is_chasing:
		var edge_col := Color(0.92, 0.10, 0.10, _alpha * 0.16)
		_draw_ctrl.draw_rect(Rect2(Vector2.ZERO, rect.size), edge_col, false, 14.0)
