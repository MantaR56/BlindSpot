extends RefCounted
const Caps = preload("res://src/keycaps.gd")

# A fixed-scale drawing in metres, with each public marker projected from
# the same world coordinates as the room floor. North is the negative Z axis.
const PAPER := Color("0a1a27")
const NIGHT := Color("06141e")
const GOLD := Color("f6c477")
const BRASS := Color("a98958")
const IVORY := Color("fff1d2")
const MINT := Color("7ae3c6")
const MUTED := Color("a6c1ca")
const GLASS := Color("74b4c8")
const CORAL := Color("ed987e")
const FINE := Color("ffcd802f")
const FRAME := Vector2(1060,680)
const O := Vector2(336,250)
const PX := 22.0
const SIDE := 680
# Snipers see four extra metres outside each side of the floor.
const OVERVIEW := 16.0 / PX
const ESTATE_CENTER := O + Vector2(0,4)*PX
const OVERVIEW_CENTER := Vector2(336,338)
const ROOMS := [
	["Бар",Rect2(-13,-9,7,18),Vector2(-9.5,1.52),"27303e"],
	["Галерея",Rect2(-6,-9,12,18),Vector2(0,-6.27),"1e3541"],
	["Библиотека",Rect2(6,-3.5,7,12.5),Vector2(9.5,-.87),"27303e"],
	["Архив",Rect2(6,-9,7,5.5),Vector2(9.5,-6.05),"392631"],
	["Салон",Rect2(-13,9,7,8),Vector2(-9.5,12.81),"302a3b"],
	["Зимний сад",Rect2(-6,9,12,8),Vector2(0,10.72),"153c3e"],
	["Музыкальный зал",Rect2(6,9,7,8),Vector2(9.5,13.35),"1b3046"]
]
var house
var terrace := false
var canvas:Control
var font:Font

static func draw(hud,sim) -> void:
	var plan := new()
	plan.house = sim.house
	plan.terrace = sim.house.terrace
	plan.canvas = hud
	plan.font = hud.font
	plan.render(sim)

func at(x:float,z:float) -> Vector2:
	return O+Vector2(x,z)*PX

func text(x:float,y:float,s:String,px:int,tint:Color,width:float=-1,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	canvas.draw_string(font,Vector2(x,y).round(),s,align,width,px,tint)

func line(a:Vector2,b:Vector2,color:Color,w:=1.) -> void:
	canvas.draw_line(a,b,color,w,true)

func dot(p:Vector2,r:float,c:Color) -> void:
	canvas.draw_circle(p,r,c,true,-1,true)

func ring(p:Vector2,r:float,c:Color,w:=1.) -> void:
	canvas.draw_circle(p,r,c,false,w,true)

func diamond(p:Vector2,size:float,c:Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*size,p+Vector2.RIGHT*size,p+Vector2.DOWN*size,p+Vector2.LEFT*size]),c)

func render(game) -> void:
	var scale := minf(1.,minf((canvas.size.x-20.)/FRAME.x,(canvas.size.y-20.)/FRAME.y))
	var offset := ((canvas.size-FRAME*scale)*.5).round()
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),Color("020e18c0"))
	canvas.draw_set_transform(offset,0,Vector2.ONE*scale)
	var replay:bool = game.review.active
	frame(game.scope!=null and not replay,replay)
	var room:String = "Внешний периметр" if game.scope or replay else game.house.zone(game.player.place)
	if replay: room = game.house.zone(game.review.frames[game.review.row()][game.review.spy])
	if game.scope and game.duel.config.mode and not replay: room = game.scope.facade(game)
	text(51,41,house.label(room),13,MINT)
	var alert_room := ""
	var alert_color := CORAL
	if not replay:
		var s = game.duel.security
		var idx:int = maxi(s.guard_room,s.diversion_room)
		if idx>=0:
			alert_room = s.ROOMS[idx]
			var label := "Охрана" if s.guard_room>=0 else "Отвлечение"
			alert_color = CORAL if s.guard_room>=0 else MINT
			text(210,41,"%s   ·   %s   ·   %d с" % [label,house.label(alert_room),ceili(maxf(s.guard_left,s.diversion_left))],14,alert_color,360,HORIZONTAL_ALIGNMENT_CENTER)
	if game.scope and not replay:
		var inset := OVERVIEW_CENTER-ESTATE_CENTER*OVERVIEW
		canvas.draw_set_transform(offset+inset*scale,0,Vector2.ONE*scale*OVERVIEW)
	for entry in ROOMS:
		var r:Rect2 = entry[1]
		var rect := Rect2(O+r.position*PX,r.size*PX)
		var fill := Color(entry[3])
		if entry[0]==room: fill = fill.lerp(Color("167375"),.42)
		if entry[0]==alert_room: fill = fill.lerp(alert_color,.26)
		canvas.draw_rect(rect,fill)
		if entry[0]==alert_room: canvas.draw_rect(rect.grow(-5),alert_color,false,3)
		canvas.draw_rect(rect.grow(-9),FINE,false,1)
		if entry[0]=="Архив":
			for i in range(-120,154,10):
				var start := Vector2(maxi(i,0),maxi(-i,0))
				var end := Vector2(minf(i+rect.size.y,rect.size.x),minf(rect.size.y,rect.size.x-i))
				line(rect.position+start,rect.position+end,Color("d287741d"))
	for i in range(1,26):
		var grid := Color("d7edea0b")
		line(at(-13+i,-9),at(-13+i,17),grid)
		line(at(-13,-9+i),at(13,-9+i),grid)
	walls(game.house.walls)
	furniture()
	for entry in ROOMS:
		var pos:Vector2 = O+entry[2]*PX
		var active:bool = room==entry[0]
		var tint := MINT if active else (CORAL if entry[0]=="Архив" else IVORY)
		var px := 14 if entry[0]=="Музыкальный зал" else 16
		if game.scope and entry[0]!="Музыкальный зал": px += 2
		var span := font.get_string_size(house.label(entry[0]),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+12
		canvas.draw_rect(Rect2(pos-Vector2(span*.5,12),Vector2(span,24)),Color("06141edb"))
		text(pos.x-span*.5,pos.y+5,house.label(entry[0]),px,tint,span,HORIZONTAL_ALIGNMENT_CENTER)
	if replay:
		review_sheet(game)
	elif game.scope:
		canvas.draw_set_transform(offset,0,Vector2.ONE*scale)
		scope_sheet(game)
	else:
		spy_sheet(game)
	canvas.draw_set_transform(Vector2.ZERO)

func frame(overview:bool,replay:=false) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO,FRAME),PAPER)
	canvas.draw_rect(Rect2(Vector2(7,7),FRAME-Vector2(14,14)),BRASS,false,1)
	canvas.draw_rect(Rect2(Vector2(13,13),FRAME-Vector2(26,26)),FINE,false,1)
	canvas.draw_rect(Rect2(24,24,624,632),NIGHT)
	for a in [-1,1]:
		for b in [-1,1]:
			var p := Vector2(13 if a==1 else FRAME.x-13,13 if b==1 else FRAME.y-13)
			line(p,p+Vector2(58*a,0),GOLD,2)
			line(p,p+Vector2(0,58*b),GOLD,2)
			line(p+Vector2(16*a,0),p+Vector2(0,16*b),GOLD)
			diamond(p,4,GOLD)
	line(Vector2(659,40),Vector2(659,640),FINE)
	diamond(Vector2(659,340),4,BRASS)
	# Scale and compass on the drafting margin.
	var unit := PX*OVERVIEW if overview else PX
	for i in 5:
		canvas.draw_rect(Rect2(51+unit*i,640,unit,4),IVORY if i%2==0 else BRASS)
	text(59+5*unit,647,"5 м",12,MUTED)
	var north := Vector2(611,36)
	canvas.draw_colored_polygon(PackedVector2Array([north+Vector2.UP*8,north+Vector2(5,6),north+Vector2(0,3),north+Vector2(-5,6)]),GOLD)
	text(585,41,"С",13,GOLD)
	if not replay: Caps.row(canvas,482,648,[["Tab","Закрыть план"]],MUTED,13)

func walls(rects:Array) -> void:
	for wall:Rect2 in rects:
		var r := Rect2(O+wall.position*PX,wall.size*PX)
		if minf(wall.size.x,wall.size.y)>.45:
			canvas.draw_rect(r,NIGHT)
			canvas.draw_rect(r,BRASS,false,1)
			continue
		canvas.draw_rect(r.grow(1.3),Color("050f17"))
		canvas.draw_rect(r,Color("dbbe8a"))
	if terrace:
		for i in 7: line(at(8.1+i*.4,-3.5),at(8.29+i*.4,-3.5),CORAL,2.4)
		return
	# Pale slots in the external walls denote the actual windows.
	for side:int in [-1,1]:
		for z in [-6,-2,2,6,11,15]:
			window(at(13*side,z),Vector2.DOWN)
		for z in [0,13]:
			portal(at(6*side,z),Vector2.DOWN,2.2 if z==0 else 1.5)
		for x in [9.5,3.6]:
			portal(at(x*side,9),Vector2.RIGHT,1.5)
	for x in [-4,0,4]: window(at(x,17),Vector2.RIGHT)
	var guard := at(9.5,-3.5)
	for i in 7: line(guard+Vector2(-31+i*9,-3),guard+Vector2(-25+i*9,3),CORAL,2.4)

func window(p:Vector2,axis:Vector2) -> void:
	line(p-axis*36,p+axis*36,NIGHT,6)
	line(p-axis*36,p+axis*36,GLASS,2.6)
	for s in [-1,0,1]:
		var a:Vector2 = p+axis*s*36
		line(a-axis.orthogonal()*3,a+axis.orthogonal()*3,GLASS,1.4)

func portal(p:Vector2,axis:Vector2,half:float) -> void:
	var normal := axis.orthogonal()
	line(p-axis*half*PX,p+axis*half*PX,Color("99ccbe24"),8)
	for s in [-1,1]:
		var a:Vector2 = p+axis*s*half*PX
		line(a-normal*5,a+normal*5,GOLD,2.7)
		line(a-axis*s*6-normal*5,a-normal*5,GOLD,1.5)
		line(a-axis*s*6+normal*5,a+normal*5,GOLD,1.5)

func furniture() -> void:
	if terrace:
		for r in [5.1,4.85,3.8]: ring(at(0,4),r*PX,FINE,2)
		for s in [-1,1]:
			var center := at(-9,5) if s<0 else at(-9.5,11.5)
			canvas.draw_rect(Rect2(center-Vector2(57,28),Vector2(114,56)),BRASS,false,1)
			for z in [-6.0,1.25,8.85,15.95]: dot(at(s*12.18,z),6,MINT)
			for point in house.targets+house.extra_targets:
				dot(O+point*PX,6,BRASS)
		return
	else: interior()
	fixtures()

func interior() -> void:
	for side:int in [-1,1]:
		var rug := Rect2(at(9.5*side-2.55,9.87),Vector2(5.1,6.32)*PX)
		canvas.draw_rect(rug,Color("db93800e"))
		canvas.draw_rect(rug,FINE,false,1)
		for x in [1.45,4.94,7,11.93]:
			var palm := at(x*side,16.02)
			for i in 7:
				var vec := Vector2.from_angle(i*TAU/7)*7
				line(palm,palm+vec,Color("43847a"),3)
			dot(palm,2.5,MINT)
	# The gallery runner, display plinth, shelving and bottles.
	for s in [-1,1]:
		line(at(4.4*s,-7),at(4.4*s,7),FINE)
		line(at(4.22*s,-7),at(4.22*s,7),FINE)
	for z in [-3.,3.]:
		var p := at(0,z)
		for i in 2:
			var r := 29.+i*5
			canvas.draw_polyline(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r,p+Vector2.UP*r]),FINE,1,true)
	for side:int in [-1,1]:
		for z in [-6,-2,2,6]:
			line(at(12.55*side,z-1.6),at(12.55*side,z+1.6),Color("8cdad526"),3)
		for z in [-5.62,5.62]:
			line(at(5.77*side,z-1.76),at(5.77*side,z+1.76),BRASS,3.8)
			line(at(5.62*side,z-1.69),at(5.62*side,z+1.69),FINE,2.6)
		for i in 2:
			var w := 2.45-i*.13
			var x := 9.5*side
			var c := Color("f5bd791b")
			var tops := -6.9+i*.13 if side<0 else -2.94+i*.13
			var bottom := 6.9-i*.13
			canvas.draw_rect(Rect2(at(x-w,tops),Vector2(w*2,bottom-tops)*PX),c,false,1)
		var medallion := at(9.5*side,3.7 if side>0 else -2.33)
		for n in 8:
			var p := medallion+Vector2.from_angle(n*TAU/8)*10
			ring(p,6.6,FINE)
	for x in [-3.,0.,3.]:
		canvas.draw_rect(Rect2(at(x-1.24,-8.7),Vector2(2.48,.21)*PX),BRASS)
		canvas.draw_rect(Rect2(at(x-1.09,-8.7),Vector2(2.18,.16)*PX),Color("6d6453"))

func fixtures() -> void:
	for j in 7: dot(at(-11.+j*.33,-5.5),2.3,BRASS)
	for j in 4:
		canvas.draw_rect(Rect2(at(9.+j*.42,5.3),Vector2(7,9)),BRASS,false,1)
	for j in 14: line(at(6.6+j*.43,-8.84),at(6.6+j*.43,-8.4),BRASS,2)
	var basin := at(0,13)
	dot(basin,29,NIGHT)
	dot(basin,25,Color("236378"))
	for radius in [10,20,27]: ring(basin,radius,GLASS,1.2)
	for j in 8: diamond(basin+Vector2.from_angle(j*PI/4)*15,2,GLASS)
	diamond(basin,5,MINT)
	var table := at(-9.5,14.32)
	dot(table,16,NIGHT)
	ring(table,14,BRASS,1.8)
	for side:int in [-1,1]:
		var seat := at(-9.5+side*1.14,14.32)
		canvas.draw_rect(Rect2(seat-Vector2(6,7),Vector2(12,14)),Color("8a5250"))
		line(seat+Vector2(side*6,-8),seat+Vector2(side*6,8),GOLD,2)
	for j in 3:
		canvas.draw_rect(Rect2(at(-11.15+j*1.1,15.77),Vector2(22,16)),Color("8a5250"))
	for j in 14:
		var key := at(8.27+j*.18,16.09)
		line(key,key+Vector2.DOWN*9,IVORY,2.8)
		if j%7 in [1,2,4,5,6]: line(key+Vector2(2,3),key+Vector2(2,9),NIGHT,2.4)

func title(label:String) -> void:
	text(SIDE+6,76,"Лунная терраса" if terrace else "План особняка",31,IVORY)
	line(Vector2(SIDE+6,99),Vector2(1019,99),FINE)
	diamond(Vector2(1019,99),3,GOLD)
	text(SIDE+6,132,label,17,GOLD)

func badge(p:Vector2,i:int,color:Color,done:=false) -> void:
	dot(p,15,NIGHT)
	dot(p,12,color)
	if done:
		line(p+Vector2(-6,0),p+Vector2(-2,4),NIGHT,2.4)
		line(p+Vector2(-2,4),p+Vector2(6,-4),NIGHT,2.4)
	else:
		text(p.x-12,p.y+5,str(i+1),15,NIGHT,24,HORIZONTAL_ALIGNMENT_CENTER)

func conversation(p:Vector2,r:float) -> void:
	dot(p,r,Color("072c32c6"))
	ring(p,r,MINT,1.4)
	for i in 3: dot(p+Vector2((i-1)*r*.47,0),r*.145,MINT)

func player(p:Vector2,angle:float) -> void:
	var axis := Vector2.UP.rotated(angle)
	var tri := PackedVector2Array([p+axis*13,p-axis*8+axis.orthogonal()*9,p-axis*4,p-axis*8-axis.orthogonal()*9])
	dot(p,14,NIGHT)
	canvas.draw_colored_polygon(tri,Color.WHITE)
	ring(p,14,MINT,1.5)

func sight(p:Vector2,angle:float,span:float,overview:=false) -> void:
	var fan := PackedVector2Array([p])
	for i in 17:
		var dir := Vector2.UP.rotated(angle+span*(i-8)/16.)
		var reach := 184. if overview else 56.
		for j in 2:
			if absf(dir[j])>.001:
				var edge:float = at(13,17)[j] if dir[j]>0 else at(-13,-9)[j]
				if overview: edge = OVERVIEW_CENTER[j]+signf(dir[j])*300.
				reach = minf(reach,maxf(1.,(edge-p[j])/dir[j]))
		fan.append(p+dir*reach)
	canvas.draw_colored_polygon(fan,Color("87e9cd45"))
	line(p,fan[1],Color("c2fff985"))
	line(p,fan[-1],Color("c2fff985"))

func spy_sheet(game) -> void:
	var state = game.run
	title("Цепочки заданий")
	text(296,41,game.hud.spy_clock(),15,GOLD)
	text(955,132,"%d / %d" % [state.completed_chains(),state.required],18,MINT,65,HORIZONTAL_ALIGNMENT_RIGHT)
	for center:Vector2 in game.party.active.keys():
		conversation(O+center*PX,13 if center==game.house.targets[5] else 16)
	var here:Vector2 = O+game.player.place*PX
	var angle:float = -game.yaw-game.orbit
	sight(here,angle,deg_to_rad(game.camera.fov))
	var shifts := [Vector2(30,0),Vector2(0,32),Vector2(0,-32),Vector2(58,-34),Vector2(-47,-17),Vector2(-49,-14)]
	for i in game.house.targets.size():
		var y:int = 178+i*59
		var step:int = state.step_for(i)
		var point:Vector2 = O+game.objective_position(step)*PX
		var pos:Vector2 = point+(shifts[i] if step<6 and not terrace else Vector2(30 if point.x<330 else -30,-18))
		var done:bool = state.done[step]
		var tone := MINT if done else GOLD
		if pos.distance_to(here)<32:
			pos = point+Vector2(45 if here.x<point.x else -45,-17)
		var occupied:bool = game.party.active.has(game.objective_position(step))
		var anchor := point.direction_to(pos)*15 if occupied else Vector2.ZERO
		line(point+anchor,pos,tone,1.5)
		if not occupied: diamond(point,4,tone)
		if not done and game.station==step:
			ring(pos,17,IVORY,1.4)
			canvas.draw_rect(Rect2(SIDE+4,y-22,334,53),Color("204047"))
		badge(pos,i,tone,done)
		badge(Vector2(SIDE+21,y+1),i,tone,done)
		text(SIDE+49,y,state.labels[step],17,MUTED if done else IVORY)
		text(SIDE+49,y+19,("2/2   "+house.label(state.rooms[step]) if step>=6 else house.label(state.rooms[step])+"   →   "+house.label(state.rooms[state.destinations[i]])),13,MINT if done else MUTED)
		line(Vector2(SIDE+6,y+33),Vector2(1019,y+33),FINE)
	player(here,angle)
	player(Vector2(SIDE+20,555),-.35)
	text(SIDE+46,560,"Вы",15,IVORY)
	conversation(Vector2(SIDE+156,555),12)
	text(SIDE+179,560,"Беседа",15,IVORY)
	line(Vector2(SIDE+8,595),Vector2(SIDE+32,595),BRASS if terrace else GLASS,3)
	text(SIDE+46,600,"Перила" if terrace else "Окна",15,IVORY)
	for j in 3:
		line(Vector2(SIDE+144+j*9,591),Vector2(SIDE+150+j*9,599),CORAL,2.8)
	text(SIDE+179,600,"Вход закрыт",15,IVORY)

func scope_sheet(game) -> void:
	var cam:Camera3D = game.camera
	var unit := PX*OVERVIEW
	if game.duel.config.mode:
		title("Оперативник   /   План")
		if game.duel.agent_index>=0 and game.duel.agent_index<game.people.size():
			var here:Vector2 = game.people[game.duel.agent_index].place
			var marker := OVERVIEW_CENTER+(here-Vector2(0,4))*unit
			sight(marker,-game.yaw,1.3,true)
			player(marker,-game.yaw)
		text(SIDE+10,165,game.scope.facade(game),21,MINT)
		var guide := [["WASD","Ходьба"],["T","Планшет"],["1–6","Выбор камеры"],["F8" if game.controls.keys.has(KEY_G) else "G","Охрана и документы"],["F10","Допрос в пределах 3 м"],[game.controls.label(7),"Удерживать для обвинения"]]
		for i in guide.size():
			Caps.row(canvas,SIDE+10,220+i*48,[[guide[i][0],""]],GOLD,15)
			text(SIDE+95,220+i*48,guide[i][1],15,IVORY)
		text(SIDE+10,562,"Камеры позволяют отмечать гостей.",15,MINT)
		text(SIDE+10,592,"Для допроса подойдите лично.",15,MUTED)
		return
	var path := PackedVector2Array()
	for corner in 4:
		var angle := corner*PI*.5
		var pivot := OVERVIEW_CENTER+Vector2(13,13).rotated(angle)*unit
		for i in 13:
			path.append(pivot+Vector2.from_angle(angle+PI*i/24.)*4.*unit)
	path.append(path[0])
	canvas.draw_polyline(path,Color("193c45"),6,true)
	canvas.draw_polyline(path,Color("6cb7ae"),1.5,true)
	for side in 4:
		var dir := Vector2.UP.rotated(side*PI*.5)
		for j in range(-5,6):
			var mark := OVERVIEW_CENTER+(dir*17+dir.orthogonal()*j*2.5)*unit
			if j==0: diamond(mark,4,MINT)
			else: line(mark-dir*3,mark+dir*3,GLASS)
	var p := OVERVIEW_CENTER+Vector2(cam.position.x,cam.position.z-4)*unit
	# Camera FOV is vertical in KEEP_HEIGHT mode. Show its horizontal spread.
	var half_angle := tan(deg_to_rad(cam.fov)*.5)
	if cam.keep_aspect==Camera3D.KEEP_HEIGHT: half_angle *= canvas.size.aspect()
	sight(p,-game.yaw,2*atan(half_angle),true)
	player(p,-game.yaw)
	title("Снайпер   /   Обзор")
	canvas.draw_rect(Rect2(SIDE+6,150,333,88),Color("17323b"))
	canvas.draw_rect(Rect2(SIDE+6,150,3,88),MINT)
	text(SIDE+22,184,game.scope.facade(game),21,IVORY)
	text(SIDE+22,216,"Увеличение   %.1f×" % game.scope.magnification,16,MINT)
	var k = game.controls
	var rows := [
		[k.pair(0),"Вдоль фасада"],[k.pair(2),"Приблизить / отдалить"],
		[k.label(4),"Ускориться"],[k.label(6),"Вне подозрений"],
		["Колесо","Листать карточки"],[k.label(5),"Поставить / снять метку"],
		[k.label(8),"Очистить отметки"],[k.label(7),"Удерживать для обвинения"]
	]
	for i in rows.size():
		var y := 273+i*40
		Caps.row(canvas,SIDE+8,y,[[rows[i][0],""]],GOLD,15)
		var key_width := Caps.width([[rows[i][0],""]])
		text(SIDE+maxf(98.,key_width+18),y,rows[i][1],14 if key_width>80 else 15,IVORY)
		line(Vector2(SIDE+6,y+14),Vector2(1019,y+14),FINE)
	text(SIDE+8,601,"Контур виден сквозь стены.",15,MINT)
	text(SIDE+8,625,"Для обвинения нужен прямой обзор.",15,MUTED)

func review_sheet(game) -> void:
	var r = game.review
	var i:int = r.row()
	var id:int = r.spy
	var route := PackedVector2Array()
	for j in range(maxi(0,i-100),i+1):
		var q:Vector2 = O+r.frames[j][id]*PX
		if route.is_empty() or route[-1].distance_to(q)>.5: route.append(q)
	if route.size()>1:
		canvas.draw_polyline(route,NIGHT,6,true)
		canvas.draw_polyline(route,GOLD,2.4,true)
	for guest in r.frames[i].size():
		if guest!=id: dot(O+r.frames[i][guest]*PX,4,MUTED)
	var entry = r.events[r.event_row()]
	if entry[2] and entry[3]>=0 and entry[3]!=id:
		ring(O+r.frames[i][entry[3]]*PX,9,MINT,2)
	var spy_pos:Vector2 = O+r.frames[i][id]*PX
	dot(spy_pos,11,NIGHT)
	ring(spy_pos,11,GOLD,2)
	diamond(spy_pos,7,GOLD)
	var target:Vector3 = r.aims[i]
	if target.is_finite():
		var marker:Vector2 = O+Vector2(target.x,target.z)*PX
		if Rect2(24,60,625,550).has_point(marker):
			ring(marker,8,Color("ff655f"),2)
			dot(marker,4,Color("ff334d"))
	text(222,647,"Шпион   ·   след за последние 25 с",14,GOLD)
	text(686,71,"Разбор раунда",31,IVORY)
	line(Vector2(686,92),Vector2(1016,92),BRASS)
	var label := "Шпион"
	if game.scope: label += "  № %02d" % game.scope.number(id)
	elif game.in_match(): label += "  № %02d" % (game.duel.spy_index+1)
	text(686,131,label,18,GOLD)
	var current:int = r.event_row()
	var start := clampi(current-4,0,maxi(0,r.events.size()-8))
	for k in range(start,mini(start+8,r.events.size())):
		var item = r.events[k]
		var y := 160+35*(k-start)
		if current==k: canvas.draw_rect(Rect2(680,y,342,34),Color("204349"))
		text(688,y+23,r.stamp(item[0]),14,MUTED)
		text(748,y+23,item[1],15,GOLD if item[2] else IVORY)
	text(686,472,r.stamp(r.cursor)+"  /  "+r.stamp(r.times[-1]),18,MINT)
	text(875,472,"Идёт повтор  ×2" if r.playing else "На паузе",15,IVORY)
	var duration:float = maxf(.001,r.times[-1]-r.times[0])
	line(Vector2(686,506),Vector2(1016,506),FINE,5)
	for event in r.events:
		if event[2]: diamond(Vector2(686+330*(event[0]-r.times[0])/duration,506),4,GOLD)
	var head := Vector2(686+330*(r.cursor-r.times[0])/duration,506)
	line(Vector2(686,506),head,MINT,3)
	dot(head,7,MINT)
	Caps.row(canvas,686,559,[["Пробел","Пуск / пауза"],["V","3D"]],IVORY,16)
	if not r.loaded:
		if r.status: text(872,131,r.status,15,MINT)
		else: Caps.row(canvas,872,131,[["F5","Сохранить"]],MINT,15)
	Caps.row(canvas,686,590,[["← →","5 секунд"],["↑ ↓","Событие"]],MUTED,15)
	canvas.draw_rect(Rect2(681,616,340,36),Color("193842"))
	Caps.row(canvas,697,640,[["Tab","Главное меню" if r.loaded else "Вернуться к итогам"]],MINT,16)
