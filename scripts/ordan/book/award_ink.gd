extends RefCounted
## Brass inlay and a compass rose. book_view.gd turns what is drawn here into cells (_in_cells). A filled ribbon and a check
## distinguish earned medals even without colour.
const INK := Color("0d1330")
const GILT := Color("ffdb83")
const BRASS := Color("b5843f")
const IVORY := Color("fff5ce")
const TEAL := Color("24407e")
const WAX := Color("8a3b3a")
const FAINT := Color("5b628c")
const ETCH := Color("8f97c4")
const PARCHMENT := Color("1c2450")
const X := Vector2.RIGHT
const Y := Vector2.DOWN


static func _star(c: Control, p: Vector2, r: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(p+Vector2.from_angle(i*PI/4.0)*r*(1.0 if i%2==0 else 0.31))
	c.draw_colored_polygon(points,tint)


const SMALL := {true: ["..bbb..", ".btttb.", "btttwtb", "bwtwttb", "btwtttb", ".btttb.", "..bbb.."], false: ["...f...", "..f.f..", ".f...f.", "f.....f", ".f...f.", "..f.f..", "...f..."]}


## The mark in front of a name in the list, seven cells wide.
static func small(c: Control, corner: Vector2, earned: bool) -> void:
	for y in 7:
		for x in 7:
			var tone: Variant = {"b": BRASS, "t": TEAL, "w": IVORY, "f": FAINT}.get(SMALL[earned][y][x])
			if tone != null:
				c.draw_rect(Rect2(corner + Vector2(x, y) * 6.0, Vector2(6, 6)), tone)


static func paint(c: Control, center: Vector2, medals: Array[Dictionary], choice: int) -> void:
	var row: Dictionary = medals[choice]
	var done: bool = row.earned
	var ink := GILT if done else ETCH
	var glint := IVORY if done else BRASS
	var ground := TEAL if done else PARCHMENT
	for s: float in [-1.0,1.0]:
		var dir := X*s
		var tab := center+dir*45.0+Y*135.0
		c.draw_colored_polygon([center+Y*71,center+dir*61+Y*67,tab+dir*31+Y*24,
			tab-Y*0.5,tab-dir*24+Y*27],WAX if done else FAINT)
		c.draw_line(center+dir*44+Y*79,tab+dir*18,ink,2.1,true)
	c.draw_circle(center,125.0,INK if done else FAINT)
	c.draw_circle(center,121.0,ground)
	# Tick marks correspond to actual recorded discoveries, not time played.
	var n := maxi(1,row.total)
	var gap := 0.024 if n>1 else 0.0
	for j in n:
		var start := TAU*j/n-PI/2
		var mark: bool = j<row.count
		c.draw_arc(center,115.0,start+gap,start+TAU/n-gap,64 if n==1 else 24,
			(GILT if done else TEAL) if mark else FAINT,8.0 if mark else 2.6,true)
	c.draw_arc(center,104,0.0,TAU,128,ink,1.7,true)
	for i in 8:
		var dir := Vector2.from_angle(i*PI/4)
		_star(c,center+dir*97,7.0 if i%2==1 else 9.0,ink)
		for j in range(1,6):
			c.draw_circle(center+dir.rotated(j*PI/24)*97,1.45,ink)
	_emblem(c,center,choice,ink,glint,ground)
	if done:
		var bead := center+Y*122
		c.draw_circle(bead,19,BRASS)
		c.draw_circle(bead,15,WAX)
		_star(c,bead,11,IVORY)


static func _emblem(c: Control, p: Vector2, index: int, ink: Color, light: Color, base: Color) -> void:
	match index:
		0:
			var tip := p+Vector2(28,-25)
			c.draw_line(p+Vector2(-43,46),tip,ink,8,true)
			c.draw_line(p+Vector2(-42,43),p+Vector2(-14,15),light,13,true)
			_star(c,tip,32,light)
			for off: Vector2 in [Vector2(-23,-43),Vector2(49,15),Vector2(4,-60)]:
				_star(c,p+off,10,ink)
		1:
			for i in 4:
				var d := Vector2.from_angle(PI*0.5*i)
				c.draw_arc(p+d*33,26,0.0,TAU,40,ink,4.0,true)
				_star(c,p+d*39,12,light)
			_star(c,p,17,ink)
		2:
			for side: float in [-1.0,1.0]:
				var h := X*side
				var corner := p+h*57-Y*46
				c.draw_colored_polygon([p-Y*29,corner,corner+Y*76,p+Y*48],ink)
				c.draw_line(p-Y*29,p+Y*49,base,3.7,true)
				for i in 4:
					var origin := p-Y*15+h*11+Y*i*14
					c.draw_line(origin,origin+h*35-Y*10,base,3.8,true)
				c.draw_line(p+Y*56,p+Y*37+h*62,light,3.3,true)
		3:
			for side: float in [-1.0,1.0]:
				c.draw_arc(p+X*26*side,38,0.0,TAU,64,ink,5.2,true)
				_star(c,p+X*41*side,16,light)
			_star(c,p-Y*51,10,ink)
			_star(c,p+Y*51,10,ink)
		4:
			c.draw_rect(Rect2(p-Vector2(35,46),Vector2(70,92)),ink)
			for side: int in [-1,1]:
				var at := p+Y*side*44
				c.draw_line(at-X*44,at+X*44,light,12,true)
				c.draw_circle(at-X*44,8,ink)
				c.draw_circle(at-X*44,4,base)
			for j in 3:
				var line := p-Y*24+Y*13*j
				c.draw_line(line-X*23,line+X*(21-4*j),base,3.5,true)
			c.draw_circle(p+Y*21,12,base)
			_star(c,p+Y*21,9,light)
		5:
			for side: float in [-1.0,1.0]:
				var east := side*X
				var eye := p+east*27-Y*10
				c.draw_colored_polygon([p+Y*56,p-Y*26,eye+east*33-Y*34,eye+east*17+Y*43],ink)
				c.draw_circle(eye,24,base)
				c.draw_circle(eye,15,light)
				c.draw_circle(eye,9,base)
				c.draw_circle(eye-X*4-Y*4,3,light)
			c.draw_colored_polygon([p-X*12+Y*8,p+X*12+Y*8,p+Y*29],light)
		6:
			for j in range(-1,2):
				var h := 40 if j==0 else 11
				var top := p+X*j*33-Y*h
				c.draw_rect(Rect2(top-X*12,Vector2(24,h+39)),ink)
				c.draw_colored_polygon([top-X*18,top+X*18,top-Y*29],light)
				for k in 2:
					c.draw_line(top+Y*(7+k*18),top+Y*(15+k*18),base,4.0,true)
			c.draw_line(p-X*60+Y*49,p+X*60+Y*49,light,5.0,true)
		7:
			c.draw_rect(Rect2(p+Vector2(-38,-9),Vector2(76,39)),ink)
			c.draw_colored_polygon([p-X*68-Y*16,p-Y*48,p+X*68-Y*16,p+Y*15],light)
			c.draw_line(p-X*38-Y*1,p+Y*17,base,3.0,true)
			c.draw_line(p+X*38-Y*1,p+Y*17,base,3.0,true)
			c.draw_line(p+X*58-Y*19,p+X*58+Y*24,ink,4.0,true)
			_star(c,p+X*58+Y*25,11,ink)
			_star(c,p+Y*53,15,ink)
