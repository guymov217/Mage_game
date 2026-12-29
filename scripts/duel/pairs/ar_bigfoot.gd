extends "res://scripts/duel/pairs/force_order.gd"
## White force binds a single joint. The queue (or the director) chooses
## the receiver. A carrier, a reservation or a nearby wound cannot bind it.
const Gauge := preload("res://scripts/duel/pairs/ar_bigfoot_art.gd")
const Volume := preload("res://scripts/duel/pairs/measure_body.gd")
const Contact := preload("res://scripts/duel/pairs/forge_contact.gd")
var small := false
var loads := []
var snaps := []
var _receipts := Volume.Contacts.new()
var _reply := {}


func start() -> void:
	if ev.result != null and ev.result.glyphs.size() > 1:
		small = ev.result.glyphs[1].polarity == RecognitionResult.Polarity.REVERSED
	super()


func release_look() -> Dictionary:
	return Gauge.release_look()


func _send(d: Vector3, k: float) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("arcane", budget * k, _contact.bind(k), Gauge.flight.bind(calm, spec.form == "burst", small), ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.mass_kg = k * float(cfg.bolt_kg)
		p.g = 0.0
		p.can_sever = false
		p.kind = "blunt"
		p.set_meta(&"violet_share", k)


func _contact(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if Contact.own_flight(self, p):
		super(p, hit, k)


func eligible(f: Fighter) -> bool:
	return Volume.hostile(self, f) and not f.is_queued_for_deletion() and not f.untouchable and home.live() and _allowed(f)


func _intact(f: Fighter, p: VoxelPart) -> bool:
	return _live(p) and p.fighter == f and p in f.parts and not p.is_queued_for_deletion() and not p.stone and not p.freeze


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> bool:
	if not eligible(f) or not _intact(f, p) or _touched.has(f.get_instance_id()):
		return false
	var way := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, way, at, "arcane"):
		return false
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f, p, at, way, budget * k * float(cfg.hit_k), "arcane")
	if h == null:
		return false
	_touched[f.get_instance_id()] = true
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	if f is Creature and trial_id > 0:
		h.set_meta(&"gauge_body", true)
	eats(h, float(cfg.gouge_m) * minf(1.0, sqrt(spec.power * k)))
	_receipts.watch(h, f, p, cells, self, {"way":way, "share":k})
	return true


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if not _receipts.waiting.has(h):
		return
	if not robe_contact(res) or res.get("blocked", false) or (not f is Creature and not res.has("dmg")):
		_receipts.waiting.erase(h)
	elif _receipts.read(h, f, p, res) and not f is Creature and is_instance_valid(source):
		_settle()


func _settle() -> void:
	for q: Dictionary in _receipts.take(self):
		var f: Fighter = q.f
		var p: VoxelPart = q.h.get_meta(&"forge_arrival", {}).get("receiver") if q.has("arrival") else q.p
		if not eligible(f) or not _intact(f, p):
			continue
		var axis: Vector3 = q.way.slide(UP).normalized()
		pay_off(f, flat_aim() if axis.is_zero_approx() else axis, float(cfg.push_mps) * sqrt(q.share), Art.pay(false), "arcane")
		_open(q.h.point, q.way)
		note("hit", p)
		_bind(f, p, q.h.point)


func _bind(f: Fighter, p: VoxelPart, point: Vector3) -> void:
	if retired or (f != source and not eligible(f)) or not _intact(f, p) or f.has_meta(Volume.BUSY) or p.has_meta(Volume.PART_OWNER) or p.hanging:
		return
	var boss := f is Creature and (f as Creature).boss
	var span := float(cfg.hold_s) * Tuning.f("combo.payload_share") * clampf(home.room.dazes(f), 0.0, 1.0)
	if f == source:
		span = coat
	elif Knockback.guarded(f) or (f is Creature and ((f as Creature).reactor().guarded() or home.room.yields(f) <= 0.0)):
		return
	elif Tuning.i("combo.zone_control_hits") <= 0 or not RuneTrap.claim_control(f, span):
		note("immune")
		return
	var k := Tuning.f("size.payload_step_down" if small else "size.payload_step_up")
	k = lerpf(1.0, clampf(k, Tuning.f("size.min_scale"), Tuning.f("size.max_scale")), float(cfg.boss_share) if boss else 1.0)
	var delta := p.mass * (pow(k, Tuning.f("size.mass_exponent")) - 1.0)
	var q := {"f":f, "id":f.get_instance_id(), "part":p, "parts":[[p,delta]], "factor":k,
		"start":age, "end":age + span, "last":age, "at":point, "local":p.to_local(point), "boss":boss}
	f.set_meta(Volume.BUSY, get_instance_id())
	p.set_meta(Volume.PART_OWNER, get_instance_id())
	p.set_meta(Volume.BULK, k)
	p.mass += delta
	if f is Creature:
		_section(f, p, point, q)
	else:
		var limb := String(p.part_name)
		if limb.begins_with("shin") or limb.begins_with("thigh"):
			p.set_meta(&"ar_bigfoot_stride", cfg.tiny_stride if small else cfg.heavy_stride)
		elif limb.begins_with("forearm") or limb.begins_with("upperArm"):
			q["side"] = limb.right(1)
			f.set_meta(&"ar_bigfoot_arm", {"side":q.side, "motor":_reach.bind(q)})
		p.draw_now()
	loads.append(q)
	note("scaled", p)
	cue("palm_runes_seal", point)


# A director body can represent several animated sections. Only the
# surviving skin nearest this crater may carry the calipers.
func _section(a: Creature, p: VoxelPart, point: Vector3, q: Dictionary) -> void:
	var cell := a._nearest(point)
	if cell.x < 0 or a.body_for(a._section(cell)) != p:
		return
	var v := a.visual
	var mesh: MeshInstance3D = v._parts[v._ids[v._slots[cell]]]
	q["cell"] = cell
	q["skin"] = mesh
	mesh.scale *= float(q.factor)
	v.set_meta(&"ar_bigfoot_section", q)


# Only the joint motor follows this heavier, longer lever. The other
# arm, cursor, glyph clock, wand dimensions and camera are untouched.
func _reach(target: Vector3, shoulder: Vector3, dt: float, q: Dictionary) -> Vector3:
	var wish := (target - shoulder) * float(cfg.tiny_reach if small else cfg.heavy_reach)
	if q.f == source:
		wish = Vector3(0.0, 0.04, 0.54) * float(q.f.S)
	elif not small:
		wish -= UP * float(cfg.sag_m)
	var prev: Vector3 = q.get("mark", target - shoulder)
	q.mark = prev.lerp(wish, 1.0 - exp(-dt / float(cfg.drag_s)))
	return shoulder + (q.mark as Vector3)


func measured_stride(f: Creature) -> float:
	for q: Dictionary in loads:
		if q.f == f and age < q.end and eligible(f) and _intact(f, q.part):
			return lerpf(1.0, float(cfg.creature_stride), float(cfg.boss_share) if q.boss else 1.0)
	return 1.0


func nova() -> void:
	var at := source.torso.global_position
	for f: Fighter in others():
		var p := brushes(f, at, float(cfg.nova_m))
		if _live(p):
			var point := skin_at(f, at) if f is Creature else p.global_position
			if sees(at, point):
				_touch(f, p, point, point - at, 1.0)
	cue("hand_open", at)


func _watch() -> void:
	for site: Dictionary in sites.duplicate():
		if age >= spec.duration_s:
			sites.erase(site)
			continue
		if age < site.ready:
			continue
		var mid: Vector3 = site.at + UP
		var reach := float(cfg.wall_m if spec.form == "wall" else cfg.rise_m)
		for f: Fighter in others():
			if not eligible(f) or struck.has(f.get_instance_id()):
				continue
			var p := Palm.hand(f, mid) if spec.form == "wall" and not f is Creature else brushes(f, mid, reach)
			if not _live(p):
				continue
			var point := skin_at(f, mid) if f is Creature else p.global_position
			if mid.distance_to(point) <= reach and sees(mid, point):
				_touch(f, p, point, point - mid, 1.0)


func leg(f: Fighter) -> VoxelPart:
	var best: VoxelPart
	for p: VoxelPart in RuneTrap.shins_of(f):
		if _intact(f, p) and (best == null or p.global_position.distance_to(trap.at) < best.global_position.distance_to(trap.at)):
			best = p
	return best


func clothe() -> void:
	var side := "L" if ev.caster.wand_side() == "R" else "R"
	var p: VoxelPart = source.by_name.get("forearm" + side)
	if _live(p):
		_bind(source, p, p.global_position)
	if loads.is_empty():
		coat = 0.0
	else:
		source.set_meta(&"ar_bigfoot_guard", _brace)


# The free hand takes a share of one frontal impact. Damage is local
# to this receiver. The original missile and the push keep their power.
func _brace(h: HitEvent, wound: Dictionary) -> void:
	if retired or coat <= 0.0 or loads.is_empty() or not _intact(source, loads.front().part):
		return
	if h.has_meta(&"attacking_creature"):
		var attacker := instance_from_id(int(h.get_meta(&"attacking_creature"))) as Creature
		if not is_instance_valid(attacker) or not Volume.hostile(self, attacker):
			return
	elif h.caster_id == source.slot or SpellHits.teammate(h.caster_id, source):
		return
	if Vector3(sin(source.yaw), 0.0, cos(source.yaw)).dot(wound.dir) >= 0.0:
		return
	wound.impulse *= float(cfg.guard_k)
	wound.crush *= float(cfg.guard_k)
	note("braced", loads.front().part)


func answer(h: HitEvent, p: VoxelPart) -> void:
	_reply = coat_hit(h, p.global_position)
	coat = 0.0


func _answer_near() -> void:
	var reply := _reply
	_reply = {}
	for f: Fighter in others():
		if not coat_from(f, reply) or not eligible(f):
			continue
		var p := brushes(f, reply.at, float(cfg.coat_m))
		if _live(p):
			var point := skin_at(f, reply.at) if f is Creature else p.global_position
			if sees(reply.at, point):
				_touch(f, p, point, point - (reply.at as Vector3), float(cfg.answer_share))
		break


func sustain(f: Fighter, _dt: float) -> void:
	for q: Dictionary in loads:
		if q.f == f and (f is Creature or ray.hit.get("part") == q.part):
			q.last = age
			if not told.has("sustained"):
				note("sustained")


func work(dt: float) -> void:
	if not home.live() or not is_instance_valid(source) or not source.alive or source.is_queued_for_deletion():
		retire()
		return
	thrown = thrown.filter(func(p): return Contact.own_flight(self, p))
	super(dt)


func advance(_dt: float) -> void:
	_settle()
	if not _reply.is_empty():
		_answer_near()
	for q: Dictionary in loads.duplicate():
		if not is_instance_valid(q.f) or not q.f.alive or q.f.is_queued_for_deletion() or not is_instance_valid(q.part) or not _intact(q.f, q.part) or q.part.hanging or age >= q.end \
				or q.f.get_meta(Volume.BUSY, 0) != get_instance_id() or (q.f != source and not eligible(q.f)) or (q.f == source and coat <= 0.0) \
				or (spec.form == "beam" and (held < 0.0 or age - float(q.last) > float(cfg.beam_grace_s))):
			_restore(q)
		elif q.has("cell"):
			if not is_instance_valid(q.f.visual) or not q.f.visual.cells.has(q.cell):
				_restore(q)
			else:
				q.at = q.f.cell_world(q.cell)
		else:
			q.at = q.part.to_global(q.local * float(q.factor))
	snaps = snaps.filter(func(q): return age - float(q.t) < 0.32)


func _restore(q: Dictionary) -> void:
	loads.erase(q)
	if is_instance_valid(q.f) and q.f.get_meta(Volume.BUSY, 0) == get_instance_id():
		if q.has("side"):
			q.f.remove_meta(&"ar_bigfoot_arm")
		if q.f == source:
			q.f.remove_meta(&"ar_bigfoot_guard")
			coat = 0.0
	if is_instance_valid(q.part) and q.part.get_meta(Volume.PART_OWNER, 0) == get_instance_id():
		q.part.remove_meta(&"ar_bigfoot_stride")
	if q.has("skin") and is_instance_valid(q.f) and is_instance_valid(q.f.visual):
		q.f.visual.remove_meta(&"ar_bigfoot_section")
	Volume.finish(self, q)
	if is_instance_valid(q.part) and q.part.is_inside_tree() and is_instance_valid(q.f) and not q.f is Creature:
		if q.part.severed and not q.part.missing:
			q.part.weigh_as_left()
		q.part.draw_now()


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	if school == "size":
		cancel_at(at, r, school)
	else:
		super(school, at, r, energy, away)


func cancel_at(at: Vector3, r: float, school: String) -> void:
	for h: HitEvent in _receipts.waiting.keys():
		if h.point.distance_to(at) <= r:
			_receipts.waiting.erase(h)
	for q: Dictionary in loads.duplicate():
		if q.at.distance_to(at) <= r or (is_instance_valid(q.part) and q.part.global_position.distance_to(at) <= r):
			snaps.append({"at":q.at, "t":age})
			cue("hand_open", q.at)
			_restore(q)
			note("undone", school)


func active() -> bool:
	return not loads.is_empty() or not snaps.is_empty() or not _receipts.waiting.is_empty() or not _reply.is_empty()


func clear_objects() -> void:
	_receipts.waiting.clear()
	_reply.clear()
	for q: Dictionary in loads.duplicate():
		_restore(q)


func paint(out: Array) -> void:
	Gauge.paint(self, out, 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age)
