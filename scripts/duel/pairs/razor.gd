extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared Blades body. One swept edge and one sever ledger. The second school decides
## what travels with the edge, what survives the contact and what can counter it.
const Art := preload("res://scripts/duel/pairs/searing_art.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
var seams := []
var posts := []
var hunt := Vector3.INF
var fan := Vector3.INF
var saw := {}
var stuck := []
var _cast := {}                       # all teeth share one sever and one chance per part
var _next := 0.0
var _props := {}
var _sheet := 0.0
var _razor_reply := {}


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.GOLD, Art.OXIDE], "sparks": [Art.FIRE, Art.HOT], "light": Art.FIRE, "n": 12}


func busy() -> bool:
	return (not retired and not _razor_reply.is_empty()) or not seams.is_empty() or not posts.is_empty() or hunt.is_finite() or fan.is_finite() or not stuck.is_empty()


func bolt() -> void:
	_send(ev.tip, ev.aim_dir, 1.0)
	cue("stone_whistle", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		var d := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * i)
		_send(ev.tip, d, 1.0 / 3.0, i * 0.36)
	cue("release_blades", ev.tip)


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var p := throw_body("blades", budget * k, _meets.bind(k, turn), _drawing().bind(turn, by_size("half_m")), at, way, speed)
	if p != null:
		# The sweep owns travel, clashes, Ward and prop hits. Reserve its single automatic
		# body blow: the callback below spends it as an oriented cut through blow(), once.
		p.hits = 1
		p.kind = "cut"
		p.set_meta(&"range_from", at)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	_edge_reached(p, hit.at)
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var way: Vector3 = hit.dir
	if hit.body:
		var paid := minf(k, p.mass_kg * float(hit.speed) / maxf(budget, 0.001))
		_slice(hit.fighter, hit.part, at, way, paid, turn)
	else:
		_prop(SolidPieces.breakable_of(hit.collider), at, way, k, true)
	splash(at, -way, 8, 2.7, 0.04, _impact_colors(), 1.2)


func wall() -> void:
	lasting = true
	posts = row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	if not posts.is_empty():
		cue("release_blades", posts[posts.size() >> 1])


func nova() -> void:
	fan = source.torso.global_position - UP * 0.16
	cue("release_blades", fan)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("brand_clang", at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		hunt = at
		lasting = true
		cue("brand_clang", at)


func imbue() -> void:
	lasting = true
	set_coat(_snag)
	cue("release_blades", source.torso.global_position)


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(sleeve):
		return
	coat = 0.0
	var at := sleeve.global_position
	note("burst_coat", at)
	splash(at, -h.velocity.normalized(), 14, 3.0, 0.045, _impact_colors(), 1.3)
	# Never submit a fresh cut inside the incoming hit's landed callback.
	_razor_reply = coat_hit(h, at)


func _answer_razor() -> void:
	var reply := _razor_reply
	_razor_reply = {}
	if retired or not is_instance_valid(source) or not source.alive:
		return
	var at: Vector3 = reply.at
	for f: Fighter in others():
		if not coat_from(f, reply) or (not f is Creature and friend(f)) or DuelDodge.passing(f):
			continue
		var p := Lips.hand(f, at) if not f is Creature else brushes(f, at, float(cfg.reach_m))
		if not is_instance_valid(p):
			break
		# brushes tests the near skin. A toad's centre may be past the
		# reach of the sleeve even while its flank touches the cloth.
		var aim := p.global_position
		if f is Creature:
			aim = p.to_global(p.to_local(at).clamp(-p.half_ext, p.half_ext))
		if at.distance_to(aim) <= float(cfg.reach_m) and sees(at, aim):
			_slice(f, p, aim, at.direction_to(aim), 1.0)
			if struck.has(f.get_instance_id()):
				note("caught", p.part_name)
		break


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not is_instance_valid(f) or f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	if way.is_zero_approx():
		way = flat_aim()
	way = way.normalized()
	if warded(f, way, at, "blades"):
		return
	var first := not struck.has(f.get_instance_id())
	_sheet = turn
	var h := blow(f, p, at, way, k * budget, "blades", "cut")
	if h == null:
		return
	if first:
		var d := way.slide(UP)
		if d.length_squared() < 0.01:
			d = flat_aim()
		pay_off(f, d.normalized(), float(cfg.recoil_mps), _flash(), "blades")
		cue("impact_blades_body", at)
		note("cut", p.part_name)
	if f is Creature:
		_on_beast(p, h)


func _prepare(_h: HitEvent) -> void: pass
func _on_beast(_p: VoxelPart, _h: HitEvent) -> void: pass
func _on_prop(_b: Breakable, _at: Vector3) -> void: pass
func _on_body(_h: HitEvent, _part: VoxelPart) -> void: pass
func _edge_reached(_p: SolidPieces.Piece, _at: Vector3) -> void: pass
func _flash() -> Dictionary: return Art.flash()
func _impact_colors() -> Array: return [Art.HOT, Art.FIRE]
func _drawing() -> Callable: return Art.flying


## As in PairCast.strike, with the edge, depth and shared sever state set BEFORE the queue
## snapshots can_sever. Each payload prepares only the effects it needs.
func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", _heat := 0.0) -> HitEvent:
	if J <= 0.0 or not is_instance_valid(HitQueue.current) or not is_instance_valid(part):
		return null
	var h := HitEvent.new()
	h.caster_id = source.slot if is_instance_valid(source) else -1
	h.school = school
	h.kind = kind
	h.spell_name = spec.name
	# Match PairCast: synthesize an entry face only for an aimed centre.
	# A real contact can be inside the box on a recessed voxel or a cuff.
	if not f is Creature and at.is_equal_approx(part.global_position):
		at = _comes_in(part, at, way)
	h.point = at
	h.part = String(part.part_name)
	_last_surface[f.get_instance_id()] = [part, at, Engine.get_physics_frames()]
	h.normal = -way
	h.velocity = way * float(cfg.strike_mps)
	h.mass_kg = J / float(cfg.strike_mps)
	h.can_sever = spec.size_class >= 2 and spec.form != "rune"
	# Keep the native cutting edge, but credit the paid draw that owns it.
	# A reserved fang must use this edge's actual contact on the body.
	var receipt: String = get_meta(&"rolled_receipt", "blades+" + spec.payload)
	h.set_meta(&"pair", receipt)
	if receipt == "chaos+beasts" and has_meta(&"direct_fang"):
		set_meta(&"direct_fang", {"f": f, "p": part, "a": at, "d": way})
	h.set_meta(&"school_trial", true)
	h.set_meta(&"razor", cast_id)
	h.set_meta(&"depth_k", by_size("depth"))
	h.set_meta(&"no_auto_ignite", true)
	_prepare(h)
	mark_blade_roll(h)
	if spec.size_class == 0 or spec.form == "rune":
		h.set_meta(&"bone_safe", true)
	SpellHits.set_cast(h, _cast)
	SpellHits.set_edge(h, Art.edge(way, _sheet) * by_size("half_m") * 2.0)
	if not home.room.strike(self, f, h, J):
		HitQueue.current.push(h, f, part, J, h.point, cast_id, way)
	struck[f.get_instance_id()] = true
	return h


func _landed(h: HitEvent, _f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if int(h.get_meta(&"razor", -1)) != cast_id or res.is_empty() or part.severed or part.missing:
		return
	_on_body(h, part)


func _prop(b: Breakable, at: Vector3, way: Vector3, k: float, swept := false) -> void:
	if not is_instance_valid(b) or b.broken or _props.has(b):
		return
	_props[b] = true
	if b.kind == "stone":
		k *= float(cfg.rock_k)
		if swept and is_instance_valid(SolidPieces.current):
			# Cap the queued impact before SolidPieces flushes the prop account.
			SolidPieces.current.set_cast_cap(cast_id, budget * k)
		note("shattered", at)
	elif b.kind == "wood":
		stuck.append({"b": b, "a": b.to_local(at), "d": b.global_basis.inverse() * way, "end": age + float(cfg.stick_s)})
		note("stuck", at)
	if not swept:
		b.struck(at, budget * k, way)
	_on_prop(b, at)
	note("scored", at)


func work(dt: float) -> void:
	if not _razor_reply.is_empty():
		_answer_razor()
	for lodged: Dictionary in stuck.duplicate():
		if age >= float(lodged.end) or not is_instance_valid(lodged.b) or lodged.b.broken:
			stuck.erase(lodged)
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight():
			continue
		if spec.form == "burst" and p.pos.distance_to(p.get_meta(&"range_from")) > float(cfg.burst_m):
			p.state = SolidPieces.GONE
		if p.ward_hit and not told.has("ward"):
			note("ward")
	saw = stream(dt)
	if not saw.is_empty() and age >= _next:
		_next = age + float(cfg.beat_s)
		var hit: Dictionary = saw.hit
		if not hit.is_empty():
			if hit.get("fighter") != null:
				_slice(hit.fighter, hit.part, hit.at, saw.dir, float(cfg.saw_k), sin(age * 14.0) * 0.6)
			else:
				_prop(SolidPieces.breakable_of(hit.collider), hit.at, saw.dir, float(cfg.saw_k))
	if retired or age > spec.duration_s:
		posts.clear()
		hunt = Vector3.INF
	if not posts.is_empty():
		_curtain()
	if fan.is_finite():
		_ring()
	if hunt.is_finite() and age >= float(cfg.hunt_s):
		_hunt()
	var f := sprung()
	if f != null:
		var p := leg(f)
		var a: Vector3 = trap.at
		if p != null and sees(a + UP * 0.18, p.global_position):
			_slice(f, p, p.global_position, (p.global_position - a).normalized(), 1.0)
			splash(a, UP, 16, 3.0, 0.055, _impact_colors(), 1.3)
			trap.clear()


func _hunt() -> void:
	var at := hunt + UP * float(cfg.rise_m)
	var best := float(cfg.hunt_m)
	var mark := Vector3.INF
	for f: Fighter in others():
		var target := skin_at(f, at)
		var gap := at.distance_to(target)
		if gap < best and sees(at, target):
			best = gap
			mark = target
	if mark.is_finite():
		_send(at, at.direction_to(mark), 1.0, 0.0, float(cfg.hunt_mps))
		cue("stone_whistle", at)
		note("hunted", mark)
		hunt = Vector3.INF


func _curtain() -> void:
	var width := float(cfg.wall_half_m)
	var high := float(cfg.wall_high_m)
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		for foot: Vector3 in posts:
			var middle := foot + UP * high * 0.54
			var p := brushes(f, middle, width) if f is Creature else f.torso
			if p == null or flat_gap(f, foot) > width or absf(p.global_position.y - middle.y) > high * 0.6:
				continue
			if sees(middle, p.global_position):
				var d := flat_aim()
				_slice(f, p, p.global_position, d if d.dot(p.global_position - foot) >= 0.0 else -d, 1.0)
				break
	if age >= _next:
		_next = age + float(cfg.beat_s)
		for foot: Vector3 in posts:
			var q := PhysicsRayQueryParameters3D.create(foot + UP * 0.06, foot + UP * high, MASK)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				_prop(SolidPieces.breakable_of(hit.collider), hit.position, UP, 0.5)


func _ring() -> void:
	var u := minf(1.0, age / float(cfg.ring_s))
	for found: Array in near(fan, spec.radius_m * u):
		var f: Fighter = found[0]
		if not struck.has(f.get_instance_id()):
			var p: VoxelPart = found[2]
			_slice(f, p, p.global_position, fan.direction_to(p.global_position), 1.0, -PI / 6.0)
	if u >= 1.0:
		fan = Vector3.INF


func felt(school: String, at: Vector3, r: float, _energy: float, away: Vector3) -> void:
	if school != "earth":
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"blunted") or p.pos.distance_to(at) > r:
			continue
		var spin := -1.0 if away.is_finite() and p.vel.cross(at - away).y < 0.0 else 1.0
		p.vel = p.vel.rotated(UP, spin * float(cfg.deflect_rad)) * float(cfg.blunt_k)
		p.set_meta(&"blunted", true)
		splash(p.pos, UP, 7, 2.0, 0.055, [Art.OXIDE, Art.GOLD])
		cue("brand_clang", p.pos)
		note("blunted", p.pos)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.wall_half_m)):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
