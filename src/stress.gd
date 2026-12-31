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
		delay = maxf(delay,randf_range(1.5,2.5))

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
		delay = randf_range(4.,7.)
	return gesture>0

const CRITICAL := 90.0
var cough_delay := 0.0

func cough_due(dt:float,run,stopped:bool) -> bool:
	cough_delay = maxf(0.,cough_delay-dt)
	# Count a regular interruption cough too, without doubling its penalty.
	if run.cough_left>0:
		cough_delay = 9.
		return false
	if level<CRITICAL or stopped or run.active>=0 or cough_delay>0: return false
	cough_delay = 10.
	gesture = 0.
	return true
