extends CanvasLayer
class_name PrototypeHUD
## Debug HUD showing controls, mouse state, and active camera debug mode.

@onready var state_label: Label = $Panel/VBox/StateLabel
@onready var camera_mode_label: Label = $Panel/VBox/CameraModeLabel


func set_state_text(state_text: String) -> void:
	if state_label:
		state_label.text = "Trạng thái: " + state_text


func set_camera_mode_text(mode_text: String) -> void:
	if camera_mode_label:
		camera_mode_label.text = "Camera: " + mode_text
