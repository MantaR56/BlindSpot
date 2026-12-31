extends RefCounted

const Plan = preload("res://src/floor_plan.gd")
const Data = preload("res://src/dossier.gd")
const Caps = preload("res://src/keycaps.gd")
const GOLD := Color("f5c27c")
const LIGHT := Color("fff0d3")
const SOFT := Color("b4cbd0")
const MINT := Color("85e1c4")
const DARK := Color("081724")
const TEAL := Color("1a3945")
var opened := false
var venue := 0
var chain := 0
var mask := 0
var data:Dictionary
var hover := -1

func cards(c,box:Rect2) -> void:
	for i in 2:
		var p := box.position+Vector2(264*i,0)
		var active:bool = c.game.duel.config.venue==i
		var frame := Rect2(p,Vector2(252,135))
		c.draw_rect(frame,Color("19394b") if i else Color("423142"))
		c.draw_circle(p+Vector2(185,38),24,Color("f7dea0") if i else Color("ed946e"))
		for j in 17:
			var h := 10+(j*43+17*i)%36
			c.draw_rect(Rect2(p+Vector2(j*14+6,78-h),Vector2(14,h)),Color("112435"))
			for k in range(6,h,8): c.draw_rect(Rect2(p+Vector2(j*14+9,78-k),Vector2(3,3)),GOLD if (j+k)%3 else MINT)
		if i:
			c.draw_rect(Rect2(p+Vector2(1,70),Vector2(250,20)),Color("22616b"))
			for j in 6: c.line(p+Vector2(158+j*4,71+j*3),p+Vector2(212-j*4,71+j*3),GOLD)
			for j in 11: c.line(p+Vector2(6+24*j,68),p+Vector2(6+24*j,88),DARK,3)
			c.line(p+Vector2(2,67),p+Vector2(250,67),GOLD,2)
			c.line(p+Vector2(87,13),p+Vector2(87,69),DARK,3)
			c.draw_colored_polygon(PackedVector2Array([p+Vector2(83,18),p+Vector2(43,60),p+Vector2(83,60)]),LIGHT)
		else:
			for j in 3:
				var x := 36+j*60
				var y := 27 if j==1 else 48
				c.draw_rect(Rect2(p+Vector2(x,y),Vector2(60,90-y)),DARK)
				c.line(p+Vector2(x,y),p+Vector2(x+60,y),GOLD,2)
				for k in 4: c.draw_rect(Rect2(p+Vector2(x+7+13*k,y+7),Vector2(6,76-y)),GOLD)
			c.diamond(p+Vector2(126,17),6,GOLD)
		c.draw_rect(Rect2(p+Vector2(0,86),Vector2(252,49)),DARK)
		c.txt(p+Vector2(12,107),"Лунная терраса" if i else "Особняк",17,LIGHT)
		c.txt(p+Vector2(12,126),"План и задания   ›",13,MINT)
		if active:
			c.draw_rect(Rect2(p+Vector2(9,8),Vector2(78,22)),GOLD)
			c.txt(p+Vector2(17,24),"В матче",13,DARK)
		var focus:bool = c.selection==c.venue_row and frame.has_point(c.get_local_mouse_position())
		c.draw_rect(frame,MINT if focus else (GOLD if active else c.RULE),false,2 if focus or active else 1)

func show_map(index:int) -> void:
	opened = true
	venue = index
	chain = 0
	mask = 0
	hover = -1
	data = Data.get_map(venue,mask)

func box(i:int) -> Rect2:
	match i:
		6: return Rect2(40,581,180,48)
		7: return Rect2(236,581,234,48)
		8: return Rect2(495,581,242,48)
		9: return Rect2(753,581,325,48)
	return Rect2(495+(i%3)*197,117+floori(i/3.)*51,189,44)

func pos(step:Dictionary) -> Vector2:
	return Vector2(59,130)+(step.point-data.bounds.position)*15

func choose(c,i:int,delta:=1) -> void:
	c.game.audio.play("click")
	match i:
		6: opened = false
		7: show_map(1-venue)
		8:
			if c.game.duel.config.routes:
				mask = posmod(mask+delta,8)
				data = Data.get_map(venue,mask)
		9:
			if c.game.duel.config.venue!=venue: c.game.duel.set_rule("venue",venue)
			opened = false
		_: chain = posmod(i,6)
	c.queue_redraw()

func key(c,e:InputEventKey) -> void:
	if e.echo: return
	match e.keycode:
		KEY_ESCAPE: choose(c,6)
		KEY_TAB: choose(c,7)
		KEY_R: choose(c,8)
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: choose(c,9)
		KEY_LEFT,KEY_UP: choose(c,chain-1)
		KEY_RIGHT,KEY_DOWN: choose(c,chain+1)
		_:
			if e.keycode>=KEY_1 and e.keycode<=KEY_6: choose(c,e.keycode-KEY_1)

func mouse(c,e) -> void:
	var p:Vector2 = e.position-c.middle()
	hover = -1
	for i in 10:
		if i==8 and not c.game.duel.config.routes: continue
		if box(i).has_point(p): hover = i
	for i in 6:
		for step in data.chains[i]:
			if p.distance_to(pos(step))<=14: hover = i
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover>=0 else Control.CURSOR_ARROW
	if e is InputEventMouseButton and e.pressed:
		if hover>=0 and e.button_index==MOUSE_BUTTON_LEFT: choose(c,hover)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var d := 1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if hover==8: choose(c,8,d)
			else: choose(c,chain+d)

func paint(c,o:Vector2) -> void:
	var random:bool = c.game.duel.config.routes!=0
	if not random and mask:
		mask = 0
		data = Data.get_map(venue)
	c.txt(o+Vector2(40,57),data.title,30,LIGHT)
	c.txt(o+Vector2(40,88),data.description,14,SOFT)
	c.txt(o+Vector2(495,50),"Ц Е П О Ч К И    З А Д А Н И Й",16,GOLD)
	c.txt(o+Vector2(495,78),"Для победы нужно завершить %d из 6" % c.game.duel.config.chains,15,SOFT)
	Caps.row(c,o.x+1078,o.y+51,[["← →","Выбор"]],SOFT,14,HORIZONTAL_ALIGNMENT_RIGHT)
	var start := o+Vector2(59,130)
	c.draw_rect(Rect2(start-Vector2(17,17),Vector2(424,424)),DARK)
	for zone in data.zones:
		var r := Rect2(start+(zone[1].position-data.bounds.position)*15,zone[1].size*15)
		c.draw_rect(r.grow(-1),Color("16414b") if venue else TEAL)
		c.draw_rect(r,GOLD if not venue else MINT,false,1)

	for j in range(1,26):
		c.line(start+Vector2(15*j,0),start+Vector2(15*j,390),Color("d4f4ee0a"))
		c.line(start+Vector2(0,15*j),start+Vector2(390,15*j),Color("d4f4ee0a"))
	var plan := Plan.new()
	plan.canvas = c
	plan.terrace = venue==1
	plan.house = {"targets":[],"extra_targets":[]}
	var scale := 15./Plan.PX
	c.draw_set_transform(start-(Plan.O+data.bounds.position*Plan.PX)*scale,0,Vector2.ONE*scale)
	plan.furniture()
	plan.walls([])
	c.draw_set_transform(Vector2.ZERO)
	var pair:Array = data.chains[chain]
	c.draw_dashed_line(o+pos(pair[0]),o+pos(pair[1]),GOLD,2,6)
	for zone in data.zones:
		var r := Rect2(start+(zone[1].position-data.bounds.position)*15,zone[1].size*15)
		var label := Rect2(r.position+Vector2(2,5),Vector2(r.size.x-4,17))
		c.draw_rect(label,Color("071823ec"))
		c.txt(label.position+Vector2(0,13),zone[0],11,LIGHT,label.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 6:
		var b := box(i)
		b.position += o
		var active := i==chain
		c.draw_rect(b,GOLD if active else (Color("305664") if hover==i else TEAL))
		Caps.row(c,b.position.x+9,b.position.y+27,[[str(i+1),data.chains[i][0].job]],DARK if active else LIGHT,14,HORIZONTAL_ALIGNMENT_LEFT,active)
		for j in 2:
			var p := o+pos(data.chains[i][j])
			var tint := (GOLD if j==0 else MINT) if active else (LIGHT if hover==i else SOFT)
			c.draw_circle(p,15 if active else 11,DARK)
			c.draw_circle(p,13 if active else 9,tint,active,-1 if active else 1,true)
			c.txt(p+Vector2(-14,5),("А" if j==0 else "Б") if active else str(i+1),14 if active else 12,DARK if active else tint,28,HORIZONTAL_ALIGNMENT_CENTER)
	for j in 2:
		var step:Dictionary = pair[j]
		var p := o+Vector2(495,231+150*j)
		var tint := GOLD if j==0 else MINT
		c.draw_rect(Rect2(p,Vector2(583,139)),DARK)
		c.draw_rect(Rect2(p,Vector2(3,139)),tint)
		c.txt(p+Vector2(16,28),("А    " if j==0 else "Б    ")+step.job,19,tint)
		c.txt(p+Vector2(294,27),step.room,16,LIGHT,270,HORIZONTAL_ALIGNMENT_RIGHT)
		c.txt(p+Vector2(16,53),step.prop+"     /     Прикрытие — "+step.cover,14,SOFT)
		c.line(p+Vector2(16,66),p+Vector2(565,66),c.RULE)
		for k in 2:
			var x := 16+280*k
			c.txt(p+Vector2(x,89),"ПОСЛЕ" if k else "ДО",12,MINT if k else GOLD)
			c.txt(p+Vector2(x,116),step.after if k else step.before,14,LIGHT)
	c.txt(o+Vector2(42,558),"А   Первый шаг         Б   Второй шаг",15,LIGHT)
	c.txt(o+Vector2(495,558),"Показан пример. Маршрут выбирается при старте." if random else "В этом матче маршруты фиксированы.",15,SOFT)
	var actions := [["Esc","Назад"],["Tab","Другая карта"],["R","Вариант %d / 8" % (mask+1)],["Enter","Выбрать карту" if c.game.duel.config.venue!=venue else "Вернуться в лобби"]]
	for i in range(6,10):
		if i==8 and not random: continue
		var b := box(i)
		b.position += o
		var hot := hover==i or i==9
		c.draw_rect(b,GOLD if hot else TEAL)
		Caps.row(c,b.get_center().x,b.get_center().y+6,[actions[i-6]],DARK if hot else LIGHT,16,HORIZONTAL_ALIGNMENT_CENTER,hot)
