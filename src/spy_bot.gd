extends RefCounted

# The bot supplies the same movement and interaction inputs as a human spy.
# The shared training simulation owns station checks, coughs and completion.
const Training = preload("res://src/training.gd")
const APPROACHES := [
	[Vector2(0,-1.5),Vector2(0,-4.5)],
	[Vector2(-9,-4),Vector2(-11,-4),Vector2(-10,-7)],
	[Vector2(10,4),Vector2(11,7),Vector2(9,7)],
	[Vector2(.5,15.5),Vector2(-.5,15.5)],
	[Vector2(9.5,14.5),Vector2(10,14.5),Vector2(9,14.5)]
]
var rng := RandomNumberGenerator.new()
var jobs: Array[int] = []
var path := PackedVector2Array()
var job := -1
var wait := 0.0
var next_tap := 0.0
var facing := false
var stalled := 0.0
var best := INF
var walk_time := 0.0

func setup(game) -> void:
	rng.seed = game.seed_value + 41383
	for i in Training.CHAINS:
		jobs.insert(rng.randi_range(0,jobs.size()),i)
	blend_in(game)

func blend_in(game) -> void:
	game.set_pilot(true)
	game.pilot = rng.randf_range(5.5,10.0)

func plan(game) -> void:
	job = jobs.pop_front()
	var choices:Array = [game.house.extra_approaches[job-6]] if job>=6 else  [game.house.chairs[1-game.house.resident]-Vector2(0,1.32)] if job==Training.TABLE else APPROACHES[job]
	if game.house.terrace and job<5: choices = [Training.Port.ACCESS[job]]
	var destination:Vector2 = choices[rng.randi_range(0,choices.size()-1)]
	path = game.house.route(game.player.place,destination,true)
	if job==Training.TABLE and not path.is_empty(): path.append(destination+Vector2(0,.5))
	best = INF
	stalled = 0.0
	walk_time = 0.0
	wait = rng.randf_range(.65,1.8)
	next_tap = 0.0

func walk(game,dt:float) -> Vector2:
	var here:Vector2 = game.player.place
	walk_time += dt
	stalled += dt
	while path.size()>1 and (here.distance_to(path[0])<.3 or game.house.clear_segment(here,path[1],true)):
		path.remove_at(0)
		best = INF
	var gap := path[0]-here
	if gap.length()<best-.25:
		best = gap.length()
		stalled = 0
	if stalled>3.0 or walk_time>38:
		# Come back later if a group is blocking the aisle or chair.
		jobs.append(job)
		job = -1
		if game.duel.config.mode and game.player.chair<0: blend_in(game)
		return Vector2.ZERO
	var aim := gap.normalized()
	var avoid := Vector2.ZERO
	for other in game.people:
		if other==game.player: continue
		var away:Vector2 = here-other.place
		if away.length_squared()>1.0 or away.dot(aim)>0: continue
		var weight := 1.0-away.length()
		avoid += (away.normalized()+aim.orthogonal())*weight*2.35
	return (aim+avoid).normalized()

func tick(game,dt:float) -> void:
	facing = false
	var spy = game.player
	var run = game.run
	var security = game.duel.security
	if security.stopped(0) or run.release_required:
		game.advance(dt,Vector2.ZERO,false)
		return
	if job>=0 and security.blocked(job,run.rooms):
		if security.diversions_left>0 and security.guard_left<21.0:
			var destination:int = (security.guard_room+rng.randi_range(1,5))%6
			security.request(game.duel,security.DIVERT,destination)
		elif security.diversions_left==0 and not jobs.is_empty() and spy.chair<0:
			jobs.append(job)
			job = -1
			blend_in(game)
		game.advance(dt,Vector2.ZERO,false)
		return
	if job>=0 and run.done[job]:
		if spy.chair>=0:
			game.chair_action()
			if spy.chair>=0:
				game.advance(dt,Vector2.ZERO,false)
				return
		if job<6: jobs.insert(rng.randi_range(0,mini(2,jobs.size())),run.destinations[job])
		job = -1
		blend_in(game)
	if run.final_left>=0 and game.pilot<=0: blend_in(game)
	if game.pilot>0 or run.cough_left>0:
		game.advance(dt,Vector2.ZERO,false)
		return
	if job<0: plan(game)
	if job==Training.TABLE and game.party.chair_near>=0: game.chair_action()
	if game.station!=job:
		if path.is_empty():
			jobs.append(job)
			job = -1
			game.advance(dt,Vector2.ZERO,false)
		else:
			game.advance(dt,walk(game,dt),false)
		return
	facing = job==Training.WINDOW
	wait -= dt
	next_tap -= dt
	if wait>0:
		spy.turn(game.objective_position(job)-spy.place,dt)
		game.advance(dt,Vector2.ZERO,false)
		return
	var hold := job!=Training.PIANO or next_tap<=0
	if hold and job==Training.PIANO: next_tap = rng.randf_range(.6,1.2)
	game.advance(dt,Vector2.ZERO,hold)
