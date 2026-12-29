extends Node3D
const Estate = preload("res://estate.gd")
const Actor = preload("res://actor.gd")
const Training = preload("res://training.gd")
const Hud = preload("res://hud.gd")
const Audience = preload("res://audience.gd")
const Viewer = preload("res://viewer.gd")
var stream := Audience.new()
var viewer: Viewer
var zoom := 4.0
var orbit := 0.0
var looking := false
var house := Estate.new()
var run := Training.new()
var people: Array[Actor] = []
var player: Actor
var camera := Camera3D.new()
var hud := Hud.new()
var yaw := 0.0
var pitch := -.29
var pilot := 0.0
var cover_time := 0.0
var cover := "idle"
var cover_facing := Vector2.ZERO
var paused := false
var station := -1
var bench := 0.0
var frames := PackedFloat32Array()
var seed_value := 42
var population := 30
var arm := 4.0
var distance_setting := 4.0
var refresh := 0.0

func _ready() -> void:
	seed_value = randi_range(1,999999)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--npc="): population = clampi(int(arg.get_slice("=",1)),8,60)
		if arg.begins_with("--seed="): seed_value = absi(int(arg.get_slice("=",1)))%1000000
	add_child(house)
	house.setup()
	var costumes := range(154)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in population+1:
		var a := Actor.new()
		people.append(a)
		add_child(a)
		var kind := "guest"
		if i>0:
			match i%10:
				1: kind = "guard"
				2,3: kind = "staff"
				4: kind = "vip"
		a.setup(i,kind,seed_value,costumes.pop_at(rng.randi_range(0,costumes.size()-1)))
		if i==0:
			player = a
			a.position = Vector3(0,0,4.8)
			a.body.rotation.y = 0
		else:
			var index := (i*17)%house.seats.size()
			while house.seats[index].owner>=0 or (a.restricted and house.zone(house.seats[index].p)=="Архив"):
				index = (index+1)%house.seats.size()
			var s := house.seats[index]
			a.position = Vector3(s.p.x,0,s.p.y)
			a.seat = index
			s.owner = i
			a.rest += i%5
			a.turn(s.face-s.p,1)
	add_child(camera)
	camera.near = .055
	camera.fov = 63
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.setup(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	camera_tick(0.0)
	if not get_tree().has_meta("blindspot_started"):
		get_tree().set_meta("blindspot_started",true)
		for arg in OS.get_cmdline_user_args():
			if arg=="--host": stream.host(people.size())
			if arg.begins_with("--watch="): connect_view(arg.get_slice("=",1))
	print("Blind Spot 0.2.1 | NPC=",population," seed=",seed_value)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not run.finished and not stream.listener.is_listening() and not paused:
		pause_game(true)

func _exit_tree() -> void:
	stream.close()

func pause_game(state:bool) -> void:
	paused = state
	looking = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if state else Input.MOUSE_MODE_CAPTURED
	if player and player.body.sound: player.body.sound.stream_paused = state
	hud.menu_open(state)
	hud.queue_redraw()

func restart() -> void:
	stream.close()
	get_tree().reload_current_scene()

func toggle_stream() -> void:
	if viewer or stream.link: return
	if stream.listener.is_listening(): stream.stop_host()
	else: stream.host(people.size())
	hud.queue_redraw()

func connect_view(address:String) -> void:
	if viewer or stream.listener.is_listening(): return
	pause_game(true)
	hud.join_form(true)
	stream.join(address.strip_edges())

func network_tick(dt:float) -> void:
	if stream.listener.is_listening(): stream.broadcast(self,dt)
	if not stream.link: return
	var bytes := stream.poll(dt)
	if not bytes.is_empty():
		var first := viewer==null
		if first: viewer = Viewer.new()
		if not viewer.apply(self,bytes): stream.fail("Состав участников изменился")
		elif first:
			orbit = 0.0
			pause_game(false)
	if not stream.link:
		pause_game(true)
		if not viewer: hud.join_form(true)

func _input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_F1]:
		if run.finished: return
		if hud.address.visible: hud.join_form(false)
		elif not viewer or stream.link: pause_game(not paused)
		get_viewport().set_input_as_handled()

func _unhandled_input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_R and (paused or run.finished) and not hud.address.visible:
			restart()
			return
		if run.finished: return
		if paused:
			hud.menu_key(e)
			return
		match e.keycode:
			KEY_F3: hud.show_stats = not hud.show_stats
			KEY_F4:
				frames.clear()
				bench = 20.0
				hud.show_stats = true
			KEY_F6: toggle_stream()
			KEY_F7:
				if not viewer and not stream.listener.is_listening():
					pause_game(true)
					hud.join_form(true)
				return
	if paused or run.finished: return
	if e is InputEventMouseMotion:
		look(e.screen_relative)
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_RIGHT and not viewer: looking = e.pressed
		if not e.pressed: return
		if e.button_index==MOUSE_BUTTON_MIDDLE: reset_camera()
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var step := -1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1
			if viewer and viewer.target<0: camera.fov = clampf(camera.fov+step*4,28,85)
			else: zoom = clampf(zoom+step*.45,1.35,6.6)
	if e is InputEventKey and e.pressed and not e.echo:
		if viewer:
			match e.physical_keycode:
				KEY_SPACE: viewer.select(self,1 if viewer.target<0 else 0)
				KEY_C: viewer.select(self,-1)
				KEY_V: viewer.select(self,1)
				KEY_H: viewer.hide_ui = not viewer.hide_ui
			return
		if e.keycode==KEY_CTRL: set_pilot(pilot<=0)
		if e.physical_keycode==KEY_F: mimic()

func look(motion:Vector2) -> void:
	if looking: orbit = wrapf(orbit-motion.x*.003,-PI,PI)
	else: yaw = wrapf(yaw-motion.x*.003,-PI,PI)
	pitch = clampf(pitch-motion.y*.003,-1.34,1.32 if viewer and viewer.target<0 else .44)

func reset_camera() -> void:
	zoom = 4.0
	pitch = -.29
	orbit = 0.0
	camera.fov = 63
	if not viewer: yaw = player.body.rotation.y

func set_pilot(on:bool) -> void:
	if viewer or (on and run.cough_left>0): return
	pilot = 12.0 if on else 0.0
	player.release(house)
	cover_time = 0

func mimic() -> void:
	if viewer or run.cough_left>0 or pilot>0 or run.progress>0 or cover_time>0: return
	if station>=0:
		cover = Training.ACTS[station]
		cover_facing = house.tables[station]-player.place
	else:
		var nearest := 2.3
		var partner:Actor
		for a in people:
			var dist := player.place.distance_to(a.place)
			if a!=player and dist<nearest and a.room==player.room:
				partner = a
				nearest = dist
		if not partner: return
		cover_facing = partner.place-player.place
		cover = "talk"
	cover_time = Training.DURATION
	run.record(0,"cover",cover)

func blocked_nearby() -> bool:
	return absf(player.position.x-9.5)<1.9 and absf(player.position.z+3.5)<1.6

func camera_tick(delta:float) -> void:
	if not paused:
		var dx := int(Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_LEFT))
		var dy := int(Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_UP))
		if dx or dy: look(Vector2(dx,dy)*delta*650.0)
		if not looking: orbit = lerpf(orbit,0,1.0-exp(-12*delta))
	var back := Vector3.BACK.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw+orbit)
	if viewer and viewer.target<0:
		camera.rotation = Vector3(pitch,yaw,0)
		if not paused: viewer.fly(self,delta)
		return
	var subject:Actor = people[viewer.target] if viewer else player
	var focus := subject.position+Vector3.UP*1.52
	distance_setting = lerpf(distance_setting,zoom,1.0-exp(-14*delta))
	var max_dist := distance_setting
	if back.y>0: max_dist = minf(max_dist,2.38/back.y)
	elif back.y<0: max_dist = minf(max_dist,1.32/-back.y)
	var query := PhysicsRayQueryParameters3D.create(focus,focus+back*(max_dist+.24),1|8)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var limit := max_dist
	if not hit.is_empty(): limit = clampf(focus.distance_to(hit.position)-.24,.09,max_dist)
	arm = minf(limit,lerpf(arm,max_dist,1.0-exp(-10*delta)))
	camera.position = focus+back*arm
	camera.look_at(focus)
	subject.body.visible = arm>.7

func movement() -> Vector2:
	return Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized()

func _physics_process(delta:float) -> void:
	if paused or run.finished or viewer: return
	advance(delta,movement().rotated(-yaw),Input.is_physical_key_pressed(KEY_E))

func set_ring(swapped:bool) -> void:
	house.exhibit.rotation.z = -1.08 if swapped else 1.08
	house.exhibit.material_override.albedo_color = Color("c5dcf2" if swapped else "ffc35e")

func advance(delta:float,dir:Vector2,held:bool) -> void:
	if viewer or paused or run.finished: return
	if pilot>0:
		pilot-=delta
		if pilot<=0 or dir!=Vector2.ZERO: set_pilot(false)
	station = -1
	for i in house.tables.size():
		var offset:Vector2 = (player.place-house.tables[i]).abs()
		if offset.x<(1.39 if i==0 else 2.26) and offset.y<1.78:
			station = i
	if dir!=Vector2.ZERO: cover_time=0
	cover_time = maxf(0,cover_time-delta)
	var permitted := pilot<=0 and cover_time<=0 and dir==Vector2.ZERO
	if run.update(delta,station,held,permitted):
		if station==0:
			set_ring(true)
	if run.finished:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.queue_redraw()
	for a in people:
		var d := dir
		var prev := a.action
		if a==player and run.cough_left>0:
			a.action = "cough"
		elif a!=player or pilot>0:
			d = a.steer(house,people,delta)
		elif run.active>=0:
			a.action = Training.ACTS[station]
			a.turn(house.tables[station]-a.place,delta)
		elif cover_time>0:
			a.action = cover
			a.turn(cover_facing,delta)
		else: a.action = "idle" if d==Vector2.ZERO else "walk"
		a.step(d,delta)
		var room := house.zone(a.place)
		if a.room!=room:
			a.room = room
			run.record(a.pid,"room",room)
		if prev!=a.action: run.record(a.pid,"action",a.action)

func _process(delta:float) -> void:
	network_tick(delta)
	if viewer and stream.link: viewer.animate(people,delta)
	if viewer or (not paused and not run.finished): camera_tick(minf(delta,.1))
	if not paused and not run.finished and bench>0:
		frames.append(delta)
		bench-=delta
		hud.results = "Идёт замер  /  %d с" % ceili(bench)
		if bench<=0:
			frames.sort()
			hud.results = "Среднее %d FPS  ·  p95 %.1f мс" % [roundi(frames.size()/(20-bench)),frames[floori((frames.size()-1)*.95)]*1000]
			print("BENCH ",population," NPC, seed=",seed_value," ",hud.results)
	refresh-=delta
	if refresh<=0:
		hud.queue_redraw()
		refresh = .05
