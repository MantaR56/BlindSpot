extends RefCounted
const Caps = preload("res://src/keycaps.gd")

const Stream = preload("res://src/audience.gd")
const Aim = preload("res://src/aim.gd")
var saved := []
var joints := {}
var camera_pose:Transform3D
var fov:float
var saved_traces:int
var follow := true
var pitch := -.29
var yaw := 0.0
var distance := 3.8
var dragging := false
var previous := -INF
var dot := Vector3.INF

func enter(game,review) -> void:
	camera_pose = game.camera.transform
	fov = game.camera.fov
	saved_traces = game.house.trace_mask
	game.camera.fov = 63
	game.house.facade(game.camera,false)
	for a in game.people:
		var b = a.body
		saved.append([a.transform,a.action,a.phase,a.hub,b.transform,b.visible,b.clock,b.sitting,
			b.action_time,b.sip_time,b.cough_time,b.coughing,b.last_action])
		for joint in [b.torso,b.head,b.glass]+b.legs+b.knees+b.ankles+b.arms+b.elbows:
			joints[joint] = joint.transform
		b.visible = true
	follow = true
	previous = -INF
	yaw = game.people[review.spy].body.rotation.y
	update(game,review,0.0)

func leave(game) -> void:
	if saved.is_empty(): return
	game.camera.transform = camera_pose
	game.camera.fov = fov
	game.house.facade(game.camera,game.scope!=null and not game.duel.config.mode)
	game.house.apply_traces(saved_traces)
	for i in saved.size():
		var a = game.people[i]
		var b = a.body
		var state:Array = saved[i]
		a.transform = state[0]
		a.action = state[1]
		a.phase = state[2]
		a.hub = state[3]
		b.transform = state[4]
		b.visible = state[5]
		b.clock = state[6]
		b.sitting = state[7]
		b.action_time = state[8]
		b.sip_time = state[9]
		b.cough_time = state[10]
		b.coughing = state[11]
		b.last_action = state[12]
		if b.prop: b.prop.hide()
		b.animate(a.phase,a.get_real_velocity().length(),b.last_action,0.0)
	for joint in joints: joint.transform = joints[joint]
	joints.clear()
	saved.clear()
	dragging = false

func apply_frame(game,r) -> void:
	var i:int = r.row()
	var j := mini(i+1,r.times.size()-1)
	var w := clampf((r.cursor-r.times[i])/maxf(.001,r.times[j]-r.times[i]),0,1)
	var p:PackedByteArray = r.poses[i]
	var q:PackedByteArray = r.poses[j]
	dot = r.aims[i]
	if dot.is_finite() and r.aims[j].is_finite(): dot = dot.lerp(r.aims[j],w)
	game.house.apply_traces(p.decode_u16(10))
	var jump:bool = r.cursor<previous or r.cursor-previous>.2
	for k in game.people.size():
		var a = game.people[k]
		var pos:Vector2 = r.frames[i][k].lerp(r.frames[j][k],w)
		a.position = Vector3(pos.x,0,pos.y)
		var off:int = Stream.HEADER+k*Stream.ROW
		var b = a.body
		b.rotation.y = lerp_angle(p.decode_s16(off+4)*.0001,q.decode_s16(off+4)*.0001,w)
		a.phase = lerp_angle(p.decode_u16(off+6)*.0001,q.decode_u16(off+6)*.0001,w)
		a.action = Stream.ACTS[p[off+9]]
		a.hub = p[off+13]-1
		var delta:float = r.cursor-previous
		if jump:
			# Recover the gesture's local clock on seeks, without triggering audio.
			var start := i
			while start>0 and i-start<32 and r.poses[start-1][off+9]==p[off+9]: start-=1
			var age:float = r.cursor-r.times[start]+.08
			delta = .45
			b.last_action = a.action
			if b.prop: b.prop.hide()
			b.action_time = age-delta
			b.sip_time = age-delta
			b.cough_time = age-delta
		elif a.action!=b.last_action:
			b.cough_time = 0.0
		b.coughing = a.action.ends_with("cough")
		b.clock = a.appearance*2.4+r.cursor-delta
		b.animate(a.phase,lerpf(p[off+8],q[off+8],w)*.01,a.action,delta)
	preload("res://src/actor.gd").face_speakers(game.people,.45 if jump else r.cursor-previous)
	previous = r.cursor

func update(game,review,dt:float) -> void:
	if saved.is_empty(): return
	if review.cursor!=previous: apply_frame(game,review)
	var camera:Camera3D = game.camera
	var spy = game.people[review.spy]
	spy.body.visible = true
	camera.rotation = Vector3(pitch,yaw,0)
	if follow:
		var focus:Vector3 = spy.position+Vector3.UP*(1.45-.38*spy.body.sitting)
		var back := camera.basis.z
		var query := PhysicsRayQueryParameters3D.create(focus,focus+back*(distance+.18),1|8)
		var hit:Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		var arm := distance if hit.is_empty() else maxf(.08,focus.distance_to(hit.position)-.18)
		camera.position = focus+back*arm
		spy.body.visible = arm>.6
	else:
		var axes:Vector2 = game.movement()
		var rise := float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
		var direction := camera.basis*Vector3(axes.x,0,axes.y)+Vector3.UP*rise
		var speed := 10.0 if Input.is_key_pressed(KEY_SHIFT) else 4.5
		camera.position = (camera.position+direction.normalized()*speed*minf(dt,.1)).clamp(Vector3(-20,.23,-16),Vector3(20,3.8,24))
	game.house.facade(camera,not follow)
	game.hud.queue_redraw()

func bar(size:Vector2) -> Rect2:
	var width := minf(870,size.x-60)
	return Rect2((size.x-width)*.5,size.y-64,width,6)

func input(game,e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode==KEY_F or e.keycode==KEY_F):
		follow = not follow
		game.camera.fov = 63
	if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		yaw -= e.screen_relative.x*.004
		pitch = clampf(pitch-e.screen_relative.y*.004,-1.45,1.45)
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		var track := bar(game.hud.size)
		if e is InputEventMouseButton:
			if e.button_index==MOUSE_BUTTON_LEFT:
				dragging = e.pressed and track.grow(10).has_point(e.position)
			if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				var step := 1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
				if follow: distance = clampf(distance+step*.45,.8,8.0)
				else: game.camera.fov = clampf(game.camera.fov+step*4,25,85)
		if dragging:
			var r = game.review
			r.seek(lerpf(r.times[0],r.times[-1],(e.position.x-track.position.x)/track.size.x))

func draw(hud,r) -> void:
	Aim.draw(hud,hud.sim.camera,dot)
	if not r.status.is_empty(): hud.center(46,r.status,hud.MINT,16)
	var track := bar(hud.size)
	var x := track.position.x
	var y := track.position.y
	var fraction:float = (float(r.cursor)-r.times[0])/maxf(.001,r.times[-1]-r.times[0])
	hud.draw_rect(Rect2(x-18,y-39,track.size.x+36,88),hud.PANEL)
	var mode := "За шпионом" if follow else "Свободная камера"
	Caps.row(hud,x,y-14,[["",mode],["F","Сменить"]],hud.GOLD,15)
	if not r.events.is_empty():
		hud.center(y-14,r.events[r.event_row()][1],hud.LIGHT,15)
	hud.line_at(track.end.x-172,y-14,("▶  " if r.playing else "Ⅱ  ")+r.stamp(r.cursor)+"   /   "+r.stamp(r.times[-1]),hud.MINT,16)
	hud.draw_rect(track,Color("405666"))
	hud.draw_rect(Rect2(track.position,Vector2(track.size.x*fraction,6)),hud.MINT)
	hud.draw_circle(Vector2(x+track.size.x*fraction,y+3),6,hud.GOLD)
	var hint := [["Колесо","Дистанция"]] if follow else [["WASD","Полёт"],["Q E","Высота"]]
	Caps.row(hud,hud.size.x*.5,y+33,[["ПКМ","Обзор"]]+hint+[["Пробел","Пуск / пауза"],["← →","5 с"],["V","План"],["Esc","Выход"]],hud.MUTED,13,HORIZONTAL_ALIGNMENT_CENTER)
