extends Node3D
# Conversation state is public. Joined and nearest are local controls only.
const Actor = preload("res://src/actor.gd")
var approach := -1
var destination := Vector2.ZERO
var remaining := 0.0
var joined := -1
var nearest := -1
var active := {}
var rings: Array[MeshInstance3D] = []
var enabled := true
var chair_near := -1
var members := {}
var owners := [-1,-1]
var welcomed := {}
var speakers := {}
var turns := {}
const TURN := 2.35

func setup(house) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/conversation.gdshader")
	for pos in house.circles:
		var ring := MeshInstance3D.new()
		var disc := PlaneMesh.new()
		disc.size = Vector2.ONE*(3.28 if pos==house.targets[5] else 2.98)
		disc.material = material
		ring.mesh = disc
		ring.position = Vector3(pos.x,.028,pos.y)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		ring.hide()
		rings.append(ring)

func reset() -> void:
	active.clear()
	welcomed.clear()
	speakers.clear()
	turns.clear()
	members.clear()
	nearest = -1
	leave()
	chair_near = -1
	owners.fill(-1)
	for ring in rings: ring.hide()

func leave() -> void:
	joined = -1
	approach = -1

func toggle(game) -> void:
	if joined>=0 or approach>=0:
		leave()
		return
	if nearest<0 or not members.has(nearest): return
	# Allow the walk-in and several replies even at the end of a guest's visit.
	# Each seat visit gets this extension once, regardless of repeated toggles.
	var until_departure := 2.0+4*TURN
	for guest in members[nearest]:
		if guest==game.player or welcomed.has(guest.pid) or guest.rest<=0: continue
		welcomed[guest.pid] = guest.seat
		guest.rest = maxf(guest.rest,until_departure)
		until_departure = guest.rest+1.25
	var center:Vector2 = game.house.circles[nearest]
	var from:Vector2 = game.player.place
	# Prefer a free gap on the player's side. Never cross an occupied slot.
	var best := INF
	for i in 24:
		var candidate := center+Vector2.from_angle(i*TAU/24.)*1.12
		if not game.house.clear_segment(from,candidate,true): continue
		var distance := from.distance_to(candidate)
		if distance>=best: continue
		var free := true
		for other in game.people:
			if other==game.player: continue
			var closest := Geometry2D.get_closest_point_to_segment(other.place,from,candidate)
			if other.place.distance_to(candidate)<.70 or other.place.distance_to(closest)<.605:
				free = false
				break
		if free:
			destination = candidate
			best = distance
	if best<.23 or best==INF: joined = nearest
	else:
		approach = nearest
		remaining = 2.0

func walk_in(game,dt:float) -> Vector2:
	remaining -= dt
	var gap:Vector2 = destination-game.player.place
	if gap.length()<.22 or remaining<=0:
		joined = approach
		approach = -1
		return Vector2.ZERO
	return gap.normalized()*clampf(gap.length()*1.7,.35,1.)

func seat(a:Actor,house,index:int) -> void:
	if owners[index]>=0: return
	owners[index] = a.pid
	a.chair = index
	a.velocity = Vector3.ZERO
	var p:Vector2 = house.chairs[index]
	var target := Vector3(p.x,0,p.y)
	if a.pid!=5: a.body.position += a.position-target
	a.position = target
	a.turn(house.targets[5]-p,1.0)
	a.action = "sit"
	a.hub = -1
	a.rise = p-Vector2(0,.82)
	joined = -1 if a.pid==0 else joined

func stand(a:Actor,house,people:Array) -> bool:
	if a.chair<0: return true
	# Leave toward the aisle. Never displace a guest already crossing it.
	var side := signf(a.place.x-house.targets[5].x)
	for offset in [Vector2.ZERO,Vector2(.68*side,0),Vector2(.86*side,.82),Vector2(-.43*side,-.39)]:
		var at:Vector2 = a.rise+offset
		var free := true
		for other in people:
			if other!=a and other.place.distance_squared_to(at)<.41:
				free = false
				break
		if not free: continue
		owners[a.chair] = -1
		a.chair = -1
		a.hub = -1
		a.action = "idle"
		var target := Vector3(at.x,0,at.y)
		a.body.position += a.position-target
		a.position = target
		a.release(house)
		return true
	return false

func visit(game,a:Actor,dt:float) -> void:
	if a.chair>=0:
		if a.pid==5: return
		a.rest-=dt
		if a.rest<=0: stand(a,game.house,game.people)
		return
	if a.rest<=0 or a.seat<0: return
	var s:Dictionary = game.house.seats[a.seat]
	if s.action!="visit": return
	var index := 0 if s.p.x< -9.5 else 1
	if owners[index]!=-1 or a.place.distance_to(game.house.chairs[index])>1.86:
		a.release(game.house)
	else:
		seat(a,game.house,index)
		a.rest = 7.5

func prepare(game,dt:float) -> void:
	var house = game.house
	var player:Actor = game.player
	house.occupied_hubs.clear()
	members.clear()
	nearest = -1
	chair_near = -1
	var radius := 2.12
	for a in game.people:
		if welcomed.has(a.pid) and (a.seat!=welcomed[a.pid] or a.rest<=0):
			welcomed.erase(a.pid)
		a.hub = -1
		a.voice = ""
		if a!=player: visit(game,a,dt)
		if a.chair>=0:
			if a==player and (game.run.active>=0 or game.run.cough_left>0 or game.cover_time>0): continue
			a.hub = house.circles.size()-1
		elif a!=player or game.pilot>0:
			if a.seat<0 or a.rest<=0: continue
			var s:Dictionary = house.seats[a.seat]
			if s.action!="talk" or a.place.distance_to(s.face)>1.58: continue
			a.hub = house.circles.find(s.face)
			house.occupied_hubs[s.face] = true
		if a.hub<0: continue
		if not members.has(a.hub): members[a.hub] = []
		members[a.hub].append(a)
	if player.chair<0 and game.pilot<=0:
		for i in house.chairs.size():
			var p:Vector2 = house.chairs[i]
			if owners[i]<0 and player.place.distance_to(p)<1.36 and player.place.y<=p.y+.55 and absf(player.place.x+9.5)>.68:
				chair_near = i
		for i in members:
			if i==house.circles.size()-1: continue
			var p:Vector2 = house.circles[i]
			var dist := player.place.distance_to(p)
			if dist<radius and house.zone(p)==house.zone(player.place) and house.clear_segment(player.place,p,true):
				nearest = i
				radius = dist
	if approach>=0 and (not members.has(approach) or game.run.active>=0 or game.run.cough_left>0): leave()
	if joined>=0:
		if joined!=nearest or game.run.active>=0 or game.run.cough_left>0: joined = -1
		else:
			player.hub = joined
			members[joined].append(player)
	for i in speakers.keys():
		if not members.has(i) or members[i].size()<2:
			speakers.erase(i)
			turns.erase(i)
	for i in members:
		var group:Array = members[i]
		if group.size()<2:
			group[0].hub = -1
			continue
		# Keep the current speaker's turn when someone enters or leaves.
		var turn := int(game.run.elapsed/TURN)
		var speaker := group.find(speakers.get(i))
		if speaker<0: speaker = (turn+i)%group.size()
		elif turns[i]!=turn: speaker = (speaker+1)%group.size()
		speakers[i] = group[speaker]
		turns[i] = turn
		for j in group.size():
			group[j].voice = "talk" if j==speaker else "listen"

func display(game) -> void:
	active.clear()
	var counts := {}
	for a in game.people:
		if a.hub>=0: counts[a.hub] = counts.get(a.hub,0)+1
	for i in rings.size():
		if counts.get(i,0)>=2: active[game.house.circles[i]] = counts[i]
		rings[i].visible = enabled and counts.get(i,0)>=2 and not (game.viewer and game.viewer.hide_ui)

func draw_speakers(hud,game) -> void:
	if not enabled or (game.viewer and game.viewer.hide_ui): return
	var camera:Camera3D = game.camera
	for a in game.people:
		if a.hub<0 or a.action not in ["talk","sit_talk"] or not a.body.visible: continue
		var pos:Vector3 = a.position+a.body.position+Vector3.UP*(1.60 if a.seated else 2.03)
		if not camera.is_position_in_frustum(pos) or camera.position.distance_squared_to(pos)>256: continue
		var ray := PhysicsRayQueryParameters3D.create(camera.position,pos,1|8,game.house.facade_exclude if game.scope else [])
		if not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		var pt := camera.unproject_position(pos).round()
		if game.scope and game.scope.marks.has(a.pid): pt.x += 30
		var ink := Color("0c1929ef")
		hud.draw_circle(pt,15,ink)
		hud.draw_circle(pt,14,hud.MINT,false,1.4,true)
		hud.draw_colored_polygon(PackedVector2Array([pt+Vector2(-5,13),pt+Vector2(5,13),pt+Vector2(0,19)]),hud.MINT)
		for j in 3:
			var bar := 2.5+absf(sin(Time.get_ticks_msec()*.006+j*1.1))*4.2
			var x := pt.x+5*(j-1)
			hud.draw_line(Vector2(x,pt.y-bar),Vector2(x,pt.y+bar),hud.MINT,2.4,true)
