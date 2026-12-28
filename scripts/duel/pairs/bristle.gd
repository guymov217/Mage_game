extends "res://scripts/duel/pairs/transmute_cast.gd"
## A serrated rail only hurts on an actual touch. Tangential movement
## along the face is safe. A hard slam drives it deeper, never a stage.
const Metal := preload("res://scripts/duel/pairs/seam_art.gd")
const Teeth := preload("res://scripts/duel/pairs/barbed_faces.gd")
const TAG := &"ord_barbed_gear"
var rails := []
var spurs := []
var pricked := {}
var _prior := {}
var _slot: SpellFx
var _slot_taken := false
var _serial := 0
var _at_edge := false
var _axis := Vector3.RIGHT
var _depth := 0.0


func release_look() -> Dictionary:
	return {"chunks":Metal.SILVER, "sparks":[Metal.BRASS, Metal.LIP], "light":Metal.BRASS, "n":14}


func reserve_edge() -> bool:
	if _slot_taken:
		return is_instance_valid(_slot) and not _slot.done and not _slot.is_queued_for_deletion()
	_slot_taken = true
	_slot = SpellFx.new()
	_slot.name = "EdgedRail"
	add_child(_slot)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		spells._track_wall(ev.slot, _slot)
	return true


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false) or p.cast != cast_id or p.caster != source or p.has_meta(&"catcher_hold"):
		return
	if hit.get("ward", false) or p.ward_hit or is_instance_valid(hit.get("fighter")):
		super(p, hit)
		return
	var host := hit.get("collider") as Node3D
	if is_instance_valid(host):
		_edge(host, hit.at, hit.normal, 1.17 if spec.form == "burst" else Tuning.f("alchemy.disc_m") * 1.76, 1.13)
	glint(hit.at, hit.normal)


func _edge(host: Node3D, at: Vector3, normal: Vector3, w: float, h: float) -> void:
	if retired or rails.size() >= 6 or not is_instance_valid(host) or host is VoxelPart or normal.is_zero_approx():
		return
	for q: Dictionary in rails:
		if is_instance_valid(q.host) and q.host == host and at.distance_to(q.a) < 0.59 and normal.dot(q.n) > 0.69:
			return
	var face := Teeth.patch(self, host, at, normal, w, h)
	if not face.is_empty():
		_add_face(face)


func _add_face(q: Dictionary, newborn := true) -> void:
	rails.append(q)
	note("edged", q.a)
	cue("brand_clang", q.a)
	# One light sting when the face forms. Later entries require
	# relative velocity into the surface, including on the ground.
	if newborn:
		_probe(q, true)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or jet.hit.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 0.8, false)
		return
	if not _sampled:
		var host := jet.hit.get("collider") as Node3D
		if is_instance_valid(host):
			_edge(host, jet.to, jet.hit.get("n", -jet.dir), 4.06, 0.82)
			_sampled = true


func present(q: Dictionary) -> void:
	if spec.form in ["wall", "raise"]:
		var face := Teeth.block(self, q.at, spec.form == "raise", _serial)
		if not face.is_empty():
			_serial += 1
			_add_face(face)
		else:
			note("occupied", q.at)
	elif spec.form == "nova":
		var at: Vector3 = q.at + UP * 0.82
		for i in 15:
			var d := flat_aim().rotated(UP, TAU * i / 15.0)
			var h := SpellPhysics.beam_contact(at, at + d * float(q.r), source)
			if not h.is_empty() and at.distance_to(h.at) <= float(q.r) and not is_instance_valid(h.get("fighter")):
				_edge(h.get("collider"), h.at, h.get("n", -d), 1.61, 1.18)
	elif spec.form == "rune":
		var ray := PhysicsRayQueryParameters3D.create(q.at + UP * 0.23, q.at - UP * 0.24, MASK)
		var h := get_world_3d().direct_space_state.intersect_ray(ray)
		if not h.is_empty():
			_edge(h.collider, h.position, h.normal, 1.77, 1.77)
	finish(q)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, frozen: bool) -> bool:
	if spec.form in ["rune", "imbue"]:
		if not eligible(f) or struck.has(f.get_instance_id()):
			return false
		if spec.form == "imbue" and f.holding is Dictionary and f.arm.has(f.holding.get("side", "")):
			var hand: VoxelPart = f.arm[f.holding.side].fore
			if is_instance_valid(hand) and not hand.missing and not hand.severed and hand.global_position.distance_to(source.torso.global_position) < float(cfg.coat_m):
				p = hand
				at = hand.global_position
		var axis := d.normalized() if not d.is_zero_approx() else flat_aim()
		return _sting(f, p, at, axis, float(cfg.slam_mps), true)
	return super(f, p, at, d, k, frozen)


func _mark_material(q: Dictionary, h: HitEvent, before: int, speed: float, look: Dictionary) -> void:
	if not q.has("tooth"):
		# Keep the struck fitting, including an originally unarmoured sleeve.
		# A new item arriving during the stamp delay never inherits the edge.
		q.cell = Plate.pick(q.f, q.p, h.point, float(cfg.plate_m) * q.f.S, false)
		q["pieces"] = q.p.get_meta(&"armor", []).duplicate()
	super(q, h, before, speed, look)


func dress(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	if q.has("tooth"):
		glint(q.at, q.normal)
		cue("impact_blades_body", q.at)
		note("pricked", q.f.get_instance_id())
		note("depth", q.tooth)
		if q.has("grasp") and q.grasp in spurs:
			note("barbed_grip", q.f.get_instance_id())
			_shed_spur(q.grasp)
		return
	if p.has_meta(TAG) or p.has_meta(&"kiln_skin") or not eligible(q.f):
		return
	var cell: Dictionary = q.cell
	if cell.is_empty():
		var current: Array = p.get_meta(&"armor", [])
		if current.size() != q.pieces.size():
			return
		for i in current.size():
			if not is_same(current[i], q.pieces[i]):
				return
	elif not Plate.attached(cell):
		return
	if not cell.is_empty() and not Plate.take(self, cell, true):
		return
	if cell.is_empty() and not q.f is Creature and not ClothLayer.on() and not p.has_meta(&"armor"):
		# No cloak or armour to change. The unused metal falls rather
		# than inventing a breastplate or a second hit on bare skin.
		var under := ground(p.global_position)
		if under.is_finite() and rails.size() < 6 and sees(p.global_position, under + UP * 0.09):
			var ray := PhysicsRayQueryParameters3D.create(under + UP * 0.17, under - UP * 0.18, MASK)
			var h := get_world_3d().direct_space_state.intersect_ray(ray)
			if not h.is_empty():
				var face := Teeth.patch(self, h.collider, h.position, h.normal, 0.94, 0.94)
				if not face.is_empty():
					_add_face(face, false)
		note("bare", p)
		return
	# An exposed coat or a beast's hide gets an outer ridge rather than
	# a free permanent armour layer. The underlying part is never replaced.
	spurs.append({"p":p, "f":q.f, "lp":q.lp if cell.is_empty() else cell.lp, "cell":cell,
		"out":p.global_basis.inverse() * -q.d, "end":age + float(cfg.span_s)})
	p.set_meta(TAG, self)
	note("spurred", p)
	cue("brand_clang", p.to_global(q.lp))


func _shed_spur(q: Dictionary) -> void:
	spurs.erase(q)
	if is_instance_valid(q.p) and q.p.has_meta(TAG) and q.p.get_meta(TAG) == self:
		q.p.remove_meta(TAG)
	Plate.release(self, q.cell)


func _grab(q: Dictionary) -> void:
	var holder := q.f.grabbed_by as Fighter
	if not is_instance_valid(holder) or not eligible(holder) or pricked.has(holder.get_instance_id()):
		return
	var at: Vector3 = q.p.to_global(q.lp)
	var hand := brushes(holder, at, 0.87)
	if holder.holding is Dictionary:
		if is_instance_valid(holder.holding.get("part")) and holder.holding.part != q.p:
			return
		if holder.arm.has(holder.holding.get("side", "")):
			hand = holder.arm[holder.holding.side].fore
	if hand == null or hand.global_position.distance_to(at) > 0.92 or not sees(at, hand.global_position):
		return
	if _sting(holder, hand, hand.global_position, at.direction_to(hand.global_position), float(cfg.slam_mps), false):
		stamps.back()["grasp"] = q


func _probe(q: Dictionary, newborn: bool) -> void:
	var normal: Vector3 = q.n
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not eligible(f) or pricked.has(id) or f.torso.global_position.distance_to(q.a) > maxf(3.1, float(q.w) + 1.55):
			continue
		var sample := Teeth.sample(self, q, f)
		if sample.is_empty():
			continue
		# Preserve the last pre-contact velocity for one physics step.
		# A real collision often stopped the body before this contact scan.
		var prior: Vector3 = _prior.get(id, Vector3.ZERO)
		var speed := maxf(float(sample.incoming), -prior.dot(normal))
		if not newborn:
			if normal.y > 0.68:
				if speed < float(cfg.roll_mps) and f.state != "down":
					continue
			elif speed < float(cfg.slam_mps):
				continue
		if _sting(f, sample.p, sample.at, normal, speed, false):
			note("ridge_speed", speed)


func _sting(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, speed: float, primary: bool) -> bool:
	if not eligible(f) or pricked.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed:
		return false
	d = d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, d, at, spec.subject):
		return false
	var drive := clampf(speed / float(cfg.full_mps), 0.0, 1.0)
	var weight := lerpf(0.62, 1.0, drive)
	_depth = by_size("depth") * weight * Tuning.f("combo.payload_share")
	_axis = d.cross(UP).normalized() if absf(d.y) < 0.91 else flat_aim()
	_at_edge = true
	var J := budget * float(cfg.tip_k) * (1.0 if primary else weight) * (0.46 if p == f.head else 1.0)
	var before: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, J, "blades", "cut")
	_at_edge = false
	if h == null:
		return false
	pricked[f.get_instance_id()] = true
	var axis := d.slide(UP).normalized()
	var q := {"f":f, "p":p, "lp":p.to_local(h.point), "tooth":_depth, "at":at, "normal":d,
		"d":flat_aim() if axis.is_zero_approx() else axis, "cell":{}, "due":age, "contact_school":"blades"}
	_mark_material(q, h, before, float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit")), Metal.contact())
	return true


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	if not _at_edge:
		return super(f, part, at, way, J, school, kind, heat)
	if J <= 0.0 or not is_instance_valid(HitQueue.current):
		return null
	var h := HitEvent.new()
	h.caster_id = source.slot
	h.spell_name = spec.name
	h.school = "blades"
	h.kind = "cut"
	h.point = at if f is Creature else _comes_in(part, at, way)
	h.normal = -way
	h.velocity = way * float(cfg.strike_mps)
	h.mass_kg = J / float(cfg.strike_mps)
	h.can_sever = false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"pair", "alchemy+blades")
	h.set_meta(&"depth_k", _depth)
	h.set_meta(&"bristled", true)
	SpellHits.set_edge(h, _axis * 0.21)
	if not home.room.strike(self, f, h, J):
		HitQueue.current.push(h, f, part, J, h.point, cast_id, way)
	struck[f.get_instance_id()] = true
	return h


func _clear_rail(q: Dictionary) -> void:
	rails.erase(q)
	if q.own and is_instance_valid(q.host) and not q.host.broken:
		q.host.away()


func travel(_dt: float) -> void:
	for q: Dictionary in rails.duplicate():
		if age >= float(q.end) or not Teeth.live(q) or (q.own and not reserve_edge()):
			_clear_rail(q)
		else:
			_probe(q, false)
	_prior.clear()
	if not rails.is_empty():
		for f: Fighter in others():
			if eligible(f):
				_prior[f.get_instance_id()] = f.torso.linear_velocity
	for q: Dictionary in spurs.duplicate():
		if not is_instance_valid(q.p) or not is_instance_valid(q.f) or not _still_opposed(q.f) or q.p.fighter != q.f or not q.p.has_meta(TAG) or q.p.get_meta(TAG) != self or q.p.missing or q.p.severed or age >= float(q.end) or (not q.cell.is_empty() and not Plate.live(self, q.cell)):
			_shed_spur(q)
		else:
			_grab(q)


func counter(at: Vector3, r: float) -> void:
	for q: Dictionary in rails.duplicate():
		if at.distance_to(q.a) <= r + maxf(float(q.w), float(q.h)) * 0.5:
			_clear_rail(q)
			note("blunted", at)
	for q: Dictionary in spurs.duplicate():
		if is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at) <= r + 0.16:
			_shed_spur(q)
			note("blunted", at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "earth":
		counter(at, r)


func iron_sites(list: Array, _ignore: Fighter) -> void:
	for q: Dictionary in rails:
		if Teeth.live(q):
			list.append({"at":q.a})


func iron_wet(f: Fighter) -> bool:
	for q: Dictionary in spurs:
		if q.f == f and _still_opposed(f) and is_instance_valid(q.p) and q.p.fighter == f and q.p.has_meta(TAG) and q.p.get_meta(TAG) == self and not q.p.missing and not q.p.severed and (q.cell.is_empty() or Plate.live(self, q.cell)):
			return true
	return false


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in rails:
		if at.distance_to(q.a) <= float(q.w) * 0.59 + float(cfg.tooth_m):
			return q.a
	return super(at)


func extra() -> bool:
	return not rails.is_empty() or not spurs.is_empty()


func retire() -> void:
	thrown = thrown.filter(func(p): return p.cast == cast_id and p.caster == source and not p.has_meta(&"catcher_hold"))
	super()


func clear_all() -> void:
	for q: Dictionary in rails.duplicate():
		_clear_rail(q)
	for q: Dictionary in spurs.duplicate():
		_shed_spur(q)
	if is_instance_valid(_slot) and not _slot.done:
		_slot.finish_now()


func paint(out: Array) -> void:
	Teeth.paint(self, out)
	var side := flat_aim().cross(UP)
	var t := 0.0 if quiet else age * 2.7
	if not jet.is_empty():
		var start: Vector3 = jet.from
		for i in 18:
			var a := start.lerp(jet.to, (i + fposmod(t * 1.53, 1.0)) / 18.0)
			Metal.tooth(out, a, jet.dir, side if i % 2 else -side, 0.21)
	if not trap.is_empty():
		var a: Vector3 = trap.at + UP * 0.039
		for i in 3:
			var d := flat_aim().rotated(UP, TAU * i / 3.0)
			var x := d.cross(UP)
			Etch.line(out, a + d * 0.53 - x * 0.32, a + d * 0.53 + x * 0.32, 0.081, Metal.BRASS)
			for j in 3:
				Metal.tooth(out, a + d * 0.49 + x * (j - 1) * 0.19, -d, x, 0.242)
	if coat > 0.0:
		for key: String in ["forearmL", "forearmR"]:
			var p: VoxelPart = source.by_name.get(key)
			if is_instance_valid(p) and not p.severed and not p.missing:
				for i in 5:
					var d := p.global_basis.x.rotated(p.global_basis.y, TAU * i / 5.0)
					Metal.tooth(out, p.global_position + d * 0.083, d, p.global_basis.y, 0.133)
	for q: Dictionary in marks:
		if spec.form == "wall":
			# Three iron points rise where the solid face will stand.
			# The barbs face the approaching rival, just like the live host.
			var rise := clampf((age - float(q.born)) / maxf(0.001, float(q.due) - float(q.born)), 0.0, 1.0)
			var foot: Vector3 = q.at + UP * 0.076
			Etch.line(out, foot - side * 0.41, foot + side * 0.41, 0.119, Metal.BLUE)
			for j: int in [-1, 0, 1]:
				var base := foot + side * (0.302 * j)
				var high := (0.381 if j else 0.617) * (0.75 + 0.25 * rise)
				Metal.tooth(out, base, UP + flat_aim() * 0.24, -side if j > 0 else side, high)
				out.append(VoxelShape.cube(base + UP * 0.079, 0.135, Metal.BRASS, 0.71))
			continue
		for i in 5:
			var a: Vector3 = q.at + UP * 0.055 + side * float(i - 2) * 0.18
			Metal.tooth(out, a, UP + flat_aim() * 0.45, side, 0.194)
	for q: Dictionary in glints:
		var k := clampf((age - float(q.start)) / 0.42, 0.0, 1.0)
		for i in 6:
			var d := flat_aim().rotated(UP, TAU * i / 6.0)
			var distance := 0.19 if quiet else 0.054 + 0.41 * k
			Metal.tooth(out, q.at + d * distance, d, UP, 0.18 * (1.0 - k * 0.77))
