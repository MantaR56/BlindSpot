extends RefCounted

# Replicas have no physics. Use the same actor selected by the reticle,
# projecting the ray to its depth, even when aiming at a seated guest.
static func point(game) -> Vector3:
	var camera:Camera3D = game.camera
	var start := camera.global_position
	var ray := -camera.global_basis.z
	var id:int = game.scope.aim
	if id>=0 and id<game.people.size():
		var body:Vector3 = game.people[id].global_position
		var distance := Vector2(body.x-start.x,body.z-start.z).length()
		return start+ray*(distance/maxf(.01,Vector2(ray.x,ray.z).length()))
	var limit := 40.0
	if ray.y<-.001: limit = minf(limit,-start.y/ray.y)
	elif ray.y>.001: limit = minf(limit,(5.0-start.y)/ray.y)
	var end := start+ray*limit
	var query := PhysicsRayQueryParameters3D.create(start,end,1|8,game.house.facade_exclude)
	var hit:Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("position",end)

# HUD projection intentionally ignores occlusion by walls and characters.
static func draw(hud:Control,camera:Camera3D,target:Vector3) -> void:
	if not target.is_finite() or camera.is_position_behind(target): return
	var p := camera.unproject_position(target)
	if not Rect2(Vector2.ZERO,hud.size).grow(12).has_point(p): return
	hud.draw_circle(p,12,Color("ff263333"),true,-1,true)
	hud.draw_circle(p,7,Color("36111dcc"),false,2.5,true)
	hud.draw_circle(p,7,Color("ff7268"),false,1.3,true)
	hud.draw_circle(p,4,Color("ff243d"),true,-1,true)
	hud.draw_circle(p,2,Color("fff0da"),true,-1,true)
