extends RefCounted

# Local history only. On the remote sniper the unknown spy is just one of
# the public rows until the host publishes its index in the result packet.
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

func sample(game,t:float) -> void:
	clock = t
	if not times.is_empty() and t-times[-1]<.249 and not game.end_screen(): return
	if game.people.is_empty(): return
	var points := PackedVector2Array()
	for a in game.people: points.append(a.place)
	frames.append(points)
	times.append(t)
	if frames.size()>9600:
		frames = frames.slice(1200)
		times = times.slice(1200)

func note(id:int,label:String) -> void:
	notes.append([clock,id,label])
	if notes.size()>4096: notes.pop_front()

func open(game) -> void:
	if not game.end_screen() or times.is_empty(): return
	spy = game.duel.spy_index if game.viewer else 0
	if spy<0 or spy>=frames[0].size(): return
	active = true
	playing = false
	cursor = times[-1]
	events.clear()
	last_room = ""
	for i in frames.size():
		var room:String = game.house.zone(frames[i][spy])
		if room!=last_room:
			events.append([times[i],room,false])
			last_room = room
	for item in notes:
		if item[0]>=times[0] and item[1] in [spy,-1]:
			events.append([minf(item[0],cursor),item[2],true])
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

func input(game,e:InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_ESCAPE,KEY_TAB:
				if not e.echo:
					active = false
					dragging = false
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
		var size:Vector2 = game.hud.size
		var scale := minf(1.,minf((size.x-20.)/1060,(size.y-20.)/680))
		var p:Vector2 = (e.position-size*.5)/scale+Vector2(530,340)
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			dragging = e.pressed and Rect2(674,482,356,50).has_point(p)
			if e.pressed and Rect2(678,616,345,42).has_point(p): active = false
			if e.pressed and Rect2(680,160,343,280).has_point(p):
				var i := clampi(event_row()-4,0,maxi(0,events.size()-8))+int((p.y-160)/35)
				if i<events.size(): seek(events[i][0])
		if dragging: seek(lerpf(times[0],times[-1],(p.x-686)/330.))
	game.hud.queue_redraw()
