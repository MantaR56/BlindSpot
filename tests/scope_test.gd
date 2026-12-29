extends SceneTree
# Exercise the real map, collision layers and animated guest bodies.
var game = preload("res://main.tscn").instantiate()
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
	s.setup(game)
	var start:Vector3 = cam.position
	var direction:Vector3 = cam.basis.z
	for step in 512:
		var old:Vector3 = cam.position
		var forward:Vector3 = cam.basis.z
		s.move(game,s.SIDE/128,0)
		expect(cam.position.distance_to(old)<.26 and forward.dot(cam.basis.z)>.997,"continuous track")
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
	s.track = 0
	s.recenter(game)
	actor.position = Vector3(-2,0,-4)
	actor.action = "idle"
	cam.look_at(actor.position+Vector3.UP)
	click(MOUSE_BUTTON_LEFT)
	s.outlines.sync(game,s.marks,0)
	expect(s.marks.has(0) and s.outlines.overlay.visible,"visible guest marked")
	s.tick(game,.01,false)
	s.tick(game,.4,true)
	expect(s.accusing==0,"accusation started")
	s.move(game,s.SIDE-8,0)
	cam.look_at(actor.position+Vector3.UP)
	s.tick(game,.5,true)
	expect(s.aim==-1 and s.accusing==-1 and s.elapsed==0,"wall cancels accusation")
	click(MOUSE_BUTTON_LEFT)
	expect(s.marks.has(0),"tracked behind wall")
	s.marks.clear()
	click(MOUSE_BUTTON_LEFT)
	expect(s.marks.is_empty(),"no new mark through wall")
	click(MOUSE_BUTTON_RIGHT)
	for i in 12: s.update(game,.05)
	expect(cam.fov<26 and not s.outlines.overlay.visible,"optical zoom and empty mask")
	s.close(game)
	expect(cam.cull_mask==layers and game.house.facade_exclude.is_empty(),"restore facade")
	game.scope = null
	print("Perimeter, stations, optics and marks: failures=",failures)
	quit(int(failures>0))
