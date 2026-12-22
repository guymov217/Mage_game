extends Node3D
## Three apprentices ride illuminated folios just beyond the yard's west
## parapet. The moving pieces, baton and phoenix all share one more batch.
const UP := Vector3.UP
const Z := Vector3.BACK
const GOLD := Color("ffdd80")
const WICK := Color("fff8cb")
const COPPER := Color("c97939")
const INDIGO := Color("211933")
const JADE := Color("6be9db")
const ROBE := [Color("009492"),Color("ac3155"),Color("6843b3")]
const SKIN := [Color("a66246"),Color("f2bf8c"),Color("c48762")]
const HAIR := [Color("382238"),Color("c05525"),Color("ece0ba")]
const CAP := 186
const ORIGIN := Vector3(-28,0,14)
const BOUNDS := AABB(Vector3(-17,-1,-13),Vector3(34,12,30))
var readers: Array[MultiMeshInstance3D] = []
var batch: MultiMeshInstance3D
var note: Label3D
var _mesh: BoxMesh
var _writing: MultiMesh
var _count := 0
var _stamps := 0


func _begin(size: int) -> MultiMeshInstance3D:
	var shell := MultiMeshInstance3D.new()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(shell)
	_writing = MultiMesh.new()
	_writing.transform_format = MultiMesh.TRANSFORM_3D
	_writing.use_custom_data = true
	_writing.mesh = _mesh
	_writing.instance_count = size
	shell.multimesh = _writing
	_count = 0
	return shell


func _box(p: Vector3, size: Vector3, colour: Color, power := 0.2, turn := Basis.IDENTITY) -> void:
	if _count<_writing.instance_count:
		var tint := colour.srgb_to_linear()
		tint.a = power
		_writing.set_instance_transform(_count,Transform3D(turn.scaled_local(size),p))
		_writing.set_instance_custom_data(_count,tint)
	_count += 1


func _line(a: Vector3, b: Vector3, width: float, c: Color, brightness := 0.35) -> void:
	var axis := a.direction_to(b)
	var cross := axis.cross(Z if absf(axis.z)<0.95 else Vector3.RIGHT).normalized()
	_box((a+b)*0.5,Vector3(width,a.distance_to(b)+0.01,width),c,brightness,Basis(cross,axis,cross.cross(axis)))


func build(cube: BoxMesh, stamps: int) -> void:
	_mesh = cube
	_stamps = stamps
	for j in 3:
		var reader := _begin(138)
		_book(j)
		_pupil(j)
		reader.multimesh.visible_instance_count = mini(_count,reader.multimesh.instance_count)
		reader.multimesh.custom_aabb = AABB(Vector3(-1.8,-1,-1),Vector3(3.6,4,2))
		reader.transform = _seat(j,0,0,true)
		readers.append(reader)
	batch = _begin(CAP)
	batch.position = ORIGIN
	batch.multimesh.custom_aabb = BOUNDS
	batch.multimesh.visible_instance_count = 0
	if DisplayServer.get_name()=="headless":
		return
	note = Label3D.new()
	note.visible = false
	note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	note.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	note.modulate = Color("fff5cd")
	note.outline_modulate = Color("1c1022")
	note.outline_size = 14
	note.shaded = false
	add_child(note)


func _book(j: int) -> void:
	var colour: Color = ROBE[j]
	# Gilded fore-edges, bands on the spine and eight journal bookmarks.
	_box(Vector3(0,-0.135,0),Vector3(0.23,0.25,1.65),INDIGO)
	for leaf: float in [-1.0,1.0]:
		var page := Basis(Z,0.135*leaf)
		var center := page.x*leaf*0.71
		_box(center-page.y*0.16,Vector3(1.43,0.085,1.64),colour.darkened(0.40),0.29,page)
		_box(center-page.y*0.11,Vector3(1.43,0.037,1.64),GOLD,0.98,page)
		_box(center,Vector3(1.36,0.20,1.54),WICK,0.56,page)
		for line in 4:
			_box(center+page.y*0.106+page.z*(0.4-line*0.25),Vector3(0.91,0.014,0.046),COPPER,0.17,page)
			var earned := _stamps & (1<<(line+(4 if leaf>0 else 0)))
			var lip := center+page.x*leaf*(0.21*line-0.23)+Z*0.794
			_box(lip,Vector3(0.117,0.27,0.065),colour if earned else INDIGO,0.56,page)
			if earned:
				_box(lip+Z*0.041,Vector3(0.087,0.087,0.026),GOLD,2.1,page*Basis(Z,PI*0.25))
		for side: float in [-1.0,1.0]:
			_box(center+page.x*leaf*0.64+Z*0.738*side,Vector3(0.16,0.29,0.16),GOLD,0.7,page)
		var point := center+page.x*leaf*0.62
		_line(point,point-UP*0.51,0.029,COPPER)
		_box(point-UP*0.57,Vector3.ONE*0.147,JADE,1.85,Basis(Z,PI*0.25))
	for k in 5:
		_box(Vector3(0,-0.14,0.75-0.375*k),Vector3(0.26,0.29,0.068),GOLD,0.86)


func _pupil(j: int) -> void:
	var robe: Color = ROBE[j]
	var skin: Color = SKIN[j]
	var hair: Color = HAIR[j]
	for step in 6:
		var w := 0.8-0.073*step
		_box(UP*(0.31+step*0.19),Vector3(w,0.225,0.76*w),robe.lightened(0.045*step),0.41)
		_box(Vector3(0,0.31+step*0.19,0.38*w),Vector3(0.085,0.205,0.042),GOLD,0.75)
	_box(UP*0.22,Vector3(0.83,0.073,0.63),COPPER,0.86)
	_box(UP*0.98,Vector3(0.57,0.096,0.45),INDIGO)
	_box(UP*1.32,Vector3(0.54,0.25,0.47),robe,0.54)
	_box(UP*1.48,Vector3(0.56,0.15,0.54),GOLD,0.58)
	_box(UP*1.76,Vector3(0.48,0.44,0.47),skin,0.52)
	_box(Vector3(0,1.74,-0.14),Vector3(0.58,0.54,0.31),hair,0.38)
	_box(Vector3(0,1.65,0.24),Vector3(0.125,0.051,0.034),INDIGO)
	for s: float in [-1.0,1.0]:
		_box(Vector3(0.108*s,1.78,0.249),Vector3(0.068,0.076,0.035),INDIGO)
		_box(Vector3(0.25*s,1.8,0.081),Vector3(0.078,0.28+0.11*j,0.205),hair,0.43)
		if j==2:
			_box(Vector3(s*0.113,1.78,0.246),Vector3(0.20,0.15,0.02),GOLD,0.36)
		var hand := Vector3(0.53*s,1.37+0.19*s,0.25)
		_line(Vector3(0.204*s,1.32,0),hand,0.211,robe,0.42)
		_box(hand+Z*0.04,Vector3.ONE*0.177,skin,0.5)
		if s<0:
			_line(hand,hand+Vector3(-0.21,0.31,0.39),0.049,INDIGO)
			_box(hand+Vector3(-0.21,0.31,0.39),Vector3.ONE*0.083,WICK,2.1)
	_box(UP*1.98,Vector3(1.03,0.09,0.94),robe.darkened(0.33),0.39)
	for level in 6:
		var w := 0.7-0.109*level
		_box(Vector3(-0.014*level*level,2.085+0.125*level,0),Vector3(w,0.14,w),GOLD if level==0 else robe,0.49)
	_box(Vector3(-0.43,2.77,0),Vector3.ONE*0.11,GOLD,1.82,Basis(Z,PI*0.25))


static func _seat(i: int, t: float, cheer: float, still: bool) -> Transform3D:
	var bob := 0.0 if still else 0.099*sin(t*1.55+i*2.0)
	var base := Vector3(-40.64,2.38+bob+0.55*cheer,9.2+4.32*i)
	var turn := Basis(UP,1.53+0.21*i)*Basis(Z,bob*0.36+0.11*cheer)
	return Transform3D(turn,base)


func _flag(xf: Transform3D, colour: Color, lit: bool, angle: float) -> void:
	var h := xf*Vector3(0.53,1.56,0.29)-ORIGIN
	var b := xf.basis*Basis(Z,angle)
	var tip := h+b.y*1.32
	_line(h-b.y*0.16,tip,0.045,COPPER,0.78)
	_box(tip,Vector3.ONE*0.129,WICK if lit else GOLD,1.76 if lit else 0.75,b*Basis(Z,PI*0.25))
	for j in 5:
		_box(tip+b.x*(0.104+0.186*j)-b.y*0.38,Vector3(0.19,0.68-0.124*j,0.042),colour if lit else INDIGO,1.05 if lit else 0.21,b)
	_box(tip+b.x*0.26-b.y*0.38+b.z*0.03,Vector3(0.21,0.21,0.033),GOLD,2.1 if lit else 0.47,b*Basis(Z,PI*0.25))


func _caption(active: bool, won: bool, p: Vector3, eye: Vector3, sight: Vector3) -> void:
	if note==null:
		return
	note.position = p+UP*(5.96 if won else 3.70)
	var to := note.position-eye
	note.visible = active and to.length()>3.5 and to.normalized().dot(sight)>0.83
	if not note.visible:
		return
	var cue := Loc.t("Three lanterns lit!") if won else Loc.t("Hit the marked target with any glyph.")
	if note.text!=cue:
		note.text = cue
		note.font = HubFonts.face(true)
		note.font_size = HubFonts.size_for(52)
	var width := note.font.get_string_size(note.text,HORIZONTAL_ALIGNMENT_CENTER,-1,note.font_size).x
	note.pixel_size = minf(0.00055*to.length(),0.54*to.length()/maxf(width,1.0))


func paint(eye: Vector3, sight: Vector3, feet: Vector3, clock: float, still: bool, ink: Array[Color],
		show: bool, point: Vector3, wide: bool, hit: Vector3, elapsed: float, welcome: bool) -> void:
	_count = 0
	var t := 0.0 if still else clock
	var won := ink.size()==3
	for i in 3:
		var up := i<ink.size()
		var age := elapsed-0.12*i if won else elapsed
		var cheer := 0.0
		if up and not still and (won or i==ink.size()-1) and age>0.0:
			cheer = pow(sin(minf(1.0,age/0.77)*PI),2.0)
		var seat := _seat(i,t,cheer,still)
		readers[i].transform = seat
		var wave := -0.31 if up else -0.81
		if not still:
			wave += 0.38*sin(8.0*t+i)*cheer+0.055*sin(2*t+i)
		_flag(seat,ink[i] if up else INDIGO,up,wave)
	_caption(show and ((welcome and ink.is_empty()) or won),won,point,eye,sight)
	if show:
		var focus := point-ORIGIN
		var face := eye-point
		var frame := Basis(UP,atan2(face.x,face.z))
		if won:
			_phoenix(focus,frame,ink,2.3 if still else elapsed)
		else:
			_marker(focus,frame,t,ink,wide)
			_guide(feet-ORIGIN,focus,t)
			if not still and elapsed<1.32 and not ink.is_empty():
				_relay(hit-ORIGIN,focus+UP*2.68,elapsed,ink[-1])
	batch.multimesh.visible_instance_count = mini(_count,CAP)


func _marker(p: Vector3, b: Basis, t: float, ink: Array[Color], wide: bool) -> void:
	# A golden arrow points to the prop, with matching brackets at the
	# actual hittable height. Filled lanterns get an extra white flame.
	var lamp := p+UP*(2.78+0.045*sin(t*2.7))
	var diamond := b*Basis(Z,PI*0.25)
	_box(lamp+UP*0.31,Vector3(1.26,0.046,0.082),GOLD,1.38,b)
	for j in 3:
		var at := lamp+b.x*(j-1)*0.44
		var on := j<ink.size()
		_line(at,at+UP*0.31,0.035,COPPER)
		_box(at,Vector3(0.299,0.299,0.173),GOLD if on else COPPER,1.43 if on else 0.63,diamond)
		_box(at+b.z*0.094,Vector3(0.23,0.23,0.05),ink[j] if on else INDIGO,1.50 if on else 0.24,diamond)
		if on:
			_box(at+b.z*0.13,Vector3(0.068,0.13,0.039),WICK,2.71,b)
		_box(at+UP*0.21,Vector3(0.142,0.071,0.122),GOLD,0.95,b)
	for side: float in [-1.0,1.0]:
		var tip := lamp-UP*0.611
		_line(tip,tip+UP*0.244+b.x*side*0.257,0.091,GOLD,1.97)
		var rail := p+UP*1.10+b.x*side*(0.85 if wide else 0.53)
		for v: float in [1.0,-1.0]:
			var corner := rail+UP*(0.41*v)
			_line(corner,corner-b.x*(side*0.155),0.061,WICK,1.97)
			_line(corner,corner-UP*(0.21*v),0.061,GOLD,1.73)
		_box(rail,Vector3.ONE*0.104,GOLD,1.84,diamond)


func _guide(feet: Vector3, stop: Vector3, t: float) -> void:
	# Low chevrons remain readable when the player turns away or the next
	# lantern is across the field. No timed cursor and no screen-space HUD.
	feet.y = 0.043
	stop.y = feet.y
	var forward := feet.direction_to(stop)
	var side := forward.cross(UP)
	var span := feet.distance_to(stop)
	var n := clampi(floori((span-1.2)/1.15),0,7)
	for j in n:
		var end := feet+forward*(1.33+j*1.12)
		var k := 0.62+0.38*cos(4.1*t-j*1.22)
		for s: float in [-1.0,1.0]:
			_line(end,end-forward*0.19+side*(0.196*s),0.048,GOLD,0.82+k*0.96)


func _relay(start: Vector3, end: Vector3, elapsed: float, colour: Color) -> void:
	for j in 17:
		var u := (elapsed-0.019*j)/1.01
		if u<0.0 or u>1.0:
			continue
		var at := start.lerp(end,u)+UP*(u*(1.0-u)*7.7)
		var shape := Basis(UP,u*TAU)*Basis(Z,0.82)
		_box(at,Vector3.ONE*(0.17-0.007*j),WICK if j%3==0 else colour,2.18,shape)


# Each wing and the train remember the actual colour of one of the three
# shots. Layered fan folds hinge around the breast instead of scaling a sprite.
func _phoenix(p: Vector3, b: Basis, ink: Array[Color], age: float) -> void:
	var rise := smoothstep(0.0,0.62,age)
	var phase := sin(5.62*age)
	var heart := p+UP*(1.95+rise*0.94+phase*0.115)
	var feather := b*Basis(Z,PI*0.25)
	_box(heart,Vector3(0.49,0.49,0.39),COPPER,0.82,feather)
	_box(heart+b.z*0.11,Vector3(0.38,0.38,0.35),ink[2],1.21,feather)
	_box(heart+b.z*0.286,Vector3(0.13,0.13,0.077),WICK,2.24,feather)
	_box(heart+b.z*0.188+UP*0.266,Vector3(0.35,0.32,0.31),GOLD,1.24,b)
	_box(heart+b.z*0.386+UP*0.207,Vector3(0.149,0.13,0.138),COPPER,0.69,feather)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var colour := ink[i].lerp(WICK,0.17)
		var fan := b*Basis(Z,side*(0.46+0.39*phase-1.31*(1.0-rise)))
		var arm := heart+fan.x*(0.619*side)+fan.y*0.099
		_line(heart,arm,0.17,GOLD,1.42)
		for j in 8:
			var vane := fan*Basis(Z,side*(0.47-0.169*j))
			var length := 0.973-0.056*j
			var at := arm-vane.y*(0.041*j)-fan.x*(0.025*j*side)
			var end := at+vane.x*(side*length)
			_box((at+end)*0.5,Vector3(length,0.173,0.069),colour.darkened(j*0.063),1.16,vane)
			_box(end,Vector3(0.148,0.126,0.072),WICK if j%2==0 else GOLD,1.74,vane)
		for j in 3:
			var fold := fan*Basis(Z,-side*0.44)
			var center := arm-fan.x*((0.20*j+0.057)*side)-fan.y*0.14+fan.z*0.065
			_box(center,Vector3(0.51,0.120,0.091),colour.lightened(j*0.19),0.93,fold)
		_box(heart+b*Vector3(0.102*side,0.283,0.35),Vector3(0.058,0.076,0.029),INDIGO,0.18,b)
		_line(heart+b*Vector3(0.086*side,0.37,0.20),heart+b*Vector3(0.23*side,0.53,0.16),0.066,GOLD,1.86)
	for j in 5:
		var tail := b*Basis(Z,(j-2)*0.26+0.082*sin(age*4.1-j))
		var down := 0.81-0.10*absf(j-2)
		var root := heart-b.z*0.16
		_box(root-tail.y*down*0.5,Vector3(0.126,down,0.084),ink[2].lightened(0.078*j),1.16,tail)
		_box(root-tail.y*down,Vector3.ONE*0.108,GOLD,1.67,tail*Basis(Z,PI*0.25))
	for j in 27:
		var u := fposmod(age*0.65+j*0.38197,1.0)
		var offset := Vector3(1.75*cos(2.4*j),2.3*u-1.18,0.73*sin(2.4*j))
		var span := 0.024+0.055*sin(PI*u)
		_box(heart+b*offset*rise,Vector3(span,span*1.79,span),ink[j%3] if j%2==0 else GOLD,1.91,b*Basis(Z,age*3.2+j))
