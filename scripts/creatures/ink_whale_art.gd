extends RefCounted
## Watercolour ink against brass and stone. One instanced mesh for all
## mouths, calligraphy, threats and the moving wake. No lamps or timers.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const RAIN_RADIUS := 2.5
const DARK := Color("101330")
const BLUE := Color("393669")
const VIOLET := Color("9978de")
const GOLD := Color("ffd47b")
const SAND := Color("ffad45")
const SILK := Color("fff2c6")
const ICE := Color("85dafa")
const LEAF := Color("56bd83")
const RED := Color("ff654c")
const WALL := Vector3(0.2,2.0,7.91)
const PAINT := """
shader_type spatial;
render_mode specular_disabled;
varying vec4 dye;
void vertex(){ dye=INSTANCE_CUSTOM; }
void fragment(){
	vec2 border=min(UV,1.-UV);
	float edge=smoothstep(.01,.068,min(border.x,border.y));
	ALBEDO = dye.rgb*(.71+.29*edge);
	ROUGHNESS = .42;
	EMISSION = dye.rgb*dye.a;
}
"""


static func enter(a: Creature) -> void:
	if a.director.yard.headless:
		return
	for id in ["whale","fin_near","fin_far","dorsal","drips","splash"]:
		var mesh: MeshInstance3D = a.visual.get_node(id)
		mesh.set_instance_shader_parameter("potion",Vector4(0.012,0.009,0.048,1.0))
	var node := MultiMeshInstance3D.new()
	node.name = "FirstLetter"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = PAINT
	var shape := BoxMesh.new()
	shape.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = shape
	mm.instance_count = 1300
	mm.visible_instance_count = 0
	node.multimesh = mm
	a.director.add_child(node)
	node.global_transform = Transform3D.IDENTITY
	a.memory.calligraphy = node


static func draw(a: Creature, aim: Vector3) -> void:
	var m := a.memory
	m.next_draw = a.age + 1.0/30.0
	if a.age - float(m.last_wake) > 0.064:
		m.last_wake = a.age
		m.trail.push_front(a.pos().slide(U)+U*0.068)
		if m.trail.size()>25:
			m.trail.pop_back()
	var out := cells(a,aim)
	var mm: MultiMesh = m.calligraphy.multimesh
	var count := mini(out.size(),mm.instance_count)
	for i in count:
		mm.set_instance_transform(i,out[i][0])
		mm.set_instance_custom_data(i,out[i][1])
	mm.visible_instance_count = count


static func _box(out: Array, at: Vector3, size: Vector3, c: Color, energy := 0.24, basis := Basis.IDENTITY) -> void:
	var tint := c.srgb_to_linear()
	tint.a = energy
	out.append([Transform3D(basis.scaled_local(size),at),tint])


static func _bar(out: Array, p: Vector3, q: Vector3, w: float, c: Color, energy := 1.14) -> void:
	var axis := p.direction_to(q)
	if axis.is_zero_approx():
		return
	var side := axis.cross(Vector3.FORWARD if absf(axis.z)<0.95 else U).normalized()
	_box(out,(p+q)*0.5,Vector3(w,p.distance_to(q)+0.24*w,w),c,energy,Basis(side,axis,side.cross(axis)))


static func _rad(t: float) -> Vector3:
	return X*cos(t)+Z*sin(t)


static func cells(a: Creature, aim: Vector3) -> Array:
	var m := a.memory
	var out := []
	for area: Area3D in m.all_pools:
		_mouth(out,a,area)
	if not m.sand.is_empty():
		_hourglasses(out,a)
	if m.mode!="breach":
		for i: int in m.trail.size():
			var p: Vector3 = m.trail[i]
			var radius := 0.38-i*0.012
			_box(out,p,Vector3(radius,0.05,radius),BLUE)
			for s: float in [-1.0,1.0]:
				var q := p+X*s*(i*0.042+0.24)+U*0.06
				_box(out,q,Vector3.ONE*radius*0.29,GOLD if i%7==0 else VIOLET,0.73)
		if m.mode=="swim":
			# The dorsal cuts across the tiles above the actual rigid body.
			var p := a.pos().slide(U)+U*0.04
			for i in 9:
				var h := (9-i)*0.039
				_box(out,p+X*i*0.081+U*h*0.49,Vector3(0.11,h,0.13),DARK)
				_box(out,p+X*i*0.081+U*h,Vector3(0.094,0.043,0.083),GOLD,1.0)
	if m.mode in ["surface","breach","dive"]:
		_letter(out,a,aim)
	_threats(out,a)
	return out


## Two little brass clocks planted at the near corners of the pool.
## They stay fixed when the caster sidesteps. The sand drains with the
## real rise and exposure, leaving the centre clear for an aimed shot.
static func _hourglasses(out: Array, a: Creature) -> void:
	var m := a.memory
	var eye: Vector3 = m.sand.eye
	var across := eye.cross(U)
	var progress := 0.0
	if m.mode=="surface":
		progress = 0.5*clampf((a.age-m.since)/maxf(0.1,m.rise_at-m.since),0.0,1.0)
	elif m.mode=="breach":
		progress = 0.5+0.5*clampf((a.age-m.since)/maxf(0.1,m.up_until-m.since),0.0,1.0)
	for side: float in [-1.0,1.0]:
		var p: Vector3 = m.current.global_position+(eye*0.61+across*side)*float(m.radius)+U*0.80
		for sign_y: float in [-1.0,1.0]:
			var lip := p+U*sign_y*0.52
			_bar(out,lip-across*0.36,lip+across*0.36,0.12,DARK,0.24)
			_bar(out,lip-across*0.37+eye*0.05,lip+across*0.37+eye*0.05,0.081,SAND)
			for edge: float in [-1.0,1.0]:
				_bar(out,p,lip+across*edge*0.31,0.055,SILK)
			var fill := 1.0-progress if sign_y>0 else progress
			for i in 5:
				var k := 0.09+i*0.18
				if fill<k:
					break
				var level := k if sign_y>0 else 1.0-k
				var mid := p+U*sign_y*level*0.47
				_bar(out,mid-across*level*0.22,mid+across*level*0.22,0.079,SAND,1.31)
		for i in 3:
			var fall := fposmod(i/3.0+(a.age-float(m.sand.at))*1.64,1.0)
			_box(out,p+eye*0.05-U*fall*(1.0-progress)*0.41,Vector3.ONE*0.045,SILK,1.47)


static func _mouth(out: Array, a: Creature, area: Area3D) -> void:
	var m := a.memory
	var state: Dictionary = m.mouths[area]
	var seal: String = state.seal
	var p := area.global_position
	var r := float(m.radius)
	var t := a.age
	var swell := 0.0
	if area == m.current and m.mode=="surface":
		swell = clampf((t-m.since)/maxf(0.1,m.rise_at-m.since),0.0,1.0)
		if not m.breach_offset.is_zero_approx():
			_bank_tell(out,p,m.breach_offset,swell)
	var alarm: bool = m.counter==area and m.move in ["ram","plug"]
	var shake := 1.0-a.telegraph/maxf(0.01,float(m.wind)) if alarm else 0.0
	# Irregular scalloped edge, alternating fresh ink and tiny gilt flecks.
	for i in 32:
		var theta := TAU*i/32.0
		var ray := _rad(theta)
		var q := p+ray*(r+sin(i*2.437)*0.077)
		var rotation := Basis(U,-theta)
		_box(out,q,Vector3(0.25,0.086,0.282),DARK,0.47,rotation)
		if i%2==0:
			var tone := RED if alarm else GOLD
			var tick := 0.24 if i%8==0 else 0.11
			_box(out,q+ray*0.092+U*0.06,Vector3(tick,0.052,0.068),tone,1.25,rotation)
		var drop := q+ray*(0.19+sin(i*4.4)*0.13)
		_box(out,drop,Vector3(0.11,0.046,0.084),BLUE,0.25,rotation)
		if seal=="" and (swell>0.0 or i%3==0):
			var u := fposmod(t*0.79+i*0.151,1.0)
			var height := (0.13+swell*1.23)*4.0*u*(1.0-u)
			var glint := i%4==0
			_box(out,q-ray*0.24+U*height,Vector3.ONE*(0.064+swell*0.062),GOLD if glint else VIOLET,1.37 if glint else 0.58)
		if swell>0:
			_box(out,p+ray*2.2,Vector3(0.089,0.047,0.26),GOLD if i%4==0 else RED,1.43,rotation)
	for i in range(-9,10):
		var x := i*r/9.5
		var z := sqrt(r*r-x*x)
		var h := 0.045+swell*0.27*z/r+sin(3*t+i*0.61)*0.019
		if seal!="":
			h = 0.10+shake*0.12
		var tone := BLUE if i%4==0 else DARK
		if seal=="ice":
			tone = Color("88c3e4") if i%4==0 else Color("6293b3")
		elif seal=="fire":
			tone = Color("39212e")
		var q := p+X*x+U*h
		_box(out,q,Vector3(0.146,0.07,z*2.0),tone)
		if seal=="":
			var phase := t*1.5+i*0.77
			_box(out,q+Z*z*sin(phase)*0.79+U*0.04,Vector3(0.087,0.048,0.27),VIOLET if i%4 else GOLD,0.77)
	if seal=="ice":
		for i in 6:
			var ray := _rad(i*PI/3.0)
			var start := p+U*(0.165+shake*0.12)
			_bar(out,start,start+ray*1.04,0.068,ICE,1.24)
			for s: float in [-1.0,1.0]:
				_bar(out,start+ray*0.48,start+ray*0.74+ray.cross(U)*s*0.28,0.072,SILK)
		for i in int(state.rams)+(1 if alarm else 0):
			var ray := _rad(2.10*i+0.35)
			var begin := p+U*(0.22+shake*0.12)
			var bend := begin+ray*0.68+ray.cross(U)*0.23
			_bar(out,begin,bend,0.081,DARK,0.12)
			_bar(out,bend,begin+ray*1.24,0.088,DARK,0.12)
	elif seal in ["earth","alchemy"]:
		for i in 9:
			var q := p+_rad(i*TAU/9.0)*0.74+U*(0.27+shake*0.33+sin(i*1.14+t*18)*shake*0.061)
			_box(out,q,Vector3(0.85,0.43,0.56),Color("a77659"),0.27,Basis(U,-TAU*i/9.0))
		_box(out,p+U*(0.37+shake*0.36),Vector3(0.98,0.55,0.98),Color("b98f66"),0.3,Basis(U,0.41))
	elif seal in ["life","necromancy"]:
		for i in 11:
			var phase := i*2.4
			var q := p+_rad(phase)*sqrt(i*0.11)+U*(0.20+0.06*cos(phase+t))
			var hue := LEAF if seal=="life" else VIOLET
			_box(out,q,Vector3(0.55,0.095,0.41),hue,0.56,Basis(U,-phase))
			for s: float in [-1.0,1.0]:
				_box(out,q+U*0.123+X*s*0.062,Vector3(0.11,0.2,0.09),SILK,1.13,Basis(Z,s*0.41))
	elif seal=="fire" or state.heat>0.0:
		var amount := 1.0 if seal=="fire" else float(state.heat)*0.5
		for i in ceili(12.0*amount):
			var ray := _rad(i*TAU/12.0)
			_bar(out,p+ray*0.30+U*0.23,p+ray*1.29+U*0.23,0.064,RED,1.69)


## A solid, gilded fin on the rising side from the first warning frame.
## The tip leans further out as the pool swells. Keep the red danger
## ring centred on the actual mouth, independent of the whale's bank.
static func _bank_tell(out: Array, mouth: Vector3, bank: Vector3, swell: float) -> void:
	var forward := bank.normalized()
	var across := forward.cross(U)
	var foot := mouth+bank*0.46+U*0.30
	var tip := foot+forward*(0.38+swell*0.41)+U*(0.99+swell*0.85)
	for side: float in [-1.0,1.0]:
		var heel := foot+across*side*0.29
		_bar(out,heel,tip,0.19,BLUE,0.73)
		_bar(out,heel+across*side*0.12,tip+across*side*0.08,0.078,GOLD,1.73)
		_bar(out,tip,tip+across*side*0.31-U*0.32,0.094,SILK,1.59)
		for i in 4:
			var p := foot+across*side*(0.40+i*0.14)-forward*i*0.17
			var high := p+U*(0.78+swell*0.49-i*0.17)+forward*0.29
			_bar(out,p,high,0.13,VIOLET,0.61)
			_box(out,high,Vector3.ONE*0.132,GOLD,1.26)
	_box(out,tip,Vector3.ONE*0.19,SILK,1.87,Basis(across,PI*0.25))


static func _letter(out: Array, a: Creature, _aim: Vector3) -> void:
	var m := a.memory
	var model: Node3D = a.visual.get_node("whale")
	var rest: Vector3 = a.visual._pivot("whale")
	var cheek: Transform3D = a.visual.bones.frame_at(Vector3(0.83,1.60,0.02))
	var active: bool = m.mode=="breach" and (m.exhausted or (not m.scored and m.pools.size()==1))
	var halo := SILK if active else GOLD
	var glow := 1.88 if active else 0.64
	# The letter faces outward on both cheeks. Attach to the swimming
	# mesh itself so the mark also rolls with the foam and tail.
	for s: float in [-1.0,1.0]:
		var base := Vector3(0.83,1.60,s*1.08)
		var ink := [Vector2(-0.5,-0.32),Vector2(0,0.57),Vector2(0.5,-0.32),
			Vector2(0.03,-0.07),Vector2(-0.5,-0.32),Vector2(0,-0.65),Vector2(0.5,-0.32)]
		for i in 6:
			var p: Vector3 = base+Vector3(ink[i].x,ink[i].y,0)
			var q: Vector3 = base+Vector3(ink[i+1].x,ink[i+1].y,0)
			_bar(out,model.to_global(cheek*p-rest),model.to_global(cheek*q-rest),0.078,halo,glow)
		if active:
			for i in 12:
				var rad := a.age*1.38+TAU*i/12
				var point := base+Vector3(cos(rad),sin(rad),0)*0.86
				_box(out,model.to_global(cheek*point-rest),Vector3.ONE*0.089,GOLD,1.54)


static func _threats(out: Array, a: Creature) -> void:
	var m := a.memory
	var t := a.age
	var origin: Vector3 = m.current.global_position
	if m.move=="flop":
		origin += m.breach_offset
		var line: Vector3 = m.flop_dir
		for i in 17:
			var c := origin+line*(0.5+i*0.375)+U*0.085
			for side: float in [-1.0,1.0]:
				var edge := c+line.cross(U)*side
				_bar(out,edge,edge+line*0.23,0.085,RED)
				if i%4==2:
					_bar(out,c+line*0.17,edge-line*0.09,0.069,GOLD)
	if m.move=="rain" or t<m.rain_until:
		var p: Vector3 = m.rain_at+U*0.10
		var wind: Vector3 = m.wind_delta
		var lean := wind.limit_length(1.0)*(1.0-smoothstep(0.0,0.72,t-float(m.wind_at)))
		var gilt: bool = m.move=="rain"
		for i in 56:
			var ray := _rad(2.407*i)
			var y := fposmod(i*0.57-t*5.4,4.0)
			var foot := p+ray*sqrt(i*0.11)
			# Gilt warning drops become ink. Their shadows and the broken
			# strokes at the edge always mark the actual landing area.
			var size := Vector3(0.14,0.048,0.16+0.17*(1.0-y/4.0))
			_box(out,foot,size,DARK if gilt else VIOLET,0.48,Basis(U,2.407*i))
			if i%4==0:
				_bar(out,p+ray*(RAIN_RADIUS-0.38),p+ray*RAIN_RADIUS,0.084,RED,1.37)
			var h := foot+U*y-lean*y*0.20
			_bar(out,h,h+U*0.22-lean*0.22,0.082,GOLD if gilt else (VIOLET if i%3 else DARK),1.32 if gilt else 0.78)
	if m.move=="undertow" or t<m.pull_until:
		var eye: Vector3 = m.flow_at if t<m.pull_until else origin
		for i in 72:
			var k := fposmod(i/24.0-t*0.75,1.0)
			var q := eye+_rad(k*PI+(i/24)*TAU/3.0)*(0.55+k*2.45)+U*0.23
			_box(out,q,Vector3.ONE*0.118,RED if i%6==0 else VIOLET,1.22)
	if m.move=="tail":
		for sign_x: float in [-1.0,1.0]:
			for i in 12:
				var q := WALL+X*i*0.158*sign_x+U*(i*0.12+0.21*sin(t*8.0))-Z*(0.71-i*0.04)
				var extent := U*(0.21+0.36*sin(i*0.28))
				_bar(out,q-extent,q+extent,0.19,DARK)
				_box(out,q+extent,Vector3.ONE*0.18,RED)
	if m.move in ["spout","brood"]:
		var mouth := a.pos()+U*1.88
		for i in 20:
			var u := fposmod(i*0.17+t*1.4,1.0)
			var pos := mouth+_rad(i*0.53)*u*0.89+U*(u*1.8)
			_box(out,pos,Vector3.ONE*0.14,VIOLET if i%3 else GOLD)
		if m.move=="spout":
			for i in 23:
				_box(out,mouth.lerp(m.target,i/24.0),Vector3.ONE*0.071,RED,1.43)
