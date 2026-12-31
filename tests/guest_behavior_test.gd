extends SceneTree

const Actor = preload("res://src/actor.gd")
const Estate = preload("res://src/estate.gd")
var failures := 0

func expect(ok:bool,what:String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ",what)

func _initialize() -> void:
	var house := Estate.new()
	var a := Actor.new()
	a.add_child(a.body)
	a.pid = 1
	a.rng.seed = 120
	a.restricted = true
	a.preference = "talk"
	var b := Actor.new()
	b.add_child(b.body)
	b.pid = 2
	b.position.x = 2.
	var guests := [a,b]
	house.spot(Vector2.ZERO,Vector2.UP,"idle")
	house.spot(Vector2.ZERO,Vector2.LEFT,"talk")
	house.spot(Vector2.ZERO,Vector2.RIGHT,"read")
	var greetings := 0
	for i in 12:
		a.seat = 0
		a.rest = 6.
		a.steer(house,guests,.4)
		if a.action=="wave": greetings += 1
		a.steer(house,guests,1.8)
		expect(a.action!="wave","wave has an end")
		a.release(house)
	expect(greetings>0,"visible guests receive greetings")
	house.walls.append(Rect2(.9,-1,.1,2))
	for i in 12:
		a.seat = 0
		a.rest = 6.
		a.steer(house,guests,.4)
		expect(a.gesture!="wave","no greeting through wall")
		a.release(house)
	a.seat = 1
	a.rest = 15.
	for voice in ["talk","listen",""]:
		a.voice = voice
		a.steer(house,guests,.5)
		expect(a.action==(voice if voice else "idle"),"conversation overrides gestures")
	a.release(house)
	a.seat = 2
	a.rest = 7.
	a.steer(house,guests,.1)
	expect(a.recent==[Vector2.RIGHT,Vector2.LEFT],"memory covers two latest visits")
	a.release(house)
	a.seat = 2
	a.points = PackedVector2Array([Vector2.UP*5])
	a.next_watch = .1
	for i in 120:
		a.steer(house,guests,1./60)
		if i==10: expect(a.action=="watch","watch while walking")
	expect(a.action=="walk","watch uses simulation seconds")
	a.release(house)
	a.patrol = true
	a.seat = 0
	a.rest = .6
	a.steer(house,guests,.3)
	expect(a.gesture=="" and a.action=="idle","patrol does not stop to greet")
	a.free()
	b.free()
	house.free()
	print("Guest habits and timing: failures=",failures)
	quit(1 if failures else 0)
