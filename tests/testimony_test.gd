extends SceneTree

const Testimony = preload("res://src/testimony.gd")
const Training = preload("res://src/training.gd")
var failures := 0

func expect(ok:bool,label:String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ",label)

func _initialize() -> void:
	var facts := Testimony.new()
	var game := {"seed_value":42,"people":[]}
	for i in 61:
		game.people.append({"pid":i,"preference":"talk","room":"Архив","action":"idle","chair":-1})
	expect(Testimony.QUESTIONS.size()==9,"nine topics")
	for i in 6:
		game.people[i].room = Training.ROOMS[i]
	game.people[0].action = "sit_cough"
	game.people[1].action = "listen"
	game.people[2].action = "sit_talk"
	game.people[3].action = "sit_note"
	game.people[4].action = "cough"
	game.people[5].chair = 0
	facts.observe(game)
	for i in 6:
		for q in 6: expect(facts.truth(i,q)==(i==q),"room belongs to one guest")
		game.people[i].room = "Архив"
		game.people[i].action = "idle"
		game.people[i].chair = -1
	facts.observe(game)
	expect(facts.truth(0,0) and facts.truth(0,8) and facts.truth(0,7),"past seated cough and visit")
	expect(facts.truth(1,6) and not facts.truth(1,7),"listener")
	expect(facts.truth(2,6) and facts.truth(2,7),"seated speaker")
	expect(facts.truth(3,7) and not facts.truth(3,6),"seated task")
	expect(facts.truth(4,8) and not facts.truth(4,7),"standing cough")
	expect(facts.truth(5,7) and not facts.truth(5,8),"chair")
	game.people[0].room = "Бар"
	facts.observe(game)
	expect(facts.truth(0,1) and facts.truth(0,0),"multiple visits")
	var liars := 0
	for i in game.people.size():
		var count := 0
		for q in Testimony.QUESTIONS.size():
			var answer := facts.npc_answer(i,q)
			expect(answer==facts.npc_answer(i,q),"repeatable answer")
			if answer!=facts.truth(i,q): count += 1
		expect(count<=1,"one evasive topic at most")
		liars += count
	expect(liars>0 and liars<game.people.size(),"mixed dispositions")
	expect(not facts.truth(-1,0) and not facts.npc_answer(61,1) and not facts.truth(0,9),"invalid queries")
	facts.clear()
	facts.observe(game)
	expect(not facts.truth(0,0) and not facts.truth(0,8),"new round clears history")
	print("Testimony facts + NPC answers: failures=",failures)
	quit(1 if failures else 0)
