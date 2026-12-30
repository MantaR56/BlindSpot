extends RefCounted

# Every moving joint has one indexed mesh, including its ornaments and trim.
# UV.x selects a finish in the shared shader. Local -Z points towards the face.
enum { SKIN, STRIPE, BROCADE, GOLD, CHECK, CHEVRON, SATIN, PEARL, LEATHER }
const BRASS := Color("eeb75c")
const LINEN := Color("faedd4")
const INK := Color("211e2a")
const SOLE := Color("16131c")
static var material:ShaderMaterial
# Reuse geometry on round restarts and when returning to the same portrait.
# Only meshes are shared. Every joint has its own transform.
static var wardrobe := {}
var meshes := {}
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var finishes := PackedVector2Array()
var indices := PackedInt32Array()
var suit:Array
var cloth:Color
var trim:Color
var accent:Color
var leather:Color
var complexion:Color
var finish:int
var gown:bool
var guard:bool
var staff:bool
var vip:bool
var style:int

static func dress(model,k:int,role:String,is_gown:bool,skin:Color,coat:Color) -> void:
	var key := "%d:%s:%s:%s:%s" % [k,role,is_gown,skin.to_html(),coat.to_html()]
	var shoulder := .178 if is_gown else (.232 if role=="guard" else .219)
	if not wardrobe.has(key):
		wardrobe[key] = tailor(k,role,is_gown,skin,coat,shoulder)
		if wardrobe.size()>96: wardrobe.erase(wardrobe.keys()[0])
	var kit:Dictionary = wardrobe[key]
	model.torso = part(kit,model,Vector3.ZERO,"Silhouette")
	for side in [-1,1]:
		var suffix := str(side)
		var upper := part(kit,model.torso,Vector3(side*shoulder,1.333,0),"Sleeve"+suffix)
		model.arms.append(upper)
		model.elbows.append(part(kit,upper,Vector3(0,-.299,0),"Forearm"+suffix))
		var thigh := part(kit,model,Vector3(.091*side,.914,0),"Thigh"+suffix)
		model.legs.append(thigh)
		var shank := part(kit,thigh,Vector3(0,-.421,0),"Calf"+suffix)
		model.knees.append(shank)
		model.ankles.append(part(kit,shank,Vector3(0,-.393,0),"Shoe"+suffix))
	model.glass = part(kit,model.elbows[1],Vector3(-.03,-.308,-.064),"Coupe")
	model.glass.visible = false

static func tailor(k:int,role:String,is_gown:bool,skin:Color,coat:Color,shoulder:float) -> Dictionary:
	var maker := new()
	maker.gown = is_gown
	maker.guard = role=="guard"
	maker.staff = role=="staff"
	maker.vip = role=="vip"
	maker.style = k/2%4
	maker.complexion = skin
	maker.cloth = coat
	maker.trim = Color("963944") if maker.staff else BRASS
	maker.accent = Color(["ab4152","249482","5b70ad","da9d44","743565","29616b"][(k/5+k)%6])
	maker.leather = Color("522b27") if k%3==0 and role=="guest" else INK
	maker.finish = [BROCADE,CHEVRON,SATIN,BROCADE][maker.style] if is_gown else [STRIPE,SATIN,CHECK,STRIPE][maker.style]
	if maker.guard or maker.staff: maker.finish = STRIPE
	maker.make(shoulder)
	return maker.meshes

func vertex(p:Vector3,n:Vector3,c:Color,surface:int) -> void:
	points.append(p)
	normals.append(n)
	colors.append(c)
	finishes.append(Vector2(surface,0))

func join(a:int,b:int,c:int,d:int,flip:=false) -> void:
	if flip:
		indices.append_array(PackedInt32Array([a,c,b,c,d,b]))
	else:
		indices.append_array(PackedInt32Array([a,b,c,c,b,d]))

func bake(label:String) -> void:
	if not material:
		material = ShaderMaterial.new()
		material.shader = preload("res://shaders/tailoring.gdshader")
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = finishes
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	meshes[label] = mesh
	points.clear()
	normals.clear()
	colors.clear()
	finishes.clear()
	indices.clear()

static func part(kit:Dictionary,parent:Node3D,at:Vector3,label:String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = kit[label]
	node.material_override = material
	node.name = label
	node.position = at
	parent.add_child(node)
	return node

# Profiles are [height, x radius, z radius, optional z and x offsets, pleat depth].
func contour(r:Array,a:float) -> Vector3:
	var t:float = 1.0+r[5]*cos(a*12.) if r.size()>5 else 1.0
	return Vector3((r[4] if r.size()>4 else 0)+r[1]*t*sin(a),r[0],(r[3] if r.size()>3 else 0)+r[2]*t*cos(a))

func loft(c:Color,material_id:int,rows:Array,sides:=12,caps:=true) -> void:
	var base := points.size()
	for j in rows.size():
		var r:Array = rows[j]
		for i in sides:
			var a := TAU*i/sides
			var p := contour(r,a)
			var n := Vector3(sin(a)*r[2],0,cos(a)*r[1])
			if r.size()>5: n = n.rotated(Vector3.UP,r[5]*9.*sin(a*12.))
			var v := contour(rows[mini(j+1,rows.size()-1)],a)-contour(rows[maxi(j-1,0)],a)
			n.y = -n.dot(v)/maxf(v.y,.0001)
			vertex(p,n.normalized(),c,material_id)
			if j:
				var p0 := base+(j-1)*sides+i
				var p1 := p0+1 if i+1<sides else p0-i
				join(p0,p0+sides,p1,p1+sides)
	if caps:
		for end in 2:
			var side := base+end*(rows.size()-1)*sides
			for i in range(1,sides-1):
				indices.append(side)
				indices.append(side+i+end)
				indices.append(side+i+1-end)

func gem(c:Color,surface:int,x:float,y:float,z:float,w:float,h:float,d:float,sides:=8) -> void:
	loft(c,surface,[[y-h,w*.25,d*.25,z,x],[y-h*.42,w*.91,d*.91,z,x],[y+h*.42,w*.91,d*.91,z,x],[y+h,w*.25,d*.25,z,x]],sides)

# Draped pieces track their underlying bodice instead of floating above it.
# Each row sets height and the left/right angles from the centre line.
func panel(c:Color,surface:int,rows:Array,back:=false,layer:=.006,steps:=6) -> void:
	var first := points.size()
	for j in rows.size():
		var row:Array = rows[j]
		var y:float = row[0]
		var hi := 1
		while hi<suit.size()-1 and suit[hi][0]<y: hi+=1
		var b:Array = suit[hi]
		var a:Array = suit[hi-1]
		var ratio := clampf((y-a[0])/(b[0]-a[0]),0,1)
		var rx := lerpf(a[1],b[1],ratio)+layer
		var rz := lerpf(a[2],b[2],ratio)+layer
		var z := lerpf(a[3],b[3],ratio)
		for i in steps+1:
			var angle := lerpf(row[1],row[2],float(i)/steps)
			var n := Vector3(sin(angle),.10,cos(angle) if back else -cos(angle))
			vertex(Vector3(n.x*rx,y,z+n.z*rz),n.normalized(),c,surface)
			if i and j:
				var p := first+(j-1)*(steps+1)+i-1
				join(p,p+steps+1,p+1,p+steps+2,(row[1]<row[2])!=back)

func make(shoulder:float) -> void:
	loft(complexion,SKIN,[[1.36,.096,.081],[1.435,.068,.071],[1.51,.062,.066,-.012]])
	if gown: evening()
	else: jacket(shoulder)
	bake("Silhouette")
	for side in [-1,1]:
		sleeve(side,shoulder)
		trousers(side)
	drink()

func jacket(w:float) -> void:
	var facing := INK if staff or vip else cloth.darkened(.42)
	var shawl := cloth.darkened(.25)
	var button := BRASS if guard or vip or style==1 else Color("42343b")
	var cravat := INK if staff or style==0 else (BRASS if vip else accent)
	suit = [[.82,.208,.16,.012],[.844,.211,.157,.011],[.94,.203,.146,.01],[1.035,.172,.12,.004],[1.115,.169,.124,0.0],[1.225,w*.89,.14,-.005],[1.302,w*.98,.155,-.008],[1.366,w,.135,0.0],[1.399,.143,.103,0.0],[1.42,.09,.08,0.0]]
	loft(cloth,finish,suit,20)
	loft(LINEN,SATIN,[[1.384,.098,.101,-.008],[1.422,.089,.092,-.008],[1.45,.077,.08,-.008]],14,false)
	# The white shirt, inset waistcoat and silk revers are separate wrapped layers.
	panel(facing,SATIN,[[.826,-.039,.039],[.94,-.044,.044],[1.03,-.043,.043],[1.118,-.02,.02]],false,.004,2)
	panel(shawl,SATIN,[[1.078,-.01,.01],[1.22,-.39,.39],[1.302,-.6,.6],[1.38,-.55,.55]],false,.005)
	panel(LINEN,SATIN,[[1.198,-.01,.01],[1.225,-.16,.16],[1.302,-.44,.44],[1.366,-.44,.44],[1.405,-.52,.52]],false,.009)
	for side in [-1,1]:
		var s:float = side
		panel(facing,SATIN,[[1.077,.01*s,.03*s],[1.225,.25*s,.51*s],[1.302,.44*s,.82*s],[1.325,.46*s,.89*s],[1.348,.48*s,.63*s],[1.366,.5*s,.76*s],[1.399,.6*s,.81*s],[1.419,.64*s,.88*s]],false,.014,4)
		panel(LINEN,SATIN,[[1.322,.245*s,.27*s],[1.366,.045*s,.44*s],[1.412,.15*s,.53*s]],false,.018,3)
		panel(shawl,SATIN,[[.971,.4*s,1.15*s],[1.002,.39*s,1.15*s]],false,.01,4)
		panel(facing,SATIN,[[.995,.39*s,1.15*s],[1.006,.39*s,1.15*s]],false,.012,4)
		# Side darts, satin back vents and collar.
		panel(shawl,SATIN,[[.822,.57*s,.65*s],[.94,.55*s,.604*s],[1.032,.53*s,.574*s],[1.116,.52*s,.55*s],[1.225,.61*s,.646*s],[1.30,.76*s,.79*s],[1.362,1.01*s,1.045*s]],true,.004,1)
		panel(facing,SATIN,[[1.358,.0*s,.07*s],[1.375,.0*s,.78*s],[1.401,.0*s,1.56*s],[1.419,.0*s,1.67*s]],true,.009,7)
		if guard:
			loft(BRASS,GOLD,[[1.381,.063,.071,0,s*.207],[1.403,.062,.065,0,s*.207],[1.412,.046,.054,0,s*.207]],8)
			gem(INK,LEATHER,s*.206,1.409,0,.033,.011,.036)
		if style in [0,1] or vip:
			panel(facing,SATIN,[[1.008,.0*s,1.04*s],[1.041,.0*s,1.04*s]],true,.008)
			gem(button,GOLD,s*.043,1.028,.138,.011,.011,.007)
	panel(shawl,SATIN,[[.824,-.025,.025],[.94,-.02,.02],[1.036,-.02,.02],[1.116,-.02,.02],[1.225,-.016,.016],[1.302,-.018,.018],[1.349,-.021,.021]],true,.004,1)
	if (style in [0,2] or staff or vip) and not guard:
		for s in [-1,1]:
			panel(cravat,SATIN,[[1.335,s*.264,s*.32],[1.365,s*.016,s*.353],[1.399,s*.29,s*.313]],false,.034,3)
		gem(cravat.darkened(.22),SATIN,0,1.369,-.172,.023,.021,.021)
	else:
		panel(cravat,CHEVRON,[[1.188,-.017,.017],[1.2,-.146,.146],[1.302,-.096,.096],[1.35,-.061,.061]],false,.016,3)
		gem(cravat,SATIN,0,1.357,-.163,.031,.029,.018)
		panel(BRASS,GOLD,[[1.258,-.144,.144],[1.269,-.144,.144]],false,.023,3)
	for i in 3:
		var y := 1.098-i*.068
		var z := [-.139,-.132,-.141][i] as float
		gem(button, GOLD if button==BRASS else LEATHER,0,y,z,.012,.012,.008)
		if guard: gem(BRASS,GOLD,-.074,y,z+.016,.011,.011,.009)
	# Folded pocket-square and breast welt.
	panel(trim if guard else (LINEN if not staff else accent),SATIN,[[1.238,.57,.97],[1.279,.65,.95],[1.295,.78,.8]],false,.018,4)
	panel(facing,SATIN,[[1.227,.54,.99],[1.248,.55,1.0]],false,.022,5)
	if guard:
		for s in [-1,1]:
			panel(BRASS,GOLD,[[1.316,s*.791,s*.818],[1.355,s*.712,s*.735],[1.389,s*.757,s*.792]],true,.012,1)
		panel(BRASS,GOLD,[[1.346,-.052,.052],[1.365,-.249,.249],[1.383,-.256,.256]],true,.012,4)
		loft(INK,LEATHER,[[1.0,.185,.134],[1.052,.181,.132]],16,false)
		gem(BRASS,GOLD,0,1.025,-.139,.048,.027,.008)
	if vip:
		gem(BRASS,GOLD,-.115,1.31,-.159,.032,.029,.014)
		gem(accent,PEARL,-.115,1.31,-.171,.017,.017,.008)

func evening() -> void:
	var edge := BRASS if style!=2 or vip else LINEN
	var sash := cloth.darkened(.38)
	var hem := [.631,.673,.579,.615][style] as float
	var flare := [.275,.246,.298,.276][style] as float
	suit = [[.94,.178,.133,.008],[1.017,.162,.117,.009],[1.101,.139,.109,.005],[1.19,.148,.119,-.006],[1.251,.169,.148,-.016],[1.296,.172,.146,-.015],[1.336,.168,.122,-.007],[1.368,.173,.102,0.0],[1.393,.122,.082,.0],[1.419,.077,.077,.0]]
	loft(complexion,SKIN,suit.slice(5),20)
	loft(cloth,finish,suit.slice(0,6),20,false)
	# Fan pleats, contrasting satin hem, piping and sash.
	loft(cloth,finish,[[hem,flare,.226,.007,0,.037],[hem+.05,flare-.011,.212,.008,0,.038],[.834,.218,.173,.012,0,.025],[.934,.201,.154,.009,0,.009],[1.047,.163,.125,.006,0,.0],[1.099,.149,.118,.004,0,.0]],36)
	for band in [[hem,.022,sash],[hem+.023,.009,edge],[hem+.048,.005,edge]]:
		var y:float = band[0]
		var width:float = band[1]
		var radius := flare-(y-hem)*.21+.004
		loft(band[2],GOLD if band[2]==BRASS else SATIN,[[y,radius,.23-(y-hem)*.27,.007,0,.037],[y+width,radius-.21*width,.23-(y+width-hem)*.27,.007,0,.037]],36,false)
	loft(sash,SATIN,[[1.05,.164,.128,.004],[1.081,.157,.124,.004],[1.116,.151,.118,.004]],20,false)
	loft(edge,GOLD,[[1.104,.156,.122,.004],[1.116,.154,.121,.004]],20,false)
	for side in [-1,1]:
		var s:float = side
		for back in [false,true]:
			var wide := 1.06 if style in [1,3] else .78
			panel(cloth,finish,[[1.294,0.,s*1.59],[1.336,s*.54,s*1.55],[1.368,s*wide,s*1.58],[1.392,s*wide,s*1.58]],back,.005,8)
			panel(edge,GOLD,[[1.295,0.,.055*s],[1.336,.53*s,.596*s],[1.368,s*wide,s*(wide+.07)],[1.392,s*wide,s*(wide+.09)]],back,.009,2)
		# Crossed velvet tails, bow and faceted clasp at the back.
		panel(sash,SATIN,[[.945,.265*s,.43*s],[1.008,.157*s,.37*s],[1.07,.02*s,.22*s]],true,.033,3)
		panel(cloth.lightened(.12),SATIN,[[1.038,s*.453,s*.597],[1.081,.02*s,.69*s],[1.132,.514*s,.617*s]],true,.042,4)
		panel(cloth.darkened(.14),SATIN,[[1.056,s*.51,s*.55],[1.081,.12*s,.6*s],[1.098,.55*s,.583*s]],true,.046,4)
		if style in [1,3]:
			gem(edge,GOLD,s*.142,1.366,-.072,.022,.021,.015)
			gem(accent,PEARL,s*.142,1.366,-.086,.014,.014,.009)
		if style in [2,3]:
			# Handkerchief overskirt with a split front and a sweeping braid.
			var levels := [[.698,1.57,1.58],[.745,1.08,1.59],[.834,.54,1.59],[.934,.21,1.59],[1.05,.0,1.59]]
			var under := suit
			suit = [[.698,flare-.002,.237,.008],[.745,flare-.014,.226,.008],[.834,.241,.205,.012],[.934,.216,.188,.009],[1.05,.164,.129,.006]]
			var apron := []
			var piping := []
			for row in levels:
				apron.append([row[0],row[1]*s,row[2]*s])
				piping.append([row[0],row[1]*s,(row[1]+.027)*s])
			panel(cloth.darkened(.13),SATIN,apron,false,.0,9)
			panel(edge,GOLD,piping,false,.004,1)
			panel(cloth.darkened(.13),SATIN,apron,true,.0,9)
			panel(edge,GOLD,piping,true,.004,1)
			suit = under
	for i in 13:
		var angle := (i-6)*.19
		gem(LINEN if style%2 else BRASS,PEARL,.135*sin(angle),1.324+.062*absf(angle),-.148*cos(angle)+.016*absf(angle),.010,.011,.010,6)
	for s in [-1,1]:
		gem(edge,GOLD,0,1.08,s*.159,.034,.031,.013)
		gem(accent,PEARL,0,1.08,s*.171,.018,.021,.011)
	gem(edge,GOLD,0,1.294,-.176,.021,.033,.013)
	gem(accent,PEARL,0,1.288,-.189,.012,.018,.008)
	if vip or style==2:
		for s in [-1,1]:
			panel(edge,GOLD,[[1.163,s*.0,s*.029],[1.196,s*.252,s*.289],[1.259,s*.412,s*.452],[1.274,.278*s,.315*s],[1.292,.0*s,.04*s]],true,.009,2)
			panel(edge,GOLD,[[1.173,s*.0,s*.026],[1.211,s*.117,s*.147],[1.259,s*.171,s*.217],[1.29,.0*s,.037*s]],true,.009,1)
		gem(edge,GOLD,0,1.16,.123,.014,.018,.009)
		gem(edge,GOLD,0,1.25,.148,.019,.027,.014)
		gem(accent,PEARL,0,1.25,.159,.011,.017,.007)

func sleeve(s:int,shoulder:float) -> void:
	var slim := .84 if gown else 1.0
	var dye := complexion if gown else cloth
	var surface := SKIN if gown else finish
	loft(dye,surface,[[-.342,.028*slim,.031*slim,.002],[-.313,.053*slim,.061*slim,.004],[-.277,.06*slim,.062*slim],[-.186,.066*slim,.071*slim,-.004],[-.108,.071*slim,.081*slim,-.005],[-.025,.075*slim,.086*slim],[.028,.065*slim,.077*slim],[.054,.045*slim,.049*slim],[.067,.023*slim,.019*slim]],12)
	if gown and style in [0,2]:
		loft(cloth,SATIN,[[-.119,.064,.075,-.005],[-.055,.069,.079,-.004],[-.016,.068,.078,-.001]],12,false)
		loft(BRASS,GOLD,[[-.118,.066,.077,-.005],[-.105,.068,.079,-.005]],12,false)
	if guard:
		for x in 2:
			var y := -.167-.024*x
			loft(BRASS,GOLD,[[y,.071,.077,-.004],[y+.011,.072,.077,-.004]],12,false)
	if gown and style in [1,3]:
		loft(cloth,SATIN,[[-.064,.066,.078,-.002],[-.009,.07,.082],[.032,.062,.072],[.057,.042,.049],[.068,.022,.025]],12)
		loft(BRASS,GOLD,[[-.064,.068,.079,-.002],[-.055,.07,.081,-.002]],12,false)
	bake("Sleeve"+str(s))
	var glove := gown and style in [1,2]
	var hand := INK if glove else complexion
	var hand_material := SATIN if glove else SKIN
	loft(hand if glove else dye,hand_material if glove else surface,[[-.261,.041*slim,.048*slim,-.04],[-.236,.05*slim,.054*slim,-.037],[-.149,.051*slim,.057*slim,-.026],[-.085,.06*slim,.069*slim,-.015],[-.026,.061*slim,.066*slim], [.015,.048*slim,.051*slim],[.035,.029*slim,.036*slim]],12)
	if not gown:
		loft(LINEN,SATIN,[[-.266,.048,.051,-.041],[-.239,.049,.053,-.037]],12,false)
		loft(cloth.darkened(.29),SATIN,[[-.239,.052,.059,-.037],[-.22,.053,.058,-.035]],12,false)
		for j in 3:
			gem(trim,GOLD,s*.048,-.218+.027*j,-.031,.006,.008,.008,6)
	elif s==1 or vip:
		for i in 2:
			var y := -.231+i*.024
			loft(BRASS,GOLD,[[y,.045,.049,-.037],[y+.011,.046,.05,-.037]],12,false)
	if s<0 and not guard:
		loft(leather,LEATHER,[[-.256,.051*slim,.055*slim,-.038],[-.229,.051*slim,.056*slim,-.037]],10,false)
		gem(BRASS,GOLD,-.049*slim,-.241,-.037,.012,.026,.026)
		gem(INK,PEARL,-.059*slim,-.241,-.037,.008,.021,.021)
	# Wrist, cupped palm and curled fingers including a separate thumb.
	loft(hand,hand_material,[[-.337,.027*slim,.043*slim,-.054],[-.31,.035*slim,.049*slim,-.053],[-.274,.036*slim,.041*slim,-.046],[-.247,.033*slim,.037*slim,-.04]],10)
	for digit in 4:
		var y := -.379+.009*absf(1.-digit)
		var z := -.084+.02*digit
		loft(hand,hand_material,[[y,.008,.008,z,-s*.014],[y+.018,.014,.011,z,-s*.004],[-.319,.016,.013,z,s*.009]],6)
	gem(hand,hand_material,-s*.023,-.302,-.084,.019,.036,.018,8)
	bake("Forearm"+str(s))

func trousers(s:int) -> void:
	var pants := INK if guard or staff or cloth.r>.79 else cloth.darkened(.22)
	var dye := complexion if gown else pants
	var surface := SKIN if gown else finish
	var slim := .78 if gown else 1.0
	loft(dye,surface,[[-.473,.034*slim,.047*slim,-.01],[-.443,.067*slim,.073*slim,-.009],[-.385,.076*slim,.082*slim,-.01],[-.331,.077*slim,.087*slim,-.007],[-.216,.087*slim,.105*slim],[-.127,.089*slim,.109*slim,.005],[-.06,.08*slim,.098*slim,.003],[.034,.076*slim,.095*slim,.003]],12)
	bake("Thigh"+str(s))
	if gown:
		loft(dye,SKIN,[[-.416,.032,.041,.013],[-.359,.035,.041,.014],[-.273,.041,.049,.014],[-.181,.056,.065,.016],[-.126,.061,.068,.011],[-.075,.055,.064,.003],[-.029,.056,.063,-.006],[.024,.055,.061,-.009],[.041,.03,.044,-.01]],12)
		loft(leather,LEATHER,[[-.368,.037,.045,.014],[-.352,.038,.045,.014]],12,false)
		gem(BRASS,GOLD,.037*s,-.359,.009,.006,.011,.012,6)
	else:
		loft(dye,surface,[[-.407,.068,.083,.0],[-.384,.071,.084,-.006],[-.366,.068,.076,.0],[-.319,.065,.076,.006],[-.209,.068,.079,.011],[-.121,.072,.077,.006],[-.03,.073,.079,-.008],[.026,.067,.07,-.009],[.049,.033,.036,-.007]],12)
		loft(pants.darkened(.18),SATIN,[[-.406,.069,.085,.0],[-.388,.072,.085,-.006]],12,false)
	bake("Calf"+str(s))
	if gown:
		loft(BRASS if vip else SOLE,LEATHER,[[-.10,.026,.026,.035],[-.088,.024,.027,.035],[-.042,.046,.048,.019]],10)
		loft(leather,LEATHER,[[-.099,.048,.074,-.105],[-.083,.06,.098,-.084],[-.067,.061,.112,-.069],[-.033,.054,.096,-.022],[.019,.046,.049,.014]],14)
		gem(BRASS,GOLD,0,-.047,-.136,.032,.009,.015)
	else:
		loft(SOLE,LEATHER,[[-.1,.066,.123,-.054],[-.093,.072,.133,-.054],[-.078,.073,.135,-.054]],14)
		loft(leather,LEATHER,[[-.078,.074,.134,-.055],[-.054,.073,.132,-.054],[-.031,.072,.116,-.042],[.004,.061,.077,-.012],[.035,.058,.066,.003]],14)
		for j in 3: gem(leather.lightened(.125),LEATHER,0,-.027+j*.011,-.145+j*.021,.035,.006,.011,6)
	bake("Shoe"+str(s))

func drink() -> void:
	loft(BRASS,GOLD,[[-.067,.04,.04],[-.062,.043,.043],[-.058,.026,.026],[-.054,.008,.008],[.038,.006,.006],[.05,.021,.021]],10)
	loft(Color("bfe2e6"),PEARL,[[.042,.009,.009],[.052,.034,.034],[.095,.06,.06],[.12,.063,.063]],14)
	loft(BRASS,GOLD,[[.116,.065,.065],[.123,.066,.066]],14,false)
	loft(Color("e3694f"),PEARL,[[.12,.062,.062],[.121,.062,.062]],14)
	gem(Color("c53548"),PEARL,.023,.127,0,.014,.014,.014)
	bake("Coupe")
