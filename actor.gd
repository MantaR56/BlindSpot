extends CharacterBody3D
var controlled := false
var automatic := false
var target := Vector3.ZERO
var wait_time := 0.0
var phase := 0.0
var body: Node3D
var legs: Array[Node3D] = []
var rng := RandomNumberGenerator.new()

func setup(color: Color, player: bool) -> void:
	controlled = player
	rng.randomize()
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.65
	collision.shape = capsule
	collision.position.y = 0.825
	add_child(collision)
	body = Node3D.new()
	add_child(body)
	part(Vector3(0,1.05,0), Vector3(0.52,0.65,0.32), color, body)
	part(Vector3(0,1.53,0), Vector3(0.32,0.32,0.32), Color(0.76,0.58,0.43), body)
	for side in [-1,1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side*0.14,0.72,0)
		body.add_child(pivot)
		part(Vector3(0,-0.32,0), Vector3(0.21,0.64,0.23), Color(0.13,0.15,0.19), pivot)
		legs.append(pivot)
		part(Vector3(side*0.34,1.02,0), Vector3(0.16,0.55,0.19), color, body)
	choose_target()

func part(pos: Vector3, size: Vector3, color: Color, parent: Node3D) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	m.position = pos
	parent.add_child(m)

func choose_target() -> void:
	target = Vector3(rng.randf_range(-10,10),0,rng.randf_range(-7,7))
	wait_time = rng.randf_range(0.5,2.5)

func tick(delta: float, input_dir: Vector3) -> void:
	var desired := input_dir
	if not controlled or automatic:
		if wait_time > 0:
			wait_time -= delta
			desired = Vector3.ZERO
		else:
			var offset := target-position
			offset.y = 0
			if offset.length() < 0.5:
				choose_target()
				desired = Vector3.ZERO
			else:
				desired = offset.normalized()
	if desired.length() > 0.1:
		var angle := atan2(-desired.x,-desired.z)
		body.rotation.y = rotate_toward(body.rotation.y,angle,delta*3.0)
		var forward := -body.transform.basis.z
		desired = forward * maxf(0.0,forward.dot(desired.normalized()))
	velocity.x = move_toward(velocity.x,desired.x*1.65,delta*4.0)
	velocity.z = move_toward(velocity.z,desired.z*1.65,delta*4.0)
	velocity.y = -0.5
	move_and_slide()
	phase += Vector2(velocity.x,velocity.z).length()*delta*6.0
	for i in range(legs.size()):
		legs[i].rotation.x = sin(phase+i*PI)*0.45*minf(1.0,Vector2(velocity.x,velocity.z).length())
