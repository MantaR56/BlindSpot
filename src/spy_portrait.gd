extends SubViewport

# Rebuild from the original outfit so the observer's lowlight, outline and
# the first-person camera's visibility changes never affect the reveal.
const Model = preload("res://src/guest_model.gd")
var appearance:int
var role:String

func setup(actor) -> void:
	appearance = actor.appearance
	role = actor.role
	size = Vector2i(528,792)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_ONCE
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = 2.12
	lens.position = Vector3(0,.92,3)
	lens.environment = Environment.new()
	lens.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lens.environment.ambient_light_color = Color("deeaff")
	lens.environment.ambient_light_energy = .66
	add_child(lens)
	for back in [false,true]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-26,-137 if back else 32,0)
		light.light_color = Color("a6ede8" if back else "fff0da")
		light.light_energy = 1.15 if back else 1.75
		add_child(light)
	var model := Model.new()
	add_child(model)
	model.setup(appearance,role)
	model.rotation.y = PI+.28
	model.animate(0,0,"idle",.3)
