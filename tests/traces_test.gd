extends SceneTree

const Game = preload("res://src/main.tscn")
var game = Game.instantiate()
var replica = Game.instantiate()
var failures := 0

func _initialize() -> void:
	call_deferred("test")

func expect(ok:bool,label:String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ",label)

func check_scene(scene,mask:int,label:String) -> void:
	var house = scene.house
	expect(house.trace_mask==mask,label+" mask")
	expect((house.exhibit.rotation.z<0)==bool(mask&1),label+" ring")
	for id in range(2,13):
		for key in [id,-id]:
			var group:Array = house.trace_groups.get(key,[])
			expect(not group.is_empty(),label+" missing group "+str(key))
			var changed := bool(mask & (1<<(id-1)))
			for mesh in group:
				expect(mesh.visible==(changed==(key>0)),label+" prop "+str(key))

func tick(frames:int,held:=false) -> void:
	for i in frames: game.advance(1.0/60,Vector2.ZERO,held)

func perform(id:int,mask:int) -> void:
	var p:Vector2 = game.objective_position(id)
	if id>=6: p = game.house.extra_approaches[id-6]
	elif id<3: p.y+=1.29
	elif id==3:
		p.y = 15.77
		game.yaw = PI
	elif id==4: p.y = 14.32
	else: p = Vector2(game.house.chairs[1-game.house.resident].x,13.4)
	game.player.position = Vector3(p.x,0,p.y)
	game.player.velocity = Vector3.ZERO
	tick(1)
	if id==5:
		game.chair_action()
		tick(35)
	expect(game.station==id,"station "+str(id))
	game.mimic()
	expect(game.cover_time>0,"cover started")
	tick(150)
	check_scene(game,mask,"cover "+str(id))
	tick(1,true)
	check_scene(game,mask,"partial "+str(id))
	if id==4:
		for i in 2:
			tick(33)
			tick(1,true)
	else: tick(184,true)
	expect(game.run.done[id],"completed "+str(id))
	mask |= 1<<id
	check_scene(game,mask,"completion "+str(id))
	expect(replica.viewer.apply(replica,game.stream.snapshot(game)),"public frame")
	check_scene(replica,mask,"viewer "+str(id))
	expect(replica.run.done.count(true)==0,"private checklist stays private")

func test() -> void:
	var client := SubViewport.new()
	client.own_world_3d = true
	client.size = Vector2i(1280,720)
	root.add_child(client)
	client.add_child(replica)
	root.add_child(game)
	for scene in [game,replica]:
		scene.set_process(false)
		scene.set_physics_process(false)
	replica.viewer = replica.Viewer.new()
	for first in [0,3]:
		game.start_training()
		game.player.position = Vector3(0,0,-1.7)
		tick(180,true)
		expect(game.run.active<0 and game.house.trace_mask==0,"preview blocks tasks")
		game.duel.local_tick(10)
		expect(not game.run.update(3,6,true),"locked step")
		game.stream.order = range(game.people.size())
		await physics_frame
		check_scene(game,0,"new round")
		expect(replica.viewer.apply(replica,game.stream.snapshot(game)),"initial frame")
		check_scene(replica,0,"new public round")
		var mask := 0
		for id in range(first,first+3):
			perform(id,mask)
			mask |= 1<<id
			if id==5: game.chair_action()
			perform(id+6,mask)
			mask |= 1<<(id+6)
		expect(game.run.completed_chains()==3 and game.run.final_left<0,"three chains no longer enough")
		tick(20)
		game.run.finished = true
		var review = game.review
		review.open(game)
		expect(review.active,"open replay")
		if not review.active: continue
		review.cinema.enter(game,review)
		for index in [0,-1,0]:
			review.seek(review.times[index])
			review.cinema.update(game,review,.01)
			check_scene(game,0 if index==0 else mask,"seek "+str(index))
		review.cinema.leave(game)
		check_scene(game,mask,"restore after rewind")
	print("Scene traces + viewer + replay: failures=",failures)
	quit(1 if failures else 0)
