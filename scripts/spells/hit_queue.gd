class_name HitQueue
extends Node
## Spell blows on wizards wait here and land at most spell.hit_queue_per_tick (1) per wizard per physics step (phase-3 plan:
## Fighter.apply_hit costs 2.6-3 ms on a limb and 14 ms on the first blow to a trunk, so a Burst's ten parts in one step
## would cost 30 ms and more of a 8.33 ms step). Blows on the same part while they wait are one blow (their N s added in
## quadrature, the nearer one's point and direction kept); each wizard's nearest wait first; the order is the same every run
## (wizards by when they were first struck, then distance, then when they were queued). One per courtyard (Courtyard.build).

signal landed(ev: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary)

static var current: HitQueue = null

var _q: Array = []          # {ev, f, part, J, face, d, seq, fo, sever, pJ (point hits only)}
var _seq := 0
var _order := {}            # fighter instance id -> the order it was first struck in
var landed_n := 0           # blows landed in all (tests)
## (Ordan, docs/tech/destruction.md section 14) The Breakable lane: area blows on masonry, tiles and props wait here and
## land at most structure.hits_per_tick a step, nearest first (then pid): the same order on every peer.
var _props: Array = []      # {b, at, J, dir, d, seq}
var props_landed := 0
var props_us := 0           # this step's Breakable lane's cost (the blows and the bursts they set off)
var props_max_us := 0


static func attach(holder: Node) -> HitQueue:
	var q := HitQueue.new()
	q.name = "HitQueue"
	holder.add_child(q)
	return q


func _ready() -> void:
	current = self
	process_physics_priority = 10   # (after Combat's contacts of the step)


func _exit_tree() -> void:
	if current == self:
		current = null


func size() -> int:
	return _q.size()


## A blow of `J` N s (< 0: ev.momentum()) from `ev` on `part` of `f`, at `face` (an area hit's point on the part; else ev.point).
## `cast` >= 0 (EVERY SPELL IS PHYSICAL, docs/tech/spell_physics.md 2.3, H6): the blow is one contact of the law, `way` its
## impulse's direction. It merges only with a waiting blow of the SAME cast on the same part (vector sum: each cast keeps its
## own school's element effect, and the other lands a step later); without a cast, blows merge as before (in quadrature).
func push(ev: HitEvent, f: Fighter, part: VoxelPart, J := -1.0, face: Variant = null, cast := -1, way := Vector3.ZERO) -> void:
	if f == null or part == null or not is_instance_valid(f) or not is_instance_valid(part):
		return
	if f.untouchable and f.has_meta(&"open_match"):
		return
	if not part.severed and SpellHits.frost_stopped(ev, f):
		return
	if SpellHits.turned_by_ice(part, ev.kind, ev.school):
		return
	var j := ev.momentum() if J < 0.0 else J
	if ev.radius_m > 0.0 and not (face is Vector3):
		push_warning("HitQueue.push: an area event (radius_m > 0) goes through push_area, or it pushes no one (Knockback.on_blast)")
	var at: Vector3 = face if face is Vector3 else ev.point
	# A new point hit on loose matter moves that piece only. Blows that were already
	# waiting when it came off are still discarded in drain. Blasts use blast_loose.
	if part.severed:
		if ev.radius_m <= 0.0 and not part.missing and not part.freeze and part.is_inside_tree():
			Knockback.on_hit(ev, f, part, j, at)
		return
	var d := at.distance_to(ev.point) if ev.radius_m > 0.0 else 0.0
	var pj := j if ev.radius_m <= 0.0 else 0.0   # (a blast pushes all of him in push_area: only point events push in on_hit)
	# (a rune's blow (Knockback.own_push: its push is the rune's own) never merges with another blow: merged, either the other
	# spell's push was lost under the rune's event, or the rune's push rode on the other's and the rune pushed again)
	var own := Knockback.own_push.has(ev.get_instance_id())
	# A teammate and an opponent may hit the same part in the same tick.
	# Never apply the first caster's damage reduction to the other's blow.
	var teams := f.has_meta(&"duel_side") or f.has_meta(&"open_match")
	if cast >= 0:
		var jv := way.normalized() * j if way.length() > 1e-6 else SpellHits.dir_of(ev) * j
		for e: Dictionary in _q:
			if teams and (e.ev as HitEvent).caster_id != ev.caster_id:
				continue
			if e.part == part and e.f == f and not own and not Knockback.own_push.has((e.ev as HitEvent).get_instance_id()) and int(e.get("cast", -1)) == cast:
				# Two paid stones close on opposite faces of the same limb.
				# Their net momentum cancels, but both contacts reach the limb.
				var prior: HitEvent = e.ev
				if ev.get_meta(&"clap_side",-1)==1 and prior.get_meta(&"clap_side",-1)==0 \
						and ev.get_meta(&"pair","")=="telekinesis+sound" and prior.get_meta(&"pair","")=="telekinesis+sound" \
						and ev.caster_id==prior.caster_id and at.distance_to(e.face)>0.05 \
						and jv.normalized().dot((e.jv as Vector3).normalized()) < -0.99:
					continue
				e["merged"] = true
				e.jv = (e.jv as Vector3) + jv
				e.J = (e.jv as Vector3).length()
				e.pJ = e.J
				e.way = (e.jv as Vector3).normalized() if (e.jv as Vector3).length() > 1e-6 else e.way
				e.sever = bool(e.sever) and ev.can_sever
				return
		var fid0 := f.get_instance_id()
		if not _order.has(fid0):
			_order[fid0] = _order.size()
		_q.append({"ev": ev, "f": f, "part": part, "J": j, "face": face, "d": d, "seq": _seq, "fo": int(_order[fid0]), "sever": ev.can_sever, "pJ": pj,
			"cast": cast, "jv": jv, "way": jv.normalized() if jv.length() > 1e-6 else Vector3.ZERO})
		_seq += 1
		return
	for e: Dictionary in _q:
		if teams and (e.ev as HitEvent).caster_id != ev.caster_id:
			continue
		if e.part == part and e.f == f and not own and not Knockback.own_push.has((e.ev as HitEvent).get_instance_id()) and int(e.get("cast", -1)) < 0:
			e.J = sqrt(float(e.J) * float(e.J) + j * j)
			e.pJ = sqrt(float(e.pJ) * float(e.pJ) + pj * pj)
			# An area centred inside this part can tie a point hit at d = 0.
			# Its push already landed in push_area. Keep the bolt for on_hit in either order.
			if d < float(e.d) or (d == float(e.d) and ev.radius_m <= 0.0 and (e.ev as HitEvent).radius_m > 0.0):
				e.d = d
				e.face = face
				e.erase("local_hit")
				e.ev = ev
			# (May it sever: only if every blow merged here may. Kept on the entry, never written into a HitEvent: one
			# Burst's event is queued for many parts and wizards.)
			e.sever = bool(e.sever) and ev.can_sever
			return
	var fid := f.get_instance_id()
	if not _order.has(fid):
		_order[fid] = _order.size()
	_q.append({"ev": ev, "f": f, "part": part, "J": j, "face": face, "d": d, "seq": _seq, "fo": int(_order[fid]), "sever": ev.can_sever, "pJ": pj})
	_seq += 1


## Only an unmerged point hit still waiting in this court can carry a fragment.
## The callback dies with its entry, even if the limb vanishes before drain.
func on_strike(ev: HitEvent, f: Fighter, part: VoxelPart, cast: int, callback: Callable) -> void:
	if cast < 0 or ev.radius_m > 0.0 or ev.has_meta(&"shard_claimed"):
		return
	for e: Dictionary in _q:
		if e.ev == ev and e.f == f and e.part == part and e.get("cast", -1) == cast and not e.has("merged"):
			ev.set_meta(&"shard_claimed", true)
			e["on_strike"] = callback
			return


## Every part an area HitEvent reaches on `f` (SpellHits.area), queued. An area event (radius_m > 0) must come this way, not
## through push: its push on the whole body is Knockback.on_blast's, here (on_hit pushes nothing for it).
func push_area(ev: HitEvent, f: Fighter) -> int:
	# Only an area that actually reaches him costs a shell. One event,
	# not one charge per limb, and stop before the whole-body blast.
	if is_instance_valid(f) and (f.has_meta(&"frost_cocoon") or ev.has_meta(&"frost_caught")):
		if not SpellHits.area(ev, f).is_empty() and SpellHits.frost_stopped(ev, f):
			return 0
	Knockback.on_blast(ev, f)   # (the blast throws him away from its centre, all of him this step: docs/tech/knockback.md)
	var n := 0
	for a: Dictionary in SpellHits.area(ev, f):
		push(ev, f, a.part, float(a.J), a.face)
		n += 1
	return n


func _physics_process(_dt: float) -> void:
	drain()
	drain_props()


## A blow of `J` N s on Breakable `b` at `at` going `dir` (`d`: its distance from the blast, the order it lands in).
func push_prop(b: Breakable, at: Vector3, J: float, dir: Vector3, d := 0.0) -> void:
	if b == null or not is_instance_valid(b):
		return
	_props.append({"b": b, "at": at, "J": J, "dir": dir, "d": d, "seq": _seq})
	_seq += 1


func props_waiting() -> int:
	return _props.size()


## This step's share of the Breakable lane.
func drain_props() -> void:
	if _props.is_empty():
		return
	_props.sort_custom(func(a, b):
		if a.d != b.d:
			return a.d < b.d
		if (a.b as Breakable).pid != (b.b as Breakable).pid:
			return (a.b as Breakable).pid < (b.b as Breakable).pid
		return a.seq < b.seq)
	var t0 := Time.get_ticks_usec()
	var per := Tuning.i("structure.hits_per_tick")
	var n := 0
	while n < per and not _props.is_empty():
		var e: Dictionary = _props.pop_front()
		if not is_instance_valid(e.b) or (e.b as Breakable).broken:
			continue
		(e.b as Breakable).struck(e.at, float(e.J), e.dir)
		props_landed += 1
		n += 1
	props_us = Time.get_ticks_usec() - t0
	props_max_us = maxi(props_max_us, props_us)


## Lands this step's share: for each wizard, its nearest waiting blows, up to spell.hit_queue_per_tick.
func drain() -> void:
	if _q.is_empty():
		return
	var per := maxi(1, Tuning.i("spell.hit_queue_per_tick"))
	_q.sort_custom(func(a, b):
		if a.fo != b.fo:
			return a.fo < b.fo
		if a.d != b.d:
			return a.d < b.d
		return a.seq < b.seq)
	var count := {}
	var wait := []
	for e: Dictionary in _q:
		if not is_instance_valid(e.f) or not is_instance_valid(e.part) or (e.part as VoxelPart).severed:
			continue
		var fid: int = (e.f as Fighter).get_instance_id()
		if int(count.get(fid, 0)) >= per:
			# A queued wound follows the struck limb if the body moves between
			# physics ticks. Do not drag an area spell's origin along with it.
			if not e.has("local_hit"):
				var point: Vector3 = e.face if e.face is Vector3 else e.ev.point
				e["local_hit"] = e.part.to_local(point)
			wait.append(e)
			continue
		count[fid] = int(count.get(fid, 0)) + 1
		if e.has("local_hit"):
			e.face = e.part.to_global(e.local_hit)
		# A Life payload in the caster's own blood closes only its fresh
		# cut. Snapshot at drain so earlier queued wounds are preserved.
		var gift: bool = e.ev.has_meta(&"gift_close")
		var prior := Vector2(e.part.bleed, e.part.artery) if gift else Vector2.ZERO
		var res := SpellHits.apply(e.ev, e.f, e.part, float(e.J), e.face, bool(e.sever), e.get("way", Vector3.ZERO), float(e.pJ))
		if gift and is_instance_valid(e.part) and not e.part.severed:
			e.part.bleed = minf(float(e.part.bleed), prior.x)
			e.part.artery = minf(float(e.part.artery), prior.y)
			e.ev.set_meta(&"gift_preserved", prior)
		if not res.is_empty():
			res["contact_point"] = e.face if e.face is Vector3 else e.ev.point
		if e.has("on_strike") and not e.has("merged"):
			var callback: Callable = e.on_strike
			if callback.is_valid():
				callback.call(e.ev, e.f, e.part, res)
		landed_n += 1
		landed.emit(e.ev, e.f, e.part, res)
	_q = wait
	if _q.is_empty():
		_order.clear()   # (nothing waits: the next blows are ordered afresh, and the map does not grow with every wizard struck)
