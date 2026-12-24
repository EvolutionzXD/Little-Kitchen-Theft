extends CanvasLayer
class_name NoteViewerUI
## Modal reader UI for NoteItem clues. Pauses gameplay cleanly and closes on [Q] / [Esc] / Button.

signal note_closed

@onready var title_label: Label = $CenterContainer/Panel/VBox/TitleLabel
@onready var body_label: RichTextLabel = $CenterContainer/Panel/VBox/BodyLabel
@onready var close_button: Button = $CenterContainer/Panel/VBox/CloseButton

var is_open: bool = false
var _opened_frame: int = -1
var _image_rect: TextureRect = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if close_button:
		close_button.pressed.connect(close_note)


func _ensure_image_rect() -> void:
	if _image_rect != null and is_instance_valid(_image_rect):
		return
	var vbox := get_node_or_null("CenterContainer/Panel/VBox")
	if vbox == null:
		return
	_image_rect = TextureRect.new()
	_image_rect.name = "NoteImageRect"
	_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image_rect.custom_minimum_size = Vector2(520.0, 560.0)
	_image_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_image_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_image_rect.visible = false
	vbox.add_child(_image_rect)
	if body_label:
		vbox.move_child(_image_rect, body_label.get_index())


func open_note(title: String, body: String) -> void:
	is_open = true
	_opened_frame = Engine.get_process_frames()
	visible = true
	if _image_rect:
		_image_rect.visible = false
	if title_label:
		title_label.text = title
	if body_label:
		body_label.visible = true
		body_label.text = body
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("set_state"):
		gm.set_state(gm.GameState.PAUSED)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func open_image_note(title: String, tex_path: String) -> void:
	_ensure_image_rect()
	is_open = true
	_opened_frame = Engine.get_process_frames()
	visible = true
	if title_label:
		title_label.text = title
	var tex: Texture2D = null
	if FileAccess.file_exists(tex_path):
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(tex_path)) == OK:
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(tex_path):
		tex = load(tex_path) as Texture2D
	if _image_rect and tex != null:
		_image_rect.texture = tex
		_image_rect.visible = true
		if body_label:
			body_label.visible = false
	else:
		if _image_rect:
			_image_rect.visible = false
		if body_label:
			body_label.visible = true
			body_label.text = title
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
