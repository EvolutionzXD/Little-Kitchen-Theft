extends CanvasLayer
class_name StruggleOverlay
## Fullscreen red alert border + WASD mash UI displayed during GameManager.GameState.STRUGGLING.

@onready var vignette_rect: ColorRect = $VignetteRect
@onready var center_panel: PanelContainer = $CenterContainer/Panel
@onready var title_label: Label = $CenterContainer/Panel/VBox/TitleLabel
@onready var penalty_label: Label = $CenterContainer/Panel/VBox/PenaltyLabel
@onready var key_w: PanelContainer = $CenterContainer/Panel/VBox/KeyRow/KeyW
@onready var key_a: PanelContainer = $CenterContainer/Panel/VBox/KeyRow/KeyA
@onready var key_s: PanelContainer = $CenterContainer/Panel/VBox/KeyRow/KeyS
@onready var key_d: PanelContainer = $CenterContainer/Panel/VBox/KeyRow/KeyD
@onready var escape_bar: ProgressBar = $CenterContainer/Panel/VBox/EscapeBar
@onready var time_bar: ProgressBar = $CenterContainer/Panel/VBox/TimeBar
@onready var status_label: Label = $CenterContainer/Panel/VBox/StatusLabel

var _pulse_time: float = 0.0
var _key_flash_timers: Dictionary = {
	"move_forward": 0.0,
	"move_left": 0.0,
	"move_back": 0.0,
	"move_right": 0.0,
}
var _surge_flash_timer: float = 0.0
var _is_death_fading: bool = false


func _tr_pair(vi_text: String, en_text: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("tr_pair"):
		return str(am.call("tr_pair", vi_text, en_text))
	return vi_text


func _fmt_keys(raw: String) -> String:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("format_prompt_text"):
		return str(am.call("format_prompt_text", raw))
	return raw


func _refresh_key_tiles() -> void:
	var am := get_node_or_null("/root/AudioManager")
	var pairs := [
		[key_w, "move_forward", "W"],
		[key_a, "move_left", "A"],
		[key_s, "move_back", "S"],
		[key_d, "move_right", "D"],
	]
	for p in pairs:
		var tile := p[0] as PanelContainer
		if tile == null:
			continue
		var lbl := tile.find_child("*", true, false) as Label
		if lbl:
			lbl.text = str(am.call("get_action_key_label", p[1])) if (am and am.has_method("get_action_key_label")) else str(p[2])


func _ready() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return

	_pulse_time += delta
	if title_label:
		var pulse := sin(_pulse_time * 16.0) > 0.0
		title_label.modulate = Color(1.0, 0.25, 0.25, 1.0) if pulse else Color(1.0, 0.85, 0.35, 1.0)

	if vignette_rect:
		if _is_death_fading:
			vignette_rect.color = vignette_rect.color.lerp(Color(0.55, 0.02, 0.02, 0.85), minf(delta * 6.0, 1.0))
		elif _surge_flash_timer > 0.0:
			_surge_flash_timer = maxf(_surge_flash_timer - delta, 0.0)
			vignette_rect.color = Color(0.85, 0.08, 0.08, 0.45)
		else:
			var alpha := 0.20 + 0.12 * absf(sin(_pulse_time * 8.0))
			vignette_rect.color = Color(0.75, 0.05, 0.05, alpha)

	for action_name in _key_flash_timers.keys():
		if float(_key_flash_timers[action_name]) > 0.0:
			_key_flash_timers[action_name] = maxf(float(_key_flash_timers[action_name]) - delta, 0.0)
		_apply_key_visual(action_name)


func show_struggle(grab_count: int, carried_weight: float, low_stamina: bool) -> void:
	visible = true
	_pulse_time = 0.0
	_surge_flash_timer = 0.0
	_is_death_fading = false
	for k in _key_flash_timers.keys():
		_key_flash_timers[k] = 0.0
		_apply_key_visual(k)

	if center_panel:
		center_panel.visible = true
	if title_label:
		title_label.text = _tr_pair("BỊ TÓM! GIÃY THOÁT NGAY!", "GRABBED! BREAK FREE!")
	_refresh_key_tiles()

	var warnings: PackedStringArray = []
	if grab_count >= 2:
		warnings.append(_tr_pair("Bị tóm lần %d — Đầu bếp siết chặt hơn!" % grab_count, "Grab #%d — The Chef grips tighter!" % grab_count))
	if carried_weight > 0.1:
		warnings.append(_tr_pair("Mang nặng (%.1f) làm tụt nhanh!" % carried_weight, "Heavy load (%.1f) drains faster!" % carried_weight))
	if low_stamina:
		warnings.append(_tr_pair("Thể lực thấp!", "Low stamina!"))

	if penalty_label:
		penalty_label.visible = not warnings.is_empty()
		penalty_label.text = " | ".join(warnings)
		penalty_label.modulate = Color(1.0, 0.45, 0.25, 1.0)

	if status_label:
		status_label.text = _fmt_keys(_tr_pair("Nhấn luân phiên [W/A/S/D] để có 100% lực thoát!", "Alternate [W/A/S/D] for 100% escape power!"))
		status_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

	update_struggle(18.0, 1.0)


func update_struggle(progress: float, time_ratio: float) -> void:
	if escape_bar:
		escape_bar.value = clampf(progress, 0.0, 100.0)
		if progress >= 70.0:
			escape_bar.modulate = Color(0.35, 1.0, 0.45, 1.0)
		elif progress >= 40.0:
			escape_bar.modulate = Color(1.0, 0.88, 0.25, 1.0)
		else:
			escape_bar.modulate = Color(1.0, 0.50, 0.20, 1.0)

	if time_bar:
		time_bar.value = clampf(time_ratio * 100.0, 0.0, 100.0)
		time_bar.modulate = Color(1.0, 0.20, 0.20, 1.0)


func on_key_pressed(action_name: String, is_alternating: bool) -> void:
	if _key_flash_timers.has(action_name):
		_key_flash_timers[action_name] = 0.16
		_apply_key_visual(action_name, is_alternating)
	if status_label:
		if is_alternating:
			status_label.text = _fmt_keys(_tr_pair("Tốt! Tiếp tục nhấn luân phiên [W/A/S/D]!", "Good! Keep alternating [W/A/S/D]!"))
			status_label.modulate = Color(0.55, 1.0, 0.65, 1.0)
		else:
			status_label.text = _tr_pair("Đổi phím khác! Nhấn trùng chỉ được 45% lực!", "Switch keys! Repeating only gives 45% power!")
			status_label.modulate = Color(1.0, 0.70, 0.25, 1.0)


func on_grip_surge() -> void:
	_surge_flash_timer = 0.35
	if status_label:
		status_label.text = _tr_pair("ĐẦU BẾP SIẾT MẠNH! NHẤN NHANH HƠN!", "CHEF GRIP SURGE! MASH FASTER!")
		status_label.modulate = Color(1.0, 0.30, 0.30, 1.0)


func on_death_sequence(_duration: float) -> void:
	_is_death_fading = true
	if status_label:
		status_label.text = _tr_pair("KHÔNG THỂ THOÁT...", "CANNOT ESCAPE...")
		status_label.modulate = Color(1.0, 0.15, 0.15, 1.0)


func hide_overlay() -> void:
	visible = false
	_is_death_fading = false


func _apply_key_visual(action_name: String, is_alternating: bool = true) -> void:
	var tile: PanelContainer = null
	match action_name:
		"move_forward":
			tile = key_w
		"move_left":
			tile = key_a
		"move_back":
			tile = key_s
		"move_right":
			tile = key_d
	if tile == null:
		return

	if float(_key_flash_timers.get(action_name, 0.0)) > 0.0:
		tile.modulate = Color(0.35, 1.0, 0.45, 1.0) if is_alternating else Color(1.0, 0.65, 0.20, 1.0)
	else:
		tile.modulate = Color(0.85, 0.85, 0.90, 1.0)
