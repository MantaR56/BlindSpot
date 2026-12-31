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
	var jobs = preload("res://src/port_jobs.gd")
	for mask in 8:
		game.run.configure_routes(mask)
		for i in 12:
			expect(roof.zone(jobs.POINTS[i])==game.run.rooms[i],"zone %d"%i)
			expect(roof.trace_groups.has(i+1) and roof.trace_groups.has(-i-1),"trace %d"%i)
			if i<6:
				expect(game.run.rooms[i]!=game.run.rooms[game.run.destinations[i]],"cross-zone chain")
				expect(game.run.labels[i+6]==(jobs.JOBS[i+6] if game.run.destinations[i]==i+6 else jobs.ALT[i]),"route label")
	for group in [jobs.ACCESS]:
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
