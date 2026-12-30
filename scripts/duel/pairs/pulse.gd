extends "res://scripts/duel/pairs/pair_forms.gd"
## Lightning then Water. Flash at entry, then wet feet conduct in time.
## One clock across every splash. Standing on two puddles never doubles a tick.
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")
const Arc := preload("res://scripts/duel/pairs/pulse_arc.gd")
const Art := preload("res://scripts/duel/pairs/pulse_art.gd")
var pool: Zone
var arcs := []
var posts := []
var font := Vector3.INF
var next_tick := INF
var last_tick := -INF
var _ends := -INF
var _next_beam := 0.0
var _attempted := {}
var _linked := false
var _covered := {}
var _paid := {}
var _reply := {}


func start() -> void:
	pool = Zone.new(self, float(cfg.growth_mps))
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.BLUE, Art.CYAN], "sparks": [Art.GOLD], "light": Art.GOLD, "n": 15}


func busy() -> bool:
	return not _reply.is_empty() or not arcs.is_empty() or not pool.cells.is_empty()


func bolt() -> void:
	_send(Arc.launch(self, ev.tip, ev.aim_dir), 1.0)
	cue("prism_ray", ev.tip)


func burst() -> void:
	var n := int(cfg.burst_n)
	for i in n:
		var u := lerpf(-1.0, 1.0, float(i) / maxi(1, n - 1))
		# Outer branches fork down into their own splashes on the ground.
		var d := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg) * u)) - UP * 0.32 * absf(u)
		_send(d.normalized(), 1.0 / n)
	cue("prism_split", ev.tip)


func _send(d: Vector3, k: float) -> void:
	var p := throw_body("lightning", budget * k, _impact.bind(k), Art.fly, ev.tip, d, float(cfg.speed_mps))
	if p != null:
		# The sweep owns walls, Ward and clashes. Spend its one automatic
		# body blow here instead, reserving current for the floor beats.
		p.hits = p.bounces + 1
		p.can_sever = false


func _impact(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	trace(ev.tip, at)
	_land(at, hit.normal, hit.dir, hit.get("fighter"), hit.get("part"), k,
		by_size("size_m") if spec.form == "bolt" else float(cfg.side_m))


func _land(at: Vector3, n: Vector3, d: Vector3, f: Fighter, p: VoxelPart, k: float, r: float) -> void:
	if f != null:
		if not home.can_hit(f) or DuelDodge.passing(f) or not is_instance_valid(p) or p.severed or warded(f, d, at, "lightning"):
			return
		if not struck.has(f.get_instance_id()):
			if p.has_meta(&"ord_rubber_carom"):
				note("insulated",at)
				return
			jolt(f, p, at, d, float(cfg.entry_k) * k, false)
			note("entry", at)
	else:
		note("surface", at)
	var root := ground(at + n * 0.11)
	if root.is_finite():
		_pour(root, r)
		_drench(root)
	if not _linked:
		_linked = true
		Arc.chain(self, at + n * 0.07, f, {"f":f,"part":p,"at":at})
		cue("rain_blown", at)
		splash(at, UP, 18, 4.1, 0.064, [Art.BLUE, Art.CYAN, Art.GOLD], 0.58)


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for base: Vector3 in row(int(cfg.wall_n), spec.radius_m):
		if sees(mid + UP * 0.21, base + UP * 0.21):
			posts.append(base)
			_pour(base, float(cfg.wall_m))
	cue("rain_fall", mid)


func nova() -> void:
	# Rain drains inward in spokes. The same tile cap spreads the water
	# between the rim and these channels. Leave the eye of the storm dry.
	var centre := feet_point()
	var r := minf(spec.radius_m * 0.82, 2.37)
	for base: Vector3 in ring(int(cfg.rain_n), r):
		posts.append(base)
		_pour(base, float(cfg.rain_m))
		var inward := (centre - base).slide(UP).normalized()
		var prev := base
		for i in range(1, 4):
			var drop := ground(base + inward * (i * 0.38) + UP * 0.12, 0.48)
			if not drop.is_finite() or (drop - centre).slide(UP).length() < 1.12:
				break
			if not sees(prev + UP * 0.12, drop + UP * 0.12) or (ice != null and ice.has(drop)):
				break
			_pour(drop, 0.36)
			prev = drop
	cue("rain_fall", feet_point())


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("rune_carve", spot)


func raise() -> void:
	font = spot_ahead()
	if font.is_finite():
		_pour(font, float(cfg.fountain_m))
		cue("bubble_out", font)


func imbue() -> void:
	set_coat(_answer)
	_soak(source, source.torso, source.torso.global_position)
	cue("charge_hum_rise", source.torso.global_position)


func _answer(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(sleeve):
		return
	# landed runs inside HitQueue.drain. Spend the sleeve here, but never
	# append another hit to the queue while it is being drained.
	coat = 0.0
	_reply = {"origin": sleeve.global_position, "seat": h.caster_id, "away": -h.velocity.normalized()}


func _discharge() -> void:
	var hit := _reply
	_reply = {}
	if not is_instance_valid(source) or not source.alive or not home.live():
		return
	var origin: Vector3 = hit.origin
	for f: Fighter in others():
		if f.slot != hit.seat:
			continue
		var p := brushes(f, origin, float(cfg.reach_m))
		if p == null or not sees(origin, p.global_position):
			break
		var d := origin.direction_to(p.global_position)
		var sink := GroundArc.stop(court, origin, p.global_position)
		if sink.is_finite():
			trace(origin, sink)
			return
		trace(origin, p.global_position)
		_land(p.global_position, -d, d, f, p, 1.0, float(cfg.side_m))
		note("burst_coat")
		return
	splash(origin, hit.away, 12, 2.4, 0.056, [Art.BLUE, Art.GOLD])
	note("shed")


func _pour(at: Vector3, r: float) -> void:
	if retired or _covered.has(Zone.key_of(at)) or (ice != null and ice.has(at)):
		return
	if not is_finite(next_tick):
		next_tick = age + float(cfg.warn_s) + 0.18
		home.scar.mark(at, 0.34, "char")
		note("poured", at)
	pool.pour(at, r)
	if not _covered.is_empty():
		var front: Dictionary = pool.pours.back()
		front.todo = front.todo.filter(func(row): return not _covered.has(row[1]))
	_ends = age + float(cfg.wet_s)


func _soak(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if not is_instance_valid(p) or not is_instance_valid(Matter.current):
		return
	var wet := float(cfg.wet) * minf(1.0, float(share.get("water", 0.0)) / 0.36)
	Matter.current.wet_part(p, wet)
	if not f is Creature:
		ClothLayer.soak(f, p, at, wet)


func _drench(at: Vector3) -> void:
	for target: Array in near(at + UP * 0.84, float(cfg.splash_m), true):
		var f: Fighter = target[0]
		if not home.can_hit(f) or f.in_air() or DuelDodge.passing(f):
			continue
		var boot := leg(f)
		if boot != null and sees(at + UP * 0.14, boot.global_position):
			_soak(f, boot, boot.global_position)


func trace(a: Vector3, b: Vector3) -> void:
	if arcs.size() >= 26:
		arcs.pop_front()
	arcs.append({"a": a, "b": b, "born": age})


## Burn the actual entry point. Every jolt shares the same per-body allowance.
func jolt(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, beat: bool, wet_feet := false) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return
	d = flat_aim() if d.is_zero_approx() else d.normalized()
	var h := blow(f, p, at, d, budget * k, "lightning", "burn", float(cfg.heat) * (0.52 if beat else 1.0))
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"pulse_tick", beat)
	# Only the entry arc burns a small pit. The current under the feet
	# never gouges a fresh hole on every beat or on a return step.
	if not beat and not _paid.has(f.get_instance_id()):
		eats(h, float(cfg.arc_pit_m) * minf(1.0, sqrt(k / float(cfg.entry_k))))
	h.charge_e = float(cfg.charge) * k
	_soak(f, p, at)
	var id := f.get_instance_id()
	var away := d.slide(UP).normalized()
	away = flat_aim() if away.is_zero_approx() else away
	if beat and not _attempted.has(id):
		_attempted[id] = true
		var secs := float(cfg.limp_s) * float(home.room.dazes(f))
		if not Knockback.guarded(f) and RuneTrap.claim_control(f, secs):
			f.stagger = maxf(f.stagger, secs)
			note("jolted", f)
	if not _paid.has(id):
		_paid[id] = true
		pay_off(f, (away + UP * 0.19).normalized(), float(cfg.recoil_mps), Art.flash(), "lightning")
	else:
		# Alternating heel kicks, not a stack of full knockbacks.
		Knockback.push_only(f, Knockback.body_mass(f) * float(cfg.jolt_mps) * float(home.room.yields(f)),
			(away + UP * 0.51).normalized(), at, "lightning")
	note("jolts", int(told.get("jolts", 0)) + 1)
	# The wet_step cue can also play for exhausted arcs or a raised font.
	if beat and wet_feet and f != source and not told.has("charged_step"):
		if f is Creature and duel == null:
			# A queued creature hit may still be discarded on leaving a room.
			h.set_meta(&"charged_step", true)
		else:
			note("charged_step", f)


## If only one boot is wet, hit that shin. A creature conducts through
## the part actually standing in the water, not an arbitrary low limb.
func _boot(f: Fighter, at: Vector3, fallback: VoxelPart) -> VoxelPart:
	var best := INF
	for p: VoxelPart in f.parts if f is Creature else RuneTrap.shins_of(f):
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var sole := p.global_position - UP * p.half_ext.y if f is Creature else p.global_transform * Vector3(0, -p.half_ext.y, 0)
		var d := sole.distance_squared_to(at)
		if d < best:
			fallback = p
			best = d
	return fallback


func _tick() -> void:
	last_tick = age
	next_tick += float(cfg.pulse_s)
	var n := int(told.get("beats", 0)) + 1
	note("beats", n)
	var focus := font if font.is_finite() else pool.first
	cue("fuse_spit", focus)
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or f.in_air() or DuelDodge.passing(f):
			continue
		var feet := pool.under(f)
		var p := leg(f)
		if p == null:
			continue
		var from := Vector3.INF
		if not feet.is_empty():
			from = pool.place(feet[n % feet.size()])
			p = _boot(f, from, p)
		elif font.is_finite() and font.distance_to(p.global_position) <= float(cfg.leap_m) and Arc.conductive(self, f) and sees(font + UP, p.global_position):
			from = font + UP
		if not from.is_finite():
			continue
		var point := p.global_position - UP * p.half_ext.y * 0.7
		var d := flat_aim().cross(UP) * (1.0 if n % 2 == 0 else -1.0)
		var sink := GroundArc.stop(court, from + UP * 0.06, point + UP * 0.32)
		if sink.is_finite():
			trace(from + UP * 0.06, sink)
			continue
		trace(from + UP * 0.06, point + UP * 0.32)
		jolt(f, p, point, d + UP * 0.58, float(cfg.pulse_k), true, not feet.is_empty())
		splash(from, UP, 8, 2.2, 0.06, [Art.GOLD, Art.CYAN], 0.9)
		note("backwash" if f == source else "wet_step", f)


func work(dt: float) -> void:
	for arc: Dictionary in arcs.duplicate():
		if age - float(arc.born) >= float(cfg.after_s):
			arcs.erase(arc)
	if retired:
		_earth()
		return
	if not _reply.is_empty():
		_discharge()
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	var ray := stream(dt)
	if not ray.is_empty() and age >= _next_beam:
		_next_beam = age + float(cfg.beam_step_s)
		var sink := GroundArc.stop(court, ray.from, ray.to)
		trace(ray.from, sink if sink.is_finite() else ray.to)
		if not sink.is_finite() and not ray.hit.is_empty():
			var area := minf(by_size("size_m") * 1.4, 0.54 + held * float(cfg.beam_grow_mps))
			_land(ray.to, ray.hit.n, ray.dir, ray.hit.fighter, ray.hit.part, 1.0, area)
	var caught := sprung()
	if caught != null:
		var spot: Vector3 = trap.at
		var r: float = trap.r
		trap.clear()
		_pour(spot, r)
		_drench(spot)
		cue("bubble_pop", spot)
	if pool.cells.is_empty():
		return
	if age >= _ends:
		_empty()
		return
	pool.grow(dt)
	if age >= next_tick and not pool.cells.is_empty():
		_tick()


func wet_at(at: Vector3) -> bool:
	return pool.has(at)


func _empty() -> void:
	pool.cells.clear()
	pool.pours.clear()
	posts.clear()
	font = Vector3.INF
	next_tick = INF


func _earth() -> void:
	_reply = {}
	_empty()
	trap.clear()
	coat = 0.0
	held = -1.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "earth":
		return
	var grounded := false
	var ground_it: bool = not pool.around(at, r).is_empty() or (not trap.is_empty() and at.distance_to(trap.at) <= r)
	if (coat > 0.0 or not _reply.is_empty()) and is_instance_valid(source):
		ground_it = ground_it or source.torso.global_position.distance_to(at) <= r
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r and sees(p.pos, at):
			p.state = SolidPieces.GONE
			grounded = true
	if ground_it:
		_earth()
	if ground_it or grounded:
		note("grounded", at)
		splash(at, UP, 20, 3.35, 0.075, [Art.GOLD, Color("96755d")], 0.51)
		cue("impact_earth", at)


func cold(at: Vector3, r: float) -> void:
	_cut(at, r, true)


func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	_cut(at, r, false)


func _cut(at: Vector3, r: float, frost: bool) -> void:
	var patch := pool.around(at, r)
	if patch.is_empty():
		return
	if frost and ice == null:
		make_ice(float(cfg.ice_s))
	for k: Vector2i in patch:
		if frost:
			var cell: Dictionary = pool.cells[k]
			cell.t = 0.0
			ice.cells[k] = cell
		_covered[k] = true
		pool.cells.erase(k)
	for front: Dictionary in pool.pours:
		front.todo = front.todo.filter(func(row): return not _covered.has(row[1]))
	if font.is_finite() and not pool.has(font):
		font = Vector3.INF
	posts = posts.filter(func(post): return pool.has(post))
	if pool.cells.is_empty():
		_empty()
	home.scar.mark(at, r * 0.55, "frost" if frost else "char")
	cue("ice_grow" if frost else "steam_hiss", at)
	splash(at, UP, 22, 3.05, 0.073, [Art.CYAN, Art.BLUE] if frost else [Color("bdcbd8"), Color("8b99ac")])
	note("frozen" if frost else "dry", patch.size())


func hazard(at: Vector3) -> Vector3:
	var hazard_at := pool.near(at, 0.54)
	if hazard_at.is_finite():
		return hazard_at
	if ice != null:
		return ice.near(at, 0.42)
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not arcs.is_empty():
		return [{"at": arcs.back().b, "c": Art.GOLD, "e": 1.2, "r": 1.3}]
	return []
