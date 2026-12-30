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
static func draw(hud:Control,camera:Camera3D,target:Vector3,origin:=Vector3.INF) -> void:
	if not target.is_finite(): return
	if origin.is_finite(): beam(hud,camera,origin,target)
	if camera.is_position_behind(target): return
	var p := camera.unproject_position(target)
	if not Rect2(Vector2.ZERO,hud.size).grow(12).has_point(p): return
	hud.draw_circle(p,12,Color("ff263333"),true,-1,true)
	hud.draw_circle(p,7,Color("36111dcc"),false,2.5,true)
	hud.draw_circle(p,7,Color("ff7268"),false,1.3,true)
	hud.draw_circle(p,4,Color("ff243d"),true,-1,true)
	hud.draw_circle(p,2,Color("fff0da"),true,-1,true)

# Clip in camera space first so a source behind the spy cannot invert the beam.
# Then intersect with the HUD to avoid drawing huge segments near the camera.
static func projected(camera:Camera3D,size:Vector2,a:Vector3,b:Vector3) -> PackedVector2Array:
	var near := camera.near+.01
	var da := -camera.to_local(a).z
	var db := -camera.to_local(b).z
	if da<near and db<near: return []
	if da<near: a = a.lerp(b,(near-da)/(db-da))
	elif db<near: b = b.lerp(a,(near-db)/(da-db))
	var start := camera.unproject_position(a)
	var delta := camera.unproject_position(b)-start
	var lo := 0.
	var hi := 1.
	for k in 2:
		if absf(delta[k])<.0001:
			if start[k]<0 or start[k]>size[k]: return []
			continue
		var t0 := -start[k]/delta[k]
		var t1 := (size[k]-start[k])/delta[k]
		lo = maxf(lo,minf(t0,t1))
		hi = minf(hi,maxf(t0,t1))
	if lo>=hi: return []
	return [start+delta*lo,start+delta*hi]

static func beam(hud:Control,camera:Camera3D,origin:Vector3,target:Vector3) -> void:
	var ends := projected(camera,hud.size,origin,target)
	if ends.is_empty(): return
	var a := ends[0]
	var b := ends[1]
	var length := a.distance_to(b)
	if length<2: return
	var dir := (b-a)/length
	hud.draw_line(a,b,Color("fa25432a"),6,true)
	hud.draw_line(a,b,Color("ff465bdd"),1.7,true)
	# Chevrons always run from the sniper toward the sight point.
	var count := clampi(ceili(length/190.),1,8)
	if length>36:
		for i in count:
			var tip := a+dir*(length*(i+.5)/count+4)
			for side in [-1,1]:
				hud.draw_line(tip-dir*9+dir.orthogonal()*4*side,tip,Color("ffbfac"),1.8,true)
	if camera.is_position_in_frustum(origin):
		hud.draw_circle(a,7,Color("40111dcc"))
		hud.draw_circle(a,6,Color("ff697b"),false,1.6,true)
