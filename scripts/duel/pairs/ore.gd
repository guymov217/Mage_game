extends "res://scripts/duel/pairs/pair_forms.gd"
## Metal -> Earth. Split the granite shell, then follow the iron that was
## inside. Weight belongs to the actual struck limb. A fall belongs only
## to the first whole shell that reaches a standing chest.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Art := preload("res://scripts/duel/pairs/ore_art.gd")
const LOAD := &"ore_burden"
var cores: Array = []
var rack: Array = []
var fist := {}
var cracks: Array = []
var rail := {}
var _answer := {}
var _air := {}
var _chips := 0
var _next := 0.0
var _bare_ray_until := -1.0


func release_look() -> Dictionary:
	return {"chunks": Art.STONE, "sparks": [Art.GLEAM, Art.CORE], "light": Art.GLEAM, "n": 19}


func bolt() -> void:
	_send(ev.tip, ev.aim_dir, float(cfg.bolus_k), INF)
	cue("brand_out", ev.tip)


func burst() -> void:
	for i: int in [0, -1, 1]:
		_send(ev.tip, ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.fan_deg))), float(cfg.fan_k), float(cfg.fan_m))
	cue("stone_burst", ev.tip)


func _send(from: Vector3, way: Vector3, share_: float, reach: float) -> void:
	var casing := {"whole": true, "k": share_, "far": reach, "start": from}
	var p := throw_body("metal", budget * share_, _arrive.bind(casing), Art.flight.bind(casing), from, way, float(cfg.strike_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.g = 0.0
	_air[p.id] = casing


func _arrive(p: SolidPieces.Piece, hit: Dictionary, casing: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	_air.erase(p.id)
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null:
		_contact(f, hit.part, hit.at, hit.dir, float(casing.k), casing.whole)
	elif casing.whole:
		var n: Vector3 = hit.get("normal", -hit.dir)
		_crumble(hit.at, n)
		note("cover", hit.at)


func _guide(dt: float) -> void:
	if _air.is_empty():
		return
	var sites := Iron.targets(self)
	for p: SolidPieces.Piece in thrown:
		if not _air.has(p.id):
			continue
		if not p.in_flight():
			_air.erase(p.id)
			continue
		var casing: Dictionary = _air[p.id]
		if p.pos.distance_to(casing.start) > float(casing.far):
			_air.erase(p.id)
			p.state = SolidPieces.GONE
			splash(p.pos, UP, 6, 0.75, 0.074, Art.STONE)
		elif not _practice_catch(p) and Iron.steer(self, p, sites, dt, float(cfg.turn_deg_s)) and not told.has("bent"):
			note("bent", p.pos)


## Iron Slip and the school lab use the same interception. No second
## attack, even when the shot was armed before the magnet went up.
func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if p not in thrown or not p.in_flight() or not _air.has(p.id):
		return
	var casing: Dictionary = _air[p.id]
	_air.erase(p.id)
	p.state = SolidPieces.GONE
	if casing.whole:
		_crumble(at, UP)
	cue("brand_clang", at)
	note("intercept", at)


func _practice_catch(p: SolidPieces.Piece) -> bool:
	var lab: Node = home.lab()
	if not is_instance_valid(lab) or not is_instance_valid(lab.forces):
		return false
	for field: Dictionary in lab.forces.fields:
		if field.id != "metal" or field.owner == source or not is_instance_valid(field.target):
			continue
		var t := float(duel.clock) - float(field.begin)
		if t < 0.12 or t > 1.14 or field.props.size() + int(field.get("caught_iron", 0)) >= int(lab.cfg.max_props):
			continue
		var centre: Vector3 = field.target.torso.global_position if field.follow else field.at
		if field.follow and (centre.distance_to(field.at) > float(lab.cfg.radius_m) or not sees(centre, field.at)):
			continue
		if p.pos.distance_to(centre) < float(lab.cfg.radius_m) and sees(centre, p.pos):
			field.caught_iron = int(field.get("caught_iron", 0)) + 1
			caught_magnet(p, centre)
			return true
	return false


func iron_sites(list: Array, ignore: Fighter) -> void:
	for item: Dictionary in cores:
		if item.f != ignore and _held(item):
			list.append({"at": _point(item), "f": item.f})
	for e: Dictionary in rack:
		list.append({"at": e.at})


func beam() -> void:
	super()
	cue("brand_rack", ev.tip)


func _stream(dt: float) -> void:
	rail = stream(dt)
	if rail.is_empty() or age < _next:
		return
	_next = age + float(cfg.beat_s)
	var hit: Dictionary = rail.hit
	if hit.get("fighter") != null:
		_contact(hit.fighter, hit.part, rail.to, rail.dir, float(cfg.beam_k), _bare_ray_until < age)
	elif not hit.is_empty():
		splash(rail.to, -rail.dir, 6, 1.5, 0.061, Art.STONE)


func wall() -> void:
	lasting = true
	var n := 0
	for base: Vector3 in row(int(cfg.wall_n), float(cfg.wall_m)):
		if sees(base + UP * 0.15, base + UP * 2.2):
			rack.append({"foot": base, "at": base + UP * 0.86, "phase": n * 0.87, "whole": true})
		n += 1
	if not rack.is_empty():
		cue("brand_rack", rack[0].at)


func _swing() -> void:
	for e: Dictionary in rack.duplicate():
		if age > float(cfg.wall_s):
			rack.erase(e)
			continue
		var a := 0.67 * sin(age * 4.81 + float(e.phase))
		var angle := flat_aim() * sin(a) - UP * cos(a)
		var axle: Vector3 = e.foot + UP * 2.18
		e.at = axle + angle * float(cfg.swing_m)
		if age < float(cfg.arm_s) or not sees(axle, e.at):
			continue
		for who: Array in near(e.at, 0.89):
			var f: Fighter = who[0]
			if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
				continue
			var p: VoxelPart = who[2]
			var way := flat_aim() * signf(cos(age * 4.81 + float(e.phase)))
			_contact(f, p, p.global_position, way, float(cfg.bolus_k), e.whole)
			rack.erase(e)
			note("swung", e.at)
			break


func nova() -> void:
	# Fire real, independently steerable cores. At each occupied radius
	# one spoke follows the visible part's elevation at release. No lock
	# on bare bodies in flight. Cover, dashes and movement still matter.
	var centre := feet_point() + UP * 0.88
	var reach := float(cfg.ring_m)
	var n := int(cfg.ring_n)
	var ways := {}
	for who: Array in near(centre, reach):
		var p: VoxelPart = who[2]
		var f: Fighter = who[0]
		var mark := p.global_position if f is Creature else f.torso.global_position
		var dir := centre.direction_to(mark)
		var index := posmod(roundi(flat_aim().signed_angle_to(dir.slide(UP).normalized(), UP) * n / TAU), n)
		if not ways.has(index):
			ways[index] = dir
	for i in n:
		var way: Vector3 = ways.get(i, flat_aim().rotated(UP, TAU * i / n))
		_send(centre, way, float(cfg.ring_k), reach)
	cue("ground_crack", centre)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		lasting = true
		fist = {"at": foot, "whole": true, "fired": false}
		cue("rock_roll", foot)


func _rise() -> void:
	if age < float(cfg.raise_s):
		return
	if fist.fired:
		if age > float(cfg.raise_s) + float(cfg.crack_s) * 1.7:
			fist.clear()
		return
	fist.fired = true
	var spot: Vector3 = fist.at
	home.scar.mark(spot, 0.94, "soil")
	cue("ground_crack", spot)
	for who: Array in near(spot + UP * 0.78, float(cfg.raise_m)):
		var f: Fighter = who[0]
		var p: VoxelPart = who[2]
		var out := (p.global_position - spot).slide(UP).normalized()
		var way := ((flat_aim() if out.is_zero_approx() else out) + UP * 0.64).normalized()
		_contact(f, p, p.global_position, way, float(cfg.bolus_k), fist.whole)
	note("fist", spot)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		trap["whole"] = true
		cue("rune_carve", foot)


func _snap() -> void:
	var f := sprung(true)
	if f == null:
		return
	var p := leg(f)
	var lip: Vector3 = trap.at + UP * 0.12
	if p != null and sees(lip, p.global_position):
		var way := (flat_aim() + UP * 0.49).normalized()
		_contact(f, p, p.global_position, way, float(cfg.bolus_k), trap.whole)
		note("shin", p)
	trap.clear()


func imbue() -> void:
	set_coat(_shed)
	cue("brand_clang", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_answer = {"id": h.caster_id, "part": p}
	note("shed", p)


func _return_blow() -> void:
	var reply := _answer
	_answer = {}
	if not home.can_hit(source):
		return
	var from := source.torso.global_position
	var hand := casting_arm()
	if hand != null:
		from = hand.global_position
	for who: Array in near(from, float(cfg.coat_m)):
		var f: Fighter = who[0]
		if f.slot != int(reply.id) and not f is Creature:
			continue
		var p: VoxelPart = who[2]
		_send(from, from.direction_to(p.global_position), float(cfg.bolus_k), float(cfg.coat_m))
		break


func _contact(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, whole: bool) -> void:
	if f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	if DuelDodge.passing(f) and spec.form in ["bolt", "beam", "imbue"]:
		return
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	var first := not struck.has(f.get_instance_id())
	if (not first and spec.form not in ["beam","burst"]) or warded(f, way, at, "metal"):
		return
	var fill := 1.0 if whole else float(cfg.core_k)
	var h := blow(f, p, at, way, budget * k * fill, "metal")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(fill) * (1.0 if first else 0.53))
	if whole and first:
		_crumble(h.point, -way)
	if not first:
		return
	var away := way.slide(UP).normalized()
	var dv := float(cfg.push_mps) * clampf(sqrt(spec.power), 0.84, 1.0) * fill / maxf(Tuning.f("knockback.gain_hit"), 0.1)
	pay_off(f, flat_aim() if away.is_zero_approx() else away, dv, Art.dust(), "metal")
	note("intact" if whole else "naked", p)
	cue("brand_clang", h.point)
	# Wait two physics steps. First let HitQueue (or the story director)
	# punch the crater, then seat the core on a surviving cell at its lip.
	cores.append({"f": f, "p": p, "local": p.to_local(h.point), "normal": p.global_basis.inverse() * -way,
		"born": age, "whole": whole, "steps": 0, "kg": 0.0, "at": h.point, "seated": false})


func _point(item: Dictionary) -> Vector3:
	if not item.seated:
		return item.p.to_global(item.local)
	var on: Lodged = item.on
	return on.at() + on.out() * 0.05


func _held(item: Dictionary) -> bool:
	if not home.can_hit(item.f) or not is_instance_valid(item.p) or item.p.missing or item.p.severed:
		return false
	return not item.seated or item.on.holds()


func _seat(item: Dictionary) -> void:
	var f: Fighter = item.f
	var p: VoxelPart = item.p
	var on := Lodged.new(f, p, _point(item), p.global_basis * (item.normal as Vector3))
	if not on.holds() or not is_instance_valid(on.part) or on.part.has_meta(LOAD) or Knockback.guarded(f) or f.state != "stand":
		_drop(item, "glanced")
		return
	var seconds := Tuning.f("metal.lodge_s") * float(home.room.dazes(f))
	if seconds <= 0.0 or not RuneTrap.claim_control(f, seconds):
		_drop(item, "resisted")
		return
	var kg := Tuning.f("metal.lodge_mass") * (float(cfg.core_mult) if item.whole else 1.0)
	kg *= float(home.room.yields(f))
	kg = minf(kg, on.part.mass * float(cfg.max_kg_k))
	if kg <= 0.0:
		_drop(item, "resisted")
		return
	item.on = on
	item.seated = true
	item.until_s = age + seconds
	item.kg = kg
	item.p = on.part
	item.leg = on.part.part_name.begins_with("shin") or on.part.part_name.begins_with("thigh")
	on.part.set_meta(LOAD, get_instance_id())
	on.part.mass += kg
	note("lodged", on.part)
	if f is Creature:
		note("hide", on.part)
	elif on.part == f.torso and item.whole and not f.in_air():
		# Only this brief pause, including the surcharge, never a timer
		# extension on a fallen or rising wizard. The ordinary rise plays.
		var duration := float(cfg.down_s) + minf(float(cfg.heavy_cap_s), kg * float(cfg.sec_per_kg))
		f.fall(duration)
		if f.state == "down":
			note("bowled", duration)
	elif item.leg:
		note("drag", on.part)


func _drop(item: Dictionary, why: String) -> void:
	cores.erase(item)
	var p: VoxelPart = item.p if is_instance_valid(item.p) else null
	if p != null and item.seated and p.get_meta(LOAD, -1) == get_instance_id():
		p.mass = maxf(0.05, p.mass - float(item.kg))
		p.remove_meta(LOAD)
	if why != "":
		note(why, item.at)
		if item.seated:
			splash(item.at, UP, 6, 1.68, 0.058, [Art.CORE, Art.STEEL], 0.22, 0.75)


func _burden(dt: float) -> void:
	for item: Dictionary in cores.duplicate():
		if not _held(item):
			_drop(item, "lost")
			continue
		if not item.seated:
			item.steps += 1
			if int(item.steps) >= 2:
				_seat(item)
			continue
		item.at = _point(item)
		if age >= float(item.until_s):
			_drop(item, "released")
			continue
		var f: Fighter = item.f
		if item.leg and f.state == "stand":
			var k := float(cfg.leg_mult)
			if f.slow_timer <= dt or f.slow_factor >= k:
				f.slow(dt * 2.0, k)


## Physical fragments are ammo for Snatch and Ricochet Volley. They
## belong to the room's capped Debris pool, not this short-lived cast.
func _crumble(at: Vector3, normal: Vector3) -> void:
	cracks.append({"at": at, "n": normal, "born": age})
	cue("stone_burst", at)
	splash(at, normal, 14, 3.35, 0.071, Art.STONE)
	for i in int(cfg.shell_pieces):
		if _chips >= int(cfg.chip_cap) or not Debris.room():
			break
		var out := (normal * 0.49 + UP * 0.85 + flat_aim().rotated(UP, i * TAU / int(cfg.shell_pieces) + 0.31)).normalized()
		var start_at := at + normal * 0.14 + out * 0.124
		if not sees(at + normal * 0.04, start_at):
			continue
		var p := Breakable.Piece.new()
		p.mass = float(cfg.chip_kg)
		p.collision_layer = Breakable.LAYER_RUBBLE
		p.collision_mask = VoxelPart.LAYER_WORLD
		p.linear_damp = 0.55
		p.angular_damp = 2.8
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.157, 0.127, 0.138)
		shape.shape = box
		p.add_child(shape)
		if DisplayServer.get_name() != "headless":
			Art.fragment(p, box.size, i)
		p.set_meta(&"kind", "stone")
		p.set_meta(&"litres", 1.2)
		p.set_meta(&"ore_cast", get_instance_id())
		court.add_child(p)
		p.global_position = start_at
		p.linear_velocity = out * 2.46
		p.angular_velocity = out.cross(UP) * 5.18
		p.add_to_group(&"ammo")
		Debris.count(p)
		_chips += 1
	note("gravel", _chips)


## A draft tears off the outer layer. It does not move the surviving
## core off the original shot line or turn it into an extra attack.
func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or not _air.has(p.id) or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		var casing: Dictionary = _air[p.id]
		if casing.whole:
			casing.whole = false
			p.mass_kg *= float(cfg.core_k)
			_crumble(p.pos, -p.vel.normalized())
			note("peeled", p.pos)
	for e: Dictionary in rack + [fist, trap]:
		if not e.is_empty() and e.get("whole", false) and at.distance_to(e.at) <= r and sees(at, e.at):
			e.whole = false
			splash(e.at, UP, 8, 1.7, 0.075, Art.STONE)
			note("peeled", e.at)
	if not rail.is_empty() and Geometry3D.get_closest_point_to_segment(at, rail.from, rail.to).distance_to(at) <= r:
		_bare_ray_until = age + float(cfg.beat_s)


func spark(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.get_meta(&"lightning_bent", false) or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		var angle := float(cfg.disrupt_rad)
		p.vel = p.vel.rotated(UP, angle if p.vel.cross(at - p.pos).y >= 0.0 else -angle)
		p.set_meta(&"lightning_bent", true)
		note("deflected", p.pos)
	for item: Dictionary in cores.duplicate():
		if _held(item) and at.distance_to(_point(item)) <= r and sees(at, _point(item)):
			_drop(item, "ejected")
			cue("prism_split", at)
	for e: Dictionary in rack.duplicate():
		if at.distance_to(e.at) <= r and sees(at, e.at):
			rack.erase(e)
			note("discharged", e.at)
	if not trap.is_empty() and at.distance_to(trap.at) <= r and sees(at, trap.at + UP * 0.09):
		note("discharged", trap.at)
		trap.clear()


func work(dt: float) -> void:
	cracks = cracks.filter(func(e): return age - float(e.born) < float(cfg.crack_s))
	if retired:
		return
	if not _answer.is_empty():
		_return_blow()
	_guide(dt)
	_burden(dt)
	_stream(dt)
	if not rack.is_empty():
		_swing()
	if not fist.is_empty():
		_rise()
	if not trap.is_empty():
		_snap()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for e: Dictionary in rack:
		if near_flat(e.at, at, 0.92):
			return e.at
	if not fist.is_empty() and not fist.fired and near_flat(fist.at, at, float(cfg.raise_m)):
		return fist.at
	return Vector3.INF


func busy() -> bool:
	return not cores.is_empty() or not rack.is_empty() or not fist.is_empty() or not cracks.is_empty() or not _answer.is_empty()


func retire() -> void:
	super()
	for item: Dictionary in cores.duplicate():
		_drop(item, "")
	rack.clear()
	fist.clear()
	rail.clear()
	_answer.clear()
	coat = 0.0
	held = -1.0


func _exit_tree() -> void:
	for item: Dictionary in cores.duplicate():
		_drop(item, "")
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
