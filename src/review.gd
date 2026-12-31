extends RefCounted

const Archive = preload("res://src/archive.gd")
var cinema := preload("res://src/replay_camera.gd").new()
var recorder := preload("res://src/audience.gd").new()
var poses := []
var aims := []
var spatial := false
var loaded := false
var status := ""

var times := PackedFloat64Array()
var frames := []
var notes := []
var events := []
var active := false
var playing := false
var cursor := 0.0
var spy := -1
var dragging := false
var last_room := ""
var clock := 0.0

func sample(game,t:float,packet:=PackedByteArray()) -> void:
	clock = t
	if not times.is_empty() and t-times[-1]<.249 and not game.end_screen(): return
	if game.people.is_empty(): return
	if packet.is_empty():
		if recorder.order.is_empty(): recorder.order = range(game.people.size())
		packet = recorder.snapshot(game)
	poses.append(packet)
	aims.append(game.duel.aim)
	var points := PackedVector2Array()
	for i in packet[4]:
		var off:int = recorder.HEADER+i*recorder.ROW
		points.append(Vector2(packet.decode_s16(off),packet.decode_s16(off+2))*.001)
	frames.append(points)
	times.append(t)
	if frames.size()>9600:
		poses = poses.slice(1200)
		aims = aims.slice(1200)
		frames = frames.slice(1200)
		times = times.slice(1200)

func note(id:int,label:String) -> void:
	notes.append([clock,id,label])
	if notes.size()>4096: notes.pop_front()

func open(game) -> void:
	if not game.end_screen() or times.is_empty(): return
	if not loaded: spy = game.duel.spy_index if game.viewer else 0
	if spy<0 or spy>=frames[0].size(): return
	active = true
	playing = false
	cursor = times[-1]
	rebuild(game)

func rebuild(game) -> void:
	events.clear()
	last_room = ""
	for i in frames.size():
		var room:String = game.house.zone(frames[i][spy])
		if room!=last_room:
			events.append([times[i],game.house.label(room),false])
			last_room = room
	for item in notes:
		if item[0]>=times[0] or times[0]<1.:
			var label:String = item[2]
			if item[1] not in [spy,-1]: label += "  ·  гость"
			events.append([clampf(item[0],times[0],times[-1]),label,true,item[1]])
	events.sort_custom(func(a,b): return a[0]<b[0])
	game.hud.queue_redraw()

func seek(t:float) -> void:
	cursor = clampf(t,times[0],times[-1])
	playing = false

func tick(dt:float) -> void:
	if playing:
		cursor = minf(cursor+dt*2,times[-1])
		if cursor>=times[-1]: playing = false

func stamp(t:float) -> String:
	return "%02d:%02d" % [int(t)/60,int(t)%60]

func row() -> int:
	return maxi(0,times.bsearch(cursor,false)-1)

func event_row() -> int:
	var i := 0
	while i+1<events.size() and events[i+1][0]<=cursor: i+=1
	return i

func close(game) -> void:
	if spatial: cinema.leave(game)
	spatial = false
	active = false
	playing = false
	dragging = false
	if loaded: game.home()

func input(game,e:InputEvent) -> void:
	if spatial: cinema.input(game,e)
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_ESCAPE,KEY_TAB:
				if not e.echo:
					close(game)
					return
			KEY_V:
				if not e.echo:
					dragging = false
					spatial = not spatial
					if spatial: cinema.enter(game,self)
					else: cinema.leave(game)
			KEY_F5:
				if not e.echo and not loaded:
					if game.in_match() and game.duel.connected and not game.duel.notes_done:
						status = "Идёт обмен…"
					else:
						status = "Сохранено" if Archive.save(self) else "Ошибка записи"
			KEY_SPACE:
				if not e.echo:
					if cursor>=times[-1]: cursor = times[0]
					playing = not playing
			KEY_LEFT: seek(cursor-5)
			KEY_RIGHT: seek(cursor+5)
			KEY_HOME: seek(times[0])
			KEY_END: seek(times[-1])
			KEY_UP: seek(events[maxi(0,event_row()-1)][0])
			KEY_DOWN: seek(events[mini(events.size()-1,event_row()+1)][0])
	elif e is InputEventMouseButton or e is InputEventMouseMotion:
		if spatial: return
		var size:Vector2 = game.hud.size
		var scale := minf(1.,minf((size.x-20.)/1060,(size.y-20.)/680))
		var p:Vector2 = (e.position-size*.5)/scale+Vector2(530,340)
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			dragging = e.pressed and Rect2(674,482,356,50).has_point(p)
			if e.pressed and Rect2(678,616,345,42).has_point(p):
				close(game)
				return
			if e.pressed and Rect2(680,160,343,280).has_point(p):
				var i := clampi(event_row()-4,0,maxi(0,events.size()-8))+int((p.y-160)/35)
				if i<events.size(): seek(events[i][0])
		if dragging: seek(lerpf(times[0],times[-1],(p.x-686)/330.))
	game.hud.queue_redraw()
