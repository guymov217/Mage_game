extends Node3D
## The hall's joinery, tracery and enamel. One static instance batch for
## the entire interior. Each fitted section belongs to a HubKit part and
## disappears on the same frame as its host, including during repairs.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const WALNUT := Color("45283a")
const OAK := Color("684148")
const BRONZE := Color("995933")
const GILT := Color("dfa95d")
const STRAW := Color("ffd78a")
const LEAD := Color("141d3a")
const VIOLET := Color("8260c4")
const SKY := Color("5394ee")
const TEAL := Color("3bcac8")
const ICE := Color("8ce5ff")
const GARNET := Color("bd4e73")
const ENAMEL := """
shader_type spatial;
varying vec4 tint;
void vertex() {
	tint = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 edge = min(UV, vec2(1.0) - UV);
	float rim = smoothstep(0.0, 0.063, min(edge.x,edge.y));
	float grain = fract(sin(dot(floor(UV*vec2(7.,11.)),vec2(12.7,39.6)))*671.3);
	ALBEDO = tint.rgb * mix(0.73,1.0,rim) * (0.90 + 0.15*grain);
	ROUGHNESS = 0.57;
	METALLIC = 0.23;
	EMISSION = tint.rgb * tint.a * mix(0.60,1.0,rim);
}
"""

var _parts: Dictionary = {}
var _seat := Transform3D.IDENTITY
var _transforms: Array[Transform3D] = []
var _tints := PackedColorArray()
var _mesh := MultiMesh.new()


func build(hub: Node3D) -> void:
	var kit: HubKit = hub.get("kit")
	if kit == null or not kit.visuals or not _transforms.is_empty():
		return
	for b: Breakable in kit.placed:
		var north := -b.position.z
		# The south portal and its bays belong to the frontage.
		if north < 25.4 or north > 58.1 or absf(b.position.x) > 14.51:
			continue
		var first := _transforms.size()
		_seat = b.transform
		match b.model:
			"hub_wall_win":
				var bay := roundi((north-27.5)/4.0) if north < 57.9 else roundi(absf(b.position.x)/4.0)
				_lancet(bay)
			"hub_beam":
				_truss(roundi((north-29.5)/4.0))
			"hub_gable_l":
				if is_equal_approx(north,58.0):
					_rose()
		if first < _transforms.size():
			_parts[b.position] = Vector2i(first, _transforms.size())
			b.broke.connect(_unseat, CONNECT_ONE_SHOT)
	var shader := Shader.new()
	shader.code = ENAMEL
	var material := ShaderMaterial.new()
	material.shader = shader
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	cube.material = material
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.use_custom_data = true
	_mesh.mesh = cube
	_mesh.instance_count = _transforms.size()
	for i in _transforms.size():
		_mesh.set_instance_transform(i, _transforms[i])
		_mesh.set_instance_custom_data(i, _tints[i])
	_tints.clear()
	var display := MultiMeshInstance3D.new()
	display.multimesh = _mesh
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(display)
	if kit.repair:
		kit.repair.repaired.connect(_refit)


func _unseat(b: Breakable) -> void:
	var section: Vector2i = _parts[b.position]
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), b.position)
	for i in range(section.x,section.y):
		_mesh.set_instance_transform(i, hidden)


func _refit(b: Breakable) -> void:
	if b.model not in ["hub_wall_win", "hub_beam", "hub_gable_l"] or not _parts.has(b.position):
		return
	var section: Vector2i = _parts[b.position]
	for i in range(section.x,section.y):
		_mesh.set_instance_transform(i, _transforms[i])
	b.broke.connect(_unseat, CONNECT_ONE_SHOT)


func _box(p: Vector3, size: Vector3, color: Color, glow := 0.12, basis_ := Basis.IDENTITY) -> void:
	var tint := color.srgb_to_linear()
	tint.a = glow
	_tints.append(tint)
	_transforms.append(_seat * Transform3D(basis_.scaled_local(size), p))


## All tracery is built in the local XY plane of the host. The outward
## surface of a wall is +Z, so the glasswork faces into the hall at -Z.
func _bar(a: Vector3, b: Vector3, width: float, depth: float, tint: Color, glow := 0.12) -> void:
	var dir := a.direction_to(b)
	var axes := Basis(dir, Z.cross(dir), Z)
	_box((a+b)*0.5, Vector3(a.distance_to(b)+width*0.11,width,depth), tint, glow, axes)


func _lozenge(p: Vector3, w: float, h: float, tint: Color, glow: float) -> void:
	for sign_y: float in [-1.0, 1.0]:
		for sign_x: float in [-1.0, 1.0]:
			_bar(p + X * sign_x * w, p + Y * sign_y * h, 0.036, 0.038, tint, glow)


func _lancet(bay: int) -> void:
	# The original stone mullion and leaded panes stay visible between
	# bands of coloured glass. The radial arc is the wall kit's 1.4 m cut.
	var jewel: Color = [SKY, VIOLET, TEAL, SKY][bay % 4]
	var tip: Color = [TEAL, GARNET, SKY, VIOLET][bay % 4]
	for s: float in [-1.0,1.0]:
		var jamb := X * s * 0.818 - Z * 0.485
		_box(jamb + Y * 2.19, Vector3(0.16,2.46,0.156), WALNUT, 0.18)
		_box(jamb + Y * 2.19 - Z * 0.094, Vector3(0.047,2.47,0.054), GILT, 0.39)
		for h: float in [1.06,3.36]:
			_box(jamb + Y*h, Vector3(0.30,0.16,0.278), BRONZE, 0.25)
			_box(jamb + Y*(h+0.09),Vector3(0.32,0.038,0.29), STRAW, 0.54)
		# Stepped, set back from the opening, with a narrow brass edge.
		for i in 8:
			var lift := (i+0.50)*0.30
			var strip := Vector3(s*0.576,1.0+lift,-0.125)
			_box(strip,Vector3(0.165,0.269,0.07), jewel if i % 3 else tip, 0.98)
			_box(strip-X*s*0.11,Vector3(0.04,0.276,0.074), ICE, 0.81)
		var center := X*s*0.335 - Z*0.138
		for i in 3:
			var p := center + Y*(1.43+i*0.78)
			_lozenge(p,0.145,0.31,jewel,0.86)
			_box(p-Z*0.027,Vector3(0.102,0.102,0.043),STRAW if i == 1 else tip,0.95,Basis(Z,PI/4))
		var last := Vector3(s*0.81,3.40,-0.482)
		for j in range(1,10):
			var angle := j * acos(0.7/1.51)/9.0
			var p := Vector3(s*(1.51*cos(angle)-0.7),3.40+1.51*sin(angle),-0.482)
			_bar(last,p,0.151,0.141,WALNUT,0.19)
			_bar(last-Z*0.089,p-Z*0.089,0.038,0.039,GILT,0.55)
			last = p
		var inner := Vector3(0.64*s,3.37,-0.149)
		for j in range(1,7):
			var angle := j*PI/18
			var p := Vector3(s*(1.28*cos(angle)-0.64),3.37+1.28*sin(angle),-0.149)
			_bar(inner,p,0.117,0.045,jewel if j%2 else tip,1.1)
			inner = p
		# Small cusps above the two lights.
		var bottom := Vector3(s*0.33,3.14,-0.215)
		_lozenge(bottom+Y*0.31,0.204,0.344,STRAW,0.67)
		_box(bottom+Y*0.31, Vector3(0.17,0.17,0.047),jewel,1.25,Basis(Z,PI/4))
	_box(Vector3(0,2.19,-0.186),Vector3(0.042,2.33,0.040),GILT,0.49)
	_box(Vector3(0,0.89,-0.556),Vector3(2.11,0.102,0.147),BRONZE,0.24)
	_box(Vector3(0,0.963,-0.58),Vector3(2.16,0.042,0.14),GILT,0.41)
	_box(Vector3(0,4.78,-0.55),Vector3(0.159,0.159,0.168),STRAW,0.72,Basis(Z,PI/4))


func _truss(index: int) -> void:
	# Oak hammer beams, four major braces alternating with shorter ones.
	# Their springing points fall exactly on the joints between windows.
	var full := index%2 == 0
	for s: float in [-1.0,1.0]:
		var foot := Vector3(13.81*s,-7.97,0)
		var spring := Vector3(13.81*s,-5.73 if full else -4.35,0)
		var shoulder := Vector3(13.55*s,-2.68 if full else -1.40,0)
		var end := Vector3(s*(5.85 if full else 9.37),-0.286,0)
		_box(foot + Y * 3.64,Vector3(0.412,7.57,0.514),WALNUT,0.19)
		_box(foot + Y * 3.64 - X*s*0.23,Vector3(0.073,7.57,0.16),BRONZE,0.26)
		for y: float in [foot.y, spring.y]:
			var p := Vector3(s*13.73,y,0)
			_box(p,Vector3(0.617,0.405,0.72),OAK,0.26)
			for k: float in [-1.0,1.0]:
				_box(p+Y*k*0.20,Vector3(0.69,0.064,0.77),GILT,0.51)
			_box(p-X*0.325*s,Vector3(0.071,0.19,0.19),TEAL,1.05,Basis(X,PI/4))
		# Layered carved ribs with a gilt fillet on both viewing faces.
		var prev := spring
		for j in range(1,14):
			var u := j/13.0
			var p := spring.bezier_interpolate(shoulder, Vector3(s*(10.3 if full else 11.3),-1.31,0),end,u)
			_bar(prev,p,0.332,0.382,OAK,0.25)
			for face: float in [-1.0,1.0]:
				_bar(prev + Z*face*0.205,p + Z*face*0.205,0.071,0.053,GILT,0.50)
			if j in [4,7,10]:
				var reach := -0.23 - p.y
				_box(p+Y*reach*0.50,Vector3(0.19,reach,0.225),WALNUT,0.22)
				_box(p+Y*0.31,Vector3(0.265,0.105,0.273),BRONZE,0.31)
			prev = p
		for n in 3:
			var p := Vector3(s*(4+4*n),0,0)
			_box(p,Vector3(0.162,0.637,0.647),BRONZE,0.31)
			_box(p-Y*0.334,Vector3(0.208,0.092,0.67),GILT,0.53)
		# A pair of narrow brass fillets leaves the oak visible overhead.
		for face: float in [-1.0,1.0]:
			_box(Vector3(s*6.82,-0.23,face*0.24), Vector3(13.64,0.064,0.061), GILT,0.34)
	# One floating reliquary, well above the light basin and the streamers.
	if index == 2:
		_pendant()


func _pendant() -> void:
	_box(-Y*0.79, Vector3(0.088,1.25,0.088),BRONZE,0.38)
	for i in 8:
		var angle := i*TAU/8
		var r := X.rotated(Y,angle)
		var base := r*0.90 - Y*2.39
		var cap := r*0.40 - Y*1.46
		var foot := r*0.40 - Y*3.08
		var rot := Basis(Y,angle)
		for p: Vector3 in [base,cap,foot]:
			var diameter := 0.78 if p == base else 0.36
			_box(p,Vector3(0.145,0.108,diameter),GILT,0.65,rot)
		for p: Vector3 in [cap,foot]:
			var v := p.direction_to(base)
			_box(p.lerp(base,0.5),Vector3(0.082,p.distance_to(base),0.087),BRONZE,0.58,Basis(v.cross(rot.z),v,rot.z))
		_box(base-Y*0.17,Vector3(0.134,0.34,0.134),STRAW,1.78)
		_box(base-Y*0.46,Vector3(0.112,0.112,0.112),TEAL,1.29,rot*Basis(Z,PI/4))
	for j in 7:
		var d := 0.24 + 0.33 * sin(j*PI/6)
		_box(-Y*(1.52+j*0.236),Vector3(d,0.244,d),ICE if j%2 else TEAL,1.13,Basis(Y,PI*0.25))
	_box(-Y*3.36,Vector3.ONE*0.365,STRAW,1.38,Basis(Z,PI/4))


func _rose() -> void:
	# The north gable faces +Z inside. Leave its three attic vents open.
	var center := Vector3(0,1.498,0.54)
	for i in 32:
		var a := i*TAU/32
		var r := Y.rotated(Z,a)
		var q := Y.rotated(Z,a+TAU/32)
		var p := center+r*1.31
		_bar(p,center+q*1.31,0.151,0.133,BRONZE,0.45)
		_bar(p+Z*0.08,center+q*1.31+Z*0.08,0.038,0.038,GILT,0.83)
		_bar(center+r*0.405,center+q*0.405,0.09,0.138,GILT,0.62)
		if i%2 == 0:
			var gem := center + r*0.825
			var tint := VIOLET if i%4 else SKY
			_box(gem,Vector3(0.218,0.68,0.139),tint,0.97,Basis(Z,a))
			_box(center+r*1.12+Z*0.07,Vector3(0.167,0.167,0.061),ICE,1.16,Basis(Z,a+PI/4))
			_bar(gem+r*0.099,center+r*1.223,0.055,0.16,GILT,0.68)
		else:
			_bar(center+r*0.426,p,0.049,0.132,TEAL,0.68)
	_box(center,Vector3(0.35,0.35,0.19),STRAW,1.29,Basis(Z,PI/4))
