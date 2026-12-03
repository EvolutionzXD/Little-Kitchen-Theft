extends CanvasLayer
class_name PrototypeHUD
## Debug HUD showing controls, stamina, loudness, detection %, Chef suspicion, camera mode, and prompts.

@onready var state_label: Label = $Panel/VBox/StateLabel
@onready var stamina_label: Label = $Panel/VBox/StaminaLabel
@onready var stamina_bar: ProgressBar = $Panel/VBox/StaminaBar
@onready var loudness_label: Label = $Panel/VBox/LoudnessLabel
@onready var detection_label: Label = $Panel/VBox/DetectionLabel
@onready var suspicion_label: Label = $Panel/VBox/SuspicionLabel
@onready var suspicion_bar: ProgressBar = $Panel/VBox/SuspicionBar
@onready var incident_label: Label = $Panel/VBox/IncidentLabel
@onready var chef_state_label: Label = $Panel/VBox/ChefStateLabel
@onready var camera_mode_label: Label = $Panel/VBox/CameraModeLabel
@onready var prompt_label: Label = $Panel/VBox/PromptLabel
@onready var caught_banner: Label = $CaughtBanner


func set_state_text(state_text: String) -> void:
	if state_label:
		state_label.text = "Trạng thái: " + state_text


func set_stamina(current: float, max_value: float, is_exhausted: bool) -> void:
	if stamina_label:
		var suffix := " (Hết sức)" if is_exhausted else ""
		stamina_label.text = "Thể lực: %.1f / %.1f%s" % [current, max_value, suffix]
	if stamina_bar:
		stamina_bar.max_value = maxf(max_value, 0.001)
		stamina_bar.value = clampf(current, 0.0, stamina_bar.max_value)
		stamina_bar.modulate = Color(1.0, 0.45, 0.45, 1.0) if is_exhausted else Color(1.0, 1.0, 1.0, 1.0)


func set_detection_info(loudness: float, detection_percent: float, zone_name: String, zone_multiplier: float) -> void:
	if loudness_label:
		loudness_label.text = "Độ ồn (Loudness): %.1f / 3.0 | Khu vực: %s (x%.2f)" % [loudness, zone_name, zone_multiplier]
	if detection_label:
		detection_label.text = "Nguy cơ bị phát hiện: %.1f%%" % detection_percent


func set_suspicion(suspicion: float, state_text: String) -> void:
	if suspicion_label:
		suspicion_label.text = "Nghi ngờ của Đầu bếp: %.1f%% — %s" % [suspicion, state_text]
	if suspicion_bar:
		suspicion_bar.value = clampf(suspicion, 0.0, 100.0)
		if suspicion >= 100.0:
			suspicion_bar.modulate = Color(1.0, 0.25, 0.25, 1.0)
		elif suspicion >= 75.0:
			suspicion_bar.modulate = Color(1.0, 0.55, 0.2, 1.0)
		elif suspicion >= 30.0:
			suspicion_bar.modulate = Color(1.0, 0.9, 0.25, 1.0)
		else:
			suspicion_bar.modulate = Color(0.65, 1.0, 0.7, 1.0)


func set_incident_count(count: int) -> void:
	if incident_label:
		if count > 3:
			incident_label.text = "Số lần khả nghi: %d (Cảnh giác gầm tủ!)" % count
			incident_label.modulate = Color(1.0, 0.55, 0.2, 1.0)
		else:
			incident_label.text = "Số lần khả nghi: %d" % count
			incident_label.modulate = Color(1.0, 1.0, 1.0, 1.0)


func set_chef_state(state_name: String) -> void:
	if chef_state_label:
		chef_state_label.text = "Đầu bếp: " + state_name


func set_camera_mode_text(mode_text: String) -> void:
	if camera_mode_label:
		camera_mode_label.text = "Camera: " + mode_text


func set_prompt_text(text: String) -> void:
	if prompt_label:
		prompt_label.text = text


func set_caught_banner_visible(show_banner: bool) -> void:
	if caught_banner:
		caught_banner.visible = show_banner
