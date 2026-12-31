extends RefCounted

const RANGE := 4.5
const WINDOW := 3.0
const SLOTS := [8,2,4]
var team := {}
var outlines := preload("res://src/outlines.gd").new()
var watching := false
var scan_left := 0.0

func sees(game) -> bool:
	var target:Vector3 = game.player.position+Vector3.UP*(1.1 if game.player.chair>=0 else 1.4)
	for index in team:
		var staff = game.people[index]
		var offset:Vector2 = game.player.place-staff.place
		if offset.length_squared()>RANGE*RANGE: continue
		var forward:Vector3 = -staff.body.global_basis.z
		if Vector2(forward.x,forward.z).dot(offset.normalized())<.34: continue
		var ray := PhysicsRayQueryParameters3D.create(staff.position+Vector3.UP*1.6,target,1|8)
		if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return true
	return false

func tick(game,dt:float,completed:bool) -> void:
	if team.is_empty(): return
	var d = game.duel
	d.report_left = maxf(0.,d.report_left-dt)
	if d.report_left<=0: d.report_id = -1
	scan_left -= dt
	if completed or scan_left<=0:
		watching = sees(game)
		scan_left = .1
	if completed and watching:
		d.report_id = game.stream.order.find(0) if game.in_match() else 0
		d.report_left = WINDOW
