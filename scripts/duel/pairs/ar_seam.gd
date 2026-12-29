extends "res://scripts/duel/pairs/hot_blood.gd"
## Blood → Size. The calipers can only take hold after the wet edge has
## actually opened tissue. No second HitEvent, mass change or limb lock.
const Art := preload("res://scripts/duel/pairs/ar_seam_art.gd")
const Receipt := preload("res://scripts/duel/pairs/forge_contact.gd")
const Flow := preload("res://scripts/duel/pairs/edge_flow.gd")
const Lodge := preload("res://scripts/duel/pairs/lodged.gd")
const OWNER := &"blood_finger"
var reverse := false
var pending := []
var lips := {}
var stitches := []
var treated := {}
var dressing := {}


func start() -> void:
	if ev.stroke == null or ev.result == null or ev.result.glyphs.size() != 2 or not home.room.spent(ev) \
			or not Grammar.extras(spec).get("paid_in_blood", false) or ev.blood_debt <= 0.0 or not is_equal_approx(spec.blood_debt, ev.blood_debt):
		retire()
		return
	reverse = ev.result.glyphs[1].polarity == RecognitionResult.Polarity.REVERSED
	court.hits.landed.connect(_landed)
	if not reverse:
		for pen: Caster in home.room.hands():
			if is_instance_valid(pen):
				pen.cast.connect(_answer_size)
	super()


## A reversed Size centred on the injured caster folds the jaws.
## A passing Size shot or an unverified area contact carries no polarity.
func _answer_size(answer: CastEvent) -> void:
	if retired or lips.is_empty() or answer.stroke == null or answer.spec == null or answer.spec.backfire \
			or answer.spec.subject != "size" or answer.spec.payload != "" or answer.spec.form not in ["nova", "imbue"] \
			or answer.spec.polarity != RecognitionResult.Polarity.REVERSED or not home.room.paid(answer):
		return
	for q: Dictionary in lips.values():
		if _same(q) and q.f == answer.caster.f:
			undo(q.p)
			stitches.append({"p":q.p, "lp":q.lp, "born":age, "closing":true})
			cue("hand_close", q.p.global_position)


func release_look() -> Dictionary:
	return {"chunks":Art.RED, "sparks":[Art.JADE, Art.MINT], "light":Art.JADE, "shape":"scale", "n":13}


func bolt() -> void:
	fly("blood", _land, Art.dart)
	if not thrown.is_empty():
		thrown[0].kind = "cut"
		thrown[0].mass_kg = float(Grammar.element("blood").mass)
	cue("blade_air", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif hit.get("fighter") != null:
		receive(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		splash(hit.at, hit.normal, 12, 2.3, 0.052, Art.RED)
		cue("mud_splat", hit.at)


func burst() -> void:
	sweep(float(cfg.burst_m), true)
	cue("blade_air", ev.tip)


func nova() -> void:
	sweep(float(cfg.nova_m), false)
	if reverse:
		_close(source)
	cue("hand_close" if reverse else "tether_snap", ev.tip)


func beam() -> void:
	super()
	spray(0.0)
	cue("rain_blown", ev.tip)


func wall() -> void:
	super()
	cue("tether_strain", ev.tip)


func raise() -> void:
	super()
	if not line.is_empty():
		cue("chunk_rise", line[0].at)


func imbue() -> void:
	lasting = true
	if reverse:
		coat = spec.duration_s
		_close(source)
	else:
		set_coat(_spend_coat)
	cue("orb_seat", ev.tip)


func _spend_coat(h: HitEvent, p: VoxelPart) -> void:
	if not retired and coat > 0.0:
		worn(h, p)
		coat = 0.0


func eligible(f: Fighter) -> bool:
	return not retired and is_instance_valid(source) and source.alive and home.room.live() and super(f) \
		and not f.is_queued_for_deletion() and not _allied_summon(f)


func supports(f: Fighter) -> bool:
	if reverse:
		return eligible(f) and Suture.friendly(self, f) and not treated.has(f.get_instance_id())
	return super(f)


func intruder() -> Fighter:
	if not reverse:
		return super()
	if age >= float(trap.arm):
		for f: Fighter in others():
			if supports(f) and not f.in_air() and on_bed(f, trap.at, float(trap.r)):
				return f
	return null


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if not supports(f) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed:
		return
	if reverse:
		_close(f)
		return
	var way := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, way, at, "blood"):
		return
	var h := blow(f, p, at, way, budget * float(cfg.hit_k), "blood", "cut")
	if h == null:
		return
	h.set_meta(&"edge_stamp", get_instance_id())
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"depth_k", by_size("depth"))
	h.wet = float(Grammar.element("blood").wet)
	SpellHits.set_edge(h, way.cross(UP).normalized() * float(cfg.edge_m))
	eats(h, float(cfg.pit_m) * minf(1.0, sqrt(spec.power)))
	var q := Receipt.ticket(self, h, f, p)
	q.old = _nearest(f, p, h.point) if not f is Creature else {}
	pending.append(q)


func _step_size() -> float:
	return Tuning.f("combo.blood_size.wound_step") * minf(1.0, spec.power * Tuning.f("combo.payload_share") / Tuning.f("blood.power"))


func _live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and p.is_inside_tree() and not p.is_queued_for_deletion() and not p.stone and not p.freeze \
		and not p.missing and not p.severed and not p.stump and not SpellHits.cauterized(p) and p.bleed + p.artery > 0.0 \
		and not p.has_meta(&"chilblain_hold") and not p.has_meta(&"cocoon_dry")


func _site(p: VoxelPart) -> Dictionary:
	if not _live(p) or p.has_meta(OWNER) or p.has_meta(&"scented_cut") or p.has_meta(&"deep_bruise"):
		return {}
	if p.has_meta(&"razor_wet_until") and VoxelPart.clock() < float(p.get_meta(&"razor_wet_until")):
		return {}
	var cut: Dictionary = p.get_meta(&"wind_cut", {})
	if cut.is_empty() or cut.rank != p.get_meta(&"life_cut_order", 0) or cut.normal.is_zero_approx():
		return {}
	return {"p":p, "f":p.fighter, "lp":cut.lp, "normal":cut.normal, "rank":cut.rank, "base":minf(cut.flow, p.bleed + p.artery)}


func _nearest(f: Fighter, fresh: VoxelPart, at: Vector3) -> Dictionary:
	var best := {}
	var gap := float(cfg.near_m)
	for p: VoxelPart in Suture.wounds(f):
		if p == fresh:
			continue
		var q := _site(p)
		if not q.is_empty():
			var distance := p.to_global(q.lp).distance_to(at)
			if distance < gap:
				best = q
				gap = distance
	return best


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or h.get_meta(&"edge_stamp", 0) != get_instance_id():
		return
	Receipt.receive(pending, h, f, p, res)
	for q: Dictionary in pending.duplicate():
		if q.h != h or q.story:
			continue
		pending.erase(q)
		if Receipt.outcome(self, q) != 1 or res.get("cloth_only", false) or res.get("deflected", false):
			return
		_recoil(q)
		var delta := float(h.get_meta(&"edge_delta", 0.0))
		if delta <= 0.0 or not Flow.tissue(res, p) or not _live(p):
			note("no_opening")
			return
		if p.get_meta(&"life_cut_order", 0) == h.get_meta(&"edge_order", 0):
			p.open_wound(p.to_local(h.point), p.global_basis.inverse() * h.normal, false, 0.0, delta)
		var fresh := _site(p)
		if fresh.is_empty():
			return
		fresh.base = minf(delta, fresh.base)
		var allowance := float(cfg.bleed_max) * _step_size()
		var old: Dictionary = q.old
		var two: bool = not old.is_empty() and _same(old) and old.p.to_global(old.lp).distance_to(p.to_global(fresh.lp)) <= float(cfg.near_m)
		var cells := ceili(float(cfg.lip_cells) * _step_size())
		if not _spread(fresh, allowance * 0.5 if two else allowance, cells):
			return
		if two and _spread(old, allowance - float(fresh.gain), cells):
			_tug(old)
			note("neighbour", old.p)
		note("opened", p)
		cue("impact_blades_body", h.point)


func _recoil(q: Dictionary) -> void:
	var way: Vector3 = q.h.velocity.slide(UP).normalized()
	var speed := float(cfg.push_mps) * minf(1.0, sqrt(spec.power)) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(q.f, flat_aim() if way.is_zero_approx() else way, speed, Art.pay(), "blood")
	splash(q.h.point, q.h.normal + UP * 0.37, 9, 2.4, 0.048, Art.RED)


func _same(q: Dictionary) -> bool:
	return _live(q.p) and q.p.fighter == q.f and eligible(q.f) and not Suture.friendly(self, q.f) \
		and q.p.get_meta(&"life_cut_order", 0) == q.rank


func _spread(q: Dictionary, allowance: float, cells: int) -> bool:
	var p: VoxelPart = q.p
	if p.has_meta(OWNER) or allowance <= 0.0 or cells <= 0:
		return false
	q.gain = minf(allowance, float(q.base) * _step_size())
	q.cells = _trim(p, q.lp, q.normal, cells)
	if q.cells <= 0:
		return false
	q.born = age
	q.id = p.get_instance_id()
	lips[q.id] = q
	p.set_meta(OWNER, self)
	return true


## A shallow strip of soft tissue contiguous with an exposed face.
## Respect the same minimum remainder and falling chips as a body hit.
func _trim(p: VoxelPart, lp: Vector3, normal: Vector3, count: int) -> int:
	var spare := p.alive_count - ceili(Tuning.f("chip.keep_share") * p.fx.size())
	var pitch := p.vf * p.part_scale
	var pick := []
	var surface := HitChips._layers(p, p.voxels_within(lp, float(cfg.edge_m) * 0.5), 1)
	for i: int in surface:
		if not p.alive[i] or p.bone[i] or p.organ[i] != 0:
			continue
		var offset := p.local_of(i) - lp
		if absf(offset.dot(normal)) > pitch * 1.65:
			continue
		pick.append(i)
	pick.sort_custom(func(a:int,b:int): return p.local_of(a).distance_squared_to(lp) < p.local_of(b).distance_squared_to(lp))
	var indices := pick.slice(0, maxi(0, mini(spare, count)))
	if indices.is_empty():
		return 0
	var removed := p.remove_voxels(indices, false)
	var receipt := {"removed":[{"part":p, "indices":indices, "voxels":removed, "chip":true}]}
	ClothLayer.after_chips(p.fighter, p, receipt)
	HitChips.crumbs(receipt, 0.0)
	return removed.size()


func vein_flow(p: VoxelPart, pb: float, pa: float, _dt: float) -> float:
	var q: Dictionary = lips.get(p.get_instance_id(), {})
	if q.is_empty() or not _same(q) or age >= float(q.born) + float(cfg.flow_s) or p.has_meta(&"scented_cut") or p.has_meta(&"deep_bruise"):
		return 0.0
	if p.has_meta(&"razor_wet_until") and VoxelPart.clock() < float(p.get_meta(&"razor_wet_until")):
		return 0.0
	var base := pb + pa
	var cap := Tuning.f("blades.wound_bleed_cap")
	return maxf(0.0, minf(cap - base, minf(q.gain, base * _step_size())))


## Only a double opening pulls at a wizard's stride. A creature has
## sections instead of limb bleed, so one confirmed loss is its analogue.
func _tug(q: Dictionary) -> void:
	var f: Fighter = q.f
	var span := float(cfg.pull_s) * minf(1.0, _step_size() / Tuning.f("combo.blood_size.wound_step"))
	if f is Creature and (f.boss or f.reactor().guarded() or f.has_meta(&"wrung_wound")):
		return
	if f.slow_timer > 0.0 or Knockback.guarded(f) or not RuneTrap.claim_control(f, span):
		return
	q.until = age + span
	if f is Creature:
		f.set_meta(&"wrung_wound", float(cfg.pace))
	else:
		f.slow(span, float(cfg.pace))
	note("tug", f)


func _free_tug(q: Dictionary) -> void:
	if not q.has("until") or not is_instance_valid(q.f):
		return
	var f: Fighter = q.f
	if f is Creature:
		if is_equal_approx(float(f.get_meta(&"wrung_wound", 1.0)), float(cfg.pace)):
			f.remove_meta(&"wrung_wound")
	elif is_equal_approx(f.slow_factor, float(cfg.pace)) and f.slow_timer <= float(q.until) - age + 0.02:
		f.slow_timer = 0.0
	q.erase("until")


func _drop(q: Dictionary) -> void:
	_free_tug(q)
	lips.erase(q.id)
	if is_instance_valid(q.p) and q.p.has_meta(OWNER) and is_same(q.p.get_meta(OWNER), self):
		q.p.remove_meta(OWNER)


func undo(p: VoxelPart) -> void:
	var q: Dictionary = lips.get(p.get_instance_id(), {})
	if not q.is_empty():
		_drop(q)
		note("undone", p)


func _close(f: Fighter) -> void:
	if not reverse or not supports(f):
		return
	for p: VoxelPart in Suture.wounds(f):
		if not _live(p) or p.fighter != f:
			continue
		if p.has_meta(OWNER):
			var owner := p.get_meta(OWNER) as Node
			if not is_instance_valid(owner) or owner.get_script() != get_script():
				continue
			owner.undo(p)
		var ratio := minf(_step_size(), float(cfg.close_max) / (p.bleed + p.artery))
		if spec.form == "imbue":
			# Tighten one measured step gradually. Never move a partly used
			# dressing to another wound, or give the casting price back.
			dressing = {"p":p, "rank":p.get_meta(&"life_cut_order", 0), "remaining":ratio * (p.bleed + p.artery)}
		else:
			p.bleed *= 1.0 - ratio
			p.artery *= 1.0 - ratio
		treated[f.get_instance_id()] = true
		stitches.append({"p":p, "lp":p.get_meta(&"wind_cut", {}).get("lp", Vector3.ZERO), "born":age})
		note("closed", p)
		cue("hand_close", p.global_position)
		return


func _tighten(dt: float) -> void:
	if dressing.is_empty():
		_close(source)
		return
	var p: VoxelPart = dressing.p
	if not eligible(source) or not _live(p) or p.fighter != source or p.get_meta(&"life_cut_order", 0) != dressing.rank:
		dressing.clear()
		return
	var flow := p.bleed + p.artery
	var take := minf(dressing.remaining, minf(flow * _step_size(), dt * float(cfg.close_max) / spec.duration_s))
	var ratio := 1.0 - take / flow
	p.bleed *= ratio
	p.artery *= ratio
	dressing.remaining -= take
	if dressing.remaining <= 0.0:
		dressing.clear()


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life" and not retired:
		close_price(at, r, "price_sealed")
		if told.has("price_sealed"):
			if spec.form == "beam" and ev.held_fn.is_valid():
				var pen := ev.held_fn.get_object() as Caster
				if pen != null and pen.beam_state().get("ev") == ev:
					pen.beam_state().clear()
			retire()
			return
		for q: Dictionary in lips.values():
			if _same(q) and at.distance_to(q.p.to_global(q.lp)) <= r and sees(at, q.p.to_global(q.lp)):
				_drop(q)
				note("sealed")


func water(at: Vector3, r: float) -> void:
	wet_field(at, r)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or source.is_queued_for_deletion() or not home.room.live():
		retire()
		return
	if reverse:
		help_in_flight(_land)
		if coat > 0.0:
			_tighten(dt)
	super(dt)
	for q: Dictionary in pending.duplicate():
		var result := Receipt.outcome(self, q)
		if result == 0:
			continue
		pending.erase(q)
		if result == 1 and q.story:
			_recoil(q)
			var mark := {"p":q.p, "f":q.f, "born":age, "anchor":Lodge.new(q.f, q.p, q.h.point, q.h.normal)}
			if mark.anchor.holds():
				_tug(mark)
				stitches.append(mark)
			note("section", q.p)
	for q: Dictionary in lips.values():
		if not _same(q) or not is_same(q.p.get_meta(OWNER, null), self) or age >= float(q.born) + float(cfg.flow_s):
			_drop(q)
	for q: Dictionary in stitches.duplicate():
		var gone: bool = not is_instance_valid(q.p) or q.p.missing or q.p.severed or age - q.born >= 0.65
		if q.has("anchor"):
			gone = gone or not q.anchor.holds() or not eligible(q.f) or q.f.reactor().guarded()
		if gone or age >= float(q.get("until", INF)):
			_free_tug(q)
		if gone:
			stitches.erase(q)


func busy() -> bool:
	return super() or not pending.is_empty() or not lips.is_empty() or not stitches.is_empty()


func _clean() -> void:
	for q: Dictionary in stitches:
		_free_tug(q)
	stitches.clear()
	for q: Dictionary in lips.values():
		_drop(q)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	pending.clear()
	dressing.clear()
	flashes.clear()


func retire() -> void:
	super()
	_clean()


func _exit_tree() -> void:
	_clean()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
