extends SceneTree
# Exercise the new route and the public replica without marking goals by hand.
const Game = preload("res://src/main.tscn")
var host = Game.instantiate()
var replica = Game.instantiate()
var failures := 0

func _initialize() -> void:
	call_deferred("test")

func expect(value:bool,label:String) -> void:
	if not value:
		printerr("FAIL: ",label)
		failures += 1

func tick(frames:int,held:=false,dir:=Vector2.ZERO) -> void:
	for step in frames: host.advance(1.0/60,dir,held)
	host.party.display(host)

func place(x:float,z:float) -> void:
	host.player.position = Vector3(x,0,z)
	host.player.velocity = Vector3.ZERO
	tick(1)

func key(code:Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	host._unhandled_input(event)

func check_replica() -> void:
	var packet = host.stream.snapshot(host)
	expect(replica.viewer.apply(replica,packet),"read public scene")
	replica.viewer.animate(replica.people,.1)
	replica.party.display(replica)
	expect(replica.party.active==host.party.active,"same conversations")
	expect(replica.run.done.count(true)==0 and not replica.player,"no private goals")
	for i in host.stream.order.size():
		var src = host.people[host.stream.order[i]]
		expect(replica.people[i].action==src.action and replica.people[i].hub==src.hub,"public gestures")

func test() -> void:
	for game in [host,replica]:
		root.add_child(game)
		game.set_physics_process(false)
		game.set_process(false)
	host.start_training()
	host.duel.local_tick(10)
	replica.viewer = replica.Viewer.new()
	host.stream.order = range(host.people.size())
	host.stream.order.reverse()
	await physics_frame
	await physics_frame
	tick(8)
	var center:Vector2 = host.house.circles[0]
	expect(host.party.active.has(center),"conversation at reception")
	place(center.x,center.y+1.65)
	# Reproduce joining just as every current guest is about to leave.
	var regulars:Array = host.party.members[0].duplicate()
	for guest in regulars: guest.rest = .10
	key(KEY_C)
	tick(130)
	var original_wait:float = regulars[0].rest
	expect(original_wait>7.5,"stay through approach and several turns")
	expect(regulars[1].rest>original_wait+.7,"stagger departures")
	key(KEY_C)
	tick(1)
	key(KEY_C)
	tick(2)
	expect(regulars[0].rest<original_wait,"rejoining cannot pin a group")
	expect(host.party.joined==0 and host.player.hub==0,"join circle")
	expect(host.people.filter(func(a): return a.hub==0 and a.action=="talk").size()==1,"one speaker")
	var speaking = host.people.filter(func(a): return a.hub==0 and a.action=="talk")
	tick(144)
	expect(not speaking.is_empty() and speaking[0].action=="listen","turn taking")
	check_replica()
	key(KEY_H)
	tick(2)
	expect(not host.party.rings[0].visible,"hide markers")
	key(KEY_H)
	tick(1,false,Vector2.LEFT)
	expect(host.party.joined==-1 and host.player.hub==-1,"leave by movement")
	var seat:int = 1-host.house.resident
	place(host.house.chairs[seat].x,13.4)
	expect(host.station!=5,"standing cannot pass a note")
	key(KEY_X)
	tick(35)
	expect(host.player.chair==seat and host.player.body.sitting==1.0,"sit in free chair")
	expect(host.player.action in ["sit_talk","sit_listen"],"conversation at table")
	check_replica()
	key(KEY_F)
	tick(20)
	expect(host.player.action=="sit_read" and host.run.active<0,"read menu")
	tick(130)
	tick(47,true)
	expect(host.player.action=="sit_note" and host.player.body.prop.visible,"envelope visible")
	check_replica()
	tick(1)
	expect(host.player.action=="sit_cough" and host.player.seated,"interrupted at table")
	tick(82)
	tick(163,true)
	expect(host.run.done[5],"deliver note")
	key(KEY_X)
	tick(32)
	expect(host.player.chair<0 and host.party.owners[seat]==-1,"stand and release chair")
	place(0,15.77)
	host.yaw = 0
	tick(2,true)
	expect(host.run.active<0 and host.run.failures==1,"look away before starting")
	host.yaw = PI
	tick(45,true)
	expect(host.player.action=="look","observe")
	host.yaw = 0
	tick(1,true)
	expect(host.run.failures==2 and not host.run.done[3],"look away cancels")
	tick(80)
	host.yaw = PI
	tick(184,true)
	expect(host.run.done[3],"signal seen")
	# Choose a free approach instead of teleporting into an occupied NPC spot.
	var best := -1.0
	var approach := 9.5
	for x in [9.5,8.85,10.15]:
		var gap := INF
		for a in host.people:
			if a!=host.player: gap = minf(gap,a.place.distance_to(Vector2(x,14.32)))
		if gap>best:
			best = gap
			approach = x
	place(approach,14.32)
	tick(1,true)
	tick(3)
	tick(1,true)
	expect(host.run.progress==1,"debounce score input")
	tick(150)
	expect(host.run.failures==3 and not host.run.done[4],"sheet timeout")
	tick(80)
	for i in 3:
		tick(1,true)
		tick(33)
	expect(host.run.done[4] and host.run.final_left<0,"three taps unlock second step")
	expect(host.run.done.count(true)==3 and not host.run.done[0],"new route only")
	check_replica()
	tick(1201)
	for guest in regulars: expect(guest.reached>0 or guest.hub!=0,"members free to leave")
	expect(not host.run.finished,"partial chains cannot trigger escape")
	print("Conversations, seating, objectives and replicas: failures=",failures)
	quit(1 if failures>0 else 0)
