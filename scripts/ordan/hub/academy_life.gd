extends Node3D
## Evening classes. All moving objects are scenery on the hub's visual pass.
## The fleet does not add fighters, consume match RNG or join spell targeting.
const A := Vector3.UP
const BRASS := Color("cd8946")
const GOLD := Color("ffe593")
const BLUE := Color("77efff")
const ROBES := ["478ab5", "aa363c", "754baf", "0e867e", "ba6731", "aa4779"]
const SKIN := ["e59d72", "a86347", "f2bc86", "804630"]
const PALE := Color("fffae7")
const GLOW := """
shader_type spatial;
render_mode specular_disabled;
varying vec4 paint;
varying vec3 local;
instance uniform float step_phase;
void vertex() {
	paint = INSTANCE_CUSTOM;
	local = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	if (paint.a > 8.0) {
		float s = sign(paint.a - 10.0);
		VERTEX.z += step_phase * s * 0.78;
		VERTEX.y += max(0., step_phase * s) * 0.45;
		paint.a = 0.07;
	}
}
void fragment() {
	vec3 cell = floor(local*22.0);
	float grain = fract(sin(dot(cell,vec3(21.52,16.42,37.216)))*837.132);
	vec2 side = min(UV,1.-UV);
	float edge = smoothstep(.0,.046,min(side.x,side.y));
	ALBEDO = paint.rgb * (.78+.26*grain) * (.76+.24*edge);
	ROUGHNESS = 0.86;
	EMISSION = paint.rgb * paint.a * (.66 + grain*.25);
}
"""
var _cube: BoxMesh
var _items := []
var _people := []
var _books := []
var _rings: Array[Node3D] = []
var _sky := []
var _class_feet: Array[Vector3] = []
var _time := 0.0
var _seed := RandomNumberGenerator.new()
var count := 0


func _box(p: Vector3, size: Vector3, c: Color, energy := 0.14, rot := Basis.IDENTITY) -> void:
	var tint := c.srgb_to_linear()
	tint.a = energy
	_items.append([Transform3D(rot.scaled_local(size), p), tint])


func _bar(p: Vector3, q: Vector3, w: float, c: Color, energy := 0.12) -> void:
	var up := p.direction_to(q)
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.95 else Vector3.RIGHT).normalized()
	_box((p+q)*0.5, Vector3(w, p.distance_to(q) + w*0.18, w), c, energy, Basis(x,up,x.cross(up)))


func _batch(id: String, place := Vector3.ZERO, moving := false) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.name = id
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = _cube
	m.instance_count = _items.size()
	for i in _items.size():
		m.set_instance_transform(i, _items[i][0])
		m.set_instance_custom_data(i, _items[i][1])
	count += _items.size()
	n.multimesh = m
	n.position = place
	n.visibility_range_end = 37.0 if moving else 114.0
	add_child(n)
	_items.clear()
	return n


func _ready() -> void:
	_seed.seed = 32185
	var sh := Shader.new()
	sh.code = GLOW
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_cube = BoxMesh.new()
	_cube.material = mat
	_court()
	_gardens()
	_hall()
	_students()


func _swag(a: Vector3, b: Vector3, drop: float, flags: bool) -> void:
	var prev := a
	for i in 23:
		var k := (i+1)/23.0
		var p := a.lerp(b,k) - A*(drop*4.0*k*(1.0-k))
		_bar(prev,p,0.033,BRASS)
		prev=p
		if i%2:
			var c := Color(ROBES[(i/2)%6])
			if flags and i%4 == 1:
				var yaw := Basis(A,atan2(a.z-b.z,b.x-a.x))
				for j in 4:
					_box(p-A*(0.14+j*0.2), Vector3(0.68-0.13*j,0.215,0.04), c,0.40,yaw)
				_box(p-A*0.25,Vector3(0.18,0.18,0.062), GOLD,1.5,yaw*Basis(Vector3.BACK,PI/4.0))
			else:
				_lantern(p-A*0.32,0.68 if flags else 1.0, BLUE if i%6==1 else GOLD)


func _lantern(p: Vector3, k: float, c: Color) -> void:
	_box(p,Vector3(0.22,0.40,0.22)*k,c,3.2,Basis(A,0.65))
	for i in [-1,1]:
		_box(p+A*(0.23*k*i),Vector3(0.32,0.065,0.32)*k,BRASS,0.4,Basis(A,0.65))
	_box(p-A*(0.35*k),Vector3(0.06,0.22,0.06)*k,c,1.2)


func _garden(p: Vector3, k: float, id: int) -> void:
	var leaves := Color(["257467","357d54","2b727e","804757"][id%4])
	var c := Color(["ffb762","ff7395","7fe2ff","f69aff"][id%4])
	for j in 13:
		var a := j * 2.4
		var q := p+Vector3(cos(a),0,sin(a))*k*sqrt(j/13.0)*0.73
		var h := _seed.randf_range(0.2,0.57)*minf(k,1.5)
		_box(q+A*h*0.46,Vector3(0.38*k,h,0.39*k),leaves.lightened(0.075*(j%3)),0.20,Basis(A,a))
		_box(q+A*h,Vector3(0.10,0.14,0.11),c,1.8)


func _tree(p: Vector3, h: float, i: int) -> void:
	var c := Color(["144843","203a62","812e3b","28625b","614078"][i%5])
	var w := h*0.025
	_bar(p,p+A*h*0.67,w*1.75,Color("533444"))
	for j in 8:
		var a := j*2.40
		var q := p+Vector3(cos(a)*(1.0-j*0.1)*0.23,0.48+j*0.063,sin(a)*(1.0-j*0.1)*0.23)*h
		_bar(p+A*h*(0.22+j*0.05),q,w,Color("603a33"))
		var k := h*(0.29-0.065*(j%3))
		_box(q,Vector3(k,k*0.78,k),c.lightened(0.045*(j%4)),0.11,Basis(A,a))
		_box(q+A*k*0.43,Vector3(k*0.62,k*0.3,k*0.62),c.lightened(0.06),0.15,Basis(A,a))
		if j%3 == 0:
			_lantern(q-A*(0.6*k),0.72,GOLD if i%2==0 else BLUE)


func _court() -> void:
	for y in [5.4,15.8]:
		_swag(HubKit.at(-12.2,y,6.0),HubKit.at(12.2,y,6.0),2.1,true)
	for side in [-1,1]:
		for y in [0.8,5.3,11.8,16.8]:
			_garden(HubKit.at(side*10.35,y),1.45,int(y)+side+1)
		for y in [4.9,16.7]:
			_tree(HubKit.at(side*9.0,y),5.4,int(y)+side)
		_swag(HubKit.at(side*7.4,19,5.5),HubKit.at(side*2.5,25,6),1.65,false)
		for y in [4.6,11.0,16.0]:
			HubKit.lamp(self,HubKit.at(side*5.9,y,2.6),Color("ffd388") if y!=11 else Color("99ddff"),2.6,6.4)
	# Lanterns follow the unobstructed route to the wand-house door.
	_swag(HubKit.at(7.5,-2,4.5),HubKit.at(16.5,-4.54,4.15),0.95,false)
	for x in [12.0,19.8,23.6,28.0]:
		_garden(HubKit.at(x,-3.92),0.76,int(x))
	_batch("arrival_festival")


func _gardens() -> void:
	# Crowns against the horizon hide the old hard end of the ground plane.
	for side in [-1,1]:
		for i in 28:
			var p := HubKit.at((39 if side==1 else -51)+_seed.randf_range(-1.6,1.6),-34+4.5*i)
			_tree(p,_seed.randf_range(7.2,15.0),i)
		for i in 22:
			_tree(HubKit.at(-49+i*4.3,88 if side==1 else -38),_seed.randf_range(6.0,14.0),i)
		_batch("moonwood")
		for y in [26,38,48,57,63]:
			var p := HubKit.at(side*16.7,y)
			_tree(p,_seed.randf_range(4.6,7.2),y)
			_garden(p,1.45,y)
			HubKit.lamp(self,p+A*2.3,Color("ffc370"),2.4,6.2)
		for y in [30,35,57,62,79]:
			_tree(HubKit.at(side*30,y),5.8,y)
		for i in 7:
			_garden(HubKit.at(side*(4+i*1.55),60.2),1.3,i)
		_swag(HubKit.at(side*15,45,6),HubKit.at(side*27,46,5),1.25,true)
		_swag(HubKit.at(side*11,58,6),HubKit.at(side*21,66,6),1.7,true)
		_swag(HubKit.at(side*21,70,6),HubKit.at(side*4.0,76,5),1.55,false)
		for i in 9:
			var p := HubKit.at(side*(4+i*2),68+sin(i)*1.7)
			_garden(p,1.15,i)
			if i%3 == 0:
				_tree(p,5.1+i*0.31,i)
		_batch("tower_gardens")
	for i in 12:
		var p := HubKit.at(-38+i*5.8,-32.0)
		_tree(p,6.5,i)
		_garden(p,1.2,i)
	for p in [Vector2(-43,19),Vector2(-44,1),Vector2(29,23),Vector2(20,22),Vector2(9,-12),Vector2(-10,-15),Vector2(-6,-22),Vector2(6,-24),Vector2(14,-24),Vector2(28,-22)]:
		_tree(HubKit.at(p.x,p.y),6.6,int(absf(p.x)))
		_garden(HubKit.at(p.x,p.y),1.7,1)
	_batch("south_orchard")


func _hall() -> void:
	var center := HubKit.at(0,33.5,3.59)
	for side in [-1,1]:
		for y in [30,39,47,54]:
			var p := HubKit.at(12.6*side,y,0.96)
			_garden(p,1.18,y)
			_lantern(p+A*2.7,1.25,GOLD)
			HubKit.lamp(self,p+A*2.4,Color("ffd392"),2.6,6.6)
		_swag(HubKit.at(10*side,25,7),HubKit.at(10*side,57,7),2.3,false)
		_swag(HubKit.at(-13.8,39+side*8,7.4),HubKit.at(13.8,39+side*8,7.4),2.8,true)
		for i in 24:
			_lantern(HubKit.at(side*(2.5+i%5*1.7),27+i*1.19,5.4+sin(i*2.3)*1.6),0.76,GOLD)
	_batch("hall_of_candles")
	HubKit.lamp(self,center,Color("6adeff"),4.4,7.6)
	for j in 4:
		var r := 0.62+j*0.34
		for i in 48:
			var p := Vector3.RIGHT.rotated(A,TAU*i/48.0)*r
			var q := p.rotated(A,TAU/48.0)
			_bar(p,q,0.034,BLUE if j%2 else GOLD,1.65)
			if i%(12+j*3) == 0:
				_box(p,Vector3.ONE*0.155,GOLD,2.7)
		if j == 0:
			for k in 4:
				_box(Vector3.ZERO,Vector3.ONE*0.60,BLUE,2.6,Basis(A,k*0.72)*Basis(Vector3.RIGHT,k*0.51))
		_rings.append(_batch("orrery",center,true))


func _scholar(from: Vector3, to: Vector3, id: int, angle := 0.0) -> void:
	var robe := Color(ROBES[id%6])
	var face := Color(SKIN[id%4])
	var hat := robe.darkened(0.34)
	var ink := Color("241931")
	var hair := Color(["583025","ecdbb7","371e23","c67638"][id%4])
	for i in 5:
		var w := 0.63-0.065*i
		_box(A*(0.23+0.18*i),Vector3(w,0.21,w*0.74),robe.lightened(0.04*i),0.30)
		_box(Vector3(0,0.23+0.18*i,w*0.37),Vector3(0.07,0.19,0.04),BRASS,0.65)
	_box(A*0.16,Vector3(0.65,0.063,0.49),BRASS,0.36)
	_box(A*0.82,Vector3(0.44,0.095,0.34),hat)
	_box(A*1.06,Vector3(0.49,0.28,0.36),robe,0.34)
	_box(A*1.23,Vector3(0.41,0.12,0.42),BRASS,0.45)
	_box(A*1.45,Vector3(0.37,0.37,0.36),face,0.37)
	_box(Vector3(0,1.45,-0.11),Vector3(0.45,0.52,0.23),hair)
	for s in [-1,1]:
		_box(Vector3(0.087*s,1.46,0.19),Vector3(0.052,0.059,0.035),ink)
		_box(Vector3(0.2*s,1.48,0.04),Vector3(0.065,0.26,0.19),hair)
		_bar(Vector3(0.23*s,1.14,0),Vector3(0.32*s,0.94,0.27),0.18,robe,0.28)
		_box(Vector3(0.30*s,0.96,0.32),Vector3.ONE*0.134,face,0.36)
		_box(Vector3(0.135*s,0.065,0.04),Vector3(0.15,0.13,0.24),ink,10.0+s)
	_box(A*1.62,Vector3(0.78,0.072,0.76),hat,0.4)
	for j in 5:
		var w := 0.55-0.1*j
		_box(Vector3(j*j*0.012,1.7+j*0.12,0),Vector3(w,0.14,w),BRASS if j==0 else robe,0.34)
	_box(Vector3(0.25,2.19,0),Vector3.ONE*0.07,GOLD,1.4)
	_box(Vector3(0,0.83,0.193),Vector3(0.10,0.083,0.045),GOLD,0.83)
	for j in 3:
		_box(Vector3(0,0.94+0.08*j,0.194),Vector3.ONE*0.037,GOLD,0.8)
	_bar(Vector3(-0.17,1.27,0.176),Vector3(0,1.12,0.216),0.052,hat)
	_bar(Vector3(0.17,1.27,0.176),Vector3(0,1.12,0.216),0.052,hat)
	_box(Vector3(0,1.44,0.195),Vector3(0.056,0.05,0.08),face.darkened(0.1),0.3)
	if id%3 == 1:
		for side in [-1,1]:
			_box(Vector3(0.087*side,1.46,0.185),Vector3(0.155,0.128,0.012),BRASS)
		_box(Vector3(0,1.47,0.19),Vector3(0.28,0.017,0.012),BRASS)
	var idx := _people.size()
	var student := _batch("student",from,true)
	student.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	student.rotation.y = angle
	student.scale *= 0.84+0.038*(idx%5)
	_people.append([student,from,to,angle])
	for s in [-1,1]:
		var rot := Basis(Vector3.BACK,0.32*s)
		_box(Vector3(s*0.147,0.038,0),Vector3(0.32,0.082,0.39),Color("813924"),0.12,rot)
		_box(Vector3(s*0.146,0.085,0),Vector3(0.31,0.039,0.36),GOLD,1.2,rot)
		for j in 3:
			_box(Vector3(s*0.146,0.109,0.08*(j-1)),Vector3(0.16,0.01,0.014),ink,0.1,rot)
	var book := _batch("floating_book", Vector3.ZERO,true)
	_books.append(book)


func _students() -> void:
	# Walk only on continuous paved lanes. Readers face their partners.
	for a in [
		[-2.5,3.1,-2.5,11.6],[2.4,15.5,2.4,3.6],[-8.3,9,-5.5,9],[7.6,5.6,7.6,14.4],
		[-6.6,28,-6.6,40],[6.4,39,6.4,27],[9,43,9,52],[-9,53,-9,44],
		[-23,33,-23,54],[23,34,23,54],[-9,64,9,64],[-14,73,14,73],
		[4,-4,12,-4],[-6,-3.6,-13,-3.6]]:
		var h := 0.96 if absf(a[0])<12 and a[1]>25 and a[1]<58 else 0.0
		_scholar(HubKit.at(a[0],a[1],h),HubKit.at(a[2],a[3],h),_people.size())
	for a in [[4.4,7],[-5.1,13.4],[5.8,16],[-8.5,4.4],[8.8,11],[-4,34],[5,37],[-8.1,42],[6,51],[23,41],[-24,44],[9.6,61],[-9,67],[18,-3.8],[-14.5,10.8],[-13,-10]]:
		var h := 0.96 if absf(a[0])<12 and a[1]>25 and a[1]<58 else 0.0
		var pos := HubKit.at(a[0],a[1],h)
		for s in [-1,1]:
			var point: Vector3 = pos+Vector3.RIGHT*0.89*s
			_scholar(point,point,_people.size(),-1.16*s)
		_class_feet.append(pos)
		for i in 12:
			var p := Vector3.RIGHT.rotated(A,i*TAU/12.0)*0.30
			_box(p,Vector3.ONE*0.049,BLUE if i%2 else GOLD,2.75)
		_box(Vector3.ZERO,Vector3.ONE*0.14,BLUE,3.0,Basis(Vector3.RIGHT,0.78))
		_sky.append(_batch("study_group",pos+A*1.58,true))


func _process(dt: float) -> void:
	_time+=dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for i in _rings.size():
		_rings[i].rotation = Vector3(i*0.82, _time*(0.25+i*0.18), 0.5*sin(_time+i))
	for i in _people.size():
		var row: Array = _people[i]
		var person: Node3D = row[0]
		var book: Node3D = _books[i]
		var p: Vector3 = row[1]
		var q: Vector3 = row[2]
		var dist := p.distance_to(q)
		var yaw: float = row[3]
		var beat := _time*1.72+i*4.25
		var footstep := 0.0
		if dist > 0.01:
			var t := fposmod(_time*1.25+i*3.31,2.0*(dist+1.3))
			var back := t >= dist+1.3
			if back:
				t -= dist+1.3
				var tmp := q
				q=p
				p=tmp
			var v := p.direction_to(q)
			yaw=atan2(v.x,v.z)+smoothstep(dist,dist+1.3,t)*PI
			p=p.lerp(q,minf(t/dist,1.0))
			if t<dist:
				footstep=sin(beat*2.9)
				p+=A*absf(footstep)*0.032
		var d := cam.global_position.distance_squared_to(p+A)
		person.visible=d>1.85 and d<1250
		book.visible=person.visible
		if not person.visible:
			continue
		person.set_instance_shader_parameter(&"step_phase",footstep)
		person.position=p
		person.rotation=Vector3(0.032*sin(beat),yaw+0.052*cos(beat),0.027*sin(beat*2.0))
		book.position=person.transform*Vector3(0.03*sin(beat),1.03+0.08*sin(beat),0.48)
		book.rotation=Vector3(-0.33+0.09*sin(beat),yaw,0.07*cos(beat))
	for i in _sky.size():
		_sky[i].rotation = Vector3(0.86+0.5*sin(_time+i),_time*1.8+i,0.62)
		_sky[i].position.y = _class_feet[i].y+1.5+0.25*cos(_time*2.2+i)
