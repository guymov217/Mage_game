class_name SpellContact
extends RefCounted
## EVERY SPELL IS PHYSICAL (Guy's order, 20 Dec; CLAUDE.md; docs/tech/spell_physics.md section 3). The ONE contact law of
## every spell of every school and form against every surface: a wizard's part, a wall, a prop, a Breakable, the Ward, another
## spell. Pure (no nodes, no physics queries): the sweep finds the contact (SolidPieces), this decides
##   1. how much momentum goes into the struck thing, as a vector J (Knockback, Breakable.struck, a prop's impulse, the Ward);
##   2. what happens to the spell (its class's verb: stop, lodge, crown, glance, scatter, reflect, grip...); the class action
##      (lightning's arc, sound's ripple, psychic's echo, air's streams) takes its share of the INCOMING momentum first (C4);
##   3. where the rest goes: the relative velocity mirrored over the struck surface's smooth normal, scaled by restitution
##      and friction, slowed by what it gave away, carried by the struck point's motion (section 3.1 step 6: derived from
##      conservation, so it holds exactly);
##   4. the scatter: count from the incoming momentum, speed from the closing speed, a cone widened by the surface's hardness,
##      narrowed at a graze, around the mirror (a crown sprays in the surface's plane) - a seeded CPU plan (M1).
## A wizard's part is M infinite in the law (C3): Knockback alone moves his body. Reduced mass only for props, severed parts
## and spell vs spell. Every number: data/spell_physics.json (classes, surfaces, classes_rules, body_normals) and
## data/tuning.json spell_physics.*. tools/spell_physics_table.gd generates the doc's tables from this very law.

const DATA := "res://data/spell_physics.json"

static var _d: Dictionary = {}


## The grammar's momentum of a clean, standing cast of `school` as `form` (size 0..2, charge >= 1): SpellSpec.extra.momentum
## (Grammar.compose: one source of momentum). Presentation and probes use it when no executor hands the SpellSpec's own.
static func momentum(school: String, form: String, size := 1, charge := 1.0) -> float:
	var spec := spec_of(school, form, size, charge)
	return float(Grammar.extras(spec).get("momentum", 0.0)) if spec != null else 0.0


static func spec_of(school: String, form: String, size := 1, charge := 1.0) -> SpellSpec:
	var g := RecognitionResult.Glyph.new()
	g.symbol = "M"
	g.school = school
	g.confidence = 0.8
	var r := RecognitionResult.new()
	r.glyphs.append(g)
	r.ending = form
	r.size_class = clampi(size, 0, 2)
	r.size_ratio = [0.1, 0.25, 0.45][r.size_class]
	r.speed_class = RecognitionResult.Speed.MEDIUM
	r.speed = 1.6
	var cmax := Tuning.f("casting.charge_power_max")
	r.charge_s = clampf((charge - 1.0) / maxf(cmax - 1.0, 1e-6), 0.0, 1.0) * Tuning.f("casting.full_charge_s")
	r.duration_s = 0.6 + r.charge_s
	r.quality = RecognitionResult.Quality.CLEAN
	r.accuracy = 0.8
	r.perfect = false
	return Grammar.compose(r, CastContext.new())


## One resolved contact (section 3: `{kind, J, m_r, w_out, v_out, cone_deg, n_spray, spray_speed, live, q}`).
class Result:
	extends RefCounted
	var ok := false
	var cls := ""
	var surface := ""
	var kind := ""                   # stop | crown | scatter | glance | reflect (light off a shiny surface) | none (moving apart)
	var J := Vector3.ZERO            # momentum into the struck thing (N s)
	var Jn := 0.0
	var Jt := 0.0
	var m := 0.0                     # the spell's mass at the contact (kg)
	var m_eff := 0.0                 # after the class action's share left (kg)
	var m_r := 0.0                   # the share that rebounds
	var w := Vector3.ZERO            # relative velocity before (spell minus struck point)
	var w_out := Vector3.ZERO        # relative velocity of the remainder after
	var v_out := Vector3.ZERO        # world velocity of the remainder after
	var u := Vector3.ZERO            # the struck point's velocity (clamped)
	var n := Vector3.UP              # the smooth normal, out of the struck surface
	var alpha := 0.0                 # incidence (0 head-on, 90 full graze)
	var s := 0.0                     # graze smoothstep 0..1
	var an := 0.0                    # |w_n|
	var p_in := 0.0                  # incoming momentum m |w|
	var q := 0.0                     # the class action's share of the incoming momentum (0: none or no target)
	var e := 0.0
	var friction := 0.0
	var cone_deg := 0.0
	var n_spray := 0
	var spray_speed := 0.0
	var live := false                # the remainder is a live body (it can strike again)
	var axis := Vector3.UP           # the scatter's axis (the mirror; a crown's: the normal, sprayed in the plane)

	func share() -> float:
		return J.length() / maxf(p_in, 1e-6)


# ------------------------------------------------------------------------------------------------ data

static func data() -> Dictionary:
	if _d.is_empty():
		var fa := FileAccess.open(DATA, FileAccess.READ)
		if fa == null:
			push_error("SpellContact: %s missing" % DATA)
			return {}
		var parsed: Variant = JSON.parse_string(fa.get_as_text())
		if parsed is Dictionary:
			_d = parsed
	return _d


static func t(key: String) -> float:
	return Tuning.f("spell_physics." + key)


static func ta(key: String) -> Array:
	return Tuning.arr("spell_physics." + key)


## The matter class of a school (data schools.<id>.class; borrow: chaos and alchemy borrow another's).
static func class_of(school: String) -> String:
	return String(((data().get("schools", {}) as Dictionary).get(school, {}) as Dictionary).get("class", "stone"))


## A class's entry; borrow takes `borrowed` (the rolled or made material's class), stone when none is given.
static func klass(cls: String) -> Dictionary:
	var c: Dictionary = (data().get("classes", {}) as Dictionary).get(cls, {})
	if cls == "borrow" or c.is_empty() or c.get("hardness") == null:
		return (data().classes as Dictionary).get("stone", {})
	return c


static func surface(id: String) -> Dictionary:
	var s: Dictionary = (data().get("surfaces", {}) as Dictionary).get(id, {})
	return s if not s.is_empty() else (data().surfaces as Dictionary).get("stone", {})


static func classes() -> Array:
	return (data().get("classes", {}) as Dictionary).keys()


static func is_energy(cls: String) -> bool:
	return cls in ["plasma", "light", "electric", "gust", "field", "wave", "mind", "shade", "force", "temporal", "phantom"]


## A class's numeric field (0 when the class has none).
static func cf(cls: String, key: String, def := 0.0) -> float:
	var v: Variant = klass(cls).get(key, def)
	return float(v) if (v is float or v is int) else def


static func spray_of(cls: String) -> Dictionary:
	var sp: Variant = klass(cls).get("spray")
	return sp if sp is Dictionary else {}


static func _smooth(a: float, b: float, x: float) -> float:
	var u := clampf((x - a) / (b - a), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## The largest restitution the class can have against any surface (the cast cap's e_max, H8).
static func e_max(cls: String) -> float:
	if cls == "light":
		return 1.0
	var c := klass(cls)
	var best := 0.0
	for sid: String in (data().surfaces as Dictionary).keys():
		var s := surface(sid)
		if not s.has("restitution"):
			continue
		best = maxf(best, float(c.restitution) * lerpf(float(s.restitution), 1.0, float(c.get("e_own", 0.0))))
	return best


## The cast cap (2.1, H8): the primary blows of one cast never push more in total than (1 + e_max) x p.
static func cast_cap(cls: String, p: float) -> float:
	return (1.0 + e_max(cls)) * maxf(0.0, p)


## The class action's share of the incoming momentum (arc, ripple, echo, streams; 0 for none).
static func action_share(cls: String) -> float:
	var a: Variant = klass(cls).get("action")
	return float((a as Dictionary).get("share", 0.0)) if a is Dictionary else 0.0


## Does the class action always have a target (air's streams and sound's ripple), or need one found (arc, echo)?
static func action_always(cls: String) -> bool:
	var a: Variant = klass(cls).get("action")
	return a is Dictionary and String((a as Dictionary).get("needs", "")) == "always"


# ------------------------------------------------------------------------------------------------ the law

static var _ring: Array = []
static var _ri := 0


## A pooled Result (a ring of 128 reused objects, L5: nothing allocated per contact after warm-up). Read it before 128 more
## contacts are resolved, or copy what you keep.
static func _next() -> Result:
	if _ring.is_empty():
		for i in 128:
			_ring.append(Result.new())
	_ri = (_ri + 1) % _ring.size()
	var r: Result = _ring[_ri]
	r.ok = false
	r.q = 0.0
	r.live = false
	r.J = Vector3.ZERO
	r.w_out = Vector3.ZERO
	r.v_out = Vector3.ZERO
	r.n_spray = 0
	r.kind = "none"
	return r


## The law (section 3.1). `cls` the spell's matter class, `surf` the struck surface (data surfaces), `m` kg, `v` the spell's
## velocity, `u` the struck point's, `n` the smooth normal out of the struck surface, `M` the struck thing's mass in the law
## (INF: a wizard's part, a wall, a Breakable, the Ward; a prop's mass; a severed part's), `action` true when the class action
## has its target (lightning's conductor, psychic's other head; air's streams and sound's ripple always do), `count_mult` the
## size and charge's secondaries multiplier (FxRecipes.count_mult), `real_share` illusion's (phantom pushes nothing).
static func resolve(cls: String, surf: String, m: float, v: Vector3, u: Vector3, n: Vector3, M := INF, action := false, count_mult := 1.0) -> Result:
	var r := _next()
	var c := klass(cls)
	var sd := surface(surf)
	r.cls = cls
	r.surface = surf
	r.m = m
	n = n.normalized() if n.length() > 1e-6 else -v.normalized()
	r.n = n
	u = u.limit_length(t("u_max_mps"))
	r.u = u
	var w := v - u
	r.w = w
	var wn := w.dot(n)
	if wn >= 0.0 or m <= 0.0:
		r.kind = "none"   # (moving apart, or nothing: no contact)
		return r
	r.ok = true
	var an := -wn
	r.an = an
	var wt := w - wn * n
	r.alpha = rad_to_deg(acos(clampf(an / w.length(), -1.0, 1.0)))
	r.p_in = m * w.length()
	var q := 0.0
	if action or action_always(cls):
		q = action_share(cls)
	r.q = q
	var mm := m * (1.0 - q)
	r.m_eff = mm
	var sg := _smooth(t("head_on_deg"), t("graze_deg"), r.alpha)
	r.s = sg
	var e: float
	var f: float
	var absorb: float
	var shiny := false
	if cls == "light":
		var shine := float(sd.get("shine", 0.0))
		shiny = shine >= t("live_shine_min")
		var se := shine + (1.0 - shine) * _smooth(float(c.graze_deg), 90.0, r.alpha) if shiny else shine
		absorb = 1.0 - se * float(c.reflect)
		e = 1.0 if shiny else float(c.get("e_matte", 0.0))
		f = 0.0
	else:
		e = float(c.restitution) * lerpf(float(sd.get("restitution", 0.5)), 1.0, float(c.get("e_own", 0.0)))
		f = sqrt(float(c.friction) * float(sd.get("friction", 0.5)))
		absorb = float(c.absorb)
	if cls != "field":
		absorb *= lerpf(1.0, t("graze_absorb"), sg)
	r.e = e
	r.friction = f
	var ms := mm * absorb
	var mr := mm - ms
	r.m_r = mr
	var kM := 1.0 if M == INF else M / (mm + M)
	var wtl := wt.length()
	var Jn := (ms + (1.0 + e) * mr) * an * kM
	var Jt := ms * wtl * kM + minf(f * (1.0 + e) * mr * an * kM, mr * wtl * kM)
	r.Jn = Jn
	r.Jt = Jt
	var J := -n * Jn + (wt / wtl * Jt if wtl > 1e-6 else Vector3.ZERO)
	if cls == "phantom":
		J *= float(c.get("real_share", 0.0))
	r.J = J
	_after(r, mm, M)
	# The scatter: count from the INCOMING momentum (C4), speed from the remainder or the closing speed, the cone by hardness.
	var sp := spray_of(cls)
	if not sp.is_empty():
		var hard := float(sd.get("hardness", 0.5))
		r.cone_deg = minf(t("cone_max_deg"), (float(sp.get("cone_deg", 20.0)) + float(sp.get("hard_widen_deg", 0.0)) * hard) * lerpf(1.0, t("graze_narrow"), sg))
		r.n_spray = int(round(float(sp.get("n", 0)) * count_mult * pow(r.p_in / t("spray_p_ref_Ns"), t("spray_p_exp"))))
		r.spray_speed = maxf(r.w_out.length() * float(sp.get("speed_keep", 0.5)), t("crown_speed_k") * an)
	if cls == "light" and shiny and r.w_out.length() >= t("stop_mps"):
		r.kind = "reflect"
	r.live = mr * r.w_out.length() >= t("live_min_share") * r.p_in and r.w_out.length() >= t("stop_mps") and cls != "phantom" and cls != "field"
	if cls == "light":
		r.live = shiny and r.kind == "reflect"
	return r


## Step 6 and 7: the remainder's velocity from conservation (H8: m' w - J = m_r w' + m' J / M, so a capped J keeps it exact),
## its kind and the scatter's axis.
static func _after(r: Result, mm: float, M: float) -> void:
	var w_out := Vector3.ZERO
	if r.m_r > 1e-6 and r.cls != "phantom":
		var JM := Vector3.ZERO if M == INF else r.J * (mm / M)
		w_out = (mm * r.w - r.J - JM) / r.m_r
	r.w_out = w_out
	r.v_out = r.u + (Vector3.ZERO if M == INF else r.J / M) + w_out
	var wl := r.w.length()
	if r.cls == "phantom" or w_out.length() < t("stop_mps"):
		r.kind = "stop"
	elif r.alpha < t("head_on_deg") and w_out.length() < t("crown_k") * wl:
		r.kind = "crown"
	elif r.alpha > t("graze_deg"):
		r.kind = "glance"
	else:
		r.kind = "scatter"
	if r.kind == "stop" or r.kind == "crown":
		r.axis = r.n   # (a crown sprays in the surface's plane, lifted: the plan builds it about the normal)
	else:
		r.axis = r.w_out.normalized()


## Caps J at `cap` N s (the cast cap) and derives the remainder again from the identity (H8).
static func cap_J(r: Result, cap: float, M := INF) -> void:
	if r.J.length() <= cap or cap < 0.0:
		return
	r.J = r.J * (cap / maxf(r.J.length(), 1e-9))
	var kind := r.kind
	_after(r, r.m_eff, M)
	if kind == "reflect" and r.w_out.length() >= t("stop_mps"):
		r.kind = kind


# ------------------------------------------------------------------------------------------------ smooth body normals (C5)

## The smooth normal of a wizard's part at `at` (data body_normals): a capsule along the box's longest axis, radius the mean
## of the two shorter half-extents (head and hands: a sphere of the mean half-extent). Returns {n, at (projected onto the
## stand-in), r}. Pure math on the part's transform and size.
static func body_normal(xf: Transform3D, half: Vector3, nm: String, at: Vector3) -> Dictionary:
	var b := xf.basis.orthonormalized()
	var o := xf.origin
	var sphere := nm.begins_with("head") or nm.begins_with("hand")
	var long := 0
	for i in 3:
		if half[i] > half[long]:
			long = i
	var r: float
	var a := o
	var bb := o
	if sphere:
		r = (half.x + half.y + half.z) / 3.0
	else:
		r = 0.5 * (half[(long + 1) % 3] + half[(long + 2) % 3])
		var ax: Vector3 = b[long] * maxf(0.0, half[long] - r)
		a = o - ax
		bb = o + ax
	var seg := bb - a
	var k := 0.0 if seg.length_squared() < 1e-9 else clampf((at - a).dot(seg) / seg.length_squared(), 0.0, 1.0)
	var c := a + seg * k
	var d := at - c
	var n := d.normalized() if d.length() > 1e-5 else (at - o).normalized()
	if n.length() < 0.5:
		n = Vector3.UP
	return {"n": n, "at": c + n * r, "r": r}


## (The scene side, SpellPhysics.part_normal and SpellPhysics.surface_of, reads a part or a collider into these: this file stays
## pure, so the grammar and the pure suites can load it without the game's autoloads.)


# ------------------------------------------------------------------------------------------------ the scatter plan (M1)

## The seeded CPU plan of a contact's cosmetic scatter: [{dir, speed, size, life, g}], from `r` and a seed (VfxSeed.of(cast,
## "contact", index)). Directions: a cone of r.cone_deg about the mirror (a crown: in the surface's plane, lifted
## crown_lift_deg); none starts into the surface (reflected out); the struck point's velocity is added. Deterministic: the
## same result and seed give the same plan, bit for bit. Gravity: the class's gravity_k (embers rise, shadow drops).
static func spray_plan(r: Result, seed_: int, max_n := 96) -> Array:
	var out := []
	if not r.ok or r.n_spray <= 0:
		return out
	var sp := spray_of(r.cls)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var jit: Array = ta("spray_speed_jitter")
	var n := r.n
	var count := mini(r.n_spray, max_n)
	var crown := r.kind == "stop" or r.kind == "crown"
	var axis := r.axis if r.axis.length() > 0.5 else n
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := side.cross(axis).normalized()
	var th := deg_to_rad(r.cone_deg)
	var lift := deg_to_rad(t("crown_lift_deg"))
	var nside := n.cross(Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
	var nup := nside.cross(n).normalized()
	for i in count:
		var d: Vector3
		if crown:
			# (in the surface's plane, all round, lifted off it; head-on the spray rings out from the struck point)
			var a := TAU * (float(i) + rng.randf() * 0.8) / float(count)
			var el := lift * rng.randf_range(0.5, 1.5)
			d = ((nside * cos(a) + nup * sin(a)) * cos(el) + n * sin(el)).normalized()
		else:
			var a2 := rng.randf() * TAU
			var rr := th * sqrt(rng.randf())
			d = (axis * cos(rr) + (side * cos(a2) + up * sin(a2)) * sin(rr)).normalized()
		if d.dot(n) < 0.02:
			d = (d - n * (2.0 * d.dot(n) - 0.05)).normalized()   # (never into the surface: reflected out)
		var spd := r.spray_speed * rng.randf_range(float(jit[0]), float(jit[1]))
		var vel := d * spd + r.u
		out.append({"dir": d, "speed": spd, "vel": vel, "size": rng.randf_range(0.6, 1.2), "life": float(sp.get("life_s", 0.6)) * rng.randf_range(0.8, 1.2),
			"g": float(sp.get("gravity_k", 1.0))})
	return out


## The mean direction of a plan (the measured scatter axis the film and the tests draw against the mirror).
static func plan_axis(plan: Array) -> Vector3:
	var s := Vector3.ZERO
	for e: Dictionary in plan:
		s += (e.vel as Vector3)
	return s.normalized() if s.length() > 1e-6 else Vector3.ZERO


# ------------------------------------------------------------------------------------------------ the Ward (4.4)

## The Ward's durability cost of a contact of incoming momentum `p` (N s), `charge` the cast's (1 uncharged): over
## ward_p_range the uncharged cost runs defense.ward_bolt_damage [25, 40] (clamped), x charge^ward_charge_exp.
static func ward_cost(p: float, charge := 1.0) -> float:
	var rng := ta("ward_p_range")
	var dmg: Array = Tuning.arr("defense.ward_bolt_damage")
	var u := clampf((p - float(rng[0])) / (float(rng[1]) - float(rng[0])), 0.0, 1.0)
	return lerpf(float(dmg[0]), float(dmg[1]), u) * pow(maxf(charge, 1.0), t("ward_charge_exp"))


## The holder's push from a warded contact (H1): defense.ward_push x the INCOMING normal momentum m |w_n| (never J, which
## includes the bounce), once, push only.
static func ward_push(m: float, w: Vector3, n: Vector3) -> float:
	return Tuning.f("defense.ward_push") * m * maxf(0.0, -w.dot(n.normalized()))


## The counter-glyph deflect's normal (4.4): the bisector of the reversed incoming way and the aim, so that the mirror over it
## (with ward_deflect_e 1 and no friction) is exactly the aim.
static func deflect_normal(v: Vector3, aim: Vector3) -> Vector3:
	return (aim.normalized() - v.normalized()).normalized()


# ------------------------------------------------------------------------------------------------ spell vs spell (section 5)

## Two bodies meeting in the air (the mechanical clash): the two-body law along the line of centres `n` (from 1 to 2), e =
## e1 x e2, the reduced mass. Returns {J (N s, magnitude each loses), v1, v2 (after), break1, break2 (loss share >=
## break_share), loss1, loss2}. `k1`, `k2`: counter_k multipliers on each side's momentum (L7).
static func clash(cls1: String, m1: float, v1: Vector3, cls2: String, m2: float, v2: Vector3, n: Vector3, k1 := 1.0, k2 := 1.0) -> Dictionary:
	n = n.normalized() if n.length() > 1e-6 else (v1 - v2).normalized()
	var me1 := m1 * k1
	var me2 := m2 * k2
	var e := float(klass(cls1).restitution) * float(klass(cls2).restitution)
	var rel := (v1 - v2).dot(n)
	var out := {"J": 0.0, "v1": v1, "v2": v2, "break1": false, "break2": false, "loss1": 0.0, "loss2": 0.0, "e": e}
	if rel <= 0.0:
		return out
	var mu := me1 * me2 / (me1 + me2)
	var J := (1.0 + e) * mu * rel
	var p1 := me1 * v1.length()
	var p2 := me2 * v2.length()
	out.J = J
	out.v1 = v1 - n * (J / me1)
	out.v2 = v2 + n * (J / me2)
	out.loss1 = J / maxf(p1, 1e-6)
	out.loss2 = J / maxf(p2, 1e-6)
	out.break1 = float(out.loss1) >= t("break_share")
	out.break2 = float(out.loss2) >= t("break_share")
	return out


## counter_k (L7): `a` clashes with counter_k x its momentum when schools.json says a's school counters b's (b.counter == a:
## "fire.counter = water" means water beats fire). Never for self-counters or the same school.
static func counter_k(a: String, b: String) -> float:
	if a == b or a == "" or b == "":
		return 1.0
	var sb := Grammar.school(b)
	var sa := Grammar.school(a)
	if String(sb.get("counter", "")) == a and String(sa.get("counter", "")) != a:
		return t("counter_k")
	return 1.0


## A named reaction between two schools (interactions.json pairs, either order): its product name, or "".
static func reaction(a: String, b: String) -> String:
	for k: String in ["%s+%s" % [a, b], "%s+%s" % [b, a]]:
		var e: Variant = _pairs().get(k)
		if e is Dictionary and (e as Dictionary).has("name"):
			return String((e as Dictionary).name)
	return ""


static var _pr: Dictionary = {}


static func _pairs() -> Dictionary:
	if _pr.is_empty():
		var fa := FileAccess.open("res://data/interactions.json", FileAccess.READ)
		if fa != null:
			var d: Variant = JSON.parse_string(fa.get_as_text())
			if d is Dictionary:
				var p: Variant = (d as Dictionary).get("pairs", {})
				if p is Dictionary:
					_pr = p
				elif p is Array:
					for e: Dictionary in p:
						_pr["%s+%s" % [String(e.get("a", "")), String(e.get("b", ""))]] = e
	return _pr
