extends CanvasLayer
class_name DeathMenu
## Game Over menu shown on GameManager.player_died with Reset and Quit confirmation dialogs.

enum PendingAction {
	NONE,
	RESET,
	QUIT,
}

signal reset_confirmed
signal quit_confirmed_signal

@onready var reason_label: Label = $CenterContainer/Panel/VBox/ReasonLabel
@onready var stats_label: Label = $CenterContainer/Panel/VBox/StatsLabel
@onready var first_death_hint_label: Label = get_node_or_null("CenterContainer/Panel/VBox/FirstDeathHintLabel") as Label
@onready var main_buttons: HBoxContainer = $CenterContainer/Panel/VBox/MainButtons
@onready var reset_button: Button = $CenterContainer/Panel/VBox/MainButtons/ResetButton
@onready var quit_button: Button = $CenterContainer/Panel/VBox/MainButtons/QuitButton
@onready var confirm_panel: PanelContainer = $CenterContainer/Panel/VBox/ConfirmPanel
@onready var confirm_label: Label = $CenterContainer/Panel/VBox/ConfirmPanel/ConfirmVBox/ConfirmLabel
@onready var confirm_accept_button: Button = $CenterContainer/Panel/VBox/ConfirmPanel/ConfirmVBox/ConfirmButtons/ConfirmAcceptButton
@onready var confirm_cancel_button: Button = $CenterContainer/Panel/VBox/ConfirmPanel/ConfirmVBox/ConfirmButtons/ConfirmCancelButton

var pending_action: PendingAction = PendingAction.NONE
var quit_requested: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if confirm_panel:
		confirm_panel.visible = false

	if reset_button:
		reset_button.pressed.connect(request_reset_confirmation)
	if quit_button:
		quit_button.pressed.connect(request_quit_confirmation)
	if confirm_accept_button:
		confirm_accept_button.pressed.connect(func(): confirm_pending_action(true))
	if confirm_cancel_button:
		confirm_cancel_button.pressed.connect(cancel_confirmation)


func show_death_menu(reason: String, stats: Dictionary) -> void:
	visible = true
	pending_action = PendingAction.NONE
	quit_requested = false
	if confirm_panel:
		confirm_panel.visible = false
	if main_buttons:
		main_buttons.visible = true

	if reason_label:
		reason_label.text = reason if not reason.is_empty() else "Bị Lão Đầu Bếp tóm gọn!"

	var food := int(stats.get("food_count", 0))
	var incidents := int(stats.get("incident_count", 0))
	var grabs := int(stats.get("grab_count", 0))
	var time_sec := float(stats.get("survival_time", 0.0))
	var mins := int(time_sec) / 60
	var secs := int(time_sec) % 60
	if stats_label:
		stats_label.text = "Đồ ăn đã gom: %d | Số lần khả nghi: %d\nSố lần bị tóm: %d | Thời gian sống sót: %02d:%02d" % [food, incidents, grabs, mins, secs]

	if first_death_hint_label:
		var show_hint := bool(stats.get("show_first_death_hint", false))
		first_death_hint_label.visible = show_hint
		if show_hint:
			first_death_hint_label.text = "💡 Gợi ý lần đầu: Hãy đọc tờ Ghi chú lịch trình trước Tủ lạnh [Q], tận dụng Cầu dao tổng và các lỗ chuột để cắt đuôi Đầu bếp!"

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func request_reset_confirmation() -> void:
	pending_action = PendingAction.RESET
	if confirm_label:
		confirm_label.text = "Bạn có chắc muốn reset toàn bộ màn chơi và chơi lại từ đầu?"
	if confirm_accept_button:
		confirm_accept_button.text = "Xác nhận Reset"
	if confirm_panel:
		confirm_panel.visible = true


func request_quit_confirmation() -> void:
	pending_action = PendingAction.QUIT
	if confirm_label:
		confirm_label.text = "Bạn có chắc muốn thoát hoàn toàn khỏi game?"
	if confirm_accept_button:
		confirm_accept_button.text = "Xác nhận Thoát"
	if confirm_panel:
		confirm_panel.visible = true


func cancel_confirmation() -> void:
	pending_action = PendingAction.NONE
	if confirm_panel:
		confirm_panel.visible = false


func confirm_pending_action(allow_os_quit: bool = true) -> void:
	var action := pending_action
	pending_action = PendingAction.NONE
	if confirm_panel:
		confirm_panel.visible = false

	match action:
		PendingAction.RESET:
			visible = false
			reset_confirmed.emit()
			var gm := get_node_or_null("/root/GameManager")
			if gm and gm.has_method("reset_run"):
				gm.reset_run(DisplayServer.get_name() != "headless")
		PendingAction.QUIT:
			quit_requested = true
			quit_confirmed_signal.emit()
			get_tree().paused = false
			if allow_os_quit and DisplayServer.get_name() != "headless":
				get_tree().quit()
