extends SceneTree
## Comprehensive headless integration & regression test suite for Mad Kitchen 3-Tier & Stealth-Puzzle Expansion.
## Run: Godot --headless --path project -s res://tests/run_all_tests.gd

var _failures: Array[String] = []
var _passes: int = 0
var _captured_sounds: Array[Dictionary] = []


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", label)
	else:
		_failures.append(label)
		printerr("  [FAIL] ", label)


func _assert_approx(a: float, b: float, eps: float, label: String) -> void:
	_assert(absf(a - b) <= eps, "%s (got=%.3f expected=%.3f)" % [label, a, b])


func _on_bus_sound(origin: Vector3, radius: float, loudness: float, source_tag: String) -> void:
	_captured_sounds.append({
		"origin": origin,
		"radius": radius,
		"loudness": loudness,
		"tag": source_tag,
	})


func _initialize() -> void:
	print("=== Starting Mad Kitchen Headless Integration Tests ===")
	call_deferred("_run_suite")


func _run_suite() -> void:
	var bus := root.get_node_or_null("SoundEventBus")
	if bus and bus.has_signal("sound_emitted"):
		bus.sound_emitted.connect(_on_bus_sound)

	var main_packed := load("res://scenes/main/Main.tscn") as PackedScene
	_assert(main_packed != null, "Main.tscn loads cleanly")
	if main_packed == null:
		_finish()
		return

	var main := main_packed.instantiate()
	root.add_child(main)

	# Wait 4 frames for _ready, LevelExpansionBuilder, Main._bind_expansion_interactables, and ChefGridPathfinder
	for _i in range(4):
		await physics_frame

	var gm := root.get_node_or_null("GameManager")
	var mouse := main.get_node_or_null("MousePlayer") as MouseController
	var chef := main.get_node_or_null("ChefAI") as ChefController
	var suspicion := main.get_node_or_null("ChefSuspicion") as ChefSuspicion
	var hud := main.get_node_or_null("PrototypeHUD") as PrototypeHUD
	var death_menu := main.get_node_or_null("DeathMenu") as DeathMenu
	var note_ui := main.get_node_or_null("NoteViewerUI") as NoteViewerUI
	var ending_ui := main.get_node_or_null("EndingScreen") as EndingScreen
	var puzzle := main.get_node_or_null("HelloNeighborPuzzleSystem") as HelloNeighborPuzzleSystem
	var darkness := main.get_node_or_null("AtmosphereDarknessController") as AtmosphereDarknessController

	# 1. REGRESSION & INPUT SEPARATION
	print("--- 1. Regression, Art & Input Map Separation ---")
	_assert(mouse != null and chef != null and suspicion != null and hud != null, "Core scene nodes present")
	_assert(puzzle != null and darkness != null and note_ui != null and ending_ui != null, "Expansion controllers & UIs present")
	_assert(InputMap.has_action("interact") and InputMap.has_action("env_interact"), "Both [E] interact and [Q] env_interact exist")
	var e_events := InputMap.action_get_events("interact")
	var q_events := InputMap.action_get_events("env_interact")
	_assert(e_events.size() > 0 and (e_events[0] as InputEventKey).physical_keycode == KEY_E, "[E] interact still bound to KEY_E")
	_assert(q_events.size() > 0 and (q_events[0] as InputEventKey).physical_keycode == KEY_Q, "[Q] env_interact bound to KEY_Q")

	var chef_bb := chef.get_node_or_null("ChefBillboard") as ChefBillboard
	var mouse_bb := mouse.get_node_or_null("BillboardSprite") as Billboard8Dir
	_assert(chef_bb != null and chef_bb.idle_texture != null and chef_bb.bend_texture != null, "Chef 512px sprites preserved")
	_assert(mouse_bb != null and mouse_bb.idle_texture != null and mouse_bb.caught_texture != null, "Mouse 512px sprites preserved")

	# Verify HighShelfLoot still claims with [E] interact()
	var shelf_loot := main.find_child("KitchenHigh_Loot", true, false) as HighShelfLoot
	_assert(shelf_loot != null, "KitchenHigh_Loot exists")
	if shelf_loot:
		shelf_loot.roll_loot(0.0) # force delicious
		var food_before := int(gm.get("food_count"))
		shelf_loot.interact()
		_assert(int(gm.get("food_count")) > food_before, "HighShelfLoot [E] claim still adds food")
		gm.reset_run(false)
		await physics_frame

	# 2. MAP 3-TIER, TUNNELS, HIDE TYPES & SURFACES
	print("--- 2. Map 3-Tier, MouseHoleTunnels, HideTypes & Surfaces ---")
	var tunnels := get_nodes_in_group("mouse_hole_tunnels")
	_assert(tunnels.size() >= 3, "At least 3 MouseHoleTunnels spawned (count=%d)" % tunnels.size())

	var hide_zones := get_nodes_in_group("hide_zones")
	var shallow_count := 0
	var deep_count := 0
	for hz in hide_zones:
		if hz is HideZone:
			var t := (hz as HideZone).hide_type
			if t == HideZone.HideType.SHALLOW:
				shallow_count += 1
			elif t == HideZone.HideType.DEEP_L_HIDE:
				deep_count += 1
	_assert(shallow_count >= 2 and deep_count >= 2, "Both SHALLOW (%d) and DEEP_L_HIDE (%d) HideZones exist" % [shallow_count, deep_count])

	var surface_zones := get_nodes_in_group("surface_zones")
	var carpet_zone: SurfaceZone = null
	var creak_zone: SurfaceZone = null
	var puddle_zone: SurfaceZone = null
	for sz in surface_zones:
		if sz is SurfaceZone:
			var s := sz as SurfaceZone
			if s.surface_type == SurfaceZone.SurfaceType.CARPET:
				carpet_zone = s
			elif s.surface_type == SurfaceZone.SurfaceType.CREAKY_WOOD:
				creak_zone = s
			elif s.surface_type == SurfaceZone.SurfaceType.PUDDLE:
				puddle_zone = s
	_assert(carpet_zone != null and creak_zone != null and puddle_zone != null, "Carpet, Creaky Wood, and Puddle SurfaceZones exist")

	# Test Carpet 0.55x noise, Puddle 0.75x speed, Creaky Wood crouch silence vs walk creak
	mouse.enter_surface_zone(carpet_zone)
	_assert_approx(mouse.get_surface_noise_multiplier(), 0.55, 0.02, "Carpet reduces footstep noise to 0.55x")
	mouse.exit_surface_zone(carpet_zone)

	mouse.enter_surface_zone(puddle_zone)
	_assert_approx(mouse.get_surface_speed_multiplier(), 0.75, 0.02, "Puddle reduces mouse speed by 25% (0.75x)")
	mouse.exit_surface_zone(puddle_zone)

	mouse.enter_surface_zone(creak_zone)
	_captured_sounds.clear()
	mouse._apply_crouch_state(true)
	mouse._step_creaky_surface(1.0)
	var creak_while_crouch := _captured_sounds.filter(func(x): return x["tag"] == "creaky_wood")
	_assert(creak_while_crouch.is_empty(), "Creaky Wood does NOT creak while crouching")
	mouse._apply_crouch_state(false)
	mouse._step_creaky_surface(1.0)
	var creak_while_walk := _captured_sounds.filter(func(x): return x["tag"] == "creaky_wood")
	_assert(creak_while_walk.size() >= 1, "Creaky Wood emits creak sound when walking upright")
	mouse.exit_surface_zone(creak_zone)

	# AmbientNoiseZone 50% masking
	var ambient_zones := get_nodes_in_group("ambient_noise_zones")
	_assert(ambient_zones.size() >= 1, "Boiling pot AmbientNoiseZone exists")
	var az := ambient_zones[0] as AmbientNoiseZone
	mouse.global_position = az.global_position
	_assert_approx(mouse.get_ambient_noise_mask_multiplier(), 0.50, 0.02, "AmbientNoiseZone masks noise to 0.50x")

	# Tunnel cuts off VirtualMouse and blocks Chef vision
	var vm := chef.get_debug_minimap_data().get("virtual_mouse") as VirtualMouse
	mouse.enter_mouse_tunnel(tunnels[0])
	_assert(mouse.is_in_mouse_tunnel(), "Mouse reports inside MouseHoleTunnel")
	if vm:
		vm.sync_with_real_mouse(mouse)
		chef.evaluate_vision(0.016)
		_assert(not vm.is_synced_to_real and vm.stopped_at_wall, "Tunnel detaches and stops VirtualMouse tracking")
	mouse.exit_mouse_tunnel(tunnels[0])

	# High-altitude platforms (y >= 2.0m)
	var high_det := main.find_child("HighDet_PotRack", true, false) as DetectionZone
	_assert(high_det != null and high_det.global_position.y >= 2.0, "High-altitude tier (y >= 2.0m) DetectionZone exists")

	# 3. TACTICAL BLACKOUT, ESCALATION, TIMER & MOUSE TRAP
	print("--- 3. Tactical Blackout, Escalation, KitchenTimer & MouseTrapProp ---")
	mouse.global_position = Vector3(6.0, 0.05, 5.0) # Dark area away from residual stove light
	_assert_approx(chef.get_effective_vision_range(), chef.vision_range, 0.05, "Normal vision range is ~10.5m")
	puzzle._trigger_cut_power()
	_assert(darkness.is_blackout(), "Blackout enabled when breaker cut")
	_assert_approx(chef.get_effective_vision_range(), 3.8, 0.05, "Blackout reduces Chef vision to 3.8m")
	_assert_approx(suspicion.blackout_hearing_multiplier, 1.3, 0.05, "Blackout increases Chef hearing by +30% (1.3x)")

	# Residual stove light increases Chef effective vision during blackout
	mouse.global_position = Vector3(-5.35, 0.05, -8.35)
	_assert_approx(chef.get_effective_vision_range(), chef.blackout_lit_vision_range, 0.05, "Residual stove light extends Chef blackout vision")

	# Blackout #1 restore -> COOLDOWN_CURSE; Blackout #2 restore -> TRAP_AMBUSH + MouseTrapProp
	puzzle._trigger_restore_power_by_chef()
	_assert(chef.current_state == ChefController.AIState.COOLDOWN_CURSE, "1st blackout restore transitions Chef to COOLDOWN_CURSE")
	puzzle._trigger_cut_power()
	_assert(puzzle.blackout_count == 2, "2nd blackout increments blackout_count to 2")
	puzzle._trigger_restore_power_by_chef()
	_assert(chef.current_state == ChefController.AIState.TRAP_AMBUSH, "2nd blackout restore escalates Chef to TRAP_AMBUSH")

	# Step TrapAmbush until trap is placed
	var spawned_trap := chef.place_ambush_trap(Vector3(-8.4, 0.0, -7.8))
	_assert(spawned_trap != null and spawned_trap.current_state == MouseTrapProp.TrapState.ARMED, "Chef places armed MouseTrapProp")

	# Test disarming trap with PushableProp
	var test_prop := PushableProp.new()
	test_prop.prop_display_name = "Lon Test"
	main.add_child(test_prop)
	_captured_sounds.clear()
	_assert(spawned_trap.disarm_by_prop(test_prop), "PushableProp disarms MouseTrapProp safely")
	_assert(spawned_trap.current_state == MouseTrapProp.TrapState.SPRUNG, "Disarmed trap becomes SPRUNG")
	var disarm_sounds := _captured_sounds.filter(func(x): return x["tag"] == "mouse_trap_disarm")
	_assert(disarm_sounds.size() >= 1, "Disarming trap emits mouse_trap_disarm sound")
	test_prop.queue_free()

	# Test mouse stepping on an armed trap
	var trap2 := chef.place_ambush_trap(Vector3(0.0, 0.0, 0.0))
	_captured_sounds.clear()
	mouse.escape_invuln_timer = 0.0
	_assert(trap2.trigger_on_mouse(mouse), "Armed trap triggers on MouseController")
	_assert(mouse._snare_hold_timer > 0.5, "Mouse trap applies hold snare")
	var snap_sounds := _captured_sounds.filter(func(x): return x["tag"] == "mouse_trap_snap")
	_assert(snap_sounds.size() >= 1, "Mouse trap snap emits loud mouse_trap_snap sound")
	mouse._snare_hold_timer = 0.0
	mouse._snare_slow_timer = 0.0

	# Test KitchenTimer countdown -> ringing -> VirtualMouse lure
	var timers := get_nodes_in_group("kitchen_timers")
	_assert(timers.size() >= 1, "KitchenTimers spawned on map")
	var kt := timers[0] as KitchenTimer
	_captured_sounds.clear()
	_assert(kt.start_timer(), "KitchenTimer starts countdown")
	var prev_jitter := suspicion.enable_sound_position_jitter
	suspicion.enable_sound_position_jitter = false
	kt.step_timer(kt.timer_countdown + 0.1)
	suspicion.enable_sound_position_jitter = prev_jitter
	_assert(kt.current_state == KitchenTimer.TimerState.RINGING, "KitchenTimer enters RINGING after 5s countdown")
	var timer_sounds := _captured_sounds.filter(func(x): return x["tag"] == "kitchen_timer")
	_assert(timer_sounds.size() >= 1, "KitchenTimer emits kitchen_timer sound onto SoundEventBus")
	if vm:
		_assert(vm.global_position.distance_to(kt.global_position) <= 1.0, "KitchenTimer sound lures VirtualMouse to timer position")

	# 4. HEAVY ROYAL CHEESE DRAGGING & STASHZONE
	print("--- 4. Heavy Royal Cheese Dragging & StashZone ---")
	gm.reset_run(false)
	await physics_frame
	var food_pre_vault := int(gm.get("food_count"))
	puzzle._trigger_cut_power()
	puzzle._trigger_pickup_key()
	puzzle._trigger_open_vault()
	_assert(int(gm.get("food_count")) == food_pre_vault, "Opening Vault spawns HeavyFoodItem instead of instant +3 food")
	var heavy_cheese := puzzle.spawned_royal_cheese
	_assert(heavy_cheese != null and not heavy_cheese.is_secured, "HeavyFoodItem Royal Cheese spawned")

	var base_walk := mouse.walk_speed
	_assert(heavy_cheese.begin_drag(mouse), "Mouse begins dragging Royal Cheese")
	_assert(mouse.is_dragging_heavy, "Mouse enters DRAGGING state")
	_assert_approx(base_walk * mouse.drag_speed_multiplier, base_walk * 0.60, 0.01, "Dragging reduces speed by 40% (0.60x)")

	# Drop & leave in place
	heavy_cheese.end_drag()
	_assert(not mouse.is_dragging_heavy and not heavy_cheese.is_being_dragged, "Mouse can release Royal Cheese cleanly")

	# Secure in StashZone
	var stash_zones := get_nodes_in_group("stash_zones")
	_assert(stash_zones.size() >= 1, "StashZone exists near Back Door")
	var stash := stash_zones[0] as StashZone
	_assert(stash.secure_item(heavy_cheese), "StashZone secures Royal Cheese")
	_assert(bool(gm.get("royal_cheese_secured")) == true and int(gm.get("food_count")) == food_pre_vault + 3, "StashZone sets royal_cheese_secured and awards +3 food")

	# 5. CLUES, EAVESDROP, CHEWABLE & BRANCHING ENDINGS
	print("--- 5. Notes, Eavesdrop, Chewable, First-Death Hint & Endings ---")
	var notes := get_nodes_in_group("note_items")
	_assert(notes.size() == 3, "Exactly 3 NoteItems placed on map (count=%d)" % notes.size())
	var n0 := notes[0] as NoteItem
	n0.open_note()
	_assert(note_ui.is_open and int(gm.get("notes_read_count")) == 1, "Opening NoteItem opens NoteViewerUI and records read note")
	note_ui.close_note()
	_assert(not note_ui.is_open and int(gm.get("current_state")) == gm.GameState.PLAYING, "Closing NoteViewerUI resumes PLAYING")

	# Eavesdrop subtitle distance check (<= 6.5m shows, > 6.5m hides)
	hud._eavesdrop_timer = 0.0
	mouse.global_position = chef.global_position + Vector3(2.0, 0.0, 0.0)
	chef.emit_mutter_now("Test eavesdrop clue!")
	_assert(hud._eavesdrop_timer > 0.0, "Chef COOLDOWN_CURSE mutter within 6.5m shows eavesdrop subtitle")
	hud._eavesdrop_timer = 0.0
	mouse.global_position = chef.global_position + Vector3(12.0, 0.0, 0.0)
	chef.emit_mutter_now("Too far clue!")
	_assert(is_equal_approx(hud._eavesdrop_timer, 0.0), "Chef mutter outside 6.5m does NOT show subtitle")

	# Chewable High Vent + Bad vs Good Ending
	var chewables := get_nodes_in_group("chewables")
	_assert(chewables.size() >= 1, "VentChewable exists")
	var vent_chew := chewables[0] as Chewable
	var back_exit: EscapeZone = null
	var vent_exit: EscapeZone = null
	for ex in get_nodes_in_group("escape_zones"):
		if ex is EscapeZone:
			var ez := ex as EscapeZone
			if ez.exit_type == EscapeZone.ExitType.BACK_DOOR_FLOOR:
				back_exit = ez
			elif ez.exit_type == EscapeZone.ExitType.HIGH_VENT_SECRET:
				vent_exit = ez
	_assert(back_exit != null and vent_exit != null, "Both Back Door and High Vent EscapeZones exist")
	_assert(not vent_exit.is_unlocked, "High Vent starts locked until chewed")
	vent_chew.advance_chew(3.6)
	_assert(vent_chew.is_chewed and vent_exit.is_unlocked, "Chewable unlocks High Vent after 3.5s hold")

	# Bad Ending via Back Door (even with cheese, Back Door is Bad Ending or without quota)
	var bad_id := back_exit.attempt_escape()
	_assert(bad_id == "BAD_ENDING" and ending_ui.visible, "Back Door triggers BAD_ENDING & shows EndingScreen")

	# Good Ending via High Vent with Royal Cheese + >= 5 food
	gm.reset_run(false)
	await physics_frame
	_assert(not ending_ui.visible and not bool(gm.get("royal_cheese_secured")) and int(gm.get("blackout_count")) == 0, "GameManager.reset_run clears all run state")
	gm.secure_royal_cheese(0.0, 3)
	gm.add_food(1.0, 2) # total = 5 >= good_ending_food_quota
	vent_chew.advance_chew(3.6)
	var good_id := vent_exit.attempt_escape()
	_assert(good_id == "GOOD_ENDING" and ending_ui.visible, "High Vent with Royal Cheese + quota triggers GOOD_ENDING")

	# First-death onboarding hint shown once per session
	gm.reset_run(false)
	await physics_frame
	gm.set("first_death_hint_shown", false)
	gm.trigger_player_death("Test Death 1")
	_assert(death_menu.visible and death_menu.first_death_hint_label.visible, "First death displays onboarding hint on DeathMenu")
	gm.reset_run(false)
	await physics_frame
	gm.trigger_player_death("Test Death 2")
	_assert(death_menu.visible and not death_menu.first_death_hint_label.visible, "Second death hides one-time onboarding hint")

	# 6. SPRITE3D RENDER FIX, AUDIOMANAGER, MOUSESENSEUI, PAUSEMENU & MAINMENU
	print("--- 6. Sprite3D Render, AudioManager, MouseSenseUI, PauseMenu & MainMenu ---")
	gm.reset_run(false)
	await physics_frame
	_assert(mouse_bb.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not mouse_bb.shaded, "MousePlayer Sprite3D cast_shadow=OFF and shaded=false")
	_assert(mouse_bb.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR and mouse_bb.region_enabled, "MousePlayer Sprite3D uses linear filter + UV-inset region_enabled")
	_assert(chef_bb.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not chef_bb.shaded and chef_bb.region_enabled, "ChefAI Sprite3D cast_shadow=OFF, shaded=false, region_enabled")

	mouse_bb.set_environment_tint(0.0, 0.0)
	var tint_norm := mouse_bb.modulate
	mouse_bb.set_environment_tint(1.0, 0.0)
	var tint_hide := mouse_bb.modulate
	mouse_bb.set_environment_tint(1.0, 1.0)
	var tint_blackout := mouse_bb.modulate
	_assert(
		minf(tint_norm.r, minf(tint_norm.g, tint_norm.b)) >= 0.50 and
		minf(tint_hide.r, minf(tint_hide.g, tint_hide.b)) >= 0.50 and
		minf(tint_blackout.r, minf(tint_blackout.g, tint_blackout.b)) >= 0.50,
		"MousePlayer Sprite3D modulate stays >= 0.50 in normal, HideZone, and Blackout"
	)

	var audio_mgr := root.get_node_or_null("AudioManager")
	_assert(audio_mgr != null, "AudioManager autoload exists")
	_assert(
		AudioServer.get_bus_index("Master") >= 0 and
		AudioServer.get_bus_index("SFX") >= 0 and
		AudioServer.get_bus_index("BGM") >= 0,
		"AudioServer has Master, SFX, and BGM buses"
	)
	if audio_mgr:
		bus.emit_sound(mouse.global_position, 8.0, 2.0, "prop_crash")
		bus.emit_sound(mouse.global_position, 5.0, 1.0, "mouse_walk")
		var orig_sfx := float(audio_mgr.get_bus_volume("SFX"))
		audio_mgr.set_bus_volume("SFX", 0.55)
		audio_mgr.save_settings({"mouse_sensitivity": 0.0038, "camera_mode": 0})
		var loaded_cfg: Dictionary = audio_mgr.load_settings()
		_assert_approx(float(loaded_cfg.get("sfx_volume", 0.0)), 0.55, 0.03, "AudioManager saves & loads SFX bus volume")
		_assert_approx(float(loaded_cfg.get("mouse_sensitivity", 0.0)), 0.0038, 0.0002, "AudioManager saves & loads mouse_sensitivity")
		audio_mgr.set_bus_volume("SFX", orig_sfx)
		audio_mgr.save_settings({"mouse_sensitivity": 0.0025, "camera_mode": 1})

	var sense_ui := main.get_node_or_null("MouseSenseUI") as MouseSenseUI
	_assert(sense_ui != null, "MouseSenseUI exists in Main")
	if sense_ui:
		chef.transition_to(ChefController.AIState.PATROL)
		suspicion.suspicion = 0.0
		chef.global_position = mouse.global_position + Vector3(0.0, 0.0, -5.0)
		sense_ui.force_refresh(0.5)
		var calm_col := sense_ui.get_indicator_color()
		_assert(sense_ui.get_indicator_alpha() > 0.05 and calm_col.g > 0.75, "MouseSenseUI shows cream indicator when Chef is near & calm")
		suspicion.suspicion = 55.0
		for _k in range(10):
			sense_ui.force_refresh(0.1)
		var susp_col := sense_ui.get_indicator_color()
		_assert(susp_col.r > 0.85 and susp_col.g > 0.45 and susp_col.b < 0.45, "MouseSenseUI shifts to amber/orange when Chef is suspicious")
		chef.transition_to(ChefController.AIState.CHASE)
		for _k in range(10):
			sense_ui.force_refresh(0.1)
		var chase_col := sense_ui.get_indicator_color()
		_assert(chase_col.r > 0.85 and chase_col.g < 0.35, "MouseSenseUI shifts to crimson red during CHASE")
		chef.transition_to(ChefController.AIState.PATROL)
		suspicion.suspicion = 0.0

	var pause_ui := main.get_node_or_null("PauseMenu") as PauseMenu
	var main_menu_ui := main.get_node_or_null("MainMenu") as MainMenu
	_assert(pause_ui != null and main_menu_ui != null, "PauseMenu and MainMenu exist in Main")
	if pause_ui and main_menu_ui:
		pause_ui.open_pause()
		_assert(pause_ui.is_open and int(gm.get("current_state")) == gm.GameState.PAUSED, "PauseMenu opens and sets GameState.PAUSED")
		pause_ui.camera_option.select(0)
		pause_ui.camera_option.item_selected.emit(0)
		pause_ui.sens_slider.value = 0.0040
		_assert_approx(mouse.camera_rig.mouse_sensitivity, 0.0040, 0.0002, "PauseMenu syncs CameraRig mouse_sensitivity")
		_assert(int(mouse.camera_rig.current_mode) == 0, "PauseMenu syncs CameraRig mode")
		pause_ui.close_pause()
		_assert(not pause_ui.is_open and int(gm.get("current_state")) == gm.GameState.PLAYING, "PauseMenu closes cleanly and resumes PLAYING")
		main_menu_ui.open_menu()
		_assert(main_menu_ui.visible and int(gm.get("current_state")) == gm.GameState.PAUSED, "MainMenu opens cleanly")
		main_menu_ui.close_menu(true)
		_assert(not main_menu_ui.visible and int(gm.get("current_state")) == gm.GameState.PLAYING, "MainMenu closes into PLAYING")
		# Restore default Smooth Turn & sensitivity
		mouse.camera_rig.set_camera_mode(CameraRig.CameraMode.SMOOTH_TURN)
		mouse.camera_rig.mouse_sensitivity = 0.0025

	# 7. CROUCH SOUND BLOCKING & [F] WIRE CLIMB CONFIRMATION
	print("--- 7. Crouch Sound Blocking & [F] Wire Climb Confirmation ---")
	gm.reset_run(false)
	await physics_frame

	# 7a. Crouch footsteps (loudness = 1.0) must NOT emit sound_heard or block suspicion decay
	_assert(InputMap.has_action("climb_wire"), "climb_wire Input Action exists in project.godot")
	var f_events := InputMap.action_get_events("climb_wire")
	_assert(f_events.size() > 0 and (f_events[0] as InputEventKey).physical_keycode == KEY_F, "[F] climb_wire bound to KEY_F")

	var heard_crouch_count := 0
	var crouch_cb := func(_o: Vector3, _l: float, tag: String):
		if tag == "mouse_crouch":
			heard_crouch_count += 1
	suspicion.sound_heard.connect(crouch_cb)
	suspicion.set_player_in_sight(false)
	suspicion.suspicion = 40.0
	suspicion._decay_delay_timer = 0.0
	mouse.global_position = chef.global_position + Vector3(3.0, 0.0, 0.0)
	bus.emit_sound(mouse.global_position, 2.5, 1.0, "mouse_crouch")
	_assert(heard_crouch_count == 0, "mouse_crouch (loudness=1.0) does NOT trigger ChefSuspicion sound_heard")
	var pre_decay := suspicion.suspicion
	suspicion.step_suspicion(0.5, 10.0)
	_assert(suspicion.suspicion < pre_decay, "Suspicion decays naturally after crouch footstep (%.2f -> %.2f)" % [pre_decay, suspicion.suspicion])
	suspicion.sound_heard.disconnect(crouch_cb)

	# 7b. ClimbableWire requires [F] confirmation, stays attached across 10+ physics frames, climbs smoothly for 15 frames
	var kitchen_wire := main.find_child("KitchenHigh_ClimbWire", true, false) as ClimbableWire
	var fridge_wire := main.find_child("FridgeClimbWire", true, false) as ClimbableWire
	_assert(kitchen_wire != null and fridge_wire != null, "Both KitchenHigh_ClimbWire and FridgeClimbWire exist")
	for wire_item in [kitchen_wire, fridge_wire]:
		if wire_item == null:
			continue
		var wire := wire_item as ClimbableWire
		var anchor := wire.get_closest_shape_anchor_world(Vector3.INF)
		var out_dir := wire.get_outward_direction_xz()
		mouse.is_climbing = false
		mouse._active_wire = null
		mouse._climb_cooldown_timer = 0.0
		mouse._climb_input_lock_timer = 0.0
		mouse.is_dragging_heavy = false
		mouse._apply_crouch_state(false)
		mouse.velocity = Vector3.ZERO
		mouse.global_position = Vector3(anchor.x + out_dir.x * 0.25, 0.05, anchor.z + out_dir.z * 0.25)
		mouse.enter_climb_wire(wire)

		# Simulate W and Space while near wire: must NOT start climbing
		Input.action_press("move_forward")
		mouse._handle_movement(0.016)
		Input.action_release("move_forward")
		_assert(not mouse.is_climbing, "%s: pressing W does NOT auto-climb" % wire.name)

		Input.action_press("jump")
		mouse._handle_movement(0.016)
		Input.action_release("jump")
		await physics_frame
		await physics_frame
		_assert(not mouse.is_climbing, "%s: pressing Space does NOT auto-climb" % wire.name)

		# Reset floor position cleanly, press [F], and run 10 consecutive physics frames
		mouse.velocity = Vector3.ZERO
		mouse.global_position = Vector3(anchor.x + out_dir.x * 0.25, 0.05, anchor.z + out_dir.z * 0.25)
		mouse.enter_climb_wire(wire)
		var ev_f_down := InputEventKey.new()
		ev_f_down.physical_keycode = KEY_F
		ev_f_down.pressed = true
		Input.parse_input_event(ev_f_down)
		Input.flush_buffered_events()
		mouse._handle_movement(0.016)
		var ev_f_up := InputEventKey.new()
		ev_f_up.physical_keycode = KEY_F
		ev_f_up.pressed = false
		Input.parse_input_event(ev_f_up)
		Input.flush_buffered_events()
		for _f_idx in range(10):
			await physics_frame
		var xz_dist := Vector2(mouse.global_position.x - anchor.x, mouse.global_position.z - anchor.z).length()
		_assert(mouse.is_climbing, "%s: stays attached (is_climbing=true) across 10 physics frames" % wire.name)
		_assert(xz_dist < 0.45, "%s: no sideways ejection (xz_dist=%.3f < 0.45)" % [wire.name, xz_dist])

		# Hold W for 15 physics frames -> must climb up clearly
		var y_before := mouse.global_position.y
		Input.action_press("move_forward")
		for _c_idx in range(15):
			await physics_frame
		Input.action_release("move_forward")
		_assert(mouse.global_position.y > y_before + 0.20, "%s: holding W for 15 frames climbs up (%.2f -> %.2f)" % [wire.name, y_before, mouse.global_position.y])

		# Press [F] again after lock timer -> releases cleanly
		var ev_f_down2 := InputEventKey.new()
		ev_f_down2.physical_keycode = KEY_F
		ev_f_down2.pressed = true
		Input.parse_input_event(ev_f_down2)
		Input.flush_buffered_events()
		mouse._handle_movement(0.016)
		var ev_f_up2 := InputEventKey.new()
		ev_f_up2.physical_keycode = KEY_F
		ev_f_up2.pressed = false
		Input.parse_input_event(ev_f_up2)
		Input.flush_buffered_events()
		await physics_frame
		await physics_frame
		_assert(not mouse.is_climbing, "%s: pressing [F] again releases wire cleanly" % wire.name)

	# Dragging heavy food prevents climbing
	if fridge_wire:
		mouse.is_dragging_heavy = true
		mouse._climb_cooldown_timer = 0.0
		_assert(not mouse.start_climbing(fridge_wire) and not mouse.is_climbing, "Cannot climb wire while dragging HeavyFoodItem")
		mouse.is_dragging_heavy = false

	# 8. 2X MAP EXPANSION, A* REACHABILITY & ALL ELECTRICAL WIRES AUDIT
	print("--- 8. 2x Map Expansion, A* Reachability & Electrical Wire Network ---")
	gm.reset_run(false)
	await physics_frame

	var wall_w := main.find_child("WallOuterWest", true, false) as Node3D
	var wall_e := main.find_child("WallOuterEast", true, false) as Node3D
	var wall_n := main.find_child("WallOuterNorth", true, false) as Node3D
	var wall_s := main.find_child("WallOuterSouth", true, false) as Node3D
	if wall_w and wall_e and wall_n and wall_s:
		var span_x := absf(wall_e.global_position.x - wall_w.global_position.x) - 0.3
		var span_z := absf(wall_s.global_position.z - wall_n.global_position.z) - 0.3
		var area_m2 := span_x * span_z
		_assert(area_m2 >= 396.0 * 1.85, "Expanded map floor area >= 1.85x old 396m2 (got=%.1fm2, %.2fx)" % [area_m2, area_m2 / 396.0])

	var mm_data: Dictionary = chef.get_debug_minimap_data()
	var pf: ChefGridPathfinder = mm_data.get("pathfinder") as ChefGridPathfinder
	if pf:
		pf.build_grid(main.get_world_3d())
		var sched_root := main.find_child("ChefSchedulePoints", true, false)
		var all_sched_ok := true
		if sched_root:
			for sp in sched_root.get_children():
				if sp is Node3D:
					var p := pf.find_shortest_path(chef.global_position, (sp as Node3D).global_position, main.get_world_3d())
					if p.size() < 2:
						all_sched_ok = false
		_assert(all_sched_ok, "ChefGridPathfinder reaches all expanded ChefSchedulePoints")
		var p_breaker := pf.find_shortest_path(chef.global_position, puzzle._breaker_pos + Vector3(0.0, 0.0, 0.95), main.get_world_3d())
		var p_vault := pf.find_shortest_path(chef.global_position, puzzle._vault_pos + Vector3(0.0, 0.0, 1.20), main.get_world_3d())
		_assert(p_breaker.size() >= 2 and p_vault.size() >= 2, "ChefGridPathfinder reaches Pantry Breaker (%d) and Prep Island Vault (%d)" % [p_breaker.size(), p_vault.size()])

	var all_wires := main.find_children("*", "ClimbableWire", true, false)
	_assert(all_wires.size() >= 4, "At least 4 ClimbableWires exist across 2x map (count=%d)" % all_wires.size())
	var space_3d: PhysicsDirectSpaceState3D = (main as Node3D).get_world_3d().direct_space_state
	for w_node in all_wires:
		var cw := w_node as ClimbableWire
		if cw == null:
			continue
		var anchor := cw.get_closest_shape_anchor_world(Vector3.INF)
		var out_dir := cw.get_outward_direction_xz()
		_assert(cw.get_bottom_y() <= 0.25 and cw.get_top_y() >= 1.6, "%s: valid bottom/top Y (%.2f..%.2f)" % [cw.name, cw.get_bottom_y(), cw.get_top_y()])
		_assert(is_equal_approx(out_dir.length(), 1.0), "%s: normalized outward_normal" % cw.name)

		# Verify solid Layer-1 shelf/floor directly under TopDismountPoint
		var dismount_pos := cw.get_top_dismount_global_position(anchor)
		var q_down := PhysicsRayQueryParameters3D.create(dismount_pos + Vector3(0, 0.15, 0), dismount_pos + Vector3(0, -0.55, 0), 1)
		q_down.collide_with_areas = false
		var hit_down: Dictionary = space_3d.intersect_ray(q_down)
		_assert(not hit_down.is_empty(), "%s: solid Layer-1 standable surface under TopDismountPoint" % cw.name)

		# Verify [F] attach + 10 physics frames + W climbs upward
		mouse.is_climbing = false
		mouse._active_wire = null
		mouse._climb_cooldown_timer = 0.0
		mouse._climb_input_lock_timer = 0.0
		mouse.is_dragging_heavy = false
		mouse._apply_crouch_state(false)
		mouse.velocity = Vector3.ZERO
		mouse.global_position = Vector3(anchor.x + out_dir.x * 0.25, 0.05, anchor.z + out_dir.z * 0.25)
		mouse.enter_climb_wire(cw)
		var ev_down := InputEventKey.new()
		ev_down.physical_keycode = KEY_F
		ev_down.pressed = true
		Input.parse_input_event(ev_down)
		Input.flush_buffered_events()
		mouse._handle_movement(0.016)
		var ev_up := InputEventKey.new()
		ev_up.physical_keycode = KEY_F
		ev_up.pressed = false
		Input.parse_input_event(ev_up)
		Input.flush_buffered_events()
		for _f in range(10):
			await physics_frame
		_assert(mouse.is_climbing, "%s: [F] attach stays is_climbing=true for 10 frames" % cw.name)
		var y0 := mouse.global_position.y
		Input.action_press("move_forward")
		for _f in range(10):
			await physics_frame
		Input.action_release("move_forward")
		_assert(mouse.global_position.y > y0 + 0.15, "%s: holding W climbs upward (%.2f -> %.2f)" % [cw.name, y0, mouse.global_position.y])
		mouse.is_climbing = false
		mouse._active_wire = null

	var all_ewires := main.find_children("*", "ElectricalWire", true, false)
	_assert(all_ewires.size() >= 6, "At least 6 overhead/switch ElectricalWires exist (count=%d)" % all_ewires.size())
	var pwire := puzzle.find_child("PuzzleVisualWire", true, false)
	_assert(pwire != null and pwire.get_child_count() >= 4, "PuzzleVisualWire ceiling conduit built cleanly")

	# 9. PHYSICAL BREAKER RESTORE & STUCK-FREE NAVIGATION (WITH STEP CRATE UNDER BREAKER)
	print("--- 9. Physical Breaker Restore & Stuck-Free Navigation ---")
	gm.reset_run(false)
	await physics_frame
	if pf:
		pf.build_grid(main.get_world_3d())

	var stand_pt := puzzle.get_breaker_stand_position()
	_assert(not pf.is_cell_solid(pf.world_to_grid(stand_pt)), "BreakerStandPoint is on a clean walkable A* cell")

	# Place the Breaker StepCrate directly underneath the Breaker (player left it there!)
	var breaker_crate := puzzle.find_child("Thùng_gỗ_kê_chân_(Cầu_dao)", true, false) as RigidBody3D
	if breaker_crate == null:
		for prop_node in puzzle.find_children("*", "PushableProp", true, false):
			if prop_node is PushableProp and (prop_node as PushableProp).is_step_crate:
				breaker_crate = prop_node as RigidBody3D
				break
	if breaker_crate:
		breaker_crate.global_position = Vector3(puzzle._breaker_pos.x, 0.23, puzzle._breaker_pos.z + 0.35)
		breaker_crate.linear_velocity = Vector3.ZERO

	# Hide mouse safely out of sight so Chef doesn't switch to CHASE
	mouse.global_position = Vector3(12.2, 0.05, 11.4)
	suspicion.set_player_in_sight(false)
	suspicion.suspicion = 0.0

	var start_spots := [
		{ "name": "KitchenCenter", "pos": Vector3(-5.0, 0.05, -1.4) },
		{ "name": "DiningRoom",    "pos": Vector3(5.5, 0.05, -2.0) },
		{ "name": "LivingRoom",    "pos": Vector3(5.0, 0.05, 5.2) },
	]
	for sp_info in start_spots:
		puzzle.reset_puzzle_state()
		chef.set_blackout_mode(false)
		chef.transition_to(ChefController.AIState.PATROL)
		chef.global_position = sp_info["pos"]
		chef.velocity = Vector3.ZERO
		if breaker_crate:
			breaker_crate.global_position = Vector3(puzzle._breaker_pos.x, 0.23, puzzle._breaker_pos.z + 0.35)
			breaker_crate.linear_velocity = Vector3.ZERO

		var path_to_stand := pf.find_shortest_path(chef.global_position, stand_pt, main.get_world_3d())
		_assert(path_to_stand.size() >= 2, "From %s: A* returns valid path to BreakerStandPoint (len=%d)" % [sp_info["name"], path_to_stand.size()])

		puzzle._trigger_cut_power()
		var max_zero_vel_sec := 0.0
		var cur_zero_vel_sec := 0.0
		var sim_dt := 1.0 / 60.0
		var max_steps := 2400 # up to 40s simulated at 60Hz for cross-map 2x blackout walk
		var printed_stall := false
		for _step in range(max_steps):
			if not puzzle.power_cut:
				break
			await physics_frame
			var dist_b := Vector2(chef.global_position.x - puzzle._breaker_pos.x, chef.global_position.z - puzzle._breaker_pos.z).length()
			if dist_b > 2.5:
				if chef.actual_horizontal_speed < 0.10:
					cur_zero_vel_sec += sim_dt
					max_zero_vel_sec = maxf(max_zero_vel_sec, cur_zero_vel_sec)
					if cur_zero_vel_sec > 1.5 and not printed_stall:
						printed_stall = true
						print("  [DBG %s] stalled at pos=%s state=%s" % [sp_info["name"], str(chef.global_position), chef.get_state_name()])
				else:
					cur_zero_vel_sec = 0.0
		_assert(not puzzle.power_cut, "From %s: Chef physically navigates and restores Breaker with crate underneath (final_pos=%s)" % [sp_info["name"], str(chef.global_position)])
		_assert(max_zero_vel_sec <= 1.5, "From %s: Chef never dead-stalls > 1.5s while approaching Breaker (max_stall=%.2fs)" % [sp_info["name"], max_zero_vel_sec])

	# 10. FULL CLIMB + AUTO-MANTLE, 2X DECOR SCALE/BLACKOUT & WALL SEAL AUDIT
	print("--- 10. ClimbableWire Auto-Mantle, 2x Decor & Wall Seal Audit ---")
	puzzle.reset_puzzle_state()
	var space_10: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for w in all_wires:
		if not is_instance_valid(w):
			continue
		var safe_bot: Vector3 = w.get_safe_climb_position(w.get_bottom_y() + 0.10, mouse.climb_wire_clearance)
		var safe_top: Vector3 = Vector3(safe_bot.x, w.get_top_y() + 0.30, safe_bot.z)
		var q_col := PhysicsRayQueryParameters3D.create(safe_bot, safe_top, 65)
		q_col.collide_with_areas = false
		var col_hit: Dictionary = space_10.intersect_ray(q_col)
		_assert(col_hit.is_empty(), "Wire '%s' climb column (bottom..top+0.3m) has 0 Layer-1/7 obstructions" % w.name)

		mouse.is_caught = false
		mouse.is_climbing = false
		mouse._is_mantling = false
		mouse.is_crouching = false
		mouse.is_dragging_heavy = false
		mouse._climb_cooldown_timer = 0.0
		mouse.global_position = Vector3(safe_bot.x, 0.05, safe_bot.z)
		mouse.velocity = Vector3.ZERO
		await physics_frame
		var attached := mouse.start_climbing(w)
		_assert(attached and mouse.is_climbing, "Wire '%s' attaches cleanly via [F] from floor" % w.name)

		Input.action_press("move_forward")
		for _f in range(180):
			await physics_frame
			if not mouse.is_climbing and not mouse._is_mantling:
				break
		Input.action_release("move_forward")
		_assert(not mouse.is_climbing and not mouse._is_mantling, "Wire '%s' completes climb + auto-mantle within 180 frames" % w.name)
		_assert(mouse.global_position.y >= w.get_surface_top_y() - 0.05, "Wire '%s' ends standing on top surface (y=%.2f >= %.2f)" % [w.name, mouse.global_position.y, w.get_surface_top_y() - 0.05])

	# 10.2 Decor Scale & Blackout Lighting Audit
	var dressing: Node = main.find_child("KitchenDressing", true, false)
	var exp_wings: Node = main.find_child("Expanded2xWings", true, false)
	var non_unit_scale_count := 0
	for root_n in [dressing, exp_wings]:
		if root_n == null:
			continue
		for sb in root_n.find_children("*", "StaticBody3D", true, false):
			if not (sb as Node3D).scale.is_equal_approx(Vector3.ONE):
				non_unit_scale_count += 1
			for cs in sb.find_children("*", "CollisionShape3D", true, false):
				if not (cs as Node3D).scale.is_equal_approx(Vector3.ONE):
					non_unit_scale_count += 1
	_assert(non_unit_scale_count == 0, "All decor/2x-wing StaticBody3D & CollisionShape3D have scale == Vector3.ONE (bad=%d)" % non_unit_scale_count)

	var perim_lights: Node = main.find_child("PerimeterLights2x", true, false)
	_assert(perim_lights != null, "PerimeterLights2x node exists")
	var atmo := main.find_child("AtmosphereDarkness", true, false) as AtmosphereDarknessController
	if atmo and perim_lights:
		atmo.set_blackout(true)
		for _pf in range(45):
			await process_frame
		var lit_in_blackout := 0
		for l_node in perim_lights.find_children("*", "Light3D", true, false):
			var l3d := l_node as Light3D
			if l3d.light_energy > 0.15:
				lit_in_blackout += 1
		_assert(lit_in_blackout == 0, "All PerimeterLights2x dim off during Blackout (still_lit=%d)" % lit_in_blackout)
		atmo.set_blackout(false)
		for _pf in range(45):
			await process_frame

	# 10.3 Wall Boundary Seal & Anti-Clipping Test
	var wall_rays := [
		{ "name": "North", "from": Vector3(0.0, 1.0, -11.0), "to": Vector3(0.0, 1.0, -14.0) },
		{ "name": "South", "from": Vector3(0.0, 1.0, 11.0),  "to": Vector3(0.0, 1.0, 14.0) },
		{ "name": "West",  "from": Vector3(-14.5, 1.0, 0.0), "to": Vector3(-17.5, 1.0, 0.0) },
		{ "name": "East",  "from": Vector3(14.5, 1.0, 0.0),  "to": Vector3(17.5, 1.0, 0.0) },
		{ "name": "NorthLow", "from": Vector3(-14.0, 0.15, -11.0), "to": Vector3(-14.0, 0.15, -14.0) },
		{ "name": "CornerNW", "from": Vector3(-15.5, 0.15, -12.0), "to": Vector3(-17.0, 0.15, -13.5) },
	]
	for wr in wall_rays:
		var wq := PhysicsRayQueryParameters3D.create(wr["from"], wr["to"], 1)
		wq.collide_with_areas = false
		var whit: Dictionary = space_10.intersect_ray(wq)
		_assert(not whit.is_empty(), "Outer wall ray '%s' sealed on Layer 1" % wr["name"])

	mouse.is_climbing = false
	mouse._is_mantling = false
	mouse.global_position = Vector3(0.0, 0.05, -12.15)
	mouse.velocity = Vector3.ZERO
	Input.action_press("move_forward")
	for _mf in range(30):
		await physics_frame
	Input.action_release("move_forward")
	_assert(absf(mouse.global_position.x) < 16.0 and absf(mouse.global_position.z) < 12.5, "Mouse cannot clip through outer wall (pos=%s)" % str(mouse.global_position))
	_assert((mouse.collision_mask & 1) != 0, "MousePlayer retains Layer 1 collision_mask after climbing/mantling")

	# 11. ROOM PARTITION SEAL & 100% STATICBODY3D WALL COLLIDER AUDIT
	print("--- 11. Room Partition Seal & Wall Collider Audit ---")
	var outer_shell: Node = main.find_child("OuterShell", true, false)
	var div_walls: Node = main.find_child("DividingWalls", true, false)
	_assert(outer_shell != null and div_walls != null, "OuterShell and DividingWalls exist")

	var wall_nodes_checked := 0
	var wall_collider_failures := 0
	var seen_shapes: Dictionary = {}
	for wgroup in [outer_shell, div_walls]:
		if wgroup == null:
			continue
		for child in wgroup.get_children():
			var cname: String = child.name
			if not (cname.begins_with("Wall")):
				continue
			wall_nodes_checked += 1
			if not (child is StaticBody3D):
				wall_collider_failures += 1
				print("  [FAIL-WALL] Not StaticBody3D: ", cname)
				continue
			var sb := child as StaticBody3D
			if sb.collision_layer != 1 or not sb.scale.is_equal_approx(Vector3.ONE):
				wall_collider_failures += 1
				print("  [FAIL-WALL] Bad layer/scale: ", cname)
				continue
			var col_node := sb.get_node_or_null("CollisionShape3D") as CollisionShape3D
			var mesh_node := sb.get_node_or_null("MeshInstance3D") as MeshInstance3D
			if col_node == null or col_node.disabled or mesh_node == null:
				wall_collider_failures += 1
				print("  [FAIL-WALL] Missing CollisionShape3D or MeshInstance3D: ", cname)
				continue
			if not col_node.scale.is_equal_approx(Vector3.ONE) or not mesh_node.scale.is_equal_approx(Vector3.ONE):
				wall_collider_failures += 1
				print("  [FAIL-WALL] Non-unit child scale: ", cname)
				continue
			if not (col_node.shape is BoxShape3D) or not (mesh_node.mesh is BoxMesh):
				wall_collider_failures += 1
				print("  [FAIL-WALL] Non-box shape/mesh: ", cname)
				continue
			var bshape := col_node.shape as BoxShape3D
			var bmesh := mesh_node.mesh as BoxMesh
			if seen_shapes.has(bshape.get_instance_id()):
				wall_collider_failures += 1
				print("  [FAIL-WALL] Shared BoxShape3D: ", cname)
				continue
			seen_shapes[bshape.get_instance_id()] = true
			if not bshape.size.is_equal_approx(bmesh.size):
				wall_collider_failures += 1
				print("  [FAIL-WALL] Shape/Mesh size mismatch on %s: %s vs %s" % [cname, str(bshape.size), str(bmesh.size)])
	_assert(wall_nodes_checked >= 42 and wall_collider_failures == 0, "All %d wall nodes are unique 1:1 StaticBody3D Layer-1 colliders (failures=%d)" % [wall_nodes_checked, wall_collider_failures])

	# Audit 2: Raycast along all 3 partition planes at y=1.2m (above mouseholes, excluding 6 RoomDoors)
	var door_centers_x: Array[float] = [-13.5, -0.4, 3.2, 13.5]
	var door_half_gap := 0.95
	var partition_gaps := 0

	# Cross wall z=1.0 across full x in [-15.8, +15.8]
	var rx := -15.8
	while rx <= 15.81:
		var in_door := false
		for dcx in door_centers_x:
			if absf(rx - dcx) <= door_half_gap:
				in_door = true
				break
		if not in_door:
			var rq := PhysicsRayQueryParameters3D.create(Vector3(rx, 1.2, 0.2), Vector3(rx, 1.2, 1.8), 1)
			rq.collide_with_areas = false
			var rhit: Dictionary = space_10.intersect_ray(rq)
			if rhit.is_empty():
				partition_gaps += 1
				print("  [FAIL-GAP] Cross wall z=1.0 open at x=%.2f" % rx)
		rx += 0.4

	# Kitchen/Dining wall x=1.0 across z in [-12.4, +0.8] (door at z=-4.0)
	var rz := -12.4
	while rz <= 0.81:
		if absf(rz - (-4.0)) > door_half_gap:
			var rq := PhysicsRayQueryParameters3D.create(Vector3(0.2, 1.2, rz), Vector3(1.8, 1.2, rz), 1)
			rq.collide_with_areas = false
			var rhit: Dictionary = space_10.intersect_ray(rq)
			if rhit.is_empty():
				partition_gaps += 1
				print("  [FAIL-GAP] KD wall x=1.0 open at z=%.2f" % rz)
		rz += 0.4

	# Bath/Living wall x=-2.0 across z in [1.2, 12.4] (door at z=4.8)
	rz = 1.2
	while rz <= 12.41:
		if absf(rz - 4.8) > door_half_gap:
			var rq := PhysicsRayQueryParameters3D.create(Vector3(-2.8, 1.2, rz), Vector3(-1.2, 1.2, rz), 1)
			rq.collide_with_areas = false
			var rhit: Dictionary = space_10.intersect_ray(rq)
			if rhit.is_empty():
				partition_gaps += 1
				print("  [FAIL-GAP] HB wall x=-2.0 open at z=%.2f" % rz)
		rz += 0.4
	_assert(partition_gaps == 0, "Zero partition wall gaps at y=1.2m across all 3 dividing walls (gaps=%d)" % partition_gaps)

	# Audit 3: ChefGridPathfinder reaches all 4 rooms + BreakerStandPoint through RoomDoors
	if pf:
		pf.build_grid(main.get_world_3d())
		var room_targets := {
			"Kitchen": Vector3(-5.0, 0.0, -1.4),
			"Dining": Vector3(5.5, 0.0, -2.0),
			"Living": Vector3(5.0, 0.0, 5.2),
			"Bathroom": Vector3(-7.2, 0.0, 4.8),
			"Breaker": stand_pt,
		}
		var spawn_pt := Vector3(3.2, 0.0, -2.0)
		for rname in room_targets:
			var rpath := pf.find_shortest_path(spawn_pt, room_targets[rname], main.get_world_3d())
			_assert(rpath.size() >= 2, "ChefGridPathfinder reaches %s through sealed walls/RoomDoors (len=%d)" % [rname, rpath.size()])

	# 12. ROYAL CHEESE [Q] SINGLE-PRESS TOGGLE & MOUSEHOLE TUNNEL DRAGGING
	print("--- 12. Royal Cheese [Q] Toggle & MouseHoleTunnel Dragging ---")
	gm.reset_run(false)
	puzzle.reset_puzzle_state()
	puzzle._trigger_cut_power()
	puzzle._trigger_pickup_key()
	puzzle._trigger_open_vault()
	await physics_frame
	var cheese_12 := puzzle.spawned_royal_cheese
	_assert(cheese_12 != null and is_instance_valid(cheese_12), "Royal Cheese spawned for Section 12")
	if cheese_12 != null:
		cheese_12.freeze = false
		cheese_12.is_secured = false
		cheese_12.is_being_dragged = false
		cheese_12._toggle_lock_timer = 0.0
		mouse.is_caught = false
		mouse.is_struggling = false
		mouse.is_climbing = false
		mouse._is_mantling = false
		mouse.is_dragging_heavy = false
		mouse._drag_toggle_lock_timer = 0.0
		mouse.camera_rig.set("_yaw", 0.0)

		# Test 1: Single press [Q] toggles drag ON; 15 frames walking; second press [Q] toggles drag OFF
		cheese_12.global_position = Vector3(4.20, 0.11, -1.80)
		mouse.global_position = Vector3(4.20, 0.05, -2.10)
		mouse.velocity = Vector3.ZERO
		await physics_frame

		Input.action_press("env_interact")
		await process_frame
		await process_frame
		Input.action_release("env_interact")
		_assert(mouse.is_dragging_heavy and cheese_12.is_being_dragged, "Single [Q] press toggles Royal Cheese drag ON")

		var start_cheese_pos := cheese_12.global_position
		Input.action_press("move_forward")
		for _f in range(15):
			await physics_frame
		Input.action_release("move_forward")
		_assert(mouse.is_dragging_heavy and cheese_12.is_being_dragged, "Drag remains active after releasing [Q] and walking 15 frames")
		_assert(cheese_12.global_position.distance_to(start_cheese_pos) > 0.10, "Royal Cheese follows mouse during toggle drag")
		_assert(cheese_12.global_position.distance_to(mouse.global_position) <= 0.75, "Royal Cheese stays within 0.75m of mouse while dragging")

		# Wait past _toggle_lock_timer (0.15s) then press [Q] again to drop
		for _w in range(12):
			await process_frame
		Input.action_press("env_interact")
		await process_frame
		await process_frame
		Input.action_release("env_interact")
		_assert(not mouse.is_dragging_heavy and not cheese_12.is_being_dragged, "Second [Q] press toggles Royal Cheese drag OFF")

		var drop_pos := cheese_12.global_position
		Input.action_press("move_forward")
		for _f in range(15):
			await physics_frame
		Input.action_release("move_forward")
		_assert(cheese_12.global_position.distance_to(drop_pos) < 0.05, "Released Royal Cheese stays put while mouse walks away")

		# Test 2: Drag Royal Cheese straight through MouseHoleTunnel (Tunnel_Dining_Living_Link at x=9.40, z=1.00)
		cheese_12.global_position = Vector3(9.40, 0.11, -0.05)
		mouse.global_position = Vector3(9.40, 0.05, 0.25)
		mouse.velocity = Vector3.ZERO
		mouse.camera_rig.set("_yaw", 0.0)
		cheese_12._toggle_lock_timer = 0.0
		mouse._drag_toggle_lock_timer = 0.0
		await physics_frame

		Input.action_press("env_interact")
		await process_frame
		await process_frame
		Input.action_release("env_interact")
		_assert(mouse.is_dragging_heavy and cheese_12.is_being_dragged, "Mouse attaches Royal Cheese at MouseHoleTunnel entrance")

		var crouched_in_tunnel := false
		Input.action_press("move_back")
		for _tf in range(260):
			await physics_frame
			if mouse.is_in_mouse_tunnel() and mouse.is_crouching:
				crouched_in_tunnel = true
			if mouse.global_position.z >= 1.65 and cheese_12.global_position.z >= 1.25:
				break
		Input.action_release("move_back")

		_assert(crouched_in_tunnel, "Mouse auto-crouches while dragging Royal Cheese inside MouseHoleTunnel")
		_assert(mouse.global_position.z >= 1.60, "Mouse exits other side of MouseHoleTunnel (z=%.2f >= 1.60)" % mouse.global_position.z)
		_assert(cheese_12.global_position.z >= 1.25, "Royal Cheese passes cleanly through z=1.00 wall mousehole (z=%.2f >= 1.25)" % cheese_12.global_position.z)
		_assert(cheese_12.is_being_dragged and cheese_12.global_position.distance_to(mouse.global_position) <= 0.65, "Royal Cheese remains attached within 0.65m after exiting tunnel")

	# 13. ANNOYED LEVEL FORMULA & 11+ LEVEL CHEF AI ESCALATION
	print("--- 13. Annoyed Level Formula & 11+ Level Chef AI Escalation ---")
	gm.reset_run(false)
	await physics_frame
	var annoy_sys: ChefAnnoyanceSystem = chef.get_annoyance_system()
	var chase_tree: ChefChaseSkillTree = chef.get("_chase_skill_tree") as ChefChaseSkillTree
	var pred_tree: ChefPredictionSkillTree = chef.get("_prediction_skill_tree") as ChefPredictionSkillTree
	var patrol_state: ChefPatrolState = chef.get("_state_patrol") as ChefPatrolState
	_assert(annoy_sys != null and chase_tree != null and pred_tree != null and patrol_state != null, "OOP AnnoyanceSystem, SkillTrees & PatrolState exist")

	# Formula check: detection=2 (+2.0), chase=100s (+1.0), food=25g (+2.5), playtime=300s (+0.99) -> raw=6.49, level=6
	var lvl_calc := annoy_sys.set_manual_inputs(2, 100.0, 25.0, 300.0, false)
	_assert_approx(annoy_sys.annoyance_raw, 6.49, 0.005, "Annoyed raw formula matches 2*1 + 100*0.01 + 25*0.1 + 300*0.0033 = 6.49")
	_assert(lvl_calc == 6 and annoy_sys.annoyance_level == 6, "Annoyed level floors 6.49 -> 6")

	# Patrol/Cook ratios across Lv0, Lv1, Lv6, Lv10
	_assert(patrol_state.get_patrol_cook_ratio(1).is_equal_approx(Vector2(0.20, 0.80)), "Lv1 Patrol/Cook ratio is 20/80")
	_assert(patrol_state.get_patrol_cook_ratio(6).is_equal_approx(Vector2(0.50, 0.50)), "Lv6 Patrol/Cook ratio is 50/50")
	_assert(patrol_state.get_patrol_cook_ratio(10).is_equal_approx(Vector2(1.00, 0.00)), "Lv10 Patrol/Cook ratio is 100/0")
	var stove_wp := Vector3(-5.0, 0.0, -7.0)
	var pause_lv1 := patrol_state.get_waypoint_pause_duration(stove_wp, 1, 0.75)
	var pause_lv6 := patrol_state.get_waypoint_pause_duration(stove_wp, 6, 0.75)
	var pause_lv10 := patrol_state.get_waypoint_pause_duration(stove_wp, 10, 0.75)
	_assert(pause_lv1 > pause_lv6 and pause_lv10 <= 0.35, "Cook stop pause scales down Lv1(%.2f) > Lv6(%.2f) > Lv10(%.2f)" % [pause_lv1, pause_lv6, pause_lv10])

	# Speed multipliers across Lv1, Lv2, Lv7, Lv11, Lv12
	_assert_approx(chase_tree.get_speed_multiplier_for_level(1), 1.00, 0.001, "Lv1 speed multiplier = 1.00")
	_assert_approx(chase_tree.get_speed_multiplier_for_level(2), 1.20, 0.001, "Lv2 speed multiplier = 1.20 (+20%)")
	_assert_approx(chase_tree.get_speed_multiplier_for_level(7), 1.56, 0.001, "Lv7 speed multiplier = 1.56 (+30% over Lv2)")
	_assert_approx(chase_tree.get_speed_multiplier_for_level(11), 1.56 * 1.10, 0.001, "Lv11 speed multiplier = +10% over Lv10")
	_assert_approx(chase_tree.get_speed_multiplier_for_level(12), 1.56 * 1.20, 0.001, "Lv12 speed multiplier = +20% over Lv10")

	# Trap categories, limits, milestone waves & Lv9 BaitFoodProp
	_assert(pred_tree.get_max_active_traps_for_level(3) == 3, "Lv3 max traps = 3")
	_assert(pred_tree.get_max_active_traps_for_level(4) == 6, "Lv4 max traps = 6")
	_assert(pred_tree.get_max_active_traps_for_level(5) == 8, "Lv5 max traps = 8")
	_assert(pred_tree.get_max_active_traps_for_level(8) == 12, "Lv8 max traps = 12")
	_assert(pred_tree.get_unlocked_trap_categories(3).has(ChefPredictionSkillTree.TrapSpotCategory.DARK_CORNER), "Lv3 unlocks DARK_CORNER traps")
	_assert(pred_tree.get_unlocked_trap_categories(4).has(ChefPredictionSkillTree.TrapSpotCategory.FOOD_SPOT), "Lv4 unlocks FOOD_SPOT traps")
	_assert(pred_tree.get_unlocked_trap_categories(5).has(ChefPredictionSkillTree.TrapSpotCategory.RECENT_DETECTION), "Lv5 unlocks RECENT_DETECTION traps")
	_assert(pred_tree.get_unlocked_trap_categories(8).has(ChefPredictionSkillTree.TrapSpotCategory.PREDICTED), "Lv8 unlocks PREDICTED traps")
	_assert(not pred_tree.should_spawn_bait_near_trap(8) and pred_tree.should_spawn_bait_near_trap(9), "Bait near traps unlocks at Lv9")

	pred_tree.record_detection_position(Vector3(-4.0, 0.0, -2.0))
	var wave_count := pred_tree.evaluate_milestone_trap_wave(9, main.get_world_3d().direct_space_state, Vector3(-4.0, 0.0, -2.0), Vector3(1.5, 0.0, 0.0), [])
	_assert(wave_count >= 5, "Milestone wave up to Lv9 queues traps across categories (queued=%d)" % wave_count)

	annoy_sys.set_manual_inputs(9, 0.0, 0.0, 0.0, false)
	var lv9_trap := chef.place_ambush_trap(Vector3(-5.0, 0.0, -2.5), true)
	await physics_frame
	var bait_nodes := get_nodes_in_group("bait_food_props")
	_assert(lv9_trap != null and bait_nodes.size() >= 1, "Lv9 trap placement spawns BaitFoodProp")
	if lv9_trap != null and bait_nodes.size() >= 1:
		var bait_n := bait_nodes[bait_nodes.size() - 1] as Node3D
		var bait_dist := Vector2(bait_n.global_position.x - lv9_trap.global_position.x, bait_n.global_position.z - lv9_trap.global_position.z).length()
		_assert(bait_dist >= 0.30 and bait_dist <= 0.70, "BaitFoodProp spawns 0.30..0.70m near MouseTrapProp (dist=%.2f)" % bait_dist)

	# GameManager.add_food_grams & reset_run cleanup
	gm.reset_run(false)
	await physics_frame
	_assert(annoy_sys.detection_count == 0 and is_equal_approx(annoy_sys.total_chase_seconds, 0.0) and is_equal_approx(float(gm.get("food_grams_stolen")), 0.0) and annoy_sys.annoyance_level == 0, "GameManager.reset_run resets all Annoyed Level inputs")
	_assert(get_nodes_in_group("mouse_traps").is_empty() and get_nodes_in_group("bait_food_props").is_empty(), "GameManager.reset_run clears all traps and bait props")

	# 14. UNIVERSAL RUNTIME MESH-VS-COLLIDER AUDIT & MOUSE-HEIGHT PENETRATION TEST
	print("--- 14. Universal Mesh-vs-Collider & Mouse-Height Audit ---")
	var space_14: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var probe_box := BoxShape3D.new()
	probe_box.size = Vector3(0.06, 0.06, 0.06)
	var probe_q := PhysicsShapeQueryParameters3D.new()
	probe_q.shape = probe_box
	probe_q.collision_mask = 1
	probe_q.collide_with_areas = false

	var mesh_audit_checked := 0
	var mesh_audit_failures := 0
	var exempt_keywords := [
		"floor", "tile", "rug", "carpet", "puddle", "drape", "wire", "cable",
		"hook", "outlet", "junction", "lamp", "bulb", "light", "sconce",
		"flame", "beam", "cornice", "backsplash", "wainscot", "trim", "frame",
		"hide", "stash", "escape", "detection", "note", "loot", "pushable",
		"heavy", "trap", "bait", "door", "shadow", "debug", "mote", "steam",
		"pastry", "bread", "flour", "barrel", "jar", "canister", "book",
		"gramophone", "plant", "linen", "towel", "pipe", "clock"
	]

	var k_lvl: Node = main.kitchen_level
	var all_vis_nodes: Array[Node] = k_lvl.find_children("*", "MeshInstance3D", true, false) + k_lvl.find_children("*", "CSGBox3D", true, false)
	for vnode in all_vis_nodes:
		var g3 := vnode as GeometryInstance3D
		if g3 == null or not g3.is_visible_in_tree():
			continue
		if vnode is CSGBox3D and (vnode as CSGBox3D).use_collision:
			continue
		var path_lower := str(vnode.get_path()).to_lower()
		var is_exempt := false
		for kw in exempt_keywords:
			if path_lower.find(kw) >= 0:
				is_exempt = true
				break
		if is_exempt:
			continue
		var local_aabb: AABB = vnode.get_aabb()
		var world_center: Vector3 = (vnode as Node3D).global_transform * local_aabb.get_center()
		var world_size: Vector3 = (vnode as Node3D).global_transform.basis.get_scale().abs() * local_aabb.size
		var min_y: float = world_center.y - world_size.y * 0.5
		var big_dims := 0
		for d in [world_size.x, world_size.y, world_size.z]:
			if d >= 0.35:
				big_dims += 1
		if big_dims < 2 or min_y > 0.60 or world_size.y < 0.08:
			continue
		mesh_audit_checked += 1
		probe_q.transform = Transform3D(Basis.IDENTITY, world_center)
		var hits: Array[Dictionary] = space_14.intersect_shape(probe_q, 2)
		if hits.is_empty():
			mesh_audit_failures += 1
			print("  [FAIL-MESH-AUDIT] Missing Layer-1 collider at %s (center=%s size=%s)" % [str(vnode.get_path()), str(world_center), str(world_size)])
	_assert(mesh_audit_failures == 0, "Universal Mesh-vs-Collider Audit: all %d solid blocks have Layer-1 colliders (failures=%d)" % [mesh_audit_checked, mesh_audit_failures])

	# Test B: Mouse-height (y=0.12m & y=0.22m) raycast seal across all 3 dividing walls (excluding RoomDoors & MouseHoleTunnels)
	var hole_centers_x: Array[float] = [-15.20, -9.50, -6.50, 1.70, 9.40, 15.00]
	var door_x_list: Array[float] = [-13.5, -0.4, 3.2, 13.5]
	var low_gaps := 0
	for test_y in [0.12, 0.22]:
		var x_scan := -15.8
		while x_scan <= 15.81:
			var skip_x := false
			for dx in door_x_list:
				if absf(x_scan - dx) <= 0.98:
					skip_x = true
					break
			if not skip_x:
				for hx in hole_centers_x:
					if absf(x_scan - hx) <= 0.30:
						skip_x = true
						break
			if not skip_x:
				var lq := PhysicsRayQueryParameters3D.create(Vector3(x_scan, test_y, 0.2), Vector3(x_scan, test_y, 1.8), 1)
				lq.collide_with_areas = false
				if space_14.intersect_ray(lq).is_empty():
					low_gaps += 1
					print("  [FAIL-LOW-GAP] Cross wall z=1.0 open at x=%.2f y=%.2f" % [x_scan, test_y])
			x_scan += 0.4
	_assert(low_gaps == 0, "Mouse-height (0.12m & 0.22m) partition wall raycasts have 0 leaks (gaps=%d)" % low_gaps)

	# Push MousePlayer (both standing & crouching) into China Hutch (8.5, 1.1, -12.02, front face z=-11.595)
	mouse.is_caught = false
	mouse.is_climbing = false
	mouse._is_mantling = false
	mouse.is_dragging_heavy = false
	mouse.camera_rig.set("_yaw", 0.0)
	for crouch_mode in [false, true]:
		mouse._apply_crouch_state(crouch_mode)
		mouse.global_position = Vector3(8.50, 0.05, -11.35)
		mouse.velocity = Vector3.ZERO
		Input.action_press("move_forward")
		for _pf in range(25):
			await physics_frame
		Input.action_release("move_forward")
		_assert(mouse.global_position.z > -11.62, "Mouse (crouch=%s) blocked outside China Hutch solid collider (z=%.3f)" % [str(crouch_mode), mouse.global_position.z])
	mouse._apply_crouch_state(false)
	_assert(mouse.camera_rig != null and mouse.camera_rig.spring_arm != null and (mouse.camera_rig.spring_arm.collision_mask & 1) != 0, "CameraRig SpringArm3D has Layer 1 collision_mask enabled")

	print("-- 15. Wire Corner-Clearance, Chef Catch/Escape Anti-OOB & OutOfBoundsDeadzone --")
	# 15a. ElectricalWire End Pads & Orthogonal Alignment
	var wires_checked := 0
	var wires_with_pads := 0
	var wire_nodes: Array[Node] = []
	_collect_nodes_by_class(main, "ElectricalWire", wire_nodes)
	for wn in wire_nodes:
		var ew := wn as ElectricalWire
		if ew == null or ew.wire_type == ElectricalWire.WireType.CHEWABLE_SWITCH:
			continue
		wires_checked += 1
		_assert(ew.walkable_width >= 0.22, "ElectricalWire '%s' walkable_width >= 0.22m (got %.2f)" % [ew.name, ew.walkable_width])
		if ew.walkable_body != null and ew.walkable_body.get_node_or_null("StartPad") != null and ew.walkable_body.get_node_or_null("EndPad") != null:
			wires_with_pads += 1
	_assert(wires_checked >= 5 and wires_with_pads == wires_checked, "All %d walkable ElectricalWires have StartPad & EndPad transition colliders" % wires_checked)

	var w_kd := main.find_child("Wire_KitchenToDining", true, false) as ElectricalWire
	var w_ed := main.find_child("Wire_EastShelfToDining", true, false) as ElectricalWire
	if w_kd:
		var span_kd := w_kd.end_point - w_kd.start_point
		_assert(absf(span_kd.z) < 0.05, "Wire_KitchenToDining runs orthogonally along X into shelf center (dz=%.3f)" % span_kd.z)
	if w_ed:
		var span_ed := w_ed.end_point - w_ed.start_point
		_assert(absf(span_ed.z) < 0.05, "Wire_EastShelfToDining runs orthogonally along X into shelf center (dz=%.3f)" % span_ed.z)

	# 15b. Chef Catch & Struggle Escape In-Bounds Corner Test (NW outer wall corner)
	var saved_chef_pos := chef.global_position
	var saved_mouse_pos := mouse.global_position
	gm.reset_run(false)
	await physics_frame
	chef.global_position = Vector3(-15.0, 0.0, -11.6)
	mouse.global_position = Vector3(-15.2, 0.05, -11.8)
	var hand_pos := chef.get_raised_hand_world_pos()
	_assert(absf(hand_pos.x) <= 15.6 and absf(hand_pos.z) <= 12.1 and hand_pos.y >= 0.35, "Chef raised hand clamped inside outer walls in NW corner (pos=%s)" % str(hand_pos))

	gm.start_struggle()
	mouse.begin_struggle(chef, hand_pos, 1)
	mouse._complete_struggle_escape()
	var esc_pos := mouse.global_position
	_assert(absf(esc_pos.x) <= 15.6 and absf(esc_pos.z) <= 12.1 and esc_pos.y >= 0.0, "Struggle escape in NW corner keeps Mouse inside map bounds (pos=%s)" % str(esc_pos))
	_assert((mouse.collision_mask & 1) != 0, "Mouse preserves Layer 1 collision_mask after struggle escape")

	# 15c. OutOfBoundsDeadzone Instant Full Loss & Clean Reset
	var deadzone := main.get_node_or_null("OutOfBoundsDeadzone") as OutOfBoundsDeadzone
	_assert(deadzone != null, "OutOfBoundsDeadzone node exists on Main")
	if deadzone:
		for dz_name in ["DeadzoneFloor", "DeadzoneWallNorth", "DeadzoneWallSouth", "DeadzoneWallWest", "DeadzoneWallEast"]:
			_assert(deadzone.get_node_or_null(dz_name) is Area3D, "OutOfBoundsDeadzone has %s Area3D" % dz_name)

		var oob_death_menu := main.get_node_or_null("DeathMenu") as CanvasLayer
		gm.set_state(GameManager.GameState.PLAYING)
		mouse.global_position = Vector3(0.0, -2.0, 0.0)
		var triggered_floor := deadzone.check_bounds_now()
		_assert(triggered_floor, "OutOfBoundsDeadzone triggers on under-floor fall (y=-2.0)")
		_assert(gm.current_state == GameManager.GameState.DEAD, "Under-floor fall transitions immediately to GameState.DEAD")
		_assert(oob_death_menu != null and oob_death_menu.visible, "DeathMenu becomes visible on OutOfBoundsDeadzone trigger")
		_assert(gm.last_death_reason.length() > 0, "OutOfBoundsDeadzone sets non-empty death reason")

		gm.reset_run(false)
		await physics_frame
		_assert(gm.current_state == GameManager.GameState.PLAYING, "GameManager.reset_run(false) restores PLAYING state")
		_assert(oob_death_menu != null and not oob_death_menu.visible, "DeathMenu hides on reset_run(false)")
		_assert(absf(mouse.global_position.x) <= 15.6 and absf(mouse.global_position.z) <= 12.1 and mouse.global_position.y >= 0.0, "Mouse respawned inside bounds on reset_run(false)")

		mouse.global_position = Vector3(18.0, 0.5, 0.0)
		var triggered_east := deadzone.check_bounds_now()
		_assert(triggered_east and gm.current_state == GameManager.GameState.DEAD, "OutOfBoundsDeadzone triggers DEAD on horizontal OOB (x=18.0)")
		gm.reset_run(false)
		await physics_frame

	chef.global_position = saved_chef_pos
	mouse.global_position = saved_mouse_pos

	print("-- 16. Canonical 3D Cheese Model & Random Cheese Spawner --")
	var cheese_gltf_path := "res://assets/models/cheese_wedge/scene.gltf"
	_assert(ResourceLoader.exists(cheese_gltf_path), "Canonical cheese_wedge scene.gltf exists in assets/models/cheese_wedge/")
	var cheese_packed := load(cheese_gltf_path) as PackedScene
	_assert(cheese_packed != null, "cheese_wedge scene.gltf loads cleanly as PackedScene")

	var test_heavy := HeavyFoodItem.new()
	main.add_child(test_heavy)
	_assert(test_heavy.find_child("CheeseWedgeModel", true, false) != null, "HeavyFoodItem (Royal Cheese) uses CheeseWedgeModel 3D mesh")
	test_heavy.queue_free()

	var exp_builder := main.find_child("LevelExpansionBuilder", true, false) as LevelExpansionBuilder
	_assert(exp_builder != null, "LevelExpansionBuilder exists for random cheese spawning")
	if exp_builder:
		var rc_root := exp_builder.get_node_or_null("RandomCheeses")
		_assert(rc_root != null and rc_root.get_child_count() == exp_builder.random_cheese_spawn_count, "RandomCheeses spawns %d CheeseCollectibles" % exp_builder.random_cheese_spawn_count)

		var set_a := exp_builder.respawn_random_cheeses(101)
		var pos_a: Array[Vector3] = []
		for ca in set_a:
			pos_a.append(ca.position)
		await physics_frame
		var set_b := exp_builder.respawn_random_cheeses(202)
		var pos_b: Array[Vector3] = []
		for cb in set_b:
			pos_b.append(cb.position)
		var differs := false
		for p in pos_a:
			if not pos_b.has(p):
				differs = true
				break
		_assert(differs, "respawn_random_cheeses produces distinct random positions across seeds (101 vs 202)")

		if not set_b.is_empty():
			var c0 := set_b[0]
			_assert(c0.find_child("CheeseWedgeModel", true, false) != null, "Random CheeseCollectible uses CheeseWedgeModel 3D mesh")
			var before_food: int = gm.food_count
			var before_grams: float = gm.food_grams_stolen
			var collected := c0.collect()
			_assert(collected and gm.food_count == before_food + c0.food_value and gm.food_grams_stolen > before_grams, "Collecting Random CheeseCollectible increments food_count and food_grams_stolen")
		gm.reset_run(false)
		await physics_frame

	_finish()


func _collect_nodes_by_class(root: Node, target_script_class: String, out: Array[Node]) -> void:
	for child in root.get_children():
		if target_script_class == "ElectricalWire" and child is ElectricalWire:
			out.append(child)
		_collect_nodes_by_class(child, target_script_class, out)


func _finish() -> void:
	print("=== Test Summary: %d PASSED, %d FAILED ===" % [_passes, _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
	else:
		quit(0)
