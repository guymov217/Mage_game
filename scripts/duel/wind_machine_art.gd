extends MeshInstance3D
## The two workshop Bolts. One world-space drawing; no target queries,
## collision objects, particles, lights, timers or independent animation.
## Pose follows the paid projectile and the referee's phase clock.
const U := Vector3.UP
const X := Vector3.RIGHT
const STEEL := Color("859bb7")
const DEEP := Color("354660")
const BRASS := Color("b56328")
const GOLD := Color("ffb63b")
const LEMON := Color("ffed91")
const MILK := Color("fff0cf")
const RED := Color("eb233d")
const CHERRY := Color("ab1235")
const WINE := Color("63122f")
const PEACH := Color("ff8057")
const TEAL := Color("038da2")
const DEEP_TEAL := Color("164274")
const JADE := Color("16ebcc")
const MINT := Color("dcfff5")
const CUT := [Vector2(1,0.48),Vector2(0.58,1),Vector2(-0.58,1),Vector2(-1,0.48),
		Vector2(-1,-0.48),Vector2(-0.6,-1),Vector2(0.6,-1),Vector2(1,-0.48)]
var pen := ImmediateMesh.new()
# Local distances in metres, in RIGHT.rotated(UP, TAU * i / 24) order.
var limits := PackedFloat32Array()
var _glove := false
var _reduced := false
var _phase := ""
var _frame := -1
var _reach := -1.0
var _hit := false
var _contact := Vector3.ZERO
var _alpha := 1.0
var _x := Vector3.RIGHT
var _y := Vector3.UP
var _z := Vector3.FORWARD


func build(glove: bool, reduced: bool) -> void:
	_glove = glove
	_reduced = reduced
	_phase = ""
	_frame = -1
	_hit = false
	pen.clear_surfaces()
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	# Seal solid leather and metal before drawing the thin air ribbons.
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	mesh = pen


func pose(phase: String, at: Vector3, axis: Vector3, progress: float, reach: float, hit := false) -> void:
	var t := clampf(progress,0.0,1.0)
	var span := maxf(0.0,reach)
	transform = Transform3D(Basis.IDENTITY,at)
	var tick := floori(t * (22.0 if phase == "windup" else 14.0))
	if phase == _phase and tick == _frame and not (hit and not _hit) \
			and phase != "flight" and is_equal_approx(_reach,span):
		return
	_frame = tick
	_phase = phase
	_reach = span
	_alpha = 1.0 - smoothstep(0.48,1.0,t) if phase == "fade" else 1.0
	if not _glove and phase != "flight":
		# The vane stands upright, irrespective of the incoming angle.
		_x = X
		_y = Vector3.FORWARD
		_z = U
	else:
		_z = axis.normalized() if not axis.is_zero_approx() else Vector3.FORWARD
		_x = _z.cross(U if absf(_z.y) < 0.94 else X).normalized()
		_y = _x.cross(_z)
	if hit and not _hit and _glove and phase in ["strike","fade"]:
		_hit = true
		_contact = at + _z * span
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if phase == "flight":
		_flight(t)
	elif _glove:
		_punch(phase,t,span)
		if _hit:
			_stars(_contact - at,t if phase == "fade" else 0.0)
	else:
		_flower(phase,t,span)
	pen.surface_end()


func _tri(a: Vector3, b: Vector3, c: Vector3, dye: Color) -> void:
	pen.surface_set_color(Color(dye,_alpha*dye.a))
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color) -> void:
	_tri(a,b,c,dye)
	_tri(c,b,d,dye)


func _v(x: float, y: float, z: float) -> Vector3:
	return _x*x + _y*y + _z*z


func _rad(a: float) -> Vector3:
	return _x*cos(a) + _y*sin(a)


func _block(c: Vector3, x: Vector3, y: Vector3, z: Vector3, dye: Color) -> void:
	_quad(c-x-y-z,c+x-y-z,c-x+y-z,c+x+y-z,dye.darkened(0.21))
	_quad(c-x-y+z,c+x-y+z,c-x+y+z,c+x+y+z,dye)
	_quad(c-x+y-z,c+x+y-z,c-x+y+z,c+x+y+z,dye.lightened(0.17))
	_quad(c-x-y-z,c+x-y-z,c-x-y+z,c+x-y+z,dye.darkened(0.42))
	for s: float in [-1.0,1.0]:
		var p := c+x*s
		_quad(p-y-z,p-y+z,p+y-z,p+y+z,dye.darkened(0.12))


func _bar(a: Vector3, b: Vector3, r: float, dye: Color) -> void:
	var axis := a.direction_to(b)
	var x := axis.cross(U if absf(axis.y) < 0.94 else X).normalized()*r
	_block((a+b)*0.5,x,axis.cross(x),(b-a)*0.5,dye)


# Octagonal sections, shared by the leather, cuff and enamelled hubs.
func _cut(i: int, w: float, h: float) -> Vector3:
	var p: Vector2 = CUT[i%8]
	return _x*p.x*w + _y*p.y*h


func _casing(c: Vector3, w: float, h: float, length: float, dye: Color, taper := 1.0) -> void:
	var back := c-_z*length
	var face := c+_z*length
	var p := _cut(0,w,h)
	for i in 8:
		var q := _cut(i+1,w,h)
		var color := dye.lightened(0.21) if i==1 else dye.darkened(0.32 if i in [4,5,6] else 0.12)
		_quad(back+p,back+q,face+p*taper,face+q*taper,color)
		_tri(back,back+p,back+q,dye.darkened(0.28))
		_tri(face,face+p*taper,face+q*taper,dye)
		p = q


func _flight(t: float) -> void:
	var spin := 0.0 if _reduced else t*TAU*0.63
	if _glove:
		_fist(_z*0.045,0.54)
		_casing(-_z*0.25,0.14,0.14,0.08,STEEL,1.25)
	else:
		_casing(Vector3.ZERO,0.175,0.175,0.20,TEAL,0.78)
		_casing(_z*0.25,0.17,0.17,0.075,GOLD,0.21)
	for i in 4:
		var out := _rad(spin + i*TAU/4.0)
		var edge := out.cross(_z)
		var pin := -_z*0.29 + out*0.095
		var tip := pin + out*0.21 - _z*0.14
		var lip := pin + _z*0.25 + edge*0.073
		_tri(pin,lip,tip,BRASS if _glove else JADE)
		_tri(pin,tip,tip-edge*0.08,LEMON if _glove else MINT)
		var tail := tip - _z*(0.43 if i%2==1 else 0.66) - edge*0.16
		_tri(tip,tip-edge*0.075,tail,Color(MILK if _glove else MINT,0.74))

# A padded mitt with a bent thumb, folded palm, bunched knuckles and
# a contrasting taped cuff. Its centre rides the actual physical Bolt.
func _fist(c: Vector3, k: float) -> void:
	var x := _x*k
	var y := _y*k
	var z := _z*k
	_casing(c-z*0.355,0.278*k,0.245*k,0.139*k,MILK,1.06)
	_casing(c-z*0.483,0.292*k,0.257*k,0.045*k,GOLD)
	_casing(c-z*0.254,0.312*k,0.285*k,0.052*k,WINE)
	# Light on the knuckle ridge, shadow under the clenched fingers.
	for i in 8:
		var a := _cut(i,0.31*k,0.26*k)
		var b := _cut(i+1,0.31*k,0.26*k)
		var p := _cut(i,0.467*k,0.405*k)
		var q := _cut(i+1,0.467*k,0.405*k)
		var u := _cut(i,0.431*k,0.365*k)
		var v := _cut(i+1,0.431*k,0.365*k)
		var waist := c-z*0.26
		var arch := c-z*0.042+y*0.064
		var top := c+z*0.236+y*0.059
		var end := c+z*0.374+y*0.046
		var dye := RED if i < 3 else (WINE if i==5 else CHERRY)
		_quad(waist+a,waist+b,arch+p,arch+q,dye)
		_quad(arch+p,arch+q,top+u,top+v,PEACH if i==1 else dye.lightened(0.065))
		_quad(top+u,top+v,end+u*0.71,end+v*0.71,dye)
		_tri(end+u*0.71,end+v*0.71,end+z*0.043,RED if i<4 else CHERRY)
	# Folded thumb. Its lower silhouette clears the fist, and the
	# arched seam separates it from the palm even in a side view.
	var wrist := c-x*0.293-y*0.130-z*0.238
	var pad := c-x*0.462-y*0.235-z*0.091
	var joint := c-x*0.489-y*0.160+z*0.119
	var tip := c-x*0.428-y*0.103+z*0.246
	for i in 8:
		var a := _cut(i,0.193*k,0.189*k)
		var b := _cut(i+1,0.193*k,0.189*k)
		var dye := CHERRY if i<5 else WINE
		_quad(wrist+a*0.58,wrist+b*0.58,pad+a,pad+b,dye)
		_quad(pad+a,pad+b,joint+a,joint+b,PEACH if i==2 else (RED if i<4 else CHERRY))
		_quad(joint+a,joint+b,tip+a*0.62,tip+b*0.62,RED.lightened(0.14) if i<4 else CHERRY)
		_tri(tip+a*0.62,tip+b*0.62,tip+z*0.032,CHERRY)
	_bar(pad+y*0.191,joint+y*0.195,0.015*k,WINE)
	_bar(joint+y*0.195,tip+y*0.124,0.015*k,WINE)
	# The cloth badge lies along the slope of the padded knuckle.
	var patch := c+x*0.455+y*0.084+z*0.094
	var along := z-x*0.1295
	for i in 10:
		var a := PI*0.2*i
		var b := PI*0.2*(i+1)
		var p := (along*sin(a)+y*cos(a))*(0.131 if i%2==0 else 0.064)
		var q := (along*sin(b)+y*cos(b))*(0.064 if i%2==0 else 0.131)
		_tri(patch,patch+p,patch+q,WINE)
		var thread := patch+x*0.009
		_tri(thread+x*0.018,thread+p*0.84,thread+q*0.84,MILK if i%2==0 else LEMON)
	# White stitch on the knuckle ridge and brass wrist snaps.
	var glint := c+y*0.445+z*0.141
	_quad(glint-x*0.19,glint+x*0.092,glint-x*0.145+z*0.056,glint+x*0.08+z*0.056,MILK)
	for s: float in [-1.0,1.0]:
		_block(c+x*s*0.302-z*0.371,x*0.025,y*0.09,z*0.061,BRASS)
		_block(c+x*s*0.329-z*0.371,x*0.009,y*0.052,z*0.035,LEMON)
	# Divisions of the curled lower fingers.
	for i in 3:
		var groove := c+x*(i-1)*0.137-y*0.270+z*0.298
		_tri(groove-x*0.021,groove+x*0.021,groove-y*0.066-z*0.18,WINE)


func _mount(at: Vector3, load_k: float, roll: float) -> void:
	var sole := at - U*1.10
	_block(sole + U*0.105,_x*0.37,U*0.088,_z*0.284,DEEP)
	_block(sole + U*0.219,_x*0.39,U*0.042,_z*0.302,GOLD)
	_block(at - U*0.56,_x*0.128,U*0.348,_z*0.151,TEAL)
	for s: float in [-1.0,1.0]:
		var foot := sole + _x*s*0.334
		_bar(foot+U*0.138+_z*0.24,at+_x*s*0.129-U*0.162,0.057,STEEL)
		_block(foot+U*0.084,_x*0.106,U*0.078,_z*0.316,BRASS)
		var hinge := at + _x*s*0.282
		var pin := hinge + U*sin(roll)*0.254 + _z*cos(roll)*0.254
		_bar(hinge,pin,0.041,GOLD)
		_block(pin,_x*0.068,U*0.073,_z*0.073,RED)
	_casing(at,0.286,0.286,0.174,DEEP)
	_casing(at+_z*0.133,0.308,0.308,0.064,BRASS.lerp(LEMON,load_k))
	_casing(at-_z*0.169,0.20,0.20,0.044,STEEL)


# The spring is one continuous triangular-section wire, not stacked hoops.
# Its pitch follows the distance between the plunger and the moving cuff.
func _spring(a: Vector3, b: Vector3, load_k: float) -> void:
	const STEPS := 40
	var last0 := Vector3.ZERO
	var last1 := Vector3.ZERO
	var last2 := Vector3.ZERO
	var hot := GOLD.lerp(LEMON,load_k)
	for i in range(STEPS+1):
		var t := float(i)/STEPS
		var ray := _rad(t*TAU*4.0)
		var point := a.lerp(b,t)+ray*0.191
		var outer := point+ray*0.051
		var under := point-ray*0.031+_z*0.042
		var over := point-ray*0.031-_z*0.042
		if i>0:
			_quad(last0,last1,outer,under,hot if ray.y>0.1 else BRASS)
			_quad(last0,last2,outer,over,LEMON if ray.y>0.55 else GOLD)
			_quad(last1,last2,under,over,BRASS.darkened(0.23))
		last0 = outer
		last1 = under
		last2 = over


func _punch(phase: String, t: float, reach: float) -> void:
	var ready := phase == "windup"
	var leaving := phase == "fade"
	var tension := smoothstep(0.0,0.93,t) if ready else 1.0-t
	var pull := smoothstep(0.06,0.87,t) if leaving else 0.0
	var stretch := 0.46*(1.0-tension) if ready else reach*(1.0-pull)
	var socket := -_z*1.071
	var glove := _z*stretch
	var roll := 0.25 if _reduced else lerpf(-0.86,2.95,tension)
	_mount(socket,tension,roll)
	_spring(socket+_z*0.18,glove-_z*0.506,tension)
	_fist(glove,1.0)
	if leaving or (_reduced and not ready):
		return
	for i in 5:
		var ray := _rad(i*TAU/5.0 + 0.27)
		var wing := ray.cross(_z)*0.075
		if ready:
			# Keep the directional fins even when motion is reduced.
			var offset := 0.556 if _reduced else 0.653 - 0.097*tension
			var p := glove - _z*0.137 + ray*offset
			var tip := p+_z*0.331-ray*0.044
			_tri(p-wing,p+ray*0.052,tip,MINT)
			_tri(p+wing,p+ray*0.052,tip,JADE)
		elif stretch > 0.24:
			var p := glove+ray*0.48-_z*0.123
			var size := minf(stretch,0.81+0.27*(i%3))
			_tri(p-wing,p+wing,p-_z*size-ray*0.15,Color(MINT,0.74))


func _stars(origin: Vector3, t: float) -> void:
	var travel := 0.12 if _reduced else 1.0-pow(1.0-t,2.0)
	var vanish := 1.0 - smoothstep(0.32,0.98,t)
	for i in 5:
		var a := TAU*i/5.0 + 0.37
		var ray := _rad(a)
		var c := origin + ray*(0.56+0.42*travel) + U*(0.31*travel) + _z*0.16
		var span := (0.198 if i%2==0 else 0.144)*vanish
		var across := _x*cos(a*0.38) + _z*sin(a*0.38)
		var spin := a + travel*1.25
		var p := c + (across*cos(spin)+_y*sin(spin))*span
		for j in 10:
			var angle := spin + PI*(j+1)/5.0
			var q := c + (across*cos(angle)+_y*sin(angle))*span*(0.44 if j%2==0 else 1.0)
			_tri(c+_z*span*0.26,p,q,LEMON if j%2==0 else GOLD)
			p = q
		if not _reduced:
			var end := c + ray*0.27
			_tri(end,end+_z*0.12,origin+ray*0.23,Color(MINT,0.68*vanish))

# An iris of six folded blades. The moving leading edge folds up into
# a scoop, the brass tip turns down, and the back remains a dark teal.
func _petal(hub: Vector3, angle: float, open: float, odd: bool) -> void:
	var ray := _rad(angle)
	var cross := _rad(angle+PI*0.5)
	var throat := hub + ray*0.112
	var spread := lerpf(0.23,0.878,open)
	var rise := lerpf(0.57,0.13,open)
	var tip := hub + ray*spread + cross*0.088 + U*rise
	var fold := throat.lerp(tip,0.48)+cross*0.078+U*0.123
	var lip := throat.lerp(tip,0.73)+cross*(0.09+0.148*open)+U*(0.226*open)
	var heel := throat.lerp(tip,0.76)-cross*(0.13+0.158*open)-U*0.119
	var end := tip - cross*(0.09 + 0.08*open)-U*0.046
	var edge := tip.lerp(lip,0.24)+U*0.033
	_tri(throat,fold,lip,TEAL if odd else JADE)
	_tri(throat,heel,fold,DEEP_TEAL if odd else TEAL)
	_tri(fold,heel,end,TEAL if odd else JADE)
	_tri(fold,end,tip,JADE if odd else MINT)
	_tri(fold,tip,lip,JADE)
	_quad(throat,lip,throat-ray*0.014,lip+U*0.038,LEMON)
	_quad(lip,edge,lip+U*0.038,tip+U*0.046,GOLD)
	_quad(end,tip,end+ray*0.053,tip+ray*0.053,GOLD)
	_quad(end,heel,end-U*0.055,heel-U*0.038,DEEP_TEAL)
	_tri(throat,fold+U*0.009,fold+cross*0.03+U*0.011,MINT)


func _flower(phase: String, t: float, r: float) -> void:
	var ready := phase == "windup"
	var fade := phase == "fade"
	var open := smoothstep(0.0,0.48,t) if ready else (1.0-smoothstep(0.19,1.0,t) if fade else 1.0)
	var spin := 1.43*t*t if ready else (3.53+0.46*t if fade else 1.43+2.10*t)
	if _reduced:
		spin = 0.16
	var pitch := 0.56 + 0.131*open
	var hub := U*pitch
	# Three angled feet and a crown gear, touching the ground.
	for i in 3:
		var ray := _rad(TAU*i/3.0)
		var heel := ray*(0.33 + 0.21*open)+U*0.08
		_bar(U*0.42,heel,0.069,STEEL)
		_block(heel,ray*0.119,U*0.078,ray.cross(U)*0.087,BRASS)
	_casing(U*0.29,0.179,0.179,0.247,DEEP,0.84)
	_casing(U*0.469,0.208,0.208,0.061,GOLD)
	for i in 6:
		_petal(hub,spin+TAU*i/6.0,open,i%2==0)
	_casing(hub,0.236,0.236,0.146,BRASS,0.89)
	_casing(hub+U*0.166,0.201,0.201,0.058,LEMON,0.74)
	_casing(hub+U*0.238,0.121,0.121,0.071,JADE,0.23)
	if r <= 0.0:
		return
	var sweep := t*0.87 if ready else (1.54 if fade else 0.87+t*0.67)
	var fade_k := 1.0-smoothstep(0.0,0.76,t) if fade else 1.0
	if fade_k <= 0.0:
		return
	for i in 6:
		_intake(i,r,0.32 if _reduced else sweep,fade_k,not ready)


func _limit(a: float, r: float) -> float:
	if limits.size()!=24:
		return r
	var k := fposmod(a,TAU)*24.0/TAU
	if is_equal_approx(k,roundf(k)):
		k = roundf(k)
	var wall := minf(limits[floori(k)%24],limits[ceili(k)%24])
	return r if wall >= r-0.001 else maxf(0.0,wall-0.035)


# Each inlet shows the true edge with an inward-pointing folded tip.
# The bands start low against the paving, then climb into the vanes.
func _intake(i: int, r: float, sweep: float, opacity: float, fast: bool) -> void:
	var start := i*TAU/6.0
	var outer := _limit(start,r)
	if outer < 0.86:
		return
	var ray := _rad(start)
	var wing := ray.cross(U)
	var width := minf(0.195,outer*0.092)
	var edge := ray*sqrt(outer*outer-width*width)+U*0.092
	var nose := edge - ray*minf(0.43,outer*0.26)+U*0.064
	for s: float in [-1.0,1.0]:
		var corner := edge + wing*s*width
		_tri(nose,corner,edge-ray*0.18,Color(LEMON if s>0.0 else GOLD,opacity))
	var beat := fposmod(sweep + 0.382*i,1.0)
	var prev := Vector3.ZERO
	var across := Vector3.ZERO
	var last_clear := 0.0
	for j in 10:
		var t := float(j)/9.0
		var a := start + 0.97*t*t
		var d := _rad(a)
		var length := lerpf(outer-0.19,0.29,t)
		# Never bridge the corner of a blocked sector to the next one.
		if length > _limit(a,r):
			break
		var up := 0.105 + 0.25*t + 0.298*t*t + sin(t*PI*2.0)*0.049
		var p := d*length + U*up
		var amount := maxf(0.0,1.0-absf(t-beat)*4.5)
		var w := (0.026+0.032*t+amount*0.045) * (1.11 if fast else 1.0)
		var cross := (d.cross(U)*cos(3.5*t)+U*sin(3.5*t))*w
		if j>0:
			_quad(prev-across,prev+across,p-cross,p+cross,Color(MINT,opacity*(0.47+0.53*amount)))
			_quad(prev+across,prev+across*1.75,p+cross,p+cross*1.75,Color(JADE,opacity*0.68))
		last_clear = t
		prev = p
		across = cross
	# Offcuts alternate between paper streamers and tumbling steel.
	for j in (1 if _reduced else 2):
		var t := fposmod(beat+j*0.51,1.0)
		var a := start + 0.97*t*t
		var radius := lerpf(outer-0.31,0.44,t)
		if t > last_clear or radius+0.15 > _limit(a,r):
			continue
		var d := _rad(a)
		var c := d*radius + U*(0.17 + 0.61*t + 0.115*sin(t*PI))
		var x := d.cross(U)*0.074
		var y := (U*sin(t*10.7+i)+d*cos(t*10.7+i))*0.119
		var dye := STEEL if (i+j)%2==0 else MILK
		var light := MINT if (i+j)%2==0 else LEMON
		var crease := c+x*0.2+U*0.055
		_tri(c-x-y,c+x-y,crease,Color(dye,opacity))
		_tri(crease,c+x-y,c+x+y,Color(light,opacity))
		_tri(c-x-y,crease,c-x+y,Color(dye.darkened(0.24),opacity))
		_tri(c-x+y,c+x+y,crease,Color(dye,opacity))
