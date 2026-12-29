class_name SpellPhysics
extends Node
## EVERY SPELL IS PHYSICAL (Guy's order, 20 Dec; CLAUDE.md; docs/tech/spell_physics.md). The scene side of the one contact law
## (SpellContact): every spell body is a SolidPieces piece (matter as built by vfx/solid-matter, energy with its class: fire,
## light, lightning, air's gust, telekinesis's field, sound, psychic, shadow, arcane, time, illusion), swept every physics
## step, so nothing ever strikes at a point fixed at the cast, nothing passes through a body, and a spell that meets nothing
## flies on and fades by its class (2.4). At a contact SolidPieces calls the law; this node does what the scene needs:
##   energy_contact  the class's verb: stop and spread (fire), reflect a live ray (light off shiny things), jump to the nearest
##                   conductor (lightning), break round him in two open streams (air), grip (telekinesis: Knockback's grip),
##                   ripple push-only round the struck point (sound), echo push-only to another head (psychic), pool (shadow),
##                   bounce back as one live bead (arcane), land in two beats (time), dissolve pushing nothing (illusion);
##   the Ward        a contact on the curved pane in front of a warded wizard (4.4): the spell scatters off it, the holder gets
##                   defense.ward_push x the incoming normal momentum, push only (no wound behind a Ward), the Ward loses
##                   25-40 for an uncharged bolt and x charge^2 charged (a great charged spell breaks it at once);
##   spell vs spell  live bodies of different casts that meet in the air (sort-and-sweep, closest approach of their relative
##                   motion within the tick): a named reaction makes one product with their merged momentum, else the
##                   two-body clash (the heavier flies on, bent and slowed; a body that loses break_share of its momentum breaks);
##   the scatter     every contact's seeded CPU plan (VfxSeed, M1) handed to SprayDraw: the incoming direction mirrored over the
##                   struck surface, widened by its hardness, slowed by what it gave the victim.
## Blows go through the hit path that exists (HitQueue -> SpellHits -> Knockback + Fighter.apply_hit + HitChips), one per
## (cast, wizard) per step, the law's impulse vector as the push's way. Host-side gameplay; the scatter is cosmetic and seeded.
## One per courtyard (Courtyard.build), next to SolidPieces, HitQueue and Knockback.

static var current: SpellPhysics = null

var contacts: Array = []      # (tests, film) the last contacts: {cast, school, cls, kind, at, n, J, Jv, p_in, w, v_out, axis, plan_axis, surface, alpha, body, ward, q, seed}
var actions: Array = []       # (tests, film) class actions: {cast, school, name, at, to, J}
var clashes: Array = []       # (tests, film) spells that met in the air: {a, b, kind, J, at, product, broke_a, broke_b}
var ward_hp := {}             # fighter instance id -> the Ward's durability left (defense.ward_durability)
var ward_log: Array = []      # {f, cost, push, hp, broken, kind}
var delayed: Array = []       # the time school's second beats: {t, f, J, way, at, school}
var media: Array = []         # Wall media (4.3, M3): analytic boxes {kind, school, cast, centre, basis, half, until, stop, flow, flow_dir}
var crossings: Dictionary = {} # (tests, film) "piece id|medium" -> {cast, school, cls, kind, d, v_in, v_out, deflect_deg, dp, outcome}
var fronts: Array = []        # blast fronts on their way out (Nova's ring, a rune's boom): see blast()
var blasts: Array = []        # (tests, film) what each front struck: {cast, form, school, what ("wizard" | "breakable" | "spell"), J, share, d, at, way}
var stats := {"contacts": 0, "energy": 0, "ward": 0, "clash": 0, "react": 0, "arc": 0, "ripple": 0, "echo": 0, "streams": 0, "reflect": 0, "pair_tests": 0, "capped": 0, "fronts": 0, "front_hits": 0, "front_bends": 0}
var clock := 0.0
var _n := 0


static func attach(holder: Node) -> SpellPhysics:
	var s := SpellPhysics.new()
	s.name = "SpellPhysics"
	holder.add_child(s)
	return s


func _ready() -> void:
	current = self
	SolidLink.physics = self
	process_physics_priority = 6   # (after SolidPieces' sweeps (5), before HitQueue drains the step's blows (10))


func _exit_tree() -> void:
	if current == self:
		current = null
		SolidLink.physics = null


static func on() -> bool:
	return current != null and is_instance_valid(current) and current.is_inside_tree()


func clear() -> void:
	contacts.clear()
	actions.clear()
	clashes.clear()
	ward_hp.clear()
	ward_log.clear()
	delayed.clear()
	media.clear()
	crossings.clear()
	fronts.clear()
	blasts.clear()


# ------------------------------------------------------------------------------------------------ momentum (2.1)

static func momentum(school: String, form: String, size := 1, charge := 1.0) -> float:
	return SpellContact.momentum(school, form, size, charge)


static func spec_of(school: String, form: String, size := 1, charge := 1.0) -> SpellSpec:
	return SpellContact.spec_of(school, form, size, charge)


# ------------------------------------------------------------------------------------------------ a Bolt of any school

## A Bolt of `school` as a live body (o: school, from, to, size, charge, cast, caster, J (else the grammar's), speed (else the
## grammar's), cubes (else the placeholder matter: a voxel ball of the class's colour), draw (SolidDraw draws it in flight),
## on_contact). Matter schools with SolidMatter materials throw their material (earth stone_chunk, ice ice_shard, water
## water); every other school is its class's energy body. Returns the piece (null: no SolidPieces in the scene).
static func bolt(o: Dictionary) -> SolidPieces.Piece:
	var sp := SolidPieces.current
	if sp == null or not is_instance_valid(sp) or not sp.is_inside_tree():
		return null
	var school := String(o.get("school", "fire"))
	var size := int(o.get("size", 1))
	var charge := float(o.get("charge", 1.0))
	var spec := spec_of(school, "bolt", size, charge)
	var p := float(o.get("J", float(Grammar.extras(spec).get("momentum", 0.0))))
	var speed := float(o.get("speed", spec.speed_mps))
	var from: Vector3 = o.get("from", Vector3.ZERO)
	var to: Vector3 = o.get("to", from + Vector3.FORWARD)
	var aim := (to - from).normalized()
	var cls := SpellContact.class_of(school)
	if cls == "borrow":
		cls = "stone"
	var mat := String({"stone": "stone_chunk", "brittle": "ice_shard", "liquid": "water", "metal": "metal_ingot", "bone": "bone_chunk",
		"organic": "wood_stake", "edge": "blade", "body": "animated_object"}.get(cls, ""))
	var cast := int(o.get("cast", 0))
	var dm := float(SpellContact.data().draw.body_m) * float(Tuning.arr("spell.size_radius")[clampi(size, 0, 2)]) / float(Tuning.arr("spell.size_radius")[1])
	var cubes: Array = o.get("cubes", SprayDraw.body_cubes(cls, dm, VfxSeed.of(cast, "body")))
	sp.set_cast_cap(cast, SpellContact.cast_cap(cls, p))
	var q := {"mat": mat, "school": school, "form": "bolt", "cast": cast, "pos": from, "vel": aim * speed, "size_m": dm * 2.0,
		"thick_m": dm * 2.0, "mass_kg": p / maxf(speed, 0.001), "g": 0.0, "basis": SolidPieces.basis_fwd(aim), "leading": "point" if cls in ["brittle", "edge", "organic"] else "flat",
		"caster": o.get("caster", null), "cubes": cubes, "draw_fly": bool(o.get("draw", true)), "owner_id": cast, "cls": cls,
		"energy": mat == "", "charge_k": charge, "count_mult": FxRecipes.count_mult(size, charge), "bounces": 1 if cls in ["light", "force"] else 0,
		"clash": true, "clash_r": maxf(dm, 0.08), "can_sever": true}
	if o.has("on_contact"):
		q["on_contact"] = o.on_contact
	if mat == "":
		q["kind"] = String({"plasma": "burn", "electric": "burn", "gust": "push", "field": "push"}.get(cls, "blunt"))
	cap_bodies(sp)
	var live_bolt := sp.spawn(q)
	if live_bolt != null:
		live_bolt.set_meta(&"size_tier",clampi(size,0,2))
	return live_bolt


## The live spell body budget (section 8, spell_physics.bodies_max): before a new body flies, while the duel already has
## bodies_max live ones, the oldest goes: first a remainder that has already made its contact (a glance, a reflection, an
## arcane bead: the cosmetic-able ones), else the oldest in flight. It is retired where it is (outcome "capped"), never a blow.
static func cap_bodies(sp: SolidPieces) -> int:
	var cap := Tuning.i("spell_physics.bodies_max")
	var live: Array = sp.pieces.filter(func(q: SolidPieces.Piece) -> bool: return q.clash and q.state == SolidPieces.FLY)
	var dropped := 0
	while live.size() >= cap and not live.is_empty():
		var k := 0
		for i in live.size():
			if (live[i] as SolidPieces.Piece).contacts > 0:
				k = i
				break
		var old: SolidPieces.Piece = live[k]
		live.remove_at(k)
		old.state = SolidPieces.GONE
		old.outcome = "capped"
		dropped += 1
	if dropped > 0 and on():
		current.stats.capped += dropped
	return dropped


# ------------------------------------------------------------------------------------------------ the contact (called by SolidPieces)

## Use the same point for sight and impact. A creature need not have a wizard's head.
static func _echo_point(f: Fighter) -> Vector3:
	return f.head.global_position if is_instance_valid(f.head) and not f.head.severed else f.torso.global_position


## The class action's target, or null (lightning: the nearest conductor within arc_m in line of sight, never the caster or the
## struck wizard; psychic: another head within jump_m in line of sight). Air's streams and sound's ripple need none.
static func action_target(sp: SolidPieces, p: SolidPieces.Piece, struck: Object, at: Vector3) -> Object:
	if p.cls != "electric" and p.cls != "mind":
		return null
	var reach := SpellContact.cf(p.cls, "arc_m") if p.cls == "electric" else SpellContact.cf(p.cls, "jump_m")
	var best: Fighter = null
	var bd := INF
	var i := 0
	for f: Fighter in SolidPieces.fighters():
		i += 1
		if is_same(f, struck) or is_same(f, p.caster) or not f.alive:
			continue
		var tp := _echo_point(f) if p.cls == "mind" else f.torso.global_position
		var d := tp.distance_to(at)
		if d > reach or d >= bd:
			continue
		if p.cls == "electric" and not _conducts(f):
			continue
		if not _sight(sp, at, tp, [struck, f]):
			continue
		best = f
		bd = d
	return best


## A wizard conducts when part of him is wet (spell_physics.json classes.electric: wet parts, metal, puddles, a wet foe).
static func _conducts(f: Fighter) -> bool:
	if Matter.current == null:
		return false
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and float(Matter.current.read(q).wet) > 0.05:
			return true
	return false


## One line-of-sight ray (M8): nothing but `ignore` (fighters or parts) between a and b.
static func _sight(sp: SolidPieces, a: Vector3, b: Vector3, ignore: Array) -> bool:
	var space := sp.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE)
	var ex: Array[RID] = []
	for o: Variant in ignore:
		if o is Fighter and is_instance_valid(o):
			for pp: VoxelPart in (o as Fighter).parts:
				if is_instance_valid(pp):
					ex.append(pp.get_rid())
		elif o is CollisionObject3D and is_instance_valid(o):
			ex.append((o as CollisionObject3D).get_rid())
	q.exclude = ex
	return space.intersect_ray(q).is_empty()


## Every contact (matter and energy): recorded, and its seeded scatter plan drawn (SprayDraw).
static func note_contact(sp: SolidPieces, p: SolidPieces.Piece, info: Dictionary, law: SpellContact.Result, ward := false) -> Dictionary:
	if not on() or law == null or not law.ok:
		return {}
	var s := current
	s._n += 1
	s.stats.contacts += 1
	var seed_ := VfxSeed.of(p.cast, "contact", p.contacts + 7 * p.id)
	var plan := SpellContact.spray_plan(law, seed_)
	var at: Vector3 = info.at
	var rec := {"cast": p.cast, "school": p.school, "cls": p.cls, "kind": law.kind, "at": at, "n": law.n, "J": law.J.length(), "Jv": law.J, "p_in": law.p_in,
		"w": law.w, "v_out": law.v_out, "axis": law.axis, "plan_axis": SpellContact.plan_axis(plan), "plan_n": plan.size(), "surface": law.surface,
		"alpha": law.alpha, "body": bool(info.get("body", false)), "ward": ward, "q": law.q, "seed": seed_, "live": law.live, "m_r": law.m_r,
		"w_out": law.w_out, "e": law.e, "cone": law.cone_deg, "tick": Engine.get_physics_frames(), "fighter": info.get("fighter"), "part": info.get("part")}
	s.contacts.append(rec)
	if s.contacts.size() > 256:
		s.contacts.pop_front()
	if SprayDraw.current != null and is_instance_valid(SprayDraw.current) and not p.has_meta(&"water_rod"):
		SprayDraw.current.add_plan(plan, at + law.n * 0.02, p.cls, p.school)
	return rec


## An energy body's contact: its class's verb (spell_physics.md 3.3) on top of the law's numbers.
static func energy_contact(sp: SolidPieces, p: SolidPieces.Piece, col: Object, part: VoxelPart, at: Vector3, n: Vector3, law: SpellContact.Result) -> void:
	if not law.ok:
		# (it touched something it was already leaving: no contact; it goes on clear of it)
		p.pos = at + n * (p.radius + 0.004)
		return
	var body := part != null
	var f: Fighter = part.fighter as Fighter if body else null
	var J := law.J   # (the cast cap holds when the step's blows are flushed: SolidPieces._flush)
	var school := p.school
	if on():
		current.stats.energy += 1
	# The class action first: its share of the INCOMING momentum left before the law (C4).
	var act := action_target(sp, p, f, at)
	var trial := p.has_meta(&"school_trial")
	if not trial and law.q > 0.0:
		_action(sp, p, law, at, n, act, f)
	var temporal_rest := 0.0
	if not trial and p.cls == "temporal" and J.length() > 0.0:
		var now := SpellContact.cf("temporal", "now_share", 0.4)
		temporal_rest = J.length() * (1.0 - now)
		J *= now
	if body and not part.severed:
		if p.hits <= p.bounces and J.length() > 0.0:
			sp._blow(p, f, part, at, J.normalized(), J.length(), law.w.length())
		p.hits += 1
		if temporal_rest > 0.0 and on():
			current.delayed.append({"t": current.clock + SpellContact.cf("temporal", "delay_s", 0.35), "f": f, "J": temporal_rest, "way": J.normalized(), "at": at, "school": school})
	elif body and part.severed:
		part.apply_impulse(J, at - part.global_position)
	elif col is RigidBody3D:
		var rb := col as RigidBody3D
		rb.sleeping = false
		rb.apply_impulse(J, at - rb.global_position)
	elif col is Breakable:
		pass   # (summed per cast and Breakable this step: SolidPieces.add_breakable)
	var floor_hit := not body and n.y > 0.7 and not (col is Breakable)
	var info := {"kind": law.kind, "at": at, "normal": n, "body": body, "part": part, "fighter": f, "J": J.length(), "first": p.contacts == 1,
		"floor": floor_hit, "speed": law.w.length(), "dir": law.w.normalized(), "collider": col, "v_out": law.v_out, "axis": law.axis, "law_kind": law.kind,
		"Jv": J, "cls": p.cls}
	note_contact(sp, p, info, law)
	# The remainder: a live body flies on along the mirror (a glance, light's reflection, arcane's bead), else it is spent here.
	if law.live and p.bounces > 0 and p.contacts <= p.bounces + 1:
		p.vel = law.v_out
		p.mass_kg = law.m_r
		p.pos = at + n * (p.radius + 0.005)
		p.state = SolidPieces.FLY
		p.outcome = law.kind
		if law.kind == "reflect" and on():
			current.stats.reflect += 1
	elif law.kind == "glance" and law.live:
		p.vel = law.v_out
		p.mass_kg = law.m_r
		p.pos = at + n * (p.radius + 0.005)
		p.outcome = "glance"
		p.bounces = maxi(p.bounces, 1)
	else:
		p.state = SolidPieces.GONE
		p.fade = 0.0
		p.outcome = law.kind
	if p.on_contact.is_valid():
		p.on_contact.call(p, info)
	sp.contacted.emit(p, info)


## The chosen conductor sets the direction of a jump. A raised arm can
## intercept it before the brow. The ray, the wound and the drawn fork
## all end on the same face, and cover still stops the jump.
static func _arc_contact(sp: SolidPieces, at: Vector3, aim: VoxelPart, struck: Fighter) -> Dictionary:
	var dir := at.direction_to(aim.global_position)
	if dir.is_zero_approx():
		return {}
	var ray := PhysicsRayQueryParameters3D.create(at, aim.global_position,
		VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE)
	if is_instance_valid(struck):
		var ex: Array[RID] = []
		for p: VoxelPart in struck.parts:
			if is_instance_valid(p):
				ex.append(p.get_rid())
		ray.exclude = ex
	ray.hit_from_inside = true
	var h := sp.get_world_3d().direct_space_state.intersect_ray(ray)
	if h.is_empty():
		return {}
	var part := SolidPieces.contact_host(h.collider, int(h.shape)) as VoxelPart
	if part == null or part.fighter != aim.fighter or part.missing or part.severed:
		return {}
	return {"part":part, "at":h.position, "way":dir}


## The class actions (3.3): lightning's arc, sound's ripple, psychic's echo, air's streams. Push-only except the arc, whose
## jump is a second contact (a blow on the conductor, folded into that wizard's one blow of the step).
static func _action(sp: SolidPieces, p: SolidPieces.Piece, law: SpellContact.Result, at: Vector3, n: Vector3, target: Object, struck: Fighter) -> void:
	var Jq := law.q * law.p_in
	var rec := {"cast": p.cast, "school": p.school, "name": "", "at": at, "to": at, "J": Jq}
	match p.cls:
		"electric":
			var tf := target as Fighter
			if tf == null:
				return
			var near: VoxelPart = tf.torso
			var bd := INF
			for q: VoxelPart in tf.parts:
				if is_instance_valid(q) and not q.severed and not q.missing and q.global_position.distance_to(at) < bd:
					bd = q.global_position.distance_to(at)
					near = q
			if tf.has_meta(&"tear_brow"):
				var tears: Variant = tf.get_meta(&"tear_brow")
				if is_instance_valid(tears) and tears.court.solid == sp:
					var brow: VoxelPart = tears.arc_part(tf, at, SpellContact.cf(p.cls, "arc_m"))
					if brow != null and _sight(sp, at, brow.global_position, [struck, tf]):
						near = brow
			var touch := _arc_contact(sp, at, near, struck)
			if touch.is_empty() and near != tf.torso:
				touch = _arc_contact(sp, at, tf.torso, struck)
			if touch.is_empty():
				return
			sp._blow(p, tf, touch.part, touch.at, touch.way, Jq, law.w.length())
			rec.name = "arc"
			rec.to = touch.at
			current.stats.arc += 1
		"mind":
			var tf2 := target as Fighter
			if tf2 == null:
				return
			var hp := _echo_point(tf2)
			Knockback.push_only(tf2, Jq, (hp - at).normalized(), hp, p.school)
			rec.name = "echo"
			rec.to = hp
			current.stats.echo += 1
		"wave":
			# A push-only ripple of radius ripple_m round the struck point, him included at d = 0 (Knockback's blast falloff).
			var R := SpellContact.cf("wave", "ripple_m", 1.6)
			for f: Fighter in SolidPieces.fighters():
				if is_same(f, p.caster) or not f.alive:
					continue
				var d := Knockback.com(f).distance_to(at)
				if is_same(f, struck):
					d = 0.0
				if d >= R:
					continue
				var away := Knockback.com(f) - at
				away = away.normalized() if away.length() > 0.05 else law.w.normalized()
				Knockback.push_only(f, Jq * pow(1.0 - d / R, 1.5), away, at, p.school)
			for b: Breakable in Breakable.all:
				if is_instance_valid(b) and not b.broken and b.global_position.distance_to(at) < R:
					var k := SpellContact.cf("wave", "resonance_k", 1.5) if b.kind in ["ice", "clay"] else 1.0
					sp.add_breakable(p, b, b.global_position, (b.global_position - at).normalized() * Jq * k * (1.0 - b.global_position.distance_to(at) / R))
			rec.name = "ripple"
			current.stats.ripple += 1
		"gust":
			# Two OPEN streams along his hull to both sides (never him): they blow loose things (props, rubble, severed parts) away.
			var w := law.w.normalized()
			var side := w.cross(Vector3.UP)
			side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
			for sd: float in [-1.0, 1.0]:
				var dirv := (side * sd + w * 0.6).normalized()
				for b in Breakable.pieces:
					if b is RigidBody3D and is_instance_valid(b) and not (b as RigidBody3D).freeze:
						var rel := (b as RigidBody3D).global_position - at
						if rel.length() < 1.5 and rel.normalized().dot(dirv) > 0.3:
							(b as RigidBody3D).apply_central_impulse(dirv * Jq * 0.5 * 0.2)
			rec.name = "streams"
			current.stats.streams += 1
	current.actions.append(rec)
	if current.actions.size() > 128:
		current.actions.pop_front()
	if SprayDraw.current != null and is_instance_valid(SprayDraw.current):
		SprayDraw.current.add_action(String(rec.name), at, rec.to as Vector3, n, law.w, p.cls)


# ------------------------------------------------------------------------------------------------ the Ward (4.4)

## Does `f`'s Ward take this spell: Knockback.ward_check's coverage (every spell from the front), and his Ward not broken.
static func warded(f: Fighter, p: SolidPieces.Piece) -> bool:
	if f == null or not is_instance_valid(f) or not Knockback.ward_check.is_valid():
		return false
	if not Knockback.ward_take.is_valid() and on() and float(current.ward_hp.get(f.get_instance_id(), Tuning.f("defense.ward_durability"))) <= 0.0:
		return false
	return bool(Knockback.ward_check.call(f, p.vel.normalized()))


## The Ward's curved pane in front of `f` facing a spell coming from `from`: {at, n} (the pane is math, not a body).
static func pane(f: Fighter, from: Vector3) -> Dictionary:
	var c := f.torso.global_position
	var fwd := from - c
	fwd.y *= 0.3
	fwd = fwd.normalized() if fwd.length() > 1e-3 else Vector3.FORWARD
	var size: Array = VfxData.arr("vfx.ward.size_m")
	var R := float(size[0]) / deg_to_rad(VfxData.f("vfx.ward.curve_deg"))
	var centre := c + fwd * (SpellContact.t("ward_pane_front_m") - R)
	var dir := (from - centre).normalized()
	return {"at": centre + dir * R, "n": dir, "centre": centre, "R": R}


## A spell meets a warded wizard: on the pane, never him (H1, H2).
static func ward_contact(sp: SolidPieces, p: SolidPieces.Piece, f: Fighter, at_body: Vector3, _hit: Dictionary) -> void:
	var pn := pane(f, p.prev if p.prev.distance_to(at_body) > 0.05 else at_body - p.vel.normalized())
	var at: Vector3 = pn.at
	var n: Vector3 = pn.n
	# Only local Rector and tower lessons install this callback on their own
	# sweep. The ordinary front, obstruction and dodge checks already ran.
	if sp != null and sp.has_meta(&"exam_counter"):
		var counter: Callable = sp.get_meta(&"exam_counter")
		if counter.is_valid() and counter.call(p, f, at):
			return
	var law := SpellContact.resolve(p.cls, "ward", p.mass_kg, p.vel, Vector3.ZERO, n, INF, false, p.count_mult)
	p.ward_hit = true
	p.ward_f = f.get_instance_id()   # SolidPieces already recorded this contact and its age.
	if not law.ok:
		return
	var push := SpellContact.ward_push(p.mass_kg, law.w, n)
	# Each practice Orbit shard carries a fraction of one Bolt. Splitting
	# the ring into five must not charge the full Ward minimum five times.
	var share := clampf(float(p.get_meta(&"ice_orbit_share", 1.0)), 0.01, 1.0)
	var cost := SpellContact.ward_cost(law.p_in / share, p.charge_k) * share
	var fid := f.get_instance_id()
	var hp := 0.0
	if Knockback.ward_take.is_valid():
		hp = float(Knockback.ward_take.call(f, cost, at, p.school))
	elif on():
		hp = float(current.ward_hp.get(fid, Tuning.f("defense.ward_durability"))) - cost
		current.ward_hp[fid] = hp
	if on():
		current.stats.ward += 1
		current.ward_log.append({"f": f, "cost": cost, "push": push, "hp": hp, "broken": hp <= 0.0, "kind": law.kind, "school": p.school, "p_in": law.p_in})
	Knockback.push_only(f, push, -n, at, "arcane" if p.has_meta(&"school_trial") else p.school, true)
	var info := {"kind": law.kind, "at": at, "normal": n, "body": false, "ward": true, "part": null, "fighter": f, "J": 0.0, "first": p.contacts == 1,
		"floor": false, "speed": law.w.length(), "dir": law.w.normalized(), "collider": null, "v_out": law.v_out, "axis": law.axis, "law_kind": law.kind, "cls": p.cls}
	note_contact(sp, p, info, law, true)
	if p.energy and not law.live:
		p.state = SolidPieces.GONE
		p.fade = 0.0
	else:
		# (matter stops and drops in front of him; a live energy remainder (light, arcane) leaves along the mirror)
		p.vel = law.v_out
		p.pos = at + n * (SolidPieces.reach(p, n) + 0.01)
		p.state = SolidPieces.FLY if p.energy else SolidPieces.LOOSE
		p.g = maxf(p.g, 0.0 if p.energy else SolidPieces.rf("fly.gravity"))
		p.hits = maxi(p.hits, 1)
	p.outcome = "ward_" + law.kind
	if p.on_contact.is_valid():
		p.on_contact.call(p, info)
	sp.contacted.emit(p, info)


# ------------------------------------------------------------------------------------------------ the step: delayed beats, spells meeting

func _physics_process(dt: float) -> void:
	clock += dt
	if not delayed.is_empty():
		var keep := []
		for d: Dictionary in delayed:
			if float(d.t) <= clock:
				Knockback.push_only(d.f, float(d.J), d.way, d.at, String(d.school))
			else:
				keep.append(d)
		delayed = keep
	_media()
	_pairs()
	_fronts(dt)


# ------------------------------------------------------------------------------------------------ Wall media (4.3, M3)

## A Wall of `school` standing at `floor_at` (its foot), its basis (x along its length, z through it) and size [length, height,
## thickness]: a medium (data wall_media.medium: fire, air, telekinesis, water, shadow...) is an analytic box every live spell
## body is tested against per tick; returns the medium's record ({} when the school's wall is solid or not built as a medium).
func add_medium(school: String, cast: int, floor_at: Vector3, basis: Basis, size: Vector3, life_s: float) -> Dictionary:
	var wm: Dictionary = SpellContact.data().get("wall_media", {})
	var kind := String((wm.get("medium", {}) as Dictionary).get(school, ""))
	if kind == "":
		return {}
	var md: Dictionary = (SpellContact.data().get("media", {}) as Dictionary).get(kind, {})
	var th: Variant = md.get("thickness_m", size.z)
	var thick := maxf(size.z, float(th) if (th is float or th is int) else size.z)
	var b := basis.orthonormalized()
	var fd := Vector3.ZERO
	match String(md.get("flow_dir", "")):
		"up":
			fd = Vector3.UP
		"":
			fd = Vector3.ZERO
		_:
			fd = b.x   # (telekinesis: along the wall, the caster's bend side)
	var rec := {"kind": kind, "school": school, "cast": cast, "centre": floor_at + Vector3.UP * size.y * 0.5, "basis": b,
		"half": Vector3(size.x, size.y, thick) * 0.5, "until": clock + life_s, "stop": float(md.get("stop_Ns_per_m", 0.0)),
		"flow": float(md.get("flow_Ns_per_m", 0.0)) if (md.get("flow_Ns_per_m") is float or md.get("flow_Ns_per_m") is int) else 0.0, "flow_dir": fd}
	media.append(rec)
	return rec


## The length of segment a -> b inside the box (slab clipping in the box's frame).
static func seg_in_box(a: Vector3, b: Vector3, centre: Vector3, basis: Basis, half: Vector3) -> float:
	var inv := basis.inverse()
	var la := inv * (a - centre)
	var lb := inv * (b - centre)
	var d := lb - la
	var t0 := 0.0
	var t1 := 1.0
	for i in 3:
		if absf(d[i]) < 1e-9:
			if absf(la[i]) > half[i]:
				return 0.0
			continue
		var u0 := (-half[i] - la[i]) / d[i]
		var u1 := (half[i] - la[i]) / d[i]
		if u0 > u1:
			var tmp := u0
			u0 = u1
			u1 = tmp
		t0 = maxf(t0, u0)
		t1 = minf(t1, u1)
		if t0 >= t1:
			return 0.0
	return (b - a).length() * (t1 - t0)


## Every live spell body crossing a medium this tick: stop_Ns_per_m x the metres crossed off its momentum along its way, and
## flow_Ns_per_m x the metres along the medium's flow (fire and air lift it, telekinesis bends it along the wall). Deflection
## by momentum, never a fixed angle: a light fire bolt bends 27 deg through an air wall, a heavy stone 9. A fire body inside
## a water wall becomes steam.
func _media() -> void:
	if media.is_empty():
		return
	media = media.filter(func(m: Dictionary) -> bool: return float(m.until) > clock)
	var sp := SolidPieces.current
	if sp == null or not is_instance_valid(sp) or media.is_empty():
		return
	for p: SolidPieces.Piece in sp.pieces:
		if p.state != SolidPieces.FLY or p.mass_kg <= 0.0:
			continue
		for mi in media.size():
			var md: Dictionary = media[mi]
			var d := seg_in_box(p.prev, p.pos, md.centre, md.basis, md.half)
			if d <= 0.0:
				continue
			var key := "%d|%d" % [p.id, mi]
			var rec: Dictionary = crossings.get(key, {})
			if rec.is_empty():
				rec = {"cast": p.cast, "school": p.school, "cls": p.cls, "kind": md.kind, "d": 0.0, "v_in": p.vel, "v_out": p.vel, "deflect_deg": 0.0,
					"dp": 0.0, "outcome": "through", "at": p.pos}
				crossings[key] = rec
			rec.d = float(rec.d) + d
			if String(md.kind) == "water_wall" and p.cls == "plasma":
				p.state = SolidPieces.GONE
				p.outcome = "steam"
				rec.outcome = "steam"
				if SprayDraw.current != null and is_instance_valid(SprayDraw.current):
					SprayDraw.current.add_puff(p.pos, Vector3.UP * 1.5, "liquid", 24, "Steam")
				break
			var P := p.vel * p.mass_kg
			var pm := P.length()
			var P2 := P - (P / maxf(pm, 1e-9)) * minf(float(md.stop) * d, pm) + (md.flow_dir as Vector3) * float(md.flow) * d
			var v2 := P2 / p.mass_kg
			rec.dp = float(rec.dp) + (P2 - P).length()
			if v2.length() < SpellContact.t("stop_mps"):
				p.state = SolidPieces.GONE
				p.outcome = "stopped_in_" + String(md.kind)
				rec.outcome = "stopped"
				break
			p.vel = v2
			p.basis = SolidPieces.basis_fwd(v2)
			rec.v_out = v2
			rec.deflect_deg = rad_to_deg((rec.v_in as Vector3).angle_to(v2))


## Spell vs spell (section 5): sort-and-sweep along x of the live bodies' swept bounds, same-cast pairs skipped; the narrow
## test is the closest approach of the two bodies' relative motion over this tick.
func _pairs() -> void:
	var sp := SolidPieces.current
	if sp == null or not is_instance_valid(sp):
		return
	var live := []
	for p: SolidPieces.Piece in sp.pieces:
		if p.clash and p.state == SolidPieces.FLY:
			live.append(p)
	if live.size() < 2:
		return
	live.sort_custom(func(a: SolidPieces.Piece, b: SolidPieces.Piece) -> bool: return minf(a.prev.x, a.pos.x) - a.clash_r < minf(b.prev.x, b.pos.x) - b.clash_r)
	var met := {}
	for i in live.size():
		var a: SolidPieces.Piece = live[i]
		var ax1 := maxf(a.prev.x, a.pos.x) + a.clash_r
		for j in range(i + 1, live.size()):
			var b: SolidPieces.Piece = live[j]
			if minf(b.prev.x, b.pos.x) - b.clash_r > ax1:
				break
			if a.cast == b.cast or met.has(a.id) or met.has(b.id) or a.state != SolidPieces.FLY or b.state != SolidPieces.FLY:
				continue
			stats.pair_tests += 1
			var d0 := a.prev - b.prev
			var dd := (a.pos - a.prev) - (b.pos - b.prev)
			var tt := 0.0 if dd.length_squared() < 1e-12 else clampf(-d0.dot(dd) / dd.length_squared(), 0.0, 1.0)
			var gap := (d0 + dd * tt).length()
			if gap < a.clash_r + b.clash_r:
				met[a.id] = true
				met[b.id] = true
				_meet(sp, a, b, tt)


func _meet(sp: SolidPieces, a: SolidPieces.Piece, b: SolidPieces.Piece, tt: float) -> void:
	var pa := a.prev.lerp(a.pos, tt)
	var pb := b.prev.lerp(b.pos, tt)
	var at := (pa + pb) * 0.5
	stats.clash += 1
	var p1 := a.mass_kg * a.vel.length()
	var p2 := b.mass_kg * b.vel.length()
	var rec := {"a": a.school, "b": b.school, "cast_a": a.cast, "cast_b": b.cast, "at": at, "pa": p1, "pb": p2, "kind": "clash", "J": 0.0, "product": "",
		"broke_a": false, "broke_b": false, "va": a.vel, "vb": b.vel, "tick": Engine.get_physics_frames()}
	var name_ := SpellContact.reaction(a.school, b.school) if a.school != b.school else ""
	var n := (pb - pa).normalized() if (pb - pa).length() > 1e-4 else (a.vel - b.vel).normalized()
	if name_ != "":
		# A named reaction: ONE product at the meeting point, mass m1 + m2, velocity (p1 + p2) / (m1 + m2) (perfectly inelastic).
		stats.react += 1
		var subj := a if p1 >= p2 else b
		var m := a.mass_kg + b.mass_kg
		var v := (a.vel * a.mass_kg + b.vel * b.mass_kg) / m
		rec.kind = "reaction"
		rec.product = name_
		rec.v = v
		a.state = SolidPieces.GONE
		b.state = SolidPieces.GONE
		a.outcome = "reacted"
		b.outcome = "reacted"
		var pcls := String({"Steam": "", "Freezing": "brittle", "Mud": "liquid", "Magma": "liquid", "Firestorm": "plasma", "Blizzard": "brittle",
			"Charged": "liquid", "Hurled Stone": "stone", "Conduction": "metal"}.get(name_, subj.cls))
		if pcls != "" and v.length() > SpellContact.t("stop_mps"):
			var mat := String({"brittle": "ice_chunk", "liquid": "mud" if name_ == "Mud" else ("magma" if name_ == "Magma" else "water"), "stone": "stone_chunk", "metal": "metal_ingot"}.get(pcls, ""))
			var prod := sp.spawn({"mat": mat, "school": subj.school, "form": "bolt", "cast": subj.cast, "pos": at, "vel": v, "size_m": maxf(a.size_m, b.size_m) * 1.2,
				"mass_kg": m, "g": SolidPieces.rf("fly.gravity") * 0.25, "caster": subj.caster, "cubes": SprayDraw.body_cubes(pcls, maxf(a.size_m, b.size_m) * 0.6, VfxSeed.of(subj.cast, "product")),
				"owner_id": subj.owner_id, "cls": pcls, "energy": mat == "", "clash": false, "can_sever": a.can_sever and b.can_sever})
			prod.hits = 0
		if SprayDraw.current != null and is_instance_valid(SprayDraw.current):
			SprayDraw.current.add_puff(at, v, "liquid" if name_ == "Steam" else pcls if pcls != "" else "wave", 24, name_)
	else:
		var k1 := SpellContact.counter_k(a.school, b.school)
		var k2 := SpellContact.counter_k(b.school, a.school)
		var c := SpellContact.clash(a.cls, a.mass_kg, a.vel, b.cls, b.mass_kg, b.vel, n, k1, k2)
		rec.J = float(c.J)
		rec.broke_a = bool(c.break1)
		rec.broke_b = bool(c.break2)
		for side in 2:
			var q: SolidPieces.Piece = a if side == 0 else b
			var broke: bool = c.break1 if side == 0 else c.break2
			var vnew: Vector3 = c.v1 if side == 0 else c.v2
			if broke:
				q.state = SolidPieces.GONE
				q.outcome = "broke_in_air"
				# (its class's scatter at the contact: its own momentum goes on as spray around its way after the clash)
				var r := SpellContact.resolve(q.cls, "spell", q.mass_kg, q.vel, Vector3.ZERO, -q.vel.normalized() if side == 0 else -q.vel.normalized(), INF, false, q.count_mult)
				if r.ok and SprayDraw.current != null and is_instance_valid(SprayDraw.current):
					SprayDraw.current.add_plan(SpellContact.spray_plan(r, VfxSeed.of(q.cast, "clash", q.id)), at, q.cls, q.school)
			else:
				q.vel = vnew
				q.basis = SolidPieces.basis_fwd(vnew)
				q.pos = (pa if side == 0 else pb) + vnew * (1.0 - tt) / float(Engine.physics_ticks_per_second)
		rec.va = c.v1
		rec.vb = c.v2
	clashes.append(rec)
	if clashes.size() > 64:
		clashes.pop_front()


# ------------------------------------------------------------------------------------------------ Burst and Nova: target rays (H4)

## The share of a blast from `centre` that reaches `f` (wizards: spell_physics.target_rays[0] rays to head, chest, pelvis,
## both upper arms, both thighs; the share is the unblocked ones over k). `ignore`: the caster. Returns {share, blocked: [colliders]}.
static func blast_share(centre: Vector3, f: Fighter, ignore: Fighter = null) -> Dictionary:
	var out := {"share": 1.0, "blocked": [], "rays": 0}
	if f == null or not is_instance_valid(f) or SolidPieces.current == null or not SolidPieces.current.is_inside_tree():
		return out
	var space := SolidPieces.current.get_world_3d().direct_space_state
	var pts := []
	for nm: String in ["head", "torso", "pelvis", "upperArmL", "upperArmR", "thighL", "thighR"]:
		var best: VoxelPart = null
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed and String(q.part_name).begins_with(nm):
				best = q
				break
		if best == null and nm == "pelvis":
			best = f.torso
		if best != null:
			pts.append(best.global_position)
	var k := mini(pts.size(), int(SpellContact.ta("target_rays")[0]))
	if k == 0:
		return out
	var ex: Array[RID] = []
	for who: Fighter in [f, ignore]:
		if who != null and is_instance_valid(who):
			for pp: VoxelPart in who.parts:
				if is_instance_valid(pp):
					ex.append(pp.get_rid())
	var free := 0
	for i in k:
		var q := PhysicsRayQueryParameters3D.create(centre, pts[i], VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			free += 1
		else:
			(out.blocked as Array).append(h.collider)
	out.share = float(free) / float(k)
	out.rays = k
	return out


## The same for a Breakable (target_rays[1] rays: its centre and two ends along its widest axis).
static func blast_share_breakable(centre: Vector3, b: Breakable, ignore: Fighter = null) -> float:
	if b == null or not is_instance_valid(b) or SolidPieces.current == null:
		return 1.0
	var space := SolidPieces.current.get_world_3d().direct_space_state
	var c := b.global_position + Vector3.UP * 0.6
	var side := b.global_basis.x.normalized() * 0.8
	var pts := [c, c + side, c - side]
	var k := mini(pts.size(), int(SpellContact.ta("target_rays")[1]))
	var ex: Array[RID] = [b.get_rid()]
	if ignore != null and is_instance_valid(ignore):
		for pp: VoxelPart in ignore.parts:
			if is_instance_valid(pp):
				ex.append(pp.get_rid())
	var free := 0
	for i in k:
		var q := PhysicsRayQueryParameters3D.create(centre, pts[i], VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
		q.exclude = ex
		if space.intersect_ray(q).is_empty():
			free += 1
	return float(free) / float(maxi(1, k))


# ------------------------------------------------------------------------------------------------ blast fronts: Nova and a rune's boom (6, 4.3 M6)

## A blast front leaves `centre` (o: school, form ("nova" | "rune"), cast, caster, centre, size, charge, J (else the grammar's
## momentum for the form), radius (else the SpellSpec's), speed (spell_physics.front_mps; 0: all at once), can_sever (false:
## a blast never severs; traps never sever)). The ring is a moving medium (data media.blast_front): as it reaches each thing
## in its radius it strikes it ONCE (section 6, H4):
##   a wizard     one HitQueue.push_area at p x his unblocked share of target rays (blast_share) x the class's push share
##                (the law head-on: air 0.70 (its streams leave), illusion 0, the rest 1): Knockback.on_blast throws him away from
##                the centre, falling off with distance, and the area blow takes voxels where it reached him (HitChips);
##   a Breakable  one struck at p x (1 - d/R)^1.5 x its share (3 rays), away from the centre;
##   a live spell of another cast  pushed outward by p x (1 - d/R)^1.5 x the front's thickness (media.blast_front): a light bolt
##                is bent far more than a stone (by momentum, never a fixed angle).
## The scatter at each wizard is the law's (seeded, SprayDraw). Returns the front (or {} with no physics in the scene).
static func blast(o: Dictionary) -> Dictionary:
	if not on():
		return {}
	var school := String(o.get("school", "fire"))
	var form := String(o.get("form", "nova"))
	var cls := SpellContact.class_of(school)
	if cls == "borrow":
		cls = "stone"
	var spec := spec_of(school, form, int(o.get("size", 1)), float(o.get("charge", 1.0)))
	var R := float(o.get("radius", spec.radius_m if spec != null else Tuning.f("spell.radius_m.nova")))
	var p := float(o.get("J", float(Grammar.extras(spec).get("momentum", 0.0)) if spec != null else 0.0))
	var centre: Vector3 = o.get("centre", Vector3.ZERO)
	var fr := {"cast": int(o.get("cast", 0)), "school": school, "cls": cls, "form": form, "centre": centre, "R": R, "p": p,
		"speed": float(o.get("speed", Tuning.f("spell_physics.front_mps"))), "age": 0.0, "caster": o.get("caster", null),
		"can_sever": bool(o.get("can_sever", false)), "k": push_share(cls), "done": {}}
	if is_finite(float(o.get("cast_heat", NAN))):
		fr["heat"] = float(o.cast_heat)
	current.fronts.append(fr)
	current.stats.fronts += 1
	if SprayDraw.current != null and is_instance_valid(SprayDraw.current):
		SprayDraw.current.add_ring(Vector3(centre.x, SprayDraw.current.floor_y + 0.06, centre.z), R, float(fr.speed), cls)
	return fr


## The share of a blast's momentum the class gives a wizard it meets head-on (the law's J over p on his robe, at most 1: a blast
## never bounces back as arcane's bead does): air 0.70, sound 0.70, illusion 0, the rest 1.
static func push_share(cls: String) -> float:
	var v := float(Tuning.arr("spell.bolt_speed_mps")[1])
	var law := SpellContact.resolve(cls, "robe", 1.0, Vector3.FORWARD * v, Vector3.ZERO, Vector3.BACK, INF, false)
	return clampf(law.J.length() / v, 0.0, 1.0) if law.ok else 1.0


func _fronts(dt: float) -> void:
	if fronts.is_empty():
		return
	var keep := []
	for fr: Dictionary in fronts:
		fr.age = float(fr.age) + dt
		var R := float(fr.R)
		var r := R if float(fr.speed) <= 0.0 else minf(R, float(fr.speed) * float(fr.age))
		_front_step(fr, r)
		if r < R:
			keep.append(fr)
	fronts = keep


func _front_step(fr: Dictionary, r: float) -> void:
	var centre: Vector3 = fr.centre
	var R := float(fr.R)
	var p := float(fr.p)
	var done: Dictionary = fr.done
	var caster: Fighter = fr.caster if fr.caster is Fighter and is_instance_valid(fr.caster) else null
	var cast := int(fr.cast)
	for f: Fighter in SolidPieces.fighters():
		if f == caster or f.torso == null or not is_instance_valid(f.torso) or done.has(f.get_instance_id()):
			continue
		var c := Knockback.com(f)
		var d := maxf(0.0, Vector3(c.x - centre.x, (c.y - centre.y) * 0.5, c.z - centre.z).length() - 0.2)
		if d > r:
			continue
		done[f.get_instance_id()] = true
		if d >= R:
			continue
		var sh := blast_share(centre + Vector3.UP * 0.1, f, caster)
		var P := p * float(sh.share) * float(fr.k)
		var way := (c - centre).normalized() if c.distance_to(centre) > 1e-3 else Vector3.UP
		blasts.append({"cast": cast, "form": fr.form, "school": fr.school, "what": "wizard", "f": f, "J": P, "share": float(sh.share), "d": d, "at": c, "way": way, "tick": Engine.get_physics_frames()})
		if P <= 0.0:
			continue
		var ev := HitEvent.new()
		ev.caster_id = caster.slot if is_instance_valid(caster) else -1
		ev.kind = String({"plasma": "burn", "electric": "burn", "gust": "push", "field": "push"}.get(String(fr.cls), "blunt"))
		ev.school = String(fr.school)
		ev.spell_name = String(fr.form)
		ev.point = centre
		ev.normal = way
		var v := float(Tuning.arr("spell.bolt_speed_mps")[1])
		ev.velocity = way * v
		ev.mass_kg = P / v
		ev.radius_m = R
		var el := Grammar.element(String(fr.school))
		ev.heat = float(fr.get("heat", el.get("heat", 0.0)))
		ev.wet = float(el.get("wet", 0.0))
		ev.charge_e = float(el.get("charge", 0.0))
		ev.can_sever = bool(fr.can_sever)
		if HitQueue.current != null and is_instance_valid(HitQueue.current):
			HitQueue.current.push_area(ev, f)
		stats.front_hits += 1
		# (the scatter where the ring met him: the law on his trunk's stand-in, seeded)
		var at := c - way * 0.2
		var law := SpellContact.resolve(String(fr.cls), "robe", P / v, way * v, Vector3.ZERO, part_normal(f.torso, at - way).n, INF, false)
		if law.ok and SprayDraw.current != null and is_instance_valid(SprayDraw.current):
			SprayDraw.current.add_plan(SpellContact.spray_plan(law, VfxSeed.of(cast, "front", f.get_instance_id()), 24), at, String(fr.cls), String(fr.school))
	for b in Breakable.all:
		if not (b is Breakable) or not is_instance_valid(b) or (b as Breakable).broken or done.has((b as Breakable).get_instance_id()):
			continue
		var bk := b as Breakable
		var bc := bk.global_position + Vector3.UP * 0.6
		var d := Vector3(bc.x - centre.x, 0.0, bc.z - centre.z).length()
		if d > r:
			continue
		done[bk.get_instance_id()] = true
		if d >= R:
			continue
		var share := blast_share_breakable(centre + Vector3.UP * 0.1, bk, caster)
		var J := p * pow(1.0 - d / R, 1.5) * share * float(fr.k)
		var dir := (bc - centre).normalized()
		blasts.append({"cast": cast, "form": fr.form, "school": fr.school, "what": "breakable", "b": bk, "J": J, "share": share, "d": d, "at": bc, "way": dir, "tick": Engine.get_physics_frames()})
		if J > 0.0:
			if is_instance_valid(Matter.current):
				Matter.current.contact_prop(bk, bc - dir * 0.3, fr.school, null, float(fr.get("heat", NAN)))
			bk.struck(bc - dir * 0.3, J, dir)
			stats.front_hits += 1
	var sp := SolidPieces.current
	if sp == null or not is_instance_valid(sp):
		return
	var th := float((SpellContact.data().media.blast_front as Dictionary).get("thickness_m", 0.5))
	for q: SolidPieces.Piece in sp.pieces:
		if q.state != SolidPieces.FLY or q.cast == cast or done.has("p%d" % q.id):
			continue
		var d := q.pos.distance_to(centre)
		if d > r:
			continue
		done["p%d" % q.id] = true
		if d >= R:
			continue
		var dp := p * pow(1.0 - d / R, 1.5) * th
		var dir := (q.pos - centre).normalized() if d > 1e-3 else Vector3.UP
		var v0 := q.vel
		q.vel += dir * dp / maxf(q.mass_kg, 1e-3)
		stats.front_bends += 1
		blasts.append({"cast": cast, "form": fr.form, "school": fr.school, "what": "spell", "piece": q.id, "of": q.cast, "J": dp, "share": 1.0, "d": d, "at": q.pos, "way": dir,
			"deflect_deg": rad_to_deg(v0.angle_to(q.vel)) if v0.length() > 1e-3 else 0.0, "tick": Engine.get_physics_frames()})
	if blasts.size() > 256:
		blasts = blasts.slice(blasts.size() - 256)


# ------------------------------------------------------------------------------------------------ Beam: the stream's contact (6, H3)

## Where a beam from `from` toward `to` meets something first this window: {} or {at, n, collider, part, fighter}.
static func beam_contact(from: Vector3, to: Vector3, caster: Fighter = null) -> Dictionary:
	var sp := SolidPieces.current
	if sp == null or not is_instance_valid(sp) or not sp.is_inside_tree():
		return {}
	var dir := (to - from).normalized()
	var far := to + dir * 3.0
	var q := PhysicsRayQueryParameters3D.create(from, far, SolidPieces.mask())
	var ex: Array[RID] = []
	if caster != null and is_instance_valid(caster):
		for pp: VoxelPart in caster.parts:
			if is_instance_valid(pp):
				ex.append(pp.get_rid())
	if Knockback.dodge_check.is_valid():
		for f: Fighter in sp.fighters():
			if f != caster and bool(Knockback.dodge_check.call(f)):
				for fp: VoxelPart in f.parts:
					if is_instance_valid(fp):
						ex.append(fp.get_rid())
	q.exclude = ex
	var h := sp.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return {}
	var col: Object = SolidPieces.contact_host(h.collider, int(h.shape))
	var part := col as VoxelPart
	var f: Fighter = part.fighter as Fighter if part != null and part.fighter is Fighter else null
	var n: Vector3 = h.normal
	var seat := caster.slot if is_instance_valid(caster) else -1
	if f != null and DuelWard.covers(f, dir):
		var pn := pane(f, from)
		return {"at": pn.at, "n": pn.n, "collider": col, "part": part, "fighter": f, "from": from, "ward": true, "caster_id": seat}
	if part != null:
		var smooth: Vector3 = SpellPhysics.part_normal(part, h.position).n
		# A hollow or wounded creature can expose a face beyond its part's
		# centre. Keep the real, incoming face only when the smooth capsule
		# would report separation. Ward and wizard contacts keep their law.
		var exposed := f is Creature and f.alive and not part.severed and dir.dot(smooth) >= 0.0
		if not exposed or dir.dot(n) >= 0.0:
			n = smooth
	return {"at": h.position, "n": n, "collider": col, "part": part, "fighter": f, "from": from, "caster_id": seat}


## One beam window: F x window of momentum through the law at the stream's contact; a wizard takes one blow (HitQueue, the
## cast's own entry), a Breakable accumulates until J_MIN then is struck once, a prop takes the impulse. Returns the law's
## record (or {}): its J, kind, mirror axis and the steady spray along it.
static func beam_window(cast: int, school: String, F: float, window_s: float, speed: float, c: Dictionary, acc: Dictionary, can_sever := false, charge_k := 1.0, mix: Variant = null, cast_heat := NAN, route := Callable()) -> Dictionary:
	if c.is_empty():
		return {}
	var cls := SpellContact.class_of(school)
	if cls == "borrow":
		cls = "stone"
	var pw := F * window_s
	var from: Vector3 = c.get("from", (c.at as Vector3) + (c.n as Vector3))
	var v := ((c.at as Vector3) - from).normalized() * speed
	var col: Object = c.collider
	var target: Fighter = c.fighter
	if target != null and is_instance_valid(target) and DuelWard.beam_take(target, from, window_s, charge_k, c.at, school):
		return {"ward": true, "body": false, "at": c.at, "J": 0.0}
	var law := SpellContact.resolve(cls, SpellPhysics.surface_of(col), pw / maxf(speed, 0.001), v, Vector3.ZERO, c.n, INF, false)
	if not law.ok:
		return {}
	var J := law.J
	var rec := {"J": J.length(), "kind": law.kind, "axis": law.axis, "at": c.at, "n": c.n, "v_out": law.v_out}
	if is_instance_valid(mix) and not is_instance_valid(target):
		mix.surface(c.at, c.n, col, J.length())
	var f: Fighter = c.fighter
	if f != null and is_instance_valid(f) and c.part != null and is_instance_valid(c.part):
		var ev := HitEvent.new()
		ev.caster_id = int(c.get("caster_id", -1))
		ev.kind = String({"plasma": "burn", "electric": "burn", "gust": "push", "field": "push"}.get(cls, "blunt"))
		ev.school = school
		ev.spell_name = "beam"
		ev.part = String(c.part.part_name)
		ev.point = c.at
		ev.normal = c.n
		ev.velocity = J.normalized() * speed
		ev.mass_kg = J.length() / maxf(speed, 0.001)
		var el := Grammar.element(school)
		ev.heat = cast_heat if is_finite(cast_heat) else float(el.get("heat", 0.0))
		ev.wet = float(el.get("wet", 0.0))
		ev.charge_e = float(el.get("charge", 0.0))
		ev.can_sever = can_sever
		var direction := J.normalized()
		if is_instance_valid(mix):
			direction = mix.prepare(ev, f, c.part, c.at, direction, J.length())
			ev.velocity = direction * speed
		# A room may already have accepted this same surface impulse.
		var delivered: bool = route.is_valid() and bool(route.call(ev,f,c.part,J.length()))
		if not delivered and HitQueue.current != null and is_instance_valid(HitQueue.current):
			HitQueue.current.push(ev, f, c.part, J.length(), c.at, cast, direction)
		rec["body"] = true
	elif col is Breakable:
		if is_instance_valid(Matter.current):
			Matter.current.contact_prop(col as Breakable, c.at, school, mix, cast_heat)
		var key := (col as Breakable).get_instance_id()
		var sum: Vector3 = acc.get(key, Vector3.ZERO) + J
		if sum.length() >= Breakable.J_MIN:
			(col as Breakable).struck(c.at, sum.length(), sum.normalized())
			acc.erase(key)
			rec["struck"] = sum.length()
		else:
			acc[key] = sum
	elif col is RigidBody3D:
		(col as RigidBody3D).apply_impulse(J, c.at - (col as RigidBody3D).global_position)
	if on():
		current.contacts.append({"cast": cast, "school": school, "cls": cls, "kind": law.kind, "at": c.at, "n": c.n, "J": J.length(), "Jv": J, "p_in": law.p_in,
			"w": law.w, "v_out": law.v_out, "axis": law.axis, "plan_axis": law.axis, "plan_n": 0, "surface": law.surface, "alpha": law.alpha, "body": f != null,
			"ward": false, "q": law.q, "seed": 0, "live": false, "beam": true, "tick": Engine.get_physics_frames()})
		if current.contacts.size() > 256:
			current.contacts.pop_front()
		if SprayDraw.current != null and is_instance_valid(SprayDraw.current):
			var plan := SpellContact.spray_plan(law, VfxSeed.of(cast, "beam", Engine.get_physics_frames()), 12)
			SprayDraw.current.add_plan(plan, (c.at as Vector3) + (c.n as Vector3) * 0.02, cls, school)
	return rec


# ------------------------------------------------------------------------------------------------ reading the scene for the law

## The smooth normal of a wizard's part at `at` (C5: SpellContact.body_normal on the part's transform and size).
static func part_normal(part: VoxelPart, at: Vector3) -> Dictionary:
	return SpellContact.body_normal(part.global_transform, part.half_ext, String(part.part_name), at)


## The surface a collider is (data surfaces): a wizard's part is robe (skin on the head and hands; M10: robe stands for the
## clothes layer until it lands), a Breakable its material's, a prop wood, the world stone.
static func surface_of(col: Object) -> String:
	if col is VoxelPart:
		var nm := String((col as VoxelPart).part_name)
		return "skin" if nm.begins_with("head") or nm.begins_with("hand") else "robe"
	if col is Breakable:
		return String({"wood": "wood", "stone": "stone", "marble": "stone", "clay": "stone", "ice": "ice", "straw": "cloth"}.get((col as Breakable).kind, "stone"))
	if col is RigidBody3D:
		return "wood"
	return "stone"


## Scene queries for the effects through SolidLink. Keep fighter and prop dependencies on this side.
func centre_of_mass(f: Fighter) -> Vector3:
	return Knockback.com(f)


func breakables() -> Array:
	return Breakable.all


func make_cover(holder: Node3D, model: String, kind: String, foot: Vector3, yaw: float,
		box: BoxShape3D, offset: Vector3, extra: Array, opts: Dictionary, drawn: bool, hp_mul: float) -> Breakable:
	return Breakable.make(holder, model, kind, foot, yaw, box, offset, extra, opts, drawn, hp_mul)
