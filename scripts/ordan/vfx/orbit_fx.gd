class_name OrbitFx
extends RefCounted
## The ORBIT form (bible 4.9; DESIGN "שלוש צורות חדשות", מסלול): 3-5 bodies of the school circling the caster at chest
## height, each intercepting one hostile missile or striking one foe who comes near: an active defence around, never a pane
## in front (the Ward is the pane).
##   Gather    N-8..N        the glyph collapses into the tip and motes spiral in (it is not shot: no orb, no fuse)
##   Release   N             a pinpoint at the tip; the bodies leave it one by one (4 frames apart) and arc out to their
##                           slots on the circle in 14 frames; a faint guide ring of the school's edge shows the circle once
##   Circle    8 s           1 turn a second (earth x0.7), each body its school's charged-orb look at fist size, a short arc
##                           trail behind it; the circle follows the caster
##   Intercept               (intercept()) the nearest body darts to the missile's path in 6 frames and they meet: the
##                           body's burst at half a bolt's, the missile's own impact there (stopped) or, for air, the
##                           missile turned up and over the caster; the rest close the gap
##   Strike                  (strike()) a body breaks off at whoever came within 0.6 m and lands as a small bolt of the
##                           school (its impact, hitstop and the hit through the damage path)
##   Expire     24 frames    each body leaves by its school's law where it is (fire gutters to smoke, water falls, earth
##                           drops, air unwinds, ice melts to glints, telekinesis lets its stones fall)
## Per school (2.2): fire fist-sized fireballs; water wobbling dripping globes; earth stone blocks stepping 90 degrees, slow;
## air small whirlwinds (the open 3 arms, never a ring); ice shards pointing the way they turn; telekinesis lifted stones
## (real debris in play) each hung in a violet rim.
## The circle's centre: fx's meta "nf_centre" (a Callable -> Vector3, the caster's chest), else under the wand.
## Every number: data/vfx_new_forms.json ("nf.orbit.*", "nf.rule.orbit").

const FPS := 60.0

var fx: SpellFx
var school := "fire"
var state := "gather"               # gather, forming, circling, expired, gone
var bodies: Array = []              # {state, k (slot order), born_f, shape, rb, from, at, off, off_to, off_f, dart_f, dart_to, kind, cb, missile}
var guide: VoxelShape = null
var n_bodies := 3
var R := 1.2
var body_m := 0.2
var turn_k := 1.0
var form_f := -1
var expire_f := -1
var peak := {"cubes": 0, "shapes": 0, "ribbons": 0}
var intercepts := 0
var strikes := 0
var _light := -1
var _diverted: Array = []           # {shape, rb, p, vel, age, school, body_m}
var _end_f := -1
var _crest := []


func _init(owner: SpellFx) -> void:
	fx = owner
	school = fx.school
	var ru: Dictionary = NfData.dict("nf.rule.orbit")
	n_bodies = int((ru.bodies as Array)[clampi(int(fx.get_meta("nf_copies", 0)), 0, 2)])
	R = float((ru.ring_radius_m as Array)[fx.size])
	body_m = NfData.by_size("nf.orbit.body_m", fx.size) * pow(fx.charge, 0.25)
	turn_k = float((NfData.dict("nf.rule.school_orbit_turn") as Dictionary).get(school, 1.0))


func centre() -> Vector3:
	var c: Variant = fx.get_meta("nf_centre") if fx.has_meta("nf_centre") else null
	if c is Callable and (c as Callable).is_valid():
		var v: Variant = (c as Callable).call()
		if v is Vector3:
			return v
	var tp := fx.tip()
	return Vector3(tp.x, fx.director.floor_y + float(NfData.dict("nf.rule.orbit").height_m), tp.z) - fx.aim * 0.3


func _angle(off: float) -> float:
	return off + TAU * float(NfData.dict("nf.rule.orbit").rev_per_s) * turn_k * fx.t


func slot_pos(off: float) -> Vector3:
	var a := _angle(off)
	var c := centre()
	return c + Vector3(cos(a) * R, sin(a * 2.0 + 0.7) * 0.04, sin(a) * R)


func alive() -> Array:
	return bodies.filter(func(b: Dictionary) -> bool: return String(b.state) in ["fly", "circle"])


# ------------------------------------------------------------------------------------------------ the beats

func frame(k: int) -> void:
	var fd: Dictionary = NfData.dict("nf.orbit.form")
	if k == 1:
		fx._spawn("gather", "gather", fx.orb_pos(), fx.aim, 1.0, "")
	if k == fx.fire_f:
		_release()
	if state == "forming":
		for b: Dictionary in bodies:
			if String(b.state) == "wait" and k >= int(b.born_f):
				b.state = "fly"
				b.from = fx.tip()
				fx._spawn(school + ".release", "emerge%d" % int(b.k), fx.tip(), Vector3.UP, fx.mult * 0.2, "")
			if String(b.state) == "fly" and k >= int(b.born_f) + int(fd.fly_frames):
				b.state = "circle"
		if bodies.all(func(b: Dictionary) -> bool: return String(b.state) == "circle"):
			state = "circling"
			form_f = k
			fx.mark_beat("form")
			expire_f = k + int(float(NfData.dict("nf.rule.orbit").duration_s) * FPS)
	if state == "circling" and k == form_f + 30:
		fx.mark_beat("circle")
	for b: Dictionary in bodies:
		if String(b.state) == "dart" and k >= int(b.dart_f) + int(b.dart_n):
			_arrive(b)
	if state == "circling" and (k >= expire_f or alive().is_empty() and bodies.all(func(b: Dictionary) -> bool: return String(b.state) == "gone")):
		_expire()
	if _end_f > 0 and k >= _end_f:
		_gone()


func _release() -> void:
	fx.mark_beat("release")
	fx.phase = "travel"
	state = "forming"
	var at := fx.tip()
	fx._cue("release", at)
	var pin := VoxelShape.new()
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var cubes := []
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * 0.06, v):
		cubes.append(VoxelShape.cube(p, v, fx.pal.color(school, "core"), 2.2, 0.0))
	pin.set_cubes(cubes)
	pin.position = at
	fx.add_child(pin)
	fx._part(pin, "flash", 3.0 / FPS, {})
	var fd: Dictionary = NfData.dict("nf.orbit.form")
	if school == "ice" and fx.view == "caster" and fx.has_meta(&"caster_fighter"):
		_crest = _frost_crest()
	for i in n_bodies:
		var s := VoxelShape.new()
		s.name = "OrbitBody%d" % i
		fx.add_child(s)
		var rb := FxRibbon.make(school, float(fd.trail_w), fx.id + 10 + i)
		rb.keep_s = float(fd.trail_keep_s)
		if not _crest.is_empty():
			s.set_cubes(_crest)
			rb.width = body_m * 0.72
			rb.keep_s = minf(0.26, 0.86 / n_bodies)
			rb.max_points = 36
			rb.taper = 0.82
			rb.set_energy(1.0)
		fx.add_child(rb)
		var off := TAU * float(i) / float(n_bodies)
		bodies.append({"state": "wait", "k": i, "born_f": fx.fire_f + i * int(fd.stagger_frames), "shape": s, "rb": rb, "from": at, "at": at,
			"off": off, "off_from": off, "off_to": off, "off_f": -1000, "dart_f": -1, "dart_n": 1, "dart_to": at, "kind": "", "cb": Callable(), "missile": null})
	guide = VoxelShape.new()
	guide.name = "OrbitGuide"
	fx.add_child(guide)
	var li: Dictionary = VfxData.school(school, "light")
	if fx._light > 0:
		fx.director.lights.release(fx._light)
		fx._light = -1
	_light = fx.director.lights.request("travel", fx.pal.color(school, "light"), float(li.energy) * 0.6, float(li.range), centre())
	if fx.view == "caster":
		fx.director.feel.release_kick(fx.size, fx.charge, true)


## A hostile missile is coming (bible 4.9 Intercept): the nearest circling body darts to meet it where it will be in the
## dart's frames, and they meet on that frame. Returns false when no body is left.
func intercept(m: SpellFx) -> bool:
	var ic: Dictionary = NfData.dict("nf.orbit.intercept")
	var n_ := int(ic.dart_frames)
	var p := _missile_pos(m, n_)
	var b := _nearest(p)
	if b.is_empty():
		return false
	b.state = "dart"
	b.kind = "intercept"
	b.dart_f = fx.f
	b.dart_n = n_
	b.from = b.at
	b.dart_to = p
	b.missile = m
	if school != "air":
		# (blocked: the missile's own impact plays where they meet, on that very frame)
		m.to = p
		m.normal = (b.at - p).normalized()
		m.surface = "none"
		m.impact_f = m.f + n_
		m.on_impact = Callable()
	_respace()
	return true


## A foe came within reach (bible 4.9 Strike): a body breaks off at `target_fn()` (re-read every frame, he moves) and lands as
## a small bolt; `on_hit(fx, point, normal, J)` is the real blow (the damage path).
func strike(target_fn: Callable, on_hit: Callable) -> bool:
	var sd: Dictionary = NfData.dict("nf.orbit.strike")
	var tp: Vector3 = target_fn.call()
	var b := _nearest(tp)
	if b.is_empty():
		return false
	b.state = "dart"
	b.kind = "strike"
	b.dart_f = fx.f
	b.dart_n = int(sd.dart_frames)
	b.from = b.at
	b.dart_to = tp
	b.cb = on_hit
	b["target_fn"] = target_fn
	_respace()
	return true


## A physical court already knows which missile crossed the ring and where.
## Do not redirect its renderer or schedule a second blow. For a strike,
## SolidPieces takes over the actual shard, including contact and the Ward.
func spend_body(b: Dictionary, at: Vector3, physical_strike: bool) -> void:
	if physical_strike:
		b.state = "gone"
		_kill(b.shape)
		fx._part(b.rb, "fade", 0.2, {})
		strikes += 1
		fx.mark_beat("strike")
	else:
		b.state = "dart"
		b.kind = "intercept"
		b.dart_f = fx.f
		b.dart_n = int(NfData.dict("nf.orbit.intercept").dart_frames)
		b.from = b.at
		b.dart_to = at
	_respace()


func _missile_pos(m: SpellFx, ahead: int) -> Vector3:
	var tt := m.t + float(ahead) / FPS
	var u := clampf((tt - float(m.fire_f) / FPS) * m.speed / maxf((m.to - m.from).length(), 0.01), 0.0, 1.0)
	return m.orb_pos().lerp(m.to, u)


func _nearest(p: Vector3) -> Dictionary:
	var best := {}
	var bd := INF
	for b: Dictionary in bodies:
		if String(b.state) != "circle":
			continue
		var d := (b.at as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = b
	return best


## The bodies left close the gap: their slots ease to even spacing over 12 frames.
func _respace() -> void:
	var left := bodies.filter(func(b: Dictionary) -> bool: return String(b.state) == "circle")
	if left.is_empty():
		return
	var base := float(left[0].off)
	for i in left.size():
		var b: Dictionary = left[i]
		b.off_from = _off_now(b)
		b.off_to = base + TAU * float(i) / float(left.size())
		# (never the long way round)
		while float(b.off_to) - float(b.off_from) > PI:
			b.off_to = float(b.off_to) - TAU
		while float(b.off_to) - float(b.off_from) < -PI:
			b.off_to = float(b.off_to) + TAU
		b.off_f = fx.f


func _off_now(b: Dictionary) -> float:
	var u := clampf((float(fx.f) - float(b.off_f)) / float(NfData.dict("nf.orbit.strike").respace_frames), 0.0, 1.0)
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	return lerpf(float(b.off_from), float(b.off_to), e)


func _arrive(b: Dictionary) -> void:
	var p: Vector3 = b.dart_to
	b.state = "gone"
	_kill(b.shape)
	fx._part(b.rb, "fade", 0.2, {})
	if String(b.kind) == "intercept":
		intercepts += 1
		fx.mark_beat("intercept")
		var ic: Dictionary = NfData.dict("nf.orbit.intercept")
		var m: SpellFx = b.missile if b.missile != null and is_instance_valid(b.missile) else null
		var nrm := (-(m.aim) if m != null else Vector3.UP)
		_burst(p, nrm, float(ic.burst_k), "intercept%d" % intercepts)
		if school == "air" and m != null:
			_divert(m, p)
	else:
		strikes += 1
		fx.mark_beat("strike")
		var sd: Dictionary = NfData.dict("nf.orbit.strike")
		var nrm := ((b.from as Vector3) - p).normalized()
		var hit := fx.director.play({"school": school, "form": "hit", "size": 0, "charge": fx.charge, "from": b.from, "to": p, "normal": nrm,
			"surface": "body", "k": float(sd.burst_k), "id": fx.id * 16 + 1000 + strikes, "on_impact": b.cb, "view": fx.view})
		hit.J = hit.J * float(sd.burst_k) * 2.0


func _burst(p: Vector3, nrm: Vector3, k: float, beat: String) -> void:
	var hi := VoxelShape.new()
	fx.add_child(hi)
	var hb := SpellFx._basis_up(nrm)
	fx._part(hi, "hero", HeroFx.life(school, "impact") / FPS, {"beat": "impact", "at": p, "basis": hb, "k": fx.hero_k * k,
		"seed": VfxSeed.of(fx.id, beat), "up": hb.inverse() * Vector3.UP, "surface": "none"})
	fx._spawn(school + ".impact", beat, p, nrm, fx.mult * k, "")
	fx._impact_school_extras(p, nrm, k)
	fx._cue("impact", p)
	var li: Dictionary = VfxData.school(school, "light")
	fx.director.lights.request("impact", fx.pal.color(school, "light"), float(li.energy) * 1.5, float(li.range) * 0.8, p)
	fx.director.feel.impact_near(1, fx.director.eye_pos().distance_to(p))


## Air turns a missile up and over the caster (DESIGN forms.orbit air: deflect): the missile's own body, light and trail stop
## here and it never strikes; this draws it carried on, climbing, for 0.6 s.
func _divert(m: SpellFx, p: Vector3) -> void:
	var s := VoxelShape.new()
	fx.add_child(s)
	var rb := FxRibbon.make(m.school, -1.0, m.id + 3)
	fx.add_child(rb)
	var dir := (m.aim + Vector3.UP * 1.6).normalized()
	_diverted.append({"shape": s, "rb": rb, "p": p, "vel": dir * m.speed * 0.8, "age": 0.0, "school": m.school, "body_m": m.body_m, "id": m.id})
	for nd: Node in [m._body, m._lens]:
		_kill(nd)
	m._body = null
	m._lens = null
	m._stop_follow("body")
	if m._light > 0:
		m.director.lights.release(m._light)
		m._light = -1
	m.impact_f = -1
	m.phase = "tail"
	m.end_f = m.f + 40


func _expire() -> void:
	state = "expired"
	fx.mark_beat("expire")
	for b: Dictionary in bodies:
		if String(b.state) in ["circle", "fly"]:
			b.state = "leaving"
			b.leave_f = fx.f
			fx._spawn(school + ".tail", "leave%d" % int(b.k), b.at, Vector3.UP, fx.mult * 0.3, "")
	_end_f = fx.f + int(NfData.dict("nf.orbit.expire").frames) + 30
	if _light > 0:
		fx.director.lights.release(_light)
		_light = -1


func _gone() -> void:
	state = "gone"
	_end_f = -1
	for b: Dictionary in bodies:
		_kill(b.shape)
		_kill(b.rb)
	bodies.clear()
	_kill(guide)
	guide = null
	for d: Dictionary in _diverted:
		_kill(d.shape)
		_kill(d.rb)
	_diverted.clear()
	fx.end_f = fx.f + 1


func dispose() -> void:
	if _light > 0 and is_instance_valid(fx.director):
		fx.director.lights.release(_light)
		_light = -1


# ------------------------------------------------------------------------------------------------ every render frame

func update(eye: Vector3, dt: float) -> void:
	var ff := fx.t * FPS
	var fd: Dictionary = NfData.dict("nf.orbit.form")
	var step := int(floorf(fx.t * VfxData.f("vfx.texture_step_hz")))
	var cubes_total := 0
	var shapes := 0
	var ribbons := 0
	for b: Dictionary in bodies:
		var s: VoxelShape = b.shape if b.shape != null and is_instance_valid(b.shape) else null
		var st := String(b.state)
		var p: Vector3 = b.at
		var e := 1.0
		var sc_k := 1.0
		match st:
			"wait":
				if s != null:
					s.visible = false
				continue
			"fly":
				var u := clampf((ff - float(b.born_f)) / float(fd.fly_frames), 0.0, 1.0)
				var ee := 1.0 - (1.0 - u) * (1.0 - u) * (1.0 - u)
				var to := slot_pos(float(b.off))
				var a: Vector3 = b.from
				var ctrl := a.lerp(to, 0.5) + Vector3.UP * 0.45
				p = a.lerp(ctrl, ee).lerp(ctrl.lerp(to, ee), ee)
				sc_k = 0.4 + 0.6 * ee
			"circle":
				p = slot_pos(_off_now(b))
			"dart":
				var u := clampf((ff - float(b.dart_f)) / float(b.dart_n), 0.0, 1.0)
				if String(b.kind) == "strike" and (b.target_fn as Callable).is_valid():
					b.dart_to = (b.target_fn as Callable).call()
				p = (b.from as Vector3).lerp(b.dart_to, u * u)
			"leaving":
				var u := clampf((ff - float(b.leave_f)) / float(NfData.dict("nf.orbit.expire").frames), 0.0, 1.0)
				p = _leave_pos(b, u)
				e = 1.0 - u
				sc_k = 1.0 - 0.5 * u if school in ["earth", "water", "telekinesis"] else 1.0
			_:
				continue
		b.at = p
		if s == null:
			continue
		s.visible = true
		if _crest.is_empty():
			s.set_cubes(body_cubes(school, body_m, step, fx.id * 8 + int(b.k), fx.pal))
		var tangent := Vector3(-sin(_angle(float(b.off))), 0.0, cos(_angle(float(b.off))))
		var basis := Basis.IDENTITY
		match school:
			"ice":
				basis = SpellFx._basis_fwd(tangent)
			"air":
				basis = SpellFx._basis_fwd((p - centre()).normalized() if (p - centre()).length() > 0.01 else Vector3.FORWARD) * Basis(Vector3.BACK, fx.t * TAU * 1.5)
			"earth":
				basis = Basis(Vector3.RIGHT, PI * 0.5 * floorf(ff / 8.0)) * Basis(Vector3.UP, PI * 0.5 * floorf(ff / 13.0))
		if st == "dart":
			basis = SpellFx._basis_fwd(((b.dart_to as Vector3) - p).normalized() if ((b.dart_to as Vector3) - p).length() > 0.01 else tangent) if school == "ice" else basis
		s.transform = Transform3D(basis.scaled(Vector3.ONE * maxf(sc_k, 0.01)), p)
		s.set_fade(clampf(e, 0.0, 1.0), fx.dim * float(NfData.school("nf.orbit.energy", school)))
		cubes_total += s.count
		shapes += 1
		var rb: FxRibbon = b.rb
		if rb != null and is_instance_valid(rb):
			if st != "leaving":
				rb.push(p, fx.t)
			else:
				rb.age_out(fx.t)
			rb.rebuild(eye)
			rb.set_fade(fx.dim * clampf(e, 0.0, 1.0))
			ribbons += 1
	# The guide ring: once, while the bodies take their places.
	if guide != null:
		var gu := (ff - float(fx.fire_f)) / float(fd.guide_frames)
		if gu >= 1.0:
			_kill(guide)
			guide = null
		else:
			var v := float(VfxData.arr("vfx.voxel_m")[0])
			var cubes := []
			var nseg := int(TAU * R / (v * 2.0))
			var gap := float(fd.air_guide_gap) if school == "air" else 0.0
			for k in nseg:
				# (dotted; air's guide is three open arcs, never a closed circle: bible 2.2)
				if k % 2 == 1 or fposmod(float(k) / float(nseg) * 3.0, 1.0) < gap:
					continue
				var a := TAU * float(k) / float(nseg)
				cubes.append(VoxelShape.cube(Vector3(cos(a) * R, 0.0, sin(a) * R), v, fx.pal.color(school, "edge"), float(fd.guide_energy), 0.0))
			guide.set_cubes(cubes)
			guide.position = centre()
			guide.set_fade(clampf(1.0 - absf(gu * 2.0 - 1.0) * 1.0, 0.0, 1.0) if gu > 0.0 else 0.0, fx.dim)
			cubes_total += cubes.size()
			shapes += 1
	for d: Dictionary in _diverted.duplicate():
		d.age = float(d.age) + dt
		var ic: Dictionary = NfData.dict("nf.orbit.intercept")
		d.vel = (d.vel as Vector3) + Vector3(0, -float(ic.divert_fall), 0) * dt
		d.p = (d.p as Vector3) + (d.vel as Vector3) * dt
		var s: VoxelShape = d.shape
		s.set_cubes(VoxelShape.body(String(d.school), float(d.body_m), "travel", VfxSeed.rng(int(d.id), "div", step), fx.pal))
		s.transform = Transform3D(SpellFx._basis_fwd((d.vel as Vector3).normalized()), d.p)
		var fade := clampf(1.0 - float(d.age) / float(ic.divert_s), 0.0, 1.0)
		s.set_fade(fade, fx.dim)
		var rb: FxRibbon = d.rb
		rb.push(d.p, fx.t)
		rb.rebuild(eye)
		rb.set_fade(fade)
		if float(d.age) > float(ic.divert_s):
			_kill(s)
			_kill(rb)
			_diverted.erase(d)
	peak.cubes = maxi(int(peak.cubes), cubes_total)
	peak.shapes = maxi(int(peak.shapes), shapes)
	peak.ribbons = maxi(int(peak.ribbons), ribbons)
	if _light > 0:
		# (the circle's light rides with the leading body, part way in, so the orbit lights its caster as it turns)
		var al := alive()
		var lp := centre()
		if al.size() > 0:
			lp = ((al[0] as Dictionary).at as Vector3).lerp(lp, float(fd.light_in))
		fx.director.lights.move(_light, lp)


## Where a leaving body is, `u` through its leaving (bible 4.9 Expire: by its school's law).
func _leave_pos(b: Dictionary, u: float) -> Vector3:
	var p: Vector3 = slot_pos(float(b.off))
	var tt := u * float(NfData.dict("nf.orbit.expire").frames) / FPS
	match school:
		"fire":
			return p + Vector3.UP * 0.6 * tt
		"water":
			return p + Vector3.DOWN * 4.9 * tt * tt
		"earth":
			return Vector3(p.x, maxf(fx.director.floor_y + 0.1, p.y - 6.0 * tt * tt), p.z)
		"air":
			return p + (p - centre()).normalized() * 1.2 * tt
		"ice":
			return p + Vector3.DOWN * 0.3 * tt
	return p + Vector3.DOWN * 3.0 * maxf(0.0, tt - 0.15) * maxf(0.0, tt - 0.15)


## The player's ring passes across the bottom of the follow camera. A
## swept crystal crest with a dark keel and two pale facets stays legible
## there even when the needle points straight toward the camera. Bake one
## skin per ring. The free-flying shard keeps its original solid geometry.
func _frost_crest() -> Array:
	var out := []
	var v := clampf(body_m * 0.15, 0.026, 0.035)
	var edge := fx.pal.color("ice", "edge")
	var deep := fx.pal.color("ice", "matter")
	var cyan := fx.pal.color("ice", "body")
	var frost := fx.pal.color("ice", "accent")
	var star := fx.pal.color("ice", "core")
	# Side profile, tip to tail. The two steps behind the high ridge leave
	# a fork in silhouette. Only the outermost faces are drawn.
	var upper := [0, 1, 1, 2, 2, 3, 3, 4, 5, 6, 7, 8, 2, 3, 4]
	var lower := [0, 0,-1,-1,-2,-2,-3,-3,-3,-2,-1, 0, 1, 2, 4]
	for i in upper.size():
		var z := i - 8
		var top := int(upper[i])
		var bottom := int(lower[i])
		for y in range(bottom, top + 1):
			var span := mini(3, mini(top - y, y - bottom))
			for x in range(-span, span + 1):
				if absi(x) != span and y != top and y != bottom and i != 11:
					continue
				var tint := edge if y <= bottom + 1 else deep
				if y >= 0:
					tint = cyan if y < top - 1 else frost
				if y == maxi(0, z + 1):
					tint = edge
				if y == top and i < 8:
					tint = cyan
				var glint := (i == 0 or i == 11) and y == top
				if glint:
					tint = star
				out.append(VoxelShape.cube(Vector3(x, y, z) * v, v, tint,
					1.4 if glint else (0.65 if y > 0 else 0.38), 0.0 if glint else 1.0, 0.75))
	# Chips lift from the wake and taper away. These are part of the
	# same two MultiMeshes, with no extra lights, emitters or timers.
	for i in 5:
		var p := Vector3(1 if i % 2 else -1, 3 + (i * 3) % 7, 7 + i * 2)
		out.append(VoxelShape.cube(p * v, v * (1.0 - 0.12 * i), frost if i % 2 else cyan, 0.85, 0.0))
	return out


## One body's cubes (bible 4.9, per school), local, re-rolled at 15 Hz.
static func body_cubes(sc: String, size_m: float, step: int, seed_: int, pal: VfxPalette) -> Array:
	var rng := VfxSeed.rng(seed_, "orbit_body", step)
	match sc:
		"ice":
			return VoxelShape.body("ice", size_m * 0.8, "travel", rng, pal)
		"telekinesis":
			# a lifted stone (real debris in play) hung in a violet rim with a dark heart under it
			var out := []
			var v := float(VfxData.arr("vfx.voxel_m")[1]) * 0.5
			var r := RandomNumberGenerator.new()
			r.seed = seed_
			var ts: Dictionary = NfData.dict("nf.orbit.tk_stone")
			var cols: Array = (ts.colors as Array).map(func(h: Variant) -> Color: return Color.html(String(h)))
			var ext := _v3k(ts.extents_k) * size_m
			for p: Vector3 in VoxelShape.shell_cells(ext, v):
				out.append(VoxelShape.cube(p, v, cols[r.randi_range(0, cols.size() - 1)], 0.0, 1.0))
			var tk := VoxelShape.body("telekinesis", size_m * 1.25, "orb", rng, pal)
			for c: Array in tk:
				var c2: Array = c.duplicate()
				var q: Vector3 = c[0]
				c2[0] = Vector3(q.x, q.z, q.y)   # (the rim laid flat round the stone: a ring under and round it)
				out.append(c2)
			return out
	return VoxelShape.body(sc, size_m, "orb", rng, pal)


static func _v3k(a: Variant) -> Vector3:
	var v: Array = a
	return Vector3(float(v[0]), float(v[1]), float(v[2]))


## Frees a node of this form's if it is still there (a part may have freed it already).
static func _kill(nd: Variant) -> void:
	if nd != null and is_instance_valid(nd) and nd is Node:
		SpellFx._free(nd as Node)
