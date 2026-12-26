extends RefCounted
## One cast owns one absolute deadline per victim. Beam can spread to
## another entry during that window. Neither a fresh joint nor removing
## a shell by fire buys another claim or extends the original deadline.
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
const ICE := &"shiver_ice"
var cast: Node
var joints: Array = []
var claims := {}


func _init(owner: Node) -> void:
	cast = owner
	cast.court.hits.landed.connect(_second)


func mark(f: Fighter, p: VoxelPart, at: Vector3, normal: Vector3, wet: bool, linked: bool) -> bool:
	var id := f.get_instance_id()
	var cfg: Dictionary = cast.cfg
	if not claims.has(id):
		var span := float(cfg.wet_s if wet else cfg.dry_s) * float(cast.home.room.dazes(f))
		if linked:
			span *= sqrt(Tuning.f("combo.chain_link_share"))
		claims[id] = {"end": -1.0, "wet": wet, "used": {}}
		if f.has_meta(ICE) or Knockback.guarded(f) or not RuneTrap.claim_control(f, span):
			cast.note("resisted", f)
			return false
		claims[id].end = cast.age + span
		if f is Creature:
			f.stagger = maxf(f.stagger, span * float(cfg.beast_k))
	var q: Dictionary = claims[id]
	var remaining := float(q.end) - float(cast.age)
	if remaining <= 0.0 or q.used.has(p.get_instance_id()):
		return false
	q.used[p.get_instance_id()] = true
	# If he gets dry during a Beam, a new entry only locks. The token
	# stops arc seeking, not the caster's ongoing physical point of aim.
	var frozen := wet and bool(q.wet)
	var stage := frozen and not linked and p != f.torso and not f is Creature
	var prev := p.frozen_until
	var ends := maxf(prev, VoxelPart.clock() + remaining)
	var amount := 0.0
	if frozen:
		f.set_meta(ICE, cast)
		if is_instance_valid(Matter.current):
			amount = float(Matter.current.read(p).wet)
			Matter.current.add_part(p, "wet", -amount)
			Matter.current.add_part(p, "cold", Tuning.f("combo.chain_link_share" if linked else "combo.payload_share"))
		ClothLayer.frost(f, p, at, 0.47 if linked else 1.0)
		cast.note("rime" if linked else "froze", p)
		if stage:
			cast.note("brittle", p)
	else:
		cast.note("locked", p)
	if not f is Creature:
		p.frozen_until = ends
	joints.append({"p": p, "f": f, "at": p.to_local(at), "normal": p.global_basis.inverse() * normal, "wet": frozen,
		"stage": stage, "prev": prev, "deadline": ends, "born": cast.age, "end": q.end, "amount": amount})
	return frozen


func _clear(q: Dictionary, thaw := true) -> void:
	joints.erase(q)
	if is_instance_valid(q.p):
		var p: VoxelPart = q.p
		if not q.f is Creature and is_equal_approx(p.frozen_until, float(q.deadline)):
			p.frozen_until = float(q.prev) if float(q.prev) > VoxelPart.clock() else 0.0
		if thaw and q.wet and is_instance_valid(Matter.current) and float(q.amount) > 0.0:
			Matter.current.wet_part(p, float(q.amount))
	if q.wet and is_instance_valid(q.f) and q.f.has_meta(ICE) and q.f.get_meta(ICE) == cast:
		if not joints.any(func(other): return other.f == q.f and other.wet):
			q.f.remove_meta(ICE)


func step() -> void:
	for q: Dictionary in joints.duplicate():
		if not is_instance_valid(q.p) or not is_instance_valid(q.f) or not q.f.alive or q.p.severed or q.p.missing:
			_clear(q, false)
		elif cast.retired or cast.age >= q.end or (not q.f is Creature and q.p.frozen_until <= VoxelPart.clock()):
			_clear(q)


func melt(at: Vector3, r: float) -> void:
	for q: Dictionary in joints.duplicate():
		if not is_instance_valid(q.p):
			continue
		var point: Vector3 = q.p.to_global(q.at)
		if at.distance_to(point) <= r + 0.11 and cast.sees(at, point):
			_clear(q)
			cast.cue("steam_hiss", point)
			cast.note("melted", point)


func close() -> void:
	if is_instance_valid(cast.court) and is_instance_valid(cast.court.hits) and cast.court.hits.landed.is_connected(_second):
		cast.court.hits.landed.disconnect(_second)
	for q: Dictionary in joints.duplicate():
		_clear(q)


## A real second impact must land on the brittle joint. Reuse the
## established thresholds and one-sever record. Never sever on contact
## from this cast, a passive hazard, a dry lock, a link or a trunk.
func _second(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if result.is_empty() or result.get("clot", false) or h.has_meta(&"shiver") or not is_instance_valid(p) or p.severed or p.missing:
		return
	for q: Dictionary in joints:
		if not q.stage or q.f != f or q.p != p or cast.age >= q.end or cast.age - q.born < cast.cfg.show_s:
			continue
		if p.frozen_until <= VoxelPart.clock() or not cast.home.can_hit(f):
			return
		var head := p == f.head or String(p.part_name).begins_with("neck")
		if not Seam.breaks(h, p == f.torso, head, Tuning.value("lab.frostbite")):
			return
		h.set_meta(&"severed_part", String(p.part_name))
		if h.has_meta(&"cast"):
			SpellHits.spell_state(h)["severed_part"] = String(p.part_name)
		var pieces := result if result.has("severed") else {"severed": [], "removed": []}
		var point := p.to_global(q.at)
		_clear(q, false)
		f.detach_limb(p, pieces, true)
		SpellHits.send_off(p, {"dir": h.velocity.normalized(), "axis": SpellHits.edge_line(h, -h.normal)})
		cast.cue("ice_crack", point)
		cast.note("snapped", point)
		return
