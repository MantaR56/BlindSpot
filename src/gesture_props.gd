extends RefCounted

# Props share one indexed vertex-coloured mesh per design, bound to the
# animated palm. The paper has separate printed details on its two faces.
static var built := {}
const GOLD := Color("f5bd61")
const IVORY := Color("fff3d4")
const SEAL := Color("bb3443")
const BLUE := Color("184761")
const INK := Color("1b2031")
var st := SurfaceTool.new()

static func get_mesh(kind:String) -> ArrayMesh:
	if not built.has(kind):
		built[kind] = new().build(kind)
	return built[kind]

func piece(mesh:PrimitiveMesh,at:Vector3,c:Color,turn:=0.) -> void:
	var arrays := mesh.get_mesh_arrays()
	var basis := Basis(Vector3.BACK,turn)
	for i in arrays[Mesh.ARRAY_INDEX]:
		st.set_color(c)
		st.set_normal(basis*arrays[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(at+basis*arrays[Mesh.ARRAY_VERTEX][i])

func card(c:Color,x:float,y:float,z:float,w:float,h:float,d:float,a:=0.) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(w,h,d)
	piece(m,Vector3(x,y,z),c,a)

func bead(c:Color,x:float,y:float,z:float,r:float) -> void:
	var m := SphereMesh.new()
	m.radial_segments = 8
	m.rings = 4
	m.height = r*2
	m.radius = r
	piece(m,Vector3(x,y,z),c)

func build(kind:String) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"swap":
			var ring := TorusMesh.new()
			ring.inner_radius = .022
			ring.outer_radius = .033
			ring.rings = 16
			ring.ring_segments = 6
			piece(ring,Vector3(0,.026,0),GOLD)
			bead(Color("49d6e0"),0,.032,-.029,.014)
		"bug":
			card(INK,0,.026,0,.061,.036,.03)
			card(GOLD,0,.041,0,.063,.008,.032)
			bead(SEAL,0,.025,-.016,.009)
			card(INK,.023,.057,0,.005,.033,.005)
		"sit_note":
			card(IVORY,.0,.028,0,.18,.102,.008)
			for s in [-1,1]:
				card(GOLD,.044*s,.054,.005,.103,.005,.003,.5*s)
			bead(SEAL,0,.03,.004,.015)
		"file":
			card(Color("763335"),0,.055,0,.26,.29,.026)
			card(IVORY,.006,.062,0,.252,.291,.019)
			card(GOLD,-.109,.055,0,.011,.29,.03)
			for s in [-1,1]:
				card(GOLD,0,.097,.014*s,.135,.053,.004)
				card(INK,0,.103,.017*s,.107,.006,.002)
				card(INK,0,.088,.017*s,.061,.006,.002)
				card(GOLD,.069,-.041,.014*s,.046,.046,.003,.7854)
				card(SEAL,.069,-.041,.016*s,.029,.029,.003,.7854)
		"tablet":
			card(INK,0,.048,0,.302,.198,.018)
			card(GOLD,0,.048,.010,.281,.178,.003)
			card(BLUE,0,.048,.012,.274,.171,.003)
			for i in 6:
				var x := (i%3-1)*.087
				var y := .048+(.038 if i<3 else -.038)
				card(Color("5b9eaa") if i else Color("96e5cd"),x,y,.015,.079,.068,.002)
				card(INK,x-.015,y-.02,.017,.041,.006,.002)
			bead(GOLD,-.121,.119,-.011,.009)
			card(GOLD,0,.048,-.011,.035,.035,.003,.7854)
		"score","read":
			card(IVORY,0,.049,0,.291,.213,.009)
			card(BLUE,0,.049,-.006,.294,.218,.005)
			card(GOLD,0,.049,-.009,.276,.20,.003)
			card(BLUE,0,.049,-.011,.267,.191,.003)
			card(GOLD,0,.049,-.014,.055,.055,.003,.7854)
			for s in [-1,1]:
				card(GOLD,.081*s,.049,-.014,.065,.005,.002)
				card(BLUE,.067*s,.126,.005,.094,.011,.003)
				for i in 5:
					card(INK,.067*s,.097-.013*i,.006,.102,.003,.003)
				if kind=="read":
					for i in 4:
						card(INK,.067*s,.017-.011*i,.006,.089,.003,.003)
				else:
					for i in 3:
						card(SEAL,(.033+.032*i)*s,.0,.006,.019,.019,.004,.7854)
			card(GOLD,0,.049,.006,.005,.212,.003)
	st.index()
	var result := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .52
	result.surface_set_material(0,mat)
	return result
