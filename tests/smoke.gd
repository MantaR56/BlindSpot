extends SceneTree
var game = preload("res://src/main.tscn").instantiate()
var failures := 0

func _initialize() -> void:
	call_deferred("start")

func expect(ok:bool,what:String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ",what)

func camera_input() -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.screen_relative = Vector2(220,-160)
	mouse.relative = mouse.screen_relative
	root.push_input(mouse)
	expect(game.yaw<-.6 and game.pitch>0,"mouse reaches camera")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	root.push_input(click)
	var initial:float = game.yaw
	root.push_input(mouse)
	expect(game.looking and game.yaw==initial and absf(game.orbit)>.6,"independent look")
	click.pressed = false
	root.push_input(click)
	game.camera_tick(.6)
	expect(absf(game.orbit)<.01,"return from free look")
	click.pressed = true
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	root.push_input(click)
	expect(game.zoom<4,"zoom")
	click.button_index = MOUSE_BUTTON_MIDDLE
	root.push_input(click)
	expect(game.zoom==4 and game.pitch<0 and game.orbit==0,"reset camera")
	game.yaw = 0.0
	game.pause_game(true)
	root.push_input(mouse)
	expect(game.yaw==0,"menu ignores camera motion")
	game.pause_game(false)

func interruptions() -> void:
	var test = game.Training.new()
	test.update(.2,-1,true)
	test.update(.2,-1,false)
	expect(test.failures==0,"no cough outside station")
	test.update(.2,0,true)
	test.update(.03,0,false)
	expect(test.failures==1 and test.progress==0 and test.cough_left>1,"early release")
	test.update(1.4,0,false)
	test.update(.1,0,true)
	test.update(.1,1,true)
	expect(test.failures==2 and test.active==-1,"station changed")
	test.update(2.0,1,true)
	expect(test.progress==0 and test.release_required,"no automatic retry")
	test.update(.1,1,false)
	test.update(2.5,1,true)
	test.update(.1,1,false)
	expect(test.done[1] and test.failures==2,"no cough after success")

func start() -> void:
	root.add_child(game)
	game.start_training()
	game.duel.local_tick(10)
	game.set_process(false)
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	camera_input()
	interruptions()
	var house = game.house
	var player = game.player
	expect(game.people.size()==game.population+1,"population")
	print("Spots: ",house.seats.size())
	for s in house.seats:
		var p:Vector2 = s.p
		expect(not house.route(Vector2.ZERO,p,false).is_empty(),"path to "+str(p))
		expect(house.route(Vector2.ZERO,p,true).is_empty()==(house.zone(p)=="Архив"),"access "+str(p))
	player.position = Vector3(9.5,0,-1.7)
	for i in 145: game.advance(1.0/60,Vector2.UP,false)
	expect(player.position.z > -3.5 and player.position.z < -2.95,"guest stops at archive")
	player.position = Vector3(0,0,8.35)
	game.camera_tick(.1)
	expect(game.arm < .8,"camera respects walls")
	player.position = Vector3(0,0,-1.6)
	game.set_pilot(true)
	for i in 730: game.advance(1.0/60,Vector2.ZERO,true if i<700 else false)
	expect(game.pilot<=0 and game.run.done.count(true)==0 and player.seat<0,"pilot expires without mission")
	game.set_pilot(true)
	game.advance(.016,Vector2.LEFT,false)
	expect(game.pilot==0,"pilot cancel")
	player.velocity=Vector3.ZERO
	player.position = Vector3(0,0,-1.6)
	for i in 45: game.advance(1.0/60,Vector2.ZERO,true)
	expect(game.run.progress>.7,"channel starts")
	game.advance(.016,Vector2.RIGHT,true)
	expect(game.run.progress==0,"step aborts")
	expect(player.action=="cough" and game.run.failures==1 and player.body.coughing,"visible cough")
	expect(player.body.sound.stream!=null and player.body.sound.stream.get_length()>.6,"cough clip")
	game.mimic()
	expect(game.cover_time==0,"cannot disguise a cough")
	game.pause_game(true)
	var recovery:float = game.run.cough_left
	game.advance(.2,Vector2.ZERO,false)
	expect(game.run.cough_left==recovery,"cough paused")
	game.pause_game(false)
	for i in 85: game.advance(1.0/60,Vector2.ZERO,true)
	expect(game.run.progress==0 and game.run.failures==1,"one penalty")
	game.advance(.016,Vector2.ZERO,false)
	game.mimic()
	expect(game.cover_time>0,"cover allowed after recovery")
	for i in 165: game.advance(1.0/60,Vector2.ZERO,false)
	expect(not game.run.done[0] and game.run.failures==1,"cover harmless")
	for i in 3:
		var p:Vector2 = house.tables[i]
		player.position = Vector3(p.x,0,p.y+1.29)
		player.velocity = Vector3.ZERO
		for j in 160: game.advance(1.0/60,Vector2.ZERO,true)
		expect(game.run.done[i],"task "+str(i))
	expect(game.run.final_left<0,"first steps alone cannot win")
	for id in [3,4,6,7,8,9,10]:
		if id==4:
			for press in 3:
				game.run.update(.6,id,false)
				game.run.update(.1,id,true)
		else: game.run.update(3.1,id,true)
	expect(game.run.final_left>19,"countdown")
	game.pause_game(true)
	var left:float = game.run.final_left
	game._physics_process(.3)
	expect(game.run.final_left==left,"pause")
	game.pause_game(false)
	for i in 1220: game.advance(1.0/60,Vector2.ZERO,false)
	expect(game.run.finished,"training finish")
	expect(game.run.events.filter(func(e): return e.event=="task").size()==10,"events")
	var total := 0
	var retries := 0
	var active := 0
	for a in game.people:
		if a.pid==0: continue
		total+=a.reached
		retries+=a.retries
		if a.reached>0: active+=1
		expect(absf(a.position.x)<13 and a.position.z> -9 and a.position.z<17,"inside")
		expect(not a.restricted or a.room!="Архив","private zone")
		if a.seat!=-1: expect(house.seats[a.seat].owner==a.pid,"seat owner")
	expect(active>=game.population*.75,"moving NPCs")
	print("arrivals=",total," active=",active," replans=",retries," events=",game.run.serial," failures=",failures)
	quit(1 if failures>0 else 0)
