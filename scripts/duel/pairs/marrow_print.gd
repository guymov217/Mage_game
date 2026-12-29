extends RefCounted
## The porter's teal sling is anchored at the wrist and victim. The
## behemoth has amber shoulder tusks, a raised heel and a split pavement.
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const Bone := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP
const GOLD := Color("ffb444")
const JADE := Color("40fbc9")


static func release(giant: bool) -> Dictionary:
	var col := GOLD if giant else JADE
	return {"chunks":Rib.BONE,"sparks":[col,Bone.IVORY],"light":col,"n":16}


static func _put(out: Array, p: Vector3, sz: float, col: Color, emit := 0.86) -> void:
	if out.size() < 1250 and sz > 0.003:
		out.append(VoxelShape.cube(p,sz,col,emit,0.87))


static func flying(t: float, _speed: float, lens: Dictionary) -> Array:
	var out := []
	var k := float(lens.k)
	var arm := Vector3.RIGHT.rotated(Vector3.FORWARD,t * 5.7 if not lens.calm else 0.3)
	if lens.giant:
		Rib.bone(out,Vector3.FORWARD * k * 0.21,Vector3.BACK * k * 0.32,k * 0.14)
		for sign_: float in [-1.0,1.0]:
			for i in 8:
				var a := k * (arm * sign_ * 0.082 + Vector3.BACK * (i * 0.086 - 0.19))
				_put(out,a,k * (0.14 if i in [0,7] else 0.063),GOLD,1.21)
			_put(out,k * (Vector3.FORWARD * 0.215 + arm * sign_ * 0.086),0.162 * k,Bone.IVORY,0.38)
	else:
		Skull.draw(out,Vector3.ZERO,Vector3.FORWARD,0.74,1.12,0.67,JADE)
		Rib.bone(out,Vector3.FORWARD * 0.37,Vector3.BACK * 0.71,0.074)
		for i in 16:
			var d := arm.rotated(Vector3.FORWARD,i * 0.47)
			_put(out,d * (0.174 - i * 0.007) + Vector3.BACK * 0.048 * i,0.064,JADE)
	return out


static func _foot(out: Array, at: Vector3, r: float, u: float) -> void:
	for i in 9:
		var d := Vector3.RIGHT.rotated(UP,TAU * i / 9.0)
		for j in 5:
			var p := at + d * (0.24 + (r - 0.24) * (j + 1) * u * 0.2)
			p += d.cross(UP) * (0.117 if j % 2 else -0.035)
			_put(out,p + UP * 0.056,0.146 - u * 0.057,GOLD if j % 3 else Bone.JOINT)


static func _walker(c: Node, e: Dictionary, out: Array, t: float) -> void:
	var w: Node3D = e.w
	var k := float(e.k)
	var base := w.global_position
	var front: Vector3 = w.face
	var side := front.cross(UP)
	var cells := []
	var role := Rib.Role.WRESTLER if c.giant else Rib.Role.CATCHER
	var stamp: bool = c.giant and e.heavy and float(e.wind) > 0.0
	var palm: Vector3 = base + (w.palm - base) / k if w.palm.is_finite() else Vector3.INF
	var plant := Vector3.INF
	if stamp:
		var lift := smoothstep(0.0,0.55,float(w.fist)) * (1.0 - smoothstep(0.67,1.0,float(w.fist)))
		plant = base + (c.landing(e) - base) / k + UP * (0.065 + 0.29 * lift)
	var arms := Rib.body(cells,w,t,role,palm,plant)
	for cell: Array in cells:
		var p: Vector3 = cell[0] - base
		cell[0] = base + p * k
		cell[1] *= k
		out.append(cell)
	if w.growth < 0.88:
		return
	if c.giant:
		for s: float in [-1.0,1.0]:
			for i in 7:
				var u := i / 6.0
				var shoulder := base + k * (side * s * (0.25 + 0.23 * u) + UP * (1.09 + u * u * 0.43))
				_put(out,shoulder,(0.174 - u * 0.093) * k,GOLD if i % 3 == 0 else Bone.IVORY)
		if stamp:
			_foot(out,c.landing(e),c._stomp(e),w.fist)
	elif is_instance_valid(e.victim):
		var mid: Vector3 = e.victim.torso.global_position
		for i in 2:
			var grip: Vector3 = w.palm if i == 1 and w.palm.is_finite() else mid + front * 0.19 + UP * (0.14 - i * 0.24)
			Rib.bone(out,arms[i],grip,0.066,JADE)
			Bone.hand(out,grip,side * (-1.0 if i == 0 else 1.0),-front,0.55,0.91)
		_put(out,mid + front * 0.24,0.085,JADE,1.4)


# The porter reaches for an ankle. Each hand and its wrist belong to
# a real post. No connecting bar bridges a gap left by solid cover.
static func _porter_wall(out: Array, foot: Vector3, x: Vector3, front: Vector3, rise: float, bend: float, turn: float) -> void:
	var elbow := foot + UP * (0.11 + 0.116 * rise) - x * turn * 0.207
	var wrist := foot + UP * (0.19 + rise * 0.367) + x * turn * (0.091 + 0.064 * bend)
	var size := 0.72 + 0.18 * rise
	Rib.bone(out,foot + UP * 0.057,elbow,0.106)
	for s: float in [-1.0,1.0]:
		var gap := front * s * 0.057
		Rib.bone(out,elbow + gap,wrist + gap,0.073)
		_put(out,wrist + gap * 1.42,0.101,JADE)
	var curl := 0.12 if rise < 1.0 else 0.52 + 0.22 * bend
	Bone.hand(out,wrist,UP,front,size,curl,turn)
	for i in 8:
		var u := float(i) / 7.0
		var stitch := foot + UP * (0.082 + 0.22 * u * u) + x * turn * (0.29 - 0.16 * u)
		_put(out,stitch,0.068,JADE,1.06)


static func _guard_wall(out: Array, foot: Vector3, x: Vector3, front: Vector3, rise: float, brace: bool, beat: float) -> void:
	# Raised tusks announce the close hit. A bright forearm across
	# the chest is reserved for a living, supplied guardian.
	var middle := foot + UP * (0.48 + rise * 0.51)
	for s: float in [-1.0,1.0]:
		var post := middle + x * s * 0.285
		Rib.bone(out,foot + x * s * 0.136 + UP * 0.074,post,0.117)
		_put(out,post,0.178,Bone.JOINT,0.22)
		for j in 8:
			var u := float(j) / 7.0
			var tip := post + x * s * (0.088 * u - 0.17 * u * u)
			tip += UP * (0.23 + 0.34 * rise) * u + front * (u * u * 0.137)
			_put(out,tip,0.154 - 0.082 * u,GOLD if j == 4 else Bone.IVORY,0.48)
	if brace:
		for j in 3:
			var centre := middle + UP * (j - 1) * 0.163
			Rib.bone(out,centre - x * 0.41,centre + x * 0.41,0.126,GOLD if j == 1 else Bone.IVORY)
		_put(out,middle + front * 0.13,0.151,GOLD,1.06 + beat * 0.31)
		_put(out,middle - front * 0.13,0.151,GOLD,1.06 + beat * 0.31)
	else:
		for s: float in [-1.0,1.0]:
			var knot := middle + x * s * 0.235 - UP * 0.23
			Rib.bone(out,knot,knot + UP * 0.14 - x * s * 0.136,0.091,GOLD)


static func _wall(c: Node, out: Array, front: Vector3, t: float) -> void:
	var x := front.cross(UP).normalized()
	var rise := clampf(float(c.age) / float(c.cfg.arm_s),0.0,1.0)
	var supplied: bool = c.giant and rise == 1.0 and not c.frames.is_empty()
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var beat := 0.0 if c.quiet else sin(4.1 * t + i * 1.08)
		if c.giant:
			_guard_wall(out,foot,x,front,rise,supplied,beat)
		else:
			_porter_wall(out,foot,x,front,rise,beat,1.0 if i % 2 == 0 else -1.0)
		for d: Vector3 in [front,-front,x,-x]:
			var tooth := foot + d * float(c.cfg.wall_m) + UP * 0.057
			_put(out,tooth,0.093,GOLD if c.giant else JADE,0.94)
			_put(out,tooth - d * 0.093,0.068,Bone.BONE,0.27)


static func paint(c: Node, out: Array) -> void:
	var t := 0.0 if c.quiet else float(c.age)
	var col := GOLD if c.giant else JADE
	var front: Vector3 = c.flat_aim()
	for e: Dictionary in c.frames:
		if is_instance_valid(e.w):
			_walker(c,e,out,t)
	if c.giant:
		for q: Dictionary in c.waves:
			_foot(out,q.at,q.r,clampf((float(c.age) - float(q.t)) / 0.36,0.0,1.0))
	else:
		for q: Dictionary in c.sizes.values():
			if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
				continue
			var u := smoothstep(q.born,float(q.born) + 0.3,c.age)
			for i in 29:
				var d := front.rotated(UP,TAU * i / 29.0 + t * 2.5)
				var r := lerpf(0.59,0.21,u) if q.small else lerpf(0.21,0.53,u)
				_put(out,q.f.torso.global_position + d * r + UP * sin(i * 0.53) * 0.11,0.071,JADE)
	if not c.posts.is_empty():
		_wall(c, out, front, t)
	if not c.trap.is_empty():
		for i in 4:
			var d := front.rotated(UP,PI * i * 0.5)
			var at: Vector3 = c.trap.at + d * float(c.trap.r) * 0.63 + UP * 0.15
			Skull.draw(out,at,-d,0.59,0.81,0.38,col)
	if c.pile.is_finite() and c.frames.is_empty():
		Rib.gather(out,c.pile,c.pile + UP * 0.37,clampf((float(c.age) - c.pile_t) / 0.54,0.0,1.0),t)
	if not c.jet.is_empty():
		for i in 27:
			var a: Vector3 = c.jet.from.lerp(c.jet.to,i / 27.0)
			var side := front.cross(UP).rotated(front,t * 5.5 + i * 0.59) * 0.143
			Rib.bone(out,a - side,a + side,0.051,col)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var mid: Vector3 = c.source.torso.global_position
		for s: float in [-1.0,1.0]:
			var side := front.cross(UP) * s
			var wrist := mid + side * 0.44
			for i in 4:
				var a := wrist - UP * (i * 0.127)
				Rib.bone(out,a,a - side * 0.31 + front * 0.29,0.071,col)
			Skull.draw(out,wrist + UP * 0.18,front,0.56,0.61,0.22,col)
	if c.spec.form == "nova" and c.age < 0.43 and is_instance_valid(c.source):
		var u := float(c.age) / 0.43
		for i in 6:
			var d := front.rotated(UP,TAU * i / 6.0)
			var at: Vector3 = c.source.torso.global_position + d * (1.0 - u) * float(c.cfg.nova_m)
			Skull.draw(out,at + UP * (0.76 * sin(u * PI) - 0.62),-d,0.64,0.86,u,col)
