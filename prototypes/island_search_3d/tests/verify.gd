extends SceneTree
const RunState = preload("res://scripts/run_state.gd")
var failures := 0
func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var state := RunState.new()
	check(not state.pickup("shed_box"), "Unsearched pickup rejected")
	check(not state.search("invalid"), "Unknown search ID rejected")
	for id in RunState.SPOT_IDS:
		check(state.search(id), "Search succeeds")
		check(not state.search(id), "Repeat search rejected")
		check(state.pickup(id), "Pickup succeeds")
		check(not state.pickup(id), "Duplicate pickup rejected")
	check(state.bag.size() == 6, "Capacity reached without loss")
	check(not state.complete(), "Carrying is not completion")
	check(state.unload() == 6, "Unload transfers all six")
	check(state.unload() == 0, "Repeated unloading grants nothing")
	var full := RunState.new()
	full.search("shed_box")
	for i in 6: full.bag.append("fixture_%d" % i)
	check(not full.pickup("shed_box"), "Full bag refuses without consuming spot")
	check(not full.collected.has("shed_box"), "Full bag leaves item available")
	full.unload()
	check(full.pickup("shed_box"), "Item remains collectible after unloading")
	check(state.complete(), "Delivery completes run")
	check(state.result().items.size() == 6, "Result has six item IDs")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	game.set_physics_process(false)
	game.player.position = Vector3(4, 0, 0.5)
	game.player.rotation.y = 0
	await physics_frame
	check(game._reachable(Vector3(4, 0, -1)), "Nearby facing point reachable")
	game.player.rotation.y = PI
	check(not game._reachable(Vector3(4, 0, -1)), "Facing away prevents interaction")
	game.player.position = Vector3(4, 0, 5)
	check(not game._reachable(Vector3(4, 0, -1)), "Distant point blocked")
	game.player.position = Vector3(5, 0, -3.7)
	game.player.rotation.y = PI
	await physics_frame
	check(not game._reachable(Vector3(5, 0, -2.4)), "Warehouse wall blocks interaction")
	# Drive into the warehouse wall using actual physics, not only ray tests.
	game.player.position = Vector3(5, 0.1, -4)
	for frame in 45:
		game.player.velocity = Vector3(0, -2, 3)
		game.player.move_and_slide()
		await physics_frame
	check(game.player.position.z < -3.3, "Character collision stops at wall")
	# Exercise scene actions for the entire six-point run.
	for spot in game.spots:
		game.player.position = spot.position + Vector3(0, 0.05, 1.4)
		game.player.rotation.y = 0
		game.heading = 0
		game.pitch = -0.5
		game._update_camera()
		await physics_frame
		game._interact()
		await physics_frame
		game._interact()
	check(game.run_state.bag.size() == 6, "Scene actions collect all six")
	game.player.position = game.cart_position + Vector3(0, 0.05, 1.5)
	game.heading = 0
	game.pitch = -0.5
	game._update_camera()
	await physics_frame
	game._interact()
	check(game.run_state.complete(), "Scene unload completes run")
	check(game.result_panel.visible, "Completion UI is shown")
	game.result_panel.hide()
	game.run_state = RunState.new()
	game._update_status()
	game.player.position = Vector3(-3.3, 0.1, 3)
	game.player.rotation.y = 0
	game._update_camera()
	game._update_target()
	game.hint.text = "靠近金色標記搜尋，帶回推車卸貨"
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.pressed = true
	touch.position = Vector2(100, game.controls.size.y - 110)
	game.controls._input(touch)
	var look := InputEventScreenTouch.new()
	look.index = 4
	look.pressed = true
	look.position = Vector2(game.controls.size.x * 0.7, 200)
	game.controls._input(look)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = touch.position + Vector2(50, 0)
	game.controls._input(drag)
	drag.index = 4
	drag.relative = Vector2(40, 0)
	game.controls._input(drag)
	check(game.controls.move_vector.x > 0.5 and game.controls.orbit_delta < 0, "Two fingers move and orbit independently")
	look.pressed = false
	game.controls._input(look)
	check(game.controls.move_vector.x > 0.5, "Lifting camera finger preserves movement")
	touch.pressed = false
	game.controls._input(touch)
	check(game.controls.move_vector == Vector2.ZERO, "Lifting joystick finger stops movement")
	game.controls.move_vector = Vector2.ONE
	game.controls.reset()
	check(game.controls.move_vector == Vector2.ZERO, "Focus reset clears joystick")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		root.get_texture().get_image().save_png("res://build/preview.png")
		for angle in [0.0, PI / 2, PI, PI * 1.5]:
			game.heading = angle
			game._update_camera()
			check(is_equal_approx(game.camera.size, 15.0), "Orbit preserves orthographic scale")
			await process_frame
			await process_frame
			root.get_texture().get_image().save_png("res://build/orbit-%d.png" % int(rad_to_deg(angle)))
	print("SEARCH_TESTS failures=", failures)
	game.queue_free()
	await process_frame
	quit(failures)
