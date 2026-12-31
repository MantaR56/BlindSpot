extends RefCounted

# Private simulation. Only the ordinary watch animation enters snapshots.
const ALERT := 70.0
const MAXIMUM := 100.0
var level := 0.0
var delay := 0.0
var gesture := 0.0
var calming := false

func raise_by(points:float) -> void:
	var previous := level
	level = minf(MAXIMUM,level+points)
	if previous<ALERT and level>=ALERT:
		delay = maxf(delay,randf_range(3.,5.))

func tick(dt:float,action:String,busy:bool,relaxing:bool) -> bool:
	calming = relaxing and not busy and level>0
	if not busy:
		level = maxf(0.,level-dt*(6.0 if calming else .38))
	delay = maxf(0.,delay-dt)
	if busy or relaxing or action not in ["idle","walk"]:
		gesture = 0
		return false
	gesture = maxf(0.,gesture-dt)
	if level>=ALERT and delay<=0:
		gesture = 1.65
		delay = randf_range(10.,16.)
	return gesture>0
