extends "res://scripts/duel/pairs/blood_body.gd"
## Earth then Blood. The swelling moves with the struck part. A later
## blade must actually open it there. A hand cut cannot open a leg.
const KEY := &"deep_bruise"
const HOLDER := &"bruise_cast"
var marks := {}
var _spent := {}
var _sums := {}


func touched(f: Fighter, p: VoxelPart, h: HitEvent, k: float) -> void:
	if not is_instance_valid(p) or p.severed or p.missing or p.has_meta(KEY) or (p.stone and not f is Creature):
		return
	if f.has_meta(HOLDER) and f.get_meta(HOLDER) != self:
		return
	if f is Creature and (f as Creature).reactor().guarded():
		return
	var id := f.get_instance_id()
	var amount := minf(k, 1.0 - float(_spent.get(id, 0.0)))
	if amount < 0.002:
		return
	_spent[id] = float(_spent.get(id, 0.0)) + amount
	_sums[id] = int(_sums.get(id, 0)) + 1
	p.set_meta(KEY, self)
	f.set_meta(HOLDER, self)
	var local := p.to_local(h.point).clamp(-p.half_ext, p.half_ext)
	var span := float(cfg.bruise_s) * Tuning.f("combo.payload_share") * clampf(spec.power, 0.62, 1.0)
	marks[p.get_instance_id()] = {"f": f, "id": id, "p": p, "limb": p.get_instance_id(), "local": local, "k": amount,
		"order": int(p.get_meta(&"life_cut_order", 0)), "born": age, "end": age + span, "breach": -1.0, "base": 0.0, "ticked": false}
	note("swelling", p)
	note("count", _sums[id])


func _valid(row: Dictionary) -> bool:
	return not retired and home.can_hit(row.f) and is_instance_valid(row.p) and row.p.fighter == row.f \
		and not row.p.missing and not row.p.severed and row.p.has_meta(KEY) and row.p.get_meta(KEY) == self \
		and row.f.has_meta(HOLDER) and row.f.get_meta(HOLDER) == self and age < float(row.end)


func _check_cut(row: Dictionary) -> void:
	var p: VoxelPart = row.p
	var stamp := int(p.get_meta(&"life_cut_order", 0))
	if stamp == int(row.order):
		return
	row.order = stamp
	if float(row.breach) >= 0.0:
		# Do not transfer an open vein to a later wound on this part.
		row.end = age
		return
	var cut: Dictionary = p.get_meta(&"wind_cut", {})
	if cut.is_empty() or int(cut.rank) != stamp or float(cut.flow) <= 0.0 or SpellHits.cauterized(p):
		return
	if (cut.lp as Vector3).distance_to(row.local) > float(cfg.bruise_m):
		return
	row.base = minf(float(cut.flow), p.bleed + p.artery)
	if float(row.base) <= 0.0:
		return
	row.breach = age
	row.end = minf(float(row.end), age + float(cfg.breach_s))
	note("opened", p)
	cue("rock_knock", p.to_global(row.local))


## The internal payment is measured before the spill ledger starts.
## It never starts a wound emitter and cannot fill a blood bowl.
func closed_loss(f: Fighter, dt: float) -> float:
	var total := 0.0
	for row: Dictionary in marks.values():
		if row.f != f or not _valid(row) or f is Creature or row.p.has_meta(&"cocoon_dry") or row.p.has_meta(&"rime_stump"):
			continue
		_check_cut(row)
		if float(row.breach) < 0.0:
			total += float(row.k) * Tuning.f("combo.bruise_bleed.dps")
	return f.blood_lost(total / Fighter.BLEED_RATE, dt)


## Only the fresh share of a cut in the bruise can double.
func cut_bonus(p: VoxelPart) -> float:
	if not marks.has(p.get_instance_id()):
		return 0.0
	var row: Dictionary = marks[p.get_instance_id()]
	if not _valid(row) or row.f is Creature:
		return 0.0
	_check_cut(row)
	if float(row.breach) < 0.0 or p.has_meta(&"blood_finger") or p.has_meta(&"edge_flow"):
		return 0.0
	if age >= float(row.end) or SpellHits.cauterized(p) or p.has_meta(&"chilblain_hold") or p.has_meta(&"scented_cut") \
			or float(p.get_meta(&"razor_wet_until", 0.0)) > VoxelPart.clock():
		return 0.0
	var base := minf(float(row.base), p.bleed + p.artery)
	return maxf(0.0, minf(base * Tuning.f("blades.serrated_bleed_mult"), Tuning.f("blades.wound_bleed_cap")) - base)


func _clear(row: Dictionary) -> void:
	if is_instance_valid(row.p) and row.p.has_meta(KEY) and row.p.get_meta(KEY) == self:
		row.p.remove_meta(KEY)
	marks.erase(row.limb)
	_sums[row.id] = int(_sums[row.id]) - 1
	if int(_sums[row.id]) == 0 and is_instance_valid(row.f) and row.f.has_meta(HOLDER) and row.f.get_meta(HOLDER) == self:
		row.f.remove_meta(HOLDER)


func pulse(_dt: float) -> void:
	for row: Dictionary in marks.values():
		if not _valid(row):
			_clear(row)
			continue
		var p: VoxelPart = row.p
		if not row.f is Creature:
			_check_cut(row)
			if float(row.breach) >= 0.0 and (p.bleed + p.artery <= 0.0 or age >= float(row.end)):
				_clear(row)
		elif not row.ticked and age >= lerpf(float(row.born), float(row.end), 0.61):
			# A creature pays in wear, never via a fake wizard blood pool.
			# Spend this slice once through its normal director and guard.
			row.ticked = true
			if (row.f as Creature).reactor().guarded():
				continue
			var pos := p.to_global(row.local)
			var h := blow(row.f, p, pos, pos.direction_to(p.global_position), budget * float(cfg.beast_k) * float(row.k), "blood")
			if h != null:
				h.set_meta(&"bone_safe", true)
				h.set_meta(&"closed_contact", true)
				h.set_meta(&"school_trial", true)
				note("pulse", p)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "life":
		return
	if spec.form == "imbue":
		close_price(at, r, "price_sealed")
	for row: Dictionary in marks.values():
		if not _valid(row):
			continue
		var pos: Vector3 = row.p.to_global(row.local)
		if pos.distance_to(at) <= r and sees(at, pos):
			_clear(row)
			note("mended", row.p)
			cue("orb_seat", pos)


func gust(at: Vector3, r: float) -> void:
	bend(at, r)


func linger() -> bool:
	return not marks.is_empty()


func release_marks() -> void:
	for row: Dictionary in marks.values():
		_clear(row)


func paint(out: Array) -> void:
	super(out)
	Art.swelling(self, out)
