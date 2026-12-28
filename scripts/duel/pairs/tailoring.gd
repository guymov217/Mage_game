extends "res://scripts/duel/pairs/razor.gd"
## One cut sets the thickness that a later edge will meet. Never promote
## the setting cut or a sister tooth from the same Burst.
const Volume := preload("res://scripts/duel/pairs/measure_body.gd")
const Tape := preload("res://scripts/duel/pairs/tailor_tape.gd")
var reverse := false
var stitches := {}
var spent := {}
var carry_s := 0.0
var quiet := false
var _cuts := Volume.Contacts.new()
var _paid_cut := {}


func start() -> void:
	lasting = true
	court.hits.landed.connect(_cut_result)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	if ev.result != null and ev.result.glyphs.size() > 1:
		reverse = ev.result.glyphs[1].polarity == RecognitionResult.Polarity.REVERSED
	super()


func release_look() -> Dictionary:
	return Tape.release()


func _drawing() -> Callable:
	return Tape.flight


func _impact_colors() -> Array:
	return Tape.TRIM


func _flash() -> Dictionary:
	return Tape.pay()


# The room must revalidate a pending cut with the same test.
func eligible(f: Fighter) -> bool:
	return _enemy(f)


func _enemy(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or not home.can_hit(f) or f == source or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	return Volume.hostile(self, f)


func others() -> Array:
	return super().filter(func(f: Fighter): return Volume.hostile(self, f) and (trap.is_empty() or afloat(f).is_empty()))


func _our_edge(p: SolidPieces.Piece) -> bool:
	return p.cast == cast_id and p.caster == source and not p.has_meta(&"catcher_hold")


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if not retired and _our_edge(p):
		super(p, hit, k, turn)


func mobile(f: Fighter) -> bool:
	if f != source and (Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.state in ["down", "rising"]):
		return false
	return not f is Creature or (not (f as Creature).boss and not (f as Creature).reactor().guarded() and float(home.room.yields(f)) > 0.0)


func control(f: Fighter, span: float) -> float:
	# A replacement inherits the remaining time. It can never restart
	# the immunity window or extend the wearer's first lease.
	if carry_s > 0.0:
		return minf(span, carry_s)
	span *= clampf(float(home.room.dazes(f)), 0.0, 1.0)
	return span if Tuning.i("combo.zone_control_hits") > 0 and RuneTrap.claim_control(f, span) else 0.0


func _curtain() -> void:
	# Neither a passing runner nor a prop spends the teeth while the
	# measuring ribbon is still unrolling.
	if age >= float(cfg.arm_s):
		super()


func _prepare(h: HitEvent) -> void:
	if spec.form != "imbue":
		h.set_meta(&"tailor_owner", get_instance_id())


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not _enemy(f) or not is_instance_valid(p) or p.missing or p.severed or SpellHits.turned_by_ice(p, "cut", "blades"):
		return
	if p.fighter != f:
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, "blades"):
		return
	_sheet = turn
	var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, way, k * budget, "blades", "cut")
	if h != null:
		_cuts.watch(h, f, p, cells, self, {"way":way, "at":at})


func _cut_result(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not _cuts.read(h, f, p, result) or not is_instance_valid(source):
		return
	if not f is Creature:
		if h.get_meta(&"tailor_owner", 0) == get_instance_id() and (float(result.get("dmg", 0.0)) > 0.0 or not result.get("removed", []).is_empty()):
			if _enemy(f) and f.alive and is_instance_valid(p) and p.fighter == f and not p.missing and not p.severed:
				_fit(f, p, reverse)
		_finish_cuts()


func _finish_cuts() -> void:
	for q: Dictionary in _cuts.take(self):
		if not Volume.hostile(self, q.f):
			continue
		if q.has("measured_limb") and _enemy(q.f):
			var receiver: VoxelPart = q.measured_limb
			if is_instance_valid(receiver) and receiver.fighter == q.f and not receiver.missing and not receiver.severed and not receiver.stone and not receiver.freeze:
				# Each paid Beam tooth may tighten the fit. The first
				# recoil remains the only recoil for that creature.
				_fit(q.f, receiver, reverse)
		var id: int = q.f.get_instance_id()
		if _paid_cut.has(id):
			continue
		_paid_cut[id] = true
		var d: Vector3 = q.way.slide(UP)
		pay_off(q.f, flat_aim() if d.length_squared() < 0.01 else d.normalized(), float(cfg.recoil_mps), _flash(), "blades")
		cue("impact_blades_body", q.at)
		note("cut", q.p.part_name)
		note("pressure", id)
		if spec.form == "imbue":
			note("returned", id)


func imbue() -> void:
	super()
	_fit(source, source.torso, true)


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(sleeve):
		note("shed")
	super(h, sleeve)


func fit_landed(f: Fighter, limb: VoxelPart, original: HitEvent) -> void:
	# This is inside SpellHits.apply. Remember the actual body only.
	# The queue and the director still have to accept the original cut.
	if not f is Creature or not _enemy(f) or not _cuts.waiting.has(original):
		return
	var pending: Dictionary = _cuts.waiting[original]
	if pending.f == f and original.get_meta(&"tailor_owner", 0) == get_instance_id() and is_instance_valid(limb) and limb.fighter == f:
		pending["measured_limb"] = limb


func _fit(f: Fighter, limb: VoxelPart, grow: bool) -> void:
	var id := f.get_instance_id()
	var own := f == source
	if not mobile(f) or not is_instance_valid(f.torso) or f.torso.freeze:
		return
	if spent.has(id) and (spec.form != "beam" or not stitches.has(id)):
		return
	var k := Tuning.f("size.payload_step_up" if grow else "size.payload_step_down")
	var span := minf(3.3, float(cfg.fit_s) * Tuning.f("combo.payload_share"))
	if own:
		span = coat
	carry_s = 0.0
	if f.has_meta(Volume.BUSY):
		if not f.has_meta(&"tailor_coat"):
			return
		var previous: Object = instance_from_id(int(f.get_meta(&"tailor_coat")))
		if not is_instance_valid(previous) or not previous.has_method(&"unpick"):
			return
		if previous == self:
			var old: Dictionary = stitches[id]
			k = clampf(float(old.k) * k, Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))
			if is_equal_approx(k, float(old.k)) or age - float(old.born) < float(cfg.fit_step):
				return
		carry_s = previous.unpick(id)
		if carry_s <= 0.0:
			return
	var q := Volume.begin(self, f, limb, k, span)
	carry_s = 0.0
	if q.is_empty():
		return
	q["born"] = age
	q["owner"] = get_instance_id()
	q["saw"] = spec.form == "beam"
	for row: Array in q.parts:
		row[0].set_meta(&"tailor_fit", {"owner":q.owner,"k":k,"saw":q.saw})
	f.set_meta(&"tailor_coat", q.owner)
	stitches[id] = q
	spent[id] = true
	note("fitted", k)
	cue("palm_runes_seal", limb.global_position)


func unpick(id: int) -> float:
	if not stitches.has(id):
		return 0.0
	var q: Dictionary = stitches[id]
	stitches.erase(id)
	for row: Array in q.parts:
		if is_instance_valid(row[0]) and row[0].get_meta(&"tailor_fit", {}).get("owner") == get_instance_id():
			row[0].remove_meta(&"tailor_fit")
	if is_instance_valid(q.f) and q.f.get_meta(&"tailor_coat", 0) == get_instance_id():
		q.f.remove_meta(&"tailor_coat")
	Volume.finish(self, q)
	return maxf(0.0, float(q.end) - age)


func work(dt: float) -> void:
	if not retired and (not is_instance_valid(source) or not source.alive or not home.live()):
		retire()
	if retired:
		return
	_finish_cuts()
	thrown = thrown.filter(_our_edge)
	super(dt)
	for q: Dictionary in stitches.values():
		if not is_instance_valid(q.f) or not q.f.alive or age >= float(q.end) or (q.f == source and coat <= 0.0) \
				or (q.f != source and not Volume.hostile(self, q.f)) or q.f.get_meta(Volume.BUSY, 0) != get_instance_id():
			unpick(q.id)


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	if retired:
		return
	super(school, at, r, energy, away)
	if school == "size":
		for q: Dictionary in stitches.values():
			for row: Array in q.parts:
				if is_instance_valid(row[0]) and row[0].global_position.distance_to(at) <= r + 0.22:
					unpick(q.id)
					note("undone")
					break


func busy() -> bool:
	return super() or not stitches.is_empty() or not _cuts.waiting.is_empty()


func retire() -> void:
	if retired:
		return
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_cut_result):
		court.hits.landed.disconnect(_cut_result)
	_cuts.waiting.clear()
	thrown = thrown.filter(_our_edge)
	super()
	for id: int in stitches.keys():
		unpick(id)
	posts.clear()
	stuck.clear()
	saw.clear()
	trap.clear()
	held = -1.0
	coat = 0.0
	hunt = Vector3.INF
	fan = Vector3.INF
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _our_edge(p):
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out, false)
	Tape.paint(self, out)
