extends SceneTree
var game = preload("res://src/main.tscn").instantiate()
var failures := 0

func expect(ok:bool,what:String):
	if not ok:
		printerr("FAIL: ",what)
		failures += 1

func _initialize():
	call_deferred("test")

func test():
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.start_training()
	game.duel.local_tick(10)
	await physics_frame
	var w = game.witnesses
	expect(w.team.size()==2 and w.outlines.selected.size()==2,"staff outlined")
	var a = game.people[8]
	game.people[2].position = Vector3(12,0,12)
	a.position = Vector3(5,0,-6)
	game.player.position = Vector3(7,0,-6)
	a.body.rotation.y = -PI/2
	expect(not w.sees(game),"wall blocks witness")
	game.player.position = Vector3(7,0,0)
	a.position.z = 0
	expect(w.sees(game),"in view")
	a.body.rotation.y = PI/2
	expect(not w.sees(game),"facing away")
	a.position = Vector3(0,0,1.5)
	a.body.rotation.y = 0
	game.player.position = Vector3(0,0,-1.5)
	game.advance(.1,Vector2.ZERO,true)
	expect(game.duel.report_id==-1,"partial step not reported")
	game.advance(2.4,Vector2.ZERO,true)
	expect(game.run.done[0] and game.duel.report_id==0,"witness on completion")
	w.tick(game,3.01,false)
	expect(game.duel.report_id==-1,"report clears")
	game.run.stress.level = 90
	game.advance(.016,Vector2.ZERO,false)
	expect(game.player.action=="cough" and game.run.failures==0,"stress cough without mission penalty")
	game.start_operative_training()
	expect(game.witnesses.team.is_empty() and game.house.cameras.visible,"operative cameras only")
	game.start_sniper_training()
	expect(not game.house.cameras.visible and game.witnesses.team.size()==2,"sniper reset")
	game.home()
	game.duel.config.staff = 0
	game.screen = "training"
	game.reset_world(8)
	expect(game.witnesses.team.is_empty(),"disabled")
	game.duel.config.staff = 3
	game.reset_world(8)
	expect(game.witnesses.team.size()==3,"three on patrol")
	game.queue_free()
	await process_frame
	print("Witnesses: failures=",failures)
	quit(int(failures>0))
