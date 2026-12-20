extends Control
class_name MouseInventoryRingsUI
## Minimalist hand-drawn 3-circle inventory HUD showing the 3 items the mouse is currently holding.
## Replaces cluttered legacy stat panels with clean ink-outlined vintage amber rings.

signal active_slot_changed(slot_index: int)

const SLOT_COUNT := 3

var slots: Array[Dictionary] = [
	{ "icon": "", "label": "" },
	{ "icon": "", "label": "" },
	{ "icon": "", "label": "" },
]
var active_slot: int = 0

var _slot_panels: Array[PanelContainer] = []
var _slot_icon_labels: Array[Label] = []
var _slot_name_label: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -118.0
	offset_bottom = -16.0
	_build_rings()
	_refresh_visuals()


func _build_rings() -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	_slot_name_label = Label.new()
	_slot_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_name_label.add_theme_font_size_override("font_size", 14)
	_slot_name_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.56))
	_slot_name_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02))
	_slot_name_label.add_theme_constant_override("outline_size", 5)
	_slot_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_slot_name_label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hbox)

	for i in SLOT_COUNT:
		var ring := PanelContainer.new()
		ring.custom_minimum_size = Vector2(70, 70)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var icon_lbl := Label.new()
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 28)
		icon_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.68))
		icon_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02))
		icon_lbl.add_theme_constant_override("outline_size", 5)
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_child(icon_lbl)

		hbox.add_child(ring)
		_slot_panels.append(ring)
		_slot_icon_labels.append(icon_lbl)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_slot((active_slot + SLOT_COUNT - 1) % SLOT_COUNT)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_slot((active_slot + 1) % SLOT_COUNT)


func select_slot(idx: int) -> void:
	active_slot = clampi(idx, 0, SLOT_COUNT - 1)
	_refresh_visuals()
	active_slot_changed.emit(active_slot)


func add_item(icon: String, label: String) -> bool:
	for i in SLOT_COUNT:
		if str(slots[i]["icon"]).is_empty():
			slots[i] = { "icon": icon, "label": label }
			active_slot = i
			_refresh_visuals()
			return true
	# If all 3 rings are full, replace active slot
	slots[active_slot] = { "icon": icon, "label": label }
	_refresh_visuals()
	return true


func remove_item_by_label(label_substring: String) -> void:
	for i in SLOT_COUNT:
		if str(slots[i]["label"]).find(label_substring) != -1:
			slots[i] = { "icon": "", "label": "" }
			_refresh_visuals()
			return


func clear_all() -> void:
	for i in SLOT_COUNT:
		slots[i] = { "icon": "", "label": "" }
	active_slot = 0
	_refresh_visuals()


func _refresh_visuals() -> void:
	var any_item := false
	for i in SLOT_COUNT:
		if not str(slots[i]["icon"]).is_empty():
			any_item = true
			break

	if any_item and str(slots[active_slot]["icon"]).is_empty():
		for i in SLOT_COUNT:
			if not str(slots[i]["icon"]).is_empty():
				active_slot = i
				break

	for i in _slot_panels.size():
		var icon_txt := str(slots[i]["icon"])
		var has_item := not icon_txt.is_empty()
		_slot_panels[i].visible = has_item
		if not has_item:
			continue

		var is_sel := (i == active_slot)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.11, 0.06, 0.86) if is_sel else Color(0.09, 0.06, 0.03, 0.72)
		sb.border_color = Color(0.98, 0.76, 0.24, 1.0) if is_sel else Color(0.05, 0.03, 0.015, 0.98)
		var bw := 4 if is_sel else 3
		sb.border_width_left = bw
		sb.border_width_top = bw
		sb.border_width_right = bw
		sb.border_width_bottom = bw
		sb.corner_radius_top_left = 36
		sb.corner_radius_top_right = 36
		sb.corner_radius_bottom_left = 36
		sb.corner_radius_bottom_right = 36
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
		sb.shadow_size = 5
		_slot_panels[i].add_theme_stylebox_override("panel", sb)
		_slot_icon_labels[i].text = icon_txt

	visible = any_item
	if _slot_name_label:
		var lbl := str(slots[active_slot]["label"])
		_slot_name_label.text = lbl if any_item and not lbl.is_empty() else ""
