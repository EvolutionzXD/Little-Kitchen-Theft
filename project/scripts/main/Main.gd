extends Node3D
## Root scene wiring the greybox level, mouse player, chef villain, and prototype HUD.

@onready var mouse_player: MouseController = $MousePlayer
@onready var chef_ai: ChefController = $ChefAI
@onready var prototype_hud: PrototypeHUD = $PrototypeHUD


func _ready() -> void:
	if mouse_player and prototype_hud:
		mouse_player.state_text_changed.connect(prototype_hud.set_state_text)
		if mouse_player.camera_rig:
			mouse_player.camera_rig.camera_mode_changed.connect(prototype_hud.set_camera_mode_text)
			prototype_hud.set_camera_mode_text(mouse_player.camera_rig.get_mode_name())

	if chef_ai and prototype_hud:
		chef_ai.mouse_caught_started.connect(func(): prototype_hud.set_caught_banner_visible(true))
		chef_ai.mouse_caught_finished.connect(func(): prototype_hud.set_caught_banner_visible(false))
