extends RefCounted

# Small props and joinery share the estate's material and geometry batches.
# Coordinates are in metres, with each assembly local to its furniture.
const RUBY := "8b2945"
const NIGHT := "111421"
const JADE := "378560"
const AMBER := "bf7747"
const RED := "ab4743"
const GOLD := "c38c47"
const PAPER := "dfc798"
const WOOD := "mahogany"
const TILE := "malachite"
const DARK := "512d29"
const UP := Vector3.UP
const SIDE := Vector3.RIGHT

static func setup(h) -> void:
	for s in [-1,1]:
		chair(h,s)
		porcelain(h,s)
	var table := Vector3(-9.5,.73,14.32)
	lathe(h,table,[[.003,1.128,.006,GOLD],[.008,1.105,.007,TILE]])
	# Brass sockets around the three small table lights.
	for i in 3:
		lathe(h,table+Vector3(.19*i-.17,0,.05*(i%2)),[[.018,.113,.02,GOLD],[.036,.094,.018,WOOD]])
	h.trace_group = -6
	envelope(h,Vector3(-9.49,.742,14.04),-.22)
	# The sealed note is propped upright in the brass holder between the seats.
	h.trace_group = 6
	var letter := Vector3(-9.5,1.045,14.32)
	h.box(letter-UP*.206,Vector3(.65,.087,.19),GOLD)
	h.box(letter,Vector3(.63,.39,.042),"fff3d4")
	for face in [-1,1]:
		var front := letter+Vector3(0,0,.026*face)
		for side in [-1,1]: rod(h,front+Vector3(side*.31,.19,0),front-UP*.044,.014,DARK)
		bead(h,front-UP*.038,Vector3(.151,.151,.049),"bc1432")
	h.trace_group = 0
	h.building_side = h.SOUTH
	clock(h)
	h.building_side = 1
	observatory(h)
	music(h)
	library(h)
	bar(h)
	exhibit(h)

static func lathe(h,p:Vector3,parts:Array,axis:=Basis.IDENTITY) -> void:
	for r in parts:
		h.instance(p+axis.y*r[0],Vector3(r[1],r[2],r[1]),r[3],axis,r[4] if r.size()>4 else "round")

# Rods and decorative inlay between two endpoints.
static func rod(h,a:Vector3,b:Vector3,d:float,dye:=GOLD) -> void:
	h.instance((a+b)*.5,Vector3(d,a.distance_to(b),d),dye,Basis(Quaternion(UP,(b-a).normalized())),"round")

static func bead(h,p:Vector3,size:Vector3,dye:=GOLD) -> void:
	h.instance(p,size,dye,Basis.IDENTITY,"leaf")

static func chair(h,s:int) -> void:
	var p := Vector3(-9.5+1.14*s,0,14.32)
	h.DECOR.shade(h,p.x,p.z,.98,.93)
	for side in [-1,1]:
		for leg in [-1,1]:
			var foot := p+Vector3(.229*leg,.015,.24*side)
			var joint := p+Vector3(.196*leg,.38,.211*side)
			rod(h,foot,joint,.049,WOOD)
			rod(h,foot,foot.lerp(joint,.19),.052)
			rod(h,foot.lerp(joint,.78),foot.lerp(joint,.89),.061)
		var post := p+Vector3(.202*s,.32,.231*side)
		rod(h,post,post+Vector3(.06*s,.705,0),.059,WOOD)
		bead(h,post+Vector3(.06*s,.705,0),Vector3.ONE*.065)
	for layer in [[.346,.492,.067,.535,WOOD],[.378,.509,.019,.545,GOLD],[.420,.501,.08,.54,RUBY]]:
		h.box(p+UP*layer[0],Vector3(layer[1],layer[2],layer[3]),layer[4])
	# Rounded piping along the front edge and a fluted, fan-shaped crest.
	rod(h,p+Vector3(-s*.244,.419,-.263),p+Vector3(-s*.244,.419,.263),.027,RUBY)
	for i in range(-4,5):
		var height := .44-.0057*i*i
		var base := p+Vector3(.243*s,.676,.05*i)
		h.instance(base+UP*height*.5,Vector3(.086,height,.051),WOOD,Basis(Vector3.BACK,-s*.058))
		h.instance(base+Vector3(-s*.031,height*.5,0),Vector3(.099,height-.049,.064),RUBY,Basis(Vector3.BACK,-s*.058),"round")
		h.box(base+Vector3(.011*s,height-.019,0),Vector3(.093,.024,.052),GOLD)
		if i%2==0:
			bead(h,base+Vector3(-s*.074,height*.46,0),Vector3.ONE*.018)
		rod(h,base+Vector3(.042*s,.019,0),base+Vector3(.067*s,height-.018,0),.009)
	h.box(p+Vector3(.236*s,.661,0),Vector3(.081,.036,.451),GOLD)

static func porcelain(h,s:int) -> void:
	var p := Vector3(-9.5+.327*s,.742,14.32+.25*s)
	lathe(h,p,[[.008,.204,.016,PAPER,"vase"],[.016,.205,.007,GOLD],[.021,.17,.007,PAPER],[.034,.079,.022,GOLD],[.076,.125,.082,PAPER,"vase"],[.115,.126,.008,GOLD],[.12,.113,.004,DARK]])
	var a := p+Vector3(-s*.047,.098,0)
	var b := p+Vector3(-s*.097,.098,0)
	var c := p+Vector3(-s*.087,.063,0)
	rod(h,a,b,.011)
	rod(h,b,c,.011)
	rod(h,c,p+Vector3(-s*.038,.051,0),.011)

static func envelope(h,p:Vector3,ang:float) -> void:
	var axis := Basis(UP,ang)
	h.box(p+UP*.006,Vector3(.231,.012,.14),PAPER,ang)
	for s in [-1,1]:
		rod(h,p+axis*Vector3(.115*s,.013,.067),p+Vector3(0,.013,-.012),.005,DARK)
	lathe(h,p+Vector3(0,.013,-.012),[[.004,.044,.008,RUBY],[.009,.023,.004,GOLD]])

static func clock(h) -> void:
	var p := Vector3(-9.5,2.77,16.627)
	var axis := Basis(SIDE,-PI*.5)
	lathe(h,p,[[0,1.99,.09,WOOD],[.055,1.943,.04,GOLD],[.085,1.81,.035,NIGHT],[.105,1.183,.018,GOLD],[.118,1.147,.017,TILE],[.172,.153,.106,GOLD],[.232,.091,.042,RUBY]],axis)
	for i in 60:
		var rot := Basis(Vector3.BACK,i*TAU/60)
		var major := i%5==0
		h.instance(p+rot*Vector3(0,.76,-.123),Vector3(.04 if major else .016,.201 if major else .056,.037),GOLD,rot)
		if major:
			h.instance(p+rot*Vector3(0,.601,-.144),Vector3(.064,.064,.03),"crystal",rot*Basis(Vector3.BACK,PI/4))
	for hand in [[-.955,.502,.071],[1.04,.71,.041]]:
		var rot := Basis(Vector3.BACK,hand[0])
		h.instance(p+rot*Vector3(0,hand[1]*.4,-.17),Vector3(hand[2],hand[1]*1.18,.054),GOLD,rot)
	for s in [-1,1]:
		for i in 4:
			h.box(p+Vector3((1.24-.07*i)*s,.15-.1*i,0),Vector3(1.03-.14*i,.05,.06),GOLD)

static func observatory(h) -> void:
	# The window console is visible from both sides in a facade cutaway.
	h.box(Vector3(0,.565,16.627),Vector3(1.7,1.13,.37),"mahogany")
	for y in [.08,1.054]:
		h.box(Vector3(0,y,16.627),Vector3(1.74,.043,.39),GOLD)
	for x in [-.79,.79]:
		h.box(Vector3(x,.565,16.627),Vector3(.034,1.04,.385),GOLD)
	h.box(Vector3(0,1.161,16.604),Vector3(3.75,.086,.402),"stone")
	h.box(Vector3(0,1.134,16.396),Vector3(3.778,.036,.023),GOLD)
	var p := Vector3(-.67,1.205,16.51)
	lathe(h,p,[[.028,.324,.056,WOOD],[.073,.272,.034,GOLD],[.129,.161,.097,NIGHT,"vase"],[.17,.169,.028,GOLD],[.28,.071,.21,GOLD],[.361,.137,.063,TILE],[.398,.178,.026,GOLD]])
	var center := p+Vector3(0,.458,-.096)
	var axis := Basis(UP,.18)*Basis(SIDE,1.32)
	lathe(h,center,[[-.323,.081,.052,NIGHT],[-.273,.069,.083,GOLD],[-.226,.112,.071,NIGHT],[-.178,.128,.029,GOLD],[0,.152,.338,GOLD],[.179,.162,.085,NIGHT],[.235,.19,.04,GOLD],[.257,.16,.012,"ice"]],axis)
	for offset in [-.146,-.113,.066,.094,.121,.159,.208]:
		lathe(h,center,[[offset,.167,.013,NIGHT if offset<.1 else GOLD]],axis)
	rod(h,center-SIDE*.151,center+SIDE*.151,.092,NIGHT)
	for s in [-1,1]:
		bead(h,center+SIDE*s*.149,Vector3(.036,.105,.105))
		rod(h,p+UP*.36,center+SIDE*s*.118,.04)
	# Semaphore on the ledge, independent of the facade cutaway.
	var base := Vector3(.23,1.205,16.58)
	lathe(h,base,[[.045,.24,.09,GOLD],[.55,.038,1.04,GOLD],[1.09,.09,.08,GOLD]])
	for raised in [false,true]:
		h.trace_group = 4 if raised else -4
		var flag := base+UP*(.8 if raised else .22)
		# Folded ivory pennant below, extended scarlet signal above.
		var width := .84 if raised else .21
		var cloth := flag+SIDE*(width*.5)
		h.box(cloth,Vector3(width,.405,.045),"ee2236" if raised else PAPER)
		h.box(cloth,Vector3(.075,.405,.049),GOLD)
		h.box(cloth,Vector3(width,.059,.052),GOLD)
	h.trace_group = 0
	# Nautical charts on the window ledge, held in place by two scrolls.
	var chart := Vector3(.614,1.206,16.568)
	h.box(chart,Vector3(.434,.009,.268),PAPER)
	for s in [-1,1]:
		rod(h,chart+Vector3(s*.207,.02,-.141),chart+Vector3(s*.207,.02,.141),.046,PAPER)
	for i in 8:
		h.box(chart+UP*.006,Vector3(.209,.005,.005),RED,i*PI/8.)
	lathe(h,chart,[[.014,.042,.022,GOLD]])

# A gilded lyre on the wall leads to the cipher in the open score.
static func music(h) -> void:
	h.building_side = h.SOUTH
	var p := Vector3(9.5,2.77,16.627)
	lathe(h,p,[[0,1.99,.09,WOOD],[.051,1.955,.028,GOLD],[.085,1.85,.044,NIGHT]],Basis(SIDE,-PI*.5))
	p.z -= .145
	for s in [-1,1]:
		var last := p+Vector3(s*.492,.492,0)
		for j in 17:
			var t := j/16.
			var cur := p+Vector3(s*(.46+.158*sin(t*PI*2.-.08)),.49-.835*t,0)
			rod(h,last,cur,.078)
			last = cur
		bead(h,p+Vector3(s*.479,.492,0),Vector3.ONE*.138)
		for j in 18:
			var a := PI/2.*j/17.
			var cur := p+Vector3(s*.45*cos(a),-.344-.247*sin(a),0)
			rod(h,last,cur,.101)
			last=cur
		var fin := p+Vector3(1.644*s,-2.62,-.016)
		h.instance(fin,Vector3(1.48,4.264,.866),"curtain",Basis(UP,PI),"drape")
		h.box(fin+Vector3(0,1.446,-.1),Vector3(.504,.079,.218),GOLD)
		var edge := Vector3(9.5+s*1.117,1.807,16.328)
		lathe(h,edge,[[.029,.184,.058,GOLD],[.119,.053,.16,GOLD],[.233,.108,.069,GOLD,"vase"],[.307,.073,.102,"crystal"]])
	h.box(p+UP*.403,Vector3(1.123,.045,.066),GOLD)
	for i in range(-3,4):
		var x := i*.078
		rod(h,p+Vector3(x,.398,0),p+Vector3(x,-.602+x*x*.71,0),.014,"cove")
		bead(h,p+Vector3(x,.448,0),Vector3(.041,.062,.041))
	h.building_side = 1
	# After deciphering, the closed folio stands on top of the piano.
	h.trace_group = 5
	var cover := Vector3(9.5,2.14,16.43)
	h.box(cover,Vector3(.69,.64,.14),PAPER)
	for face in [-1,1]:
		var side := cover+Vector3(0,0,face*.08)
		h.box(side,Vector3(.74,.67,.035),"a11434")
		h.box(side,Vector3(.672,.598,.039),GOLD)
		h.box(side,Vector3(.641,.567,.043),RUBY)
		h.instance(side,Vector3(.212,.212,.048),GOLD,Basis(Vector3.BACK,PI/4))
	h.box(cover-SIDE*.355,Vector3(.067,.67,.206),DARK)
	h.trace_group = -5
	# Three wax seals and engraved vertical bars are clues, not playable notes.
	for i in 3:
		var q := Vector3(9.15+.215*i,1.288-.047*i,16.056)
		lathe(h,q,[[0,.049,.015,RED],[.011,.023,.011,GOLD]],Basis(SIDE,-PI*.5))
		for j in range(i+1):
			h.box(q+Vector3(.039+j*.016,0,0),Vector3(.008,.045,.009),RUBY)

	h.trace_group = 0

static func library(h) -> void:
	var p := Vector3(10.965,1.175,5.49)
	lathe(h,p,[[.031,.361,.06,NIGHT],[.067,.328,.016,GOLD],[.118,.163,.088,GOLD,"vase"],[.273,.055,.274,GOLD],[.399,.095,.044,GOLD]])
	for s in [-1,1]:
		rod(h,p+UP*.39,p+Vector3(s*.257,.52,0),.031)
		rod(h,p+Vector3(s*.257,.52,0),p+Vector3(s*.257,.62,0),.031)
		bead(h,p+Vector3(s*.257,.62,0),Vector3.ONE*.068)
	var shade := p+UP*.619
	lathe(h,shade,[[0,.244,.477,JADE],[.221,.25,.016,GOLD],[-.221,.25,.016,GOLD]],Basis(Vector3.BACK,PI/2))
	h.box(shade-UP*.082,Vector3(.47,.043,.245),JADE)
	h.box(shade-UP*.108,Vector3(.473,.018,.249),GOLD)
	h.box(shade-UP*.126,Vector3(.414,.034,.204),"cove")
	rod(h,p+Vector3(.148,.5,.02),p+Vector3(.148,.251,.02),.008)
	bead(h,p+Vector3(.148,.251,.02),Vector3(.023,.055,.023))
	# Fountain pens, blotter, and a red leather docket at the archive counter.
	var q := Vector3(10.37,1.175,5.721)
	lathe(h,q,[[.105,.18,.21,NIGHT,"vase"],[.208,.19,.02,GOLD],[.038,.15,.02,GOLD]])
	for i in 5:
		var a := i*TAU/5
		var end := q+Vector3(.126*cos(a),.31+.074*sin(a),.124*sin(a))
		rod(h,q+UP*.046,end,.015,GOLD if i%2 else RED)
	h.box(Vector3(8.991,1.191,5.36),Vector3(.84,.032,.625),DARK,-.1)
	h.box(Vector3(8.991,1.21,5.36),Vector3(.775,.011,.578),RUBY,-.1)
	envelope(h,Vector3(8.961,1.216,5.417),-.256)
	h.trace_group = -3
	for j in 3:
		h.box(Vector3(9.603+.025*j,1.818+j*.015,5.51),Vector3(.564,.014,.388),RED if j==2 else PAPER,-.145+j*.07)
	h.box(Vector3(9.6,1.858,5.51),Vector3(.087,.009,.395),GOLD)

	h.trace_group = 0

static func bar(h) -> void:
	# A silver ice bucket conceals the transmitter in the gap between bottles.
	h.trace_group = 2
	var bucket := Vector3(-10.04,1.175,-5.5)
	lathe(h,bucket,[[.028,.476,.056,GOLD],[.29,.663,.49,"b0d5df","vase"],[.532,.688,.053,GOLD],[.56,.62,.028,NIGHT]])
	for s in [-1,1]:
		bead(h,bucket+SIDE*.336*s+UP*.41,Vector3(.104,.104,.104),GOLD)
		bead(h,bucket+Vector3(0,.388,.303*s),Vector3(.096,.096,.06),"ff1e30")
	for j in 6:
		var angle := j*TAU/6.
		h.box(bucket+Vector3(.18*cos(angle),.588,.18*sin(angle)),Vector3(.134,.086,.123),"ice",angle)
	h.trace_group = 0
	var p := Vector3(-8.953,1.175,-5.431)
	lathe(h,p,[[.019,.653,.037,GOLD],[.038,.612,.018,NIGHT]])
	lathe(h,p+SIDE*.092,[[.161,.161,.233,GOLD,"vase"],[.282,.168,.02,NIGHT],[.314,.139,.057,GOLD],[.369,.096,.065,GOLD],[.405,.101,.015,NIGHT]])
	for i in 3:
		var a := 1.085*i+2.01
		var stem := p+Vector3(.213*cos(a),.049,.213*sin(a))
		lathe(h,stem,[[.008,.092,.016,GOLD],[.073,.011,.135,GOLD],[.196,.094,.13,"ice","vase"],[.261,.096,.012,GOLD]])
	var dish := Vector3(-11.351,1.174,-5.55)
	lathe(h,dish,[[.012,.258,.025,GOLD],[.054,.067,.07,GOLD],[.118,.341,.074,PAPER,"vase"],[.155,.347,.014,GOLD]])
	for i in 8:
		var a := i*TAU/7.
		var fruit := dish+Vector3(.108*cos(a),.184,.108*sin(a)) if i<7 else dish+UP*.249
		bead(h,fruit,Vector3(.099,.109,.099),[AMBER,RED,JADE][i%3])
		h.instance(fruit+UP*.045,Vector3(.049,.041,.045),JADE,Basis(UP,a),"blade")
	# Highlight the bar front with brass, inset wood panels and a foot rail.
	for s in [-1,1]:
		for j in 5:
			h.box(Vector3(-10+s*(.855+j*.145),.57,-4.886),Vector3(.089,.72,.041),DARK)
			h.box(Vector3(-10+s*(.855+j*.145),.57,-4.859),Vector3(.019,.701,.013),GOLD)
		rod(h,Vector3(-10+s*1.288,.237,-4.907),Vector3(-10+s*1.288,.237,-4.764),.054)
	rod(h,Vector3(-11.456,.237,-4.764),Vector3(-8.544,.237,-4.764),.042)

static func exhibit(h) -> void:
	var p := Vector3(0,1.175,-3)
	# A dark plinth leaves the exchangeable torus and its tilt fully visible.
	lathe(h,p,[[.024,.898,.048,GOLD],[.067,.838,.042,NIGHT],[.101,.76,.026,TILE],[.121,.616,.021,GOLD],[.166,.52,.082,NIGHT]])
	for i in 16:
		var a := TAU*i/16
		h.box(p+Vector3(.387*sin(a),.089,.387*cos(a)),Vector3(.019,.054,.072),GOLD,a)
	for s in [-1,1]:
		h.box(p+Vector3(s*.542,-.607,-.616),Vector3(.088,.735,.047),NIGHT)
		h.box(p+Vector3(s*.542,-.607,-.642),Vector3(.021,.666,.016),GOLD)
		for j in [-1,1]:
			h.instance(p+Vector3(s*.542,-.607+.333*j,-.649),Vector3(.083,.083,.026),GOLD,Basis(Vector3.BACK,PI/4))
	for side in [-1,1]:
		h.box(p+Vector3(0,-.565+.291*side,.617),Vector3(1.102,.021,.029),GOLD)
		for s in [-1,1]:
			h.instance(p+Vector3(.551*s,-.565+.291*side,.637),Vector3(.065,.065,.022),GOLD,Basis(Vector3.BACK,PI/4))
