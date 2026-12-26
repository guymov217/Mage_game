extends RefCounted
## A lodged collar. One victim, one control claim, one absolute deadline.
## The iron remains part of the limb until that same deadline, a local
## thaw, a qualifying second impact, a lost cell or removal of the cast.
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const WEIGHT := &"shackle_weight"
const BOOT := &"shackle_boot"
const UP := Vector3.UP
var cast: Node3D
var cfg: Dictionary
var active: Array = []
var claims := {}
var pending: Array = []


func _init(c: Node3D) -> void:
	cast = c
	cfg = c.cfg
	c.court.hits.landed.connect(_second)


static func _live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing


static func _burning(f: Fighter) -> bool:
	return not f is Creature and (Fire.is_burning(f) or (ClothLayer.on() and ClothLayer.burning(f)))


func catch_at(f: Fighter, p: VoxelPart, at: Vector3, n: Vector3) -> void:
	if claims.has(f.get_instance_id()) or pending.any(func(e): return e.f == f):
		return
	pending.append({"f":f, "p":p, "at":p.to_local(at), "normal":p.global_basis.inverse() * n, "frames":0})


func _open(e: Dictionary) -> void:
	var f: Fighter = e.f
	var p: VoxelPart = e.p
	var id := f.get_instance_id()
	var secs := minf(Tuning.f("combo.shackle.thaw_s"), Tuning.f("metal.lodge_s")) * float(cast.home.room.dazes(f))
	claims[id] = {"end":cast.age + secs, "burnt":false}
	if _burning(f) or _hot(p):
		cast.note("thawed", p)
		return
	if f.state != "stand" or Knockback.guarded(f) or float(cast.home.room.yields(f)) <= 0.0 or not RuneTrap.claim_control(f, secs):
		cast.note("resisted", p)
		return
	var at := p.to_global(e.at)
	var n := p.global_basis * (e.normal as Vector3)
	var parts: Array = [p]
	if not f is Creature and cast.spec.form == "burst":
		for side: String in ["L", "R"]:
			var wrist: VoxelPart = f.arm[side].fore
			if _live(wrist) and wrist != p and cast.sees(at, wrist.global_position):
				parts.append(wrist)
	# Splitting a casting across the wrists cannot triple the load.
	for part: VoxelPart in parts:
		var where := at if part == p else part.global_position + n * part.half_ext.x
		_seat(f, part, where, n, secs, 1.0 / parts.size())


func _hot(p: VoxelPart) -> bool:
	return p.spots.any(func(s): return s.kind == "fire" or s.kind == "burn")


func _seat(f: Fighter, target: VoxelPart, at: Vector3, n: Vector3, secs: float, factor: float) -> void:
	var on := Lodged.new(f, target, at, n)
	if not on.holds() or not _live(on.part) or on.part.has_meta(WEIGHT):
		return
	var p := on.part
	var boot := not f is Creature and (p.part_name.begins_with("shin") or p.part_name.begins_with("thigh"))
	# Never freeze both support legs. A wizard already on one good leg
	# can still carry a physical ankle weight without another forced fall.
	var stage := not f is Creature and p != f.torso
	var stiff := not f is Creature
	if boot:
		var other := "R" if p.part_name.ends_with("L") else "L"
		if f.leg_func(other) < 0.72:
			stiff = false
			stage = false
	var mass := minf(Tuning.f("metal.lodge_mass") * factor * float(cast.home.room.yields(f)), p.mass * float(cfg.max_part_k))
	if cast.spec.form == "beam":
		mass /= float(cfg.cap_k)
	var prev := p.frozen_until
	var deadline := maxf(prev, VoxelPart.clock() + secs)
	if stiff:
		p.frozen_until = deadline
		ClothLayer.frost(f, p, at, 0.9)
	if f is Creature:
		f.stagger = maxf(f.stagger, secs * float(cfg.beast_k))
	if boot:
		f.set_meta(BOOT, cast.get_instance_id())
	p.set_meta(WEIGHT, cast.get_instance_id())
	var active_arm: bool = not f is Creature and (p == f.arm.L.fore or p == f.arm.R.fore or p == f.arm.L.upper or p == f.arm.R.upper)
	active.append({"on":on, "f":f, "p":p, "born":cast.age, "end":claims[f.get_instance_id()].end,
		"stage":stage, "boot":boot, "wrist":active_arm, "kg":mass, "base":mass, "prev":prev, "deadline":deadline,
		"stiff":stiff, "frozen_on":true, "weight_cap":p.mass * float(cfg.max_part_k)})
	p.mass += mass
	cast.note("shackled", p)
	if stage:
		cast.note("stage", p)
	cast.cue("ice_grow", at)


func weight(f: Fighter, p: VoxelPart) -> void:
	for q: Dictionary in active:
		if q.f != f or q.p != p or not q.on.holds():
			continue
		var cap := minf(float(q.weight_cap), float(q.base) * float(cfg.cap_k))
		var add := minf(cap - float(q.kg), Tuning.f("metal.lodge_mass") * float(cfg.beam_gain))
		if add > 0.0:
			p.mass += add
			q.kg += add
			cast.note("heavier", q.kg)


func _off(q: Dictionary, why: String) -> void:
	active.erase(q)
	var p: VoxelPart = q.p if is_instance_valid(q.p) else null
	if p != null and p.get_meta(WEIGHT, -1) == cast.get_instance_id():
		p.mass = maxf(0.05, p.mass - float(q.kg))
		p.remove_meta(WEIGHT)
		if q.stiff and is_equal_approx(p.frozen_until, float(q.deadline)):
			p.frozen_until = float(q.prev) if float(q.prev) > VoxelPart.clock() else 0.0
	if q.boot and is_instance_valid(q.f) and q.f.get_meta(BOOT, -1) == cast.get_instance_id():
		q.f.remove_meta(BOOT)
	q.frozen_on = false
	if why == "":
		return
	cast.note(why, p)
	if q.on.holds():
		var at: Vector3 = q.on.at()
		cast.rattle(at)
		if why == "thawed":
			cast.cue("steam_hiss", at)
			if is_instance_valid(Matter.current) and not q.f is Creature:
				Matter.current.wet_part(p, 0.29)


func _second(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if result.is_empty() or h.has_meta(&"shackle_hit") or not _live(p) or not cast.home.can_hit(f) or f is Creature or result.get("clot", false) or result.get("blocked", false):
		return
	var id := f.get_instance_id()
	if not claims.has(id) or claims[id].burnt:
		return
	for q: Dictionary in active.duplicate():
		if q.f != f or q.p != p:
			continue
		if h.school == "fire" or h.heat > 0.0:
			_off(q, "thawed")
			return
		if not q.stage or cast.age >= q.end or cast.age - float(q.born) < cfg.show_s or p.frozen_until <= VoxelPart.clock():
			return
		var head := p == f.head or p.part_name.begins_with("neck")
		if not Seam.breaks(h, p == f.torso, head, Tuning.value("lab.frostbite")):
			return
		# Respect the initiating hit's shared one-sever record. No
		# new damage event and no second break by the other cuffs.
		claims[id].burnt = true
		h.set_meta(&"severed_part", String(p.part_name))
		if h.has_meta(&"cast"):
			SpellHits.spell_state(h)["severed_part"] = String(p.part_name)
		var pieces: Dictionary = result if result.has("severed") else {"severed": [], "removed":[]}
		var spot := p.global_position
		_off(q, "snapped")
		f.detach_limb(p, pieces, true)
		SpellHits.send_off(p, {"dir": h.velocity.normalized(), "axis": SpellHits.edge_line(h, -h.normal)})
		cast.cue("ice_crack", spot)
		return


func thaw(at: Vector3, r: float) -> void:
	for e: Dictionary in pending.duplicate():
		if is_instance_valid(e.p) and at.distance_to(e.p.to_global(e.at)) <= r:
			pending.erase(e)
			cast.note("thawed", e.p)
	for q: Dictionary in active.duplicate():
		if not q.on.holds():
			continue
		var spot: Vector3 = q.on.at()
		if at.distance_to(spot) <= r + float(cfg.thaw_m) and cast.sees(at, spot):
			_off(q, "thawed")


func step(dt: float) -> void:
	# HitQueue and CreatureDirector take their plug before we sample
	# remaining hide. A detached part is never an anchor.
	for e: Dictionary in pending.duplicate():
		if not is_instance_valid(e.p) or not cast.home.can_hit(e.f) or not _live(e.p):
			pending.erase(e)
			continue
		e.frames += 1
		if e.frames >= 2:
			pending.erase(e)
			_open(e)
	for q: Dictionary in active.duplicate():
		if not q.on.holds() or not cast.home.can_hit(q.f):
			_off(q, "lost")
			continue
		var f: Fighter = q.f
		var p: VoxelPart = q.p
		if cast.age >= q.end:
			_off(q, "expired")
		elif _burning(f) or _hot(p) or (q.stiff and p.frozen_until <= VoxelPart.clock()):
			_off(q, "thawed")
		elif f.state != "stand":
			_off(q, "released")
		elif q.boot:
			if f.slow_timer <= dt or f.slow_factor >= float(cfg.leg_k):
				f.slow(dt * 2.0, float(cfg.leg_k))
		elif q.wrist and not p.freeze and is_instance_valid(p.parent_part):
			var v := p.angular_velocity - p.parent_part.angular_velocity
			p.angular_velocity -= v.limit_length(7.5) * minf(1.0, float(cfg.arm_k) * 30.0 * dt)


func close() -> void:
	if is_instance_valid(cast.court) and is_instance_valid(cast.court.hits) and cast.court.hits.landed.is_connected(_second):
		cast.court.hits.landed.disconnect(_second)
	for q: Dictionary in active.duplicate():
		_off(q, "")
	pending.clear()
