extends SceneTree

var failures := 0

func _initialize():
	call_deferred("test")

func expect(ok:bool, label:String):
	if not ok:
		printerr("FAIL: ",label)
		failures += 1

func test():
	var game := preload("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.front.activate(0)
	game.front.activate(4)
	game.front.activate(1)
	await physics_frame
	var roof = game.house
	expect(roof.terrace and game.scope!=null,"sniper on roof")
	var origin := Vector2(0,4)
	var bot = preload("res://src/spy_bot.gd")
	for group in bot.APPROACHES + [roof.extra_approaches]:
		for point in group:
			expect(not roof.route(origin,point,false).is_empty(),"objective %s"%point)
	for seat in roof.seats:
		expect(not roof.route(origin,seat.p,false).is_empty(),"seat %s"%seat.p)
	expect(roof.clear_segment(Vector2(-4,-2.35),Vector2(-8,-2.35),false),"open shortcut")
	expect(not roof.route(origin,Vector2(9,-7),false).is_empty(),"archive accessible")
	expect(roof.route(origin,Vector2(9,-7),true).is_empty(),"archive restricted")
	game.home()
	expect(not game.house.terrace and game.house!=roof,"restore mansion")
	game.queue_free()
	await process_frame
	print("Terrace: failures=",failures)
	quit(int(failures>0))
