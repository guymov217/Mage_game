extends RefCounted
## Saturated turquoise spray captured at the tip of its arc. In reverse
## order the amber cage has already crumbled to a sea of pale crystals.
const UP := Vector3.UP
const WHITE := Color("fffcef")
const PEARL := Color("d9dedb")
const SILT := Color("93877a")
const HONEY := Color("ffb143")
const BRASS := Color("c16e1e")
const FOAM := Color("c1fff7")
const BLUE := Color("36bdd9")
const SEA := Color("155789")
const SPRAY := [BLUE, SEA, FOAM, WHITE]


static func pay(crown: bool) -> Dictionary:
	return {"kind": "plaster", "colors": SPRAY if crown else [PEARL, WHITE, HONEY], "cold": [SEA, BLUE] if crown else [PEARL, SILT],
		"fill": 0.104, "size": 0.053, "top": 0.84 if crown else 0.51, "climb_s": 0.14, "burn_s": 0.31, "linger_s": 0.62, "emit": 0.55}


static func edge(out: Array, a: Vector3, b: Vector3, w: float, col: Color, lit := 0.45) -> void:
	var n := clampi(ceili(a.distance_to(b) / w), 1, 28)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / n), w, col, lit))


static func glass(out: Array, at: Vector3, side: Vector3, r: float, t: float) -> void:
	for sign_: int in [-1, 1]:
		var top := at + UP * r * sign_
		var lip := side * r * 0.68
		edge(out, top - lip, top + lip, r * 0.29, BRASS, 0.52)
		for k: int in [-1, 1]:
			edge(out, top + lip * k, at, r * 0.19, HONEY, 0.94)
	out.append(VoxelShape.cube(at - UP * r * 0.58, r * 0.59, WHITE, 1.13))
	out.append(VoxelShape.cube(at + UP * r * (0.63 - fposmod(t * 1.42, 1.07)), r * 0.31, FOAM, 1.18))


static func flight(t: float, _speed: float, crown: bool, calm: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	if crown:
		out.append(VoxelShape.cube(Vector3.ZERO, 0.267, BLUE, 0.56, 1.0, 0.92))
		out.append(VoxelShape.cube(Vector3.FORWARD * 0.15, 0.165, FOAM, 0.86))
		for i in 6:
			var a := TAU * i / 6.0 + t * 3.14
			var d := Vector3(sin(a), cos(a), 0.0)
			var tail := Vector3.BACK * (0.38 + 0.18 * (i % 2)) + d * 0.24
			edge(out, d * 0.13, tail, 0.075, BLUE if i % 2 else SEA)
			out.append(VoxelShape.cube(tail, 0.092, HONEY if i % 2 else FOAM, 1.17))
	else:
		glass(out, Vector3.ZERO, Vector3.RIGHT, 0.225, t)
		for i in 8:
			var a := TAU * i / 8.0 + t * 2.21
			var p := Vector3(cos(a), sin(a), 0.0) * 0.231
			out.append(VoxelShape.cube(p, 0.074, WHITE if i % 2 else BRASS, 0.74))
			out.append(VoxelShape.cube(p * 0.72 + Vector3.BACK * (0.23 + (i % 3) * 0.11), 0.069, BLUE, 0.69))
	return out


static func crest(out: Array, at: Vector3, r: float, t: float, teeth: int) -> void:
	for i in teeth:
		var d := Vector3.RIGHT.rotated(UP, TAU * i / teeth)
		var height := 0.22 + 0.37 * (1.0 + cos(3.0 * i + 0.14))
		var base := at + d * r * 0.68 - UP * r * 0.49
		var stem := at + d * r * 0.87
		var tip := at + d * r + UP * r * height
		var w := r * 0.14
		edge(out, base, stem, w * 1.24, SEA, 0.38)
		edge(out, stem, tip, w, BLUE, 0.61)
		out.append(VoxelShape.cube(tip, w * 1.17, FOAM, 0.92, 1.0, 1.0))
		var drop := tip + UP * r * (0.21 + 0.04 * sin(t * 4.1 + i))
		out.append(VoxelShape.cube(drop, w * (0.94 if i % 2 else 0.62), HONEY if i % 2 else WHITE, 1.17))
		out.append(VoxelShape.cube(stem + d.cross(UP) * r * 0.16, w * 0.74, HONEY, 0.81))


static func shell(out: Array, at: Vector3, r: float, t: float, density: int) -> void:
	for i in density:
		var d := Vector3.RIGHT.rotated(UP, TAU * i / density)
		for j in 7:
			var a := (j - 3) * 0.42
			var p := at + (d * cos(a) + UP * sin(a)) * r
			var bright := j == 3 or (j == 5 and i % 2 == 1)
			out.append(VoxelShape.cube(p, r * (0.094 if bright else 0.062), HONEY if bright else BRASS, 0.82))
		var bead := at + d * r * 0.63 + UP * r * (0.44 - fposmod(t * 0.74 + i * 0.43, 0.97))
		out.append(VoxelShape.cube(bead, r * 0.081, WHITE, 0.94))


## A curling breaker with a comb of foam, or alternating tall crystal
## blades with suspended grains. Both read even before the warning ends.
static func warning(out: Array, at: Vector3, d: Vector3, n: int, crown: bool, high: bool, u: float, t: float) -> void:
	var side := d.cross(UP)
	if crown:
		for j in range(-2, 3):
			var base := at + side * j * 0.154
			var h := (2.94 if high else 1.4 + 0.46 * cos(n * 0.82 + j * 0.21)) * u
			var lean := d * (0.18 + 0.047 * j)
			var head := base + UP * h
			edge(out, base, base - lean + UP * h * 0.61, 0.17, SEA, 0.21)
			edge(out, base - lean + UP * h * 0.61, head, 0.151, BLUE, 0.48)
			edge(out, head, head + lean * 1.31 - UP * 0.13, 0.129, FOAM, 0.76)
			if j % 2 == 0:
				out.append(VoxelShape.cube(head + UP * (0.23 + 0.07 * sin(t * 4.2 + n + j)), 0.105, HONEY, 1.04))
		if high:
			crest(out, at + UP * u * 2.16, 0.85, t, 10)
	else:
		for j in range(-1, 2):
			var base := at + side * j * 0.14
			var h := (2.61 if high else 0.93 + 1.16 * (n % 2)) * u * (1.0 if j == 0 else 0.39)
			var point := base + UP * h + side * (0.27 * j + 0.15 * sin(n))
			edge(out, base, point, 0.169, PEARL if j else SILT, 0.13)
			edge(out, base.lerp(point, 0.68), point + UP * 0.13, 0.113, WHITE, 0.47)
			out.append(VoxelShape.cube(point + UP * 0.31, 0.11, HONEY, 0.76))
		if n % 2 == 0 or high:
			glass(out, at + UP * (1.46 if not high else 2.41) * u, side, 0.28, t)


static func paint(c: Node, out: Array, t: float) -> void:
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var steps := clampi(ceili(a.distance_to(b) / 0.38), 1, 43)
		for i in steps:
			var start := a.lerp(b, float(i) / steps)
			var end := a.lerp(b, float(i + 1) / steps)
			edge(out, start, end, 0.087, BLUE if c.crown else HONEY, 0.73)
			var drop := start.lerp(end, fposmod(t * 2.49, 1.0))
			out.append(VoxelShape.cube(drop + UP * 0.079, 0.103, FOAM if c.crown else PEARL, 0.84))
		if c.spec.subject=="time" and c.spec.form=="beam" and c.spec.payload in ["nature","metal","alchemy","animation","sound"]:
			var hue: Color = {"nature":Color("afe45f"),"metal":Color("9fcfff"),"alchemy":Color("ff8142"),"animation":Color("f4c477"),"sound":Color("63f4f3")}[c.spec.payload]
			for n in 10:
				var u := fposmod(t*0.43+n*0.1,1.0)
				var spot := a.lerp(b,u)
				var tick := side.rotated(d,t*2.03+n*1.94)*0.124
				edge(out,spot,spot+tick,0.064,hue,1.05)
	if not c.trap.is_empty():
		var centre: Vector3 = c.trap.at + UP * 0.067
		for sign_: int in [-1, 1]:
			var lip := centre + d * sign_ * 0.61
			edge(out, lip - side * 0.4, lip + side * 0.4, 0.101, BRASS, 0.61)
			for i: int in [-1, 1]:
				edge(out, lip + side * i * 0.4, centre, 0.068, BLUE if c.crown else PEARL, 0.96)
		glass(out, centre + UP * 0.32, side, 0.221, t)
	for i in c.sites.size():
		var s: Dictionary = c.sites[i]
		var u := 0.31 + 0.69 * clampf(float(c.age) / maxf(0.02, float(s.ready)), 0.0, 1.0)
		warning(out, s.at, d, i, c.crown, c.spec.form == "raise", u, t)
	for q: Dictionary in c.pockets:
		var a: Vector3 = q.a
		var b: Vector3 = q.b
		var fade := clampf((float(q.end) - float(c.age)) * 6.4, 0.09, 1.0)
		if c.spec.subject=="time" and c.spec.payload in ["illusion","space","gravity","life","levitation","blood","psychic","arcane","light","lightning","nature","metal","alchemy","animation","sound"] and c.spec.form=="beam":
			# One long slow field. The end dials and two lines of ticks
			# describe its extent without stacking bubbles over the echo.
			var reach := float(q.r)*fade
			for pivot: Vector3 in ([a,b] if a!=b else [a]):
				for i in 12:
					var radial := side.rotated(d,TAU*i/12.0)
					var point := pivot+radial*reach
					out.append(VoxelShape.cube(point,0.092 if i%3==0 else 0.064,HONEY if i%3==0 else BRASS,0.81))
			if a!=b:
				var steps := clampi(ceili(a.distance_to(b)/0.35),2,48)
				for sign_: int in [-1,1]:
					for i in range(1,steps):
						var point := a.lerp(b,float(i)/steps)+side*sign_*reach
						out.append(VoxelShape.cube(point,0.066,HONEY if i%4==0 else BRASS,0.71))
			continue
		var n := clampi(ceili(a.distance_to(b) / 1.38), 1, 11) if a != b else 0
		var few: bool = n > 0 or c.pockets.size() > 3
		for i in n + 1:
			var mid := a.lerp(b, float(i) / maxi(1, n))
			if c.crown:
				crest(out, mid, float(q.r) * fade, t, 6 if few else 14)
			else:
				shell(out, mid, float(q.r) * fade, t, 6 if few else 12)
				if not q.get("aged", false):
					crest(out, mid, 0.45, t, 5)
	if c.coat > 0.0 and is_instance_valid(c.source):
		if c.crown:
			crest(out, c.source.torso.global_position, 0.43, t, 9)
		else:
			for pt: Vector3 in c.Growth.feet(c.source):
				glass(out, pt + UP * 0.17, side, 0.16, t)
	for p: Dictionary in c.prints:
		var u := clampf((float(c.age) - float(p.t)) * 3.2, 0.0, 1.0)
		for i in 8:
			var dir := Vector3.RIGHT.rotated(UP, TAU * i / 8.0)
			var point: Vector3 = p.at + (dir - p.dir * 0.39 + UP * (0.78 - u)) * u * 0.86
			out.append(VoxelShape.cube(point, 0.101 * (1.0 - u) + 0.018, FOAM if c.crown else WHITE, 0.84))


static func crust(out: Array, flats: RefCounted, t: float, life: float) -> void:
	for key: Vector2i in flats.cells:
		var s: Dictionary = flats.cells[key]
		var age := float(s.t)
		var at: Vector3 = flats.place(key)
		var n := int(s.n)
		var split := (posmod(key.x + key.y * 2, 5) == 0 or n % 11 == 3)
		var size := 0.21 * clampf((life - age) * 3.5, 0.04, 1.0)
		var hue := SILT if split else (WHITE if n % 5 == 0 else PEARL)
		out.append(VoxelShape.cube(at - UP * (0.067 if split else 0.046 + (n % 3) * 0.008), size, hue, 0.16, 1.0, 0.68))
		if n % 8 == 1:
			var apex := at + UP * (0.11 + 0.021 * (n % 5))
			edge(out, at, apex + Vector3.RIGHT * 0.05, 0.39 * size, WHITE, 0.44)
			out.append(VoxelShape.cube(at + Vector3(0.07, 0.077, 0.025), 0.44 * size, FOAM, 0.42))
		if age < 1.0 and n % 4 == 2:
			var drift := Vector3(0.047 * sin(t + n), 0.13 + 0.11 * age, 0.041 * cos(t + n))
			out.append(VoxelShape.cube(at + drift, 0.153 * (1.0 - age), WHITE, 0.27, 0.33))
