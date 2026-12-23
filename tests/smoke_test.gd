extends SceneTree
## Plays the real game scene on a range of screen shapes.
##
##     godot --headless --path . --script res://tests/smoke_test.gd
##
## Options go after "--":
##     --screen=NAME  only test one of SCREENS, so several can run at once
##     --shots=DIR    save screenshots as well (leave out --headless)

const SCREENS := {
	"iphone_se": Vector2i(750, 1334),
	"iphone_16": Vector2i(1179, 2556),
	"iphone_pro_max": Vector2i(1320, 2868),
	"tall_android": Vector2i(1080, 2640),
	"small_android": Vector2i(480, 800),
	"ipad": Vector2i(1620, 2160),
}

var _failures := 0
var _shots := ""
var _only := ""


func _initialize() -> void:
	Input.emulate_touch_from_mouse = true # Shows the touch buttons on a desktop.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
		elif arg.begins_with("--screen="):
			_only = arg.trim_prefix("--screen=")
	_run()


func _run() -> void:
	await process_frame # The window is not ready to be resized until now.
	for screen: String in SCREENS:
		if _only in ["", screen]:
			var size: Vector2i = SCREENS[screen]
			if _shots: # Phones are taller than a desktop, so use the same shape at 2x.
				var pixel_size := mini(size.x / 180, size.y / 320)
				size = Vector2i((Vector2(size) / pixel_size).ceil()) * 2
			await _test_screen(screen, size)
	_test_handling()
	await create_timer(0.2).timeout
	print("FAILED: %d" % _failures if _failures else "All checks passed")
	quit(1 if _failures else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", what)


func _test_screen(screen: String, size: Vector2i) -> void:
	root.size = size
	for i in 30: # A real window manager takes a moment.
		await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_check(root.size == size, "%s: window is %s" % [screen, root.size])
	var view := root.get_visible_rect().size
	print("%s: %s shows %s art pixels" % [screen, size, view])
	_check(view.x >= 180 and view.y >= 320, screen + ": whole road is visible")
	_check(absf(view.aspect() / Vector2(size).aspect() - 1.0) < 0.01, screen + ": pixels are square")

	var dog: Dog = main.get_node("World/Dog")
	var hud: HUD = main.get_node("HUD")
	_check(dog.position.y + Dog.HALF_LENGTH <= hud.controls_top(), screen + ": buttons do not cover the car")
	var help: Control = hud.get_node("SafeArea/HelpPanel")
	hud._help_button.button_pressed = true
	await process_frame
	await _shot(screen + "_help")
	_check(help.get_global_rect().end.y <= view.y, screen + ": help fits")
	hud._help_button.button_pressed = false
	await _shot(screen + "_menu")
	_check(main.scroll_speed == main.START_SPEED, screen + ": speed does not creep up in the menu")

	hud._start()
	for button: TouchScreenButton in [hud._touch_left, hud._touch_right]:
		var before := dog.position.x
		_touch(button, true)
		for i in 12:
			await process_frame
		_check((dog.position.x - before) * (-1 if button == hud._touch_left else 1) > 0,
				"%s: %s steers the car" % [screen, button.name])
		_check(dog._arms.frame != 2, "%s: %s moves the paws" % [screen, button.name])
		if button == hud._touch_right:
			await _shot(screen + "_touch")
		_touch(button, false)
		await process_frame
		dog.start()

	var tread: int = dog._wheels[0].frame
	await create_timer(0.03).timeout
	_check(dog._wheels[0].frame != tread, screen + ": wheels turn")

	# Steer perfectly through some hedges, four times faster than real time.
	Engine.time_scale = 4.0
	hud._start()
	while main.playing and main.score < 5:
		var next: Hedge = null
		for hedge: Hedge in main._hedges:
			if hedge.position.y < dog.position.y + 50 and (not next or hedge.position.y > next.position.y):
				next = hedge
		dog.velocity_x = 0.0
		dog.position.x = move_toward(dog.position.x, next.position.x, 6.0)
		if main.score == 2 and _shots:
			await _shot(screen + "_play")
		await process_frame
	_check(main.score == 5, "%s: scored %d of 5" % [screen, main.score])
	await _test_puddles(screen, main, dog)

	# Then stop steering properly and make sure it ends.
	var frames := 0
	while main.playing and frames < 100000:
		dog.position.x = 70.0
		frames += 1
		await process_frame
	_check(not main.playing, screen + ": hitting a hedge ends the game")
	await create_timer(2.5).timeout
	_check(hud._start_button.visible, screen + ": can play again")
	hud._start()
	_check(main.playing and main.score == 0 and main.scroll_speed == main.START_SPEED, screen + ": restarts cleanly")
	await process_frame
	await process_frame
	_check(main.playing, screen + ": does not crash straight after restarting")
	Engine.time_scale = 1.0
	main.free()


func _test_puddles(screen: String, main: Node, dog: Dog) -> void:
	var puddle: Puddle = main.get_node("World/Puddle")
	main.score = main.PUDDLES_AFTER - 1
	for i in 100:
		main._maybe_place_puddle(-200.0)
	_check(not puddle.visible, screen + ": no puddles before hedge 20")
	main.score = main.PUDDLES_AFTER
	for i in 100:
		main._maybe_place_puddle(-200.0)
	_check(puddle.visible, screen + ": puddles after hedge 20")

	# Drive over it, with the hedges out of the way.
	for hedge: Hedge in main._hedges:
		hedge.position.y -= 5000.0
	puddle.position.y = dog.position.y - 60.0
	dog.start()
	dog.position.x = puddle.position.x
	var fastest := 0.0
	for i in 200:
		await process_frame
		fastest = maxf(fastest, absf(dog.velocity_x))
		if dog._skid_left > 0.0 and fastest > 0.0:
			break
	_check(fastest >= Dog.SKID_NUDGE_MIN and fastest <= Dog.SKID_NUDGE_MAX + 1.0,
			"%s: puddle nudges the car a little (%.1f)" % [screen, fastest])
	await create_timer(0.15).timeout
	await _shot(screen + "_puddle")
	await create_timer(Dog.SKID_SECONDS + 0.2).timeout
	_check(dog._grip == 1.0, screen + ": steering recovers after a puddle")
	_check(main.playing, screen + ": puddles are not deadly")
	for hedge: Hedge in main._hedges:
		hedge.position.y += 5000.0


func _touch(button: TouchScreenButton, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = pressed
	event.position = root.get_final_transform() * (button.position + Vector2.ONE * HUD.TOUCH_BUTTON_SIZE / 2)
	Input.parse_input_event(event)


## The car must handle as it did in version 1.0 at 60 fps, whatever the frame rate.
func _test_handling() -> void:
	# [seconds, direction]: tap right, let it run away, catch it, let go again.
	var inputs := [[0.1, 1.0], [0.35, 0.0], [0.15, -1.0], [0.3, 0.0]]
	var original := _original_handling(inputs)
	for fps in [60, 120]:
		var dog: Dog = load("res://scenes/dog.tscn").instantiate()
		root.add_child(dog)
		var path: Array[float] = []
		for step: Array in inputs:
			for i in roundi(step[0] * fps):
				dog.steer(step[1], 1.0 / fps)
			path.append(dog.position.x)
		dog.free()
		print("x at %d fps: %s, originally: %s" % [fps, path, original])
		for i in path.size():
			_check(absf(path[i] - original[i]) < 3.0, "handling has changed at %d fps" % fps)


## The version 1.0 code, which worked in units half the size of an art pixel.
func _original_handling(inputs: Array) -> Array[float]:
	var path: Array[float] = []
	var x := 0.0
	var velocity := 0.0
	var direction := 0.0
	for step: Array in inputs:
		for i in roundi(step[0] * 60):
			if step[1]:
				direction = step[1]
				velocity += step[1] * 30.0
			x += velocity / 60.0
			velocity += direction * 300.0 / 60.0
		path.append(x / 2.0)
	return path


func _shot(shot_name: String) -> void:
	if not _shots:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(image.get_width() * 3, image.get_height() * 3, Image.INTERPOLATE_NEAREST)
	image.save_png(_shots.path_join(shot_name + ".png"))
