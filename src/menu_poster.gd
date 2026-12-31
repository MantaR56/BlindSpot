extends RefCounted

# A separate 2D title sequence. Everything in the poster is projected with a
# single uniform scale, leaving the menu hit boxes independent of its crop.
const NIGHT := Color("06141e")
const GOLD := Color("ffd288")
const PEACH := Color("ffe6ac")
var sky := GradientTexture2D.new()
var water := GradientTexture2D.new()
var haze := GradientTexture2D.new()
var buildings := []
var lights := PackedVector2Array()
var ink:Control

func gradient(tex:GradientTexture2D,colors:Array,vertical:=true):
	tex.gradient = Gradient.new()
	tex.gradient.colors = PackedColorArray(colors)
	var positions := PackedFloat32Array()
	for i in colors.size(): positions.append(i/float(colors.size()-1))
	tex.gradient.offsets = positions
	tex.width = 1 if vertical else 512
	tex.height = 512 if vertical else 1
	tex.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT

func _init():
	gradient(sky,[Color("091b2b"),Color("224b59"),Color("657473"),Color("dd825e"),Color("ffba6f")])
	gradient(water,[Color("48626a"),Color("142f40"),NIGHT])
	gradient(haze,[NIGHT,NIGHT,NIGHT,Color("071823fa"),Color("091924aa"),Color("07141f00")],false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21371
	for layer in 3:
		var x := 210.
		while x<2060:
			var width := rng.randf_range(24,56)+layer*7.
			var height := rng.randf_range(36,134)+layer*26.
			var y := 470.+layer*21.
			buildings.append([Rect2(x,y-height,width,height+1),layer,rng.randi_range(0,3)])
			x += width-1.
	for i in 170: lights.append(Vector2(rng.randf_range(245,1660),rng.randf_range(531,711)))

func polygon(path:Array,c:Color):
	var pts := PackedVector2Array()
	for i in range(0,path.size(),2): pts.append(Vector2(path[i],path[i+1]))
	ink.draw_colored_polygon(pts,c)

func stroke(path:Array,c:Color,w:=1.):
	var pts := PackedVector2Array()
	for i in range(0,path.size(),2): pts.append(Vector2(path[i],path[i+1]))
	ink.draw_polyline(pts,c,w,true)

func skyline(t:float):
	for item in buildings:
		var r:Rect2 = item[0]
		var layer:int = item[1]
		var col:Color = [Color("925e57"),Color("414353"),Color("172e3c")][layer]
		var shape:int = item[2]
		ink.draw_rect(r,col)
		var x := r.position.x
		var y := r.position.y
		var w := r.size.x
		if shape>0: ink.draw_rect(Rect2(x+5,y-9,w-10,10),col)
		if shape==2:
			ink.draw_rect(Rect2(x+11,y-22,w-22,19),col)
			ink.draw_line(Vector2(x+w*.5,y),Vector2(x+w*.5,y-41),col,2)
		if not layer: continue
		ink.draw_rect(Rect2(x,y,3,r.size.y),Color("ffbf7026"))
		for i in range(7,int(w)-5,10):
			for j in range(7,int(r.size.y)-7,14):
				if posmod(int(x)+i*13+j*23,17)<6:
					ink.draw_rect(Rect2(x+i,y+j,3,7),Color("ffd38b99") if j%3 else Color("96d4cc55"))
	# Art deco observatory with a revolving light.
	var beam := Vector2(663,253)
	var axis := Vector2.UP.rotated(.36+.62*sin(t*.23))
	ink.draw_polygon(PackedVector2Array([beam,beam+axis.rotated(.11)*520,beam+axis.rotated(-.11)*520]),PackedColorArray([Color("fff3b481"),Color("fff3b400"),Color("fff3b400")]))
	polygon([620,517,620,347,632,347,632,324,640,324,640,308,649,308,663,253,677,308,686,308,686,324,694,324,694,347,706,347,706,517],Color("112637"))
	for i in range(-3,4):
		var x := 663+i*10
		ink.draw_line(Vector2(x,301+absf(i)*19),Vector2(x,490),Color("b77750"),2)
	ink.draw_circle(beam,3.8,PEACH,true,-1,true)
	ink.draw_texture_rect(water,Rect2(-1000,513,4000,1240),false)
	for p in lights:
		var phase := sin(t*1.25+p.y*2.)
		ink.draw_line(p,p+Vector2(12+phase*9,0),Color("ffb36b70") if int(p.x)%3 else Color("7dc3bc88"),1.7)
	# Bridge and reflection
	for x in [554,811,1068]:
		ink.draw_rect(Rect2(x-7,436,14,109),NIGHT)
		ink.draw_rect(Rect2(x-11,441,22,6),NIGHT)
		ink.draw_circle(Vector2(x,435),2.5,GOLD)
		var points := PackedVector2Array()
		for j in 17:
			var p := Vector2(x+257*j/16.,446+47*sin(j*PI/16.))
			points.append(p)
			ink.draw_line(p,Vector2(p.x,504),NIGHT,1.3)
			ink.draw_circle(Vector2(p.x,508),1.6,PEACH)
		ink.draw_polyline(points,NIGHT,3,true)
	ink.draw_rect(Rect2(320,498,1540,8),NIGHT)

func portrait():
	# Fedora, face and turned collar, in hard-edged layers of reflected light.
	var blue := Color("173343")
	var rim := Color("487371")
	var black := Color("04111c")
	polygon([924,242,1130,190,1154,265,1125,314,1104,386,1023,425,961,395,947,370,909,369,898,357,900,341,889,333,893,321,881,311,889,298,865,292,895,252],black)
	polygon([925,242,907,262,877,289,895,291,885,297,865,292,895,252],GOLD)
	polygon([889,299,902,311,885,313,889,321,879,311],Color("e58758"))
	polygon([893,339,906,359,932,362,949,347,978,321,960,356,946,370,908,369,898,357],Color("a35740"))
	polygon([912,264,953,246,936,264],Color("db7350"))
	stroke([910,258,928,259,939,251],GOLD,1.5)
	polygon([981,223,1040,199,1120,188,1153,263,1123,325,1070,346,1077,308,1082,274,1051,243,1023,267,1000,256],blue)
	polygon([1034,252,1056,243,1075,254,1067,283,1045,308,1030,294],black)
	stroke([1032,267,1041,253,1054,250,1061,257,1054,274],rim,2.1)
	ink.draw_circle(Vector2(1039,286),7,rim,true,-1,true)
	ink.draw_circle(Vector2(1039,286),4,black,true,-1,true)
	stroke([1039,286,1056,313,1072,349,1093,376],Color("8daaaa"),1.7)
	polygon([805,274,777,270,793,251,878,209,900,126,922,109,983,112,1068,74,1120,82,1170,189,1250,203,1271,218,1223,230,1080,225,936,241],black)
	polygon([878,209,900,126,922,109,983,112,1068,74,1120,82,1037,99,977,129,923,119,908,132],GOLD)
	polygon([1118,86,1168,190,1133,191,1103,132,1075,112],blue)
	polygon([883,187,980,155,1092,141,1150,144,1168,186,1096,178,991,190,881,215],Color("214352"))
	stroke([884,186,983,155,1092,142,1151,145],Color("457172"),2.4)
	polygon([778,270,793,251,880,208,996,185,931,204,847,230],GOLD)
	polygon([788,269,937,234,1082,216,1220,227,1271,218,1223,230,1080,225,936,241],Color("a86145"))
	polygon([846,418,1031,362,1222,303,1184,422,1320,480,1550,550,1670,1190,593,1190,681,680,734,567,813,497,894,456],black)
	polygon([850,417,1000,369,933,450,948,491,891,455],Color("a75040"))
	polygon([850,417,1000,369,886,419,899,446],GOLD)
	polygon([868,423,922,447,954,545,1042,482,966,641],Color("e9ab6a"))
	polygon([945,513,980,433,1218,304,1184,422,1096,443,957,600],blue)
	polygon([946,513,979,430,1223,302,1190,347,1071,390,992,440],rim)
	polygon([1060,459,1182,421,1420,515,1184,475,983,671],Color("102a38"))
	stroke([986,609,1107,457,1177,440,1216,451],rim,1.6)
	polygon([686,686,731,566,816,489,895,455,768,582,736,655],Color("244352"))
	polygon([676,705,730,565,811,494,886,458,831,494,741,570],GOLD)
	polygon([823,498,897,457,929,578,941,707,888,563,832,618,861,545],blue)
	polygon([857,536,895,458,909,529,886,564],Color("36605e"))
	stroke([796,720,877,587,915,700],rim,2.)
	stroke([1031,714,1185,512,1349,556],Color("213a48"),2.)

func paint(canvas:Control,t:float):
	ink = canvas
	var size := canvas.size
	var s := minf(size.x/1280.,size.y/720.)
	var origin := (size-Vector2(1280,720)*s)*.5
	canvas.draw_set_transform(origin,0,Vector2.ONE*s)
	canvas.draw_rect(Rect2(-2000,-4000,6200,8500),NIGHT)
	canvas.draw_texture_rect(sky,Rect2(-1800,-105,5200,604),false)
	var sun := Vector2(901,258)
	for radius in [233.,218.,193.]: canvas.draw_circle(sun,radius,Color("ffbe6614"),true,-1,true)
	canvas.draw_circle(sun,172.,Color("ffd592"),true,-1,true)
	for j in 3:
		canvas.draw_arc(sun,188+j*5,0,TAU,136,Color("ffeea45c"),1.,true)
	for i in 48:
		var v := Vector2.from_angle(i*TAU/48.)
		canvas.draw_line(sun+v*199,sun+v*(210 if i%4==0 else 204),Color("ffdb88aa"),1.3)
	for j in 6:
		var p := Vector2(517+80*j+sin(t*.11+j)*31,265+j*17)
		canvas.draw_line(p,p+Vector2(207,0),Color("cf765144"),3+j%3*3)
	skyline(t)
	portrait()
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect(haze,Rect2(0,0,canvas.left().x+590,size.y),false)
	ink = null
