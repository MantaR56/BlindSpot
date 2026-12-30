extends SceneTree
# Integration: use actual menu actions, two live scenes and independent TCP endpoints.
const Game = preload("res://main.tscn")
var spy = Game.instantiate()
var sniper = Game.instantiate()
var failures := 0

func _initialize() -> void:
	call_deferred("test")

func expect(ok:bool,what:String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ",what)

func tick(count:=8) -> void:
	for i in count:
		spy._process(.03)
		sniper._process(.03)
		await process_frame

func test() -> void:
	root.add_child(spy)
	spy.set_process(false)
	spy.set_physics_process(false)
	await physics_frame
	expect(spy.front.visible and not spy.hud.visible,"starts at main menu")
	spy.front.activate(4)
	expect(spy.front.page=="settings","settings open")
	spy.front.back()
	spy.front.activate(0)
	expect(spy.front.page=="training","training roles")
	spy.front.activate(0)
	expect(spy.screen=="training" and spy.hud.visible,"launch training")
	for i in 3:
		var pos:Vector2 = spy.SOCIAL[i][0]+Vector2(0,-1.7)
		spy.player.position = Vector3(pos.x,0,pos.y)
		spy.advance(.02,Vector2.ZERO,false)
		expect(spy.social==i and spy.station==(4 if i==2 else -1),"new wing interaction")
		spy.mimic()
		expect(spy.cover_time>0 and spy.run.active<0,"cover only")
		spy.cover_time=0
	spy.pause_game(true)
	spy.hud.activate(spy.hud.choices().size()-1)
	expect(spy.front.visible and spy.front.page=="home","pause -> home")
	spy.front.activate(3)
	expect(spy.front.page=="watch","watch form")
	spy.front.back()
	spy.front.activate(1)
	expect(spy.front.page=="lobby" and spy.duel.is_host,"host lobby")
	# Separate clients must not raycast against the other copy of the estate.
	var client := SubViewport.new()
	client.size = Vector2i(1280,720)
	client.own_world_3d = true
	root.add_child(client)
	client.add_child(sniper)
	sniper.set_process(false)
	sniper.set_physics_process(false)
	sniper.front.activate(2)
	sniper.front.address.text = "127.0.0.1"
	sniper.front.activate(0)
	await tick()
	expect(spy.duel.connected and sniper.duel.connected,"connected")
	spy.front.activate(0)
	await tick()
	sniper.front.activate(4)
	await tick()
	expect(not spy.duel.host_ready and not sniper.duel.config.spectators,"reset after guest change")
	spy.front.activate(0)
	sniper.front.activate(0)
	await tick(12)
	expect(spy.in_match() and sniper.in_match() and sniper.viewer!=null,"match running")
	if not sniper.viewer: quit(1); return
	expect(spy.player!=null and sniper.player==null and not spy.stream.listener.is_listening(),"roles and closed audience")
	expect(spy.people.size()==sniper.people.size() and sniper.duel.spy_index==-1,"private role")
	expect(spy.duel.warmup>0 and sniper.duel.warmup>0,"shared preview")
	spy.duel.local_tick(10)
	await tick()
	sniper.duel.call_guest(1)
	await tick()
	expect(spy.duel.interview==1 and sniper.duel.interview==1,"shared interview")
	sniper.duel.release_guest()
	await tick()
	var started:float = spy.run.elapsed
	spy.pause_game(true)
	spy._physics_process(.1)
	expect(spy.run.elapsed>started,"host menu does not stop world")
	spy.pause_game(false)
	# Put the spy in direct line of sight to test targeting and actual hold-to-accuse.
	spy.player.position = Vector3(0,0,-1.62)
	for guest in spy.people:
		if guest!=spy.player: guest.position = Vector3(10,0,2)
	await tick()
	sniper.scope.recenter(sniper)
	sniper.camera.look_at(spy.player.position+Vector3.UP*1.1)
	var index:int = spy.stream.order.find(0)
	expect(sniper.scope.pick(sniper)==index,"reticle target")
	sniper.review.open(sniper)
	expect(not sniper.review.active,"no live review")
	expect(spy.duel.aim.is_finite(),"spy receives sight position")
	spy.review.note(0,"Забрать досье")
	expect(sniper.review.notes.is_empty(),"private tasks until results")
	sniper.review.note(index,"Под наблюдением")
	sniper.scope.tick(sniper,.01,false)
	for i in 10: sniper.scope.tick(sniper,.1,true)
	await tick()
	expect(spy.duel.winner=="sniper" and sniper.duel.winner=="sniper" and sniper.paused,"win and result screen")
	if not spy.end_screen(): quit(1); return
	sniper.review.open(sniper)
	expect(sniper.review.active and sniper.review.spy==index,"review uses revealed guest")
	expect(sniper.review.events.any(func(item): return item[1]=="Под наблюдением"),"personal marks")
	expect(sniper.review.events.any(func(item): return item[1]=="Забрать досье"),"shared task")
	expect(spy.review.notes.any(func(item): return item[1]==0 and item[2]=="Под наблюдением"),"public id maps to local spy")
	sniper.review.active = false
	sniper.hud.activate(0)
	await tick()
	expect(sniper.review.frames.is_empty(),"review cleared")
	expect(spy.front.page=="lobby" and sniper.front.page=="lobby" and spy.front.visible,"both return to lobby")
	spy.front.activate(4)
	await tick()
	spy.front.activate(0)
	sniper.front.activate(0)
	await tick(12)
	expect(spy.duel.round_id==2 and spy.stream.listener.is_listening(),"second round allows spectators")
	# Names reflect the first round. Now the original host watches the guest.
	expect(spy.viewer!=null and spy.player==null and sniper.player!=null,"swapped player scenes")
	if not sniper.player: quit(1); return
	expect(spy.duel.spy_index==-1 and not sniper.stream.listener.is_listening(),"host sees public snapshots only")
	var audience = preload("res://audience.gd").new()
	audience.join("127.0.0.1")
	var packet := PackedByteArray()
	for i in 20:
		await tick(1)
		packet = audience.poll(.03)
		if not packet.is_empty(): break
	expect(packet==sniper.stream.snapshot(sniper),"spectator receives guest public frame via host")
	audience.close()
	expect(sniper.duel.aim.is_finite(),"aim after swap")
	spy.review.note(-1,"Сброс всех меток")
	sniper.review.note(0,"Заметить сигнал")
	sniper.duel.local_tick(10)
	sniper.run.final_left = .45
	await tick()
	expect(spy.duel.final_phase,"last seconds shown")
	sniper.advance(.5,Vector2.ZERO,false)
	await tick()
	expect(sniper.duel.winner=="spy" and spy.end_screen(),"cover win")
	expect(spy.duel.wins==[0,2] and sniper.duel.wins==spy.duel.wins,"series synchronized")
	expect(spy.review.notes.any(func(item): return item[2]=="Заметить сигнал"),"guest tasks received")
	expect(sniper.review.notes.any(func(item): return item[2]=="Сброс всех меток"),"host marks received")
	spy.hud.activate(1)
	await tick()
	expect(spy.front.page=="home" and sniper.end_screen() and sniper.duel.winner=="spy","retain result when peer leaves")
	expect(sniper.hud.choices().size()==1,"no rematch without opponent")
	sniper.hud.activate(0)
	expect(sniper.front.visible and sniper.front.page=="home","leave session")
	print("Scene navigation + LAN: failures=",failures)
	quit(1 if failures>0 else 0)
