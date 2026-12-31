extends "res://src/scope.gd"

# The field officer shares the case journal and interview controls with Scope,
# but can only confront guests in sight and in reach of the actual character.
const REACH := 3.0
const BOOM := 2.45
var tablet := preload("res://src/tablet.gd").new()
var _distance := BOOM
var _near := false

func _agent(game):
	var id:int = game.duel.agent_index
	return game.people[id] if id>=0 and id<game.people.size() else null

func setup(game) -> void:
	suspects.setup(game)
	game.house.facade(game.camera,false)
	start_view(game)

func close(game) -> void:
	tablet.close(game)
	suspects.clear_all(game)
	var officer = _agent(game)
	if officer: officer.body.visible = true

func start_view(game) -> void:
	game.camera.fov = 63
	recenter(game)

func recenter(game) -> void:
	var officer = _agent(game)
	if not officer or tablet.opened: return
	game.yaw = officer.body.rotation.y
	game.pitch = -.105
	_distance = BOOM
	_shoulder(game,officer,0)
	aim = -1
	cancel()

func facade(game) -> String:
	var officer = _agent(game)
	return game.house.label(game.house.zone(officer.place)) if officer else "Особняк"

func _shoulder(game,officer,dt:float) -> void:
	game.pitch = clampf(game.pitch,-.88,.68)
	var focus:Vector3 = officer.position+Vector3.UP*1.52
	var back := Vector3.BACK.rotated(Vector3.RIGHT,game.pitch).rotated(Vector3.UP,game.yaw)
	var boom := back*BOOM+Vector3.RIGHT.rotated(Vector3.UP,game.yaw)*.48
	var arm := boom.normalized()
	var limit := minf(BOOM,1.34/arm.y) if arm.y>0 else BOOM
	var ray := PhysicsRayQueryParameters3D.create(focus,focus+arm*(limit+.25),1|8)
	var hit:Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty(): limit = clampf(focus.distance_to(hit.position)-.25,.04,limit)
	_distance = minf(limit,lerpf(_distance,BOOM,1.0-exp(-11*dt)))
	game.camera.position = focus+arm*_distance
	game.camera.rotation = Vector3(game.pitch,game.yaw,0)
	officer.body.visible = _distance>.72

func _clear(game,a:Vector3,b:Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a,b,1|8)
	return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func visible_at(game,p:Vector3) -> bool:
	return game.camera.is_position_in_frustum(p) and _clear(game,game.camera.position,p)

func _reachable(game,id:int) -> bool:
	if id<0 or tablet.opened: return false
	var officer = _agent(game)
	var guest = game.people[id]
	if not officer or officer==guest or officer.place.distance_to(guest.place)>REACH: return false
	return _clear(game,officer.position+Vector3.UP*1.42,guest.position+Vector3.UP*(1.0 if guest.seated else 1.42))

# Strict picks are used by check documents and F10. A distant guest or one
# seen on CCTV may still be observed or marked, but never challenged remotely.
func pick(game,assist:=false) -> int:
	if not _agent(game) or (not assist and tablet.opened): return -1
	var camera:Camera3D = game.camera
	var center:Vector2 = game.hud.size*.5
	var nearest := INF
	var choice := -1
	for actor in game.people:
		if actor.pid==game.duel.agent_index: continue
		var p:Vector3 = actor.position
		var distance := camera.position.distance_squared_to(p)
		if distance>=nearest: continue
		var low := p+Vector3.UP*(.61 if actor.seated else .22)
		var high := p+Vector3.UP*(1.32 if actor.seated else 1.72)
		if camera.is_position_behind(low) or camera.is_position_behind(high): continue
		var a := camera.unproject_position(low)
		var b := camera.unproject_position(high)
		var hit := Geometry2D.get_closest_point_to_segment(center,a,b)
		if center.distance_to(hit)>maxf(4,a.distance_to(b)*.225/(high.y-low.y)): continue
		var u := clampf((a.y-hit.y)/maxf(1,a.y-b.y),0,1)
		if not visible_at(game,low.lerp(high,u)): continue
		choice = actor.pid
		nearest = distance
	return choice if assist or _reachable(game,choice) else -1

func handle(game,e:InputEvent) -> void:
	if tablet.opened and not e is InputEventMouseButton: return
	super.handle(game,e)

func tick(game,dt:float,hold:bool) -> void:
	if game.duel.interview>=0:
		cancel()
		return
	if tries>game.duel.attempts_left: notice = 2.4
	tries = game.duel.attempts_left
	notice = maxf(0,notice-dt)
	aim = pick(game,true)
	_near = _reachable(game,aim)
	journal.observe(game,aim,dt)
	if not hold or not _near or game.duel.warmup>0:
		cancel()
		released = not hold
		return
	if released:
		accusing = aim
		released = false
	if aim!=accusing:
		cancel()
		return
	elapsed += dt
	if elapsed>=HOLD:
		game.audio.play("release",.67)
		journal.record(game,aim,"Обвинение")
		game.duel.accuse(aim)
		cancel()

func update(game,dt:float) -> void:
	var officer = _agent(game)
	if not officer: return
	if game.paused or game.duel.interview>=0 or journal.opened or Input.is_physical_key_pressed(KEY_TAB):
		cancel()
		journal.observe(game,-1,0)
		aim = -1
		return
	if tablet.opened:
		officer.body.visible = true
		tablet.update(game,dt)
	else:
		_shoulder(game,officer,dt)
	tick(game,dt,not tablet.opened and not game.security_panel.opened and game.controls.down(7))
	suspects.sync(game,marks,cleared)

func _marks(hud,game) -> void:
	for id in marks:
		var actor = game.people[id]
		var head:Vector3 = actor.position+Vector3.UP*(1.24 if actor.seated else 1.59)
		if not visible_at(game,head): continue
		var pos:Vector2 = game.camera.unproject_position(head+Vector3.UP*.43)
		if pos.y<106 or pos.y>hud.size.y-90 or pos.distance_to(hud.size*.5)<46: continue
		if not tablet.opened and pos.x<231 and pos.y<177+60*mini(marks.size(),5): continue
		hud.draw_circle(pos,13,INK)
		hud.draw_arc(pos,13,0,TAU,32,GOLD,1,true)
		hud.line_at(pos.x-8,pos.y+5,"%02d" % number(id),GOLD,13)

func draw(hud,game) -> void:
	if journal.opened:
		journal.draw(hud,self)
		return
	if not _agent(game): return
	_marks(hud,game)
	if tablet.opened: return
	var c:Vector2 = hud.size*.5
	var tint := MINT if _near else (GOLD if aim>=0 else LIGHT)
	hud.draw_circle(c,4,INK)
	hud.draw_circle(c,2,tint)
	for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		stroke(hud,c+v*7,c+v*11,tint)
	if elapsed>0: hud.draw_arc(c,23,-PI/2,-PI/2+TAU*elapsed/HOLD,48,CORAL,3,true)
	hud.draw_rect(Rect2(24,22,280,86),INK)
	hud.draw_rect(Rect2(24,22,3,86),GOLD)
	hud.line_at(44,49,"К О Н Т Р Р А З В Е Д К А",GOLD,14)
	hud.line_at(44,87,facade(game),LIGHT,21)
	hud.draw_rect(Rect2(hud.size.x-260,22,236,74),INK)
	hud.line_at(hud.size.x-242,51,"Попытки    %d / %d" % [game.duel.attempts_left,game.duel.config.attempts],MINT,17)
	Caps.row(hud,hud.size.x-242,79,[["T","Планшет и камеры"]],GOLD)
	if notice>0:
		hud.draw_rect(Rect2(c.x-200,102,400,40),INK)
		hud.center(128,"Ошибка. Это был гость.",CORAL,16)
	# Portraits identify suspects without transmitting their room through walls.
	var row := 0
	for id in suspects.visible_ids:
		var y := 126+row*58
		hud.draw_rect(Rect2(24,y,141,55),INK)
		hud.draw_texture_rect_region(suspects.atlas.get_texture(),Rect2(29,y+2,50,50),Rect2(row*112,0,112,112))
		hud.line_at(89,y+34,"№ %02d" % number(id),MINT if aim==id else GOLD,16)
		row += 1
	var keys = game.controls
	if aim>=0:
		var distance:float = game.people[aim].place.distance_to(_agent(game).place)
		hud.draw_rect(Rect2(c+Vector2(23,24),Vector2(121,26)),INK)
		hud.line_at(c.x+32,c.y+42,"№ %02d   ·   %.1f м" % [number(aim),distance],tint,14)
		if elapsed>0:
			hud.prompts([[keys.label(7),"Удерживай для обвинения"]],0,CORAL,elapsed/HOLD)
			return
		var options := [[keys.label(5),"Снять метку" if marks.has(aim) else "Отметить"],[keys.label(6),"Вернуть" if cleared.has(aim) else "Вне подозрений"]]
		if game.duel.warmup<=0:
			if _near:
				if game.duel.calls_left>0: options.append(["F10","Допрос · %d" % game.duel.calls_left])
				options.append([keys.label(7),"Обвинить"])
			else: options.append(["","Подойди ближе · до 3 м"])
		hud.prompts(options)
	else:
		hud.prompts([["WASD","Ходьба"],["T","Планшет"],["Tab","План"],["F2","Журнал"]])
