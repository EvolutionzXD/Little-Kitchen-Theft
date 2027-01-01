extends SceneTree
## Headless unit/integration tests for sound localization, spatial suspicion falloff,
## Layer-1 wall occlusion, VirtualMouse drag/expiration, and Chef reaction delay.

var _passes: int = 0
var _failures: Array[String] = []
var _heard_count: int = 0
var _detected_count: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", label)
	else:
		_failures.append(label)
		printerr("  [FAIL] ", label)


func _on_sound_heard(_origin: Vector3, _loudness: float, _tag: String) -> void:
	_heard_count += 1


func _on_mouse_detected() -> void:
	_detected_count += 1


func _initialize() -> void:
	print("=== Starting Sound Localization Headless Tests ===")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var main_packed := load("res://scenes/main/Main.tscn") as PackedScene
	_assert(main_packed != null, "Main.tscn loads cleanly")
	if main_packed == null:
		_finish()
		return

	var main := main_packed.instantiate()
	root.add_child(main)
	for _i in range(4):
		await physics_frame

	var chef := main.get_node_or_null("ChefAI") as ChefController
	var mouse := main.get_node_or_null("MousePlayer") as MouseController
	var suspicion := main.get_node_or_null("ChefSuspicion") as ChefSuspicion
	var bus := root.get_node_or_null("SoundEventBus")
	_assert(chef != null and mouse != null and suspicion != null and bus != null, "Core nodes available")

	suspicion.sound_heard.connect(_on_sound_heard)
	suspicion.mouse_detected.connect(_on_mouse_detected)

	# 1. Sprint at 10m with radius 4.5m -> NO sound_heard, step_suspicion decays instead of rising to 100%
	suspicion.reset_all()
	suspicion.enable_sound_position_jitter = false
	_heard_count = 0
	_detected_count = 0
	chef.global_position = Vector3(5.0, 0.05, -4.0)
	mouse.global_position = Vector3(-5.0, 0.05, -4.0) # 10m away
	suspicion.set_player_in_sight(false, Vector3.ZERO)
	suspicion.suspicion = 25.0
	bus.emit_sound(mouse.global_position, 4.5, 3.0, "mouse_sprint")
	_assert(_heard_count == 0, "10m sprint with 4.5m radius does NOT trigger sound_heard")
	suspicion._decay_delay_timer = 0.0
	for _i in range(20):
		suspicion.step_suspicion(0.05, 75.0)
	_assert(suspicion.suspicion < 25.0, "step_suspicion outside passive_awareness_range decays (got=%.2f)" % suspicion.suspicion)

	# 2. Distant footsteps inside hearing range (6m, radius 8m, out of sight) cap <= 72% & no mouse_detected
	suspicion.reset_all()
	suspicion.enable_sound_position_jitter = false
	_heard_count = 0
	_detected_count = 0
	# Place both in Dining Room open center aisle (x=-4.0, 6m apart, clear of Storage/Kitchen Z=-6.5 wall!)
	chef.global_position = Vector3(-4.0, 0.05, -3.0)
	mouse.global_position = Vector3(-4.0, 0.05, 3.0) # 6m away
	suspicion.set_player_in_sight(false, Vector3.ZERO)
	for _i in range(25):
		suspicion._footstep_update_cooldown_timer = 0.0
		bus.emit_sound(mouse.global_position, 8.0, 3.0, "mouse_sprint")
	_assert(_heard_count >= 1, "6m sprint within 8m radius triggers sound_heard")
	_assert(suspicion.suspicion <= suspicion.distant_sound_suspicion_cap + 0.01, "Distant footsteps cap <= %.1f%% (got=%.2f)" % [suspicion.distant_sound_suspicion_cap, suspicion.suspicion])
	_assert(_detected_count == 0, "Distant footsteps NEVER emit mouse_detected")

	# 3. Layer-1 wall occlusion shrinks effective range (0.55x) and reduces suspicion gain
	var wall_body := StaticBody3D.new()
	wall_body.collision_layer = 1
	var wall_col := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(4.0, 3.0, 0.4)
	wall_col.shape = wall_box
	wall_col.position = Vector3(-4.0, 1.5, 0.0) # Between Chef (z=-3) and Mouse (z=+3)
	wall_body.add_child(wall_col)
	main.add_child(wall_body)
	await physics_frame
	await physics_frame

	suspicion.reset_all()
	suspicion.enable_sound_position_jitter = false
	_heard_count = 0
	# Radius 8.0m * wall_sound_range_multiplier (0.55) = 4.4m < 6.0m -> blocked by wall!
	bus.emit_sound(mouse.global_position, 8.0, 3.0, "mouse_sprint")
	_assert(_heard_count == 0, "Layer-1 wall shrinks 8m sound range to 4.4m so 6m sound is blocked")

	# Closer occluded sound (3.5m apart across wall, radius 8m -> eff 4.4m) gives much lower suspicion than unoccluded
	mouse.global_position = Vector3(-4.0, 0.05, 0.5) # 3.5m from Chef at z=-3 across wall at z=0
	suspicion.reset_all()
	suspicion.enable_sound_position_jitter = false
	bus.emit_sound(mouse.global_position, 8.0, 3.0, "mouse_sprint")
	var occluded_susp := suspicion.suspicion
	wall_body.queue_free()
	await physics_frame
	await physics_frame

	suspicion.reset_all()
	suspicion.enable_sound_position_jitter = false
	bus.emit_sound(mouse.global_position, 8.0, 3.0, "mouse_sprint")
	var clear_susp := suspicion.suspicion
	_assert(occluded_susp > 0.0 and occluded_susp < clear_susp * 0.65, "Wall occlusion reduces suspicion gain (occ=%.2f < clear=%.2f)" % [occluded_susp, clear_susp])

	# 4. VirtualMouse detached drag, 6.0s expiration, and redirect_to_sound
	var vm := chef.get_debug_minimap_data().get("virtual_mouse") as VirtualMouse
	_assert(vm != null, "VirtualMouse exists")
	vm.detach_from_real_mouse(Vector3(4.0, 0.05, -4.0), Vector3(3.0, 0.0, 0.0), false)
	var v0 := vm.simulated_velocity.length()
	vm.step_simulation(0.5, chef.get_world_3d())
	var v1 := vm.simulated_velocity.length()
	_assert(v1 < v0 and v1 > 0.0, "VirtualMouse decelerates with detached_velocity_drag (v0=%.2f -> v1=%.2f)" % [v0, v1])
	vm.elapsed_detached_time = 6.0
	_assert(vm.is_expired(), "VirtualMouse expires after 6.0s")
	vm.step_simulation(0.1, chef.get_world_3d())
	_assert(vm.simulated_velocity == Vector3.ZERO, "Expired VirtualMouse zeroes simulated_velocity")
	vm.redirect_to_sound(Vector3(2.0, 0.05, -2.0), false)
	_assert(not vm.is_synced_to_real and vm.simulated_velocity == Vector3.ZERO, "redirect_to_sound places VirtualMouse with zero velocity")

	# 5. ChefController reaction delay on distant patrol footsteps & no SEARCH->CHASE from distant footsteps
	suspicion.reset_all()
	chef.transition_to(ChefController.AIState.PATROL)
	chef.global_position = Vector3(6.0, 0.05, -7.0)
	chef._on_sound_heard(Vector3(6.0, 0.05, -1.0), 2.5, "mouse_sprint")
	_assert(chef.current_state == ChefController.AIState.PATROL and chef._has_pending_sound, "Distant patrol sound queues sound_reaction_delay before moving")
	chef.transition_to(ChefController.AIState.SEARCH)
	chef._on_sound_heard(Vector3(6.0, 0.05, -1.0), 2.5, "mouse_sprint")
	_assert(chef.current_state == ChefController.AIState.SEARCH, "Distant footsteps during SEARCH do NOT escalate to CHASE")

	_finish()


func _finish() -> void:
	print("=== Sound Localization Test Summary: %d PASSED, %d FAILED ===" % [_passes, _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
	else:
		quit(0)
