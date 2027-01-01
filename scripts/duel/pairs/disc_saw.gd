extends "res://scripts/duel/pairs/pair_forms.gd"
## Metal → Blades. A toothed iron disc comes down on the floor and rolls: through the table, the bench, the post, and the shins
## behind them (saw_roll.gd). It seeks a real plate, climbs to it and saws a narrow gap. Flesh receives just the one cut.
const Roll := preload("res://scripts/duel/pairs/saw_roll.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
const Joint := preload("res://scripts/duel/pairs/weld_joint.gd")
const Teeth := preload("res://scripts/duel/pairs/saw_track.gd")
const Art := preload("res://scripts/duel/pairs/disc_saw_art.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
var discs := []
var rack := []
var crab := {}
var rail := {}
var shards := []
var loads := {}
var rolls := []                    # (saw_roll.gd)
var grooves := []                  # [at, along, born]: the slit it leaves in the floor
var arm := {}                      # the Ray's: a saw on a long arm
var sawn_n := 0
var gnaws := false
var _orders := []
var _reply := {}
var _bite := -1.0                   # a blow on iron is under way: the teeth wait for its end
var _next := 0.0
var _scan := -1.0
var _metal := []
var _cast := {}


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.STEEL, Art.BLACK], "sparks": [Art.TIP, Art.GOLD], "light": Art.ICE, "n": 14}


func busy() -> bool:
	return age < _bite or not rolls.is_empty() or not arm.is_empty() or not discs.is_empty() or not _orders.is_empty() or not _reply.is_empty() or not rack.is_empty() or not crab.is_empty() or not shards.is_empty()


func bolt() -> void:
	_metal = _plates()
	Roll.send(self, ev.tip, ev.aim_dir, float(cfg.bolt_k), float(cfg.roll_m), float(cfg.disc_m), float(cfg.roll_mps))
	cue("release_blades", ev.tip)
	cue("brand_out", ev.tip)


func groove(at: Vector3, along: Vector3) -> void:
	grooves.append([at, along, age])
	if grooves.size() > 220:
		grooves.pop_front()


func sparks(at: Vector3, out: Vector3, n: int, mps: float) -> void:
	splash(at, out, n, mps, 0.036, [Art.GOLD, Color("ff8a2e"), Art.TIP], 2.4)


func _plates() -> Array:
	var out := []
	for f: Fighter in others():
		if f is Creature or friend(f) or DuelDodge.passing(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed:
				continue
			for ad: Dictionary in p.get_meta(&"armor", []):
				if not Fighter._cosmetic(ad.id) and ClashSound.is_metal(ad.mat) and 1 in ad.on:
					out.append({"at": p.global_position, "f": f, "p": p})
					break
	return out


func burst() -> void:
	var plates := _plates()
	for i: int in [0, -1, 1]:
		var way := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i)
		var choice := {}
		var score := INF
		for row_: Dictionary in plates:
			var offset: Vector3 = row_.at - ev.tip
			var angle := way.angle_to(offset)
			if angle > deg_to_rad(float(cfg.fan_deg)) * 2.0 or offset.length() > float(cfg.burst_m) + 0.6 or not sees(ev.tip, row_.at):
				continue
			if angle < score:
				score = angle
				choice = row_
		if not choice.is_empty():
			plates.erase(choice)
		Roll.send(self, ev.tip, way, float(cfg.fan_k), float(cfg.burst_m), float(cfg.fan_m), float(cfg.roll_mps), choice.get("p"))
	cue("release_blades", ev.tip)


func beam() -> void:
	super()
	cue("charge_hum_rise", ev.tip)


## The Ray's saw stays at the end of the arm and goes where the wand goes.
func _stream(dt: float) -> void:
	rail = stream(dt)
	if rail.is_empty() or held > float(cfg.arm_hold_s):
		held = -1.0
		if not arm.is_empty():
			var d := Roll.send(self, arm.at, arm.way, 0.0, 0.0, float(cfg.disc_m), 0.1)
			d.spin = arm.spin
			_drop_node(arm)
			arm.clear()
		rail.clear()
		return
	var to: Vector3 = rail.to
	var under := ground(to, 3.0)
	if under.is_finite() and to.y - under.y < float(cfg.disc_m):
		to.y = under.y + float(cfg.disc_m)
	if arm.is_empty():
		arm = {"at": rail.from, "way": flat_aim(), "spin": 0.0, "sawn": [], "lean": 0.0}
	var was: Vector3 = arm.at
	arm.at = was.move_toward(to, float(cfg.arm_mps) * dt)
	arm.spin += 34.0 * dt
	var way := (rail.dir as Vector3).slide(UP).normalized()
	if not way.is_zero_approx():
		arm.way = way
	var hit: Dictionary = rail.hit
	if not hit.is_empty() and (arm.at as Vector3).distance_to(hit.at) < float(cfg.disc_m) + 0.12:
		var b := hit.get("body", hit.get("collider")) as Breakable
		if b != null and not b.masonry and b.kind not in Roll.HARD and b not in arm.sawn:
			arm.sawn.append(b)
			Roll.through(self, b, hit.at, arm.way, float(cfg.disc_m) * 2.0)
	if age < _next:
		return
	_next = age + float(cfg.beat_s)
	sparks(arm.at - UP * float(cfg.disc_m) * 0.8, UP - (arm.way as Vector3), 4, 4.0)
	cue("stone_whistle", arm.at)
	for f: Fighter in others():
		var p := brushes(f, arm.at, float(cfg.disc_m) + 0.16)
		if p != null:
			var plate := Iron.armour(f)
			if plate != null and plate.global_position.distance_to(arm.at) < 0.7:
				p = plate
			_contact(f, p, skin_at(f, arm.at), arm.way, float(cfg.beam_k), false)


func _drop_node(d: Dictionary) -> void:
	if d.has("node") and is_instance_valid(d.node):
		d.node.queue_free()


func nova() -> void:
	_metal = _plates()
	var start := feet_point() + UP * float(cfg.shin_m)
	var reach := float(cfg.nova_m)
	var n := int(cfg.nova_n)
	var guided := {}
	for item: Array in near(start, reach):
		var f: Fighter = item[0]
		var p: VoxelPart = item[2] if f is Creature else leg(f)
		if not is_instance_valid(p) or not sees(start, p.global_position):
			continue
		var d := start.direction_to(p.global_position)
		var key := posmod(roundi(flat_aim().signed_angle_to(d.slide(UP), UP) * n / TAU), n)
		guided[key] = d
	for i in n:
		var d: Vector3 = guided.get(i, flat_aim().rotated(UP, i * TAU / n))
		Roll.send(self, start + d.slide(UP).normalized() * 0.5, d, float(cfg.bolt_k), reach, float(cfg.fan_m), float(cfg.roll_mps) * 0.8)
	cue("release_blades", start)
	cue("brand_rack", start)


func wall() -> void:
	lasting = true
	var r := float(cfg.disc_m)
	for a: Vector3 in row(int(cfg.wall_n), float(cfg.wall_m)):
		if sees(a + UP * 0.14, a + UP * 0.7):
			rack.append({"foot": a, "at": a + UP * r, "blunt": false, "way": flat_aim(), "spin": rack.size() * 0.7, "lean": 0.0})
	if not rack.is_empty():
		cue("brand_rack", rack[0].at)
		cue("release_blades", rack[rack.size() - 1].at)


func _rack() -> void:
	if age > minf(spec.duration_s, float(cfg.wall_s)):
		for b: Dictionary in rack:
			var d := Roll.send(self, b.at, b.way, 0.0, 0.0, float(cfg.disc_m), 0.1)
			d.spin = b.spin
			_drop_node(b)
		rack.clear()
		return
	if age < float(cfg.arm_s):
		return
	if age >= _next:
		_next = age + 0.16
		var one: Dictionary = rack[int(age * 9.0) % rack.size()]
		sparks((one.foot as Vector3) + UP * 0.04, UP - flat_aim(), 3, 3.2)
	for b: Dictionary in rack.duplicate():
		for item: Array in near(b.at, float(cfg.wall_reach_m)):
			var f: Fighter = item[0]
			if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
				continue
			var p := brushes(f, b.at, float(cfg.disc_m) + 0.2)
			if p == null:
				continue
			var way: Vector3 = b.at.direction_to(p.global_position)
			_contact(f, p, p.global_position, way, float(cfg.bolt_k), b.blunt)
			if struck.has(f.get_instance_id()):
				sparks(b.at, UP, 12, 4.4)
				_drop_node(b)
				rack.erase(b)
				break


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, float(cfg.rune_m))
		trap.blunt = false
		cue("rune_carve", spot)


## A saw as tall as a man's waist, half of it out of the floor, coming through the paving like a fin.
func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		crab = {"foot": a, "at": a, "way": flat_aim(), "dir": flat_aim(), "stride": 0.0, "blunt": false, "spin": 0.0, "lean": 0.0, "sawn": [], "trail": a}
		lasting = true
		cue("brand_clang", a)
		cue("stone_burst", a)
		sparks(a, UP, 16, 4.6)


func _crawl(dt: float) -> void:
	if age >= float(cfg.crab_s):
		_drop_node(crab)
		crab.clear()
		return
	crab.spin += 26.0 * dt
	if age >= _next:
		_next = age + 0.12
		sparks((crab.foot as Vector3) + (crab.dir as Vector3) * float(cfg.fin_m) * 0.8 + UP * 0.04, UP * 0.9 - (crab.dir as Vector3), 4, 4.2)
		cue("stone_whistle", crab.foot)
	var foot: Vector3 = crab.foot
	var a := foot + UP * float(cfg.shin_m)
	var chosen: Fighter = null
	var mark: VoxelPart = null
	var best := INF
	for candidate: Array in near(a + UP * 0.21, float(cfg.crab_range_m)):
		var f: Fighter = candidate[0]
		if DuelDodge.passing(f) or (not f is Creature and friend(f)):
			continue
		var p: VoxelPart = candidate[2] if f is Creature else leg(f)
		if p == null or not sees(a, p.global_position):
			continue
		var score := a.distance_to(p.global_position)
		if Iron.armour(f) != null:
			score -= float(cfg.crab_range_m)
		if score < best:
			chosen = f
			mark = p
			best = score
	if mark == null:
		return
	var d := (mark.global_position - a).slide(UP)
	if not d.is_zero_approx():
		crab.dir = d.normalized()
	if d.length() <= float(cfg.crab_m) and age >= float(cfg.arm_s):
		_contact(chosen, mark, mark.global_position, (crab.dir + UP * 0.19).normalized(), float(cfg.bolt_k), crab.blunt)
		note("bit", foot)
		sparks(foot + UP * 0.5, UP - (crab.dir as Vector3), 18, 5.0)
		_drop_node(crab)
		crab.clear()
		return
	var thing := Roll.ahead(self, {"sawn": crab.sawn, "r": float(cfg.fin_m)}, foot + UP * 0.3, crab.dir, float(cfg.fin_m) + 0.1)
	if not thing.is_empty() and thing.collider is Breakable and not thing.collider.masonry and thing.collider.kind not in Roll.HARD and not crab.blunt:
		crab.sawn.append(thing.collider)
		Roll.through(self, thing.collider, thing.position, crab.dir, float(cfg.fin_m))
	var next := ground(foot + (crab.dir as Vector3) * minf(d.length(), float(cfg.crab_mps) * dt))
	if next.is_finite() and absf(next.y - foot.y) < float(cfg.shin_m) and sees(a, next + UP * float(cfg.shin_m)):
		crab.stride += foot.distance_to(next)
		crab.foot = next
		if (crab.trail as Vector3).distance_to(next) > 0.09:
			crab.trail = next
			groove(next, crab.dir)


func imbue() -> void:
	set_coat(_snag)
	cue("brand_rack", ev.tip)


func _snag(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or retired or not is_instance_valid(p):
		return
	coat = 0.0
	_reply = {"at": p.global_position, "slot": h.caster_id}
	note("shed", p)


func _counter() -> void:
	var a: Vector3 = _reply.at
	for f: Fighter in others():
		if not f is Creature and f.slot != _reply.slot:
			continue
		var p := brushes(f, a, float(cfg.grab_m)) if f is Creature else Lips.hand(f, a)
		if p != null and a.distance_to(p.global_position) <= float(cfg.grab_m) and sees(a, p.global_position):
			_contact(f, p, p.global_position, a.direction_to(p.global_position), float(cfg.bolt_k), false)
			break
	_reply.clear()


func _guide(dt: float) -> void:
	if rolls.is_empty():
		return
	if age >= _scan:
		_scan = age + float(cfg.scan_s)
		_metal = _plates()
	for d: Dictionary in rolls.duplicate():
		if not Roll.step(self, d, dt) or d.p.state == SolidPieces.GONE or d.has("gone"):
			_drop_node(d)
			rolls.erase(d)


func _contact(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, blunt: bool) -> void:
	if not is_instance_valid(f) or f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	if DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	gnaws = false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form not in ["burst", "beam"]:
		return
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	if warded(f, way, at, "metal"):
		return
	var plate := Joint.worn(f, at, float(cfg.plate_m) * f.S)
	if not plate.is_empty():
		p = plate.p
		at = Joint.point(plate)
	var grind := not plate.is_empty() and not blunt
	var heavy := blunt or grind
	var h := blow(f, p, at, way, budget * k * (float(cfg.blunt_k) if blunt else 1.0), "metal", "blunt" if heavy else "cut")
	if h == null:
		return
	h.can_sever = false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	SpellHits.set_cast(h, _cast)
	if heavy:
		eats(h, float(cfg.pit_m) * sqrt(k))
	else:
		var rank := clampi(spec.size_class + 1, 0, 2)
		h.set_meta(&"depth_k", float(cfg.depth[rank]))
		var edge := way.cross(UP).normalized()
		if edge.is_zero_approx():
			edge = Vector3.RIGHT
		SpellHits.set_edge(h, edge * by_size("edge_m") * 2.0)
		note("cut", p)
	if grind:
		h.set_meta(&"grinder", cast_id)
		h.set_meta(&"saw_point", p.to_local(at))
		note("plated", p)
		gnaws = true
		_bite = age + 0.25
	if first:
		var d := way.slide(UP).normalized()
		var push := float(cfg.recoil_mps) * sqrt(clampf(spec.power, 0.57, 1.05))
		pay_off(f, flat_aim() if d.is_zero_approx() else d, push, Art.flash(), "metal")
		if not f is Creature and String(p.part_name).begins_with("shin"):
			_trip(f, flat_aim() if d.is_zero_approx() else d)
		cue("brand_clang" if heavy else "impact_blades_body", at)
	splash(h.point, -way, 9, 2.47, 0.046, [Art.STEEL, Art.GOLD], 1.17)


## His feet are taken back from under him and he pitches forward over the disc, arms first. He keeps his footing: no control.
func _trip(f: Fighter, d: Vector3) -> void:
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed or part.freeze:
			continue
		var name_ := String(part.part_name)
		if name_.begins_with("shin"):
			part.apply_central_impulse(part.mass * (d * float(cfg.trip_mps[0]) + UP * 0.8))
		elif part == f.torso or part == f.head or name_.begins_with("forearm"):
			part.apply_central_impulse(part.mass * -d * float(cfg.trip_mps[1]))


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or int(h.get_meta(&"grinder", -1)) != cast_id or result.is_empty() or result.get("blocked", false) or result.get("clot", false):
		return
	_orders.append({"f": f, "p": p, "local": h.get_meta(&"saw_point")})


func split(at: Vector3, normal: Vector3, axis: Vector3, v: Vector3, count: int) -> void:
	for k: float in [-1.0, 1.0]:
		var body := RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = MASK
		body.mass = 0.042 * count
		var box := BoxShape3D.new()
		box.size = Vector3(0.142, 0.113, 0.052)
		var shape := CollisionShape3D.new()
		shape.shape = box
		body.add_child(shape)
		add_child(body)
		body.global_position = at + normal * 0.14 + axis * k * 0.085
		body.linear_velocity = v.limit_length(2.4) + axis * k * 1.17 + normal * 0.94 + UP * 0.76
		body.angular_velocity = axis * k * 7.34
		shards.append({"body": body, "until": age + float(cfg.throw_s)})
	cue("brand_clang", at)


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if not rolls.any(func(d): return d.p == p) or not p.in_flight():
		return
	p.state = SolidPieces.GONE
	splash(at, UP, 10, 2.36, 0.052, [Art.STEEL, Art.ICE], 1.24)
	note("intercept", at)


func iron_sites(list: Array, ignore: Fighter) -> void:
	for d: Dictionary in discs:
		if d.f != ignore and Joint.intact(d.tile):
			list.append({"at": d.at, "f": d.f})
	for b: Dictionary in rack + rolls.map(func(d): return {"at": d.p.pos}):
		list.append({"at": b.at, "caster": source})


func spark(at: Vector3, r: float) -> void:
	# A contact can be queued for the next physics step, before the disc seats.
	for o: Dictionary in _orders.duplicate():
		if is_instance_valid(o.p) and o.p.to_global(o.local).distance_to(at) <= r:
			_orders.erase(o)
			note("loose", o.p.to_global(o.local))
	for d: Dictionary in rolls:
		var p: SolidPieces.Piece = d.p
		if float(d.lie) < 0.0 and not p.has_meta(&"lightning_bent") and p.pos.distance_to(at) <= r + p.radius:
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
			d.way = p.vel.normalized()
			p.set_meta(&"lightning_bent", true)
			sparks(p.pos, UP, 12, 4.0)
			note("deflected", p.pos)
	for d: Dictionary in discs.duplicate():
		if (d.at as Vector3).distance_to(at) <= r:
			discs.erase(d)
			splash(d.at, d.face, 12, 3.3, 0.053, [Art.ICE, Art.STEEL], 1.4)
			note("knocked", d.at)
	for b: Dictionary in rack.duplicate():
		if (b.at as Vector3).distance_to(at) <= r:
			_drop_node(b)
			rack.erase(b)
			note("knocked", b.at)
	if not crab.is_empty() and near_flat(crab.foot, at, r):
		_drop_node(crab)
		crab.clear()
		note("knocked", at)
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.clear()
		note("knocked", at)


func felt(school: String, at: Vector3, r: float, _energy: float, _away: Vector3) -> void:
	if school != "earth":
		return
	for d: Dictionary in rolls:
		if (d.p.pos as Vector3).distance_to(at) <= r + float(d.r):
			d["blunt"] = true
			note("dull", d.p.pos)
	for d: Dictionary in discs:
		if (d.at as Vector3).distance_to(at) <= r:
			d.done = true
			note("dull", d.at)
	for b: Dictionary in rack:
		if (b.at as Vector3).distance_to(at) <= r:
			b.blunt = true
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.blunt = true
	if not crab.is_empty() and near_flat(crab.foot, at, r):
		crab.blunt = true


func work(dt: float) -> void:
	for e: Dictionary in shards.duplicate():
		if age >= float(e.until):
			if is_instance_valid(e.body):
				e.body.queue_free()
			shards.erase(e)
	if retired:
		return
	if not _reply.is_empty():
		_counter()
	if held >= 0.0:
		_stream(dt)
	if not rack.is_empty():
		_rack()
	if not crab.is_empty():
		_crawl(dt)
	var f := sprung(true)
	if f != null:
		var p := leg(f)
		var a: Vector3 = trap.at
		if p != null and sees(a + UP * 0.47, p.global_position):   # (it stands waist high: over a bell, a stool)
			_contact(f, p, p.global_position, (flat_aim() + UP * 0.31).normalized(), float(cfg.bolt_k), trap.blunt)
			var d := Roll.send(self, a + UP * 0.1, flat_aim(), float(cfg.bolt_k), float(cfg.rune_roll_m), float(cfg.disc_m), float(cfg.roll_mps))
			d.met[f.get_instance_id()] = true
			d["blunt"] = trap.blunt
			sparks(a, UP, 18, 5.0)
			cue("stone_burst", a)
			cue("release_blades", a)
		trap.clear()
	_guide(dt)
	for o: Dictionary in _orders:
		Teeth.seat(self, o)
	_orders.clear()
	for d: Dictionary in discs.duplicate():
		if not Teeth.step(self, d, dt):
			discs.erase(d)
			note("loose", d.at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for b: Dictionary in rack:
		if near_flat(b.foot, at, float(cfg.wall_reach_m)):
			return b.foot
	for d: Dictionary in rolls:
		if float(d.lie) < 0.0 and near_flat(d.p.pos + (d.way as Vector3) * 1.6, at, 1.5):
			return d.p.pos
	if not crab.is_empty() and near_flat(crab.foot, at, float(cfg.crab_m) + float(cfg.travel_m)):
		return crab.foot
	return Vector3.INF


func retire() -> void:
	super()
	held = -1.0
	coat = 0.0
	for d: Dictionary in rolls + rack + [arm, crab]:
		_drop_node(d)
	rolls.clear()
	arm.clear()
	_orders.clear()
	_reply.clear()
	crab.clear()
	rack.clear()
	discs.clear()
	rail.clear()


func paint(out: Array) -> void:
	for d: Dictionary in rolls:
		Roll.look(self, d)
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
