extends "res://scripts/interactables/InteractableBase.gd"
class_name InspectableProp
## ============================================================================
## InspectableProp — Data-Driven Reusable World Inspect Trigger (Zero if/else!)
## ============================================================================
## Attach to any prop/landmark and set `dialogue_id` matching an entry in
## `res://data/dialogues.json`. Pressing [E] plays the voice & subtitle cue!
## ============================================================================

@export var dialogue_id: String = "vent_inspect"
@export var one_shot_per_run: bool = false
@export var active_enabled: bool = true

var _voice_system: Node = null


func bind_voice_system(voice_sys: Node) -> void:
	_voice_system = voice_sys


func _ready() -> void:
	tiny_prompt_text = "[E] Interact"
	super._ready()


func _process(_delta: float) -> void:
	if not active_enabled:
		set_tiny_prompt_visible(false)
		_is_mouse_near = false
		return
	var in_rng := is_mouse_in_range()
	var now_near := in_rng and InteractableBase.report_prompt_candidate(self, get_mouse_dist_xz())
	var am_i := get_node_or_null("/root/AudioManager")
	var disp_lbl: String = str(am_i.call("tr_pair", "[E] Tương tác", "[E] Interact")) if (am_i and am_i.has_method("tr_pair") and tiny_prompt_text == "[E] Interact") else tiny_prompt_text
	set_tiny_prompt_visible(now_near, disp_lbl)
	_is_mouse_near = now_near


func _unhandled_input(event: InputEvent) -> void:
	if not active_enabled or not _is_mouse_near:
		return
	if event.is_action_pressed("interact"):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		if _voice_system and is_instance_valid(_voice_system) and _voice_system.has_method("play_cue"):
			_voice_system.call("play_cue", dialogue_id, one_shot_per_run)
