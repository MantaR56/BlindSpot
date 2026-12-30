extends SceneTree
var game = preload("res://src/main.tscn").instantiate()
var failures := 0

func _initialize():
	call_deferred("test")

func key(code:Key):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	game._input(e)

func check(ok:bool):
	if not ok:
		failures += 1
		print_stack()

func test():
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.front.training_venue = 1
	game.start_training()
	await physics_frame
	for i in 90:
		game.duel.aim = game.player.position+Vector3.UP
		game.advance(.02,Vector2.ZERO,false)
	game.run.finished = true
	game.pause_game(true)
	key(KEY_TAB)
	check(game.review.active)
	var old = game.camera.transform
	key(KEY_V)
	key(KEY_HOME)
	key(KEY_SPACE)
	game._process(.15)
	check(game.review.spatial and game.review.cursor>.25)
	key(KEY_F)
	check(not game.review.cinema.follow)
	key(KEY_V)
	check(game.camera.transform.is_equal_approx(old))
	# Keep the user's existing save intact.
	var path := ProjectSettings.globalize_path("user://last.bsr")
	if not FileAccess.file_exists(path):
		key(KEY_F5)
		var frames = game.review.frames
		game.home()
		game.load_replay()
		check(game.house.terrace)
		check(game.review.loaded and game.review.frames==frames and game.review.aims[0].is_finite())
		await process_frame
		key(KEY_V)
		game._process(.05)
		await process_frame
		key(KEY_ESCAPE)
		check(game.front.visible)
		DirAccess.remove_absolute(path)
	print("3D replay + archive: failures=",failures)
	quit(1 if failures else 0)
