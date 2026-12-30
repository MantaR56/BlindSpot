extends SceneTree
const Training = preload("res://src/training.gd")
const Duel = preload("res://src/duel.gd")
var failures := 0

func expect(ok:bool,label:String):
	if not ok:
		failures += 1
		printerr("FAIL: ",label)

func _initialize():
	var seen := {}
	for mask in 8:
		for required in range(1,7):
			var run = Training.new()
			run.configure_routes(mask)
			run.required = required
			seen[str(run.destinations)] = true
			var ids = run.destinations.duplicate()
			ids.sort()
			expect(ids==range(6,12),"no duplicate destinations")
			for chain in 6:
				var target:int = run.destinations[chain]
				expect(run.ROOMS[chain]!=run.ROOMS[target],"two different rooms")
				expect(Duel.TASKS.has(run.labels[target]),"post-match label")
				expect(not run.available(target),"locked destination")
				if chain>=required: continue
				if chain==4:
					for i in 3:
						run.update(.6,chain,false)
						run.update(.1,chain,true)
				else: run.update(3.2,chain,true)
				expect(run.step_for(chain)==target and run.available(target),"correct destination")
				expect(run.update(3.2,target,true),"complete destination")
				expect(run.completed_chains()==chain+1,"one reward per pair")
				expect((run.final_left>=0)==(chain+1==required),"correct win threshold")
	expect(seen.size()==8,"eight distinct layouts")
	print("Mission routes: failures=",failures)
	quit(failures)
