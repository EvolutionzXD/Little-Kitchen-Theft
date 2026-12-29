extends InteractableBase
class_name MemoryEchoProp
## ============================================================================
## MemoryEchoProp — Prologue-to-Act-1 Lore Collectible (4 Memory Echoes)
## ============================================================================
## Scattered across the 4 main restaurant rooms on real furniture/appliances:
##   1) memory_newspaper       — Parisian night crosswalk crash newspaper (Boss Office — Executive Desk)
##   2) memory_crayon_drawing  — Child's crayon drawing from the Prologue tunnel (Dining Hall — Dining Table)
##   3) memory_scarf           — Small coral-pink scarf matching Mouse's own (Storage — Supply Crate)
##   4) memory_headlight_shard — Broken sedan headlight shard (Kitchen — Central Prep Island)
## Interacting triggers a 0.22s Surreal Monochrome Glitch flash + subconscious cue.
## Collecting all 4/4 unlocks Ending 9: Secret Lore Ending ("The Voice Within")!
## ============================================================================

signal echo_collected(echo_id: String, total_count: int)

const STATIC_SHADER: Shader = preload("res://shaders/limbo_void_static.gdshader")
const CRAYON_TEX_PATH := "res://assets/textures/prologue_crayon_holding_hands.png"
const STATIC_SFX_PATH := "res://assets/audio/sfx/prologue_void_static.wav"

@export var echo_id: String = "memory_newspaper"
@export var echo_kind: String = "newspaper"
@export var dialogue_cue: String = "memory_echo_1"
@export var label_vi: String = "Tờ báo vụ tai nạn"
@export var label_en: String = "Crash Newspaper"

var collected: bool = false
var _visual_root: Node3D = null
var _glint_light: OmniLight3D = null
var _bob_t: float = 0.0
var _base_vis_y: float = 0.0
var _glitch_layer: CanvasLayer = null
var _glitch_sfx: AudioStreamPlayer = null


func _ready() -> void:
	interact_radius = 1.15
	max_height_diff = 0.85
	tiny_prompt_offset = Vector3(0.0, 0.34, 0.0)
	tiny_prompt_text = "[E] Ký ức"
	super._ready()
	add_to_group("memory_echoes")
	_build_visual()
	call_deferred("snap_to_supporting_surface")
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("run_reset") and not gm.run_reset.is_connected(reset_echo):
		gm.run_reset.connect(reset_echo)


func snap_to_supporting_surface() -> void:
	## Downward physics raycast snaps this Memory Echo flush onto its supporting furniture/appliance (0.00m hover!).
	if not is_inside_tree() or get_world_3d() == null:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var from_p := global_position + Vector3(0.0, 0.35, 0.0)
	var to_p := global_position + Vector3(0.0, -2.50, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p, 1)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var hit_y: float = (hit["position"] as Vector3).y
		global_position.y = hit_y


func reset_echo() -> void:
	collected = false
	_is_mouse_near = false
	if _visual_root:
		_visual_root.visible = true
	if _glint_light:
		_glint_light.visible = true
	set_tiny_prompt_visible(false)
	call_deferred("snap_to_supporting_surface")


func _build_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "MemoryEchoVisual"
	add_child(_visual_root)

	match echo_kind:
		"newspaper":
			var paper := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.36, 0.012, 0.26)
			paper.mesh = bm
			paper.material_override = make_ink_material(Color(0.88, 0.84, 0.74), 0.85, 0.0)
			paper.position = Vector3(0.0, 0.006, 0.0)
			_visual_root.add_child(paper)
			# Dark headline bar + monochrome accident photo box
			var head := MeshInstance3D.new()
			var hm := BoxMesh.new()
			hm.size = Vector3(0.30, 0.012, 0.04)
			head.mesh = hm
			head.material_override = make_ink_material(Color(0.12, 0.12, 0.14), 0.9, 0.0)
			head.position = Vector3(0.0, 0.009, -0.07)
			_visual_root.add_child(head)
			var photo := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.14, 0.012, 0.11)
			photo.mesh = pm
			photo.material_override = make_ink_material(Color(0.24, 0.25, 0.28), 0.85, 0.0)
			photo.position = Vector3(-0.07, 0.009, 0.03)
			_visual_root.add_child(photo)

		"crayon":
			var sheet := MeshInstance3D.new()
			var qm := BoxMesh.new()
			qm.size = Vector3(0.34, 0.008, 0.26)
			sheet.mesh = qm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.95, 0.93, 0.88)
			mat.roughness = 0.88
			if ResourceLoader.exists(CRAYON_TEX_PATH):
				mat.albedo_texture = load(CRAYON_TEX_PATH) as Texture2D
			if _shared_outline_mat:
				mat.next_pass = _shared_outline_mat
			sheet.material_override = mat
			sheet.position = Vector3(0.0, 0.004, 0.0)
			_visual_root.add_child(sheet)

		"scarf":
			var cloth := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.28, 0.045, 0.16)
			cloth.mesh = cm
			cloth.material_override = make_ink_material(Color(0.90, 0.50, 0.48), 0.86, 0.0)
			cloth.position = Vector3(0.0, 0.0225, 0.0)
			_visual_root.add_child(cloth)
			var tail := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.18, 0.025, 0.09)
			tail.mesh = tm
			tail.material_override = make_ink_material(Color(0.84, 0.44, 0.42), 0.86, 0.0)
			tail.position = Vector3(0.12, 0.0125, 0.08)
			tail.rotation_degrees.y = 28.0
			_visual_root.add_child(tail)

		_: # "shard" — broken Parisian sedan headlight shard
			var shard := MeshInstance3D.new()
			var sm := PrismMesh.new()
			sm.size = Vector3(0.22, 0.075, 0.16)
			shard.mesh = sm
			var gmat := StandardMaterial3D.new()
			gmat.albedo_color = Color(0.96, 0.94, 0.84, 0.88)
			gmat.emission_enabled = true
			gmat.emission = Color(1.0, 0.95, 0.78)
			gmat.emission_energy_multiplier = 0.9
			gmat.roughness = 0.12
			gmat.metallic = 0.25
			gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if _shared_outline_mat:
				gmat.next_pass = _shared_outline_mat
			shard.material_override = gmat
			shard.position = Vector3(0.0, 0.0375, 0.0)
			shard.rotation_degrees = Vector3(0.0, 32.0, 0.0)
			_visual_root.add_child(shard)

	_base_vis_y = _visual_root.position.y

	# Subtle ghostly white-gold shimmer so observant players spot Memory Echoes even in Blackout!
	# Tight distance_fade ensures zero GPU light cost from other rooms.
	_glint_light = OmniLight3D.new()
	_glint_light.position = Vector3(0.0, 0.22, 0.0)
	_glint_light.light_color = Color(0.96, 0.95, 0.88)
	_glint_light.light_energy = 0.36
	_glint_light.omni_range = 1.45
	_glint_light.shadow_enabled = false
	_glint_light.distance_fade_enabled = true
	_glint_light.distance_fade_begin = 3.5
	_glint_light.distance_fade_length = 2.0
	_glint_light.set_meta("keep_on_in_blackout", true)
	add_child(_glint_light)


func _process(delta: float) -> void:
	if collected:
		set_tiny_prompt_visible(false)
		_is_mouse_near = false
		return

	_bob_t += delta
	if _glint_light:
		_glint_light.light_energy = 0.28 + 0.18 * (0.5 + 0.5 * sin(_bob_t * 2.8))

	if _mouse == null or not is_instance_valid(_mouse):
		if is_inside_tree() and get_tree() != null:
			_mouse = get_tree().get_first_node_in_group("player") as MouseController
	if _mouse == null or not is_instance_valid(_mouse):
		return

	var in_rng := is_mouse_in_range()
	var now_near := in_rng and InteractableBase.report_prompt_candidate(self, get_mouse_dist_xz())
	_is_mouse_near = now_near
	var am := get_node_or_null("/root/AudioManager")
	var prompt_txt: String = str(am.call("tr_pair", "[E] Chạm ký ức (%s)" % label_vi, "[E] Touch memory (%s)" % label_en)) if (am and am.has_method("tr_pair")) else ("[E] Chạm ký ức (%s)" % label_vi)
	set_tiny_prompt_visible(now_near, prompt_txt)


func _unhandled_input(event: InputEvent) -> void:
	if collected or not _is_mouse_near:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact") and InteractableBase.is_best_prompt_candidate(self):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		trigger_collect()


func trigger_collect() -> bool:
	if collected:
		return false
	collected = true
	_is_mouse_near = false
	set_tiny_prompt_visible(false)
	if _visual_root:
		_visual_root.visible = false
	if _glint_light:
		_glint_light.visible = false

	var gm := get_node_or_null("/root/GameManager")
	var total := 1
	if gm and gm.has_method("collect_memory_echo"):
		total = int(gm.call("collect_memory_echo", echo_id))

	_trigger_surreal_monochrome_flash()

	# Play subconscious cue for this memory (and completion cue on 4/4!)
	var svs := get_tree().get_first_node_in_group("subconscious_voice") if (is_inside_tree() and get_tree() != null) else null
	if svs and svs.has_method("play_cue"):
		var cue_to_play := "memory_echo_complete" if total >= 4 else dialogue_cue
		svs.call("play_cue", cue_to_play, true)

	# Bilingual HUD toast
	var hud := get_tree().get_first_node_in_group("hud") if (is_inside_tree() and get_tree() != null) else null
	var am := get_node_or_null("/root/AudioManager")
	if hud and hud.has_method("show_notification"):
		var msg := ""
		if total >= 4:
			msg = str(am.call("tr_pair",
				"✨ Ký ức 4/4 đã trọn vẹn! Thoát ra ngoài để mở Secret Lore Ending!",
				"✨ All 4/4 Memories Recovered! Escape to unlock the Secret Lore Ending!"
			)) if (am and am.has_method("tr_pair")) else "✨ Ký ức 4/4 đã trọn vẹn! Thoát ra ngoài để mở Secret Lore Ending!"
		else:
			msg = str(am.call("tr_pair",
				"✨ Mảnh ký ức (%d/4): %s" % [total, label_vi],
				"✨ Memory Echo (%d/4): %s" % [total, label_en]
			)) if (am and am.has_method("tr_pair")) else ("✨ Mảnh ký ức (%d/4): %s" % [total, label_vi])
		hud.call("show_notification", msg, 4.2)

	echo_collected.emit(echo_id, total)
	return true


func _trigger_surreal_monochrome_flash() -> void:
	## 0.22s Surreal Monochrome CRT Glitch flash matching Prologue's Limbo aesthetic!
	if _mouse and is_instance_valid(_mouse) and _mouse.camera_rig and _mouse.camera_rig.has_method("add_trauma"):
		_mouse.camera_rig.add_trauma(0.32)
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return

	if _glitch_sfx == null:
		_glitch_sfx = AudioStreamPlayer.new()
		_glitch_sfx.name = "MemoryGlitchSFX"
		_glitch_sfx.bus = &"SFX"
		_glitch_sfx.volume_db = -6.0
		if ResourceLoader.exists(STATIC_SFX_PATH):
			_glitch_sfx.stream = load(STATIC_SFX_PATH) as AudioStream
		add_child(_glitch_sfx)
	if _glitch_sfx and _glitch_sfx.stream != null:
		_glitch_sfx.play()

	if _glitch_layer and is_instance_valid(_glitch_layer):
		_glitch_layer.queue_free()
	_glitch_layer = CanvasLayer.new()
	_glitch_layer.name = "MemoryEchoGlitchLayer"
	_glitch_layer.layer = 28
	add_child(_glitch_layer)

	var mono_flash := ColorRect.new()
	mono_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	mono_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mono_flash.color = Color(0.92, 0.94, 0.98, 0.78)
	_glitch_layer.add_child(mono_flash)

	var static_rect := ColorRect.new()
	static_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	static_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var smat := ShaderMaterial.new()
	smat.shader = STATIC_SHADER
	smat.set_shader_parameter("intensity", 0.92)
	static_rect.material = smat
	_glitch_layer.add_child(static_rect)

	var tw := create_tween()
	tw.tween_property(mono_flash, "color", Color(0.02, 0.02, 0.03, 0.85), 0.07)
	tw.tween_property(mono_flash, "color", Color(0.94, 0.96, 1.0, 0.50), 0.06)
	tw.tween_property(mono_flash, "color:a", 0.0, 0.09)
	tw.parallel().tween_method(func(v: float):
		if is_instance_valid(smat):
			smat.set_shader_parameter("intensity", v)
	, 0.92, 0.0, 0.22)
	tw.tween_callback(func():
		if _glitch_sfx and is_instance_valid(_glitch_sfx):
			_glitch_sfx.stop()
		if _glitch_layer and is_instance_valid(_glitch_layer):
			_glitch_layer.queue_free()
			_glitch_layer = null
	)


func _exit_tree() -> void:
	if _glitch_sfx and is_instance_valid(_glitch_sfx):
		_glitch_sfx.stop()
		_glitch_sfx.stream = null
	if _glitch_layer and is_instance_valid(_glitch_layer):
		_glitch_layer.queue_free()
		_glitch_layer = null
