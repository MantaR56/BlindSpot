extends SceneTree

const Security = preload("res://src/security.gd")
const Duel = preload("res://src/duel.gd")
var failures := 0

func expect(ok:bool,label:String) -> void:
	if not ok:
		printerr("FAIL: ",label)
		failures += 1

func _initialize() -> void: call_deferred("test")

func test() -> void:
	var duel = Duel.new()
	duel.start_practice(8)
	var s = duel.security
	expect(not s.request(duel,s.DOC,0),"warmup")
	duel.local_tick(10)
	duel.facts._facts = PackedInt32Array([0x1C5,4,0,0,0,0,0,0,0])
	expect(not s.request(duel,s.DOC,9) and s.docs_left==3,"reject unknown guest")
	expect(s.request(duel,s.DOC,0) and s.stopped(0),"inspect spy")
	expect(not s.request(duel,s.DOC,1) and not s.request(duel,s.DIVERT,1),"no overlapping check or spy action while held")
	var packet := PackedByteArray()
	packet.resize(3+Security.BYTES)
	var remote := Security.new()
	s.tick(3.9)
	s.write(packet,3)
	expect(remote.read(packet,3,9) and remote.doc_mask==0 and remote.doc_left>0,"hold conceals facts")
	s.tick(.11)
	s.write(packet,3)
	expect(remote.read(packet,3,9) and remote.doc_mask==5 and not s.stopped(0),"room facts only")
	packet[8] = 64
	expect(not remote.read(packet,3,9) and remote.doc_mask==5,"reject private non-room flags")
	for i in 2:
		expect(s.request(duel,s.DOC,i+1),"check next guest")
		s.tick(4)
	expect(s.docs_left==0 and not s.request(duel,s.DOC,0),"document limit")
	for room in 6:
		s = Security.new()
		expect(s.request(duel,s.GUARD,room),"guard available")
		var blocked := 0
		for station in 12:
			if s.blocked(station): blocked += 1
		expect(blocked==2 and s.blocked(room) and not s.blocked(-1),"restrict both missions only")
		expect(not s.request(duel,s.DIVERT,room),"cannot distract in closed room")
		expect(s.request(duel,s.DIVERT,(room+1)%6) and not s.blocked(room),"divert lifts restriction")
		expect(not s.request(duel,s.GUARD,room),"guard busy")
		s.tick(12)
		expect(not s.request(duel,s.DIVERT,1) and s.request(duel,s.GUARD,room),"single diversion")
		s.tick(24)
		expect(not s.blocked(room) and not s.request(duel,s.GUARD,room),"guard expires and budget spent")
	var game = preload("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.start_sniper_training()
	game.duel.local_tick(10)
	await physics_frame
	for room in 6:
		s = Security.new()
		s.request(game.duel,s.GUARD,room)
		s.world(game)
		var guard:int = game.people.find_custom(func(a): return a.role=="guard" and s.responding(a.pid))
		expect(guard>0 and not s.responding(0),"uniformed guard heads to "+s.ROOMS[room])
		s.request(game.duel,s.DIVERT,(room+1)%6)
		s.world(game)
		expect(s.responding(guard),"diversion redirects the actual guard")
		var count := 0
		for a in game.people:
			if not s.responding(a.pid): continue
			expect(a.pid!=0 and a.chair<0 and a.seat<0,"do not redirect player or seated guests")
			expect(s.steer(game,a,.016).is_finite(),"valid movement")
			count += 1
		expect(count>=2,"diversion attracts guests in "+s.ROOMS[(room+1)%6])
		s.tick(12)
		s.world(game)
		expect(not s.responding(guard),"resume routine after diversion")
	game.start_training()
	game.duel.local_tick(10)
	game.duel.order(Security.DIVERT,1)
	game.advance(.016,Vector2.ZERO,false)
	expect(game.people.any(func(a): return a.role=="guard" and game.duel.security.responding(a.pid)),"spy training diversion")
	print("Security orders: failures=",failures)
	quit(failures)
