extends SceneTree

## Atlas próprio da Liga. Cada composição ocupa 96 × 80 pixels de arte.
## Gerar com godot --headless --script tools/paint_league.gd e reimportar.
const W := 96
const H := 80
var atlas := Image.create(W * 4, H * 4, false, Image.FORMAT_RGBA8)
var origin := Vector2i.ZERO
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 4017
	for i in 4:
		origin = Vector2i(i * W + W / 2, 58)
		glacier(i)
		origin.y += H
		dojo(i)
		origin.y += H
		crypt(i)
		origin.y += H
		terrace(i)
	quit(atlas.save_png("res://assets/maps/league_reliefs.png"))


func dot(x: int, y: int, ink: Color) -> void:
	if x < -48 or x >= 48 or y < -58 or y > 21:
		return
	var u := origin.x + x
	var v := origin.y + y
	atlas.set_pixel(u, v, atlas.get_pixel(u,v).blend(ink))


func box(x: int, y: int, w: int, h: int, ink: Color) -> void:
	for j in range(y,y+h):
		for i in range(x,x+w):
			dot(i,j,ink)


func line(x: int, y: int, x1: int, y1: int, ink: Color) -> void:
	var n := maxi(1,maxi(absi(x1-x),absi(y1-y)))
	for k in n+1:
		var t := float(k)/n
		dot(roundi(lerpf(x,x1,t)),roundi(lerpf(y,y1,t)),ink)


func oval(x: int, y: int, w: int, h: int, ink: Color, glow := false) -> void:
	for j in range(-h,h+1):
		for i in range(-w,w+1):
			var d := float(i*i)/(w*w)+float(j*j)/(h*h)
			if d <= 1.0:
				dot(x+i,y+j,Color(ink,ink.a * (1.0-d)*(1.0-d)) if glow else ink)


func polygon(x: int, y: int, pts: PackedVector2Array, ink: Color) -> void:
	var bounds := Rect2(pts[0],Vector2.ZERO)
	for p in pts:
		bounds = bounds.expand(p)
	for j in range(int(bounds.position.y),int(bounds.end.y)+1):
		for i in range(int(bounds.position.x),int(bounds.end.x)+1):
			if Geometry2D.is_point_in_polygon(Vector2(i,j),pts):
				dot(x+i,y+j,ink)


func ice(x: int, y: int, w: int, h: int, lean: int) -> void:
	# Silhueta sem tinta preta. Um plano leitoso, dois translúcidos e a luz refratada no pé.
	var tip := Vector2(lean,-h)
	var left := Vector2(lean-w,-h*0.65)
	var ridge := Vector2(lean*0.7+w*0.22,-h*0.76)
	var right := Vector2(lean+w,-h*0.68)
	var a := Vector2(-w*0.75,0)
	var b := Vector2(w*0.24,2)
	var c := Vector2(w*0.78,0)
	polygon(x,y,[a,left,tip,right,c,b],Color("23466e"))
	polygon(x,y,[a,left,ridge,b],Color("64c8e0"))
	polygon(x,y,[b,ridge,right,c],Color("347fb1"))
	polygon(x,y,[left,tip,ridge],Color("edfcff"))
	polygon(x,y,[ridge,tip,right],Color("91ebf5"))
	polygon(x,y,[a,left.lerp(a,0.28),b],Color("4196bf"))
	polygon(x,y,[b,ridge.lerp(b,0.2),right.lerp(c,0.48)],Color("53b6d4"))
	polygon(x,y,[a,ridge.lerp(b,0.58),c,b],Color("a4f4ff72"))
	line(x+int(left.x),y+int(left.y),x+int(a.x),y,Color("d2fbff"))
	line(x+int(ridge.x),y+int(ridge.y),x+int(b.x),y+1,Color("aff1ff"))
	line(x+lean,y-h,x+int(right.x),y+int(right.y),Color("dcffff"))
	line(x+int(left.x),y+int(left.y)+4,x+int(ridge.x),y+int(ridge.y)+6,Color("defbffad"))


func glacier(v: int) -> void:
	var size := 33 - v*5
	oval(1,0,size+11,16,Color("0a3063ca"),true)
	for k in 7:
		var x := rng.randi_range(-size,size)
		var y := rng.randi_range(-6,4)
		oval(x,y,8,3,Color("28567cb5"))
		oval(x-1,y-1,7,2,Color("81c9d9c2"))
	# Ombra atravessada por reflexos horizontais no gelo.
	for j in 14:
		var xx := rng.randi_range(-size/2,size/2)
		line(xx,j+3,xx+6,j+3,Color("8deaff55"))
	oval(-3,0,size,6,Color("244d74"))
	oval(-4,-2,size-2,5,Color("4d9abb"))
	if v < 3:
		ice(-11,0,6,21-v*3,-10)
		ice(9,-2,7,27-v*5,6)
		ice(-2,-1,10-v,45-v*10,-4+v*4)
	ice(-6,3,5,14,-6)
	ice(7,3,4,11,6)
	for i in 16:
		var x := rng.randi_range(-size,size)
		var y := 5 - int(absf(x)*0.13) + rng.randi_range(-2,2)
		var w := rng.randi_range(2,6)
		oval(x,y,w,2,Color("4a8fb2"))
		oval(x-1,y-1,w-1,2,Color("8dcddc"))
		line(x-w+1,y-2,x+1,y-2,Color("d3f9f9"))
	for i in 25:
		var x := rng.randi_range(-size-7,size+7)
		var y := rng.randi_range(4,12)
		box(x,y,rng.randi_range(1,3),1,Color("cdf8fa9d"))
	oval(0,-8,size+8,20,Color("65efff48"),true)


func rock(x: int,y: int,w: int,h: int, pal: Array[Color]) -> void:
	oval(x+2,y+1,w+3,3,Color("160f2a89"))
	var a := Vector2(-w,-h*0.48)
	var b := Vector2(-w*0.5,-h)
	var c := Vector2(w*0.45,-h+1)
	var d := Vector2(w,-h*0.38)
	var e := Vector2(w*0.7,0)
	var f := Vector2(-w*0.83,0)
	var g := Vector2(-w*0.28,-h*0.46)
	polygon(x,y,[a,b,c,d,e,f],pal[0])
	polygon(x,y,[a,b,c,g],pal[3])
	polygon(x,y,[a,g,f],pal[2])
	polygon(x,y,[g,c,d,e],pal[1])
	line(x+int(b.x),y-h,x+int(c.x),y-h+1,pal[4])


func fire(x: int,y: int,ghost: bool) -> void:
	var glow := Color("70ffc9") if ghost else Color("ffad34")
	var heart := Color("cefff1") if ghost else Color("ffffb3")
	oval(x,y-4,23,21,Color(glow,0.30),true)
	polygon(x,y,[Vector2(-4,-2),Vector2(-3,-9),Vector2(-1,-6),Vector2(2,-14),Vector2(2,-8),Vector2(4,-4),Vector2(2,1),Vector2(-2,1)],glow)
	oval(x,y-2,2,4,heart)
	dot(x-3,y-13,glow)
	dot(x+3,y-17,heart)


func dojo(v: int) -> void:
	var pal: Array[Color] = [Color("45252b"),Color("6f3933"),Color("925142"),Color("b27150"),Color("d89c67")]
	oval(3,0,41,14,Color("411828be"),true)
	for j in 18:
		var x := rng.randi_range(-35,32)
		var y := rng.randi_range(-5,9)
		rock(x,y,rng.randi_range(2,6),rng.randi_range(2,5),pal)
	if v == 3:
		rock(1,0,12,9,pal)
		return
	for i in 3-v:
		var x := [-16,16,0][i] as int
		var h := 20 + i*7
		oval(x+4,2,11,4,pal[0])
		box(x-6,-h,13,h,Color("58252a"))
		box(x-5,-h,8,h-2,Color("ac4533"))
		box(x-4,-h,2,h-2,Color("df7647"))
		for j in 4:
			line(x-5,-h+6+j*2,x+5,-h+8+j*2,Color("e4aa69"))
			line(x+3,-h+7+j*2,x+6,-h+8+j*2,Color("956044"))
		oval(x,-h,6,3,Color("6c3730"))
		oval(x-1,-h-1,5,2,Color("ffc378"))
		oval(x,-h,3,1,Color("b47148"))
	if v == 0:
		box(-10,-38,21,5,Color("452a2a"))
		box(-8,-36,17,2,Color("c48a53"))
		box(-11,-39,23,2,Color("edab54"))
		for i in 3: fire(i*5-5,-39,false)
		oval(0,-25,32,38,Color("ff932640"),true)
	rock(8,5,9,7,pal)
	rock(-9,6,5,4,pal)


func crypt(v: int) -> void:
	var pal: Array[Color] = [Color("231d38"),Color("3e3359"),Color("52456e"),Color("776493"),Color("ab95bf")]
	oval(4,1,42,15,Color("100b23f4"),true)
	for i in 12:
		rock(rng.randi_range(-30,26),rng.randi_range(-4,5),rng.randi_range(3,7),rng.randi_range(3,6),pal)
	if v < 3:
		var h := 30-v*5
		oval(1,-h,12,9,pal[0])
		box(-11,-h,25,h,pal[0])
		oval(-1,-h-1,11,9,pal[4])
		box(-12,-h,22,h-2,pal[3])
		oval(-1,-h,10,8,pal[3])
		oval(-1,-h+1,8,6,pal[1])
		box(-9,-h+1,17,h-4,pal[1])
		box(-8,-h+2,15,h-6,pal[2])
		for k in 3:
			box(-5,-12+k*3,8+k,1,pal[1])
		if v < 2:
			oval(-1,-h+3,5,3,pal[0])
			oval(-1,-h+3,2,3,Color("8beacb"))
			box(-1,-h+1,1,5,pal[0])
		for k in 2:
			box(-14-2*k,-5+3*k,28+4*k,4,pal[0])
			box(-14-2*k,-5+3*k,27+4*k,1,pal[3])
			box(-14-2*k,-4+3*k,21+4*k,2,pal[1])
	for i in 3:
		var x := [-16,14,20][i] as int
		var y := 4-i*2
		oval(x,y,5,2,pal[0])
		box(x-2,y-8-i,5,8+i,Color("917e98"))
		box(x-2,y-8-i,2,8+i,Color("ebdfc2"))
		fire(x,y-9-i,true)
	for i in 30:
		var x := rng.randi_range(-27,21)
		var y := rng.randi_range(2,7)
		oval(x,y,2,1,Color("492f68"))
		dot(x,y-1,Color("c485db"))


func terrace(v: int) -> void:
	var pal: Array[Color] = [Color("1f263f"),Color("354567"),Color("536890"),Color("8998b2"),Color("dbe2d3")]
	oval(4,0,42,16,Color("141d3ec4"),true)
	for i in 10:
		rock(rng.randi_range(-29,26),rng.randi_range(-4,6),rng.randi_range(3,7),rng.randi_range(3,6),pal)
	if v < 3:
		var h := 38-v*10
		box(-10,-h,21,h,pal[0])
		box(-9,-h,15,h,pal[2])
		for i in 4:
			box(-9+i*4,-h,1,h,pal[3])
			box(-7+i*4,-h,2,h,pal[1])
		for y in [-h,-h+5,-8,-4,0]:
			var width := 15 if y == -h or y == 0 else 12
			box(-width,y,width*2,4,pal[0])
			box(-width,y,width*2-5,2,pal[3])
			box(-width,y,width,1,pal[4])
		if v < 2:
			for side in [-1,1]:
				for i in 3:
					var x: int = side*(22-i*4)
					line(0,-h+5+i*3,x,-h-12+i*3,Color("986335"))
					line(0,-h+4+i*3,x,-h-13+i*3,Color("ffe29b"))
			oval(0,-h+3,5,6,Color("9c5934"))
			oval(0,-h+2,4,5,Color("f5c358"))
			oval(-1,-h,2,2,Color("fffcc9"))
			oval(0,-h,18,18,Color("ffbf5459"),true)
	for i in 7:
		var x := rng.randi_range(-28,26)
		var y := rng.randi_range(3,10)
		line(x,y,x+5,y-3,Color("c0934d"))
		line(x,y-1,x+4,y-3,Color("ffdd90"))

