extends "res://scripts/duel/pairs/razor.gd"
## Cut, then a local steel lip. One patch can hold its own fresh
## wound against passive clotting. It cannot reopen or amplify it.
const Steel := preload("res://scripts/duel/pairs/seam_art.gd")
const KEY := &"ord_steel_stitch"
var stitches := []
var quiet := false
var flights := []
var _bare := false
var _order := 0
var _wait := 0.0
const Receipt := preload("res://scripts/duel/pairs/measure_body.gd")
var _cuts := Receipt.Contacts.new()
var _paid_cut := {}


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	super()


func release_look() -> Dictionary:
	return {"chunks":Steel.SILVER, "sparks":[Steel.BRASS, Steel.LIP], "shape":"shard", "light":Steel.BRASS, "n":14}


func _drawing() -> Callable:
	return Steel.flying.bind(quiet)


func _impact_colors() -> Array:
	return Steel.SILVER


func _flash() -> Dictionary:
	return Steel.contact()


func burst() -> void:
	for i: int in [0, -1, 1]:
		flights.append({"d":ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * i),
			"turn":float(i) * 0.42, "due":flights.size() * float(cfg.stagger_s)})
	_launch()
	cue("release_blades", ev.tip)


func _launch() -> void:
	while not flights.is_empty() and age >= float(flights[0].due):
		var q: Dictionary = flights.pop_front()
		_send(ev.tip, q.d, 1.0 / 3.0, q.turn)


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var n := thrown.size()
	super(at, way, k, turn, speed)
	if spec.form == "burst" and thrown.size() > n:
		thrown.back().set_meta(&"ice_orbit_share", k)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired or p.cast != cast_id or p.caster != source or p.has_meta(&"catcher_hold"):
		return
	_bare = p.has_meta(&"blunted") or p.has_meta(&"bare_steel")
	super(p, hit, k, turn)
	_bare = false


func _curtain() -> void:
	# The emerging links warn the runner. No body cut or prop strike
	# spends the curtain before its teeth reach full height.
	if age >= float(cfg.arm_s):
		super()


func others() -> Array:
	# Hunt, the Ring and a waiting Rune must not spend themselves on a friend.
	return super().filter(func(f: Fighter): return Receipt.hostile(self, f))


# The room revalidates a queued cut against the same rules as the sweep.
func eligible(f: Fighter) -> bool:
	return _can_cut(f)


func _can_cut(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or f == source or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	return Receipt.hostile(self, f)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not _can_cut(f):
		return
	if spec.form == "nova":
		p = leg(f)
		if not is_instance_valid(p) or not sees(fan, p.global_position):
			return
		at = p.global_position
		way = fan.direction_to(at)
	if not is_instance_valid(p) or p.fighter != f:
		return
	if p.severed or p.missing:
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, "blades"):
		return
	_order = int(p.get_meta(&"life_cut_order", 0))
	_sheet = turn
	var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
	# Retain Razor.strike, its edge, budget and sever ledger. Only issue
	# the secondary recoil when the queue or the director accepts it.
	var h := blow(f, p, at, way, k * budget, "blades", "cut")
	if h != null:
		_cuts.watch(h, f, p, cells, self, {"way":way, "at":at})


func _finish_cuts() -> void:
	for q: Dictionary in _cuts.take(self):
		if not Receipt.hostile(self, q.f):
			continue
		if q.f is Creature:
			_on_beast(q.p, q.h)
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


func _prepare(h: HitEvent) -> void:
	if spec.form in ["wall", "raise", "rune", "imbue"] or _bare:
		h.can_sever = false
	if _bare or spec.form in ["wall", "raise", "rune", "imbue"]:
		h.set_meta(&"bone_safe", true)
	if _bare:
		return
	h.set_meta(&"sew_owner", get_instance_id())
	h.set_meta(&"sew_prev", _order)
	_wait = age + 0.16


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not _cuts.read(h, f, p, result) or not Receipt.hostile(self, f):
		return
	if h.get_meta(&"sew_owner", 0) != get_instance_id() or f is Creature or not is_instance_valid(p):
		return
	var cloth: Dictionary = result.get("cloth", {})
	var cut_cloth: bool = not cloth.get("ops", []).is_empty()
	if (not result.has("dmg") and not cut_cloth) or result.get("blocked", false) or result.get("clot", false):
		return
	super(h, f, p, result)


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	if h.get_meta(&"sew_owner", 0) == get_instance_id():
		_on_body(h, p)


func _on_body(h: HitEvent, p: VoxelPart) -> void:
	if not is_instance_valid(p) or p.severed or p.missing or p.stone or not _can_cut(p.fighter):
		return
	var line := Lips.open(p, h, cfg, true)
	var rank := int(p.get_meta(&"life_cut_order", 0))
	var fresh := rank > int(h.get_meta(&"edge_order", h.get_meta(&"sew_prev", 0))) and p.bleed > 0.0
	var amount := minf(p.bleed, maxf(0.0, float(h.get_meta(&"edge_delta", 0.0)))) if fresh else 0.0
	_sew(p, line.a, line.edge, line.out, float(line.len), rank if amount > 0.0 else -1, false, amount)


func _sew(p: VoxelPart, a: Vector3, edge: Vector3, normal: Vector3, reach: float, rank: int, guard: bool, amount := 0.0) -> void:
	var f := p.fighter as Fighter
	if p.has_meta(KEY) or p.has_meta(&"ord_glass_plate") or p.has_meta(&"kiln_skin") or not is_instance_valid(f) or not f.alive:
		return
	var n := 0
	for q: Dictionary in stitches:
		if q.f == f:
			n += 1
	if n >= int(cfg.limit_n):
		return
	var life := float(cfg.hold_s) * clampf(spec.power, 0.64, 1.0)
	var k := clampf(spec.power * Tuning.f("combo.payload_share"), 0.35, 1.0)
	var kg := minf(float(cfg.kg) * k, p.mass * 0.17)
	if f is Creature:
		kg *= clampf(float(home.room.yields(f)), 0.0, 1.0)
	var axis := edge.normalized() if edge.length() > 0.001 else Vector3.RIGHT
	p.mass += kg
	p.set_meta(KEY, self)
	var span := minf(Tuning.f("combo.alchemy.patch_m"), maxf(0.074, reach) * (1.42 if spec.form == "beam" else 1.0))
	stitches.append({"p":p, "f":f, "a":a, "edge":axis, "out":normal, "len":span, "guard":guard,
		"amount":amount, "rank":rank, "kg":kg, "peel":0.0, "turned":false, "end":age + life,
		"hold":age + minf(life, float(cfg.bleed_s) * k)})
	note("sleeve" if guard else "sewn", p)
	if rank > 0:
		note("open_seam", p)
	cue("brand_clang", p.to_global(a))


func _owns(q: Dictionary) -> bool:
	return not retired and is_instance_valid(q.p) and not q.p.missing and not q.p.severed and q.p.has_meta(KEY) and q.p.get_meta(KEY) == self \
		and is_instance_valid(q.f) and q.f.alive and q.p.fighter == q.f and age < float(q.end) and (q.guard or Receipt.hostile(self, q.f))


func holds_flow(p: VoxelPart) -> bool:
	for q: Dictionary in stitches:
		if q.p == p and _owns(q) and age < float(q.hold) and int(q.rank) > 0 and not q.turned:
			return p.bleed > 0.0 and not p.stump and not p.has_meta(&"chilblain_hold") and p.get_meta(&"life_cut_order", 0) == q.rank
	return false


func seam_clot(p: VoxelPart, flow: float, clot: float, rate: float) -> float:
	var floor_ := 0.0
	if holds_flow(p):
		for q: Dictionary in stitches:
			if q.p == p:
				# Preserve at most the fresh delta measured at the cut.
				# Any older flow clots, and treatment cannot be undone.
				floor_ = minf(flow, float(q.amount))
				q.amount = floor_
				break
	return floor_ + maxf(0.0, (flow - floor_) * (1.0 - rate) - clot)


func turn_edge(p: VoxelPart, lp: Vector3, J: float) -> bool:
	if J <= 0.0 or J > float(cfg.stop_J):
		return false
	for q: Dictionary in stitches:
		if q.p != p or not _owns(q) or q.turned:
			continue
		var shift: Vector3 = lp - q.a
		var axis: Vector3 = q.edge
		var gap := (shift - axis * clampf(shift.dot(axis), -q.len, q.len)).length()
		if gap > Tuning.f("combo.alchemy.patch_m") * (1.0 if q.guard else Tuning.f("combo.payload_share")):
			continue
		q.turned = true
		note("turned", p)
		return true
	return false


func _release(q: Dictionary, why: String) -> void:
	stitches.erase(q)
	if not is_instance_valid(q.p):
		return
	var p: VoxelPart = q.p
	if p.has_meta(KEY) and p.get_meta(KEY) == self:
		p.remove_meta(KEY)
		p.mass = maxf(0.05, p.mass - float(q.kg))
		if not retired and p.is_inside_tree():
			splash(p.to_global(q.a), UP, 7, 1.37, 0.039, Steel.SILVER, 0.82)
	note(why, p)


func iron_sites(list: Array, ignore: Fighter) -> void:
	for q: Dictionary in stitches:
		if _owns(q) and q.f != ignore and not DuelDodge.passing(q.f):
			list.append({"at":q.p.to_global(q.a), "f":q.f})


func iron_wet(f: Fighter) -> bool:
	for q: Dictionary in stitches:
		if q.f == f and _owns(q):
			return true
	return false


func imbue() -> void:
	super()
	for key: String in ["forearmL", "forearmR"]:
		var p: VoxelPart = source.by_name.get(key)
		if is_instance_valid(p) and not p.missing and not p.severed:
			_sew(p, Vector3.ZERO, Vector3.UP, Vector3.FORWARD, p.half_ext.length(), -1, true)


func _watch_grab() -> void:
	if coat <= 0.0 or not is_instance_valid(source.grabbed_by) or not source.grabbed_by is Fighter:
		return
	var holder := source.grabbed_by as Fighter
	if not _can_cut(holder):
		return
	var p := Lips.hand(source, holder.torso.global_position)
	if not is_instance_valid(p):
		return
	coat = 0.0
	_razor_reply = coat_grab(holder, p.global_position)
	note("burst_coat", p.global_position)


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if h.kind == "burn" or h.momentum() <= 0.0:
		return
	super(h, sleeve)
	if not _razor_reply.is_empty():
		note("shed")


func _check_patch(q: Dictionary, dt: float) -> void:
	if not _owns(q) or (q.guard and coat <= 0.0) or q.turned:
		_release(q, "released")
		return
	if q.guard or q.f is Creature:
		return
	# Deliberately stand still with a free hand committed to the Ward.
	# The guard remains normal. Moving interrupts the tear.
	var ward := DuelWard.of_fighter(q.f)
	if ward != null and ward.up and not q.f.in_air() and q.f.torso.linear_velocity.slide(UP).length() <= 0.86 and not is_instance_valid(q.f.grabbed_by):
		q.peel = float(q.peel) + dt
		if float(q.peel) >= float(cfg.peel_s):
			_release(q, "peeled")
	else:
		q.peel = 0.0


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	_finish_cuts()
	_watch_grab()
	_launch()
	# A new owner decides when a captured piece ends.
	thrown = thrown.filter(func(p): return p.cast == cast_id and p.caster == source and not p.has_meta(&"catcher_hold"))
	super(dt)
	for q: Dictionary in stitches.duplicate():
		_check_patch(q, dt)


func unmake(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast == cast_id and p.caster == source and not p.has_meta(&"catcher_hold") and at.distance_to(p.pos) < r + p.radius and sees(at, p.pos):
			p.set_meta(&"bare_steel", true)
			note("stripped", p.id)
	for q: Dictionary in stitches.duplicate():
		if _owns(q) and at.distance_to(q.p.to_global(q.a)) <= r + 0.21 and sees(at, q.p.to_global(q.a)):
			if q.guard:
				coat = 0.0
			_release(q, "undone")


func busy() -> bool:
	return super() or not _cuts.waiting.is_empty() or not stitches.is_empty() or not flights.is_empty() or age < _wait


func retire() -> void:
	if retired:
		return
	super()
	_cuts.waiting.clear()
	flights.clear()
	posts.clear()
	_razor_reply.clear()
	trap.clear()
	stuck.clear()
	saw.clear()
	hunt = Vector3.INF
	fan = Vector3.INF
	coat = 0.0
	held = -1.0
	for q: Dictionary in stitches.duplicate():
		_release(q, "released")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast == cast_id and p.caster == source and not p.has_meta(&"catcher_hold"):
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	Steel.stitched(self, out)


func glows() -> Array:
	if quiet:
		return []
	var lights := []
	for q: Dictionary in stitches:
		if _owns(q):
			lights.append({"at":q.p.to_global(q.a), "r":0.88, "e":0.72, "c":Steel.BRASS})
			if lights.size() == 2:
				break
	return lights
