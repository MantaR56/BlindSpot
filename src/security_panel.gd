extends RefCounted
const Caps = preload("res://src/keycaps.gd")

# A non-modal radio. Keep tracking the reticle as guests move.
var opened := false
var reports := []
var selected := -1
var last_budget := -1

func _available(game) -> bool:
	if not game.duel.config.mode: return false
	if game.paused or game.review.active or game.end_screen() or game.duel.interview>=0: return false
	if game.screen not in ["duel","training"] or game.duel.warmup>0: return false
	if game.scope: return not game.scope.journal.opened and not game.scope.tablet.opened
	return not game.viewer

func _shortcut(game) -> int:
	# Older sniper profiles may already use G for another action.
	return KEY_F8 if game.scope and game.controls.keys.has(KEY_G) else KEY_G

func _stopped(game) -> bool:
	var s = game.duel.security
	return not game.scope and s.doc_left>0 and s.doc_guest==game.duel.spy_index

func _room_allowed(game,i:int) -> bool:
	var s = game.duel.security
	if game.scope:
		return s.guards_left>0 and s.guard_left<=0 and s.diversion_left<=0 and not game.duel.final_phase
	return s.diversions_left>0 and i!=s.guard_room and not _stopped(game)

func _capture(s) -> void:
	# Each report is a snapshot. Later visits should not rewrite earlier evidence.
	if s.doc_guest<0 or s.doc_left>0 or s.docs_left==last_budget: return
	last_budget = s.docs_left
	reports.append([s.doc_guest,s.doc_mask])
	selected = reports.size()-1

func handle(game,e:InputEvent) -> bool:
	if not _available(game):
		opened = false
		return false
	if not e is InputEventKey or not e.pressed or e.echo: return false
	var key:int = e.physical_keycode if e.physical_keycode else e.keycode
	if key==KEY_TAB or key==KEY_F2:
		opened = false
		return false
	if Input.is_physical_key_pressed(KEY_TAB): return false
	if key==_shortcut(game) or (opened and key==KEY_ESCAPE):
		opened = not opened
		if game.scope: game.scope.cancel()
		return true
	if not opened: return false
	var s = game.duel.security
	if game.scope:
		_capture(s)
		if key in [KEY_LEFT,KEY_RIGHT] and reports.size()>1:
			selected = posmod(selected+(1 if key==KEY_RIGHT else -1),reports.size())
			return true
		if key in [KEY_ENTER,KEY_KP_ENTER]:
			if s.docs_left>0 and s.doc_left<=0:
				var target:int = game.scope.pick(game)
				if target>=0: game.duel.order(s.DOC,target)
			return true
	if key>=KEY_KP_1 and key<=KEY_KP_6: key = KEY_1+key-KEY_KP_1
	if key>=KEY_1 and key<=KEY_6:
		var room:int = key-KEY_1
		if _room_allowed(game,room):
			game.duel.order(s.GUARD if game.scope else s.DIVERT,room)
			opened = false
		return true
	return false

func paint(hud,game) -> void:
	if not _available(game) or Input.is_physical_key_pressed(KEY_TAB): return
	var s = game.duel.security
	var sniper:bool = game.scope!=null
	if sniper: _capture(s)
	var title := "Охрана" if sniper else "Отвлечь гостей"
	var x:float = hud.size.x-260
	var y := 178.0 if sniper else 96.0
	var key := "F8" if _shortcut(game)==KEY_F8 else "G"
	hud.draw_rect(Rect2(x,y,236,34),hud.PANEL)
	Caps.row(hud,x+10,y+22,[[key,title]],hud.GOLD)
	hud.line_at(x+212,y+22,"−" if opened else "+",hud.MUTED,16)
	y += 36
	if s.guard_left>0 or s.diversion_left>0:
		var guard:bool = s.guard_left>0
		var room:int = s.guard_room if guard else s.diversion_room
		var timer:float = s.guard_left if guard else s.diversion_left
		var tint:Color = hud.CORAL if guard else hud.MINT
		hud.draw_rect(Rect2(x,y,236,53),hud.PANEL)
		hud.line_at(x+12,y+20,"Под охраной" if guard else "Отвлечение",tint,14)
		hud.line_at(x+178,y+20,"%02d с" % ceili(timer),tint,14)
		hud.line_at(x+12,y+42,game.house.label(s.ROOMS[room]),hud.LIGHT,15)
		y += 55
	if s.doc_left>0 and (sniper or _stopped(game)):
		hud.draw_rect(Rect2(x,y,236,53),hud.PANEL)
		hud.line_at(x+12,y+20,"Проверка документов",hud.GOLD,14)
		hud.line_at(x+178,y+20,"%d с" % ceili(s.doc_left),hud.MINT,14)
		var status := "Движение приостановлено"
		if sniper: status = "Гость № %02d" % game.scope.number(s.doc_guest)
		hud.line_at(x+12,y+42,status,hud.LIGHT,14)
		y += 55
	if not opened: return
	var visits := 0
	if sniper:
		hud.draw_rect(Rect2(x,y,236,62),hud.PANEL)
		hud.line_at(x+12,y+21,"Документы    ·    %d" % s.docs_left,hud.GOLD,15)
		var nearby:int = game.scope.pick(game)
		var ready:bool = s.doc_left<=0 and s.docs_left>0 and nearby>=0
		var caption := "Подойдите к гостю ≤ 3 м"
		if s.doc_left>0: caption = "Ожидайте результат…"
		elif s.docs_left<=0: caption = "Проверки закончились"
		elif ready: caption = "Проверить № %02d" % game.scope.number(nearby)
		if ready: Caps.row(hud,x+12,y+46,[["Enter",caption]],hud.LIGHT)
		else: hud.line_at(x+12,y+46,caption,hud.MUTED,14)
		y += 64
		if selected>=0:
			var report = reports[selected]
			visits = report[1]
			hud.draw_rect(Rect2(x,y,236,52),hud.PANEL)
			hud.line_at(x+12,y+20,"Пропуск № %02d" % game.scope.number(report[0]),hud.MINT,14)
			if reports.size()>1:
				Caps.row(hud,x+225,y+20,[["← →","%d/%d" % [selected+1,reports.size()]]],hud.LIGHT,12,HORIZONTAL_ALIGNMENT_RIGHT)
			hud.line_at(x+12,y+40,"●   Посетил до проверки" if visits else "Нет отметок о посещениях",hud.MINT,13)
			y += 54
	hud.draw_rect(Rect2(x,y,236,218),hud.PANEL)
	var action := "Пост охраны    ·    %d" % s.guards_left if sniper else "Отвлечение    ·    %d" % s.diversions_left
	hud.line_at(x+12,y+22,action,hud.GOLD,15)
	var hint := "Закрыть задания на %d с" % s.GUARD_TIME if sniper else "Отвлечь охрану на %d с" % s.DIVERT_TIME
	if sniper and game.duel.final_phase: hint = "В финале пост недоступен"
	elif sniper and s.guard_left>0: hint = "Пост уже выставлен"
	elif sniper and s.diversion_left>0: hint = "Охрана отвлечена"
	elif _stopped(game): hint = "Дождитесь проверки"
	elif (sniper and s.guards_left<=0) or (not sniper and s.diversions_left<=0): hint = "Лимит исчерпан"
	hud.line_at(x+12,y+44,hint,hud.MUTED,13)
	for i in s.ROOMS.size():
		var top:float = y+57+i*26
		var valid := _room_allowed(game,i)
		if i==s.guard_room: hud.draw_rect(Rect2(x+6,top,224,24),Color("642f305e"))
		Caps.row(hud,x+10,top+17,[[str(i+1),""]],hud.GOLD,14,HORIZONTAL_ALIGNMENT_LEFT,not valid)
		hud.line_at(x+37,top+17,game.house.label(s.ROOMS[i]),hud.LIGHT if valid else hud.MUTED,14)
		if visits & (1<<i): hud.draw_circle(Vector2(x+213,top+12),4,hud.MINT)
