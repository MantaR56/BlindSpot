extends Node3D
const Estate = preload("res://src/estate.gd")
const Actor = preload("res://src/actor.gd")
const Training = preload("res://src/training.gd")
const Hud = preload("res://src/hud.gd")
const Audience = preload("res://src/audience.gd")
const Viewer = preload("res://src/viewer.gd")
const Front = preload("res://src/front.gd")
const Duel = preload("res://src/duel.gd")
const Operative = preload("res://src/operative.gd")
const Scope = preload("res://src/scope.gd")
const Witnesses = preload("res://src/witnesses.gd")
var witnesses := Witnesses.new()
var duel := Duel.new()
const SecurityPanel = preload("res://src/security_panel.gd")
var security_panel := SecurityPanel.new()
var in_dialogue := false
var audio := preload("res://src/reception_audio.gd").new()
var controls := preload("res://src/sniper_keys.gd").new()
var review := preload("res://src/review.gd").new()
var scope:Scope
const SpyBot = preload("res://src/spy_bot.gd")
var practice:SpyBot
var front := Front.new()
var addresses := PackedStringArray()
var screen := "front"
var settings := {"npc":30,"quality":2,"sensitivity":100,"volume":85,"music":50,"play_music":false,"fullscreen":false}
var backdrop := 0.0
var stream := Audience.new()
var viewer: Viewer
var zoom := 4.0
var orbit := 0.0
var looking := false
var house := Estate.new()
var lighting := preload("res://src/illumination.gd").new()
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
# Ordinary actions match the same gestures the guests use in the new wing.
const SOCIAL := [
	[Vector2(0,13),2.65,"inspect","Осмотреть фонтан"],
	[Vector2(-9.5,14.32),1.85,"drink","Взять бокал"],
	[Vector2(9.5,16.3),2.32,"inspect","Посмотреть ноты"]
]
var social := -1
var party := preload("res://src/conversations.gd").new()
var facing_window := false
var cover_facing := Vector2.ZERO
var paused := false
var station := -1
var bench := 0.0
var frames := PackedFloat32Array()
var seed_value := 42
var last_route := -1
var population := 30
var arm := 4.0
var distance_setting := 4.0
var refresh := 0.0

# Change the logical canvas of the window, keeping HUD, camera projections
# and input in one coordinate system. Small windows still shrink uniformly.
static func canvas_size(pixels:Vector2i,screen_height:int) -> Vector2i:
	var limit := maxf(1.,screen_height/1080.)
	if pixels.x<1280*limit or pixels.y<720*limit:
		return Vector2i(1280,720)
	return Vector2i((Vector2(pixels)/limit).round())

func fit_window() -> void:
	var window := get_window()
	var target := canvas_size(window.size,DisplayServer.screen_get_size(window.current_screen).y)
	if window.content_scale_size!=target:
		window.content_scale_size = target

func _ready() -> void:
	if get_viewport() is Window and DisplayServer.get_name()!="headless":
		get_window().size_changed.connect(fit_window,CONNECT_DEFERRED)
		fit_window()
	var prefs := ConfigFile.new()
	if prefs.load("user://preferences.cfg")==OK:
		for key in settings:
			var value = prefs.get_value("game",key,settings[key])
			if typeof(value)==typeof(settings[key]): settings[key] = value
	settings.npc = clampi(settings.npc,8,60)
	settings.quality = clampi(settings.quality,0,2)
	settings.music = clampi(settings.music,0,100)
	settings.volume = clampi(settings.volume,0,100)
	settings.sensitivity = clampi(settings.sensitivity,25,200)
	seed_value = randi_range(1,999999)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--npc="): settings.npc = clampi(int(arg.get_slice("=",1)),8,60)
		if arg.begins_with("--seed="): seed_value = absi(int(arg.get_slice("=",1)))%1000000
	addresses = Audience.local_ips()
	add_child(house)
	house.setup()
	add_child(party)
	party.setup(house)
	add_child(lighting)
	lighting.setup(house)
	add_child(camera)
	camera.near = .055
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	for ui in [hud,front]:
		layer.add_child(ui)
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui.setup(self)
	apply_preferences()
	add_child(audio)
	home()
	for arg in OS.get_cmdline_user_args():
		if arg=="--training": start_training()
		elif arg=="--sniper-training": start_sniper_training()
		elif arg=="--operative-training": start_operative_training()
		elif arg=="--host":
			start_training()
			toggle_stream()
		elif arg.begins_with("--watch="): watch(arg.get_slice("=",1))
		elif arg=="--lobby": create_lobby()
		elif arg.begins_with("--join="): join_lobby(arg.get_slice("=",1))
	print("Blind Spot 0.9.10 | NPC=",settings.npc," seed=",seed_value)

func setting(key:String,value) -> void:
	if not settings.has(key): return
	if settings[key]==value: return
	settings[key] = value
	if key=="volume" or key=="fullscreen" or key=="quality": apply_preferences()
	var prefs := ConfigFile.new()
	for name_key in settings: prefs.set_value("game",name_key,settings[name_key])
	if prefs.save("user://preferences.cfg")!=OK: push_warning("Настройки действуют до выхода")

func apply_preferences() -> void:
	var quality:int = settings.quality
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][quality]
	lighting.quality(quality)
	AudioServer.set_bus_mute(0,settings.volume==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,settings.volume*.01)))
	if DisplayServer.get_name()!="headless":
		var full := get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
		if full!=settings.fullscreen:
			get_window().mode = Window.MODE_FULLSCREEN if settings.fullscreen else Window.MODE_WINDOWED

func select_venue(outdoor:bool) -> void:
	if house.terrace==outdoor: return
	camera.cull_mask |= Estate.SHELL
	for old in [party,lighting,house]:
		remove_child(old)
		old.queue_free()
	house = Estate.new()
	party = preload("res://src/conversations.gd").new()
	lighting = preload("res://src/illumination.gd").new()
	add_child(house)
	house.setup(outdoor)
	add_child(party)
	party.setup(house)
	add_child(lighting)
	lighting.setup(house)
	lighting.quality(settings.quality)

func reset_world(count:int,as_sniper:=false) -> void:
	hud.clear_reveal()
	witnesses.outlines.clear_all(self)
	witnesses = Witnesses.new()
	security_panel = SecurityPanel.new()
	in_dialogue = false
	if review.spatial: review.cinema.leave(self)
	practice = SpyBot.new() if as_sniper else null
	review = preload("res://src/review.gd").new()
	if scope: scope.close(self)
	var venue:int = duel.config.venue if in_match() else (front.training_venue if screen=="training" else 0)
	select_venue(venue==1)
	house.set_cameras(bool(duel.config.mode) and screen in ["duel","training"])
	party.reset()
	house.occupied_hubs.clear()
	house.resident = seed_value%2
	for a in people:
		remove_child(a)
		a.queue_free()
	people.clear()
	for seat in house.seats: seat.owner = -1
	player = null
	viewer = null
	scope = null
	run = Training.new()
	if house.terrace: run.use_port()
	run.stress_enabled = duel.config.stress==1
	run.required = duel.config.chains
	if count>0 and ((screen=="training" and front.training_routes==1) or (in_match() and duel.is_spy() and duel.config.routes==1)):
		# Keep the draw separate from the public lobby rules and actor appearance.
		last_route = randi_range(0,7) if last_route<0 else (last_route+randi_range(1,7))%8
		run.configure_routes(last_route)
	house.apply_traces(0)
	station = -1
	social = -1
	pilot = 0.0
	cover_time = 0.0
	looking = false
	camera.fov = 63
	yaw = 0
	orbit = 0
	pitch = -.29
	zoom = 4
	arm = 4
	distance_setting = 4
	frames.clear()
	bench = 0
	hud.results = ""
	hud.menu_open(false)
	paused = false
	population = count
	if count==0: return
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
		if duel.config.mode==0 and screen in ["training","duel"]:
			if kind=="staff": kind = "guest"
			var slot := Witnesses.SLOTS.find(i)
			if slot>=0 and slot<duel.config.staff:
				kind = "staff"
				a.patrol = true
				witnesses.team[i] = true
		a.setup(i,kind,seed_value,costumes.pop_at(rng.randi_range(0,costumes.size()-1)))
		if i==0:
			player = a
			a.position = Vector3(0,0,4.8)
			a.body.rotation.y = 0
		else:
			var index := (i*17+seed_value)%house.seats.size()
			if i==5 and screen!="front":
				party.seat(a,house,house.resident)
				continue
			if i in [3,6,7] and screen!="front":
				index = house.seats.find_custom(func(point): return point.action=="talk" and point.face==house.circles[0])+[3,6,7].find(i)
			while house.seats[index].action=="visit" or house.seats[index].owner>=0 or (a.restricted and house.zone(house.seats[index].p)=="Архив"):
				index = (index+1)%house.seats.size()
			var s := house.seats[index]
			a.position = Vector3(s.p.x,0,s.p.y)
			a.seat = index
			s.owner = i
			a.rest += 16+i if i in [3,6,7] and screen!="front" else i%5
			if a.patrol: a.rest = .35
			a.turn(s.face-s.p,1)
	# A fixed entrance would immediately reveal the spy in competitive matches.
	if screen=="duel" or practice:
		var spots := []
		for seat in house.seats:
			if seat.action!="visit" and seat.owner<0 and house.zone(seat.p)!="Архив": spots.append(seat)
		if not spots.is_empty():
			var spawn = spots[rng.randi_range(0,spots.size()-1)] if practice else spots.pick_random()
			player.position = Vector3(spawn.p.x,0,spawn.p.y)
			player.turn(spawn.face-spawn.p,1)
			yaw = player.body.rotation.y
	for a in people: a.room = house.zone(a.place)
	if practice or in_match(): duel.facts.observe(self)

func load_replay() -> void:
	var saved := preload("res://src/review.gd").new()
	if not saved.Archive.load_into(saved):
		front.notice = "Нет сохранённого повтора или файл повреждён"
		front.queue_redraw()
		return
	reset_world(0)
	screen = "archive"
	review = saved
	review.loaded = true
	viewer = Viewer.new()
	if not viewer.apply(self,review.poses[0]):
		home("Не удалось открыть повтор")
		return
	front.hide()
	hud.show()
	pause_game(true)
	review.open(self)

func home(note:String="") -> void:
	stream.close()
	stream.error = ""
	duel.close()
	screen = "front"
	reset_world(20)
	front.show_home(note)
	front.show()
	hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_camera(0)

func menu_camera(dt:float) -> void:
	backdrop += dt
	var angle := sin(backdrop*.12)
	camera.position = Vector3(4.6-.42*angle,2.25+.13*sin(backdrop*.3),10.32-.28*angle)
	camera.look_at(Vector3(1.34,1.49,15.4))
	camera.fov = 57.0

func open_play() -> void:
	front.hide()
	hud.show()
	pause_game(false)
	hud.show_stats = false

func start_training() -> void:
	duel.close()
	stream.close()
	screen = "training"
	duel.time_left = duel.config.minutes*60.0
	reset_world(settings.npc)
	open_play()
	camera_tick(0.0)

func start_operative_training() -> void:
	start_observer_training(true)

func start_sniper_training() -> void:
	start_observer_training(false)

func start_observer_training(field:bool) -> void:
	duel.close()
	stream.close()
	screen = "training"
	duel.config.mode = int(field)
	reset_world(settings.npc,true)
	duel.start_practice(population)
	if field:
		duel.public_order = range(people.size())
		setup_agent()
	scope = Operative.new() if field else Scope.new()
	scope.numbers = range(1,people.size()+1)
	scope.numbers.shuffle()
	scope.setup(self)
	practice.setup(self)
	open_play()
	camera_tick(0.0)

func create_lobby() -> void:
	if not duel.host():
		home(duel.error)
		return
	addresses = duel.addresses
	duel.set_rule("npc",settings.npc)
	front.show_lobby()

func join_lobby(ip:String) -> void:
	if duel.join(ip.strip_edges()): front.show_lobby()
	else: home(duel.error)

func watch(ip:String) -> void:
	screen = "waiting"
	front.hide()
	hud.show()
	stream.join(ip.strip_edges())
	if not stream.link: home(stream.error)

func in_match() -> bool:
	return screen=="duel"

func end_screen() -> bool:
	return screen=="archive" or duel.phase=="result" or (screen=="training" and run.finished)

func agent_can_reach(index:int) -> bool:
	if index<0 or index>=duel.public_order.size(): return false
	var body := people[Duel.AGENT_PID]
	var guest := people[duel.public_order[index]]
	if body==guest or body.place.distance_to(guest.place)>3.0: return false
	var ray := PhysicsRayQueryParameters3D.create(body.position+Vector3.UP*1.42,guest.position+Vector3.UP*(1.0 if guest.seated else 1.42),1|8)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func setup_agent() -> void:
	duel.agent_index = duel.public_order.find(Duel.AGENT_PID)
	duel.agent_reach = agent_can_reach
	var body := people[Duel.AGENT_PID]
	body.release(house)
	body.position = Vector3(0,0,4)
	body.body.rotation.y = 0

func begin_round() -> void:
	screen = "duel"
	seed_value = randi_range(1,999999)
	reset_world(duel.config.npc if duel.is_spy() else 0)
	open_play()
	if duel.is_spy():
		player.body.cough_mode = duel.config.cough
		if duel.is_host and duel.config.spectators: stream.host(people.size())
		if not stream.listener.is_listening():
			stream.order = range(people.size())
			stream.order.shuffle()
		duel.public_order = stream.order.duplicate()
		if duel.config.mode:
			setup_agent()
		camera_tick(0.0)
	else:
		scope = Operative.new() if duel.config.mode else Scope.new()
		scope.setup(self)

func tick_duel(dt:float) -> void:
	duel.tick(dt)
	if duel.phase=="error":
		home(duel.error)
		return
	if duel.phase=="lobby" and in_match():
		stream.close()
		screen = "front"
		reset_world(20)
		hud.hide()
		front.show()
		front.show_lobby()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if duel.phase=="playing" or (duel.phase=="result" and not duel.is_spy()):
		if not in_match(): begin_round()
		if duel.is_spy():
			var packet := stream.snapshot(self) if duel.snapshot_due() or run.finished else PackedByteArray()
			duel.publish(packet,stream.order.find(0),run.final_left>=0,run.finished,run.final_left)
		else:
			var packet := duel.take_snapshot()
			if not packet.is_empty():
				var first := viewer==null
				if first: viewer = Viewer.new()
				if not viewer.apply(self,packet):
					home("Ошибка синхронизации матча")
					return
				if first:
					scope.start_view(self)
					if duel.is_host and duel.config.spectators:
						stream.host(people.size())
				if stream.listener.is_listening():
					stream.relay = packet
				review.sample(self,packet.decode_u32(6)*.001,packet)
	if duel.phase=="result":
		hud.reveal_spy()
		if not duel.notes_sent and duel.is_spy() and stream.listener.is_listening():
			stream.relay = stream.snapshot(self)
		duel.exchange_notes(review.notes)
		if duel.notes_done and review.status=="Идёт обмен…": review.status = ""
		if not duel.remote_notes.is_empty():
			for item in duel.remote_notes:
				if duel.is_spy() and item[1]>=0: item[1] = stream.order[item[1]]
				review.notes.append(item)
			duel.remote_notes.clear()
			if review.active: review.rebuild(self)
	if duel.phase=="result" and (not paused or hud.selection>=2):
		pause_game(true)

func return_lobby() -> void:
	duel.rematch()
	tick_duel(0)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and screen in ["training","watching","duel"] and not end_screen() and not stream.listener.is_listening() and not paused:
		pause_game(true)

func _exit_tree() -> void:
	stream.close()
	duel.close()

func pause_game(state:bool) -> void:
	paused = state
	looking = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if state or duel.interview>=0 else Input.MOUSE_MODE_CAPTURED
	if player and player.body.sound and not in_match(): player.body.sound.stream_paused = state
	if scope:
		scope.cancel()
		if not duel.config.mode: scope.outlines.sync(self,scope.marks,scope.aim)
	hud.menu_open(state)
	hud.queue_redraw()

func restart() -> void:
	if in_match(): return
	seed_value = randi_range(1,999999)
	if practice: start_observer_training(duel.config.mode==1)
	else: start_training()

func toggle_stream() -> void:
	if screen!="training" or viewer or stream.link: return
	if stream.listener.is_listening(): stream.stop_host()
	else: stream.host(people.size())
	hud.queue_redraw()

func connect_view(address:String) -> void:
	if practice or screen!="training" or viewer or stream.listener.is_listening(): return
	pause_game(true)
	hud.join_form(true)
	stream.join(address.strip_edges())

func network_tick(dt:float) -> void:
	if stream.listener.is_listening():
		if not in_match() and end_screen() and stream.relay.is_empty():
			stream.relay = stream.snapshot(self)
		stream.broadcast(self,dt)
	if not stream.link: return
	var bytes := stream.poll(dt)
	if not bytes.is_empty():
		var first := viewer==null
		if first: viewer = Viewer.new()
		if not viewer.apply(self,bytes): stream.fail("Состав участников изменился")
		elif first:
			screen = "watching"
			witnesses.outlines.clear_all(self)
			orbit = 0.0
			pause_game(false)
	if not stream.link:
		if screen=="waiting":
			home(stream.error)
			return
		pause_game(true)
		if not viewer: hud.join_form(true)

func _input(e:InputEvent) -> void:
	if front.visible: return
	if review.active:
		review.input(self,e)
		get_viewport().set_input_as_handled()
		return
	if duel.interview>=0 and not end_screen() and not paused:
		if e is InputEventKey and e.pressed and not e.echo:
			var key := int(e.keycode)
			if key>=KEY_KP_1 and key<=KEY_KP_9: key = KEY_1+key-KEY_KP_1
			if scope:
				if key==KEY_F10:
					if duel.decision_left>0: duel.release_guest()
					else: duel.end_questions()
				elif key==KEY_SPACE and duel.decision_left>0: duel.accuse_guest()
				elif key==KEY_ENTER or key==KEY_KP_ENTER: hud.check_latest()
				elif key>=KEY_1 and key<=KEY_9: duel.ask(key-KEY_1)
			elif key in [KEY_1,KEY_2]: duel.choose(int(key==KEY_1))
		elif e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_LEFT: hud.interview_click(e.position)
			elif e.button_index==MOUSE_BUTTON_WHEEL_UP: hud.scroll_answers(1)
			elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN: hud.scroll_answers(-1)
		hud.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if scope is Operative and (viewer or practice) and not paused and not end_screen() and not scope.journal.opened:
		var device = scope.get("tablet")
		if device.handle(self,e):
			security_panel.opened = false
			scope.cancel()
			hud.queue_redraw()
			get_viewport().set_input_as_handled()
			return
	if scope and not paused and not end_screen() and scope.journal.handle(scope,e):
		hud.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if not paused and not end_screen() and (scope or not viewer) and screen in ["training","duel"] and security_panel.handle(self,e):
		hud.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if end_screen() and e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_TAB:
		review.open(self)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		if end_screen() or screen=="waiting": home()
		elif hud.address.visible: hud.join_form(false)
		elif in_match() or not viewer or stream.link: pause_game(not paused)
		else: home()
		get_viewport().set_input_as_handled()

func _unhandled_input(e:InputEvent) -> void:
	if front.visible or screen=="waiting": return
	if e is InputEventKey and e.pressed and not e.echo:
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
				if screen=="training" and not practice and not viewer and not stream.listener.is_listening():
					pause_game(true)
					hud.join_form(true)
				return
	if paused or run.finished: return
	if e is InputEventMouseMotion:
		look(e.screen_relative*settings.sensitivity*.01*(camera.fov/58.0 if scope else 1.0))
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_H and (scope or not viewer):
		party.enabled = not party.enabled
		return
	if scope:
		var old_optics := scope.optics
		var old_marks := scope.marks.size()
		var old_clear := scope.cleared.size()
		var old_zoom := scope.magnification
		scope.handle(self,e)
		if old_marks!=scope.marks.size() or old_clear!=scope.cleared.size():
			if controls.code(e)==controls.keys[8]: review.note(-1,"Сброс всех меток")
			elif scope.aim>=0:
				var label := "Метка снята"
				if scope.marks.has(scope.aim): label = "Под наблюдением"
				elif scope.cleared.has(scope.aim): label = "Вне подозрений"
				review.note(scope.aim,label)
		if old_optics!=scope.optics: audio.play("focus",1.0 if scope.optics else .71)
		elif old_marks!=scope.marks.size(): audio.play("mark" if scope.marks.size()>old_marks else "release")
		elif old_clear!=scope.cleared.size(): audio.play("release",.85)
		elif old_zoom!=scope.magnification: audio.play("click",1.21,-13)
		return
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
		if duel.security.stopped(0): return
		if e.keycode==KEY_CTRL: set_pilot(pilot<=0)
		if e.physical_keycode==KEY_F: mimic()
		if e.physical_keycode==KEY_X: chair_action()
		if e.physical_keycode==KEY_C: converse()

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
	if viewer or player.chair>=0 or (on and run.cough_left>0): return
	party.leave()
	pilot = 12.0 if on else 0.0
	player.release(house)
	cover_time = 0

func chair_action() -> void:
	if viewer or pilot>0 or run.cough_left>0: return
	if player.chair>=0:
		if party.stand(player,house,people):
			station = -1
			cover_time = 0
	elif party.chair_near>=0 and run.active<0:
		party.leave()
		party.seat(player,house,party.chair_near)
		cover_time = 0
		station = Training.TABLE

func converse() -> void:
	if viewer or pilot>0 or run.cough_left>0 or run.active>=0 or player.chair>=0: return
	cover_time = 0
	party.toggle(self)

func nearby_guest() -> Actor:
	var nearest := 2.3
	var partner:Actor
	for a in people:
		var dist := player.place.distance_to(a.place)
		if a!=player and dist<nearest and a.room==player.room and house.clear_segment(player.place,a.place,true):
			partner = a
			nearest = dist
	return partner

func objective_position(id:int) -> Vector2:
	return house.targets[id] if id<6 else house.extra_targets[id-6]

func mimic() -> void:
	if viewer or run.cough_left>0 or pilot>0 or run.progress>0 or cover_time>0: return
	party.leave()
	if station>=0:
		cover = (Training.Port.MASKS if house.terrace else Training.MASKS)[station]
		cover_facing = objective_position(station)-player.place
	elif social>=0:
		cover = SOCIAL[social][2]
		cover_facing = SOCIAL[social][0]-player.place
	else:
		var partner := nearby_guest()
		cover_facing = partner.place-player.place if partner else Vector2.ZERO
		cover = "wave" if partner else "watch"
	cover_time = Training.DURATION
	run.record(0,"cover",cover)

func blocked_nearby() -> bool:
	return absf(player.position.x-9.5)<1.9 and absf(player.position.z+3.5)<1.6

func camera_tick(delta:float) -> void:
	if not paused:
		if not looking: orbit = lerpf(orbit,0,1.0-exp(-12*delta))
	if scope:
		scope.update(self,delta)
		if scope is Operative:
			var watching:bool = scope.get("tablet").opened
			var stationary:bool = paused or watching or scope.journal.opened or Input.is_physical_key_pressed(KEY_TAB)
			var direction := Vector2.ZERO if stationary else movement().rotated(-yaw)
			if practice:
				duel.agent_motion = direction
				duel.agent_tablet = watching
			else:
				duel.walk(direction,watching)
		elif viewer or practice: duel.send_aim(preload("res://src/aim.gd").point(self),camera.global_position)
		if practice and end_screen() and not paused: pause_game(true)
		return
	var back := Vector3.BACK.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw+orbit)
	if viewer and viewer.target<0:
		camera.rotation = Vector3(pitch,yaw,0)
		if not paused: viewer.fly(self,delta)
		return
	var subject:Actor = people[viewer.target] if viewer else player
	var focus := subject.position+subject.body.position+Vector3.UP*(1.52-.40*subject.body.sitting)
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
	if not viewer and witnesses.team: witnesses.outlines.sync(self,witnesses.team,-1)

func movement() -> Vector2:
	return Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized()

func _physics_process(delta:float) -> void:
	if front.page=="salon": return
	if screen=="front":
		for a in people:
			a.step(a.steer(house,people,delta),delta)
		return
	if screen=="training" and not paused and not end_screen():
		if not practice and not viewer and run.final_left<0:
			duel.time_left = maxf(0,duel.time_left-maxf(0,delta-duel.warmup))
		if duel.interview<0 and duel.warmup<=0: duel.security.tick(delta)
		duel.local_tick(delta)
	if duel.interview>=0: return
	if practice:
		if duel.config.mode and not paused and not end_screen() and duel.warmup>0:
			advance(delta,Vector2.ZERO,false)
		if not paused and not end_screen() and duel.warmup<=0:
			practice.tick(self,delta)
			duel.practice_tick(delta,run)
			if end_screen() and not paused: pause_game(true)
		return
	if screen=="waiting" or viewer or scope or run.finished or end_screen(): return
	if paused:
		if in_match(): advance(delta,Vector2.ZERO,false)
		return
	advance(delta,movement().rotated(-yaw),Input.is_physical_key_pressed(KEY_E))

func advance(delta:float,dir:Vector2,held:bool) -> void:
	if viewer or (scope and not practice) or (paused and not in_match()) or run.finished or duel.interview>=0: return
	var security = duel.security
	if duel.config.mode and not practice:
		duel.agent_timeout -= delta
		if duel.agent_timeout<=0: duel.stop_agent()
	if security.stopped(0):
		dir = Vector2.ZERO
		held = false
	if duel.warmup>0: held = false
	if pilot>0:
		pilot-=delta
		if pilot<=0 or dir!=Vector2.ZERO: set_pilot(false)
	station = -1
	social = -1
	if not house.terrace and player.place.y>9:
		for i in SOCIAL.size():
			if player.place.distance_to(SOCIAL[i][0])<SOCIAL[i][1]:
				social = i
				break
	for i in house.tables.size():
		var offset:Vector2 = (player.place-house.tables[i]).abs()
		if house.terrace:
			if offset.length()<1.78: station = i
		elif offset.x<(1.39 if i==0 else 2.26) and offset.y<1.78:
			station = i
	if player.place.distance_to(house.targets[3])<1.85: station = Training.WINDOW
	if social==2 or (house.terrace and player.place.distance_to(house.targets[4])<1.78): station = Training.PIANO
	for j in house.extra_targets.size():
		if player.place.distance_to(house.extra_targets[j])<1.65:
			station = j+6
			break
	facing_window = practice.facing if practice else Vector2.UP.rotated(-yaw-orbit).dot(Vector2.DOWN)>.78 and absf(pitch)<.69
	if house.terrace and not practice:
		var bearing := player.place.direction_to(Vector2(35,52))
		facing_window = Vector2.UP.rotated(-yaw-orbit).dot(bearing)>.94 and absf(pitch)<.62
	if dir!=Vector2.ZERO:
		cover_time=0
		party.leave()
		if player.chair>=0: party.stand(player,house,people)
	if player.chair>=0: station = Training.TABLE
	cover_time = maxf(0,cover_time-delta)
	var permitted := pilot<=0 and cover_time<=0 and dir==Vector2.ZERO
	if station==Training.WINDOW and not facing_window: permitted = false
	if security.stopped(0) or security.blocked(station,run.rooms):
		# An imposed stop cancels work without the voluntary interruption penalty.
		permitted = false
		if run.active>=0:
			run.record(0,"interrupted",run.labels[run.active])
			run.active = -1
			run.progress = 0.0
			run.release_required = held
	var completed := run.update(delta,station,held,permitted)
	witnesses.tick(self,delta,completed)
	if run.stress_enabled and duel.warmup<=0 and run.stress.cough_due(delta,run,security.stopped(0)):
		run.stress_cough = true
		run.cough_left = Training.RECOVERY
		cover_time = 0
		party.leave()
	if completed:
		review.note(0,run.labels[station])
		if not practice: audio.play("mark",1.22)
		house.apply_traces(house.trace_mask | (1 << station))
	party.prepare(self,delta)
	security.world(self)
	if run.finished and not in_match(): pause_game(true)
	for a in people:
		var d := dir
		var prev := a.action
		if duel.config.mode and a.pid==Duel.AGENT_PID:
			d = duel.agent_motion
			a.action = "tablet" if duel.agent_tablet else ("idle" if d==Vector2.ZERO else "walk")
			if duel.agent_tablet: a.velocity = Vector3.ZERO
		elif security.stopped(a.pid):
			a.velocity = Vector3.ZERO
			d = Vector2.ZERO
			a.action = "sit_read" if a.chair>=0 else "read"
		elif security.responding(a.pid):
			d = security.steer(self,a,delta)
		elif a==player and run.cough_left>0:
			a.action = "sit_cough" if a.chair>=0 else "cough"
		elif a.chair>=0:
			d = Vector2.ZERO
			if a==player and run.active==Training.TABLE: a.action = "sit_note"
			elif a==player and cover_time>0: a.action = cover
			elif a.voice: a.action = "sit_"+a.voice
			else: a.action = "sit_read"
		elif a!=player or pilot>0:
			d = a.steer(house,people,delta)
		elif run.active>=0:
			a.action = (Training.Port.ACTS if house.terrace else Training.ACTS)[station]
			a.turn(objective_position(station)-a.place,delta)
		elif cover_time>0:
			a.action = cover
			a.turn(cover_facing,delta)
		elif party.approach>=0:
			d = party.walk_in(self,delta)
			a.action = "walk" if d!=Vector2.ZERO else "idle"
		elif party.joined>=0:
			a.action = a.voice if a.voice else "idle"
			a.turn(house.circles[party.joined]-a.place,delta)
		else: a.action = "idle" if d==Vector2.ZERO else "walk"
		if a==player and run.stress_enabled and duel.warmup<=0:
			var busy:bool = run.active>=0 or run.cough_left>0 or security.stopped(0)
			var relax:bool = cover_time>0 or a.chair>=0 or a.action in ["talk","listen","drink","read","inspect"]
			if run.stress.tick(delta,a.action,busy,relax): a.action = "watch"
		if security.stopped(a.pid) or a.action=="tablet":
			a.body.animate(a.phase,0.0,a.action,delta)
		else:
			a.step(d,delta)
		var room := house.zone(a.place)
		if a.room!=room:
			a.room = room
			run.record(a.pid,"room",room)
		if prev!=a.action: run.record(a.pid,"action",a.action)

	Actor.face_speakers(people,delta)
	if practice or in_match(): duel.facts.observe(self)
	review.sample(self,run.elapsed)

func _process(delta:float) -> void:
	if review.active:
		review.tick(delta)
		if review.spatial: review.cinema.update(self,review,delta)
		if review.playing or review.spatial or review.cursor>=review.times[-1]: hud.queue_redraw()
		if review.loaded: return
	audio.mix_room(self,delta)
	if not practice and duel.phase!="idle": tick_duel(delta)
	if screen=="front":
		if front.page=="salon": front.salon.update(self,delta)
		else: menu_camera(delta)
		return
	network_tick(delta)
	if screen=="front": return
	if witnesses.outlines.overlay and (paused or end_screen() or duel.interview>=0): witnesses.outlines.sync(self,{},-1)
	if in_dialogue!=(duel.interview>=0):
		security_panel.opened = false
		in_dialogue = duel.interview>=0
		hud.answer_scroll = 0
		looking = false
		if scope:
			scope.cancel()
			scope.journal.opened = false
		if not paused:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if in_dialogue else Input.MOUSE_MODE_CAPTURED
		hud.queue_redraw()
	if duel.interview>=0:
		hud.queue_redraw()
		return
	if viewer and (stream.link or scope) and not end_screen(): viewer.animate(people,delta)
	if screen!="waiting" and not end_screen() and (viewer or not paused): camera_tick(minf(delta,.1))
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
		party.display(self)
