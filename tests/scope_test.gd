extends SceneTree
# Exercise the real map, collision layers and animated guest bodies.
var game = preload("res://src/main.tscn").instantiate()
var failures := 0

func _initialize() -> void:
	call_deferred("test")

func expect(condition:bool,label:String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL ",label)

func click(button:MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = button
	game.scope.handle(game,event)

func key(k:Key,on:bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.keycode = k
	event.pressed = on
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func test() -> void:
	root.add_child(game)
	game.start_training()
	game.set_process(false)
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	game.scope = game.Scope.new()
	var s = game.scope
	var cam = game.camera
	var layers:int = cam.cull_mask
	game.controls.keys = game.controls.DEFAULTS.duplicate()
	s.setup(game)
	var laser = preload("res://src/aim.gd")
	var beam = laser.projected(cam,game.hud.size,cam.to_global(Vector3(-20,0,-1)),cam.to_global(Vector3(20,0,-1)))
	expect(beam.size()==2 and beam[0].x<1 and beam[1].x>game.hud.size.x-1,"laser clips to viewport preserving direction")
	expect(laser.projected(cam,game.hud.size,cam.to_global(Vector3(0,0,1)),cam.to_global(Vector3(1,0,2))).is_empty(),"beam behind camera")
	var start:Vector3 = cam.position
	var direction:Vector3 = cam.basis.z
	for step in 512:
		var old:Vector3 = cam.position
		var forward:Vector3 = cam.basis.z
		s.move(game,s.SIDE/128,0)
		expect(cam.position.distance_to(old)<.26 and forward.dot(cam.basis.z)>.99965,"continuous track")
	expect(cam.position.distance_to(start)<.001 and direction.dot(cam.basis.z)>.999,"full lap")
	for a in game.people: a.position = Vector3(12,0,-8)
	var actor = game.people[0]
	var points := [
		[3.,Vector3(-1,1.3,-1.7)], [s.SIDE-8,Vector3(-10,1.3,-4)],
		[3*s.SIDE,Vector3(10,1.3,4)], [2*s.SIDE,Vector3(0,1.3,15.77)],
		[2*s.SIDE+9.5,Vector3(9.5,1.3,14.2)],
		[2*s.SIDE-10,Vector3(-10.64,.85,14.32)], [2*s.SIDE-8,Vector3(-8.36,.85,14.32)]
	]
	for item in points:
		s.track = item[0]
		s.recenter(game)
		var target:Vector3 = item[1]
		actor.position = Vector3(target.x,0,target.z)
		actor.action = "sit" if target.y<1 else "idle"
		cam.look_at(target)
		expect(s.pick(game)==0,"visible station "+str(target))
	# Place the guest just outside the original radius. Only a mark can snap.
	s.track = 3
	s.recenter(game)
	actor.position = Vector3(-1,0,-1.7)
	actor.action = "idle"
	cam.look_at(actor.position+Vector3.UP)
	actor.position += cam.global_basis.x*.24
	expect(s.pick(game)==-1 and s.pick(game,true)==0,"near miss for distant guest")
	click(MOUSE_BUTTON_LEFT)
	expect(s.marks.has(0),"near miss can mark")
	click(MOUSE_BUTTON_RIGHT)
	expect(s.cleared.has(0),"near miss can lowlight")
	s.marks.clear()
	s.cleared.clear()
	s.journal.entries.clear()
	s.track = 0
	s.recenter(game)
	actor.position = Vector3(-2,0,-4)
	actor.action = "idle"
	cam.look_at(actor.position+Vector3.UP)
	game.duel.warmup = 10
	s.tick(game,.1,true)
	expect(s.accusing<0 and s.elapsed==0,"warm-up prevents accusation")
	game.duel.warmup = 0
	s.journal.focus = -1
	actor.action = "swap"
	s.tick(game,.20,false)
	expect(s.journal.entries.is_empty(),"quick pass is not a sighting")
	s.tick(game,.16,false)
	expect(s.journal.entries.size()==1 and s.journal.entries[0][1]==0,"sighting after steady aim")
	actor.action = "inspect"
	s.tick(game,.4,false)
	expect(s.journal.entries.size()==1 and s.journal.entries[0][3]=="Осматривает предмет","cover indistinguishable")
	s.tick(game,.3,true)
	await key(KEY_F2,true)
	expect(s.journal.opened and s.journal.filter_id==0 and s.elapsed==0,"journal filters and cancels accusation")
	await key(KEY_F2,false)
	await key(KEY_ESCAPE,true)
	await key(KEY_ESCAPE,false)
	expect(not s.journal.opened and not game.paused,"escape closes journal only")
	click(MOUSE_BUTTON_LEFT)
	s.outlines.sync(game,s.marks,0)
	expect(s.marks.has(0) and s.outlines.overlay.visible,"visible guest marked")
	click(MOUSE_BUTTON_RIGHT)
	s.suspects.sync(game,s.marks,s.cleared)
	expect(s.cleared.has(0) and s.marks.is_empty() and s.suspects.muted.has(0),"clear suspect")
	click(MOUSE_BUTTON_LEFT)
	s.suspects.sync(game,s.marks,s.cleared)
	expect(s.cleared.is_empty() and s.suspects.visible_ids==[0],"restore suspect")
	for i in 6: s.marks[i] = true
	s.suspects.sync(game,s.marks,s.cleared)
	click(MOUSE_BUTTON_WHEEL_DOWN)
	s.suspects.sync(game,s.marks,s.cleared)
	expect(s.suspects.visible_ids==[0] and not s.optics,"page without zoom")
	s.tick(game,.01,false)
	s.tick(game,.4,true)
	expect(s.accusing==0,"accusation started")
	var count:int = s.journal.entries.size()
	s.move(game,s.SIDE-8,0)
	cam.look_at(actor.position+Vector3.UP)
	s.tick(game,.5,true)
	expect(s.aim==-1 and s.accusing==-1 and s.elapsed==0,"wall cancels accusation")
	click(MOUSE_BUTTON_LEFT)
	expect(s.marks.has(0),"tracked behind wall")
	s.marks.clear()
	click(MOUSE_BUTTON_LEFT)
	expect(s.marks.is_empty(),"no new mark through wall")
	expect(s.journal.entries.size()==count,"no journal entries through walls")
	click(MOUSE_BUTTON_RIGHT)
	expect(s.cleared.is_empty(),"no lowlight through wall")
	await key(KEY_W,true)
	for i in 12: s.update(game,.05)
	await key(KEY_W,false)
	expect(cam.fov<26 and not s.outlines.overlay.visible,"optical zoom and empty mask")
	await key(KEY_S,true)
	for i in 18: s.update(game,.05)
	await key(KEY_S,false)
	expect(not s.optics and cam.fov>57 and is_equal_approx(cam.position.y,3.0),"zoom out at fixed height")
	s.close(game)
	expect(cam.cull_mask==layers and game.house.facade_exclude.is_empty(),"restore facade")
	game.scope = null
	print("Perimeter, stations, optics and marks: failures=",failures)
	quit(int(failures>0))
