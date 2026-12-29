extends "res://scripts/duel/pairs/pair_forms.gd"
## Metal then Water. A tether to a physical wound and a trace along the
## floor, not a timer asking for a second hit on the original victim.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Trace := preload("res://scripts/duel/pairs/wet_trace.gd")
const Current := preload("res://scripts/duel/pairs/drip_current.gd")
const Art := preload("res://scripts/duel/pairs/drip_trail_art.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
var trail: Trace
var slugs := []
var rack := []
var fish := {}
var ray := {}
var path := {}
var shocked := {}
var flashing := -INF
var _expires := 0.0
var _next := 0.0
var _next_probe := 0.0
var _next_drip := 0.0
var _beam_n := 0
var _pending := false
var _targets := []
var dry_until := -INF
var _pool_reply := {}
var _slid := {}


func start() -> void:
	trail = Trace.new(self)
	trail.width = Tuning.f("combo.drip_trail.width_m")
	trail.cap = int(cfg.max_cells)
	_expires = float(Tuning.value("lab.lift_water").pool_s)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.STEEL, Art.BLUE], "sparks":[Art.SILVER, Art.AQUA], "light":Art.AQUA, "n":17}


func busy() -> bool:
	return age < dry_until or not slugs.is_empty() or not trail.cells.is_empty() or not rack.is_empty() or not fish.is_empty() or _pending


func _send(d: Vector3, k: float) -> void:
	var p := throw_body("metal", budget * k, _land.bind(k), Art.slug, ev.tip, d, float(cfg.speed_mps))
	if p == null:
		return
	# The common sweep owns collision. Spend the capped body budget
	# exactly once in _dent, not in the automatic piece hit as well.
	p.hits = p.bounces + 1
	p.can_sever = false
	p.mass_kg = float(cfg.slug_kg) * k
	p.g = 0.0
	p.g_after = 0.89


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("brand_out", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_send(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg) * i)), 1.0 / 3.0)
	cue("brand_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null:
		_dent(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		var b := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(b) and is_instance_valid(Matter.current):
			Matter.current.contact_prop(b, hit.at, "water")
		var spot: Vector3 = hit.at + hit.normal * 0.15
		_draw(spot, spot)
		cue("brand_clang", hit.at)


func nova() -> void:
	_pending = true
	cue("brand_out", source.torso.global_position)


func wall() -> void:
	var row_ := row(int(cfg.wall_n), float(cfg.wall_half_m))
	for i in row_.size():
		var foot: Vector3 = row_[i]
		rack.append({"foot":foot, "at":foot + UP * (0.79 + 0.35 * (i % 2)), "n":i})
		var side := flat_aim().cross(UP)
		_draw(foot - side * 0.49, foot + side * 0.49)
		_draw(foot - flat_aim() * 0.43, foot + flat_aim() * 0.43)
	_next = float(cfg.arm_s)
	if not rack.is_empty():
		cue("brand_rack", rack[rack.size() >> 1].at)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		_draw(foot - flat_aim() * 0.51, foot + flat_aim() * 0.51)
		cue("rune_carve", foot)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		fish = {"at":foot + UP * 0.79, "dir":flat_aim(), "next":0.18, "last":foot}
		cue("bubble_out", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("bubble_out", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if get_meta(&"rolled_receipt", "") == "chaos+water":
		_pool_reply = coat_hit(h, source.torso.global_position)
	# A slug landing on the coat must not cancel its own counter.
	# Let the last pair of dry soles outlast that slug, then expire.
	dry_until = age + minf(coat, Tuning.f("metal.lodge_s"))
	coat = 0.0
	if is_instance_valid(p):
		splash(p.global_position, UP, 11, 1.97, 0.051, [Art.SILVER, Art.BLUE], 0.51)
	note("shed")


func dry_steps(f: Fighter) -> bool:
	return not retired and (coat > 0.0 or age < dry_until) and f == source


func _draw(a: Vector3, b: Vector3) -> void:
	trail.draw_segment(a, b)


func _footprint(q: Dictionary) -> void:
	var f: Fighter = q.link.f
	var base := ground(f.torso.global_position)
	if not base.is_finite() or not sees(f.torso.global_position, base + UP * 0.083):
		q.last = Vector3.INF
		return
	for other in home._alive():
		if other.has_method(&"dry_steps") and other.dry_steps(f):
			q.last = Vector3.INF
			other.note("dry_step", base)
			return
	if (q.last as Vector3).is_finite() and base.distance_to(q.last) <= float(cfg.step_m):
		_draw(q.last, base)
	else:
		_draw(base, base)
	q.last = base
	note("drip", base)


func _dent(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	if warded(f, dir, at, "metal"):
		return
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form not in ["beam","burst"]:
		return
	var reserve := budget * (float(cfg.thump_k) + 0.001) - float(_given.get(f.get_instance_id(), 0.0))
	var h := blow(f, p, at, dir, minf(reserve, budget * float(cfg.thump_k) * k), "metal")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	# Thin limbs can crack under a full slug. Keep the rune and face safe.
	if spec.form == "rune" or k < 0.8 or p == f.torso or String(p.part_name).begins_with("head"):
		h.set_meta(&"bone_safe", true)
	h.wet = clampf(float(cfg.wet) * Tuning.f("combo.payload_share") * spec.power, 0.18, 1.0)
	eats(h, float(cfg.pit_m) * sqrt(k))
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, h.wet)
		if not f is Creature:
			ClothLayer.soak(f, p, at, h.wet)
	Contacts.wet(self, f, at)
	var normal := (h.point - p.global_position).normalized()
	if normal.is_zero_approx():
		normal = -dir
	var link := Lodged.new(f, p, h.point, normal)
	var q := {"link":link, "ends":age + Tuning.f("metal.lodge_s"), "last":Vector3.INF, "k":k, "iced":false}
	slugs.append(q)
	if link.holds():
		_footprint(q)
	if first:
		var dv := float(cfg.recoil_mps) * clampf(sqrt(k * spec.power), 0.59, 1.15)
		pay_off(f, dir + UP * 0.18, dv / Tuning.f("knockback.gain_hit"), Art.print_of(), "metal")
	splash(h.point, UP, 16, 2.73, 0.063, [Art.SILVER, Art.BLUE, Art.AQUA], 0.57)
	cue("brand_clang", h.point)
	note("lodged", p)


func _weigh(q: Dictionary, tick: bool) -> void:
	if age >= q.ends or not q.link.holds() or not home.can_hit(q.link.f):
		shed(q, "shed_slug")
		return
	var part: VoxelPart = q.link.part
	if not part.freeze:
		var load_n := Tuning.f("metal.lodge_mass") * float(q.k) * 9.81 * float(home.room.yields(q.link.f))
		part.apply_central_force(Vector3.DOWN * load_n)
		told["weight_N"] = maxf(load_n, float(told.get("weight_N", 0.0)))
	if tick and not q.iced:
		_footprint(q)


func shed(q: Dictionary, why: String) -> void:
	if q.link.holds():
		var at: Vector3 = q.link.at()
		cue("brand_clang", at)
		splash(at, UP, 9, 2.57, 0.064, [Art.SILVER, Art.STEEL], 0.44)
	slugs.erase(q)
	note(why)


func iron_sites(list: Array, ignore: Fighter) -> void:
	for q: Dictionary in slugs:
		if q.link.f != ignore and q.link.holds():
			list.append({"at":q.link.at()})
	for b: Dictionary in rack:
		list.append({"at":b.at})


func iron_wet(f: Fighter) -> bool:
	for q: Dictionary in slugs:
		if q.link.f == f and q.link.holds() and not q.iced:
			return true
	return false


func nearest_drop(at: Vector3) -> Vector3:
	var wet := trail.near(at, INF)
	return wet + UP * 0.072 if wet.is_finite() and sees(at, wet + UP * 0.072) else Vector3.INF


func wet_at(at: Vector3) -> bool:
	return not retired and trail.has(at)


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if not p.in_flight() or p not in thrown:
		return
	p.state = SolidPieces.GONE
	_draw(at, at)
	splash(at, UP, 16, 2.71, 0.071, [Art.AQUA, Art.STEEL], 0.53)
	cue("brand_clang", at)
	note("intercept", at)


## A live same-school magnet in the practice court can also take a
## passing slug. Count it against the field's ordinary loose-iron limit.
func _caught_lab(p: SolidPieces.Piece) -> bool:
	var lab: Node = home.lab()
	if not is_instance_valid(lab) or not is_instance_valid(lab.forces) or not p.in_flight():
		return false
	for row: Dictionary in lab.forces.fields:
		if row.id != "metal" or row.owner == source or not is_instance_valid(row.target):
			continue
		var dt := float(duel.clock) - float(row.begin)
		if dt < 0.12 or dt > 1.14 or row.props.size() + int(row.get("caught_iron", 0)) >= int(lab.cfg.max_props):
			continue
		var centre: Vector3 = row.target.torso.global_position if row.follow else row.at
		if row.follow and (centre.distance_to(row.at) > float(lab.cfg.radius_m) or not sees(centre, row.at)):
			continue
		if p.pos.distance_to(centre) < float(lab.cfg.radius_m) and sees(centre, p.pos):
			row.caught_iron = int(row.get("caught_iron", 0)) + 1
			caught_magnet(p, centre)
			return true
	return false


func _rack(tick: bool) -> void:
	if age >= spec.duration_s:
		rack.clear()
		return
	for b: Dictionary in rack.duplicate():
		if tick:
			_draw(b.foot, b.foot)
		if age < _next:
			continue
		for item: Array in near(b.at, float(cfg.gate_m)):
			var p: VoxelPart = item[2]
			if struck.has(item[0].get_instance_id()):
				continue
			_dent(item[0], p, p.global_position, flat_aim(), 0.84)
			rack.erase(b)
			break
	if age >= _next:
		_next = age + float(cfg.rack_s)


func _carry_stride(f: Fighter) -> void:
	if spec.form != "wall" or _slid.has(f) or f.in_air() or f.torso.freeze or Knockback.guarded(f):
		return
	var speed := Knockback.com_velocity(f).slide(UP)
	if speed.length() < 0.52:
		return
	for other in home._alive():
		if other.has_method(&"dry_steps") and other.dry_steps(f):
			return
	# Conserve the incoming stride for a short skid. No input lock,
	# permanent material change or repeated acceleration on the rack.
	var carry := speed.limit_length(float(cfg.rack_slip_mps)) * float(home.room.yields(f))
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
			p.apply_central_impulse(carry * p.mass)
	_slid[f] = true
	note("slick", f)


func _swim(dt: float, tick: bool) -> void:
	if age > float(cfg.fish_s):
		fish.clear()
		return
	var old: Vector3 = fish.at
	var target := {}
	var best := float(cfg.rod_m)
	for item: Array in near(old, best):
		if item[0] == source or (not item[0] is Creature and friend(item[0])):
			continue
		if float(item[1]) < best:
			target = {"p":item[2], "f":item[0]}
			best = item[1]
	if target.is_empty() or age < fish.next:
		return
	var d := old.direction_to(target.p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	var aim := d.cross(UP) * (0.32 * sin(age * 11.9))
	fish.dir = (d + aim).normalized()
	var to: Vector3 = old + fish.dir * dt * float(cfg.fin_mps)
	if sees(old, to):
		fish.at = to
	if tick:
		_draw(fish.last, fish.at)
		fish.last = fish.at
	if best <= float(cfg.fin_m):
		_dent(target.f, target.p, target.p.global_position, d, 1.0)
		fish.clear()


func _beam() -> void:
	if ray.is_empty() or age < _next or _beam_n >= int(cfg.beam_n):
		return
	_next = age + float(cfg.beam_s)
	if ray.hit.get("fighter") == null:
		return
	var p: VoxelPart = ray.hit.part
	var at: Vector3 = ray.hit.at
	var stripe := UP.slide(ray.dir) * float(cfg.beam_cut_m)
	var off := stripe * (_beam_n - 1.0)
	if (p.to_local(at + off).abs() - p.half_ext).max(Vector3.ZERO).length() < 0.035 and sees(ray.from, at + off):
		at += off
	_beam_n += 1
	_dent(ray.hit.fighter, p, at, ray.dir, 1.0 / int(cfg.beam_n))


func _answer_pool() -> void:
	var sender := _pool_reply
	_pool_reply = {}
	if retired or not is_instance_valid(source) or not source.alive:
		return
	var a := source.torso.global_position
	for f: Fighter in others():
		if not coat_from(f,sender) or _allied_summon(f) or (not f is Creature and friend(f)):
			continue
		var p := brushes(f,a,float(cfg.grab_m))
		if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
			return
		var at := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		if a.distance_to(at)<=float(cfg.grab_m) and sees(a,at):
			_dent(f,p,at,a.direction_to(at),1.0)
		return


func work(dt: float) -> void:
	if not _pool_reply.is_empty():
		_answer_pool()
	if retired or not home.live():
		path.clear()
		trail.cells.clear()
		fish.clear()
		rack.clear()
		slugs.clear()
		_pending = false
		coat = 0.0
		dry_until = -INF
		held = -1.0
		return
	if thrown.any(func(piece): return piece.in_flight()):
		if age >= _next_probe:
			_targets = Iron.targets(self)
			_next_probe = age + float(cfg.probe_s)
		for p: SolidPieces.Piece in thrown:
			if not _caught_lab(p) and Iron.steer(self, p, _targets, dt, float(cfg.turn_deg_s)):
				if not told.has("bent"):
					note("bent", p.pos)
	if _pending:
		_pending = false
		var centre := source.torso.global_position
		for item: Array in near(centre, float(cfg.nova_m)):
			var part: VoxelPart = item[2]
			_dent(item[0], part, part.global_position, centre.direction_to(part.global_position), 0.74)
	ray = stream(dt)
	_beam()
	var tick := age >= _next_drip
	if tick:
		_next_drip = age + float(cfg.drip_s)
	if not rack.is_empty():
		_rack(tick)
	if not fish.is_empty():
		_swim(dt, tick)
	var f := sprung(true)
	if f != null:
		var p := leg(f)
		var foot: Vector3 = trap.at
		trap.clear()
		if is_instance_valid(p) and sees(foot + UP * 0.06, p.global_position):
			_dent(f, p, p.global_position, UP, 1.0)
	for q: Dictionary in slugs.duplicate():
		_weigh(q, tick)
	trail.grow(dt)
	if age - flashing > float(cfg.arc_s):
		path.clear()
	for key: Vector2i in trail.cells.keys():
		if float(trail.cells[key].t) >= _expires:
			trail.cells.erase(key)
			path.erase(key)
	if tick and not trail.cells.is_empty() and is_instance_valid(Matter.current):
		for walker: Fighter in Growth.bodies():
			if not home.can_hit(walker) or not trail.feet_in(walker, trail.cells):
				continue
			_carry_stride(walker)
			var p := leg(walker)
			if is_instance_valid(p):
				Matter.current.wet_part(p, 0.072)


func conduct(at: Vector3, r: float, seat: int) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.get_meta(&"lightning_bent", false) and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.set_meta(&"lightning_bent", true)
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
			note("deflected", p.pos)
	rack = rack.filter(func(b): return at.distance_to(b.at) > r)
	if not fish.is_empty() and at.distance_to(fish.at) <= r:
		fish.clear()
		note("deflected", at)
	Current.shock(self, at, r, seat)


func cold(at: Vector3, r: float) -> void:
	Current.frost(self, at, r)


func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	for key: Vector2i in trail.around(at, r):
		trail.cells.erase(key)
		path.erase(key)
		note("gap", at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	if ice != null:
		var slip := ice.near(at, 0.52)
		if slip.is_finite():
			return slip
	for b: Dictionary in rack:
		if near_flat(at, b.foot, float(cfg.gate_m)):
			return b.foot
	return fish.at if not fish.is_empty() and at.distance_to(fish.at) < 1.5 else Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not path.is_empty():
		return [{"at":trail.place(path.keys()[0]) + UP * 0.15, "c":Art.FLASH, "e":1.89, "r":2.86}]
	if not fish.is_empty():
		return [{"at":fish.at, "c":Art.AQUA, "e":1.36, "r":2.41}]
	if not slugs.is_empty() and slugs[0].link.holds():
		return [{"at":slugs[0].link.at(), "c":Art.AQUA, "e":1.18, "r":1.63}]
	return []
