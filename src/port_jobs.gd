extends RefCounted
const Decor = preload("res://src/estate_decor.gd")
const Props = preload("res://src/reception_decor.gd")
const JOBS := ["Снять пеленг","Взять пломбу","Списать рейс","Заметить сигнал","Отбить код","Передать записку","Навести антенну","Опечатать буй","Отметить рейс","Поднять вымпел","Открыть клапан","Стереть запись"]
const ALT := ["Ввести пеленг","Снять крышку","Передать рейс","Пометить флаг","Стереть код","Слить балласт"]
const ROOMS := ["Галерея","Бар","Библиотека","Зимний сад","Музыкальный зал","Салон","Музыкальный зал","Галерея","Зимний сад","Салон","Бар","Библиотека"]
const COVERS := ["Изучить компас","Осмотреть груз","Читать расписание","Смотреть на залив","Проверить ключ","Почитать меню","Осмотреть антенну","Проверить буй","Изучить карту","Осмотреть флаг","Проверить трубу","Проверить журнал"]
const POINTS := [Vector2(-4,-6),Vector2(-9,5),Vector2(9,0),Vector2(4,16),Vector2(8,11),Vector2(-9.5,11.5),Vector2(11,15),Vector2(4,-4),Vector2(-3,13),Vector2(-8,16),Vector2(-11,-3),Vector2(8,7)]
const ACCESS := [Vector2(-4,-4.5),Vector2(-9,3.5),Vector2(9,1.5),Vector2(4,14.5),Vector2(8,12.5),Vector2(-9.5,10),Vector2(11,13.5),Vector2(4,-2.5),Vector2(-3,11.5),Vector2(-8,14.5),Vector2(-11,-1.5),Vector2(8,5.5)]
const ACTS := ["dial","inspect","file","look","tune","sit_note","tune","dial","read","lamp","dial","mail"]
const MASKS := ["inspect","inspect","read","look","inspect","sit_read","inspect","inspect","read","inspect","inspect","read"]
const TITLES := ["КОМПАС","ГРУЗ","РЕЙСЫ","ДОЗОР","МОРЗЕ","КАФЕ","СВЯЗЬ","БУЙ","КАРТА","ФЛАГ","НАСОС","ЖУРНАЛ"]

static func build(h):
	h.tables = POINTS.slice(0,3)
	h.targets = POINTS.slice(0,6)
	h.extra_targets.assign(POINTS.slice(6))
	h.extra_approaches.assign(ACCESS.slice(6))
	h.chairs = [Vector2(-10.64,11.5),Vector2(-8.36,11.5)]
	for i in 12:
		var point:Vector2 = POINTS[i]
		var p := Vector3(point.x,1.04,point.y)
		Decor.shade(h,p.x,p.z,2.1,1.72)
		if i==5:
			for s in [-1,1]: Props.chair(h,s)
			for chair in h.chairs:
				h.solid(Vector3(chair.x,.25,chair.y),Vector3(.51,.50,.53),16)
				h.walls.append(Rect2(chair-Vector2(.255,.265),Vector2(.51,.53)))
				h.spot(chair-Vector2(0,1.32),point,"visit")
			h.solid(p-Vector3.UP*.68,Vector3(1.24,.73,1.24))
			Decor.drum(h,p-Vector3.UP*.68,.32,.72,h.BRASS)
			Decor.drum(h,p-Vector3.UP*.35,1.3,.09,"stone")
		else:
			h.solid(p-Vector3.UP*.52,Vector3(1.24,1,.92))
			h.box(p-Vector3.UP*.52,Vector3(1.24,1,.92),"oak" if i in [1,2,8,11] else "malachite")
			for y in [-.93,-.04]: h.box(p+Vector3.UP*y,Vector3(1.29,.07,.98),h.BRASS)
			h.sign_at(TITLES[i],p+Vector3(0,-.52,.47))
			h.sign_at(TITLES[i],p+Vector3(0,-.52,-.47),PI)
			h.spot(ACCESS[i],point,"read" if i in [2,8,11] else "inspect")
		for changed in [false,true]:
			h.trace_group = (i+1) if changed else -(i+1)
			prop(h,p,i,changed)
		h.trace_group = 0

static func prop(h,p:Vector3,i:int,changed:bool):
	var red := "dc4331"
	var dye:String = "50cda8" if changed else red
	var turn := 1.24 if changed else -.36
	match i:
		0,10:
			Decor.drum(h,p+Vector3.UP*.14,.38,.28,h.INK)
			Decor.drum(h,p+Vector3.UP*.32,.82,.1,h.BRASS)
			Decor.drum(h,p+Vector3.UP*.38,.73,.04,h.INK if i==0 else dye)
			h.box(p+Vector3.UP*.435,Vector3(.105,.066,.74),dye if i==0 else h.CREAM,turn)
		1:
			h.box(p+Vector3.UP*.23,Vector3(.96,.46,.74),"mahogany")
			for x in [-.36,.36]: h.box(p+Vector3(x,.23,0),Vector3(.07,.49,.77),h.BRASS)
			if not changed: Decor.drum(h,p+Vector3.UP*.52,.31,.12,red)
		2,8,11:
			var a := -.12 if i==8 else .08
			for j in (1 if changed and i==11 else 4):
				h.box(p+Vector3.UP*(.03+j*.04),Vector3(1,.039,.71),h.CREAM if j%2 else h.WALNUT,a)
			if i==11: return
			for j in 5: h.box(p+Vector3(0,.176,.11*(j-2)),Vector3(.74,.007,.018),h.INK,a)
			var q := p+Vector3(.31 if changed else -.32,.31,.04)
			Decor.drum(h,q,.032,.29,h.BRASS)
			Decor.drum(h,q+Vector3.UP*.16,.16,.16,dye,"leaf")
		3,6:
			Decor.drum(h,p+Vector3.UP*.33,.12,.66,h.BRASS)
			var axis := Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,1.28)
			var q := p+Vector3.UP*.66
			h.instance(q,Vector3(.31,1,.31) if i==3 else Vector3(1,.28,1),h.INK if i==3 else h.CREAM,axis,"vase")
			h.instance(q+axis.y*(.5 if i==3 else .22),Vector3(.26,.08,.26),dye,axis,"round")
		4:
			h.box(p+Vector3.UP*.1,Vector3(.92,.2,.61),h.WALNUT)
			h.box(p+Vector3.UP*.26,Vector3(.56,.08,.11),h.BRASS)
			Decor.drum(h,p+Vector3(.24,.34,0),.21,.1,h.INK)
			Decor.drum(h,p+Vector3(-.25,.36,0),.24,.34,dye,"leaf")
		5: Props.envelope(h,p+Vector3(0,-.295,.24 if changed else -.24),turn)
		7:
			Decor.drum(h,p+Vector3.UP*.36,.65,.72,red,"vase")
			Decor.drum(h,p+Vector3.UP*.51,.61,.15,h.CREAM)
			Decor.drum(h,p+Vector3.UP*.79,.42,.14,h.INK if changed else h.GLOW)
		9:
			Decor.drum(h,p+Vector3.UP*.7,.05,1.4,h.BRASS)
			h.box(p+Vector3(.27,1.15 if changed else .43,0),Vector3(.54,.32,.03),dye)
