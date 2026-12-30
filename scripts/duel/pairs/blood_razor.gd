extends "res://scripts/duel/pairs/razor.gd"
## Swept collision, Ward, wood, stone, held rays and a per-body budget
## come from Razor. Only a real landed edge may register a bleeding seam.
const Flow := preload("res://scripts/duel/pairs/edge_flow.gd")
var bonus := {}
var _dulled := false
var _await_hit := 0.0
var _witness := {}
var scars := []


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var mps := speed if speed > 0.0 else float(cfg.bolt_mps)
	var p := throw_body(spec.subject, budget * k, _meets.bind(k, turn), _drawing().bind(turn, by_size("half_m")), at, way, mps)
	if p != null:
		p.kind = "cut"
		p.can_sever = false
		p.hits = p.bounces + 1
		p.g = 0.0
		p.set_meta(&"range_from", at)
		dress(p)


func dress(_p: SolidPieces.Piece) -> void: pass
func follow(_s: Dictionary, _f: Fighter, _dt: float) -> void: pass
func opened(_s: Dictionary, _h: HitEvent) -> void: pass
func crossed(_s: Dictionary, _h: HitEvent) -> void: pass
func gain(_s: Dictionary, _fresh: float) -> float: return 0.0
func factor() -> float: return 1.0
func again(_s: Dictionary, _h: HitEvent, _fresh: float) -> void: pass


func busy() -> bool:
	return super() or age < _await_hit or not scars.is_empty()


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired:
		return
	_dulled = p.has_meta(&"blunted")
	super(p, hit, k, turn)
	_dulled = false


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if retired or not is_instance_valid(f) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	if spec.form == "nova" and not f is Creature:
		var nearest := INF
		for key: String in ["thighL", "thighR"]:
			var thigh: VoxelPart = f.by_name.get(key)
			if not is_instance_valid(thigh) or thigh.missing or thigh.severed:
				continue
			var gap := thigh.global_position.distance_to(fan)
			if gap < nearest and sees(fan, thigh.global_position):
				nearest = gap
				p = thigh
				at = thigh.global_position
				way = fan.direction_to(at)
	if f is Creature and not is_instance_valid(p):
		return
	super(f, p, at, way, k, turn)


# Razor owns its own strike queue. A rolled answering edge still owes
# the original bid, after the real sender, reach and Ward checks.
func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	if spec.form == "imbue" and get_meta(&"rolled_receipt", "") == "chaos+blood":
		if J <= 0.0 or not is_instance_valid(HitQueue.current) or not is_instance_valid(part) or part.fighter != f or part.severed or part.missing:
			return null
		var bid := get_parent()
		if not is_instance_valid(bid) or not bid.has_method(&"pay_cuff") or not bid.pay_cuff(self, f):
			return null
	return super(f, part, at, way, J, school, kind, heat)


func _prepare(h: HitEvent) -> void:
	h.school = spec.subject
	var paid: String = get_meta(&"rolled_receipt", "")
	h.set_meta(&"pair", paid if paid in ["blood+chaos", "chaos+blood"] else spec.subject + "+" + spec.payload)
	if paid == "chaos+blood":
		h.set_meta(&"ord_bid_cast", cast_id)
	if spec.form in ["raise", "wall", "rune", "imbue"] or _dulled or spec.subject == "blood":
		h.can_sever = false
		h.set_meta(&"bone_safe", true)
	if _dulled:
		h.set_meta(&"depth_k", by_size("depth") * float(cfg.blunt_k))
	else:
		h.set_meta(&"edge_stamp", get_instance_id())
		_await_hit = age + 0.18


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	# Creatures use section loss rather than a wizard's bleeding clock.
	# Keep a visual cut but never manufacture a second damage channel.
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var id := p.get_instance_id()
	if _witness.has(id):
		return
	_witness[id] = true
	var s := Lips.open(p, h, cfg, false)
	s["born"] = age
	scars.append(s)
	splash(h.point, h.normal + UP, 9, 2.04, 0.048, _impact_colors(), 0.23)
	note("beast_edge", p)


func _pay(p: VoxelPart, amount: float) -> float:
	var id := p.fighter.get_instance_id()
	var cap := Tuning.f("blades.wound_bleed_cap")
	var spent := float(bonus.get(id, 0.0))
	# Neither the whole-part limit nor a depleted attack can refund an
	# older cut. Only the fresh increment belongs to this cast.
	var delta := maxf(0.0, minf(amount, cap - maxf(spent, p.bleed)))
	if delta > 0.0:
		bonus[id] = spent + delta
		p.bleed += delta
	return delta


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or f is Creature or not f.alive or not is_instance_valid(p):
		return
	if h.kind != "cut" or p.severed or p.missing or not h.has_meta(&"edge_before"):
		return
	var before := float(h.get_meta(&"edge_before"))
	var fresh := float(h.get_meta(&"edge_delta", 0.0))
	if fresh <= 0.0 or SpellHits.cauterized(p) or not Flow.tissue(res, p):
		return
	var mine := int(h.get_meta(&"edge_stamp", 0)) == get_instance_id()
	var pool: Flow = p.get_meta(Flow.KEY) if p.has_meta(Flow.KEY) else null
	if pool != null and before <= 0.0:
		# Life can close this part and another blow land in the same tick.
		p.remove_meta(Flow.KEY)
		pool = null
	if not mine:
		if pool != null and pool.owns(spec.subject, get_instance_id()):
			for s: Dictionary in seams:
				if s.p == p and s.pool == pool:
					crossed(s, h)
					break
		return
	if pool == null:
		pool = Flow.new()
		p.set_meta(Flow.KEY, pool)
	if pool.rows.has(spec.subject):
		if pool.owns(spec.subject, get_instance_id()):
			for s: Dictionary in seams:
				if s.p == p and s.pool == pool:
					again(s, h, fresh)
					break
		return
	var s := Lips.open(p, h, cfg, false)
	s["pool"] = pool
	s["born"] = age
	s["base"] = fresh
	s["crossed"] = false
	s["owner"] = get_instance_id()
	var share_ := _pay(p, gain(s, fresh))
	var total := fresh + share_
	s["full"] = total
	pool.own(spec.subject, get_instance_id(), total, factor())
	# A surface chip can draw blood without opening the native deep
	# wound path. Give it a real local opening for healing and scabs.
	if int(p.get_meta(&"life_cut_order", 0)) == int(h.get_meta(&"edge_order", 0)):
		p.open_wound(s.a, s.out, false, 0.0, total)
	elif p.has_meta(&"wind_cut"):
		var cut: Dictionary = p.get_meta(&"wind_cut")
		cut.flow = maxf(float(cut.flow), total)
	seams.append(s)
	opened(s, h)
	note("seam", p)
	splash(h.point, h.normal + UP * 0.22, 9, 1.93, 0.046, _impact_colors(), 0.19, 0.72)


func owns(s: Dictionary) -> bool:
	if not Lips.live(s):
		return false
	var p: VoxelPart = s.p
	return p.has_meta(Flow.KEY) and is_same(p.get_meta(Flow.KEY), s.pool) and s.pool.owns(spec.subject, get_instance_id())


func release_lip(s: Dictionary, heal: bool) -> void:
	if is_instance_valid(s.p) and s.p.has_meta(Flow.KEY) and is_same(s.p.get_meta(Flow.KEY), s.pool):
		s.pool.separate(s.p, spec.subject, get_instance_id(), heal)
	seams.erase(s)


func tend(at: Vector3, r: float, why: String) -> void:
	for s: Dictionary in seams.duplicate():
		if not owns(s):
			continue
		var point := Lips.place(s)
		if at.distance_to(point) <= r and sees(at, point):
			release_lip(s, true)
			note(why, s.p)
			splash(point, UP, 7, 1.67, 0.048, _impact_colors(), 0.18)
			cue("orb_seat", point)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if ev.open_cut > 0.0:
		ev.sync_cut(casting_arm())
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_razor_reply = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("burst_coat")
	super(dt)
	for s: Dictionary in seams.duplicate():
		if not owns(s) or not s.p.fighter.alive or s.p.bleed <= 0.0 or float(s.pool.rows[spec.subject].amount) <= 0.0:
			release_lip(s, false)
		elif SpellHits.cauterized(s.p):
			release_lip(s, true)
		else:
			s.t = age - float(s.born)
			follow(s, s.p.fighter, dt)
	for s: Dictionary in scars.duplicate():
		if not Lips.live(s) or age - float(s.born) > float(cfg.smear_s):
			scars.erase(s)
		else:
			s.t = age - float(s.born)


func _clean() -> void:
	for s: Dictionary in seams.duplicate():
		release_lip(s, false)
	scars.clear()


func retire() -> void:
	super()
	_clean()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	_razor_reply.clear()
	posts.clear()
	stuck.clear()
	saw.clear()
	hunt = Vector3.INF
	fan = Vector3.INF
	held = -1.0
	trap.clear()
	coat = 0.0


func _exit_tree() -> void:
	_clean()
	super()
