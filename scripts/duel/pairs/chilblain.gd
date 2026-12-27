extends "res://scripts/duel/pairs/red_rime.gd"
## Ice then Blood. Pause attached wounds in their natural drain path.
## Never save a bleed to write it back later. A stitch stays a stitch.
const KEY := &"chilblain_hold"
var seals := {}
var links := {}
var _last_beam := {}
var _opened := {}
var _shell_open := false


func start() -> void:
	for pen: Caster in home.room.hands():
		if is_instance_valid(pen):
			pen.cast.connect(_fire_cast)
	super()


func _fire_cast(e: CastEvent) -> void:
	if retired or e.spec == null or e.spec.subject != "fire" or e.spec.backfire or not is_instance_valid(e.caster):
		return
	var f: Fighter = e.caster.f
	if is_instance_valid(f) and seals.has(f.get_instance_id()) and home.room.spent(e):
		_thaw(seals[f.get_instance_id()], "fire_cast")


func _wounded(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing and not SpellHits.cauterized(p) \
		and (p.bleed > 0.0 or p.artery > 0.0 or (p.stump and p.stump_t < 12.0))


func _old(f: Fighter) -> bool:
	if f is Creature:
		return (f as Creature).lost_fraction() > 0.001
	for p: VoxelPart in f.parts:
		if _wounded(p):
			return true
	return false


func before_hit(f: Fighter, h: HitEvent) -> void:
	h.set_meta(&"older_cuts", _old(f))


func after_hit(f: Fighter, p: VoxelPart, h: HitEvent) -> void:
	if spec.form == "nova":
		# The outward shards do not give the caster's risky pause to enemies.
		return
	_freeze(f, p, h.point, h.get_meta(&"older_cuts", false))


func nova() -> void:
	_freeze(source, null, source.torso.global_position, true)
	super()


func imbue() -> void:
	set_coat(_shell)
	_freeze(source, null, source.torso.global_position, true)
	cue("ice_grow", source.torso.global_position)


func _shell(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p) or not is_instance_valid(source) or _shell_open:
		return
	if not told.has("shed"):
		note("shed", p)
		splash(h.point, UP, 9, 2.1, 0.047, Art.RIME, 0.64)
	# New wounds can join the batch but cannot move its original deadline.
	_freeze(source, p, h.point, true)


func held_over(f: Fighter, _from: Vector3, _to: Vector3) -> void:
	if is_instance_valid(f):
		_last_beam[f.get_instance_id()] = age


func _freeze(f: Fighter, struck_part: VoxelPart, at: Vector3, older: bool) -> void:
	if retired or not is_instance_valid(f) or not f.alive or (f != source and not home.can_hit(f)):
		return
	if f is Creature and (f as Creature).reactor().guarded():
		return
	var id := f.get_instance_id()
	if _opened.has(id) and not seals.has(id):
		return
	var span := Tuning.f("combo.chilblain.hold_s") * clampf(spec.power * Tuning.f("combo.payload_share"), 0.55, 1.0)
	if spec.form in ["beam", "imbue"]:
		span = maxf(0.0, spec.duration_s - age)
	var batch: Dictionary = seals.get(id, {"id": id, "f": f, "surge": older, "end": age + span,
		"crack": -1.0, "cuts": [], "born": age})
	if float(batch.crack) >= 0.0 or span <= 0.0:
		return
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.has_meta(KEY):
			continue
		if f is Creature:
			if p != struck_part:
				continue
		elif not _wounded(p):
			continue
		var local := p.to_local(at).clamp(-p.half_ext, p.half_ext)
		if p != struck_part and not p.runs.is_empty():
			local = p.runs.back().lp
		var cut := {"p": p, "part": p.get_instance_id(), "batch": id, "local": local,
			"order": int(p.get_meta(&"life_cut_order", 0)),
			"flow": p.bleed, "artery": p.artery, "stump": p.stump and p.stump_t < 12.0}
		p.set_meta(KEY, self)
		# The wet crescent's modifier lasts until dry or frozen. Ending
		# it here also prevents two multipliers stacking at thaw.
		if p.has_meta(&"razor_wet_until"):
			p.remove_meta(&"razor_wet_until")
		links[cut.part] = cut
		batch.cuts.append(cut)
		# The next natural tick restarts only still-open emitters.
		for drip: Dictionary in p.drips:
			if is_instance_valid(drip.node):
				drip.node.emitting = false
				drip.em = false
		for spurt: Dictionary in p.spurts:
			if is_instance_valid(spurt.node):
				spurt.node.emitting = false
				spurt.on = false
	if batch.cuts.is_empty():
		return
	if not seals.has(id):
		_opened[id] = true
		seals[id] = batch
		note("sealed", f)
		cue("ice_grow", at)
	note("wounds", batch.cuts.size())


## Called only for parts bearing this cast's seal. New bleeding above
## the original ceiling is never doubled. A later cut on another part
## has no tag at all. Natural clotting resumes on the same thaw tick.
func chilled_flow(p: VoxelPart, fresh: float, arterial: float) -> float:
	var id := p.get_instance_id()
	if retired or not links.has(id):
		return fresh + arterial
	var cut: Dictionary = links[id]
	if not seals.has(cut.batch) or not _same_wound(cut):
		return fresh + arterial
	var batch: Dictionary = seals[cut.batch]
	var original := minf(fresh, float(cut.flow)) + minf(arterial, float(cut.artery))
	if float(batch.crack) < 0.0:
		return fresh + arterial - original if fresh + arterial > original else -1.0
	if not batch.surge or age >= float(batch.end):
		return fresh + arterial
	if cut.stump and p.stump:
		original += 2.5 * maxf(0.0, 1.0 - p.stump_t / 12.0)
	return fresh + arterial + original * (Tuning.f("blades.serrated_bleed_mult") - 1.0)


func _owns(cut: Dictionary) -> bool:
	return is_instance_valid(cut.p) and cut.p.has_meta(KEY) and cut.p.get_meta(KEY) == self


func _same_wound(cut: Dictionary) -> bool:
	return _owns(cut) and int(cut.p.get_meta(&"life_cut_order", 0)) == int(cut.order)


func _remove(cut: Dictionary) -> void:
	if _owns(cut):
		cut.p.remove_meta(KEY)
	links.erase(cut.part)
	if seals.has(cut.batch):
		var batch: Dictionary = seals[cut.batch]
		batch.cuts.erase(cut)
		if batch.cuts.is_empty():
			seals.erase(cut.batch)


## Air then Blood can peel one seal without touching the other wounds.
func peel_cut(p: VoxelPart) -> bool:
	if not is_instance_valid(p) or not links.has(p.get_instance_id()):
		return false
	var cut: Dictionary = links[p.get_instance_id()]
	if not _same_wound(cut) or not seals.has(cut.batch) or float(seals[cut.batch].crack) >= 0.0:
		return false
	_remove(cut)
	note("peeled", p)
	return true


func _thaw(batch: Dictionary, reason: String) -> void:
	if float(batch.crack) >= 0.0 or not is_instance_valid(batch.f) or not is_instance_valid(batch.f.torso):
		return
	if spec.form == "imbue":
		_shell_open = true
		coat = 0.0
	batch.crack = age
	batch.end = age + Tuning.f("combo.chilblain.burst_s")
	note("thawed", batch.f)
	note(reason, batch.f)
	cue("ice_crack", batch.f.torso.global_position)
	for cut: Dictionary in batch.cuts:
		if not _same_wound(cut) or cut.p.severed or cut.p.missing:
			continue
		var p: VoxelPart = cut.p
		var pos := p.to_global(cut.local)
		splash(pos, UP, 6, 1.3, 0.037, Art.RUBY, 0.31)
		if batch.f is Creature and batch.surge and home.can_hit(batch.f) and not (batch.f as Creature).reactor().guarded():
			# Creatures have a wear ledger, no wizard bleed_tick. Reopen
			# a previously injured core once through the room's own hook.
			var h := blow(batch.f, p, pos, UP, budget * float(cfg.beast_k), "blood", "cut")
			if h != null:
				h.set_meta(&"bone_safe", true)
				h.set_meta(&"school_trial", true)
				h.set_meta(&"depth_k", 0.13)
				note("reopened", p)


func _hot(f: Fighter) -> bool:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		if is_instance_valid(Matter.current) and float(Matter.current.read(p).heat) > float(cfg.heat):
			return true
		for spot: Dictionary in p.spots:
			if spot.kind == "fire" and spot.t > 0.0:
				return true
	return false


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for batch: Dictionary in seals.values():
		for cut: Dictionary in batch.cuts.duplicate():
			if not _same_wound(cut) or not is_instance_valid(batch.f) or not batch.f.alive or cut.p.severed or cut.p.missing \
					or (not batch.f is Creature and not _wounded(cut.p)) or (float(batch.crack) >= 0.0 and age >= float(batch.end)):
				_remove(cut)
		if batch.cuts.is_empty() or float(batch.crack) >= 0.0:
			continue
		if _hot(batch.f):
			_thaw(batch, "heated")
		elif spec.form == "beam" and (held < 0.0 or age - float(_last_beam.get(batch.id, -1.0)) > float(cfg.beam_grace_s)):
			_thaw(batch, "released")
		elif age >= float(batch.end) or (spec.form == "imbue" and coat <= 0.0):
			_thaw(batch, "expired")


func flame(at: Vector3, r: float) -> void:
	super(at, r)
	for batch: Dictionary in seals.values():
		if is_instance_valid(batch.f) and brushes(batch.f, at, r) != null and sees(at, batch.f.torso.global_position):
			_thaw(batch, "heated")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "life":
		return
	for cut: Dictionary in links.values():
		if not _same_wound(cut) or not seals.has(cut.batch) or float(seals[cut.batch].crack) >= 0.0:
			continue
		var p: VoxelPart = cut.p
		var point := p.to_global(cut.local)
		if point.distance_to(at) > r or not sees(at, point):
			continue
		# Only the covered share closes. No resurrection, debt refund or
		# arbitrary healing of newer damage on the same part.
		p.bleed = maxf(0.0, p.bleed - float(cut.flow))
		p.artery = maxf(0.0, p.artery - float(cut.artery))
		if cut.stump and p.stump:
			p.stump_t = maxf(p.stump_t, 12.0)
		_remove(cut)
		note("mended", p)
		cue("orb_seat", point)


func busy() -> bool:
	return super() or not seals.is_empty()


func _clear_seals() -> void:
	for cut: Dictionary in links.values():
		_remove(cut)


func retire() -> void:
	super()
	_clear_seals()


func _exit_tree() -> void:
	_clear_seals()
	super()


func paint(out: Array) -> void:
	super(out)
	Art.seals(self, out)
