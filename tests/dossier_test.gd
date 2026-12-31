extends SceneTree

const Dossier = preload("res://src/dossier.gd")
const Training = preload("res://src/training.gd")
const Estate = preload("res://src/estate.gd")
var failures := 0

func check(ok:bool):
	if not ok:
		failures += 1
		print_stack()

func _initialize():
	var house := Estate.new()
	for venue in 2:
		house.terrace = venue==1
		var points:Array = Training.Port.POINTS if venue else house.targets+house.extra_targets
		var layouts := []
		for mask in 8:
			var map := Dossier.get_map(venue,mask)
			var run := Training.new()
			if venue: run.use_port()
			run.configure_routes(mask)
			var ids := []
			var layout := []
			check(map.chains.size()==Training.CHAINS)
			for i in Training.CHAINS:
				var pair:Array = map.chains[i]
				check(pair.size()==2 and pair[0].id==i and pair[1].id==run.destinations[i])
				layout.append(pair[1].id)
				for step in pair:
					var id:int = step.id
					check(not ids.has(id))
					ids.append(id)
					check(step.job==run.labels[id] and step.room==house.label(run.rooms[id]))
					check(step.point==points[id] and map.bounds.has_point(step.point))
					check(step.before!=step.after and step.before!="" and step.after!="")
					check(step.cover==run.covers[id] and step.prop!="")
					check(step.alt!=step.job and step.alt.is_empty()==(id<Training.CHAINS))
					var located := false
					for zone in map.zones:
						if step.room==zone[0] and zone[1].has_point(step.point): located = true
					check(located)
			check(not layouts.has(layout))
			layouts.append(layout)
	house.free()
	print("Lobby dossiers, both maps and all route masks: failures=",failures)
	quit(1 if failures else 0)
