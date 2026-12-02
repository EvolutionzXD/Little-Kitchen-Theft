extends CanvasLayer
class_name PrototypeHUD
## Debug HUD showing controls, mouse state, active camera debug mode, and caught banner.

@onready var state_label: Label = $Panel/VBox/StateLabel
@onready var camera_mode_label: Label = $Panel/VBox/CameraModeLabel
@onready var caught_banner: Label = $CaughtBanner


func set_state_text(state_text: String) -> void:
	if state_label:
		state_label.text = "Trạng thái: " + state_text


func set_camera_mode_text(mode_text: String) -> void:
	if camera_mode_label:
		camera_mode_label.text = "Camera: " + mode_text


func set_caught_banner_visible(show_banner: bool) -> void:
	if caught_banner:
		caught_banner.visible = show_banner
