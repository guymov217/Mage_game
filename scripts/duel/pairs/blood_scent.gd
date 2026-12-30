extends "res://scripts/duel/pairs/blood_body.gd"
## Water then Blood. A body can advertise exactly one real, older cut.
## The ordinary drain owns all damage. Hunters receive no damage bonus.
const Hunt := preload("res://scripts/duel/pairs/scent_hunt.gd")
const Contact := preload("res://scripts/duel/pairs/pair_contacts.gd")
const KEY := &"scented_cut"
var trails := {}
var pool: Zone
var ink := {}
var _fed := {}
var _splashes := 0


func start() -> void:
	pool = Zone.new(self, 4.5)
	pool.cap = 282
	super()


static func _open(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed and not p.stone and not SpellHits.cauterized(p) \
		and p.frozen_until <= VoxelPart.clock() and not p.has_meta(&"chilblain_hold") and not p.has_meta(&"cocoon_dry") \
		and not p.has_meta(&"rime_stump") and (p.bleed > 0.0 or p.artery > 0.0)


static func _cut_point(p: VoxelPart, at: Vector3) -> Vector3:
	var wound: Dictionary = p.get_meta(&"wind_cut", {})
	if not wound.is_empty() and int(wound.rank) == int(p.get_meta(&"life_cut_order", 0)):
		return wound.lp
	if not p.runs.is_empty():
		return p.runs.back().lp
	return p.to_local(at).clamp(-p.half_ext, p.half_ext)


func _nearest(f: Fighter, at: Vector3) -> VoxelPart:
	var gap := INF
	var chosen: VoxelPart
	for p: VoxelPart in f.parts:
		if not _open(p):
			continue
		var pos := p.to_global(_cut_point(p, at))
		var dist := at.distance_squared_to(pos)
		if dist < gap and sees(at, pos):
			gap = dist
			chosen = p
	return chosen


func before_touch(f: Fighter, _p: VoxelPart, h: HitEvent) -> void:
	var older := (f as Creature).lost_fraction() > 0.001 if f is Creature else _nearest(f, h.point) != null
	h.set_meta(&"wash_prior", older)


func _wet(f: Fighter, p: VoxelPart) -> void:
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	if is_instance_valid(Matter.current):
		var need := float(cfg.soak) - float(Matter.current.read(p).wet)
		if need > 0.0:
			Matter.current.wet_part(p, need)
	if not f is Creature:
		ClothLayer.soak(f, p, p.global_position, float(cfg.soak))


func _pool(at: Vector3, red: bool) -> void:
	if not at.is_finite() or _splashes >= 19 or pool.cells.size() >= pool.cap:
		return
	var floor_book := home.get_node_or_null("PairedBlood") as Node
	if red and is_instance_valid(floor_book) and floor_book.sealed_spill(at):
		return
	pool.pour(at, float(cfg.patch_m))
	_splashes += 1
	if red:
		ink[Zone.key_of(at)] = {"at": at, "born": age}
	note("red_pool" if red else "water_pool", at)


func floor_contact(at: Vector3) -> void:
	_pool(at, false)


func touched(f: Fighter, p: VoxelPart, h: HitEvent, _k: float) -> void:
	_wet(f, p)
	Contact.wet(self, f, h.point)
	note("soaked", p)
	var ground_here := ground(h.point, 4.5)
	var id := f.get_instance_id()
	var cut := p if f is Creature else _nearest(f, h.point)
	if not is_instance_valid(cut) or not h.get_meta(&"wash_prior", true) or f.has_meta(Hunt.DYE) or _fed.has(id) \
			or (f is Creature and (f as Creature).reactor().guarded()):
		_pool(ground_here, false)
		return
	_wet(f, cut)
	_fed[id] = true
	var local := cut.to_local(h.point).clamp(-cut.half_ext, cut.half_ext) if f is Creature else _cut_point(cut, h.point)
	var row := {"id": id, "p": cut, "f": f, "local": local, "order": int(cut.get_meta(&"life_cut_order", 0)),
		"bleed": cut.bleed, "artery": cut.artery, "born": age, "end": age + Tuning.f("combo.blood_scent.s")}
	var newest: Dictionary = cut.get_meta(&"wind_cut", {})
	if not newest.is_empty() and int(newest.rank) == int(row.order):
		# A second injury on the same limb does not grant the jet the
		# sum of both rates. Follow only the measured fresh share.
		row.artery = minf(cut.artery, float(newest.flow))
		row.bleed = minf(cut.bleed, maxf(0.0, float(newest.flow) - float(row.artery)))
	trails[id] = row
	f.set_meta(Hunt.DYE, self)
	cut.set_meta(KEY, self)
	_pool(ground_here, true)
	note("scent", cut)
	cue("bubble_out", cut.global_position)


func bathing(f: Fighter, _dt: float) -> void:
	if not trails.has(f.get_instance_id()):
		return
	var row: Dictionary = trails[f.get_instance_id()]
	if not trails_here(f) or age - float(row.get("wash", -1.0)) < 0.15:
		return
	row.wash = age
	_wet(f, row.p)
	row.end = maxf(float(row.end), minf(spec.duration_s + 0.27, age + 0.31))
	note("washed", row.p)


func _same(row: Dictionary) -> bool:
	return is_instance_valid(row.p) and not row.p.severed and not row.p.missing and row.p.has_meta(KEY) and row.p.get_meta(KEY) == self \
		and int(row.p.get_meta(&"life_cut_order", 0)) == int(row.order)


func trails_here(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not home.can_hit(f) or not trails.has(f.get_instance_id()):
		return false
	var row: Dictionary = trails[f.get_instance_id()]
	if not _same(row) or age >= float(row.end) or not f.has_meta(Hunt.DYE) or f.get_meta(Hunt.DYE) != self:
		return false
	if f is Creature:
		if (f as Creature).reactor().guarded() or (f as Creature).lost_fraction() <= 0.001:
			return false
	elif not _open(row.p):
		return false
	if is_instance_valid(Matter.current):
		var state: Dictionary = Matter.current.read(row.p)
		return float(state.wet) > 0.05 and float(state.heat) < 0.45
	return f is Creature or not ClothLayer.on() or ClothLayer.soak_k(f) > 0.02


func scent_bonus(p: VoxelPart, flow: float, arterial: float) -> float:
	var f := p.fighter as Fighter
	if not is_instance_valid(f) or f is Creature or not trails_here(f) or p.has_meta(&"blood_finger") or p.has_meta(&"edge_flow"):
		return -1.0
	var row: Dictionary = trails[f.get_instance_id()]
	if row.p != p:
		return -1.0
	var base := minf(flow, float(row.bleed)) + minf(arterial, float(row.artery))
	var total := base * Tuning.f("blades.serrated_bleed_mult") * Tuning.f("blades.wet_bleed_mult")
	return maxf(0.0, minf(total, Tuning.f("blades.wound_bleed_cap")) - base)


func _clear(row: Dictionary) -> void:
	if is_instance_valid(row.p) and row.p.has_meta(KEY) and row.p.get_meta(KEY) == self:
		row.p.remove_meta(KEY)
	if is_instance_valid(row.f) and row.f.has_meta(Hunt.DYE) and row.f.get_meta(Hunt.DYE) == self:
		row.f.remove_meta(Hunt.DYE)
	trails.erase(row.id)


func pulse(dt: float) -> void:
	pool.grow(dt)
	for k: Vector2i in pool.cells.keys():
		if float(pool.cells[k].t) >= float(cfg.pool_s):
			pool.cells.erase(k)
	for key: Vector2i in ink.keys():
		if not pool.cells.has(key):
			ink.erase(key)
	for row: Dictionary in trails.values():
		if not is_instance_valid(row.f) or not trails_here(row.f):
			_clear(row)
			note("lost_scent")


func wet_at(at: Vector3) -> bool:
	return not retired and pool != null and pool.has(at)


func _end_wash(at: Vector3, r: float, hot: bool) -> void:
	for row: Dictionary in trails.values():
		if not _same(row):
			continue
		var p: VoxelPart = row.p
		var pos := p.to_global(row.local)
		if at.distance_to(pos) > r or not sees(at, pos):
			continue
		if not row.f is Creature:
			p.bleed = maxf(0.0, p.bleed - float(row.bleed))
			p.artery = maxf(0.0, p.artery - float(row.artery))
		if hot and is_instance_valid(Matter.current):
			Matter.current.add_part(p, "wet", -1.0)
		_clear(row)
		note("sealed" if hot else "mended", p)
		cue("steam_hiss" if hot else "orb_seat", pos)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life":
		_end_wash(at, r, false)
		if spec.form == "imbue":
			close_price(at, r, "price_sealed")


func cold(at: Vector3, r: float) -> void:
	bend(at, r)
	for row: Dictionary in trails.values():
		if _same(row) and at.distance_to(row.p.to_global(row.local)) <= r:
			_clear(row)
			note("frozen")


func flame(at: Vector3, r: float) -> void:
	_end_wash(at, r, true)
	for k: Vector2i in pool.around(at, r):
		pool.cells.erase(k)
		ink.erase(k)
	for post: Dictionary in posts.duplicate():
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at, post.at, post.at + UP * float(cfg.post_h))) < r:
			_drop(post)
	if not trap.is_empty() and trap.at.distance_to(at) < r:
		trap.clear()


func linger() -> bool:
	return not trails.is_empty() or not pool.cells.is_empty() or pool.running()


func release_marks() -> void:
	for row: Dictionary in trails.values():
		_clear(row)
	ink.clear()
	if pool != null:
		pool.cells.clear()
		pool.pours.clear()


func paint(out: Array) -> void:
	super(out)
	Art.scent(self, out)
