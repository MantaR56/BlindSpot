extends RefCounted
const Caps = preload("res://src/keycaps.gd")

# Record only what the reticle sees. Covers share descriptions with objectives.
const ACTIONS := {
	"talk":"Беседует","listen":"Слушает","sit_talk":"Беседует за столом",
	"sit_listen":"Слушает за столом","sit":"Сидит за столом",
	"sit_read":"Бумаги за столом","sit_note":"Бумаги за столом",
	"file":"Изучает бумаги","read":"Изучает бумаги","score":"Изучает бумаги",
	"replica":"Осматривает предмет","tune":"Осматривает предмет","lamp":"Осматривает предмет",
	"stash":"Изучает бумаги","mail":"Изучает бумаги","dial":"Осматривает предмет",
	"inspect":"Осматривает предмет","swap":"Осматривает предмет",
	"drink":"У стойки","bug":"У стойки","look":"Смотрит в окно",
	"cough":"Кашляет","sit_cough":"Кашляет","wave":"Машет рукой","walk":"Идёт"
}
var entries := []
var guests := [-1]
var opened := false
var focus := -1
var dwell := 0.0
var previous := ""
var filter_id := -1
var offset := 0
var rows := []

func record(game,id:int,label:String) -> void:
	var room:String = game.house.zone(game.people[id].place) if id>=0 else "—"
	entries.push_front([game.review.clock,id,room,label])
	if entries.size()>512: entries.pop_back()

func observe(game,id:int,dt:float) -> void:
	if focus!=id:
		focus = id
		dwell = 0
		previous = ""
	if id<0: return
	dwell += dt
	var actor = game.people[id]
	var label:String = ACTIONS.get(actor.action,"Наблюдает")
	if game.house.terrace and actor.action=="look": label = "Смотрит на залив"
	var key:String = game.house.zone(actor.place)+label
	if dwell<.35 or key==previous: return
	previous = key
	if not entries.is_empty() and entries[0][1]==id and entries[0][3]==label and entries[0][2]==game.house.zone(actor.place) and game.review.clock-entries[0][0]<3: return
	record(game,id,label)

func select(id:int) -> void:
	filter_id = id
	offset = 0
	rows = entries.filter(func(item): return id<0 or item[1]==id)

func handle(scope,e:InputEvent) -> bool:
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_F2 or (opened and e.keycode==KEY_ESCAPE):
			if not e.echo:
				opened = not opened
				scope.cancel()
				if opened:
					guests = [-1]
					for item in entries:
						if not guests.has(item[1]): guests.append(item[1])
					select(scope.aim if guests.has(scope.aim) else -1)
					focus = -1
					dwell = 0
			return true
		if opened:
			match e.keycode:
				KEY_LEFT,KEY_RIGHT:
					select(guests[posmod(guests.find(filter_id)+(1 if e.keycode==KEY_RIGHT else -1),guests.size())])
				KEY_UP: offset -= 1
				KEY_DOWN: offset += 1
				KEY_HOME: select(-1)
	if opened and e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP: offset -= 1
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: offset += 1
	offset = clampi(offset,0,maxi(0,rows.size()-8))
	return opened

func draw(hud,scope) -> void:
	var pos:Vector2 = (hud.size-Vector2(636,448))*.5
	var x := pos.x+26
	var y := pos.y
	hud.draw_rect(Rect2(pos,Vector2(636,448)),Color("0b1828fa"))
	hud.draw_rect(Rect2(pos,Vector2(636,3)),hud.GOLD)
	hud.line_at(x,y+40,"Журнал наблюдений",hud.GOLD,23)
	var who := "Все гости" if filter_id<0 else "Гость № %02d" % scope.number(filter_id)
	hud.line_at(x+405,y+39,"‹    "+who+"    ›",hud.MINT,17)
	hud.line_at(x,y+77,"ВРЕМЯ",hud.MUTED,13)
	hud.line_at(x+83,y+77,"ГОСТЬ",hud.MUTED,13)
	hud.line_at(x+162,y+77,"МЕСТО",hud.MUTED,13)
	hud.line_at(x+352,y+77,"НАБЛЮДЕНИЕ",hud.MUTED,13)
	if rows.is_empty():
		hud.center(y+219,"Задержи прицел на госте или поставь метку",hud.LIGHT,17)
	for i in mini(8,rows.size()-offset):
		var entry = rows[i+offset]
		var line := y+111+35*i
		if i%2==0: hud.draw_rect(Rect2(x-8,line-22,600,32),Color("173145"))
		hud.line_at(x,line,hud.sim.review.stamp(entry[0]),hud.MUTED,15)
		hud.line_at(x+83,line,"№ %02d"%scope.number(entry[1]) if entry[1]>=0 else "—",hud.GOLD,15)
		hud.line_at(x+162,line,hud.sim.house.label(entry[2]),hud.LIGHT,15)
		hud.line_at(x+352,line,entry[3],hud.MINT,15)
	Caps.row(hud,x,y+398,[["← →","Гость"],["Home","Все"],["Колесо","Листать"],["F2","Закрыть"]],hud.LIGHT,15)
	hud.line_at(x,y+427,"Время матча идёт",hud.CORAL,14)
	hud.line_at(x+485,y+427,"%d / %d" % [mini(offset+8,rows.size()),rows.size()],hud.MUTED,14)
