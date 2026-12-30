extends RefCounted
## Voxel quills have a dark rachis and open gold barbs. Glass uses a
## cyan split highlight and separate facets, legible without colour.
const UP := Vector3.UP
const GOLD := Color("f4b340")
const WHITE := Color("fffbee")
const BLUE := Color("35466d")
const TEAL := Color("47eabc")
const SKY := Color("83d6ff")
const ICE := [BLUE, SKY, WHITE, TEAL]
const DOWN := [WHITE, Color("dbc5b4"), GOLD, WHITE]


static func pay(glass: bool) -> Dictionary:
	return {"kind":"plaster", "colors":ICE if glass else DOWN, "cold":[SKY, BLUE] if glass else [GOLD, WHITE],
		"emit":0.74, "fill":0.137, "size":0.054, "climb_s":0.135, "burn_s":0.28, "linger_s":0.51, "top":0.66}


static func line(out: Array, a: Vector3, b: Vector3, w: float, ink: Color, light := 0.46) -> void:
	var n := clampi(ceili(a.distance_to(b) / maxf(0.027, w)), 1, 26)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, i / float(n)), w, ink, light))


static func quill(out: Array, at: Vector3, stem: Vector3, across: Vector3, k: float) -> void:
	var d := stem.normalized() * k
	var l := across.normalized() * k
	for i in 7:
		var a := at + d * (i / 7.0) + l * (0.0067 * i * i)
		out.append(VoxelShape.cube(a, 0.143 * k, GOLD if i < 2 else BLUE, 0.52))
		if i in [1, 2, 3, 4, 5]:
			var w := 0.141 if i == 5 else 0.225
			for j: int in [-1, 1]:
				var x := a + l * j * w * 0.64 + d * 0.074
				out.append(VoxelShape.cube(x, k * 0.172, WHITE, 0.86, 0.95, 0.32))
				if i in [2, 3]:
					out.append(VoxelShape.cube(x + l * j * 0.11 + d * 0.104, k * 0.154, WHITE if j > 0 else GOLD, 0.71))
	out.append(VoxelShape.cube(at + d + l * 0.32, k * 0.13, WHITE, 1.17))


static func shard(out: Array, at: Vector3, d: Vector3, l: Vector3, k: float) -> void:
	for i in 6:
		var a := at + d * float(i) * k / 6.0
		for j: int in [-1, 1]:
			out.append(VoxelShape.cube(a + l * (j * (6 - i) * 0.041 * k), 0.174 * k, WHITE if j < 0 else TEAL, 0.84, 0.9, 0.75))
		if i < 3:
			out.append(VoxelShape.cube(a, k * 0.19, SKY, 0.36, 0.58))


static func ice_needle(t: float, v: float, still: bool) -> Array:
	var out := []
	var side := Vector3.RIGHT.rotated(Vector3.FORWARD, t * 7.5 if not still else 0.0)
	shard(out, Vector3.BACK * 0.16, Vector3.FORWARD, side, 0.54)
	for i in 9:
		out.append(VoxelShape.cube(Vector3.BACK * (0.164 + i * minf(0.108, v * 0.004)), 0.101 - i * 0.009, SKY if i % 3 else GOLD, 0.74))
	return out


## Keep gaps where a blocked or dispelled segment is missing. The air
## warnings grow into permeable gusts. Glass seals move onto real panes.
static func wind_wall(out: Array, a: Vector3, x: Vector3, z: Vector3, sail: bool, t: float, open: bool) -> void:
	var phase := t * 4.6 + a.dot(x) * 1.7
	var sway := sin(phase) * 0.079
	if sail:
		var lean := UP + x * (0.18 + sway) + z * 0.1
		var root := a - x * 0.23
		quill(out, root + UP * 0.18, lean, x, 1.24 if open else 1.04)
		line(out, root, root + lean * 0.31, 0.083, GOLD)
		if open:
			quill(out, root + UP * 0.17, UP - x * 0.86, -x, 0.68)
		return
	# Moving cutting edges expose a different patch on each pass.
	for j in 2:
		var mid := a + UP * (0.22 + 0.43 * j + sway) + z * (0.05 + j * 0.13)
		var v := x * (1.0 if j == 0 else -1.0)
		var width := 0.61 if open else 0.47
		for i in 12:
			var u := i / 11.0
			var tip := mid + v * width * (u * 2.0 - 1.0) + UP * (0.27 * u * u) - z * (0.23 * u)
			out.append(VoxelShape.cube(tip, 0.142 - u * 0.077, GOLD if i < 4 else WHITE, 0.84))
			if open and i in [3, 6, 9]:
				out.append(VoxelShape.cube(tip - UP * 0.105, 0.072, BLUE, 0.41))


static func glass_seal(out: Array, a: Vector3, x: Vector3, run: bool, t: float) -> void:
	if run:
		# Stacked directional facets leave the top of the pane clear.
		for j in 3:
			var foot := a + UP * (0.064 + 0.289 * j)
			var tip := foot + x * 0.34 + UP * 0.21
			line(out, foot - x * 0.34, tip, 0.097, TEAL if j else BLUE)
			line(out, tip, tip - x * 0.22 + UP * 0.064, 0.093, WHITE)
			var at := (foot - x * 0.34).lerp(tip, 0.5 + sin(t * 4.8 - j) * 0.42)
			out.append(VoxelShape.cube(at, 0.119, WHITE, 1.15))
		return
	# Open diamond lens with a suspended, glinting pupil.
	var eye := a + UP * 0.82
	for j: int in [-1, 1]:
		var corner := eye + x * (0.36 * j)
		line(out, a + UP * 0.11, corner, 0.091, SKY)
		line(out, corner, eye + UP * 0.65, 0.093, TEAL if j > 0 else WHITE)
		out.append(VoxelShape.cube(corner, 0.13, GOLD, 0.64))
	var focus := eye + x * (0.081 * sin(t * 3.3))
	line(out, focus - UP * 0.19, focus + UP * 0.23, 0.11, BLUE)
	out.append(VoxelShape.cube(focus, 0.139, WHITE, 1.2))


static func paint(c: Node, out: Array) -> void:
	var t := 0.0 if c.quiet else float(c.age)
	var x: Vector3 = c.flat_aim().cross(UP)
	var z: Vector3 = c.flat_aim()
	var glass := bool(c.glass)
	var ink := TEAL if glass else GOLD
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var steps := clampi(ceili(a.distance_to(b) * 3.8), 2, 57)
		for i in steps:
			var f := (i + fposmod(t * 5.0, 1.0)) / steps
			var q := a.lerp(b, f)
			out.append(VoxelShape.cube(q, 0.085, WHITE if i % 3 == 0 else ink, 0.97))
			if i % 7 == 0:
				if glass:
					shard(out, q, z, x, 0.283)
				else:
					quill(out, q, z, UP, 0.306)
	for q: Dictionary in c.glints:
		var tau := clampf((c.age - q.start) / 0.42, 0.0, 1.0)
		var v := 0.184 if c.quiet else tau * 0.56
		for i in 5:
			var d := z.rotated(UP, TAU * i / 5.0 + v)
			var at: Vector3 = q.at + d * v + q.d * v + UP * sin(v * 5.6) * 0.18
			if glass:
				shard(out, at, d, UP, 0.221 * (1.0 - tau * 0.73))
			else:
				quill(out, at, d + UP, x, 0.285 * (1.0 - tau * 0.68))
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.039
		for i in 3:
			var d := z.rotated(UP, TAU * i / 3.0)
			var l := d.cross(UP)
			line(out, a + d * 0.74, a - d * 0.42 + l * 0.67, 0.073, ink)
			if glass:
				shard(out, a + d * 0.24, d, l, 0.37)
			else:
				quill(out, a + d * 0.12, d, l, 0.48)
	if c.coat > 0.0:
		var hand: Vector3 = c.ev.caster.tip() if is_instance_valid(c.ev.caster) else c.ev.tip
		for i in 3:
			var d := x.rotated(z, TAU * i / 3.0 + t)
			if glass:
				shard(out, hand - z * 0.19 + d * 0.16, z, d, 0.31)
			else:
				quill(out, hand + d * 0.14, -z, d, 0.36)
	for q: Dictionary in c.marks:
		var a: Vector3 = q.at + UP * 0.056
		if c.spec.form == "wall":
			if glass:
				glass_seal(out, a, x, c.full, t)
			else:
				wind_wall(out, a, x, z, c.full, t, false)
			continue
		for j: int in [-1, 1]:
			var d := x * j
			line(out, a, a + d * 0.32 - z * 0.16, 0.083, ink)
			line(out, a + d * 0.32 - z * 0.16, a + d * 0.47 + z * 0.057, 0.071, WHITE)
	for q: Dictionary in c.fields:
		if glass:
			continue
		var at: Vector3 = q.at
		if c.spec.form == "wall":
			wind_wall(out, at + UP * 0.056, x, z, c.full, t, true)
			continue
		var tall: bool = c.spec.form == "raise"
		if tall:
			line(out, at, at + UP * 2.62, 0.106, BLUE)
			line(out, at + UP * 2.53, at + UP * 2.53 + x * 1.12, 0.094, GOLD)
		for i in (7 if tall else 3):
			var a := at + UP * (0.22 + (0.32 if tall else 0.38) * i)
			var bend := sin(t * 5.1 + i) * 0.35
			var d := z * (0.39 + bend) + (x if tall else UP)
			if c.spec.form == "nova":
				d = z.rotated(UP, i * TAU / 3.0 + t * 0.6)
				a = at + d * float(q.r) * 0.76 + UP * 0.17
			if c.full:
				quill(out, a, d, UP if tall else x, 0.91 if tall else 0.451)
			else:
				line(out, a, a + x * 0.69 + UP * bend, 0.079, WHITE)
				line(out, a, a - x * 0.63 + UP * bend, 0.079, GOLD)

# All distances below are measured from the moving collision body's centre.
# The back is open, behind the seat and shorter than the leading contact face.
# No extra bodies, meshes, lights, or timers are created by a seat.
static func chair_frame(out: Array, at: Vector3, heading: Vector3, k: float, model: String,
		metal: bool, cloth: Color, gait: float, dance: bool, wide: bool, caught: bool) -> void:
	var d := heading
	# ClutterWalker adds its extra Wall width along WORLD X. Show the
	# two-seat bench along that same axis, even during a diagonal dash.
	if wide:
		d = Vector3.FORWARD if heading.z<=0.0 else Vector3.BACK
	var x := d.cross(UP)
	var walnut := Color("463544") if metal else Color("633423")
	var oak := Color("697995") if metal else Color("ac5f31")
	var edge := Color("afbdd0") if metal else Color("e49a54")
	var brass := Color("ffc066")
	var seat := at-UP*(0.026*k)
	var width := 0.44*k+(0.63 if wide else 0.0)
	var post := width*0.5-0.052*k
	var plank := 0.092*k
	var n := maxi(5,roundi(width/(0.088*k)))
	# Four planks with a contrasting seat pad, dark apron and two
	# through-tenons. All four legs attach to the underside of this seat.
	for i: int in n:
		var rib := seat+x*((float(i)+0.5)/float(n)-0.5)*width
		var end := i==0 or i==n-1
		for j: int in 4:
			var board := rib+d*((float(j)-1.5)*0.088*k)
			var tint := edge if j==3 else (walnut if j==0 else oak)
			if not end and (j==1 or j==2):
				tint = cloth.darkened(0.29 if j==1 else 0.09)
				board += UP*(0.014*k)
			out.append(VoxelShape.cube(board,plank,tint,0.20))
		out.append(VoxelShape.cube(rib+d*(0.135*k)-UP*(0.060*k),0.079*k,walnut,0.14))
	var reach := 0.281 if dance else 0.42
	for s: float in [-1.0,1.0]:
		var front := seat+x*post*s+d*(0.14*k)
		out.append(VoxelShape.cube(front+d*0.045*k-UP*0.04*k,0.049*k,brass,0.42,1.0,0.65))
		for row: float in [-1.0,1.0]:
			var root := seat+x*post*s+d*(0.124*k*row)
			var stride := gait*s*row
			var lift := maxf(0.0,stride)*(0.055 if dance else 0.078)
			if caught and row>0.0 and s>0.0:
				lift = 0.142
			var foot := at+x*(post+0.018*k)*s+d*(0.126*row+0.041*stride)*k-UP*(reach-0.04*k-lift)
			var knee := root.lerp(foot,0.43)+x*s*(0.012*k)
			line(out,root,knee,0.072*k,walnut,0.18)
			line(out,knee,foot,0.061*k,oak,0.23)
			out.append(VoxelShape.cube(knee,0.076*k,edge,0.24))
			out.append(VoxelShape.cube(foot,0.08*k,brass,0.41,1.0,0.55))
			if row>0.0:
				var tip := foot+d*(0.055*k)+UP*(0.028*maxf(stride,0.0))
				out.append(VoxelShape.cube(tip,0.069*k,cloth,0.66))
	if model.contains("stool"):
		return
	# The rear posts, through rail and open carved crest meet at the
	# same local joints. A real stool keeps its lower silhouette.
	var rear := seat-d*(0.126*k)
	var crown := at-d*(0.145*k)+UP*(0.163 if dance else 0.204*k)
	for s: float in [-1.0,1.0]:
		var corner := crown+x*post*s
		line(out,rear+x*post*s,corner,0.066*k,oak,0.22)
		out.append(VoxelShape.cube(corner,0.082*k,walnut,0.21))
		out.append(VoxelShape.cube(corner+UP*0.042*k,0.057*k,brass,0.53,1.0,0.5))
		var join := crown+x*post*0.53*s+UP*(0.026*k)
		line(out,corner,join,0.061*k,edge,0.24)
		line(out,join,crown,0.062*k,oak,0.23)
		# A forked, carved splat forms a cut-out below the top rail.
		line(out,rear+x*(0.029*k*s),join,0.042*k,walnut,0.22)
	if wide:
		line(out,rear,crown,0.066*k,oak,0.24)
	out.append(VoxelShape.cube(crown,0.105*k,walnut,0.22))
	# The magical inset is mounted on both faces so a player following
	# the furniture sees the same cast colour as the target.
	for face: float in [-1.0,1.0]:
		var stud := crown+d*(0.051*k*face)
		out.append(VoxelShape.cube(stud,0.075*k,brass,0.43,1.0,0.53))
		out.append(VoxelShape.cube(stud+d*(0.034*k*face),0.055*k,cloth,1.05))
