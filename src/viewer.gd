extends RefCounted
const Stream = preload("res://src/audience.gd")
const Actor = preload("res://src/actor.gd")
var target := -1
var frozen := false
var finished := false
var elapsed := 0
var markers: Array[Vector3] = []
var speeds: Array[float] = []
var angles: Array[float] = []
var phases: Array[float] = []
var age := 0.0
var hide_ui := false

func apply(game, data:PackedByteArray) -> bool:
	var cough_mode := (data[5]>>3)&3
	if cough_mode>2 or data.decode_u16(10)>4095: return false
	var first := markers.is_empty()
	var outdoor := (data[5]&32)!=0
	if first and not game.in_match(): game.select_venue(outdoor)
	if game.house.terrace!=outdoor: return false
	if first: game.house.set_cameras((data[5]&64)!=0)
	if first:
		for a in game.people:
			a.visible = false
			a.queue_free()
		game.people.clear()
		game.player = null
		game.population = data[4]-1
		game.camera.position = Vector3(0,3.55,7.8)
		game.yaw = 0
		game.pitch = -.32
		game.pilot = 0
		game.station = -1
	elif markers.size()!=data[4]: return false
	frozen = (data[5]&1)!=0
	finished = (data[5]&2)!=0
	game.house.apply_traces(data.decode_u16(10))
	elapsed = data.decode_u32(6)/1000
	age = 0.0
	for i in data[4]:
		var off := Stream.HEADER+i*Stream.ROW
		if first:
			var replica := Actor.new()
			game.add_child(replica)
			replica.setup(i,Stream.ROLES[data[off+10]],0,data.decode_u16(off+11))
			replica.collision_layer = 0
			replica.collision_mask = 0
			game.people.append(replica)
			markers.append(Vector3.ZERO)
			angles.append(0)
			phases.append(0)
			speeds.append(0)
		var a:Actor = game.people[i]
		markers[i] = Vector3(data.decode_s16(off)*.001,0,data.decode_s16(off+2)*.001)
		angles[i] = data.decode_s16(off+4)*.0001
		phases[i] = data.decode_u16(off+6)*.0001
		speeds[i] = data[off+8]*.01
		a.body.cough_mode = cough_mode
		a.action = Stream.ACTS[data[off+9]]
		a.hub = data[off+13]-1
		if a.hub>=game.house.circles.size(): return false
		if first:
			a.position = markers[i]
			a.body.rotation.y = angles[i]
			a.phase = phases[i]
			a.body.animate(a.phase,speeds[i],a.action,.1)
	return true

func animate(people:Array,dt:float) -> void:
	var weight := clampf(dt/maxf(.001,Stream.RATE-age),0,1)
	age += dt
	for i in people.size():
		var a:Actor = people[i]
		a.position = a.position.lerp(markers[i],weight)
		a.body.rotation.y = lerp_angle(a.body.rotation.y,angles[i],weight)
		a.phase = lerp_angle(a.phase,phases[i],weight)
		if a.body.sound: a.body.sound.stream_paused = frozen
		if not frozen and not finished: a.body.animate(a.phase,speeds[i],a.action,dt)
	if not frozen and not finished: Actor.face_speakers(people,dt)

func select(game,step:int) -> void:
	if target>=0: game.people[target].body.visible = true
	if step==0:
		target = -1
		game.camera.fov = 63
		return
	if target<0:
		var closest := INF
		for i in game.people.size():
			var p:Vector3 = game.people[i].position+Vector3.UP*1.35
			if game.camera.is_position_behind(p): continue
			var distance:float = game.camera.unproject_position(p).distance_to(game.hud.size*.5)
			if distance<closest:
				target = i
				closest = distance
		if target<0: target = 0
	else: target = posmod(target+step,game.people.size())
	game.camera.fov = 63
	game.pitch = -.26
	game.arm = game.zoom

func fly(game,dt:float) -> void:
	var axes:Vector2 = game.movement()
	var rise := float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
	var dir:Vector3 = game.camera.basis*Vector3(axes.x,0,axes.y)+Vector3.UP*rise
	var move := dir.normalized()*dt*(8.0 if Input.is_key_pressed(KEY_SHIFT) else 3.8)
	var p:Vector3 = game.camera.position
	# Slide along walls, passing through real doors. Ignore avatars and access rules.
	for axis in 3:
		if is_zero_approx(move[axis]): continue
		var offset := Vector3.ZERO
		offset[axis] = move[axis]
		var query := PhysicsRayQueryParameters3D.create(p,p+offset+offset.normalized()*.2,1|8)
		if game.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): p+=offset
	game.camera.position = p.clamp(Vector3(-12.4,.4,-8.4),Vector3(12.4,3.86,16.45))
