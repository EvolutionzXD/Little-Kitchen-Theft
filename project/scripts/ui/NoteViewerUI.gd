extends CanvasLayer
class_name NoteViewerUI
## Modal reader UI for NoteItem clues. Pauses gameplay cleanly and closes on [Q] / [Esc] / Button.

signal note_closed

@onready var title_label: Label = $CenterContainer/Panel/VBox/TitleLabel
@onready var body_label: RichTextLabel = $CenterContainer/Panel/VBox/BodyLabel
@onready var close_button: Button = $CenterContainer/Panel/VBox/CloseButton

var is_open: bool = false
var _opened_frame: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if close_button:
		close_button.pressed.connect(close_note)


func open_note(title: String, body: String) -> void:
	is_open = true
	_opened_frame = Engine.get_process_frames()
	visible = true
	if title_label:
		title_label.text = title
	if body_label:
		body_label.text = body
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state"):
		gm.set_state(gm.GameState.PAUSED)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_note() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state") and int(gm.get("current_state")) == gm.GameState.PAUSED:
		gm.set_state(gm.GameState.PLAYING)
	note_closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if Engine.get_process_frames() <= _opened_frame:
		return
	if event.is_action_pressed("env_interact") or event.is_action_pressed("pause"):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		close_note()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q or event.physical_keycode == KEY_ESCAPE:
			var vp := get_viewport()
			if vp:
				vp.set_input_as_handled()
			close_note()
