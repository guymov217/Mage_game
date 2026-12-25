extends RefCounted
## One dynamic batch for the ribbon, the writing quill, incoming pages
## and the runes the atlas cuts into the ground. All points track the
## encounter clock, so a paused book stops writing in mid-stroke.
const PAPER := Color("fff0bf")
const GOLD := Color("ffd36f")
const INK := Color("392345")
const RED := Color("fa224e")
const SPROUT := Color("b6f474")
const LEAF := Color("3aa563")
const MOSS := Color("226544")
const Leaf := preload("res://scripts/creatures/atlas_leaf.gd")
const COLORS := {"earth":GOLD,"water":Color("49cbff"),"fire":Color("ff5736")}
const PAINT := """
shader_type spatial;
render_mode specular_disabled;
varying vec4 ink;
void vertex(){ ink = INSTANCE_CUSTOM; }
void fragment(){
	vec2 lip = min(UV,1.-UV);
	vec3 pigment = ink.rgb*(.76+.24*smoothstep(0.,.07,min(lip.x,lip.y)));
	ALBEDO = pigment;
	ROUGHNESS = .9;
	EMISSION = pigment * ink.a;
}
"""


static func enter(a: Creature) -> void:
	var m := a.memory
	m.paths = {}
	for key in COLORS:
		var raw := GlyphShapes.build(a.director.glyph(key))
		var bounds := Rect2(raw[0],Vector2.ZERO)
		for p in raw:
			bounds = bounds.expand(p)
		var path := PackedVector2Array()
		var scale := 1.0/maxf(0.001,maxf(bounds.size.x,bounds.size.y))
		for p in raw:
			var v: Vector2 = (p-bounds.get_center())*scale
			if path.is_empty() or v.distance_to(path[-1]) > 0.032 or p == raw[-1]:
				path.append(v)
		m.paths[key] = path
	if a.director.yard.headless:
		return
	var node := MultiMeshInstance3D.new()
	node.name = "LivingManuscript"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mesh := BoxMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = PAINT
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 768
	mm.visible_instance_count = 0
	node.multimesh = mm
	a.director.add_child(node)
	node.global_transform = Transform3D.IDENTITY
	m.scripture = node


static func draw(a: Creature, ribbon: Vector3, left: Vector3, right: Vector3) -> void:
	var m := a.memory
	var mm: MultiMesh = m.scripture.multimesh
	m.stamp = a.age + 1.0/30.0
	var shapes := cells(a,ribbon,left,right)
	var count := mini(shapes.size(),mm.instance_count)
	for i in count:
		mm.set_instance_transform(i,shapes[i][0])
		mm.set_instance_custom_data(i,shapes[i][1])
	mm.visible_instance_count = count


static func _box(out: Array, p: Vector3, size: Vector3, c: Color, energy := 0.6, basis := Basis.IDENTITY) -> void:
	var paint := c.srgb_to_linear()
	paint.a = energy
	out.append([Transform3D(basis.scaled_local(size),p),paint])


static func _bar(out: Array, p: Vector3, q: Vector3, w: float, c: Color, energy := 1.2) -> void:
	var up := p.direction_to(q)
	if up.is_zero_approx():
		return
	var x := up.cross(Vector3.FORWARD if absf(up.z)<0.95 else Vector3.RIGHT).normalized()
	_box(out,(p+q)*0.5,Vector3(w,p.distance_to(q)+0.45*w,w),c,energy,Basis(x,up,x.cross(up)))


static func pen(a: Creature) -> Vector3:
	var face := a.pos().direction_to(a.director.player()).slide(Vector3.UP).normalized()
	return a.pos()+face*1.9-Vector3.UP.cross(face)*1.45+Vector3.UP*1.08


static func page_ray(axis: Vector3, i: int) -> Vector3:
	return axis.rotated(Vector3.UP,deg_to_rad(-15.0+30.0*i/7.0))


static func _glyph(out: Array, path: PackedVector2Array, p: Vector3, x: Vector3, y: Vector3, color: Color, t: float) -> void:
	var at := p+x*path[0].x+y*path[0].y
	for i in range(1,path.size()):
		var q := p+x*path[i].x+y*path[i].y
		var partial := clampf(t*(path.size()-1)-(i-1),0.0,1.0)
		if partial <= 0.0:
			break
		var tip := at.lerp(q,partial)
		_bar(out,at,tip,0.144,color,1.84)
		at = tip
	_box(out,at,Vector3.ONE*0.194,PAPER,2.35,Basis(Vector3.FORWARD,PI/4))


static func cells(a: Creature, ribbon: Vector3, left: Vector3, right: Vector3) -> Array:
	var m := a.memory
	var out := []
	var face := a.pos().direction_to(a.director.player()).slide(Vector3.UP).normalized()
	var u := Vector3.UP
	var x := u.cross(face)
	var now := a.age
	var progress := clampf(1.0-a.telegraph/maxf(0.01,float(m.wind)),0.0,1.0)
	var flavor: Color = COLORS[m.page]
	# Use the same batch and physics pose as the living spread. Hide
	# covered weak-point markers until the hot sheet turns over.
	var folded: bool = m.has("fold") and m.fold.opened<0.0
	if m.has("fold"):
		_crease(out,m.fold,now)
	var shown: bool = m.stage != 0 or a.visual.get_node("bookmark").visible or m.burn_until > 0.0 or now<m.root_until
	if folded or not shown:
		pass   # (while it keeps its ribbon in, nothing points at it)
	elif m.stage == 0:
		# A scarlet pennant and a V-shaped tassel at the physical bookmark.
		var center := ribbon+face*0.19
		if now<m.root_until:
			_roots(a,out,ribbon,x,face)
		var burn := clampf((float(m.burn_until)-now)/1.2,0.0,1.0)
		for i in 13:
			var k := i/12.0
			var tip := center+u*(k*1.25-0.54)-face*(k*0.57)+x*0.064*sin(now*3.4+k*4.0)
			if burn > 0.0 and k < 1.0-burn:
				_box(out,tip+u*fposmod(k+now,0.56)+x*sin(i*1.7+now)*0.3,Vector3.ONE*0.124,GOLD,2.4)
			else:
				_bar(out,tip-x*0.29,tip+x*0.29,0.128,RED,1.27)
				for sign_x: float in [-1.0,1.0]:
					_box(out,tip+x*0.32*sign_x,Vector3.ONE*0.081,GOLD,1.31)
		for s: float in [-1.0,1.0]:
			var q := center+x*s*(0.66+0.06*cos(now*5.3))+face*0.16
			_bar(out,q-u*0.19,q-x*s*0.15,0.073,PAPER)
			_bar(out,q+u*0.19,q-x*s*0.15,0.073,PAPER)
			if m.shut or now < m.guard_until:
				_bar(out,center+x*s*0.52-u*0.56+face*0.28,center-x*s*0.52+u*0.56+face*0.28,0.17,INK)
	else:
		for focus: Vector3 in [left,right]:
			var pos := focus+face*0.19
			var r := 0.62+sin(now*5)*0.04
			for i in 4:
				var axis := (u if i % 2 == 0 else x)*(1.0 if i < 2 else -1.0)
				var side := axis.cross(face)
				_bar(out,pos+axis*r,pos+axis*0.28+side*0.32,0.096,GOLD,1.7)
				_bar(out,pos+axis*r,pos+axis*0.28-side*0.32,0.096,GOLD,1.7)
			_box(out,pos,Vector3.ONE*0.25,PAPER,2.6,Basis(face,PI/4))
	if m.unbound and not folded:
		for i in 9:
			var phase := now*1.4 + TAU*i/9.0
			var p := a.pos()+x*cos(phase)*3.25+face*sin(phase)*1.98+u*(1.47+sin(phase*2.0)*0.48)
			var rotation := Basis(u,phase)*Basis(Vector3.RIGHT,0.3+phase)
			_box(out,p,Vector3(0.29,0.036,0.44),PAPER,0.62,rotation)
	if m.move == "page_cast" or m.echo_at > now:
		var pos := pen(a)
		_box(out,pos-face*0.14,Vector3(2.42,2.5,0.117),INK,0.54,Basis(x,u,face))
		_glyph(out,m.paths[m.page],pos,x*1.94,-u*1.94,flavor,progress)
		for s: float in [-1.0,1.0]:
			_bar(out,pos+x*1.16*s-u*1.24,pos+x*1.16*s+u*1.24,0.073,GOLD)
		for i in 8:
			var p := pos+x*(i-3.5)*0.315+u*1.20
			_box(out,p,Vector3.ONE*0.155,PAPER if progress*8>i else INK,1.1)
	if m.move == "floor_page" or now < m.floor_until:
		for lane: float in m.lanes:
			_floor(a,out,progress,flavor,lane)
	if m.move in ["spine_slam","cover_clap","leaf_cut"]:
		var p: Vector3 = m.target if m.move == "spine_slam" else a.pos()
		p.y = 0.16
		for s: float in [-1.0,1.0]:
			for i in 17:
				var t := i/16.0
				var q := p+x*(t*2.0-1.0)*2.42+face*s*(1.85-progress*1.73)
				if m.move == "cover_clap":
					q = p+face*t*3.0+x*s*(1.56-progress)
				elif m.move == "leaf_cut":
					q = p+(face*cos(t*1.36)+x*s*sin(t*1.36))*3.49 + u*1.26
				_box(out,q,Vector3.ONE*0.13,RED if i%2 else GOLD,1.3)
	if m.move == "page_storm":
		var start := pen(a)
		for i in 8:
			var p := start+x*(i-3.5)*0.35+u*sin(i*0.8+progress)*0.53
			_box(out,p,Vector3(0.31,0.48,0.056),PAPER,1.26,Basis(x,u,face).rotated(face,(i-3.5)*0.22))
			if m.hard:
				var ray := page_ray(start.direction_to(m.target),i)
				var step := start.distance_to(m.target)/13.0
				for j in range(2,13):
					var edge := i==0 or i==7
					var tint := GOLD if edge else PAPER
					_bar(out,start+ray*step*(j-0.28),start+ray*step*j,0.068 if edge else 0.04,tint,1.05)
	for shot in a.director.projectiles._shots:
		if shot.has("atlas_fan"):
			_box(out,shot.pos,Vector3(0.33,0.49,0.051),PAPER,0.9,Basis(x,u,face).rotated(x,now*11.0+int(shot.atlas_fan)))
	return out


static func _crease(out: Array, leaf: Leaf, now: float) -> void:
	var b := leaf.global_basis
	var x := b.x
	var y := b.y
	var z := b.z
	var p := leaf.global_position
	var ice := Color("5de4fa")
	var ember := Color("fa5324")
	var hue := ice if leaf.icy else ember
	var live := leaf.opened<0.0
	var t := 0.0 if leaf.still else now
	var fade := 0.0 if live else smoothstep(0.0,Leaf.FADE,now-leaf.opened)
	if not live and leaf.still:
		return
	# Dark enamel against ivory and two broad arrows for either margin.
	# Each segment peels into a corner after its swept surface retires.
	for s: float in [-1.0,1.0]:
		var axis := x*s
		for i in 9:
			var w := Leaf.WIDTH/18
			var h := Leaf.HEIGHT-0.045*(i%3)
			var flap := b*Basis(Vector3.UP,s*(0.08*sin(t*1.62+i*0.63)+fade*1.33))
			var q := p+axis*((i+0.5)*w+fade*(2.4+0.13*i))+y*(h*0.5-fade*3.96)+z*0.032*sin(i*1.5+t)
			_box(out,q,Vector3(w*0.98,h,0.077),Color("2e2543") if i<8 else PAPER,0.52,flap)
			for top: float in [-1.0,1.0]:
				_box(out,q+y*top*(h*0.5-0.095),Vector3(w,0.18,0.14),GOLD,0.83,flap)
				if i<8:
					_box(out,q+y*top*(h*0.5-0.27),Vector3(w*0.51,0.07,0.145),PAPER,0.94,flap)
			if i>4:
				for j in 4:
					_box(out,q+z*0.092+y*(1.08-0.126*j),Vector3(w*(0.87 if j%2 else 0.58),0.042,0.051),GOLD,0.76,flap)
		if live:
			var ankle := leaf.side(s)+y*0.08
			var pointing := p+z*0.15+y*1.45
			for base: Vector3 in [ankle-z*1.31,pointing+axis*1.31]:
				var normal := y if base.y<0.4 else z
				var vertical := normal.cross(x)
				for k in 2:
					var q: Vector3 = base+axis*(0.45*k)
					for j: float in [-1.0,1.0]:
						_bar(out,q+axis*0.39,q+vertical*j*0.36,0.112,PAPER,1.16)
			# Footprints and gold tabs map to the same side gap as the
			# two arrows. The printed page has no collision at ankle height.
			for r: float in [-1.0,1.0]:
				_box(out,ankle+z*r*0.17,Vector3(0.32,0.065,0.17),PAPER,1.06,b)
				_box(out,ankle-axis*0.26+z*r*0.17,Vector3(0.105,0.06,0.14),PAPER,1.06,b)
			_box(out,ankle-z*0.52,Vector3(1.22,0.059,0.093),GOLD,1.31,b)
	if live:
		var center := leaf.seam()+z*0.075
		var tip := center+y*0.78
		for s: float in [-1.0,1.0]:
			var r := center+x*s*0.77-y*0.46
			_bar(out,tip,r,0.132,ice,1.68)
			_bar(out,r,center-y*0.46,0.132,ice,1.68)
		# A segmented timer remains legible with shake and motion off.
		var fill := clampf((now-leaf.born)/Leaf.WARNING,0.0,1.0)
		for i in 12:
			_box(out,center+y*1.26+x*(i-5.5)*0.19,Vector3(0.147,0.159,0.068),ember if i+1<=fill*12 else PAPER,1.0,b)
	# Fixed width before and after ignition. No widening underfoot.
	for i in 17:
		var q := p+z*((i+0.5)*Leaf.DEPTH/17.0)+y*(0.055-fade*0.13)
		_box(out,q,Vector3(Leaf.HALF*2,0.09,0.385),Color("247298") if leaf.icy else Color("691f32"),0.78,b)
		for s: float in [-1.0,1.0]:
			var v := q+x*s*(Leaf.HALF-0.08)
			_box(out,v,Vector3(0.127,0.13,0.381),hue,1.43,b)
			var h := 0.028 if now<leaf.born+Leaf.WARNING or not live else 0.28+0.16*sin(t*4.7+s*i)
			_box(out,q+x*s*(0.51+0.34*sin(i*2.078))+y*(h*0.5+0.05),Vector3(0.12,h,0.20),hue,1.13,b)


## Two small coiling shoots leave the red tassel's centre clear.
static func _roots(a: Creature, out: Array, tip: Vector3, side: Vector3, front: Vector3) -> void:
	var base: Vector3 = a.memory.root_base
	var t := a.age
	var k := smoothstep(0.0,0.31,float(a.memory.root_until)-t)
	for sign_x: float in [-1.0,1.0]:
		var right := side*sign_x
		var p := base+right*0.61
		for i in range(1,13):
			var u := i/12.0
			var angle := u*TAU*1.25+0.16*sin(t*3.0)
			var q := base.lerp(tip,u)+Vector3.UP*(0.21*u)
			q += right*(0.51+0.18*cos(angle))+front*sign_x*0.31*sin(angle)
			_bar(out,p,q,0.056+0.064*k,LEAF if i%3 else SPROUT,0.94)
			if i%3==0:
				var axis := (right+Vector3.UP*0.62).normalized()
				_bar(out,q,q+axis*(0.18+k*0.18),0.114,SPROUT,1.14)
			p = q
		_bar(out,p,tip+right*0.21,0.11,SPROUT,1.31)


## Replace only the chosen strip, in the same batch as its neighbours.
## The safe surface is visible immediately. Ferns then unfurl away from
## the actual impact. The margin turns gold just before the heat returns.
static func _moss(a: Creature, out: Array, p: Vector3, live: bool) -> void:
	var moss: Dictionary = a.memory.moss
	var t := a.age
	var age := t-float(moss.start)
	var ending: bool = live and float(moss.until)-t<0.38
	var edge := GOLD if ending else SPROUT
	for i in 21:
		var q := p+Vector3((i-10)*0.322,-0.081,0)
		var y := smoothstep(0.0,0.20,age-absf(q.x-moss.at.x)*0.036)
		if live:
			var green := MOSS.lerp(LEAF,0.25+0.18*cos(2.41*i))
			_box(out,q,Vector3(0.329,0.115+0.074*y,2.34),green,0.68)
		if i%2:
			continue
		for s: float in [-1.0,1.0]:
			var bud := q+Vector3(0,0.12,0.96*s)
			var length := 0.12+y*0.27
			var leaf := bud+Vector3(0.19,0.08+length*0.4,-length*s)
			_bar(out,bud,leaf,0.14,LEAF if i%4 else edge,0.83)
			_bar(out,bud,bud+Vector3(-0.15,length*0.6,0.076*s),0.117,edge,1.0)
			if i%6==0 and live:
				_box(out,leaf+Vector3.UP*0.079,Vector3.ONE*0.109,PAPER,1.6,Basis(Vector3.RIGHT,0.72))
	for s: float in [-1.0,1.0]:
		_bar(out,p+Vector3(-3.4,0,1.2*s),p+Vector3(3.4,0,1.2*s),0.071,edge,1.15)
		_bar(out,p+Vector3(3.4*s,0,1.2),p+Vector3(3.4*s,0,-1.2),0.071,edge,1.15)
		var stem := p+Vector3(s*1.2,0.067,0.63)
		var joint := stem-Vector3.BACK*0.55
		_bar(out,stem,joint,0.09,edge,1.36)
		for sign_x: float in [-1.0,1.0]:
			_bar(out,joint,joint+Vector3(0.39*sign_x,0,-0.57),0.095,edge,1.35)


static func _floor(a: Creature, out: Array, progress: float, flavor: Color, lane: float) -> void:
	var m := a.memory
	var p: Vector3 = m.floor_center+Vector3.UP*0.154+Vector3.BACK*lane
	var live: bool = a.age < m.floor_until
	if m.page=="fire" and not m.moss.is_empty() and m.moss.lane==lane and (not live or a.age<m.moss.until):
		_moss(a,out,p,live)
		return
	var earth: bool = m.page == "earth"
	var t := a.age
	var u := Vector3.UP
	for side: float in [-1.0,1.0]:
		var start := p+Vector3(-3.4*side,0,1.2*side)
		var end := p+Vector3(3.4*side,0,1.2*side)
		_bar(out,start,end,0.066,flavor,1.44)
		_bar(out,end,end-Vector3.BACK*2.4*side,0.066,flavor,1.44)
		for i in 25:
			if live or i<=progress*25:
				var q := start.lerp(end,(i+0.5)/25.0)
				_box(out,q-Vector3.BACK*0.17*side,Vector3(0.076,0.04,0.14+0.09*(i%2)),PAPER,1.53)
		if earth:
			for j in 6:
				for i in 17:
					var z := side*(0.53+j*1.33)
					var x := (i-8)*0.93
					if (j == 0 and absf(x) <= 3.4) or Vector2(x,z).length() > 8.0:
						continue
					# Broken basalt pushed out of the ink. A fixed fracture
					# pattern keeps every emerging shard on its warning.
					var fracture := i*1.97+j*4.13+side*0.82
					var q := p+Vector3(x+sin(fracture)*0.19,-0.118,z+cos(fracture*1.74)*0.18)
					var gilt := (i+j*3+int(side))%5 == 0
					var cut := Basis(u,fracture)*Basis(Vector3.BACK,0.23+0.24*sin(fracture))
					var tip := GOLD if gilt else Color("a4cce1")
					if not live:
						_box(out,q,Vector3(0.39,0.058,0.088),tip,1.37,Basis(u,fracture))
						_box(out,q+u*0.018,Vector3(0.078,0.067,0.29),tip,1.06,Basis(u,fracture))
						continue
					var h := (0.60+0.17*sin(fracture*2.4)+0.045*cos(t*6.0+fracture))*clampf((t-float(m.floor_start))*7.5,0.1,1.0)
					var w := 0.29+cos(fracture)*0.067
					_box(out,q+cut.y*h*0.18,Vector3(w*1.53,h*0.62,w*1.21),Color("374666"),0.21,cut)
					_box(out,q+cut.y*h*0.52,Vector3(w,h*0.67,w*0.85),Color("627ea1"),0.33,cut)
					_box(out,q+cut.y*h*0.90,Vector3(w*0.56,h*0.28,w*0.54),tip,1.04 if gilt else 0.34,cut.rotated(cut.z,0.49))
	if live:
		for i in 21:
			var q := p+Vector3((i-10)*0.322,-0.113,0)
			var tint := Color("926340") if earth else (Color("c92910") if m.page=="fire" else Color("187cc1"))
			_box(out,q,Vector3(0.31,0.095,2.32),tint.lightened((i%3)*0.047),0.66)
			if not earth:
				for j in 4:
					var phase := t*(1.73 if m.page=="fire" else 0.94)+i*0.475+j*0.373
					var h := 0.06+0.39*pow(1.0-fposmod(phase,1.0),2.0) if m.page=="fire" else 0.07+sin(phase*6.1)*0.06
					var tip := q+Vector3(0,h*0.5+0.063,j*0.52-0.81)
					_box(out,tip,Vector3(0.13,h,0.129),flavor,1.79)
	_glyph(out,m.paths[m.page],p+u*0.048,Vector3.RIGHT*3.6,Vector3.BACK*1.63,flavor,1.0 if live else progress)
