extends "res://scripts/duel/pairs/transmute_cast.gd"
## Both castings use the same short lease on an actual piece of clothing.
## The hand brings its own object. A bead instead changes the whole receiver.
const Cargo := preload("res://scripts/duel/pairs/lime_cargo.gd")
const Catch := preload("res://scripts/duel/pairs/lime_catch.gd")
const Amber := preload("res://scripts/duel/pairs/lime_art.gd")
const Glove := preload("res://scripts/duel/pairs/wand_fastener.gd")
const TAG := &"resin_burden"
var bonds := {}
var clasp := {}
var load_n := 0
var grip_lost := false
var trips := []
var _pending := {}
var _direct := false
var _focus := 0


func start() -> void:
	var net := Catch.new()
	net.bind(self)
	court.hits.landed.connect(_knock)
	super()


func release_look() -> Dictionary:
	return Amber.release(spec.subject == "alchemy")


func imbue() -> void:
	clasp = Glove.varnish(self)
	super()


func _shed(h: HitEvent, part: VoxelPart) -> void:
	super(h, part)
	if coat <= 0.0:
		Glove.uncoat(clasp)


func has_space() -> bool:
	return load_n < Tuning.i("combo.birdlime.debris_n")


func filled(q: Dictionary) -> bool:
	return q.get("stock", []).size() >= Tuning.i("combo.birdlime.pieces")


func valid_bond(h: Dictionary) -> bool:
	if h.is_empty() or not is_instance_valid(h.f) or not is_instance_valid(h.p) or not h.f.alive:
		return false
	if not _still_opposed(h.f) or h.p.severed or h.p.missing or h.p.fighter != h.f or h.f.get_meta(TAG, 0) != get_instance_id():
		return false
	return h.cell.is_empty() or Plate.live(self, h.cell)


func centre(h: Dictionary) -> Vector3:
	if not h.has("p"):
		return h.at + UP * height(h) * 0.54
	return h.p.to_global(h.lp)


func height(q: Dictionary) -> float:
	if spec.form == "raise":
		return 1.38 + 0.26 * q.stock.size()
	if spec.form == "wall" or q.has("panel"):
		return float(cfg.lift_m)
	if spec.form == "nova" and full:
		return 0.67 + q.stock.size() * 0.21
	return 0.16


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	if _ordered_material and (p.cast != cast_id or p.caster != source or p.has_meta(&"catcher_hold")):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		if p.has_meta(&"lime_block"):
			Cargo.drop(self, p.get_meta(&"lime_block"), p.pos)
			p.remove_meta(&"lime_block")
		note("ward")
		return
	var at: Vector3 = hit.at
	var item: Dictionary = p.get_meta(&"lime_block", {})
	var k := 0.58 if spec.form == "burst" else 1.0
	if is_instance_valid(hit.get("fighter")):
		_pending = item
		_direct = true
		if not _impact(hit.fighter, hit.part, at, hit.dir, k, false):
			Cargo.drop(self, item, at)
		_pending = {}
		_direct = false
		return
	glint(at, hit.dir)
	var point: Vector3 = at + hit.normal * 0.084
	if not full:
		Cargo.drop(self, item, point)
		return
	if hit.normal.y < 0.53:
		# Glue the struck spot, not the floor on the far side of a wall.
		var q := {"at":point - UP * 0.74, "r":0.79, "radius":0.79, "k":k, "single":0, "stock":[], "panel":true}
		_open(q)
		return
	var spot := ground(point, 1.12)
	if spot.is_finite():
		_point(spot, Tuning.f("alchemy.disc_m"), k)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f):
		if _focus == 0 and eligible(f):
			if _impact(f, jet.hit.part, jet.to, jet.dir, 0.84, false):
				_focus = f.get_instance_id()
		if _focus == f.get_instance_id() and bonds.has(_focus):
			bonds[_focus].beam_last = age
		return
	if _focus == 0 and not _sampled and not jet.hit.is_empty():
		_sampled = true
		var a := ground(jet.to - jet.dir * 0.14)
		if a.is_finite():
			_point(a, 0.93, 0.68)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, direction: Vector3, k: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		return false
	var floor_touch: bool = spec.form == "rune" or (full and spec.form == "bolt" and not _direct and not fields.is_empty() and not fields.back().has("panel"))
	if floor_touch and not f is Creature:
		var foot := leg(f)
		if is_instance_valid(foot):
			p = foot
			at = p.global_position
	var d := flat_aim() if direction.is_zero_approx() else direction.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var item := _pending
	if not full and item.is_empty() and not grip_lost:
		item = supply(at)
	var strength := clampf(k, 0.23, 1.0)
	if not full:
		strength *= clampf(sqrt(float(item.get("kg", 0.32)) / float(cfg.chip_kg)), 0.54, 1.14)
	var impulse := minf(budget, maxf(Tuning.f("combo.min_body_impact"), budget * strength * float(cfg.hit_k)))
	var before: int = (f as Creature).visual.cell_count() if _ordered_material and trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, impulse * (0.52 if p == f.head else 1.0), spec.subject)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"gluing_cast", get_instance_id())
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power * k), 0.66, 1.0))
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var lp := p.to_local(h.point)
	var axis := p.global_basis.inverse() * -d
	var stamp := {"p":p, "f":f, "lp":lp, "d":push, "axis":axis, "due":age + 0.037, "item":item,
		"cell":Plate.pick(f, p, h.point, float(cfg.plate_m) * f.S, false), "floor":floor_touch,
		"beam_last":age, "at":h.point, "id":f.get_instance_id(), "stock":[], "load":0.0, "next":age + 0.11}
	if _ordered_material:
		_mark_material(stamp, h, before, float(cfg.push_mps) * clampf(sqrt(strength * spec.power), 0.64, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit")), Amber.pay(full))
		glint(at, push)
		return true
	stamps.append(stamp)
	pay_off(f, push, float(cfg.push_mps) * clampf(sqrt(strength * spec.power), 0.64, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit")), Amber.pay(full), spec.subject)
	note("contact", p)
	note("pressure", f.get_instance_id())
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	glint(at, push)
	return true


func _release_matter(q: Dictionary) -> void:
	if q.has("item"):
		Cargo.drop(self, q.item, q.at)


func glint(at: Vector3, d: Vector3) -> void:
	if glints.size() < 7:
		glints.append({"at":at, "d":d.normalized(), "start":age})
	splash(at, d, 7, 1.6, 0.046, Amber.GOLD if full else Amber.HAND, 0.79)
	cue("palm_runes_seal", at)


func supply(_at: Vector3) -> Dictionary: return {}
func primer(_h: Dictionary) -> void: pass
func update_grip(_h: Dictionary, _dt: float) -> void: pass
func feed(_q: Dictionary) -> void: pass


func dress(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not eligible(f) or f.has_meta(TAG) or not mobile(f) or (not full and grip_lost):
		Cargo.drop(self, q.item, q.at)
		return
	var cell: Dictionary = q.cell
	if not cell.is_empty() and not Plate.take(self, cell, full):
		Cargo.drop(self, q.item, q.at)
		return
	q["cell"] = cell
	if not cell.is_empty():
		q.lp = cell.lp
		if full:
			var a: Vector3 = q.lp
			var b := a
			for i in cell.ad.on.size():
				if cell.ad.on[i]:
					a = a.min(cell.ad.pts[i])
					b = b.max(cell.ad.pts[i])
			q["mid"] = (a + b) * 0.5
			var dim := (b - a).max_axis_index()
			var ends := Vector3.ZERO
			ends[dim] = (b[dim] - a[dim]) * 0.39
			q["ends"] = ends
		note("whole" if full else "patch", p)
	var span := control(f, float(cfg.hold_s))
	if span <= 0.0:
		Plate.release(self, cell)
		Cargo.drop(self, q.item, q.at)
		return
	f.set_meta(TAG, get_instance_id())
	q["until"] = age + span
	q["born"] = age
	q["end"] = age + float(cfg.wear_s)
	q["anchor"] = centre(q)
	bonds[q.id] = q
	note("glued", p)
	# Keep the floor lease on the one boot that actually stepped here.
	if spec.form == "rune":
		note("boot", p)
	primer(q)


func add_cargo(q: Dictionary, item: Dictionary, at: Vector3, tap := false) -> bool:
	if item.is_empty() or filled(q) or not has_space():
		return false
	var worn := q.has("p")
	if worn and not valid_bond(q):
		return false
	var i: int = q.stock.size()
	item["offset"] = Vector3.ZERO
	if worn:
		var p: VoxelPart = q.p
		var shift: Vector3 = q.axis * (0.15 + i * 0.028)
		if full or i > 0:
			shift += Vector3(cos(i * 2.4), sin(i * 2.4), 0.0) * (0.053 + i * 0.022)
		item.offset = shift
		var kg := clampf(float(item.kg), 0.0, maxf(0.0, float(cfg.carry_kg) - float(q.load)))
		q.load += kg
		p.mass += kg
		if tap and age < float(q.until) and left_for(q.f) > 0.16:
			var extra := blow(q.f, p, centre(q), q.d, minf(budget * 0.069, left_for(q.f)), spec.subject)
			if extra != null:
				extra.set_meta(&"bone_safe", true)
				extra.set_meta(&"gluing_cast", get_instance_id())
				extra.set_meta(&"school_trial", true)
				note("tap")
	else:
		item.offset = at - q.at
	q.stock.append(item)
	load_n += 1
	note("attached", q.stock.size())
	cue("impact_floor", at)
	return true


func receive(q: Dictionary, at: Vector3, p: SolidPieces.Piece) -> bool:
	var internal := p.has_meta(&"lime_feed")
	var item: Dictionary = p.get_meta(&"lime_block", {}) if internal else Cargo.from_throw(p)
	if not add_cargo(q, item, at, internal):
		return false
	note("fed" if internal else "caught", p.id)
	return true


func cargo_at(h: Dictionary, piece: Dictionary) -> Vector3:
	return h.p.to_global(h.lp + piece.offset) if h.has("p") and is_instance_valid(h.p) else h.at + piece.offset


func _undo(h: Dictionary, reason: String) -> void:
	if not bonds.has(h.id):
		return
	if reason in ["smashed", "snagged", "cut"] and valid_bond(h) and h.cell.is_empty() and not h.f is Creature and ClothLayer.on():
		var dir: Vector3 = h.p.global_basis * h.axis
		var point := centre(h)
		if ClothLayer.sweep(h.f, point + dir * 0.137, point - dir * 0.016, 0.041, "cut") > 0:
			note("torn")
	bonds.erase(h.id)
	if is_instance_valid(h.f) and h.f.get_meta(TAG, 0) == get_instance_id():
		h.f.remove_meta(TAG)
	if is_instance_valid(h.p) and float(h.load) > 0.0:
		h.p.mass = maxf(0.035, h.p.mass - h.load)
	Plate.release(self, h.cell)
	for obj: Dictionary in h.stock:
		Cargo.drop(self, obj, cargo_at(h, obj))
	h.stock.clear()
	note(reason, h.id)


func _knock(h: HitEvent, f: Fighter, p: VoxelPart, _res: Dictionary) -> void:
	if retired or h.get_meta(&"gluing_cast", 0) == get_instance_id() or not is_instance_valid(f):
		return
	var q: Dictionary = bonds.get(f.get_instance_id(), {})
	if not valid_bond(q) or p != q.p:
		return
	if h.kind in ["edge", "cut"] and _touches(q, h.point, 0.19):
		_undo(q, "cut")
	elif not full and h.kind == "blunt" and h.momentum() >= Tuning.f("combo.birdlime.bond") and _touches(q, h.point, 0.31):
		_undo(q, "smashed")


func _touches(q: Dictionary, at: Vector3, r: float) -> bool:
	if at.distance_to(centre(q)) <= r + float(cfg.skin_m):
		return true
	for piece: Dictionary in q.stock:
		if at.distance_to(cargo_at(q, piece)) <= r + 0.11:
			return true
	return false


func travel(dt: float) -> void:
	if not clasp.is_empty() and (coat <= 0.0 or not is_instance_valid(clasp.weapon) or source.weapons.get(clasp.side) != clasp.weapon):
		Glove.uncoat(clasp)
	for h: Dictionary in bonds.values():
		if age >= float(h.end) or not valid_bond(h) or not eligible(h.f):
			_undo(h, "shed_piece")
			continue
		if age < float(h.until) and mobile(h.f):
			var drag := minf(0.48, float(cfg.slow_k) * (0.62 + 0.22 * h.stock.size() + 0.15 * float(h.load)))
			if h.floor and age < float(h.born) + 0.21:
				drag = 0.82
				carry(h.f, Vector3.ZERO, 30.0, dt)
			h.f.slow(minf(0.044, float(h.until) - age), 1.0 - drag)
		update_grip(h, dt)
		if bonds.has(h.id) and age >= float(h.next) and not grip_lost and not filled(h) and has_space():
			h.next = age + float(cfg.feed_s)
			if spec.form != "beam" or (held >= 0.0 and age - float(h.beam_last) < 0.092):
				feed(h)
	while not trips.is_empty() and age - float(trips[0].born) > 0.25:
		trips.pop_front()


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	super(q, dt, read)
	if read and full and spec.form == "bolt":
		_sweep(q)


func closed(q: Dictionary) -> void:
	for obj: Dictionary in q.stock:
		Cargo.drop(self, obj, cargo_at(q, obj))
	q.stock.clear()


func _glove_at(at: Vector3, r: float) -> bool:
	return not clasp.is_empty() and is_instance_valid(clasp.weapon) and at.distance_to(clasp.weapon.grip_world()) <= r + 0.19


func unmake(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in stamps:
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp)) <= r + 0.28:
			Cargo.drop(self, q.item, q.p.to_global(q.lp))
	super(at, r)


func counter(at: Vector3, r: float) -> void:
	for q: Dictionary in bonds.values():
		if valid_bond(q) and _touches(q, at, r):
			_undo(q, "undone")
	if _glove_at(at, r):
		coat = 0.0
		Glove.uncoat(clasp)
		note("undone")
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
		note("undone")


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for q: Dictionary in bonds.values():
		if valid_bond(q) and _touches(q, Geometry3D.get_closest_point_to_segment(centre(q), a, b) if a != b else a, r):
			_undo(q, "cut")
	if _glove_at(b, r):
		coat = 0.0
		Glove.uncoat(clasp)


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in stamps.duplicate():
		if not is_instance_valid(q.p) or q.p.to_global(q.lp).distance_to(at) > r + 0.22:
			continue
		if full:
			q.next = INF
		else:
			Cargo.drop(self, q.item, q.p.to_global(q.lp))
			stamps.erase(q)
		note("deflected")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and (not full or p.has_meta(&"lime_feed")) and at.distance_to(p.pos) <= r + p.radius:
			p.state = SolidPieces.GONE
			Cargo.drop(self, p.get_meta(&"lime_block", {}), p.pos)
			note("deflected")
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to).distance_to(at) <= r:
		held = -1.0
		grip_lost = true
	for h: Dictionary in bonds.values():
		if valid_bond(h) and _touches(h, at, r):
			if not full:
				_undo(h, "released")
			else:
				h.next = INF
			note("deflected")
	for q: Dictionary in fields.duplicate():
		if at.distance_to(centre(q)) <= r + float(q.r):
			if not full:
				finish(q)
			else:
				q["next"] = INF
			note("deflected")


func extra() -> bool:
	return not bonds.is_empty() or not trips.is_empty()


func retire() -> void:
	if retired:
		return
	for q: Dictionary in stamps:
		Cargo.drop(self, q.item, q.at)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.has_meta(&"lime_block"):
			Cargo.drop(self, p.get_meta(&"lime_block"), p.pos)
	super()


func clear_all() -> void:
	Glove.uncoat(clasp)
	for h: Dictionary in bonds.values():
		_undo(h, "released")
	trips.clear()


func paint(out: Array) -> void:
	Amber.paint(self, out)
