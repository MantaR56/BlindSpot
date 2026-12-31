extends RefCounted
const Caps = preload("res://src/keycaps.gd")

# A single live view reuses the observer's camera and the public guest replicas.
# PTZ controls rotate around fixed mounts. No second viewport or hidden feeds.
const ROOMS := ["Галерея","Бар","Библиотека","Зимний сад","Музыкальный зал","Салон"]
const MOUNTS := [
	Vector3(5.47,4.14,1.9), Vector3(-6.48,4.16,.22), Vector3(6.48,4.13,1.94),
	Vector3(5.38,4.1,10.64), Vector3(6.47,4.16,9.54), Vector3(-6.47,4.16,9.54)
]
const LOOK := [
	Vector3(.1,1.15,1.62), Vector3(-10.2,1.15,.22), Vector3(10.65,1.05,1.99),
	Vector3(-.72,1.1,13.55), Vector3(10.14,1.02,13.78), Vector3(-9.96,1.02,13.39)
]
const INK := Color("091722f7")
const EDGE := Color("557277")
const SENSOR_FOV := [71.,83.,74.,71.,71.,71.]
const MAX_ZOOM := 3.0
var opened := false
var feed := 0
var _angles: Array[Vector2] = []
var _zoom: Array[float] = []
var _saved_fov := 63.0
var _saved_pose := Transform3D.IDENTITY

func _init() -> void:
	for i in MOUNTS.size():
		_angles.append(Vector2.ZERO)
		_zoom.append(1.0)

func close(game) -> void:
	if not opened: return
	opened = false
	game.camera.fov = _saved_fov
	game.camera.transform = _saved_pose
	game.scope.cancel()

func handle(game,e:InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		var key:int = e.physical_keycode if e.physical_keycode else e.keycode
		if key==KEY_T or (opened and key==KEY_ESCAPE):
			if opened:
				close(game)
			else:
				_saved_pose = game.camera.transform
				_saved_fov = game.camera.fov
				game.scope.cancel()
				game.security_panel.opened = false
				opened = true
				update(game,0)
			return true
		if not opened: return false
		if key>=KEY_KP_1 and key<=KEY_KP_6: key = KEY_1+key-KEY_KP_1
		if key>=KEY_1 and key<=KEY_6:
			feed = key-KEY_1
			update(game,0)
	if not opened: return false
	if e is InputEventMouseMotion:
		var move:Vector2 = e.screen_relative*game.settings.sensitivity*.000026/_zoom[feed]
		_angles[feed] = (_angles[feed]-move).clamp(Vector2(-1.25,-.85),Vector2(1.25,.78))
		update(game,0)
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return false
		if e.pressed:
			match e.button_index:
				MOUSE_BUTTON_WHEEL_UP: _zoom[feed] = minf(MAX_ZOOM,_zoom[feed]+.25)
				MOUSE_BUTTON_WHEEL_DOWN: _zoom[feed] = maxf(1.0,_zoom[feed]-.25)
				MOUSE_BUTTON_MIDDLE:
					_angles[feed] = Vector2.ZERO
					_zoom[feed] = 1.0
			update(game,0)
	return true

func update(game,_dt:float) -> void:
	if not opened: return
	var camera:Camera3D = game.camera
	camera.position = MOUNTS[feed]
	var forward:Vector3 = (LOOK[feed]-camera.position).normalized()
	camera.rotation = Vector3(clampf(asin(forward.y)+_angles[feed].y,-1.47,.05),atan2(-forward.x,-forward.z)+_angles[feed].x,0)
	camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(SENSOR_FOV[feed]*.5))/_zoom[feed]))
	game.house.facade(camera,false)

func draw(hud,game) -> void:
	if not opened: return
	var w:float = hud.size.x
	var h:float = hud.size.y
	var center:Vector2 = hud.size*.5
	var duel = game.duel
	var remaining:int = ceili(duel.warmup if duel.warmup>0 else (duel.final_left if duel.final_phase else duel.time_left))
	var phase:String = "ОСМОТР" if duel.warmup>0 else ("ПРИКРЫТИЕ" if duel.final_phase else "МАТЧ")
	hud.draw_rect(Rect2(0,0,w,58),INK)
	hud.draw_rect(Rect2(0,h-89,w,89),INK)
	hud.draw_rect(Rect2(0,58,11,h-147),INK)
	hud.draw_rect(Rect2(w-11,58,11,h-147),INK)
	hud.draw_rect(Rect2(11,58,w-22,h-147),EDGE,false,1)
	hud.draw_rect(Rect2(25,15,54,28),hud.GOLD)
	hud.line_at(33,34,"К %02d" % (feed+1),INK,15)
	hud.line_at(93,36,game.house.label(ROOMS[feed]),hud.LIGHT,20)
	hud.center(36,"%s    %02d:%02d" % [phase,remaining/60,remaining%60],hud.CORAL if remaining<=60 else hud.LIGHT,17)
	hud.draw_circle(Vector2(w-272,29),4,hud.MINT)
	hud.line_at(w-259,34,"В ЭФИРЕ",hud.MINT,13)
	hud.line_at(w-169,35,"%.2f×" % _zoom[feed],hud.LIGHT,15)
	hud.draw_line(Vector2(w-99,18),Vector2(w-99,40),EDGE)
	Caps.row(hud,w-81,35,[["T","×"]],hud.GOLD,16)
	# Small framing brackets leave the centre of a distant guest unobstructed.
	var aim:int = game.scope.aim
	for i in 4:
		var dir := Vector2(1 if i%2 else -1,1 if i>=2 else -1)
		var corner := center+dir*15
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			var end:Vector2 = corner-axis*dir*8
			hud.draw_line(corner,end,INK,4)
			hud.draw_line(corner,end,hud.MINT if aim>=0 else hud.LIGHT,1.5)
	hud.draw_circle(center,2,INK)
	hud.draw_circle(center,1,hud.LIGHT)
	if aim>=0:
		hud.draw_rect(Rect2(center+Vector2(24,18),Vector2(66,25)),INK)
		hud.line_at(center.x+34,center.y+36,"№ %02d" % game.scope.number(aim),hud.GOLD if game.scope.marks.has(aim) else hud.MINT,15)
	var step := minf(186.,(w-44)/6.)
	for i in ROOMS.size():
		var x := center.x+step*(i-3)
		var active := feed==i
		hud.draw_rect(Rect2(x+2,h-79,step-4,38),Color("21433f") if active else Color("152837"))
		if active: hud.draw_rect(Rect2(x+2,h-79,step-4,2),hud.MINT)
		Caps.row(hud,x+9,h-54,[[str(i+1),""]],hud.GOLD)
		hud.line_at(x+35,h-54,game.house.label(ROOMS[i]),hud.LIGHT if active else hud.MUTED,14)
	Caps.row(hud,w*.5,h-15,[["Мышь","Обзор"],["Колесо","Зум"],["СКМ","Сброс"],[game.controls.label(5)+" "+game.controls.label(6),"Метки"],["T","Убрать планшет"]],hud.MUTED,14,HORIZONTAL_ALIGNMENT_CENTER)
