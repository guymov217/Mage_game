extends Node3D
## Shadow theatre and its three travelling apprentices, built out of the
## existing evening-class cube. Each site is culled and batched separately.
const FIXED := 264
const MOVING := 520
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BRASS := Color("ab653b")
const GOLD := Color("ffbc50")
const PAPER := Color("fff0ca")
const GLASS := Color("7ae8fb")
const NIGHT := Color("151c37")
const JADE := Color("67f3c5")
const AMBER := Color("ff8051")
const VIOLET := Color("b89fff")
const COATS := [Color("773159"),Color("145a67"),Color("473777")]
const SKIN := [Color("f0b670"),Color("ac6f52"),Color("d88e70")]
const HEIGHT := 3.72
var post := -1
var caption: Label3D
var still_frame: MultiMesh
var cast_frame: MultiMesh
var fixed_count := 0
var written := 0
var _batch: MultiMesh
var _glyphs := {}
var _room := -1
var _text := ""
var _last := -1.0


func _frame(cube: BoxMesh, maximum: int) -> MultiMesh:
	var display := MultiMeshInstance3D.new()
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = cube
	mm.instance_count = maximum
	mm.custom_aabb = AABB(Vector3(-4,-0.1,-2),Vector3(8,6,6))
	mm.visible_instance_count = 0
	display.multimesh = mm
	add_child(display)
	return mm


func _box(at: Vector3, size: Vector3, ink: Color, glow := 0.32, turn := Basis.IDENTITY) -> void:
	if written<_batch.instance_count:
		var tint := ink.srgb_to_linear()
		tint.a = glow
		_batch.set_instance_transform(written,Transform3D(turn.scaled_local(size),at))
		_batch.set_instance_custom_data(written,tint)
	written += 1


func _beam(a: Vector3, b: Vector3, width: float, ink: Color, glow := 0.52) -> void:
	var along := a.direction_to(b)
	if along.is_zero_approx():
		return
	var side := along.cross(Z if absf(along.z)<0.91 else X).normalized()
	_box((a+b)*0.5,Vector3(width,a.distance_to(b)+0.018,width),ink,glow,Basis(side,along,side.cross(along)))


func _point(p: Vector3, s: float, ink: Color, glow := 1.2) -> void:
	_box(p,Vector3.ONE*s,ink,glow,Basis(Z,PI/4))


func build(cube: BoxMesh, which: int) -> void:
	post = which
	if post<0:
		still_frame = _frame(cube,FIXED)
		cast_frame = _frame(cube,MOVING)
	else:
		cast_frame = _frame(cube,232)
	visible = false
	if DisplayServer.get_name()=="headless":
		return
	caption = Label3D.new()
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.visible = false
	caption.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caption.modulate = PAPER
	caption.outline_modulate = Color("111125")
	caption.outline_size = 17
	caption.shaded = false
	add_child(caption)


func hide_caption() -> void:
	if caption:
		caption.visible = false
	_last = -1.0


func _letters(p: Vector3, on: bool, text: String, width: float) -> void:
	if not caption:
		return
	caption.visible = on
	if not on:
		return
	caption.position = p
	if text==_text:
		return
	_text = text
	caption.font = HubFonts.face(true)
	caption.font_size = HubFonts.size_for(49)
	caption.text = text
	var extent := caption.font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,-1,caption.font_size)
	caption.pixel_size = minf(0.0057,width/maxf(extent.x,1.0))


func _icon(id: String) -> PackedVector2Array:
	if not _glyphs.has(id):
		var stroke := GlyphShapes.build(Grammar.school(id).symbol)
		var bounds := Rect2(stroke[0],Vector2.ZERO)
		for v in stroke:
			bounds = bounds.expand(v)
		var points := PackedVector2Array()
		for j in 31:
			var pick := roundi((stroke.size()-1)*j/30.0)
			points.append((stroke[pick]-bounds.get_center())*0.76/maxf(0.001,maxf(bounds.size.x,bounds.size.y)))
		_glyphs[id] = points
	return _glyphs[id]


func _dial(p: Vector3, id: String) -> void:
	# A front-facing copy of the actual one-stroke glyph. The first bead is
	# raised, so drawing direction survives a colour-vision adjustment.
	var ink := Wizard.school_color(id).lightened(0.31)
	for layer in 3:
		var size := 1.13-0.074*layer
		for j in 2:
			_box(p+Z*0.018*layer,Vector3(size,size,0.075),[BRASS,ink,NIGHT][layer],0.45,Basis(Z,j*PI/4))
	var icon := _icon(id)
	var prev := Vector3.ZERO
	for i in icon.size():
		var q := p+Vector3(icon[i].x,-icon[i].y,0.11)
		if i==0:
			_point(q+Z*0.021,0.093,GOLD,1.34)
		else:
			_beam(prev,q,0.045,ink,1.42)
		prev = q


func _build_stage(m) -> void:
	_batch = still_frame
	written = 0
	for i in 3:
		_dial(m.seat(i)-m.STAGE,m.school(i))
	var center: Vector3 = m.STAR-m.STAGE
	# A flat inlaid mark. The walkway to the tower stays open.
	for l in 2:
		var factor := 1.5-0.16*l
		for j in 2:
			_box(center+Y*(0.068+0.012*l),Vector3(factor,0.022,factor),BRASS if l==0 else NIGHT,0.22,Basis(Y,j*PI/4))
	for j in 8:
		var a := X.rotated(Y,j*PI/4)*0.72
		var b := a.rotated(Y,PI/8)*0.38
		var c := a.rotated(Y,PI/4)
		var p := center+Y*0.115
		_beam(p+a,p+b,0.044,GOLD,1.41)
		_beam(p+b,p+c,0.044,GOLD,1.41)
	for s: float in [-1.0,1.0]:
		var base := Vector3(s*3.26,0,-0.29)
		_box(base+Y*0.16,Vector3(0.54,0.32,0.48),NIGHT)
		_box(base+Y*0.35,Vector3(0.62,0.075,0.59),GOLD,0.61)
		_beam(base+Y*0.32,base+Y*4.65,0.078,BRASS)
		_point(base+Y*4.79,0.21,GLASS)
		for j in 12:
			var h := base+Vector3(-s*j*0.285,4.41+cos(j*TAU/11.0)*0.18,0)
			_box(h,Vector3(0.295,0.049,0.05),BRASS)
			if j%2==1:
				_point(h-Y*0.125,0.124,GOLD if j%4==1 else PAPER)
		for j in 3:
			var cloth := base+X*s*(j-1)*0.14+Y*(3.51+0.09*absf(j-1))
			_box(cloth,Vector3(0.149,0.97,0.08),COATS[0])
			_point(cloth-Y*0.56,0.079,GOLD)
			_point(cloth+Z*0.052,0.077,GOLD)
	fixed_count = written
	still_frame.visible_instance_count = mini(written,FIXED)
	_room = m.scene_id


func _actor(feet: Vector3, yaw: float, role: int, arm: float, nod: float) -> void:
	var turn := Basis(Y,yaw)
	var cloth: Color = COATS[role]
	var skin: Color = SKIN[role]
	for j in 5:
		var w := 0.65-0.066*j
		_box(feet+Y*(0.22+j*0.158),Vector3(w,0.17,w*0.68),cloth.lightened(0.037*j),0.51,turn)
	_box(feet+Y*0.155,Vector3(0.67,0.047,0.47),GOLD,0.66,turn)
	_box(feet+Y*0.96,Vector3(0.44,0.25,0.36),cloth,0.45,turn)
	_box(feet+Y*1.075,Vector3(0.47,0.086,0.41),GOLD,0.65,turn)
	_box(feet+Y*0.785,Vector3(0.48,0.089,0.38),NIGHT,0.3,turn)
	_point(feet+Y*0.785+turn.z*0.2,0.083,GOLD)
	var head := feet+Y*(1.302-0.068*nod)+turn.z*nod*0.072
	_box(head,Vector3(0.353,0.35,0.333),skin,0.57,turn)
	_box(head-turn.z*0.115,Vector3(0.405,0.409,0.19),NIGHT,0.28,turn)
	for s: float in [-1.0,1.0]:
		_box(head+turn*Vector3(s*0.09,0.021,0.178),Vector3(0.04,0.056,0.028),NIGHT,0.17,turn)
		var sleeve := feet+turn*Vector3(0.204*s,1.01,0)
		var wrist := feet+turn*Vector3(s*(0.29+0.15*arm),0.91+0.42*arm,0.275)
		_beam(sleeve,wrist,0.159,cloth,0.53)
		_box(wrist,Vector3.ONE*0.126,skin,0.56,turn)
		_box(feet+turn*Vector3(s*0.144,0.069,0.053),Vector3(0.134,0.131,0.223),NIGHT,0.19,turn)
	_box(head+Y*0.188,Vector3(0.81,0.07,0.56),cloth,0.42,turn)
	for i in 5:
		var w := 0.45-i*0.078
		_box(head+Y*(0.26+0.097*i)+turn.x*i*i*0.011,Vector3(w,0.107,w),GOLD if i==0 else cloth,0.55,turn)
	_point(head+Y*0.744+turn.x*0.21,0.072,GOLD)


func _book(p: Vector3, yaw: float) -> void:
	for s: float in [-1.0,1.0]:
		var turn := Basis(Y,yaw)*Basis(Z,s*0.29)
		var cover := p+turn.x*s*0.26
		_box(cover,Vector3(0.528,0.072,0.51),COATS[0],0.34,turn)
		_box(cover+turn.y*0.077,Vector3(0.48,0.083,0.47),PAPER,0.84,turn)
		for k in 3:
			_box(cover+turn.y*0.122+turn.z*(k-1)*0.115,Vector3(0.31,0.011,0.038),BRASS,0.38,turn)


func _puppet(id: int, p: Vector3, t: float, strength: float, yaw := 0.0) -> void:
	var b := Basis(Y,yaw)
	var x := b.x
	var z := b.z
	match id:
		0: # boiling pot
			for j in 4:
				_box(p+Y*(j-2)*0.096,Vector3(0.66-0.049*absf(j-2),0.103,0.43),GOLD if j==3 else BRASS,0.52,b)
			for j in 10:
				var wave := (j%5)*0.118
				_point(p+Y*(0.198+wave)+x*(sin(t*3.0+wave*8.0)*0.085+(-0.12 if j<5 else 0.12)),0.086,GLASS)
		1: # Nera's reading lamp
			_box(p-Y*0.246,Vector3(0.51,0.092,0.37),BRASS,0.61,b)
			_beam(p-Y*0.25,p+Y*0.25,0.087,GOLD)
			for i in 3:
				_box(p+Y*(0.121+i*0.09),Vector3(0.61-0.121*i,0.1,0.49-0.071*i),AMBER,0.66,b)
			_point(p+z*0.114+Y*0.041,0.144,PAPER,1.55)
		2: # opening seedling
			_beam(p-Y*0.31,p+Y*0.13,0.047,JADE)
			for i in 7:
				var a := TAU*i/7.0+t*0.49
				_point(p+Y*0.158+(x*cos(a)+Y*sin(a))*(0.127+strength*0.061),0.112,AMBER if i%2 else PAPER)
			_point(p+Y*0.158,0.115,GOLD)
			for s: float in [-1.0,1.0]:
				_beam(p-Y*0.29,p-Y*0.16+x*s*0.175,0.074,JADE)
		3: # the lightning jar
			for s: float in [-1.0,1.0]:
				_beam(p+x*0.31*s-Y*0.23,p+x*0.31*s+Y*0.22,0.055,GLASS)
				_beam(p+x*0.31*s+Y*0.22,p+x*0.175*s+Y*0.31,0.054,GLASS)
			for u in [-0.25,0.32]:
				_box(p+Y*u,Vector3(0.65 if u<0.0 else 0.414,0.055,0.421),GOLD,0.71,b)
			_beam(p+x*0.084+Y*0.227,p-x*0.128,0.047,PAPER,1.2)
			_beam(p-x*0.128,p+x*0.092,0.048,PAPER,1.2)
			_beam(p+x*0.092,p-x*0.055-Y*0.178,0.047,PAPER,1.2)
		4: # the keeper's atlas
			_book(p-Y*0.145,yaw)
			for s: float in [-1.0,1.0]:
				_beam(p+x*s*0.327+Y*0.12,p+x*s*0.176+Y*0.32,0.05,AMBER,1.07)
				_beam(p+x*s*0.176+Y*0.32,p,0.049,AMBER,1.07)
		5: # gilded ink whale
			for j in range(-4,5):
				var q := p+x*j*0.100
				var w := maxf(0.108,0.35-0.019*(j+1)*(j+1))
				_box(q,Vector3(0.114,w,w),COATS[2],0.72,b)
				_box(q-Y*w*0.42,Vector3(0.116,w*0.29,w),GLASS,0.74,b)
			_point(p-x*0.244+z*0.187,0.045,GOLD)
			for s: float in [-1.0,1.0]:
				_beam(p+x*0.4,p+x*0.59+Y*(0.085+s*0.143),0.071,JADE,0.77)
				for j in 6:
					var f := j/5.0
					_point(p-x*0.157+Y*(0.243+sin(f*2.02)*0.263)+x*s*f*f*0.18,0.05,GOLD)
		6: # the Mother
			for s: float in [-1.0,1.0]:
				var side := x*cos(0.66*sin(t*5.3))*s+z*sin(0.66*sin(t*5.3))
				for j in range(-2,4):
					var row := p+Y*j*0.084
					_beam(row,row+side*(0.42-0.05*absi(j)+0.036*j),0.084,VIOLET,0.91)
				_point(p+side*0.189+Y*0.104+z*0.061,0.117,GOLD)
				_beam(p+Y*0.14,p+Y*0.31+x*s*0.17,0.026,PAPER,1.0)
			_beam(p-Y*0.25,p+Y*0.182,0.097,GOLD)
		7: # red heart and two false reflections
			for s: float in [-1.0,1.0]:
				_beam(p+x*s*0.104+Y*0.087,p-Y*0.15,0.166,AMBER,1.21)
				_box(p+x*s*(0.42+0.054*sin(t*2.4)),Vector3(0.153,0.39,0.053),GLASS,0.7,b*Basis(Z,s*0.28))
		8: # organ pipes
			for j in range(-3,4):
				var h := 0.605-0.09*absi(j)+0.045*sin(4.0*t+j)
				var q := p+x*j*0.117-Y*0.252
				_beam(q,q+Y*h,0.105,GOLD if j%2==0 else BRASS)
				_point(q+Y*h,0.078,GLASS)
			_box(p-Y*0.24,Vector3(0.92,0.122,0.31),COATS[0],0.58,b)
		9: # folded crane, wearing a miniature Rector's seal
			var neck := p-x*0.263+Y*0.302
			_beam(p,neck,0.072,PAPER,1.24)
			_beam(neck,neck-x*0.224-Y*0.084,0.046,GOLD)
			_beam(p,p+x*0.335+Y*0.19,0.128,PAPER,1.14)
			for s: float in [-1.0,1.0]:
				var rise := 0.23+sin(t*5.28)*0.215
				for i in 5:
					var start := p+x*i*0.041
					_beam(start,start+z*s*(0.51-i*0.048)+Y*(rise+i*0.025)-x*i*0.065,0.064,PAPER,1.11)
			_point(p+z*0.148-Y*0.06,0.138,GOLD)
	# The same constellation grows brighter as each correct note lands.
	for j in 11:
		var a := j*TAU/11+t*0.58
		var q := p+x*cos(a)*0.75+Y*sin(a)*0.41
		_point(q,0.038+strength*0.026,GOLD if j%2==0 else GLASS,0.83+strength*0.36)


func _show(m, who: int, player: Vector3, t: float) -> void:
	if _room!=who:
		_build_stage(m)
	var level: float = float(m.progress)/m.score().size()
	var bow: bool = m.phase=="bow"
	var pulse: int = m.preview()
	var awake: bool = m.phase!="rest"
	for s: int in [-1,1]:
		var feet := X*s*2.52-Y*0.006
		var yaw := clampf(atan2(player.x-feet.x,maxf(player.z,0.12)),-1.2,1.2)
		var reaching := 0.54+sin(t*2.46+s)*0.26 if awake else 0.15
		if pulse==1 or (pulse==0 and s==-1) or (pulse==2 and s==1):
			reaching = 1.04
			yaw = -s*1.23
		_actor(feet,yaw,0 if s==-1 else 1,reaching,0.85 if bow else 0.0)
		_book(feet+Y*(0.99+0.043*sin(t+s))+Z*0.526,yaw)
	var center := Y*(2.765+sin(t*2.12)*0.051)
	_puppet(who,center,t,level,0.52 if who==9 else 0.0)
	for j in m.score().size():
		var bead := Vector3((j-(m.score().size()-1)*0.5)*0.198,2.285,0.24)
		var done: bool = j<m.progress or (m.phase=="show" and j*m.BEAT<=m.elapsed)
		_point(bead,0.113 if done else 0.076,GOLD if done else VIOLET,1.25 if done else 0.57)
	for i in 3:
		var dial: Vector3 = m.seat(i)-m.STAGE
		var focus := 0.0
		if m._choice.size()==3:
			focus = m._choice[i].focus_k
		var good: bool = pulse==i or bow
		var ink := AMBER if m.mistaken==i else (GOLD if good else GLASS)
		if good or focus>0.1 or m.mistaken==i:
			var wide := 0.645+0.044*focus
			for s in [-1,1]:
				for u in [-1,1]:
					var corner := dial+Vector3(s*wide,u*wide,0.14)
					_beam(corner,corner-X*0.24*s,0.052,ink,1.5)
					_beam(corner,corner-Y*0.24*u,0.052,ink,1.5)
		if good:
			var tip := dial-Y*0.774
			for s in [-1,1]:
				_beam(tip,tip+X*0.197*s-Y*0.151,0.060,PAPER,1.48)
		if m.mistaken==i:
			for s in [-1,1]:
				_beam(dial+Vector3(-0.155*s,-0.78,0),dial+Vector3(0.155*s,-1.08,0),0.072,AMBER,1.5)
	if m.progress>0 and m.elapsed<0.61 and m.mistaken<0 and not m.still:
		var start: Vector3 = m.seat(m.score()[m.progress-1])-m.STAGE
		for k in 7:
			var w := clampf((m.elapsed-k*0.024)/0.4,0.0,1.0)
			_point(start.lerp(center,w)+Z*(0.28+0.47*sin(w*PI)),0.107-k*0.012,JADE)
	if bow:
		for j in 37:
			var u := fposmod(t*0.476+j*0.385,1.0)
			var side := (-1.0 if j%2 else 1.0)
			var gift := X*side*(1.03+u*1.84)+Y*(1.64+sin(PI*u)*1.83)+Z*0.47
			_box(gift,Vector3(0.048,0.112,0.046),GOLD if j%3 else JADE,1.31,Basis(Z,t+j))
	else:
		for j in 8:
			var a := (j+0.5)*PI/4+t*0.51
			var pos: Vector3 = (m.STAR-m.STAGE)+Vector3(0.88*cos(a),0.161,0.88*sin(a))
			_point(pos,0.055,GOLD if awake else PAPER)


func _courier(who: int, visitor: Vector3, t: float) -> void:
	var reach := Vector2(visitor.x,visitor.z).length()
	var home := -1.4 if post!=1 else 1.4
	var look := atan2(visitor.x,visitor.z) if reach>0.39 else home
	var yaw := lerp_angle(look,home,smoothstep(3.62,7.87,reach))
	var turn := Basis(Y,yaw)
	var lift := 0.43+sin(t*2.07)*0.23 if reach<5.4 else 0.08
	_actor(Vector3.ZERO,yaw,(post+2)%3,lift,0.14)
	_book(turn.z*0.502+Y*(1.08+sin(t*1.78)*0.048),yaw)
	var p := turn.z*0.58+Y*(2.336+sin(t*1.84)*0.041)
	_puppet(who,p,t,lift,yaw)
	for i in 7:
		var f := fposmod(i/7.0+t*0.55,1.0)
		_point(p-Y*(1.09-f*0.77)+turn.x*(0.166*sin(f*TAU)),0.053,GOLD)


# When two sites are in range, paint only the near one at full speed.
func view(player: Vector3, eye: Vector3, axis: Vector3, m, who: int) -> bool:
	var local := player-position
	var planar := Vector2(local.x,local.z).length()
	visible = planar<29.0
	if not visible:
		hide_caption()
		return false
	var busy: bool = post<0 and m.phase!="rest"
	var close := planar<9.0 or busy
	var age: float = m.time
	if not close and age<_last+0.24 and _room==who:
		return false
	_last = age
	_batch = cast_frame
	written = 0
	var t := 0.0 if m.still else age
	var caption_y := HEIGHT if post<0 else 3.374
	var pin := Y*caption_y+Z*0.24
	var aligned := axis.dot(eye.direction_to(position+pin))>0.72
	var offer := aligned and (local.z>0.41 if post<0 else true)
	var speech := ""
	if post<0:
		_show(m,who,local,t)
		offer = offer and planar<9.0
		if offer:
			speech = Loc.t(m.NOTES[who])+"\n"+m.prompt()
	else:
		_courier(who,local,t)
		_room = who
		offer = offer and planar<4.42
		if offer:
			speech = Loc.t(m.NOTES[who])+"\n"+Loc.t(m.WELCOME)
	_letters(pin,offer,speech,6.13 if post<0 else 4.57)
	cast_frame.visible_instance_count = mini(written,cast_frame.instance_count)
	return close
