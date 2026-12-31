extends SceneTree
# Integration: use actual menu actions, two live scenes and independent TCP endpoints.
const Operative = preload("res://src/operative.gd")
const Game = preload("res://src/main.tscn")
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
	sniper.front.activate(11)
	await tick()
	expect(not spy.duel.host_ready and spy.duel.config.mode==1 and sniper.duel.config.mode==1,"mode change resets readiness")
	spy.front.activate(spy.front.venue_row)
	await tick()
	spy.front.activate(0)
	sniper.front.activate(0)
	await tick(12)
	var agent = spy.people[spy.duel.AGENT_PID]
	var idx:int = spy.stream.order.find(agent.pid)
	expect(spy.hud.reveal==null and sniper.hud.reveal==null,"no reveal during play")
	expect(sniper.duel.agent_index==idx and sniper.scope is Operative,"public operative index")
	expect(not spy.duel.aim.is_finite(),"no laser")
	var origin:Vector3 = agent.position
	for n in 12:
		sniper.duel.walk(Vector2.UP,false)
		sniper.duel.tick(.02)
		spy.duel.tick(.02)
		spy.advance(.02,Vector2.ZERO,false)
		await physics_frame
	expect(agent.position.z<origin.z,"agent walks in shared world during preview")
	spy.duel.local_tick(10)
	await tick()
	var index:int = spy.stream.order.find(0)
	spy.player.position = Vector3(-4,0,-4.5)
	spy.advance(.02,Vector2.ZERO,false)
	sniper.duel.call_guest(index)
	sniper.duel.accuse(index)
	sniper.duel.order(0,index)
	await tick()
	expect(spy.duel.interview<0 and spy.duel.phase=="playing" and spy.duel.security.docs_left==3,"out of range")
	agent.position = Vector3(-4,0,-2.3)
	agent.velocity = Vector3.ZERO
	await tick()
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_T
	sniper._input(key)
	await tick()
	expect(sniper.scope.tablet.opened and spy.duel.agent_tablet,"tablet state")
	var fixed:Vector3 = agent.position
	for n in 6:
		key.keycode = KEY_1+n
		sniper._input(key)
		spy.advance(.045,Vector2.ZERO,false)
		expect(sniper.camera.position==sniper.scope.tablet.MOUNTS[n],"camera "+str(n))
	expect(agent.position==fixed and agent.action=="tablet","tablet keeps body in place")
	await tick()
	expect(sniper.people[idx].action=="tablet","tablet gesture replicated")
	expect(agent.body.prop!=null and agent.body.prop.visible,"physical tablet in hands")
	sniper.duel.call_guest(index)
	await tick()
	expect(spy.duel.interview<0,"no remote interrogations")
	key.keycode = KEY_T
	sniper._input(key)
	await tick()
	expect(not spy.duel.agent_tablet,"exit tablet")
	var sec = spy.duel.security
	var copy = sniper.duel.security
	spy.advance(.1,Vector2.ZERO,true)
	expect(spy.run.active==0,"start compass before document check")
	sniper.duel.order(sec.DOC,index)
	await tick()
	var start_pos:Vector3 = spy.player.position
	spy.advance(.1,Vector2.DOWN,true)
	expect(sec.stopped(0) and spy.player.position==start_pos and spy.run.active<0 and spy.run.failures==0,"forced stop, no cough")
	expect(copy.docs_left==2 and copy.doc_mask==0 and copy.doc_left>0,"no report before check finishes")
	await tick(140)
	expect(not sec.stopped(0) and copy.doc_mask&1 and sniper.duel.spy_index==-1,"gallery report, identity private")
	var radio_key := InputEventKey.new()
	radio_key.pressed = true
	radio_key.keycode = KEY_G
	sniper._input(radio_key)
	expect(sniper.security_panel.opened,"LAN scope opens orders despite spectator renderer")
	radio_key.keycode = KEY_1
	sniper._input(radio_key)
	await tick()
	expect(copy.blocked(0) and sec.blocked(7,spy.run.rooms) and not sec.blocked(1),"guard locks both gallery stations")
	spy.advance(.05,Vector2.ZERO,false)
	spy.advance(.05,Vector2.ZERO,true)
	expect(spy.run.active<0,"cannot start protected mission")
	spy.duel.order(sec.DIVERT,0)
	expect(sec.diversions_left==1,"same-room diversion rejected")
	radio_key.keycode = KEY_G
	spy._input(radio_key)
	radio_key.keycode = KEY_2
	spy._input(radio_key)
	await tick()
	expect(copy.diversion_room==1 and not sec.blocked(0) and copy.guards_left==1,"diversion opens guarded room")
	spy.advance(.05,Vector2.ZERO,false)
	sniper.duel.call_guest(index)
	await tick()
	expect(spy.duel.interview==index,"interview on foot")
	sniper.duel.end_questions()
	await tick()
	sniper.duel.accuse_guest()
	await tick()
	expect(sniper.duel.winner=="sniper" and spy.end_screen(),"agent wins by decision")
	for side in [spy,sniper]:
		expect(side.hud.reveal!=null and side.hud.reveal.appearance==spy.player.appearance and side.hud.reveal.role==spy.player.role,"reveal matches actual spy on both clients")
	expect(spy.house.terrace and sniper.house.terrace,"operative terrace round")
	sniper.hud.activate(0)
	await tick()
	spy.front.activate(spy.front.venue_row)
	await tick()
	spy.front.activate(0)
	sniper.front.activate(0)
	await tick(12)
	expect(spy.scope is Operative and sniper.duel.is_spy(),"roles swap, mode stays")
	expect(not spy.house.terrace and not sniper.house.terrace,"mansion on rematch")
	expect(spy.duel.agent_index==sniper.stream.order.find(2),"rematch new mapping")
	sniper.duel.local_tick(10)
	await tick()
	var guest_id:int = sniper.stream.order.find(0)
	sniper.people[2].position = Vector3(5.3,0,-6)
	sniper.player.position = Vector3(6.7,0,-6)
	expect(not sniper.agent_can_reach(guest_id),"wall blocks nearby guest")
	spy.duel.call_guest(guest_id)
	await tick()
	expect(spy.duel.interview<0,"cannot interview through wall")
	spy.duel.close()
	sniper.duel.close()
	print("On-foot LAN: failures=",failures)
	quit(failures)
