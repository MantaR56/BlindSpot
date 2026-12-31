extends SceneTree
const Game = preload("res://src/main.tscn")
const Audience = preload("res://src/audience.gd")
var failures := 0
var host = Game.instantiate()
var watcher = Game.instantiate()
var extras := []

func _initialize() -> void:
	call_deferred("start")

func expect(ok:bool,what:String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ",what)

func tick(count:int) -> void:
	for i in count:
		host.network_tick(.05)
		watcher.network_tick(.05)
		for client in extras: client.poll(.05)
		await process_frame

func start() -> void:
	for game in [host,watcher]:
		root.add_child(game)
		if game==host: game.front.training_venue = 1
		game.start_training()
		game.duel.local_tick(10)
		game.set_process(false)
		game.set_physics_process(false)
	await physics_frame
	await physics_frame
	expect(host.stream.host(host.people.size(),"127.0.0.1",0),"start on loopback")
	var port:int = host.stream.listener.get_local_port()
	host.duel.config.cough = 2
	host.player.body.cough_mode = 2
	watcher.pause_game(true)
	watcher.stream.join("127.0.0.1",port)
	await tick(5)
	if watcher.viewer==null:
		printerr("No viewer: ",watcher.stream.error)
		quit(1)
		return
	expect(not watcher.paused and watcher.player==null,"no player on viewer")
	expect(watcher.house.terrace,"spectator loads terrace")
	expect(watcher.people.size()==host.people.size(),"replicas")
	var idx:int = host.stream.order.find(0)
	for i in host.people.size():
		var a = host.people[host.stream.order[i]]
		var copy = watcher.people[i]
		expect(a.appearance==copy.appearance and a.role==copy.role,"matching costumes")
		expect(a.position.distance_to(copy.position)<.002,"matching positions")
		expect(copy.collision_layer==0,"no viewer physics")
		expect(copy.body.cough_mode==2,"same cough rule on every replica")
	var before:float = watcher.run.elapsed
	watcher.advance(1.0,Vector2.RIGHT,true)
	watcher.mimic()
	watcher.set_pilot(true)
	expect(watcher.run.elapsed==before and watcher.cover_time==0 and watcher.pilot==0,"read only")
	watcher.viewer.select(watcher,1)
	var first:int = watcher.viewer.target
	watcher.viewer.select(watcher,-1)
	expect(watcher.viewer.target==posmod(first-1,host.people.size()),"cycle")
	watcher.camera_tick(.1)
	watcher.viewer.select(watcher,0)
	watcher.camera_tick(.1)
	expect(watcher.viewer.target==-1,"free flight")
	var baseline = host.stream.snapshot(host)
	host.run.stress.raise_by(90)
	expect(host.stream.snapshot(host)==baseline,"stress is private")
	host.run.stress.delay = 0
	host.advance(.02,Vector2.ZERO,false)
	await tick(3)
	expect(watcher.people[idx].action=="watch" and watcher.run.stress.level==0,"only the gesture is public")
	host.player.position = Vector3(-4,0,-4.5)
	for i in 12: host.advance(.016,Vector2.ZERO,true)
	await tick(3)
	expect(host.player.action=="dial" and watcher.people[idx].action==host.player.action,"new hand gesture visible")
	expect(host.run.active==0 and watcher.run.active==-1 and watcher.run.progress==0,"private mission progress")
	host.advance(.016,Vector2.ZERO,false)
	await tick(3)
	watcher.viewer.animate(watcher.people,.05)
	expect(watcher.people[idx].body.coughing,"visible interruption")
	var sound = watcher.people[idx].body.sound
	expect(sound.stream!=null and sound.stream.get_length()>.5,"female cough clip")
	expect(watcher.people[idx].body.cough_path()=="res://audio/cough_f.wav","female voice selected")
	expect(watcher.people[idx].position.distance_to(host.player.position)<.002,"follow movement")
	watcher.pause_game(true)
	host.advance(.1,Vector2.ZERO,false)
	await tick(3)
	expect(not host.paused and watcher.viewer.elapsed==int(host.run.elapsed),"viewer menu is local")
	host.pause_game(true)
	await tick(3)
	expect(watcher.viewer.frozen,"host pause")
	host.pause_game(false)
	for i in 260: host.advance(.016,Vector2.ZERO,true)
	await tick(3)
	expect(host.run.done[0] and watcher.house.trace_groups[1][0].visible and not watcher.house.trace_groups[-1][0].visible and not watcher.run.done[0],"world change without task log")
	for i in 7:
		var client := Audience.new()
		client.join("127.0.0.1",port)
		extras.append(client)
	await tick(5)
	expect(host.stream.clients.size()==8,"eight spectators")
	var ninth := Audience.new()
	ninth.join("127.0.0.1",port)
	await tick(4)
	for i in 4:
		ninth.poll(.1)
		await process_frame
	expect(host.stream.clients.size()==8 and not ninth.link,"viewer limit")
	extras[0].link.put_data(PackedByteArray([1]))
	await tick(4)
	expect(host.stream.clients.size()==7,"input not accepted")
	host.stream.stop_host()
	await tick(5)
	expect(not watcher.stream.link and watcher.paused,"disconnect")
	for client in extras: client.close()
	print("Spectators / loopback: failures=",failures)
	quit(1 if failures>0 else 0)
