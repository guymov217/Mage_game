extends Node3D
## Evening face of the Great Hall. All six batches are decorative relief.
## The masonry underneath still owns collisions, breakage and repair.
const DIAL := Vector3(0.0, 11.16, -23.67)
const INK := Color("14182f")
const SHALE := Color("263050")
const SLATE := Color("3b5177")
const EDGE := Color("7a8bae")
const STONE := Color("938a9a")
const BRONZE := Color("956045")
const GOLD := Color("f9b85b")
const CANDLE := Color("ffae56")
const IVORY := Color("fff3bb")
const ICE := Color("83e4ff")
const ENAMEL := Color("246096")
const GLAZE := """
shader_type spatial;
render_mode specular_disabled;
varying vec4 paint;
varying vec3 local;
void vertex(){
	paint = INSTANCE_CUSTOM;
	if (paint.a < 0.) {
		float u = -paint.a;
		float wave = u*5.0-TIME*2.1+MODEL_MATRIX[3].x*0.17;
		VERTEX.y += u*.104*sin(wave)/length(MODEL_MATRIX[1].xyz);
		VERTEX.z += u*.172*cos(wave)/length(MODEL_MATRIX[2].xyz);
		paint.a = .85;
	}
	local = VERTEX * vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
}
void fragment(){
	float grain = fract(sin(dot(floor(local*11.),vec3(32.71,54.18,21.16)))*3541.42);
	vec2 border = min(UV,1.-UV);
	float bevel = smoothstep(0.,.056,min(border.x,border.y));
	vec3 shade = paint.rgb*(.88+.18*grain)*(.78+.22*bevel);
	ALBEDO = shade;
	ROUGHNESS = .82;
	EMISSION = shade*paint.a;
}
"""
var _items := []
var _cube: BoxMesh
var _sun: Node3D
var _moon: Node3D
var _supports := []


func build(hub: Node3D) -> void:
	var shader := Shader.new()
	shader.code = GLAZE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_cube = BoxMesh.new()
	_cube.material = mat
	for side: float in [-1.0,1.0]:
		# The two piers already end in a square capital 9 m above the court.
		_turret(side*7.5, 9.0, -19.0, 1.03)
		var tower := _batch("WatchWest" if side < 0.0 else "WatchEast")
		_anchor(hub,tower,"hub_pier_top",Vector3(side*7.5,5.0,-19.0))
	for side: float in [-1.0,1.0]:
		_wing(side)
	_portal()
	_dial()
	var front := _batch("AstronomicalClock")
	_anchor(hub,front,"hub_portal",Vector3(0.0,0.96,-25.0))
	_attic()
	_anchor(hub,_batch("Ridge"),"hub_gable_l",Vector3(0.0,14.96,-25.0))
	_hand(true)
	_sun = _batch("Sun",front)
	_sun.position = DIAL
	_sun.rotation.z = 1.14
	_hand(false)
	_moon = _batch("Moon",front)
	_moon.position = DIAL
	_moon.rotation.z = 2.78


func _anchor(hub: Node3D, relief: Node3D, model: String, point: Vector3) -> void:
	var repair: HubRepair = hub.get("repair")
	if repair == null:
		return
	for r: HubRepair.Rec in repair.recs:
		if r.model == model and r.xform.origin.distance_to(point) < 0.2:
			_supports.append([relief,r])
			break


func _process(dt: float) -> void:
	if _sun == null:
		return
	for pair: Array in _supports:
		var rec: HubRepair.Rec = pair[1]
		pair[0].visible = is_instance_valid(rec.b) and not rec.b.broken
	_sun.rotate_z(-dt*0.24)
	_moon.rotate_z(-dt*0.02)


func _batch(label: String, parent: Node3D = null) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = _cube
	m.instance_count = _items.size()
	for i in _items.size():
		m.set_instance_transform(i,_items[i][0])
		m.set_instance_custom_data(i,_items[i][1])
	_items.clear()
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = m
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root: Node3D = self if parent == null else parent
	root.add_child(node)
	return node


func _box(p: Vector3, size: Vector3, color: Color, energy := 0.14, roll := 0.0) -> void:
	var paint := color.srgb_to_linear()
	paint.a = energy
	_items.append([Transform3D(Basis(Vector3.BACK,roll).scaled_local(size),p),paint])


func _line(p: Vector3, q: Vector3, w: float, color: Color, energy := 0.14) -> void:
	_box((p+q)*0.5,Vector3(p.distance_to(q)+w*0.18,w,w),color,energy,atan2(q.y-p.y,q.x-p.x))


func _ray(angle: float) -> Vector3:
	return Vector3(cos(angle),sin(angle),0.0)


func _circle(center: Vector3, r: float, w: float, color: Color, energy: float, n: int) -> void:
	for i in n:
		_line(center+_ray(TAU*i/n)*r,center+_ray(TAU*(i+1)/n)*r,w,color,energy)


# Keep the stone frame of the original roof visible above the face.
# The attic sits on the existing gable and disappears if that bay breaks.
func _attic() -> void:
	var peak := Vector3(0,23.57,-24.22)
	for side: float in [-1.0,1.0]:
		var toe := Vector3(side*14.93,14.99,-24.22)
		var middle := Vector3(0,-0.29,0.09)
		_line(peak,toe,0.51,SHALE,0.29)
		_line(peak+middle,toe+middle,0.19,EDGE,0.33)
		_line(peak+middle*1.68,toe+middle*1.68,0.094,BRONZE,0.54)
		for i in 16:
			var p := peak.lerp(toe,(i+0.5)/16.0)
			_box(p+Vector3(0,0.25,0.08),Vector3(0.33,0.34,0.44),SLATE,0.28)
			_box(p+Vector3(0,-0.76,0.17),Vector3(0.15,0.15,0.08),GOLD,0.61,PI/4)
		# Recessed, graduated lights only in the loft, well above the door.
		for i in 3:
			var h := 2.47-i*0.56
			var p := Vector3(side*(5.41+1.15*i),15.42,-24.30)
			_box(p+Vector3.UP*h*0.5,Vector3(0.78,h,0.43),INK,0.19)
			for j in 2:
				_box(p+Vector3(0.26*j-0.13,h*0.51,0.23),Vector3(0.18,h-0.22,0.091),ENAMEL,0.71)
			_box(p+Vector3(0,h*0.61,0.28),Vector3(0.54,0.085,0.08),INK)
			_box(p+Vector3(0,h,0.12),Vector3(0.55,0.55,0.14),INK,0.22,PI/4)
			_box(p+Vector3(0,h,0.24),Vector3(0.22,0.22,0.09),ICE,0.89,PI/4)
			_box(p+Vector3(0,-0.08,0.07),Vector3(1.0,0.16,0.59),EDGE,0.29)
		var x := 13.45*side
		# Cantilevered eyries on the outside edge; no geometry in the hall.
		var pier := Vector3(x,13.10,-24.03)
		_box(pier,Vector3(1.29,3.46,0.98),SHALE,0.24)
		_box(pier+Vector3(0,-1.72,0),Vector3(1.45,0.28,1.03),SLATE,0.25)
		for i in 2:
			_box(pier+Vector3(i-0.5,0,0.53),Vector3(0.15,3.55,0.16),EDGE,0.23)
		_turret(x,14.9,-24.0,1.08,0.94)
		_pennant(Vector3(x,19.5,-24.0))
	# Narrow fleche over the ridge, visible when the player looks up.
	_turret(0,23.01,-23.95,0.96,1.02)
	_pennant(Vector3(0,27.12,-23.95))


func _pennant(p: Vector3) -> void:
	_box(p+Vector3.UP*0.50,Vector3(0.079,1.07,0.079),BRONZE,0.55)
	_box(p+Vector3.UP*1.05,Vector3.ONE*0.176,GOLD,1.45,PI/4)
	# A row of voxel strips. The shader only bends these pieces.
	for i in 15:
		var u := (i+0.5)/15.0
		var h := 0.71*(1.0-u)+0.09
		var q := p+Vector3(0.11+0.178*i,0.53,0.0)
		_box(q,Vector3(0.181,h,0.083),GOLD if i < 2 or i > 12 else Color("df6233"),-u)


func _turret(x: float, h: float, z: float, k: float, light := 1.85) -> void:
	var p := Vector3(x,h,z)
	_box(p+Vector3.UP*k*0.55,Vector3(1.48,1.14,1.48)*k,SHALE)
	var courses := [-0.17,0.0,1.16,1.29]
	for i in courses.size():
		var deep := 1.88 if i % 2 == 0 else 1.66
		_box(p+Vector3.UP*k*float(courses[i]),
			Vector3(deep,0.16,deep)*k,EDGE if i % 2 == 0 else STONE,0.23)
	for col in range(-1,2):
		var q := p+Vector3(col*0.39,0.54,0.76)*k
		_box(q,Vector3(0.31,0.94,0.12)*k,INK)
		_box(q+Vector3.BACK*0.07*k,Vector3(0.2,0.63,0.10)*k,IVORY if col == 0 else CANDLE,light)
		_box(q+Vector3(0,0.32,0.07)*k,Vector3(0.14,0.14,0.08)*k,CANDLE,light*0.90,PI/4)
		_box(q+Vector3(0,0.04,0.135)*k,Vector3(0.22,0.06,0.05)*k,BRONZE)
	for i in 15:
		var taper := 1.0-i/15.0
		var w := 0.11+2.04*pow(taper,1.7)
		var q := p+Vector3.UP*(1.42+0.16*i)*k
		_box(q,Vector3(w,0.17,w)*k,SLATE if i % 3 == 0 else SHALE,0.25)
		for side: float in [-1.0,1.0]:
			_box(q+Vector3(side*w,0,w)*k*0.48,Vector3(0.09,0.17,0.09)*k,EDGE,0.35)
	_box(p+Vector3.UP*3.99*k,Vector3(0.071,0.81,0.071)*k,GOLD,0.82)
	_box(p+Vector3.UP*4.29*k,Vector3(0.21,0.21,0.21)*k,IVORY,2.3,PI/4)


func _wing(side: float) -> void:
	var x := side*3.62
	_turret(x,10.28,-23.95,0.92)
	# Dark-slate hood with two narrow courses of metal and a carved ridge.
	var peak := Vector3(0.0,17.75,-23.81)
	var end := Vector3(3.65*side,12.65,-23.81)
	_line(peak,end,0.57,SHALE,0.2)
	_line(peak+Vector3.BACK*0.28,end+Vector3.BACK*0.28,0.16,EDGE,0.37)
	_line(peak+Vector3(0,-0.38,0.30),end+Vector3(0,-0.38,0.30),0.073,GOLD,0.65)
	for i in 8:
		var bud := peak.lerp(end,(i+0.5)/8.0)
		_box(bud+Vector3.UP*0.48,Vector3(0.27,0.27,0.25),STONE,0.25,PI/4)
	# A double lancet in each bay, over the existing banner.
	for col in 2:
		var bx := side*(4.92+col*0.82)
		var y := 7.36
		var p := Vector3(bx,y,-24.09)
		_box(p,Vector3(0.77,3.34,0.45),INK)
		for row in 12:
			var w := 0.54 if row < 9 else 0.13*(12-row)
			_box(p+Vector3(0,-1.40+0.26*row,0.24),Vector3(w,0.264,0.08),
				CANDLE if row % 3 != 0 else IVORY,1.18 if col == 0 else 0.77)
		_box(p+Vector3(0,-0.24,0.30),Vector3(0.065,2.83,0.06),BRONZE)
		for i in 3:
			_box(p+Vector3(0,-0.76+0.78*i,0.31),Vector3(0.60,0.072,0.07),INK)
		for s: float in [-1.0,1.0]:
			var knee := p+Vector3(s*0.35,0.84,0.31)
			_line(knee,p+Vector3(0,1.74,0.31),0.105,STONE,0.32)
			_line(knee,knee-Vector3.UP*2.44,0.105,STONE,0.32)
	# A trefoil and its sill catch the light between the buttresses.
	var sill := Vector3(side*5.33,5.72,-23.85)
	_box(sill,Vector3(1.88,0.21,0.62),STONE,0.27)
	_box(sill+Vector3(0,-0.10,0.33),Vector3(1.78,0.063,0.063),GOLD,0.64)
	var clover := sill+Vector3(0,3.98,0)
	for i in 3:
		var q := clover+_ray(PI*0.5+TAU*i/3.0)*0.283
		_circle(q,0.23,0.09,BRONZE,0.58,8)
		_box(q,Vector3.ONE*0.22,ICE,1.75,PI/4)
	for s: float in [-1.0,1.0]:
		var tip := clover+Vector3.UP*2.47
		var tail := clover+Vector3(s*1.04,-0.24,0)
		_line(tip,tail,0.26,SLATE,0.27)
		_line(tip+Vector3.BACK*0.14,tail+Vector3.BACK*0.14,0.072,GOLD,0.60)


# A pair of bronze bands follows the original round archivolt. The thin
# line of inlaid glass ends above the height of the notice on the jamb.
func _portal() -> void:
	var p := Vector3(0,4.96,-24.07)
	for i in 24:
		var a := PI*i/24.0
		var b := PI*(i+1)/24.0
		_line(p+_ray(a)*2.71,p+_ray(b)*2.71,0.28,STONE if i % 2 == 0 else EDGE,0.19)
		_line(p+_ray(a)*2.48,p+_ray(b)*2.48,0.109,BRONZE,0.42)
		_line(p+_ray(a)*2.27,p+_ray(b)*2.27,0.065,GOLD,0.88)
		var q := p+_ray((a+b)*0.5)*2.72+Vector3.BACK*0.16
		_box(q,Vector3(0.11,0.11,0.085),GOLD,0.69,(a+b)*0.5+PI/4)
	for side: float in [-1.0,1.0]:
		_box(p+Vector3(2.27*side,-0.88,0),Vector3(0.065,1.76,0.065),GOLD,0.88)
		_box(p+Vector3(2.54*side,-0.08,0),Vector3(0.88,0.19,0.58),STONE,0.19)
		_box(p+Vector3(2.54*side,-0.25,0),Vector3(0.78,0.115,0.48),BRONZE,0.48)
		# Slender fluting picks out the carved buttresses at the sides.
		var shaft := Vector3(3.61*side,7.05,-23.90)
		for col in range(-1,2):
			_box(shaft+Vector3(0.34*col,0,0),Vector3(0.235,5.73,0.33),EDGE,0.20)
		for h: float in [-2.89,2.89]:
			_box(shaft+Vector3.UP*h,Vector3(1.34,0.23,0.66),STONE,0.19)
			_box(shaft+Vector3(0,h+0.09,0.34),Vector3(1.31,0.084,0.07),GOLD,0.64)
		var gem := shaft+Vector3(0,0,0.21)
		_box(gem,Vector3(0.59,0.59,0.17),BRONZE,0.69,PI/4)
		_box(gem+Vector3.BACK*0.12,Vector3(0.37,0.37,0.1),ICE,1.8,PI/4)
	# Three small gilded lozenges echo the dark windows in the old stone.
	for i in range(-1,2):
		var x := i*1.38
		_box(Vector3(x,8.11-absf(x)*0.125,-24.12),Vector3(0.34,0.28,0.12),GOLD,0.92,PI/4)
	var apex := Vector3(0,15.52,-23.74)
	_box(apex,Vector3(0.85,0.85,0.19),SLATE,0.26,PI/4)
	_box(apex+Vector3.BACK*0.13,Vector3(0.51,0.51,0.16),GOLD,0.7,PI/4)
	_box(apex+Vector3.BACK*0.24,Vector3(0.31,0.31,0.11),ICE,2.0,PI/4)
	for sign_x: float in [-1.0,1.0]:
		_line(apex+Vector3(0.51*sign_x,0,0),apex+Vector3(0.86*sign_x,0,0),0.07,GOLD,0.8)
		_line(apex+Vector3(0,0.56*sign_x,0),apex+Vector3(0,1.14*sign_x,0),0.07,GOLD,0.8)


# Stepped glass drum, two heavy stone mouldings, brass minute marks and
# a twelve-petal rose with alternating blue and violet pieces of enamel.
func _dial() -> void:
	for i in range(-18,19):
		var h := i*0.15
		var w := 2.0*sqrt(2.91*2.91-h*h)
		_box(DIAL+Vector3(0,h,-0.27),Vector3(w,0.15,0.56),INK,0.31)
	_circle(DIAL,2.88,0.36,STONE,0.22,40)
	_circle(DIAL+Vector3.BACK*0.13,2.97,0.103,BRONZE,0.48,40)
	_circle(DIAL+Vector3.BACK*0.17,2.74,0.09,GOLD,1.04,40)
	_circle(DIAL+Vector3.BACK*0.11,2.10,0.088,GOLD,0.88,36)
	_circle(DIAL+Vector3.BACK*0.13,1.95,0.065,ICE,0.74,36)
	for i in 60:
		var a := TAU*i/60.0
		var axis := _ray(a)
		var jewel := DIAL+axis*2.42+Vector3.BACK*0.14
		if i % 5 != 0:
			_box(jewel+axis*0.11,Vector3(0.154,0.066,0.074),GOLD,1.08,a)
			continue
		_box(jewel,Vector3(0.331,0.331,0.085),GOLD,1.17,a+PI/4)
		_box(jewel+Vector3.BACK*0.059,Vector3(0.157,0.157,0.056),IVORY,2.25,a+PI/4)
		var rim := DIAL+axis*2.88+Vector3.BACK*0.25
		_box(rim,Vector3(0.44,0.27,0.24),BRONZE,0.66,a)
		_box(rim+Vector3.BACK*0.16,Vector3.ONE*0.14,ICE,1.64,a+PI/4)
		var p := DIAL+axis*1.33+Vector3.BACK*0.08
		var v := _ray(a+PI*0.5)
		var glass := ENAMEL if i % 10 == 0 else Color("675791")
		_box(p,Vector3(0.85,0.48,0.108),glass,0.88,a)
		_box(p+axis*0.04+Vector3.BACK*0.06,Vector3(0.36,0.14,0.063),ICE,1.20,a)
		for side: float in [-1.0,1.0]:
			var cusp := p+v*side*0.329+Vector3.BACK*0.105
			_line(cusp,p+axis*0.62+Vector3.BACK*0.105,0.073,GOLD,0.81)
			_line(cusp,p-axis*0.83+Vector3.BACK*0.105,0.073,GOLD,0.81)
	# Compass star at the pivot.
	for i in 8:
		var angle := i*PI/4.0
		var r := 0.85 if i%2 == 0 else 0.58
		_box(DIAL+_ray(angle)*r*0.5+Vector3.BACK*0.26,Vector3(r,0.137,0.104),ICE,1.4,angle)
	_circle(DIAL+Vector3.BACK*0.30,0.48,0.085,IVORY,1.73,16)


func _hand(sun: bool) -> void:
	# Different axle heights let the moon pass over the sun. Both reliefs
	# turn as one piece with their pointer. No instance uploads in flight.
	var h := 0.51 if sun else 0.78
	var r := 2.03 if sun else 1.34
	var hue := GOLD if sun else ICE
	_box(Vector3((r-0.49)*0.5,0,h),Vector3(r+0.49,0.173,0.10),INK,0.23)
	_box(Vector3((r-0.49)*0.5,0,h+0.078),Vector3(r+0.49,0.088,0.08),IVORY,1.98)
	_box(Vector3(-0.49,0,h+0.08),Vector3.ONE*0.19,hue,1.53,PI/4)
	var p := Vector3(r,0,h+0.08)
	if sun:
		for i in 8:
			_box(p+_ray(i*PI/4.0)*0.34,Vector3(0.17,0.094,0.086),CANDLE,2.56,i*PI/4.0)
		_box(p,Vector3(0.39,0.39,0.109),GOLD,2.22,PI/4)
		_box(p+Vector3.BACK*0.079,Vector3(0.24,0.24,0.11),IVORY,2.85)
	else:
		for i in 9:
			var a := (i-4)*0.48
			var w := 0.194 - absf(i-4.0)*0.026
			_box(p+_ray(a)*0.27,Vector3(w,0.152,0.119),ICE,2.38,a)
		_box(Vector3(0,0,1.0),Vector3(0.37,0.37,0.17),BRONZE,0.66,PI/4)
		_box(Vector3(0,0,1.12),Vector3(0.235,0.235,0.134),IVORY,2.7,PI/4)
