extends SceneTree
const Training = preload("res://src/training.gd")
var failures := 0

func expect(ok:bool,label:String):
	if not ok:
		printerr("FAIL: ",label)
		failures += 1

func _initialize():
	var run = Training.new()
	for i in 2:
		run.update(3.,i,true)
		run.update(.1,-1,false)
	expect(run.stress.level==44,"two completed steps")
	run.update(.1,2,true)
	run.update(.1,2,false)
	var s = run.stress
	expect(s.level==76 and run.failures==1,"interruption")
	expect(not s.tick(1.25,"cough",true,false),"cough priority")
	expect(not s.tick(.2,"idle",false,false),"grace period")
	expect(s.tick(4.,"walk",false,false),"watch")
	expect(not s.tick(.1,"read",true,false),"mission priority")
	expect(not s.tick(1.,"idle",false,false),"cooldown")
	s.tick(2.4,"talk",false,true)
	expect(s.level<70 and s.calming,"conversation calms")
	expect(s.delay<=7.0,"short watch interval")
	run.cough_left = 0
	s.level = 89.99
	expect(not s.cough_due(.01,run,false),"below critical")
	s.level = 90
	expect(s.cough_due(.01,run,false),"critical cough")
	expect(not s.cough_due(5.,run,false),"critical cooldown")
	run.active = 2
	expect(not s.cough_due(6.,run,false),"defer during mission")
	run.active = -1
	expect(s.cough_due(.01,run,false),"cough after mission")
	s.raise_by(120)
	expect(s.level==100,"cap")
	s.tick(20.,"sit_read",false,true)
	expect(s.level==0,"seat recovery")
	run = Training.new()
	run.stress_enabled = false
	run.update(3.,0,true)
	run.update(.1,1,true)
	run.update(.1,1,false)
	expect(run.stress.level==0 and run.done[0] and run.failures==1,"disabled preserves cough")
	print("Stress: failures=",failures)
	quit(int(failures>0))
