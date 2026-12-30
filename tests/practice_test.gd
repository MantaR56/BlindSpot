extends SceneTree
var game = preload("res://src/main.tscn").instantiate()
var failures := 0

func _initialize() -> void: call_deferred("test")

func expect(ok:bool,label:String) -> void:
	if not ok:
		printerr("FAIL: ",label)
		failures += 1

func test() -> void:
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	expect(game.audio.hall.stream.loop and game.audio.hall.stream.get_length()>10,"room loop")
	for clip in game.audio.effects.values(): expect(clip.stream.get_length()>.1,"cue")
	game.front.activate(0)
	expect(game.front.page=="training","role selector")
	game.front.activate(1)
	await physics_frame
	await physics_frame
	expect(game.duel.phase=="practice" and not game.duel.listener.is_listening() and game.practice and game.scope,"offline")
	expect(game.scope.numbers.size()==game.people.size() and game.scope.numbers.has(game.people.size()),"guest labels")
	game.pause_game(true)
	game._physics_process(.5)
	expect(game.run.elapsed==0 and game.duel.time_left==900,"pause stops both clocks")
	game.pause_game(false)
	game.duel.accuse(0)
	expect(not game.end_screen(),"warmup blocks accusation")
	game.duel.local_tick(10)
	game.duel.call_guest(1)
	game._physics_process(.3)
	expect(game.duel.interview==1 and game.run.elapsed==0 and game.duel.time_left==900,"interview freezes simulation")
	game.duel.ask(7)
	game.duel.ask(8)
	game._physics_process(3.95)
	expect(game.duel.question==7 and game.duel.reply==-1 and game.duel.history.is_empty(),"no overlap or early answer")
	game._physics_process(.1)
	expect(game.duel.reply in [0,1] and game.duel.history==[[7,game.duel.reply]],"NPC publishes on deadline")
	game.duel.release_guest()
	game.duel.call_guest(0)
	expect(game.duel.question==-1 and game.duel.history.is_empty(),"clear transcript for bot spy")
	game.duel.ask(8)
	game._physics_process(3.95)
	expect(game.duel.reply==-1,"bot spy waits same time")
	game._physics_process(.1)
	expect(game.duel.reply in [0,1] and game.duel.history.size()==1,"bot spy answers automatically")
	expect(game.run.elapsed==0 and game.duel.time_left==900,"answers consume only interview time")
	game.duel.release_guest()
	for a in game.people: a.position = Vector3(10,0,4)
	game.player.position = Vector3(-2,0,-4)
	game.camera.look_at(game.player.position+Vector3.UP)
	game.scope.tick(game,.01,false)
	for i in 9: game.scope.tick(game,.1,true)
	game.camera_tick(.01)
	expect(game.end_screen() and game.duel.winner=="sniper" and game.paused,"hold identifies spy")
	game.hud.activate(0)
	expect(game.practice!=null and game.scope.marks.is_empty() and not game.paused,"restart same role")
	game.duel.local_tick(10)
	game.duel.accuse(1)
	expect(game.duel.attempts_left==1 and game.duel.time_left==960,"miss")
	game.duel.accuse(2)
	game.camera_tick(.01)
	expect(game.end_screen() and game.duel.winner=="spy","out of attempts")
	game.restart()
	game.duel.local_tick(10)
	game.duel.time_left=.01
	game._physics_process(.02)
	expect(game.end_screen() and game.duel.winner=="sniper","timeout")
	game.home()
	game.seed_value = 121
	game.start_sniper_training()
	await physics_frame
	await physics_frame
	for i in 60*900:
		game._physics_process(1./60)
		if game.end_screen(): break
	print("Bot: ",game.run.done," after ",game.run.elapsed)
	expect(game.duel.winner=="spy" and game.run.completed_chains()==5 and game.run.finished,"bot executes and escapes")
	game.review.open(game)
	expect(game.review.active and game.review.events.filter(func(item): return item[2]).size()>=10,"chain steps in review")
	game.review.seek(-5)
	expect(game.review.row()==0,"rewind")
	game.review.playing=true
	game.review.tick(1.0)
	expect(game.review.row()>0 and game.review.cursor<=2.1,"playback")
	game.review.seek(99999)
	expect(game.review.row()==game.review.frames.size()-1,"end of replay")
	game.home()
	game.start_training()
	expect(not game.scope and not game.practice and game.duel.phase=="idle" and game.house.cut_sides==0,"restore spy")
	print("Sniper practice: failures=",failures)
	quit(1 if failures else 0)
