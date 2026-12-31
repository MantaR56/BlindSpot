extends SceneTree

var duel := preload("res://src/duel.gd").new()
var front := preload("res://src/front.gd").new()
var addresses := ["192.168.1.10"]
var audio = self
var failures := 0

func play(_name): pass

func _initialize():
	call_deferred("test")

func check(ok:bool):
	if not ok:
		printerr("Lobby check failed ",get_stack())
		failures += 1

func click(p:Vector2):
	var e := InputEventMouseButton.new()
	e.position = p
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	front._gui_input(e)

func test():
	root.add_child(front)
	front.size = Vector2(1280,720)
	front.setup(self)
	duel.phase = "lobby"
	duel.is_host = true
	duel.host_ready = true
	front.show_lobby()
	for i in front.count():
		for j in i: check(not front.rect(i).intersects(front.rect(j)))
	var guide = front.guide
	var revision := duel.revision
	click(front.rect(front.venue_row).end-Vector2(42,40))
	check(guide.opened and guide.venue==1)
	for i in 6:
		click(front.middle()+guide.pos(guide.data.chains[i][1]))
		check(guide.chain==i)
	click(front.middle()+guide.box(8).get_center())
	check(guide.mask==1)
	click(front.middle()+guide.box(6).get_center())
	check(not guide.opened and duel.revision==revision and duel.host_ready)
	click(front.rect(front.venue_row).end-Vector2(42,40))
	click(front.middle()+guide.box(9).get_center())
	check(not guide.opened and duel.config.venue==1 and not duel.host_ready)
	click(front.rect(front.preset_row).end-Vector2(21,19))
	check(duel.preset_index()==2 and duel.config.minutes==22 and duel.config.venue==1)
	front.queue_free()
	await process_frame
	print("Lobby guide: failures=",failures)
	quit(int(failures>0))
