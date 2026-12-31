extends RefCounted

const Training = preload("res://src/training.gd")
const ROOMS := ["Галерея","Бар","Библиотека","Зимний сад","Музыкальный зал","Салон"]
enum { DOC, GUARD, DIVERT }
const BYTES := 12
const DOC_TIME := 4.0
const GUARD_TIME := 24.0
const DIVERT_TIME := 12.0

var docs_left := 3
var guards_left := 2
var diversions_left := 1
var doc_guest := -1
var doc_left := 0.0
var doc_mask := 0
var guard_room := -1
var guard_left := 0.0
var diversion_room := -1
var diversion_left := 0.0

# Only the authority knows the public-number to local-person mapping.
var _held := -1
var _pending_mask := 0
var _dispatch := false

func request(duel,kind:int,target:int) -> bool:
	if duel.phase not in ["playing","practice"] and not (duel.phase=="idle" and kind==DIVERT): return false
	if duel.warmup>0 or duel.interview>=0 or target<0: return false
	if duel.phase=="playing" and not duel.is_spy(): return false
	match kind:
		DOC:
			if docs_left<=0 or doc_left>0 or target>duel.config.npc: return false
			if duel.phase=="playing" and target>=duel.public_order.size(): return false
			_held = target if duel.phase=="practice" else duel.public_order[target]
			docs_left -= 1
			doc_guest = target
			doc_left = DOC_TIME
			doc_mask = 0
			_pending_mask = 0
			for i in ROOMS.size():
				if duel.facts.truth(_held,i): _pending_mask |= 1 << i
		GUARD:
			if target>=ROOMS.size() or guards_left<=0 or guard_left>0 or diversion_left>0 or duel.final_phase: return false
			guards_left -= 1
			guard_room = target
			guard_left = GUARD_TIME
			_dispatch = true
		DIVERT:
			if stopped(0) or target>=ROOMS.size() or diversions_left<=0 or guard_room==target: return false
			diversions_left -= 1
			guard_room = -1
			guard_left = 0.0
			diversion_room = target
			diversion_left = DIVERT_TIME
			_dispatch = true
		_: return false
	return true

func tick(dt:float) -> void:
	if dt<=0: return
	if doc_left>0:
		doc_left = maxf(0,doc_left-dt)
		if doc_left<=0:
			_held = -1
			doc_mask = _pending_mask
	guard_left = maxf(0,guard_left-dt)
	diversion_left = maxf(0,diversion_left-dt)
	if guard_left<=0: guard_room = -1
	if diversion_left<=0: diversion_room = -1

func stopped(pid:int) -> bool:
	return pid>=0 and pid==_held and doc_left>0

func blocked(station:int,rooms:Array=Training.ROOMS) -> bool:
	return guard_room>=0 and station>=0 and station<rooms.size() and rooms[station]==ROOMS[guard_room]

func write(data:PackedByteArray,off:int) -> void:
	data[off] = docs_left
	data[off+1] = guards_left
	data[off+2] = diversions_left
	data[off+3] = doc_guest+1
	data[off+4] = ceili(doc_left*10)
	data[off+5] = doc_mask
	data[off+6] = guard_room+1
	data.encode_u16(off+7,ceili(guard_left*1000))
	data[off+9] = diversion_room+1
	data.encode_u16(off+10,ceili(diversion_left*1000))

func read(data:PackedByteArray,off:int,count:int) -> bool:
	if off<0 or data.size()<off+BYTES: return false
	if data[off]>3 or data[off+1]>2 or data[off+2]>1: return false
	if data[off+3]>count or data[off+4]>40 or data[off+5]>=64: return false
	if data[off+3]==0 and (data[off+4]!=0 or data[off+5]!=0): return false
	if data[off+4]>0 and data[off+5]!=0: return false
	var g := data.decode_u16(off+7)
	var d := data.decode_u16(off+10)
	if data[off+6]>ROOMS.size() or data[off+9]>ROOMS.size(): return false
	if (data[off+6]==0)!=(g==0) or (data[off+9]==0)!=(d==0): return false
	if g>24000 or d>12000 or (g>0 and d>0): return false
	docs_left = data[off]
	guards_left = data[off+1]
	diversions_left = data[off+2]
	doc_guest = data[off+3]-1
	doc_left = data[off+4]*.1
	doc_mask = data[off+5]
	guard_room = data[off+6]-1
	guard_left = g*.001
	diversion_room = data[off+9]-1
	diversion_left = d*.001
	return true

# Post positions are independent of normal interaction seats. Guests keep their
# own seats and the post never reserves an objective or either table chair.
const POSTS := [
	Vector2(0,1.5), Vector2(-9,1.5), Vector2(9.5,3),
	Vector2(3.5,12.5), Vector2(9.5,12.5), Vector2(-9.5,12.5)
]
const GATHER := [Vector2.ZERO,Vector2(-1.5,0),Vector2(1.5,0),Vector2(0,1.5),Vector2(0,-1.5)]
var _responders := {}
var _patrol := -1

func responding(pid:int) -> bool:
	return _responders.has(pid)

func world(game) -> void:
	if not _dispatch:
		if guard_room<0 and diversion_room<0:
			_responders.clear()
			_patrol = -1
		return
	_dispatch = false
	_responders.clear()
	var room := maxi(guard_room,diversion_room)
	if room<0: return
	var center:Vector2 = POSTS[room]
	var patrol := []
	var guests := []
	for a in game.people:
		if game.duel.config.mode and a.pid==game.duel.AGENT_PID: continue
		if a.pid==0 or a.chair>=0 or stopped(a.pid): continue
		if a.role in ["guard","staff"]: patrol.append(a)
		elif diversion_room>=0: guests.append(a)
	patrol.sort_custom(func(a,b):
		if a.pid==_patrol or b.pid==_patrol: return a.pid==_patrol and b.pid!=_patrol
		if a.role!=b.role: return a.role=="guard"
		return a.place.distance_squared_to(center)<b.place.distance_squared_to(center))
	guests.sort_custom(func(a,b): return a.place.distance_squared_to(center)<b.place.distance_squared_to(center))
	var reserved := []
	for a in patrol:
		if _send_to(game,a,room,reserved):
			_patrol = a.pid
			break
	for a in guests:
		if reserved.size()>=GATHER.size(): break
		_send_to(game,a,room,reserved)

func _send_to(game,a,room:int,reserved:Array) -> bool:
	var center:Vector2 = POSTS[room]
	for offset in GATHER:
		var goal:Vector2 = center+offset
		if goal in reserved: continue
		var path:PackedVector2Array = game.house.route(a.place,goal,a.restricted)
		if path.is_empty(): continue
		a.release(game.house)
		_responders[a.pid] = path
		reserved.append(goal)
		return true
	return false

func steer(game,a,dt:float) -> Vector2:
	var path:PackedVector2Array = _responders[a.pid]
	while not path.is_empty() and a.place.distance_to(path[0])<(.45 if path.size()==1 else .32):
		path.remove_at(0)
	if path.is_empty():
		a.action = "watch"
		var room := maxi(guard_room,diversion_room)
		if room>=0: a.turn(game.house.targets[room]-a.place,dt)
		return Vector2.ZERO
	a.action = "walk"
	var aim:Vector2 = (path[0]-a.place).normalized()
	var push := Vector2.ZERO
	for other in game.people:
		if other==a: continue
		var gap:Vector2 = a.place-other.place
		if gap.length_squared()>=1.0: continue
		var weight := 1.0-gap.length()
		push += gap.normalized()*weight*1.65
		if gap.dot(aim)<-.24: push += aim.orthogonal()*weight*2.35
	return (aim+push).normalized()
