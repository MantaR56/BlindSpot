extends Control
const GOLD := Color("f6c477")
const LIGHT := Color("fff3db")
const MUTED := Color("b7c8ca")
const PANEL := Color("101928ed")
const MINT := Color("81dbc2")
var sim
var font := ThemeDB.fallback_font
var show_stats := true
var results := ""

func line_at(x:float,y:float,s:String,tint:=LIGHT,px:=16) -> void:
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func center(y:float,s:String,tint:=LIGHT,px:=16) -> void:
	line_at((size.x-font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)*.5,y,s,tint,px)

func _draw() -> void:
	if not sim: return
	var t = sim.run
	var w := size.x
	var h := size.y
	draw_rect(Rect2(24,22,307,196),PANEL)
	draw_rect(Rect2(24,22,3,196),GOLD)
	line_at(43,54,"B L I N D   S P O T",GOLD,20)
	line_at(237,53,"ТЕСТ  02",MUTED,13)
	line_at(43,84,"Приём   /   "+sim.player.room,LIGHT,18)
	draw_line(Vector2(43,99),Vector2(310,99),Color("ffffff33"))
	for i in 3:
		var y := 126+i*32
		var mark := Rect2(45,y-12,11,11)
		draw_rect(mark,MINT if t.done[i] else GOLD,t.done[i])
		line_at(68,y,t.JOBS[i],MUTED if t.done[i] else LIGHT,15)
		var room:String = t.ROOMS[i]
		line_at(311-font.get_string_size(room,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,y,room,MUTED,13)
	if show_stats:
		draw_rect(Rect2(w-260,22,236,64),PANEL)
		line_at(w-246,47,"%d FPS     /     %d NPC" % [Engine.get_frames_per_second(),sim.people.size()-1],MINT)
		line_at(w-246,71,results if results else "F3   Скрыть       F4   Замер 20 с",MUTED,13)
	var tip := "TAB   План особняка       CTRL   Автопилот       F1   Помощь"
	if sim.pilot>0:
		tip = "Автопилот   ·   %d с       WASD   Взять управление" % ceili(sim.pilot)
	elif sim.station>=0:
		var i:int = sim.station
		tip = "F   "+t.COVERS[i]
		if not t.done[i]: tip+="       E   Удерживать  /  "+t.JOBS[i]
	elif sim.blocked_nearby():
		tip = "Архив закрыт для гостей"
	elif sim.cover_time>0: tip = "Обычное действие"
	if t.final_left>=0: tip = "Сохраняйте прикрытие     /     %02d" % ceili(t.final_left)
	draw_rect(Rect2(w*.5-310,h-80,620,48),PANEL)
	center(h-50,tip,GOLD if t.final_left>=0 else LIGHT,17)
	if t.progress>0: draw_rect(Rect2(w*.5-310,h-36,620*t.progress/t.DURATION,4),GOLD)
	if Input.is_physical_key_pressed(KEY_TAB): plan()
	if sim.paused or t.finished:
		draw_rect(Rect2(Vector2.ZERO,size),Color("08101ca9"))
		draw_rect(Rect2(w*.5-300,h*.5-162,600,324),PANEL)
		center(h*.5-110,"ТРЕНИРОВКА ЗАВЕРШЕНА" if t.finished else "BLIND SPOT    /    ПАУЗА",GOLD,22)
		if t.finished:
			center(h*.5-42,"3 из 3 заданий    ·    %.1f с" % t.elapsed,LIGHT,24)
			center(h*.5+16,"Все цели выполнены. Режим без соперника.",MUTED)
		else:
			var hints := ["WASD   Ходьба        Мышь   Обзор        Tab   План","У цели удерживай E. Движение прервёт задание.","F   Обычное действие у цели или беседа рядом с гостем","Ctrl   Автопилот на 12 с без выполнения заданий","F3   Статистика       F4   Замер FPS"]
			for i in hints.size(): center(h*.5-66+i*29,hints[i],LIGHT,16)
			center(h*.5+92,"Esc   Продолжить",MINT,17)
		center(h*.5+129,"R   Начать заново",GOLD)

func plan() -> void:
	var o := size*.5
	var scale_m := 24.0
	draw_rect(Rect2(o-Vector2(352,259),Vector2(704,518)),PANEL)
	for rect in sim.house.walls:
		draw_rect(Rect2(o+rect.position*scale_m,rect.size*scale_m),MUTED)
	for i in 3:
		var pos:Vector2 = o+sim.house.tables[i]*scale_m
		draw_circle(pos,7,MINT if sim.run.done[i] else GOLD)
		line_at(pos.x-42,pos.y-18,sim.run.ROOMS[i],LIGHT,14)
	line_at(o.x+174,o.y-142,"Архив  /  закрыт",MUTED,14)
	var me:Vector2 = o+sim.player.place*scale_m
	draw_circle(me,7,Color.WHITE)
	draw_line(me,me+Vector2.UP.rotated(-sim.yaw)*24,MINT,3)
	center(o.y+241,"Белая точка — вы      /      Золотая — задание",MUTED,14)
