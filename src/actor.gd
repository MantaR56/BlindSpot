extends CharacterBody3D

const Model = preload("res://src/guest_model.gd")
const Estate = preload("res://src/estate.gd")
const HABITS := ["talk","inspect","idle","drink"]
var body := Model.new()
var appearance: int
var pid: int
var role: String
var preference: String
var seat := -1
var hub := -1
var chair := -1
var rise := Vector2.ZERO
var voice := ""
var seated:bool:
	get: return action.begins_with("sit")
var points := PackedVector2Array()
var cursor := 0
var rest := 0.0
var phase := 0.0
var action := "idle"
var patrol := false
# Only the authority chooses itineraries. Replicas receive normal action/pose frames.
var recent: Array[Vector2] = []
var next_watch := 0.
var watch_left := 0.
var visit_time := 0.
var gesture := ""
var gesture_start := 0.
var greeting := Vector2.ZERO
var stride := 1.
var room := ""
var last_sample := Vector2.ZERO
var stuck := 0.0
var rng := RandomNumberGenerator.new()
var decision_time := 0.0
var crowd_turn := Vector2.ZERO
var think_in := 0.0
var reached := 0
var retries := 0
var restricted: bool
var place: Vector2:
	get: return Vector2(position.x,position.z)

func setup(id:int, kind:String, seed_value:int, variant: int = -1) -> void:
	pid = id
	role = kind
	restricted = kind in ["guest","vip"]
	rng.seed = seed_value + id*719
	preference = HABITS[rng.randi_range(0,3)]
	if role=="guard": preference = "idle"
	if role=="staff": preference = "drink"
	collision_layer = 2
	collision_mask = 19 | (4 if restricted else 0)
	motion_mode = MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = .31
	cap.height = 1.77
	shape.position.y = .89
	shape.shape = cap
	add_child(shape)
	add_child(body)
	appearance = variant if variant>=0 else id+seed_value%17
	body.setup(appearance,role)
	body.rotation.y = rng.randf_range(-PI,PI)
	rest = rng.randf_range(.1,2.4)
	phase = rng.randf()*TAU
	next_watch = rng.randf_range(4.,35.)

func release(house: Estate) -> void:
	if seat>=0:
		house.seats[seat].owner = -1
	seat = -1
	visit_time = 0.
	watch_left = 0.
	gesture = ""
	points.clear()
	rest = 0
	cursor = 0
	stuck = 0
	think_in = 0
	crowd_turn = Vector2.ZERO

# Open-air idle spots all face the centre, but each is a different destination.
func visit_location(s:Dictionary) -> Vector2:
	return s.p if s.action=="idle" else s.face

func choose(house: Estate) -> void:
	var pick := -1
	var best := -1.0
	# Occasionally browse a neighbourhood instead of always crossing the map.
	var local := restricted and rng.randf()<.45
	for i in house.seats.size():
		var s := house.seats[i]
		var pt: Vector2 = s.p
		if s.action=="visit" and (role!="guest" or s.p.x==house.chairs[house.resident].x): continue
		if s.owner!=-1 or (restricted and house.zone(pt)=="Архив"): continue
		var distance := place.distance_to(pt)
		if distance<1.6: continue
		if patrol and s.action in ["talk","visit"]: continue
		var score := rng.randf() / (1.0+distance*.029)
		if patrol and house.zone(pt)!=house.zone(place): score *= 4.0
		if local and distance<6.5: score *= 1.42
		if restricted and visit_location(s) in recent: score *= .28
		if s.action=="talk":
			score *= 1.19
			if house.occupied_hubs.has(s.face): score *= 1.42
		if s.action==preference and rng.randf()<.24: score *= 1.55
		if s.action=="visit" and preference=="talk": score *= 1.55
		if not restricted and house.zone(pt)=="Архив": score *= 1.4
		if score>best:
			pick = i
			best = score
	if pick>=0:
		points = house.route(place,house.seats[pick].p,restricted)
	if points.is_empty():
		rest = .7
		return
	seat = pick
	if restricted: stride = rng.randf_range(.89,1.05)
	house.seats[pick].owner = pid
	cursor = 0
	last_sample = place
	stuck = 0.0

func begin_visit(house:Estate, people:Array, s:Dictionary) -> void:
	gesture = ""
	if patrol or s.action=="visit": return
	recent.push_front(visit_location(s))
	if recent.size()>2: recent.pop_back()
	if s.action=="talk": return
	# A gesture happens once per visit, after settling in and before leaving.
	gesture_start = rng.randf_range(.35,maxf(.35,rest-2.25))
	if s.action=="idle":
		var nearest := 3.2
		for other in people:
			if other==self or other.hub>=0 or other.chair>=0: continue
			var distance := place.distance_to(other.place)
			if distance>=nearest or not house.clear_segment(place,other.place,restricted): continue
			greeting = other.place
			nearest = distance
		if nearest<3.2 and rng.randf()<(.85 if preference=="talk" else .45):
			gesture = "wave"
			gesture_start = .25
		elif rng.randf()<.48:
			gesture = "watch"
	elif s.action=="inspect" and s.face==house.tables[0] and rng.randf()<.33:
		gesture = "swap"
	elif s.action=="read" and rng.randf()<.33:
		gesture = "file"

func rest_pose(house:Estate, people:Array, delta:float) -> void:
	var s := house.seats[seat]
	if visit_time==0.: begin_visit(house,people,s)
	visit_time += delta
	var focus:Vector2 = s.face
	action = "idle"
	if s.action=="talk":
		if voice: action = voice
	elif s.action!="visit" and visit_time>.24 and rest>.33:
		action = s.action
		if gesture and visit_time>=gesture_start and visit_time<gesture_start+1.65:
			action = gesture
			if gesture=="wave": focus = greeting
	turn(focus-place,delta)

func steer(house:Estate, people:Array, delta:float) -> Vector2:
	decision_time += delta
	if rest>0:
		rest -= delta
		if seat>=0: rest_pose(house,people,delta)
		else: action = "idle"
		if rest<=0: release(house)
		return Vector2.ZERO
	if seat<0: choose(house)
	if seat<0: return Vector2.ZERO
	while cursor<points.size() and place.distance_to(points[cursor])<(.56 if cursor==points.size()-1 else .32):
		cursor+=1
	if cursor>=points.size():
		rest = rng.randf_range(8.0,16.0) if house.seats[seat].action=="talk" else rng.randf_range(3.2,8.0)
		if patrol: rest = rng.randf_range(.45,1.3)
		elif house.seats[seat].action==preference: rest *= 1.16
		reached += 1
		action = "idle"
		return Vector2.ZERO
	stuck += delta
	if place.distance_to(last_sample)>.55:
		stuck = 0
		last_sample = place
	if stuck>2.8:
		if OS.get_cmdline_user_args().has("--trace"):
			print(pid," ",place," → ",points[cursor])
		retries += 1
		release(house)
		rest = rng.randf_range(.2,.8)
		action = "idle"
		return Vector2.ZERO
	var aim := (points[cursor]-place).normalized()
	if cursor<points.size()-1 and place.distance_to(points[cursor])<.9 and house.clear_segment(place,points[cursor+1],restricted):
		cursor += 1
		aim = (points[cursor]-place).normalized()
	# Use elapsed walking time, independent of the throttled obstacle scan.
	if restricted:
		next_watch -= delta
		if next_watch<=0.:
			watch_left = 1.55
			next_watch = rng.randf_range(29.,61.)
		watch_left = maxf(0.,watch_left-delta)
	action = "watch" if watch_left>0 else "walk"
	think_in -= delta
	if think_in>0: return (aim+crowd_turn).normalized()
	think_in = .066
	var push := Vector2.ZERO
	for other in people:
		if other.pid==pid: continue
		var gap:Vector2 = place-other.place
		if gap.length_squared()>1.1: continue
		var near := 1.05-gap.length()
		if near>0:
			push += gap.normalized()*near*1.8
			if gap.dot(aim)<-.24: push+=Vector2(-aim.y,aim.x)*near*2.35
	crowd_turn = push
	return (aim+push).normalized()

func turn(d:Vector2,delta:float) -> void:
	if d.length_squared()>.001:
		body.rotation.y = rotate_toward(body.rotation.y,atan2(-d.x,-d.y),delta*3.9)

# Shared by manual control, temporary autopilot and NPCs.
func step(d:Vector2,delta:float) -> void:
	body.position = body.position.move_toward(Vector3.ZERO,delta*4.6)
	if chair>=0:
		velocity = Vector3.ZERO
		body.animate(phase,0,action,delta)
		return
	turn(d,delta)
	var nose := -body.transform.basis.z
	var heading := nose.dot(Vector3(d.x,0,d.y))
	var target := nose*1.65*maxf(0,heading)*(stride if seat>=0 else 1.)
	if heading<.75:
		velocity = velocity.move_toward(Vector3.ZERO,delta*3.0)
	if seat>=0 and cursor<points.size() and place.distance_to(points[cursor])<.85:
		target *= .61
	velocity = velocity.move_toward(target,4.7*delta)
	move_and_slide()
	var pace := get_real_velocity().length()
	phase += pace*delta*5.25
	body.animate(phase,pace,action,delta)

# Use visible group membership only. Works with shuffled replicas and replay.
static func face_speakers(people:Array,dt:float) -> void:
	var speakers := {}
	for a in people:
		if a.hub>=0 and a.action in ["talk","sit_talk"]: speakers[a.hub] = a
	if speakers.is_empty(): return
	var blend := 1.0-exp(-8.*dt)
	for a in people:
		if not speakers.has(a.hub) or a.action not in ["listen","sit_listen"]: continue
		var gap:Vector2 = speakers[a.hub].place-a.place
		if gap.length_squared()<.01: continue
		var angle := wrapf(atan2(-gap.x,-gap.y)-a.body.rotation.y,-PI,PI)
		var head:Node3D = a.body.head
		head.rotation.y = lerp_angle(head.rotation.y,clampf(angle,-.84,.84),blend)
