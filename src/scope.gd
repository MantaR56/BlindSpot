extends RefCounted
const Caps = preload("res://src/keycaps.gd")

const Outlines = preload("res://src/outlines.gd")
const HOLD := .85
const ARC := 2.0*PI
const SIDE := 26.0+ARC
const BASE := 58.0
const GOLD := Color("ffcb80")
const INK := Color("0d192bf0")
const LIGHT := Color("fff4db")
const MINT := Color("83dbc3")
const CORAL := Color("ff9370")
var velocity := 0.0
var track := 3.0
var height := 3.0
var optics := false
var magnification := 1.0
var outlines := Outlines.new()
var aim := -1
var journal := preload("res://src/observations.gd").new()
var marks := {}
var cleared := {}
var suspects := preload("res://src/suspects.gd").new()
var numbers := []

func number(id:int) -> int:
	return id+1 if numbers.is_empty() else numbers[id]

var accusing := -1
var elapsed := 0.0
var released := true
var notice := 0.0
var tries := 0

func setup(game) -> void:
	outlines.setup(game)
	suspects.setup(game)
	start_view(game)

func start_view(game) -> void:
	game.camera.fov = BASE
	recenter(game)
	game.yaw -= .25
	move(game,0,0)

func close(game) -> void:
	outlines.clear_all(game)
	suspects.clear_all(game)
	game.house.facade(game.camera,false)

# Each side consists of 26 m of straight track and a 4 m radius quarter circle.
func turn() -> float:
	var t := fposmod(track+13.0,SIDE*4.0)
	# Spread each turn across the approach and exit. The tangent at
	# both endpoints is zero and the peak yaw rate is less than half.
	var mid := 26.0+ARC*.5
	var side := floorf((t-mid+SIDE*.5)/SIDE)
	var offset := t-mid-side*SIDE
	return (side+smoothstep(-12.0,12.0,offset))*PI*.5

func facade(_game) -> String:
	return ["Северный фасад","Западный фасад","Южный фасад","Восточный фасад"][posmod(roundi(turn()/(PI*.5)),4)]

func recenter(game) -> void:
	game.yaw = PI+turn()
	game.pitch = -.16
	move(game,0,0)
	aim = -1
	cancel()

func move(game,along:float,rise:float) -> void:
	var old := turn()
	track = fposmod(track+along,SIDE*4.0)
	height = clampf(height+rise,1.65,4.1)
	var t := fposmod(track+13.0,SIDE*4.0)
	var u := fmod(t,SIDE)
	var p := Vector3(13-minf(u,26),height,-13)
	p += Vector3.FORWARD.rotated(Vector3.UP,maxf(0,u-26)/4)*4
	game.camera.position = Vector3(0,0,4)+p.rotated(Vector3.UP,floorf(t/SIDE)*PI*.5)
	var base := PI+turn()
	game.yaw = base+clampf(wrapf(game.yaw-PI-old,-PI,PI),-1.22,1.22)
	game.pitch = clampf(game.pitch,-1.15,.22)
	game.camera.rotation = Vector3(game.pitch,game.yaw,0)
	game.house.facade(game.camera)

func update(game,dt:float) -> void:
	var plan := Input.is_physical_key_pressed(KEY_TAB)
	if not game.paused and not plan and not journal.opened and game.duel.interview<0:
		var keys = game.controls
		var dx := int(keys.down(1))-int(keys.down(0))
		var zoom := int(keys.down(2))-int(keys.down(3))
		if zoom!=0:
			var was := optics
			magnification = clampf(magnification+zoom*dt*3.25,1.0,6.0)
			optics = magnification>1.001
			if was!=optics: game.audio.play("focus",1.0 if optics else .71)
		var speed := 14.0 if keys.down(4) else (3.0 if optics else 7.5)
		velocity = lerpf(velocity,dx*speed,1.0-exp(-14*dt))
		move(game,dt*velocity,0)
		var target := rad_to_deg(2*atan(tan(deg_to_rad(BASE*.5))/magnification)) if optics else BASE
		game.camera.fov = lerpf(game.camera.fov,target,1-exp(-20*dt))
		tick(game,dt,not game.security_panel.opened and keys.down(7))
	else:
		velocity = 0.0
		journal.observe(game,-1,0)
		cancel()
		aim = -1
	var visible_marks := marks
	if game.duel.report_id>=0 and game.duel.report_left>0:
		visible_marks = marks.duplicate()
		visible_marks[game.duel.report_id] = true
	outlines.sync(game,visible_marks,aim)
	suspects.sync(game,marks,cleared)

func cancel() -> void:
	elapsed = 0.0
	accusing = -1
	released = false

func handle(game,e:InputEvent) -> void:
	if Input.is_physical_key_pressed(KEY_TAB) or game.duel.interview>=0: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F10:
		if game.duel.warmup<=0 and game.duel.calls_left>0:
			aim = pick(game)
			if aim>=0:
				cancel()
				game.duel.call_guest(aim)
		return
	var code:int = game.controls.code(e)
	if code==-MOUSE_BUTTON_WHEEL_UP: suspects.page(-1)
	if code==-MOUSE_BUTTON_WHEEL_DOWN: suspects.page(1)
	match game.controls.keys.find(code):
		5,6:
			# Keep strict selection for accusations, interviews and journal dwell.
			aim = pick(game)
			if aim<0: aim = pick(game,true)
			if aim<0: return
			var highlight:bool = game.controls.keys[5]==code
			var set_here := marks if highlight else cleared
			var remove_here := cleared if highlight else marks
			remove_here.erase(aim)
			if set_here.has(aim): set_here.erase(aim)
			else: set_here[aim] = true
			var label := "Под наблюдением" if highlight else "Вне подозрений"
			journal.record(game,aim,label if set_here.has(aim) else "Метка снята")
		8:
			if marks or cleared: journal.record(game,-1,"Сброс всех меток")
			marks.clear()
			cleared.clear()
		9: recenter(game)

func visible_at(game,p:Vector3) -> bool:
	if not game.camera.is_position_in_frustum(p): return false
	var ray := PhysicsRayQueryParameters3D.create(game.camera.position,p,1|8,game.house.facade_exclude)
	return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func pick(game,assist:=false) -> int:
	var camera:Camera3D = game.camera
	var nearest := INF
	var choice := -1
	var center:Vector2 = game.hud.size*.5
	for i in game.people.size():
		var a = game.people[i]
		var p:Vector3 = a.position
		if camera.is_position_behind(p): continue
		var distance := camera.position.distance_to(p)
		if not assist and distance>=nearest: continue
		var low:Vector3 = p+Vector3.UP*(.61 if a.seated else .22)
		var high:Vector3 = p+Vector3.UP*(1.32 if a.seated else 1.72)
		var start := camera.unproject_position(low)
		var end := camera.unproject_position(high)
		var hit := Geometry2D.get_closest_point_to_segment(center,start,end)
		var radius := maxf(4,start.distance_to(end)*.225/(high.y-low.y))
		var pixels := center.distance_to(hit)
		if assist:
			# Small distant silhouettes get a limited margin in screen space.
			var margin := clampf(center.y/36.,6.,18.)*smoothstep(8.,18.,distance)
			if pixels>radius+margin or pixels>=nearest: continue
		elif pixels>radius: continue
		var weight := clampf((start.y-hit.y)/maxf(1,start.y-end.y),0,1)
		if visible_at(game,low.lerp(high,weight)):
			choice = i
			nearest = pixels if assist else distance
	return choice
func tick(game,dt:float,hold:bool) -> void:
	if game.duel.interview>=0:
		cancel()
		return
	if tries>game.duel.attempts_left: notice = 2.4
	tries = game.duel.attempts_left
	notice = maxf(0.0,notice-dt)
	aim = pick(game)
	journal.observe(game,aim,dt)
	if game.duel.warmup>0:
		cancel()
		return
	if not hold:
		cancel()
		released = true
		return
	if released and aim>=0:
		accusing = aim
		released = false
	if aim<0 or aim!=accusing:
		cancel()
		return
	elapsed += dt
	if elapsed>=HOLD:
		game.audio.play("release",.67)
		journal.record(game,accusing,"Обвинение")
		game.duel.accuse(accusing)
		cancel()

func stroke(hud,a:Vector2,b:Vector2,tint:Color,width:=1.25) -> void:
	hud.draw_line(a,b,INK,width+2,true)
	hud.draw_line(a,b,tint,width,true)

func reticle(hud,c:Vector2) -> void:
	var tint := MINT if aim>=0 else LIGHT
	var radius := c.y*.87
	if optics:
		# Soft rim leaves peripheral motion visible outside the calibrated lens.
		for i in 12:
			var w := radius*.022
			hud.draw_arc(c,radius+w*(i+.5),0,TAU,180,Color(.012,.026,.057,.06+i*.052),w+.6,true)
		var outer := radius*1.264
		var far := c.length()
		hud.draw_arc(c,(far+outer)*.5,0,TAU,192,Color(.012,.026,.057,.69),far-outer+1,true)
		hud.draw_arc(c,radius,0,TAU,192,INK,5,true)
		hud.draw_arc(c,radius-1,0,TAU,192,GOLD,1,true)
		for i in 72:
			var v := Vector2.RIGHT.rotated(i*TAU/72)
			hud.draw_line(c+v*(radius-4),c+v*(radius-(15 if i%3==0 else 8)),GOLD,1,true)
	for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		if optics:
			stroke(hud,c+v*9,c+v*(radius-19),tint,1)
			stroke(hud,c+v*(radius*.68),c+v*(radius-18),GOLD,3)
			for j in range(1,8):
				var mid:Vector2 = c+v*(radius*.079*j)
				var d:Vector2 = v.orthogonal()*(6 if j%2==0 else 3)
				stroke(hud,mid-d,mid+d,tint,1)
		else:
			stroke(hud,c+v*8,c+v*24,tint,1.5)
			hud.draw_arc(c,32,v.angle()-.24,v.angle()+.24,14,GOLD,1.6,true)
	hud.draw_circle(c,3,INK,true,-1,true)
	hud.draw_circle(c,1.8,CORAL if aim<0 else MINT,true,-1,true)
	if elapsed>0: hud.draw_arc(c,37,-PI/2,-PI/2+TAU*elapsed/HOLD,64,CORAL,4,true)

func draw(hud,game) -> void:
	var c:Vector2 = hud.size*.5
	reticle(hud,c)
	var reported:int = game.duel.report_id
	if reported>=0 and reported<game.people.size() and game.duel.report_left>0:
		var head:Vector3 = game.people[reported].position+Vector3.UP*(1.72 if game.people[reported].seated else 2.08)
		if game.camera.is_position_in_frustum(head):
			var pin:Vector2 = game.camera.unproject_position(head)
			hud.draw_colored_polygon(PackedVector2Array([pin+Vector2(-8,-11),pin+Vector2(8,-11),pin]),CORAL)
		var message := "Сигнал персонала    ·    %.1f с" % game.duel.report_left
		hud.draw_rect(Rect2(c.x-144,103,288,34),INK)
		hud.line_at(c.x-124,126,message,GOLD,16)
	hud.draw_rect(Rect2(24,22,280,86),INK)
	hud.draw_rect(Rect2(24,22,3,86),GOLD)
	hud.line_at(44,49,"С Н А Й П Е Р      /      %.1f×" % (tan(deg_to_rad(BASE*.5))/tan(deg_to_rad(game.camera.fov*.5))),GOLD,14)
	hud.line_at(44,87,facade(game),LIGHT,21)
	var keys = game.controls
	hud.draw_rect(Rect2(hud.size.x-260,22,236,74),INK)
	hud.line_at(hud.size.x-242,51,"Попытки    %d / %d" % [game.duel.attempts_left,game.duel.config.attempts],MINT,17)
	Caps.row(hud,hud.size.x-242,79,[[keys.label(8),"Очистить отметки"]],GOLD)
	for id in marks:
		var head:Vector3 = game.people[id].position+Vector3.UP*(1.72 if game.people[id].seated else 2.08)
		if not game.camera.is_position_in_frustum(head): continue
		var pt:Vector2 = game.camera.unproject_position(head)
		if (pt.x<232 and pt.y<177+60*mini(marks.size(),5)) or pt.y<106 or pt.y>hud.size.y-90 or pt.distance_to(c)<44: continue
		hud.draw_circle(pt,13,INK)
		hud.draw_arc(pt,13,0,TAU,32,GOLD,1,true)
		hud.line_at(pt.x-8,pt.y+5,"%02d" % number(id),GOLD,13)
	if aim>=0:
		hud.draw_rect(Rect2(c+Vector2(34,31),Vector2(60,25)),INK)
		hud.line_at(c.x+44,c.y+49,"№ %02d" % number(aim),GOLD if marks.has(aim) else MINT,14)
	if notice>0:
		hud.draw_rect(Rect2(c.x-200,102,400,40),INK)
		hud.center(128,"Ошибка. Это был гость.",CORAL,16)
	suspects.draw(hud,game)
	if journal.opened:
		journal.draw(hud,self)
		return
	if elapsed>0:
		hud.prompts([[keys.label(7),"Удерживай для обвинения"]],0,CORAL,elapsed/HOLD)
	elif aim>=0:
		var options := [[keys.label(5),"Снять метку" if marks.has(aim) else "Отметить"],[keys.label(6),"Вернуть" if cleared.has(aim) else "Вне подозрений"]]
		if game.duel.warmup<=0:
			if game.duel.calls_left>0: options.append(["F10","Допрос · %d" % game.duel.calls_left])
			options.append([keys.label(7),"Обвинить"])
		hud.prompts(options)
	else:
		hud.prompts([[keys.pair(0),"Фасад"],[keys.pair(2),"Зум"],["Tab","План"],["F2","Журнал"]])
