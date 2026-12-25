extends RefCounted
## WIND: gusts that go one way (a cone) or every way (a ring) from a point. Each has a head that runs out at `mps` and a tail that follows,
## so it passes over what it meets. The block knows where it blows and how hard; what the wind carries, and what that does to a body, is
## the pair's own: it hands in `on_body` (fighter, way, k, dt, gust), called every step a body stands in it, and `on_front` (point, gust),
## called at every stride of a gust's head over the floor.
const UP := Vector3.UP
var cast: Node3D
var gusts: Array = []                # {from, dir, half, far, t, blow, k, ring, gone, n}
var mps := 13.0
var stride := 0.5
var shot_mps2 := 0.0                 # what it takes from a shot that flies against it
var shot_kg := 1.0
var on_body: Callable
var on_front: Callable
var over_cover := false              # a front that climbs what stands in its way
var _n := 0


func _init(owner: Node3D, speed: float) -> void:
	cast = owner
	mps = speed


func blow(from: Vector3, dir: Vector3, half_deg: float, far: float, secs: float, k := 1.0) -> Dictionary:
	_n += 1
	var g := {"from": from, "dir": dir.normalized(), "half": deg_to_rad(half_deg), "far": far, "t": 0.0, "blow": secs, "k": k, "ring": half_deg >= 180.0, "gone": 0.0, "n": _n, "met": {}}
	gusts.append(g)
	return g


## It stops at its source; what is already in the air goes on.
func still(g: Dictionary) -> void:
	g.blow = minf(float(g.blow), float(g.t))


func head(g: Dictionary) -> float:
	return minf(float(g.t) * mps, float(g.far))


func tail(g: Dictionary) -> float:
	return maxf(0.0, (float(g.t) - float(g.blow)) * mps)


## How hard gust `g` blows at `at` (0..1), and which way: [k, way].
func at(g: Dictionary, p: Vector3) -> Array:
	var d := p - (g.from as Vector3)
	if g.ring:
		if absf(d.y) > 1.5:
			return [0.0, UP]
		d = d.slide(UP)
	var far := d.length()
	var way := d / maxf(0.01, far)
	if far > float(g.far) or far > float(g.t) * mps or far < tail(g) - 0.3 or (not g.ring and far > 0.6 and way.angle_to(g.dir) > float(g.half)):
		return [0.0, way]
	return [float(g.k) * lerpf(1.0, 0.55, far / float(g.far)), way if g.ring else (way + (g.dir as Vector3)).normalized()]


## The wind of all of them at `p`: the strongest.
func felt(p: Vector3) -> Array:
	var best := [0.0, UP, null]
	for g: Dictionary in gusts:
		var w := at(g, p)
		if float(w[0]) > float(best[0]):
			best = [w[0], w[1], g]
	return best


func step(dt: float) -> void:
	for g: Dictionary in gusts:
		g.t = float(g.t) + dt
		if on_body.is_valid():
			for f: Fighter in cast.others():
				var p := f.torso.global_position
				var w := [0.0, UP]
				for q: Vector3 in cast.meets_at(f, g.from, g.dir, float(g.far)):
					if float(w[0]) <= 0.0:
						p = q
						w = at(g, q)
				if float(w[0]) > 0.0 and cast.sees(g.from, p) and not cast.warded(f, w[1], p, cast.spec.subject):
					on_body.call(f, w[1], float(w[0]), dt, g)
		if shot_mps2 > 0.0:
			_shots(g, dt)
		if on_front.is_valid():
			while float(g.gone) + stride <= head(g):
				g.gone = float(g.gone) + stride
				for p: Vector3 in front(g, float(g.gone)):
					on_front.call(p, g)
	gusts = gusts.filter(func(g): return tail(g) < float(g.far))


## Points across the head of a gust, `r` metres out: one in a narrow cone, more in a wide one, all round in a ring.
func front(g: Dictionary, r: float) -> Array:
	var out := []
	if g.ring:
		var n := maxi(6, int(TAU * r / 0.8))
		for i in n:
			out.append((g.from as Vector3) + Vector3(cos(TAU * i / n), 0, sin(TAU * i / n)) * r)
	else:
		var flat := (g.dir as Vector3).slide(UP).normalized()
		var wide := tan(float(g.half)) * r
		var n := maxi(1, int(wide * 2.0 / 0.8))
		for i in n:
			var side := 0.0 if n == 1 else lerpf(-wide, wide, (i + 0.5) / n)
			out.append((g.from as Vector3) + (flat if not g.has("aimed") else g.dir as Vector3) * r + flat.cross(UP) * side)
	return out


func _shots(g: Dictionary, dt: float) -> void:
	for p: SolidPieces.Piece in cast.court.solid.live():
		if p.in_flight() and p.caster != cast.source:
			var w := at(g, p.pos)
			if float(w[0]) > 0.0:
				p.vel += (w[1] as Vector3) * shot_mps2 * float(w[0]) * dt * minf(1.0, shot_kg / maxf(0.2, p.mass_kg))
				if not p.has_meta(&"blown"):
					p.set_meta(&"blown", true)
					cast.note("blown_shot", p.pos)
