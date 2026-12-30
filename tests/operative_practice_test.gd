extends SceneTree
var game = preload("res://src/main.tscn").instantiate()
var failures := 0

func _initialize(): call_deferred("test")

func expect(ok:bool,label:String):
	if not ok:
		printerr("FAIL: ",label)
		failures += 1

func press(key:int):
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = key
	game._input(e)
	game.camera_tick(.02)

func test():
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await physics_frame
	game.front.activate(0)
	game.front.activate(2)
	await physics_frame
	var d = game.duel
	expect(d.phase=="practice" and d.config.mode==1 and not d.listener.is_listening(),"offline role")
	var officer = game.people[d.agent_index]
	var initial:Vector3 = officer.position
	d.agent_motion = Vector2.UP
	for i in 12: game._physics_process(.02)
	expect(officer.position.z<initial.z and d.time_left==900,"move during preview")
	game.camera_tick(.02)
	d.local_tick(10)
	press(KEY_T)
	for i in 6:
		press(KEY_1+i)
		expect(game.camera.position==game.scope.tablet.MOUNTS[i],"camera")
	var frozen:Vector3 = officer.position
	for i in 20: game._physics_process(.02)
	expect(game.scope.tablet.opened and officer.position==frozen and officer.action=="tablet","tablet stops officer")
	game.player.position = officer.position+Vector3.FORWARD
	d.call_guest(0)
	d.accuse(0)
	expect(d.interview<0 and not game.end_screen(),"no action from tablet")
	press(KEY_ESCAPE)
	press(KEY_G)
	press(KEY_1)
	expect(d.security.guard_room==0,"guard post")
	game.player.position = officer.position+Vector3.FORWARD*5
	d.order(0,0)
	d.call_guest(0)
	d.accuse(0)
	expect(d.security.docs_left==3 and d.interview<0 and not game.end_screen(),"range check")
	game.player.position = officer.position+Vector3.FORWARD
	d.order(0,0)
	expect(d.security.stopped(0),"nearby documents")
	d.call_guest(0)
	d.ask(0)
	game._physics_process(4.1)
	expect(d.interview==0 and d.reply>=0,"question answered")
	d.end_questions()
	d.accuse_guest()
	expect(d.winner=="sniper","correct decision")
	game.restart()
	expect(d.config.mode==1 and d.security.docs_left==3 and d.warmup>0 and not game.scope.tablet.opened,"restart")
	game.set_pilot(false)
	game.practice.jobs.erase(0)
	game.practice.job = 0
	game.practice.stalled = 4
	game.practice.best = 0
	game.practice.path = PackedVector2Array([Vector2(1,1)])
	game.practice.walk(game,.02)
	expect(game.practice.job==-1 and game.practice.jobs.has(0) and game.pilot>0,"retry blocked approach after blending in")
	game.home()
	game.front.activate(0)
	game.front.activate(5)
	expect(game.front.page=="home","back button")
	print("On-foot practice: failures=",failures)
	quit(failures)
