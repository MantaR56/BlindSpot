extends Node3D
const Estate = preload("res://estate.gd")
const Actor = preload("res://actor.gd")
const Training = preload("res://training.gd")
const Hud = preload("res://hud.gd")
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
var refresh := 0.0

func _ready() -> void:
	seed_value = randi_range(1,999999)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--npc="): population = clampi(int(arg.get_slice("=",1)),8,60)
		if arg.begins_with("--seed="): seed_value = absi(int(arg.get_slice("=",1)))%1000000
	add_child(house)
	house.setup()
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
		a.setup(i,kind,seed_value)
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
	hud.sim = self
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	camera_tick(0.0)
	print("Blind Spot 0.2.0 | NPC=",population," seed=",seed_value)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not run.finished:
		pause_game(true)

func pause_game(state:bool) -> void:
	paused = state
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if state else Input.MOUSE_MODE_CAPTURED
	hud.queue_redraw()

func _unhandled_input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_R and (paused or run.finished):
			get_tree().reload_current_scene()
			return
		if run.finished: return
		match e.keycode:
			KEY_ESCAPE, KEY_F1:
				pause_game(not paused)
				return
			KEY_F3: hud.show_stats = not hud.show_stats
			KEY_F4:
				frames.clear()
				bench = 20.0
				hud.show_stats = true
	if paused or run.finished: return
	if e is InputEventMouseMotion:
		yaw -= e.relative.x*.003
		pitch = clampf(pitch-e.relative.y*.003,-.89,-.06)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_CTRL: set_pilot(pilot<=0)
		if e.physical_keycode==KEY_F: mimic()

func set_pilot(on:bool) -> void:
	pilot = 12.0 if on else 0.0
	player.release(house)
	cover_time = 0

func mimic() -> void:
	if pilot>0 or run.progress>0 or cover_time>0: return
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
	var focus := player.position+Vector3.UP*1.52
	var back := Vector3.BACK.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
	var query := PhysicsRayQueryParameters3D.create(focus,focus+back*4.1,1|8)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var limit := 4.0
	if not hit.is_empty(): limit = clampf(focus.distance_to(hit.position)-.17,.09,4.0)
	arm = minf(limit,arm+delta*5.5)
	camera.position = focus+back*arm
	camera.look_at(focus)
	player.body.visible = arm>.7

func _physics_process(delta:float) -> void:
	if paused or run.finished: return
	var dir := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized().rotated(-yaw)
	advance(delta,dir,Input.is_physical_key_pressed(KEY_E))
	camera_tick(delta)

func advance(delta:float,dir:Vector2,held:bool) -> void:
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
	var permitted := held and pilot<=0 and cover_time<=0 and dir==Vector2.ZERO
	if run.update(delta,station,permitted):
		if station==0:
			house.exhibit.rotation.z = -1.08
			house.exhibit.material_override.albedo_color = Color("c5dcf2")
	if run.finished:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.queue_redraw()
	for a in people:
		var d := dir
		var prev := a.action
		if a!=player or pilot>0:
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
