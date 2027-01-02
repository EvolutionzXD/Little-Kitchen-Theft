extends Node3D
## ============================================================================
## Main — Root Game Scene Coordinator (Composition Root)
## ============================================================================
## Responsibilities:
##   - Wires all runtime subsystems: MousePlayer, ChefAI, ChefSuspicion, Kitchen_Greybox,
##     AlleyIntroSequence, HelloNeighborPuzzleSystem, AtmosphereDarknessController,
##     BananaPeelProp items, OutOfBoundsDeadzone, and all UI overlays (MainMenu, PauseMenu,
##     PrototypeHUD, StruggleOverlay, DeathMenu, EndingScreen, NoteViewerUI, MouseSenseUI).
##   - Bridges global signals from GameManager & AudioManager to gameplay and HUD layers.
##   - Manages debug hotkeys (F2 Overview Cam, F4 Vision Drawer, M Minimap).
## ============================================================================

const BANANA_PEEL_SCRIPT := preload("res://scripts/interactables/BananaPeelProp.gd")
const PEBBLE_ITEM_SCRIPT := preload("res://scripts/interactables/PebbleItem.gd")
const SUBCONSCIOUS_VOICE_SCRIPT := preload("res://scripts/audio/SubconsciousVoiceSystem.gd")
const STREET_CHASE_SCENE := preload("res://scenes/levels/StreetChaseRun.tscn")
const ACT_SAVE_PATH := "user://act_save.cfg"
const ACT0_INTRO_SCRIPT := preload("res://scripts/main/Act0IntroSequence.gd")
const OLD_RAT_NPC_SCRIPT := preload("res://scripts/interactables/AlleyRatGuideNPC.gd")
const BASEMENT_VENT_SCRIPT := preload("res://scripts/interactables/BasementCreatureVent.gd")

@onready var mouse_player: MouseController = $MousePlayer
@onready var chef_ai: ChefController = $ChefAI
@onready var chef_suspicion: ChefSuspicion = $ChefSuspicion
@onready var kitchen_level: Node3D = $Kitchen_Greybox
@onready var prototype_hud: PrototypeHUD = $PrototypeHUD
@onready var struggle_overlay: StruggleOverlay = $StruggleOverlay
@onready var death_menu: DeathMenu = $DeathMenu
@onready var note_viewer_ui: NoteViewerUI = get_node_or_null("NoteViewerUI") as NoteViewerUI
@onready var ending_screen: EndingScreen = get_node_or_null("EndingScreen") as EndingScreen
@onready var mouse_sense_ui: MouseSenseUI = get_node_or_null("MouseSenseUI") as MouseSenseUI
@onready var pause_menu: PauseMenu = get_node_or_null("PauseMenu") as PauseMenu
@onready var main_menu: MainMenu = get_node_or_null("MainMenu") as MainMenu

var _debug_overview_cam: Camera3D = null
var _debug_vision_drawer: DebugVisionDrawer = null
var _debug_cam_active: bool = false
var _puzzle_system: HelloNeighborPuzzleSystem = null
var _darkness_controller: AtmosphereDarknessController = null
var _oob_deadzone: OutOfBoundsDeadzone = null
var _alley_intro: AlleyIntroSequence = null
var _subconscious_voice: Node = null
var _initial_mouse_spawn: Vector3 = Vector3(-1.5, 0.12, 4.5)
var _active_poison_auras: Dictionary = {}
var _active_chase_node: Node = null
var _current_act: int = 0
var _act2_saved_ending_id: String = "BAD_ENDING"
var _act2_saved_stats: Dictionary = {}
var _act0_intro: Node = null
var _old_rat_npc: Node3D = null
var _basement_vent: Node3D = null
var _act0_obj_layer: CanvasLayer = null
var _act0_obj_label: Label = null


func _ready() -> void:
	if mouse_player:
		_initial_mouse_spawn = Vector3(
			mouse_player.global_position.x,
			maxf(mouse_player.global_position.y, 0.16),
			mouse_player.global_position.z
		)
	_setup_atmosphere_particles()
	if OS.has_feature("web") and kitchen_level:
		# WebGL2 renders sky & fog brighter in sRGB -> darken BEFORE AtmosphereDarknessController caches base values!
		for we in kitchen_level.find_children("*", "WorldEnvironment", true, false):
			if we is WorldEnvironment and (we as WorldEnvironment).environment != null:
				var we_env := (we as WorldEnvironment).environment
				we_env.background_energy_multiplier = 0.22
				we_env.ambient_light_energy = minf(we_env.ambient_light_energy, 0.18)
				we_env.fog_light_color = Color(0.012, 0.015, 0.024, 1.0)
				we_env.tonemap_exposure = 0.85
	elif RenderingServer.get_current_rendering_method() == "gl_compatibility" and kitchen_level:
		# Desktop GL Compatibility: preserve rich night sky & balanced ambient fill so alley walls aren't pitch black!
		for we in kitchen_level.find_children("*", "WorldEnvironment", true, false):
			if we is WorldEnvironment and (we as WorldEnvironment).environment != null:
				var we_env := (we as WorldEnvironment).environment
				we_env.background_energy_multiplier = 0.90
				we_env.ambient_light_energy = maxf(we_env.ambient_light_energy, 0.36)
				we_env.fog_light_color = Color(0.04, 0.048, 0.075, 1.0)
				we_env.tonemap_exposure = 1.0
	_setup_darkness_controller()
	_setup_puzzle_system()
	_setup_alley_intro()
	_setup_alley_pebbles()
	_setup_banana_peels()
	_setup_out_of_bounds_deadzone()
	_setup_debug_tools()
	if mouse_player and prototype_hud:
		mouse_player.state_text_changed.connect(prototype_hud.set_state_text)
		mouse_player.stamina_changed.connect(prototype_hud.set_stamina)
		mouse_player.detection_changed.connect(prototype_hud.set_detection_info)
		mouse_player.climb_prompt_changed.connect(prototype_hud.set_prompt_text)
		prototype_hud.set_stamina(
			mouse_player.current_stamina,
			mouse_player.sprint_stamina,
			mouse_player.is_exhausted
		)
		prototype_hud.set_detection_info(
			mouse_player.current_loudness,
			mouse_player.detection_percent,
			mouse_player.current_zone_name,
			mouse_player.current_zone_multiplier
		)
		if mouse_player.camera_rig:
			mouse_player.camera_rig.camera_mode_changed.connect(func(mode_text: String):
				prototype_hud.set_camera_mode_text(mode_text)
				prototype_hud.sync_camera_mode_index(int(mouse_player.camera_rig.current_mode))
			)
			prototype_hud.set_camera_mode_text(mouse_player.camera_rig.get_mode_name())
			prototype_hud.sync_camera_mode_index(int(mouse_player.camera_rig.current_mode))
			prototype_hud.sync_sensitivity_value(mouse_player.camera_rig.mouse_sensitivity)
			prototype_hud.settings_camera_mode_selected.connect(func(idx: int):
				mouse_player.camera_rig.set_camera_mode(idx as CameraRig.CameraMode)
			)
			prototype_hud.settings_sensitivity_changed.connect(func(val: float):
				mouse_player.camera_rig.mouse_sensitivity = val
			)
			prototype_hud.settings_closed.connect(func():
				if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
					mouse_player.camera_rig.sync_mouse_capture_state()
			)
		prototype_hud.settings_restart_requested.connect(func():
			var gm_r := get_node_or_null("/root/GameManager")
			if gm_r and gm_r.has_method("reset_run"):
				gm_r.reset_run()
		)

	if mouse_player and struggle_overlay:
		mouse_player.struggle_key_pressed.connect(struggle_overlay.on_key_pressed)
		mouse_player.struggle_key_pressed.connect(func(_k: String, _is_alt: bool):
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("struggle_tap", -4.0, randf_range(0.92, 1.12))
		)
		mouse_player.struggle_grip_surged.connect(struggle_overlay.on_grip_surge)
		mouse_player.death_sequence_started.connect(struggle_overlay.on_death_sequence)

	if chef_suspicion:
		chef_suspicion.mouse_detected.connect(func():
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("chef_alert", -2.0)
		)

	if note_viewer_ui and note_viewer_ui.has_signal("note_closed"):
		note_viewer_ui.note_closed.connect(func():
			var am := get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_sfx_2d"):
				am.play_sfx_2d("note_flip", -4.0)
		)

	if chef_suspicion and mouse_player and prototype_hud:
		chef_suspicion.suspicion_changed.connect(prototype_hud.set_suspicion)
		chef_suspicion.suspicion_incident_changed.connect(prototype_hud.set_incident_count)
		chef_suspicion.hearing_zone_changed.connect(prototype_hud.set_hearing_zone)
		chef_suspicion.bind_mouse(mouse_player)
		prototype_hud.set_incident_count(chef_suspicion.suspicion_incident_count)
		prototype_hud.set_hearing_zone(chef_suspicion.current_hearing_zone_text)

	if chef_ai and kitchen_level:
		var schedule_root := kitchen_level.get_node_or_null("ChefSchedulePoints")
		if schedule_root:
			chef_ai.set_patrol_markers(schedule_root.get_children())
		var rooms_root := kitchen_level.get_node_or_null("RoomZones")
		if rooms_root:
			chef_ai.register_room_zones(rooms_root.get_children())

	if chef_ai and mouse_player and chef_suspicion:
		chef_ai.bind_references(mouse_player, chef_suspicion)
		if chef_ai.has_signal("chef_footstep"):
			chef_ai.chef_footstep.connect(_on_chef_footstep)
		if chef_ai.has_signal("chef_mutter_line"):
			chef_ai.chef_mutter_line.connect(_on_chef_mutter_line)
		if chef_ai.has_signal("trap_placed"):
			chef_ai.trap_placed.connect(_on_chef_trap_placed)
		if chef_ai.has_signal("bait_placed"):
			chef_ai.bait_placed.connect(_on_chef_bait_placed)
		if chef_ai.has_signal("annoyance_level_changed"):
			chef_ai.annoyance_level_changed.connect(_on_chef_annoyance_level_changed)
		if prototype_hud:
			chef_ai.mouse_caught_started.connect(func(): prototype_hud.set_caught_banner_visible(true))
			chef_ai.mouse_caught_finished.connect(func(): prototype_hud.set_caught_banner_visible(false))
			chef_ai.ai_state_changed.connect(prototype_hud.set_chef_state)
			chef_ai.chase_fear_changed.connect(prototype_hud.set_chase_fear)
			prototype_hud.set_chef_state(chef_ai.get_state_name())
			prototype_hud.bind_minimap(chef_ai, mouse_player)
			prototype_hud.settings_debug_camera_toggled.connect(_set_debug_overview_camera)
			prototype_hud.settings_debug_vision_toggled.connect(_set_debug_vision_enabled)
		if _debug_vision_drawer:
			_debug_vision_drawer.bind_targets(chef_ai, mouse_player, chef_suspicion)
		if mouse_sense_ui:
			mouse_sense_ui.bind_targets(mouse_player, chef_ai, chef_suspicion)

	if kitchen_level and prototype_hud:
		_sync_non_overlapping_cheeses()
		_bind_level_interactables(kitchen_level)
		call_deferred("_bind_expansion_interactables")

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		if gm.has_signal("state_changed"):
			gm.state_changed.connect(_on_game_state_changed)
		if gm.has_signal("struggle_started"):
			gm.struggle_started.connect(_on_struggle_started)
		if gm.has_signal("struggle_updated"):
			gm.struggle_updated.connect(_on_struggle_updated)
		if gm.has_signal("struggle_escaped"):
			gm.struggle_escaped.connect(_on_struggle_escaped)
		if gm.has_signal("player_died"):
			gm.player_died.connect(_on_player_died)
		if gm.has_signal("food_collected") and prototype_hud:
			gm.food_collected.connect(prototype_hud.set_food_count)
			prototype_hud.set_food_count(int(gm.get("food_count")), float(gm.get("carried_weight")))
		if gm.has_signal("royal_cheese_stashed"):
			gm.royal_cheese_stashed.connect(_refresh_objective_status)
		if gm.has_signal("game_escaped"):
			gm.game_escaped.connect(_on_game_escaped)
		if gm.has_signal("run_reset"):
			gm.run_reset.connect(_on_run_reset)

	_setup_menus_and_settings()


func _bind_level_interactables(node: Node) -> void:
	if node is HighShelfLoot:
		var loot := node as HighShelfLoot
		if not loot.prompt_changed.is_connected(prototype_hud.set_prompt_text):
			loot.prompt_changed.connect(prototype_hud.set_prompt_text)
		if not loot.has_meta("_hud_loot_bound"):
			loot.set_meta("_hud_loot_bound", true)
			loot.loot_interacted.connect(func(msg: String, _ok: bool): prototype_hud.set_prompt_text(msg))
	elif node is ElectricalWire:
		var wire := node as ElectricalWire
		if not wire.prompt_changed.is_connected(prototype_hud.set_prompt_text):
			wire.prompt_changed.connect(prototype_hud.set_prompt_text)
	elif node is KitchenTimer:
		var timer := node as KitchenTimer
		timer.bind_mouse(mouse_player)
		if not timer.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			timer.prompt_requested.connect(prototype_hud.set_prompt_text)
	elif node is NoteItem:
		var note := node as NoteItem
		note.bind_mouse(mouse_player)
		if not note.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			note.prompt_requested.connect(prototype_hud.set_prompt_text)
		if not note.note_opened.is_connected(_on_note_opened):
			note.note_opened.connect(_on_note_opened)
	elif node is Chewable:
		var chew := node as Chewable
		chew.bind_mouse(mouse_player)
		if not chew.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			chew.prompt_requested.connect(prototype_hud.set_prompt_text)
		if not chew.chew_progress_changed.is_connected(prototype_hud.set_chew_progress):
			chew.chew_progress_changed.connect(prototype_hud.set_chew_progress)
	elif node is EscapeZone:
		var ez := node as EscapeZone
		ez.bind_targets(mouse_player, chef_suspicion)
		if not ez.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			ez.prompt_requested.connect(prototype_hud.set_prompt_text)
	elif node is StashZone:
		var sz := node as StashZone
		if not sz.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			sz.prompt_requested.connect(prototype_hud.set_prompt_text)
	elif node is HeavyFoodItem:
		var hf := node as HeavyFoodItem
		hf.bind_mouse(mouse_player)
		if not hf.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			hf.prompt_requested.connect(prototype_hud.set_prompt_text)
	elif node is CheeseCollectible:
		var cc := node as CheeseCollectible
		cc.bind_mouse(mouse_player)
		if not cc.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			cc.prompt_requested.connect(prototype_hud.set_prompt_text)
		if not cc.poison_aura_changed.is_connected(_on_cheese_poison_aura_changed):
			cc.poison_aura_changed.connect(_on_cheese_poison_aura_changed)
		if not cc.cheese_collected.is_connected(_on_regular_cheese_collected):
			cc.cheese_collected.connect(_on_regular_cheese_collected)

	for child in node.get_children():
		_bind_level_interactables(child)


func _bind_expansion_interactables() -> void:
	if kitchen_level and prototype_hud:
		_bind_level_interactables(kitchen_level)
	if chef_ai:
		var data: Dictionary = chef_ai.get_debug_minimap_data()
		var pf: ChefGridPathfinder = data.get("pathfinder") as ChefGridPathfinder
		if pf:
			pf.build_grid(get_world_3d())
		var pred := chef_ai.get("_prediction_skill_tree") as ChefPredictionSkillTree
		if pred and kitchen_level:
			pred.collect_map_trap_spots(kitchen_level, pf, get_world_3d())


func _on_note_opened(note: NoteItem) -> void:
	if note == null:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_2d"):
		am.play_sfx_2d("note_flip", -4.0)
	if note_viewer_ui:
		note_viewer_ui.open_note(note.note_title, note.note_body)


func _on_chef_mutter_line(line_text: String, world_pos: Vector3, radius: float) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_chef_mutter"):
		am.play_chef_mutter(world_pos)
	if mouse_player == null:
		return
	if mouse_player.global_position.distance_to(world_pos) <= radius:
		if prototype_hud:
			prototype_hud.show_eavesdrop_subtitle("ĐẦU BẾP", line_text, 4.2)
		if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("show_transient_line"):
			_subconscious_voice.call("show_transient_line", "ĐẦU BẾP", line_text, 4.0, 1)


var _regular_cheese_eaten: int = 0


func _on_regular_cheese_collected(_cheese: CheeseCollectible, _world_pos: Vector3) -> void:
	_regular_cheese_eaten += 1
	if _regular_cheese_eaten >= 1 and _regular_cheese_eaten <= 6:
		if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("play_cue"):
			_subconscious_voice.call("play_cue", "cheese_eaten_%d" % _regular_cheese_eaten, true)


func _on_chef_trap_placed(_trap: MouseTrapProp) -> void:
	pass


func _on_chef_bait_placed(bait: BaitFoodProp) -> void:
	if bait == null or prototype_hud == null:
		return
	if not bait.prompt_requested.is_connected(prototype_hud.set_prompt_text):
		bait.prompt_requested.connect(prototype_hud.set_prompt_text)


func _on_chef_annoyance_level_changed(new_level: int, _raw_value: float) -> void:
	# Keep full gameplay escalation mechanics (traps, poison cheese, speed) WITHOUT spoiler HUD text!
	if new_level >= 5 and kitchen_level:
		var expansion := kitchen_level.get_node_or_null("LevelExpansionBuilder")
		if expansion and expansion.has_method("apply_poison_cheese_for_annoyance"):
			expansion.apply_poison_cheese_for_annoyance(new_level)


func _on_cheese_poison_aura_changed(intensity: float, warned: bool, cheese: CheeseCollectible) -> void:
	if cheese != null:
		var cid := cheese.get_instance_id()
		if intensity > 0.01 and warned:
			_active_poison_auras[cid] = intensity
		else:
			_active_poison_auras.erase(cid)
	var max_intensity: float = 0.0
	for k in _active_poison_auras.keys():
		max_intensity = maxf(max_intensity, float(_active_poison_auras[k]))
	if prototype_hud and prototype_hud.has_method("set_poison_warning"):
		prototype_hud.set_poison_warning(max_intensity, max_intensity > 0.05)


func _on_game_escaped(ending_id: String, stats: Dictionary) -> void:
	_active_poison_auras.clear()
	if struggle_overlay:
		struggle_overlay.hide_overlay()
	if prototype_hud:
		prototype_hud.set_caught_banner_visible(false)
		prototype_hud.set_chase_fear(0.0)
		if prototype_hud.has_method("set_poison_warning"):
			prototype_hud.set_poison_warning(0.0, false)

	# Headless tests bypass the interactive chase minigame for deterministic checks
	if DisplayServer.get_name() == "headless":
		if ending_screen:
			ending_screen.show_ending(ending_id, stats)
		return

	var times_detected := 0
	if chef_ai and "_annoyance_system" in chef_ai and chef_ai._annoyance_system != null:
		times_detected = int(chef_ai._annoyance_system.detection_count)
	var grabs := int(stats.get("grab_count", 0))

	# STEALTH REWARD: Never spotted from start to finish AND secured Royal Cheese -> Ending 6: Perfect Crime!
	if times_detected == 0 and grabs == 0 and bool(stats.get("royal_cheese_secured", false)):
		if ending_screen:
			ending_screen.show_ending("PERFECT_CRIME", stats)
		return

	# Spotted >= 1 time -> Teleport to Temple Run StreetChaseRun map!
	_launch_temple_run_chase(ending_id, stats)


func _save_act_progress(act_idx: int, stats: Dictionary = {}, ending_id: String = "BAD_ENDING") -> void:
	_current_act = act_idx
	if act_idx == 2:
		_act2_saved_ending_id = ending_id
		_act2_saved_stats = stats.duplicate(true)
	var cfg := ConfigFile.new()
	var prev_max := -1
	if cfg.load(ACT_SAVE_PATH) == OK:
		prev_max = int(cfg.get_value("progress", "max_unlocked_act", int(cfg.get_value("progress", "current_act", 0))))
	var new_max := maxi(prev_max, act_idx)
	cfg.set_value("progress", "current_act", act_idx)
	cfg.set_value("progress", "max_unlocked_act", new_max)
	cfg.set_value("progress", "ending_id", ending_id)
	cfg.set_value("progress", "royal_cheese_secured", bool(stats.get("royal_cheese_secured", false)))
	cfg.set_value("progress", "food_count", int(stats.get("food_count", 0)))
	cfg.set_value("progress", "detection_count", int(stats.get("detection_count", 0)))
	cfg.set_value("progress", "survival_time", float(stats.get("survival_time", 0.0)))
	cfg.save(ACT_SAVE_PATH)


func _load_act_progress() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(ACT_SAVE_PATH) != OK:
		return {"has_save": false, "current_act": _current_act, "max_unlocked_act": -1, "ending_id": "BAD_ENDING", "royal_cheese_secured": false, "food_count": 0, "detection_count": 1, "survival_time": 0.0}
	var cur := int(cfg.get_value("progress", "current_act", 0))
	return {
		"has_save": true,
		"current_act": cur,
		"max_unlocked_act": int(cfg.get_value("progress", "max_unlocked_act", cur)),
		"ending_id": str(cfg.get_value("progress", "ending_id", "BAD_ENDING")),
		"royal_cheese_secured": bool(cfg.get_value("progress", "royal_cheese_secured", false)),
		"food_count": int(cfg.get_value("progress", "food_count", 0)),
		"detection_count": int(cfg.get_value("progress", "detection_count", 1)),
		"survival_time": float(cfg.get_value("progress", "survival_time", 0.0)),
	}


func notify_act1_started() -> void:
	_save_act_progress(1, {}, "BAD_ENDING")


func _restart_current_act() -> void:
	_cleanup_temple_run_chase()
	var gm := get_node_or_null("/root/GameManager")
	if _current_act == 2:
		if gm and gm.has_method("reset_run"):
			gm.reset_run(false)
		var saved := _load_act_progress()
		var st := _act2_saved_stats if not _act2_saved_stats.is_empty() else saved
		var eid := _act2_saved_ending_id if not _act2_saved_ending_id.is_empty() else str(saved.get("ending_id", "BAD_ENDING"))
		_launch_temple_run_chase(eid, st)
	elif _current_act == 1:
		if gm and gm.has_method("reset_run"):
			gm.reset_run(false)
		if prototype_hud:
			prototype_hud.visible = true
		if _alley_intro and _alley_intro.has_method("skip_to_janitor_closet_checkpoint"):
			_alley_intro.call("skip_to_janitor_closet_checkpoint")
		if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
			mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
		_sync_act_audio()
	else:
		if gm and gm.has_method("reset_run"):
			gm.reset_run(false)
		if _alley_intro and _alley_intro.has_method("reset_intro"):
			_alley_intro.reset_intro()
		if mouse_player and is_instance_valid(mouse_player):
			if mouse_player.has_method("teleport_safely"):
				mouse_player.teleport_safely(_initial_mouse_spawn, -PI * 0.5)
			else:
				mouse_player.global_position = _initial_mouse_spawn
		if prototype_hud:
			prototype_hud.visible = true
		if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
			mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
		_sync_act_audio()


func _sync_act_audio() -> void:
	## Ensures ONLY the active Act's soundtrack plays (prevents old Act BGM/crickets leaking on Continue/Switch!).
	var am := get_node_or_null("/root/AudioManager")
	var menu_open := main_menu != null and is_instance_valid(main_menu) and main_menu.visible
	var act0_cutscene: bool = (_act0_intro != null and is_instance_valid(_act0_intro) and (_act0_intro.get("_playing") == true))
	var in_act2 := is_instance_valid(_active_chase_node)
	var in_act1_indoor := (not menu_open) and (not act0_cutscene) and (not in_act2) and (_current_act == 1 or (_alley_intro != null and int(_alley_intro.get("phase")) == AlleyIntroSequence.IntroPhase.SEALED_DONE))
	var in_act0_alley := (not menu_open) and (not act0_cutscene) and (not in_act2) and (not in_act1_indoor)

	if _alley_intro != null and is_instance_valid(_alley_intro) and _alley_intro.has_method("_set_alley_crickets_active"):
		_alley_intro.call("_set_alley_crickets_active", in_act0_alley)
	if am and am.has_method("set_adaptive_bgm_enabled"):
		am.set_adaptive_bgm_enabled(in_act1_indoor)
	_update_act0_objective_hud(in_act0_alley)


func _launch_temple_run_chase(victory_ending_id: String, stats: Dictionary) -> void:
	_save_act_progress(2, stats, victory_ending_id)
	if is_instance_valid(_active_chase_node):
		_active_chase_node.queue_free()
	# Critical: Act 1 escape sets GameState.ESCAPED + get_tree().paused = true!
	# Always restore PLAYING & unpause BEFORE spawning Act 2 so StreetChaseRun's MousePlayer sprite & input are active!
	if get_tree():
		get_tree().paused = false
	var gm_chase := get_node_or_null("/root/GameManager")
	if gm_chase and gm_chase.has_method("set_state"):
		gm_chase.set_state(gm_chase.GameState.PLAYING)
	if kitchen_level:
		kitchen_level.visible = false
	if mouse_player:
		mouse_player.visible = false
		mouse_player.process_mode = Node.PROCESS_MODE_DISABLED
	if chef_ai:
		chef_ai.visible = false
		chef_ai.set_ai_active(false)
	if prototype_hud:
		prototype_hud.visible = false
	if _alley_intro and is_instance_valid(_alley_intro) and _alley_intro.has_method("_set_alley_crickets_active"):
		_alley_intro.call("_set_alley_crickets_active", false)
	for a_node in get_tree().get_nodes_in_group("alley_intro_sequence"):
		if a_node and a_node.has_method("_set_alley_crickets_active"):
			a_node.call("_set_alley_crickets_active", false)
	var am_c := get_node_or_null("/root/AudioManager")
	if am_c and am_c.has_method("set_adaptive_bgm_enabled"):
		am_c.set_adaptive_bgm_enabled(false)
	var bgm_idx := AudioServer.get_bus_index("BGM")
	if bgm_idx >= 0:
		AudioServer.set_bus_mute(bgm_idx, false)

	var chase := STREET_CHASE_SCENE.instantiate()
	chase.name = "ActiveStreetChaseRun"
	if chase is Node3D:
		(chase as Node3D).position = Vector3(0.0, 0.0, 220.0)
	add_child(chase)
	_active_chase_node = chase
	if pause_menu and chase.get("_mouse") != null:
		var chase_mouse: MouseController = chase.get("_mouse") as MouseController
		if chase_mouse and chase_mouse.camera_rig:
			pause_menu.apply_saved_settings(chase_mouse.camera_rig)
			if chase_mouse.camera_rig.has_method("reset_input_locks"):
				chase_mouse.camera_rig.reset_input_locks()
			if chase_mouse.camera_rig.has_method("sync_mouse_capture_state"):
				chase_mouse.camera_rig.call_deferred("sync_mouse_capture_state")
	_sync_act_audio()

	chase.connect("chase_won", func():
		_cleanup_temple_run_chase()
		var gm_w := get_node_or_null("/root/GameManager")
		if gm_w and gm_w.has_method("set_state"):
			gm_w.set_state(gm_w.GameState.ESCAPED)
		if ending_screen:
			ending_screen.show_ending(victory_ending_id, stats)
	)
	chase.connect("chase_lost", func(reason: String):
		_cleanup_temple_run_chase()
		var gm_l := get_node_or_null("/root/GameManager")
		if gm_l and gm_l.has_method("set_state"):
			gm_l.set_state(gm_l.GameState.DEAD)
		if death_menu:
			death_menu.show_death_menu(reason, stats)
	)


func _cleanup_temple_run_chase() -> void:
	if is_instance_valid(_active_chase_node):
		_active_chase_node.queue_free()
	_active_chase_node = null
	if kitchen_level:
		kitchen_level.visible = true
	if mouse_player:
		mouse_player.process_mode = Node.PROCESS_MODE_INHERIT
		mouse_player.visible = true
		if mouse_player.camera_rig:
			if mouse_player.camera_rig.camera:
				mouse_player.camera_rig.camera.current = true
			if pause_menu:
				pause_menu.apply_saved_settings(mouse_player.camera_rig)
	if chef_ai:
		chef_ai.visible = true
	if prototype_hud:
		prototype_hud.visible = true


func _on_struggle_started(grab_count: int) -> void:
	var gm_hit := get_node_or_null("/root/GameManager")
	if gm_hit and gm_hit.has_method("hit_stop"):
		gm_hit.hit_stop(0.06, 0.05)
	if struggle_overlay:
		var gm := get_node_or_null("/root/GameManager")
		var weight := float(gm.get("carried_weight")) if gm else 0.0
		var low_stamina := false
		if mouse_player:
			low_stamina = mouse_player.current_stamina < mouse_player.sprint_stamina * 0.35
		struggle_overlay.show_struggle(grab_count, weight, low_stamina)


func _on_struggle_updated(progress: float, time_ratio: float) -> void:
	if struggle_overlay:
		struggle_overlay.update_struggle(progress, time_ratio)


func _on_struggle_escaped() -> void:
	var gm_hit := get_node_or_null("/root/GameManager")
	if gm_hit and gm_hit.has_method("hit_stop"):
		gm_hit.hit_stop(0.05, 0.08)
	if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("add_trauma"):
		mouse_player.camera_rig.add_trauma(0.45)
	if struggle_overlay:
		struggle_overlay.hide_overlay()
	if prototype_hud:
		prototype_hud.set_caught_banner_visible(false)
		prototype_hud.set_prompt_text("", 0.0)


func _on_player_died(reason: String) -> void:
	_active_poison_auras.clear()
	if struggle_overlay:
		struggle_overlay.hide_overlay()
	if prototype_hud:
		prototype_hud.set_caught_banner_visible(false)
		prototype_hud.set_chase_fear(0.0)
		if prototype_hud.has_method("set_poison_warning"):
			prototype_hud.set_poison_warning(0.0, false)
	if death_menu:
		var gm := get_node_or_null("/root/GameManager")
		var show_first_hint := false
		if gm and not bool(gm.get("first_death_hint_shown")):
			show_first_hint = true
			gm.set("first_death_hint_shown", true)
		var cur_act: int = _current_act
		var mouse_in_alley := (cur_act == 0) or (mouse_player != null and is_instance_valid(mouse_player) and mouse_player.global_position.z < -12.0)
		var stats := {
			"food_count": int(gm.get("food_count")) if gm else 0,
			"incident_count": chef_suspicion.suspicion_incident_count if chef_suspicion else 0,
			"grab_count": int(gm.get("grab_count_in_run")) if gm else 0,
			"survival_time": float(gm.get("survival_time")) if gm else 0.0,
			"show_first_death_hint": show_first_hint,
			"current_act": cur_act,
			"in_alley": mouse_in_alley,
		}
		death_menu.show_death_menu(reason, stats)


func _on_run_reset() -> void:
	_active_poison_auras.clear()
	_regular_cheese_eaten = 0
	if is_instance_valid(_active_chase_node):
		_cleanup_temple_run_chase()
	InteractableBase.reset_arbitration()
	if prototype_hud and prototype_hud.has_method("set_poison_warning"):
		prototype_hud.set_poison_warning(0.0, false)
	if _oob_deadzone:
		_oob_deadzone.reset_deadzone()
	if mouse_player and is_instance_valid(mouse_player):
		if mouse_player.has_method("teleport_safely"):
			mouse_player.teleport_safely(_initial_mouse_spawn, -PI * 0.5)
		else:
			if mouse_player.has_method("force_cancel_interactions_for_death"):
				mouse_player.force_cancel_interactions_for_death()
			mouse_player.global_position = _initial_mouse_spawn
	if _alley_intro and is_instance_valid(_alley_intro):
		_alley_intro.reset_intro()
	CarryableItem.clear_carried_reference()
	if is_inside_tree() and get_tree() != null:
		for item in get_tree().get_nodes_in_group("carryable_items"):
			if is_instance_valid(item) and not item.is_in_group("carryable_keys") and not item.is_in_group("lighter_items") and item.has_method("respawn_at_origin"):
				item.call("respawn_at_origin")
		# Clean up dynamically spawned traps & bait foods left over from previous run!
		# Keep persistent ambient sandbox traps (re-arm them cleanly instead of freeing).
		for trap in get_tree().get_nodes_in_group("mouse_traps"):
			if is_instance_valid(trap):
				if bool(trap.get("persist_across_runs")):
					if trap.has_method("reset_trap"):
						trap.call("reset_trap")
				else:
					trap.queue_free()
		for bait in get_tree().get_nodes_in_group("bait_foods"):
			if is_instance_valid(bait):
				bait.queue_free()
	for child in get_children():
		if (child.name.begins_with("AlleyPebble_") or child.name.begins_with("BananaPeel_")) and child.has_method("respawn_at_origin"):
			child.call("respawn_at_origin")
	if struggle_overlay:
		struggle_overlay.hide_overlay()
	if death_menu:
		if death_menu.has_method("force_reset_state"):
			death_menu.force_reset_state()
		else:
			death_menu.hide()
	if ending_screen:
		ending_screen.hide()
	if note_viewer_ui and note_viewer_ui.is_open:
		note_viewer_ui.close_note()
	if prototype_hud:
		prototype_hud.clear_inventory_items()
		prototype_hud.set_caught_banner_visible(false)
		prototype_hud.set_prompt_text("", 0.0)
		prototype_hud.set_food_count(0, 0.0)
		prototype_hud.set_chase_fear(0.0)
		prototype_hud.set_chew_progress(0.0)
	if kitchen_level and prototype_hud:
		call_deferred("_sync_non_overlapping_cheeses_and_bind")


func _sync_non_overlapping_cheeses() -> void:
	if kitchen_level == null:
		return
	var expansion := kitchen_level.get_node_or_null("LevelExpansionBuilder")
	if expansion and expansion.has_method("respawn_random_cheeses"):
		expansion.call("respawn_random_cheeses")


func _sync_non_overlapping_cheeses_and_bind() -> void:
	if kitchen_level != null:
		var expansion := kitchen_level.get_node_or_null("LevelExpansionBuilder")
		if expansion != null and bool(expansion.get("_cheese_respawn_queued")) and expansion.has_method("respawn_random_cheeses"):
			expansion.call("respawn_random_cheeses")
	if kitchen_level and prototype_hud:
		_bind_level_interactables(kitchen_level)


func _on_game_state_changed(new_state: int) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or prototype_hud == null:
		return
	if new_state == gm.GameState.STRUGGLING:
		var am_s := get_node_or_null("/root/AudioManager")
		var msg_s: String = str(am_s.call("tr_pair", "BỊ TÓM! Nhấn [W/A/S/D] liên tục để thoát!", "GRABBED! Mash [W/A/S/D] to break free!")) if (am_s and am_s.has_method("tr_pair")) else "BỊ TÓM! Nhấn [W/A/S/D] liên tục để thoát!"
		prototype_hud.set_prompt_text(msg_s)
	elif new_state in [gm.GameState.PLAYING, gm.GameState.DEAD, gm.GameState.ESCAPED]:
		prototype_hud.set_prompt_text("", 0.0)


func _setup_atmosphere_particles() -> void:
	var dust := GoldenDustMotes.new()
	dust.name = "GoldenDustMotes"
	dust.process_mode = Node.PROCESS_MODE_ALWAYS
	dust.position = Vector3(0.0, 2.2, 0.0)
	add_child(dust)


func _setup_menus_and_settings() -> void:
	var rig: CameraRig = mouse_player.camera_rig if mouse_player else null
	if pause_menu:
		pause_menu.set_external_guards(note_viewer_ui, main_menu)
		pause_menu.apply_saved_settings(rig)
		pause_menu.camera_mode_selected.connect(func(idx: int):
			if rig:
				rig.set_camera_mode(idx as CameraRig.CameraMode)
		)
		pause_menu.sensitivity_changed.connect(func(val: float):
			if rig:
				rig.mouse_sensitivity = val
		)
		pause_menu.debug_panel_toggled.connect(func(on: bool):
			if prototype_hud:
				prototype_hud.set_debug_panel_visible(on)
		)
		pause_menu.debug_camera_toggled.connect(_set_debug_overview_camera)
		pause_menu.debug_vision_toggled.connect(_set_debug_vision_enabled)
		pause_menu.debug_minimap_toggled.connect(func(on: bool):
			if prototype_hud and prototype_hud.debug_minimap:
				prototype_hud.debug_minimap.visible = on
		)
		pause_menu.restart_requested.connect(func():
			_reset_act0_intro_if_needed()
			var gm_r := get_node_or_null("/root/GameManager")
			if gm_r and gm_r.has_method("reset_run"):
				gm_r.reset_run(DisplayServer.get_name() != "headless")
		)
		pause_menu.main_menu_requested.connect(func():
			_reset_act0_intro_if_needed()
			_cleanup_temple_run_chase()
			if prototype_hud:
				prototype_hud.visible = false
			if main_menu:
				main_menu.open_menu()
			_sync_act_audio()
		)
		pause_menu.settings_closed_only.connect(func():
			if main_menu:
				main_menu.visible = true
		)
	if death_menu and death_menu.has_signal("main_menu_requested"):
		death_menu.main_menu_requested.connect(func():
			_reset_act0_intro_if_needed()
			_cleanup_temple_run_chase()
			if struggle_overlay:
				struggle_overlay.hide_overlay()
			if mouse_player and is_instance_valid(mouse_player) and mouse_player.has_method("force_cancel_interactions_for_death"):
				mouse_player.force_cancel_interactions_for_death()
			if chef_ai and is_instance_valid(chef_ai) and chef_ai.has_method("cancel_hold_on_oob"):
				chef_ai.cancel_hold_on_oob()
			if prototype_hud:
				prototype_hud.visible = false
			if main_menu:
				main_menu.open_menu()
			_sync_act_audio()
		)
	if death_menu and death_menu.has_signal("retry_act_requested"):
		death_menu.connect("retry_act_requested", func():
			_restart_current_act()
		)
	if ending_screen and ending_screen.has_signal("main_menu_requested"):
		ending_screen.connect("main_menu_requested", func():
			_reset_act0_intro_if_needed()
			_cleanup_temple_run_chase()
			if prototype_hud:
				prototype_hud.visible = false
			if main_menu:
				main_menu.open_menu()
		)
	if ending_screen and ending_screen.has_signal("retry_act_requested"):
		ending_screen.connect("retry_act_requested", func():
			_restart_current_act()
		)
	if prototype_hud:
		prototype_hud.pause_menu_requested.connect(func():
			if pause_menu:
				var panel_on := prototype_hud.debug_panel.visible if prototype_hud.debug_panel else false
				var vis_on := _debug_vision_drawer.visible if _debug_vision_drawer else false
				var map_on := prototype_hud.debug_minimap.visible if prototype_hud.debug_minimap else false
				pause_menu.sync_debug_toggles(panel_on, _debug_cam_active, vis_on, map_on)
				pause_menu.open_pause()
		)
	if main_menu:
		var player_cam := rig.camera if rig else null
		main_menu.bind_orbit_backdrop(player_cam, chef_ai)
		if main_menu.has_signal("act_selected"):
			main_menu.connect("act_selected", func(act_idx: int):
				_reset_act0_intro_if_needed()
				_cleanup_temple_run_chase()
				var gm_sel := get_node_or_null("/root/GameManager")
				if gm_sel and gm_sel.has_method("reset_run"):
					gm_sel.reset_run(false)
				if act_idx == 0:
					_save_act_progress(0, {}, "BAD_ENDING")
					if _alley_intro and _alley_intro.has_method("reset_intro"):
						_alley_intro.reset_intro()
					if mouse_player and is_instance_valid(mouse_player):
						if mouse_player.has_method("teleport_safely"):
							mouse_player.teleport_safely(_initial_mouse_spawn, -PI * 0.5)
						else:
							mouse_player.global_position = _initial_mouse_spawn
					if _act0_intro and _act0_intro.has_method("start_act0") and DisplayServer.get_name() != "headless":
						if prototype_hud:
							prototype_hud.visible = false
						_act0_intro.call("start_act0")
					else:
						if prototype_hud:
							prototype_hud.visible = true
					_sync_act_audio()
				elif act_idx == 1:
					_save_act_progress(1, {}, "BAD_ENDING")
					if prototype_hud:
						prototype_hud.visible = true
					if _alley_intro and _alley_intro.has_method("skip_to_janitor_closet_checkpoint"):
						_alley_intro.call("skip_to_janitor_closet_checkpoint")
					if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
						mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
					_sync_act_audio()
				elif act_idx == 2:
					# Preserve saved Act 2 Royal Cheese / Good Ending stats if earned in Act 1; otherwise default to Empty Stomach Bad Ending.
					var saved_a2 := _load_act_progress()
					var has_saved_good := bool(saved_a2.get("royal_cheese_secured", false)) and int(saved_a2.get("food_count", 0)) >= 5
					var eid_a2 := "GOOD_ENDING" if has_saved_good else str(saved_a2.get("ending_id", "BAD_ENDING"))
					if eid_a2 != "GOOD_ENDING":
						eid_a2 = "BAD_ENDING"
					var st := saved_a2 if has_saved_good else {"royal_cheese_secured": false, "food_count": 0, "detection_count": 1, "survival_time": 0.0}
					_launch_temple_run_chase(eid_a2, st)
			)
		if main_menu.has_signal("continue_requested"):
			main_menu.continue_requested.connect(func():
				_reset_act0_intro_if_needed()
				_cleanup_temple_run_chase()
				var gm_cont := get_node_or_null("/root/GameManager")
				if gm_cont and gm_cont.has_method("reset_run"):
					gm_cont.reset_run(false)
				var saved := _load_act_progress()
				var saved_act := int(saved.get("current_act", 1))
				if saved_act == 2:
					_launch_temple_run_chase(str(saved.get("ending_id", "BAD_ENDING")), saved)
				elif saved_act == 0:
					_current_act = 0
					if _alley_intro and _alley_intro.has_method("reset_intro"):
						_alley_intro.reset_intro()
					if mouse_player and is_instance_valid(mouse_player):
						if mouse_player.has_method("teleport_safely"):
							mouse_player.teleport_safely(_initial_mouse_spawn, -PI * 0.5)
						else:
							mouse_player.global_position = _initial_mouse_spawn
					if prototype_hud:
						prototype_hud.visible = true
					if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
						mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
					_sync_act_audio()
				else:
					_current_act = 1
					if prototype_hud:
						prototype_hud.visible = true
					if _alley_intro and _alley_intro.has_method("skip_to_janitor_closet_checkpoint"):
						_alley_intro.call("skip_to_janitor_closet_checkpoint")
					if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
						mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
					_sync_act_audio()
			)
		_act0_intro = ACT0_INTRO_SCRIPT.new()
		_act0_intro.name = "Act0IntroSequence"
		add_child(_act0_intro)
		if _act0_intro.has_method("bind_targets"):
			_act0_intro.call("bind_targets", mouse_player, _subconscious_voice)
		_act0_intro.connect("act0_finished", func():
			if prototype_hud:
				prototype_hud.visible = true
			if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
				mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
		)
		main_menu.play_requested.connect(func():
			_cleanup_temple_run_chase()
			var gm_play := get_node_or_null("/root/GameManager")
			if gm_play:
				gm_play.set("death_count", 0)
				gm_play.set("first_death_hint_shown", false)
				if gm_play.has_method("reset_run"):
					gm_play.reset_run(false)
			MainMenu.save_janitor_checkpoint(false)
			_save_act_progress(0, {}, "BAD_ENDING")
			if _alley_intro and _alley_intro.has_method("reset_intro"):
				_alley_intro.reset_intro()
			if mouse_player and is_instance_valid(mouse_player):
				if mouse_player.has_method("teleport_safely"):
					mouse_player.teleport_safely(_initial_mouse_spawn, -PI * 0.5)
				else:
					mouse_player.global_position = _initial_mouse_spawn
			if DisplayServer.get_name() != "headless":
				if prototype_hud:
					prototype_hud.visible = false
				if chef_ai:
					# Keep Chef AI strictly OFF during Act 0 (AlleyIntroSequence enables it when Mouse enters Act 1!)
					chef_ai.set_ai_active(false)
				if _act0_intro and _act0_intro.has_method("start_act0"):
					_act0_intro.call("start_act0")
				else:
					if prototype_hud:
						prototype_hud.visible = true
					if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
						mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
			else:
				if prototype_hud:
					prototype_hud.visible = true
				if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.has_method("sync_mouse_capture_state"):
					mouse_player.camera_rig.call_deferred("sync_mouse_capture_state")
			_sync_act_audio()
		)
		main_menu.settings_requested.connect(func():
			if pause_menu:
				main_menu.visible = false
				pause_menu.open_settings_only()
		)
		var gm := get_node_or_null("/root/GameManager")
		var skip_menu := bool(gm.get("skip_main_menu_on_reload")) if gm else false
		if gm:
			gm.set("skip_main_menu_on_reload", false)
		if DisplayServer.get_name() != "headless" and not skip_menu:
			if prototype_hud:
				prototype_hud.visible = false
			main_menu.open_menu()
	_refresh_objective_status()
	if prototype_hud and chef_ai and prototype_hud.debug_panel and prototype_hud.debug_panel.visible:
		prototype_hud.set_annoyance_debug_info(chef_ai.get_annoyance_debug_info())


func _refresh_objective_status() -> void:
	if prototype_hud == null or not prototype_hud.has_method("set_objective_status"):
		return
	var gm := get_node_or_null("/root/GameManager")
	var secured := bool(gm.get("royal_cheese_secured")) if gm else false
	var has_key := _puzzle_system.has_brass_key if _puzzle_system else false
	var cheese_str := "Đã cất an toàn" if secured else ("Đang kéo" if (mouse_player and mouse_player.is_dragging_heavy) else ("Đã mở lồng" if (_puzzle_system and _puzzle_system.vault_opened) else "Chưa lấy"))
	prototype_hud.set_objective_status(has_key, cheese_str)


func _setup_darkness_controller() -> void:
	_darkness_controller = AtmosphereDarknessController.new()
	_darkness_controller.name = "AtmosphereDarknessController"
	add_child(_darkness_controller)
	_darkness_controller.call_deferred("setup", mouse_player, kitchen_level)


func _setup_puzzle_system() -> void:
	_puzzle_system = HelloNeighborPuzzleSystem.new()
	_puzzle_system.name = "HelloNeighborPuzzleSystem"
	add_child(_puzzle_system)
	if mouse_player:
		_puzzle_system.bind_mouse(mouse_player)
	if chef_ai:
		_puzzle_system.bind_chef(chef_ai)
	if prototype_hud:
		_puzzle_system.prompt_requested.connect(func(msg: String, dur: float):
			prototype_hud.set_prompt_text(msg, dur)
		)
		_puzzle_system.inventory_item_picked.connect(prototype_hud.add_inventory_item)
		_puzzle_system.inventory_item_consumed.connect(prototype_hud.remove_inventory_item)
	_puzzle_system.power_state_changed.connect(func(is_power_on: bool):
		if _darkness_controller:
			_darkness_controller.set_blackout(not is_power_on)
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_blackout_transition"):
			am.play_blackout_transition(is_power_on)
		if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("play_cue"):
			if not is_power_on:
				var bc := int(_puzzle_system.blackout_count)
				if bc == 1:
					_subconscious_voice.call("play_cue", "blackout_1", true)
				elif bc == 2:
					_subconscious_voice.call("play_cue", "blackout_2", true)
			else:
				_subconscious_voice.call("play_cue", "power_restored", false)
	)
	_puzzle_system.heavy_cheese_spawned.connect(func(item: HeavyFoodItem):
		if item and prototype_hud and not item.prompt_requested.is_connected(prototype_hud.set_prompt_text):
			item.prompt_requested.connect(prototype_hud.set_prompt_text)
		if _subconscious_voice and is_instance_valid(_subconscious_voice) and _subconscious_voice.has_method("play_cue"):
			_subconscious_voice.call("play_cue", "royal_cheese_stolen", true)
	)


func _on_chef_footstep(world_pos: Vector3, intensity: float) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_chef_footstep"):
		am.play_chef_footstep(world_pos, intensity)
	if mouse_player == null or mouse_player.camera_rig == null:
		return
	var dist := world_pos.distance_to(mouse_player.global_position)
	var max_rumble_dist := 9.5
	if dist >= max_rumble_dist:
		return
	var falloff := pow(1.0 - (dist / max_rumble_dist), 1.6)
	var trauma_add := falloff * intensity * 0.34
	if trauma_add > 0.015:
		mouse_player.camera_rig.add_trauma(trauma_add)


var _cull_timer: float = 0.0
var _cull_nodes_cached: bool = false
var _cull_alley: Node3D = null
var _cull_dining: Node3D = null
var _cull_storage: Node3D = null
var _cull_office_wc: Node3D = null
var _cull_janitor: Node3D = null
var _cull_expansion: Node3D = null


func _update_zone_visibility_culling(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or kitchen_level == null or not kitchen_level.visible:
		return
	_cull_timer -= delta
	if _cull_timer > 0.0:
		return
	_cull_timer = 0.25
	if not _cull_nodes_cached:
		_cull_nodes_cached = true
		var map_b := kitchen_level.get_node_or_null("RestaurantMapBuilder")
		if map_b:
			_cull_alley = map_b.get_node_or_null("Outdoor_TrashAlley") as Node3D
			_cull_dining = map_b.get_node_or_null("Room_FastFoodDining") as Node3D
			_cull_storage = map_b.get_node_or_null("Room_Storage") as Node3D
			_cull_office_wc = map_b.get_node_or_null("Room_StaffAndRestrooms") as Node3D
			_cull_janitor = map_b.get_node_or_null("Room_JanitorCloset") as Node3D
		_cull_expansion = kitchen_level.get_node_or_null("LevelExpansionBuilder") as Node3D

	var menu_open := main_menu != null and is_instance_valid(main_menu) and main_menu.visible
	if menu_open:
		# MainMenu backdrop ONLY frames the Kitchen stove — hide all unseen wings & 213 alley meshes!
		if _cull_alley: _cull_alley.visible = false
		if _cull_dining: _cull_dining.visible = false
		if _cull_storage: _cull_storage.visible = false
		if _cull_office_wc: _cull_office_wc.visible = false
		if _cull_janitor: _cull_janitor.visible = false
		if _cull_expansion: _cull_expansion.visible = false
		if _puzzle_system and is_instance_valid(_puzzle_system):
			_puzzle_system.visible = false
		return

	if _cull_storage: _cull_storage.visible = true
	if _cull_janitor: _cull_janitor.visible = true
	if _cull_expansion: _cull_expansion.visible = true
	if _puzzle_system and is_instance_valid(_puzzle_system):
		_puzzle_system.visible = true

	var act0_cutscene: bool = (_act0_intro != null and is_instance_valid(_act0_intro) and (_act0_intro.get("_playing") == true))
	var in_alley := act0_cutscene or (mouse_player != null and is_instance_valid(mouse_player) and mouse_player.global_position.z <= -12.0)
	if _cull_alley:
		_cull_alley.visible = in_alley
	if _cull_dining:
		_cull_dining.visible = true
	if _cull_office_wc:
		_cull_office_wc.visible = act0_cutscene or (not in_alley)


func _process(delta: float) -> void:
	_update_zone_visibility_culling(delta)
	_sync_act_audio()
	var am := get_node_or_null("/root/AudioManager")
	if am:
		var gm := get_node_or_null("/root/GameManager")
		var gs := int(gm.get("current_state")) if gm else 0
		var susp_val := chef_suspicion.suspicion if chef_suspicion else 0.0
		var chef_state := chef_ai.get_state_name() if chef_ai else "PATROL"
		var is_chasing := chef_state in ["CHASE", "GRAB_ATTEMPT", "HIGH_GRAB_ATTEMPT", "HOLDING_PLAYER"]
		if not is_instance_valid(_active_chase_node):
			if am.has_method("update_heartbeat"):
				am.update_heartbeat(susp_val, is_chasing, delta)
			if am.has_method("update_adaptive_bgm"):
				am.update_adaptive_bgm(chef_state, gs, delta)
	_refresh_objective_status()
	if prototype_hud and chef_ai and prototype_hud.debug_panel and prototype_hud.debug_panel.visible:
		prototype_hud.set_annoyance_debug_info(chef_ai.get_annoyance_debug_info())


func _setup_alley_intro() -> void:
	_subconscious_voice = SUBCONSCIOUS_VOICE_SCRIPT.new()
	_subconscious_voice.name = "SubconsciousVoiceSystem"
	add_child(_subconscious_voice)

	_alley_intro = AlleyIntroSequence.new()
	_alley_intro.name = "AlleyIntroSequence"
	add_child(_alley_intro)
	if mouse_player:
		_alley_intro.bind_mouse(mouse_player)
	if chef_ai:
		_alley_intro.bind_chef(chef_ai)
	if _alley_intro.has_method("bind_subconscious_voice"):
		_alley_intro.call("bind_subconscious_voice", _subconscious_voice)
	if prototype_hud:
		_alley_intro.prompt_requested.connect(func(msg: String, dur: float):
			prototype_hud.set_prompt_text(msg, dur)
		)

	# Mount "Ông Tí Già" (Old Alley Rat Mentor NPC) & Neighbor's Basement Creature Vent in Outdoor_TrashAlley!
	var alley_parent: Node3D = self
	if kitchen_level:
		var map_b := kitchen_level.get_node_or_null("RestaurantMapBuilder")
		if map_b:
			var oa := map_b.get_node_or_null("Outdoor_TrashAlley") as Node3D
			if oa:
				alley_parent = oa

	_old_rat_npc = OLD_RAT_NPC_SCRIPT.new()
	_old_rat_npc.name = "OldAlleyRatGuide"
	_old_rat_npc.position = Vector3(7.45, 0.0, -13.18)
	alley_parent.add_child(_old_rat_npc)
	if _old_rat_npc.has_method("bind_context"):
		_old_rat_npc.call("bind_context", mouse_player, _alley_intro)

	_basement_vent = BASEMENT_VENT_SCRIPT.new()
	_basement_vent.name = "NeighborBasementCreatureVent"
	_basement_vent.position = Vector3(2.85, 0.0, -16.82)
	alley_parent.add_child(_basement_vent)
	if _basement_vent.has_method("bind_context"):
		_basement_vent.call("bind_context", mouse_player, _act0_intro)

	_build_act0_objective_hud()


func _build_act0_objective_hud() -> void:
	if _act0_obj_layer != null:
		return
	_act0_obj_layer = CanvasLayer.new()
	_act0_obj_layer.name = "Act0ObjectiveHUD"
	_act0_obj_layer.layer = 6
	_act0_obj_layer.visible = false
	add_child(_act0_obj_layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 20.0
	panel.offset_top = 18.0
	panel.offset_right = 560.0
	panel.offset_bottom = 60.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.05, 0.78)
	sb.border_color = Color(0.86, 0.68, 0.28, 0.85)
	sb.border_width_left = 4
	sb.corner_radius_top_left = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", sb)
	_act0_obj_layer.add_child(panel)

	_act0_obj_label = Label.new()
	_act0_obj_label.add_theme_font_size_override("font_size", 18)
	_act0_obj_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
	panel.add_child(_act0_obj_label)


func _update_act0_objective_hud(show_alley: bool) -> void:
	if _act0_obj_layer == null or _act0_obj_label == null:
		return
	var gm := get_node_or_null("/root/GameManager")
	var is_dead := gm != null and gm.get("current_state") != null and int(gm.get("current_state")) == 3
	var should_show := show_alley and not is_dead and DisplayServer.get_name() != "headless"
	_act0_obj_layer.visible = should_show
	if not should_show:
		return
	var am := get_node_or_null("/root/AudioManager")
	var talked := _old_rat_npc != null and is_instance_valid(_old_rat_npc) and bool(_old_rat_npc.get("_has_talked"))
	var cur_phase: int = int(_alley_intro.get("phase")) if (_alley_intro and is_instance_valid(_alley_intro)) else 0
	var cur_weight: int = mini(5, int(roundf(float(_alley_intro.get("_stored_weight"))))) if (_alley_intro and is_instance_valid(_alley_intro)) else 0

	var vi := ""
	var en := ""
	if cur_phase >= 3:
		vi = "Mục tiêu: Chui qua cửa thông gió vào nhà bếp MAD KITCHEN!"
		en = "Objective: Crawl through the broken vent into MAD KITCHEN!"
	elif not talked and cur_weight == 0:
		vi = "Mục tiêu: Nói chuyện với Ông Tí Già trong hẻm [E]"
		en = "Objective: Talk to Old Rat Barnaby in the alley [E]"
	elif cur_weight < 5:
		vi = "Mục tiêu: Né ô thông gió tầng hầm & bỏ sỏi vào Lon Sơn (%d/5)" % cur_weight
		en = "Objective: Avoid the basement vent & fill Paint Can with pebbles (%d/5)" % cur_weight
	else:
		vi = "Mục tiêu: Leo lên kệ & đẩy [E] Lon Sơn phá cửa thông gió!"
		en = "Objective: Climb up & push [E] the Paint Can to smash the vent!"

	_act0_obj_label.text = str(am.call("tr_pair", vi, en)) if (am and am.has_method("tr_pair")) else vi


func _setup_alley_pebbles() -> void:
	# 7 Pebbles hidden along alley walls & corners (need 5 to fill the Paint Can!)
	var pebble_spots := [
		Vector3(14.8, 0.055, -16.72),  # Deep NE alley corner by mouth
		Vector3(8.9, 0.055, -16.70),   # Tucked against opposite building wall
		Vector3(12.2, 0.055, -13.05),  # Against kitchen wall near crate
		Vector3(-5.55, 0.055, -16.65), # Tucked against North wall near stairs (clear of crate)
		Vector3(0.4, 0.055, -13.08),   # Against kitchen wall baseboard
		Vector3(4.1, 0.055, -16.68),   # Tucked near North wall beside dumpster/trash
		Vector3(-9.6, 0.055, -15.85),  # Tucked in West alley corner near barrel/stairs
	]
	for i in pebble_spots.size():
		var pebble: Node3D = PEBBLE_ITEM_SCRIPT.new()
		pebble.name = "AlleyPebble_%d" % i
		pebble.position = pebble_spots[i]
		add_child(pebble)
		if pebble.has_method("bind_mouse"):
			pebble.call("bind_mouse", mouse_player)
		if pebble.has_method("bind_alley_intro"):
			pebble.call("bind_alley_intro", _alley_intro)
		if prototype_hud:
			if pebble.has_signal("item_picked_up"):
				pebble.connect("item_picked_up", prototype_hud.add_inventory_item)
			if pebble.has_signal("item_dropped"):
				pebble.connect("item_dropped", prototype_hud.remove_inventory_item)


func _setup_banana_peels() -> void:
	# Banana peels spawn ONLY in the outdoor trash alley (never inside the Chef's kitchen/storage!)
	var peel_spots := [
		Vector3(5.2, 0.02, -15.4),   # Near Round Trash Can in North Alley
		Vector3(10.2, 0.02, -15.5),  # Near Alley Trash Bags
	]
	for i in peel_spots.size():
		var peel: Node3D = BANANA_PEEL_SCRIPT.new()
		peel.name = "BananaPeel_%d" % i
		peel.position = peel_spots[i]
		add_child(peel)
		peel.bind_targets(mouse_player, chef_ai)
		if peel.has_method("bind_paint_can_receiver") and _alley_intro:
			peel.call("bind_paint_can_receiver", _alley_intro)
		if peel.has_method("bind_voice_system") and _subconscious_voice:
			peel.call("bind_voice_system", _subconscious_voice)
		if prototype_hud:
			peel.prompt_requested.connect(func(msg: String, dur: float):
				prototype_hud.set_prompt_text(msg, dur)
			)
			peel.peel_picked_up.connect(prototype_hud.add_inventory_item)
			peel.peel_dropped.connect(prototype_hud.remove_inventory_item)


func _setup_out_of_bounds_deadzone() -> void:
	if get_node_or_null("OutOfBoundsDeadzone") != null:
		_oob_deadzone = get_node_or_null("OutOfBoundsDeadzone") as OutOfBoundsDeadzone
	else:
		_oob_deadzone = OutOfBoundsDeadzone.new()
		_oob_deadzone.name = "OutOfBoundsDeadzone"
		add_child(_oob_deadzone)
	if _oob_deadzone:
		_oob_deadzone.bind_targets(mouse_player, chef_ai)


func _setup_debug_tools() -> void:
	_debug_overview_cam = Camera3D.new()
	_debug_overview_cam.name = "DebugOverviewCamera"
	_debug_overview_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_debug_overview_cam.fov = 66.0
	_debug_overview_cam.position = Vector3(0.0, 23.5, 16.5)
	_debug_overview_cam.rotation_degrees = Vector3(-56.0, 0.0, 0.0)
	_debug_overview_cam.current = false
	add_child(_debug_overview_cam)

	_debug_vision_drawer = DebugVisionDrawer.new()
	_debug_vision_drawer.name = "DebugVisionDrawer"
	add_child(_debug_vision_drawer)


func _reset_act0_intro_if_needed() -> void:
	if _act0_intro != null and is_instance_valid(_act0_intro) and _act0_intro.has_method("reset_act0"):
		_act0_intro.call("reset_act0")
	if mouse_player and is_instance_valid(mouse_player) and mouse_player.camera_rig and mouse_player.camera_rig.camera:
		mouse_player.camera_rig.camera.current = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F2:
			_set_debug_overview_camera(not _debug_cam_active)
			if prototype_hud and prototype_hud.debug_camera_toggle:
				prototype_hud.debug_camera_toggle.set_pressed_no_signal(_debug_cam_active)
		elif event.physical_keycode == KEY_F4:
			var next_vis := not (_debug_vision_drawer != null and _debug_vision_drawer.visible)
			_set_debug_vision_enabled(next_vis)
			if prototype_hud and prototype_hud.debug_vision_toggle:
				prototype_hud.debug_vision_toggle.set_pressed_no_signal(next_vis)
		elif event.physical_keycode == KEY_M:
			if prototype_hud and prototype_hud.debug_minimap:
				var next_map := not prototype_hud.debug_minimap.visible
				prototype_hud.debug_minimap.visible = next_map
				if prototype_hud.debug_minimap_toggle:
					prototype_hud.debug_minimap_toggle.set_pressed_no_signal(next_map)


func _set_debug_overview_camera(enabled: bool) -> void:
	_debug_cam_active = enabled
	if _debug_overview_cam:
		_debug_overview_cam.current = enabled
	if mouse_player and mouse_player.camera_rig and mouse_player.camera_rig.camera:
		mouse_player.camera_rig.camera.current = not enabled


func _set_debug_vision_enabled(enabled: bool) -> void:
	if _debug_vision_drawer:
		_debug_vision_drawer.set_debug_visible(enabled)
