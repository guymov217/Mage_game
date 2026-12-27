extends "res://scripts/duel/pairs/pair_forms.gd"
## Shadow then Air. A cold snap puts out the real fires it can reach.
## Its pocket of darkness stays where it struck. Anyone who stands there,
## even a rival, can draw unseen by a distant observer until it relights.
const Art := preload("res://scripts/duel/pairs/snuffer_art.gd")
const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
var look := {"bright": false, "haze": false}
var pockets := []
var jet := {}
var _fixtures := []
var _claimed := {}
var _pulse := 0.0
var _scan := 0.0
var _shed := Vector3.INF
var _pending := false
var _radius := 0.0


func start() -> void:
	lasting = true
	_radius = Tuning.f("combo.snuff.radius_m")
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.COAL, "sparks": [], "light": Color.BLACK, "n": 12}


func bolt() -> void:
	var p := throw_body("shadow", budget, _land, Art.wisp.bind(look), ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		Wisp.launch(self, p)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		if not _hit(hit.fighter, hit.part, hit.at, hit.dir):
			return
	_open(hit.at + hit.normal * 0.11, _radius, float(cfg.life_s))


func burst() -> void:
	_pending = true


func nova() -> void:
	_pending = true


func raise() -> void:
	_pending = true


func wall() -> void:
	_pending = true


func _unfold() -> void:
	_pending = false
	var time := float(cfg.life_s)
	match spec.form:
		"burst":
			var from := ev.tip
			var to := from + flat_aim() * float(cfg.burst_ahead_m)
			var found := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, MASK))
			if not found.is_empty():
				to = found.position + found.normal * 0.1
			_open(to, float(cfg.burst_m), time)
		"nova":
			_open(feet_point() + UP * 1.04, float(cfg.nova_m), time)
		"wall":
			var here := ev.tip
			for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
				var at := foot + UP * 1.02
				if sees(here, at):
					_open(at, float(cfg.wall_m), time)
			_lighting()
		"raise":
			var pos := spot_ahead()
			if pos.is_finite() and sees(ev.tip, pos + UP * 1.14):
				_open(pos + UP * 1.14, float(cfg.raise_m), time)


func beam() -> void:
	super()
	cue("snow_wind", ev.tip)


func _line(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _pulse or jet.hit.is_empty():
		return
	_pulse = age + float(cfg.beam_tick_s)
	if jet.hit.get("fighter") != null:
		if not _hit(jet.hit.fighter, jet.hit.part, jet.to, jet.dir):
			return
	var at: Vector3 = jet.to - jet.dir * 0.11
	# Sweeping the ray stamps a short trail. A stationary ray holds one
	# patch open without reapplying a hit, a sound or an area every tick.
	for e: Dictionary in pockets:
		if at.distance_to(e.at) < float(cfg.beam_radius_m) * 0.54:
			e.end = age + float(cfg.beam_s)
			return
	if pockets.size() >= int(cfg.beam_n):
		pockets.pop_front()
	_open(at, float(cfg.beam_radius_m), float(cfg.beam_s))


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.23):
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed_coat)
	cue("mud_out", ev.tip)


func _shed_coat(_h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	_shed = p.global_position
	note("shed")


func _hit(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3) -> bool:
	if not home.can_hit(f) or not is_instance_valid(part) or part.missing or part.severed \
			or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return false
	if struck.has(f.get_instance_id()):
		return true
	var way := dir.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	if warded(f, way, at, "shadow"):
		return false
	if spec.form == "raise":
		way = (way + UP * float(cfg.up_k)).normalized()
	var h := blow(f, part, at, way, budget * float(cfg.hit_k), "shadow")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power), 0.72, 1.06))
	var force := Knockback.blast_P(budget * Tuning.f("combo.payload_share"), Knockback.school_k("air"), 0.0, _radius)
	var speed := maxf(Tuning.f("shadow.impact_floor"), force / maxf(1.0, Knockback.body_mass(f)))
	speed = minf(speed, float(cfg.push_mps))
	pay_off(f, way, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.ash(), "air")
	_quench(f)
	return true

# Air cannot wash off acid or add moisture. Preserve other spots and their
# ongoing chemical damage. Use the normal cloth operation for burning robes.
func _quench(f: Fighter) -> void:
	var cloth := not f is Creature and ClothLayer.on()
	if not Fire.is_burning(f) and not (cloth and ClothLayer.burning(f)):
		return
	if cloth:
		var hat := ClothLayer.hat_surface(f, false)
		if hat != null and hat.live() and not hat.hat.flown and not hat.fronts.is_empty():
			ClothLayer.current._op(f, hat, "out", {})
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		if cloth:
			ClothLayer.douse(p)
		var before := p.spots.size()
		for i in range(before - 1, -1, -1):
			if p.spots[i].kind == "fire":
				p.spots.remove_at(i)
		if p.spots.size() < before:
			p.set_flames(false)
			if is_instance_valid(p.flames):
				p.flames.visible = false
			if p.spots.is_empty():
				Fire.cool(p)
	note("quenched", f)
	cue("steam_hiss", f.torso.global_position)


func _scatter(at: Vector3, radius: float) -> void:
	# The contact wakes the existing Air counters on steam and smoke.
	home.touch("air", "gust", at, 0.0, ev.tip, self)
	var matter := Matter.current
	if not is_instance_valid(matter):
		return
	for fire: Dictionary in matter.surface.fires.values():
		if not is_instance_valid(fire.body) or fire.body.broken or at.distance_to(fire.at) > radius:
			continue
		# A surface flame is on the collider. Test up to its near side.
		var lip: Vector3 = fire.at + (fire.at as Vector3).direction_to(at) * 0.13
		if sees(at, lip):
			matter.surface.contact(matter, fire.body, fire.at, -1.0, 0.0)
			note("timber", fire.at)
	for cloud: Dictionary in matter.clouds:
		if at.distance_to(cloud.centre) <= radius and sees(at, cloud.centre):
			cloud.life = minf(float(cloud.life), float(cloud.t) + float(cfg.scatter_s))
			note("scattered")


func _open(at: Vector3, radius: float, time: float) -> void:
	if not at.is_finite() or retired:
		return
	var e := {"at": at, "r": radius, "born": age, "end": age + time, "serial": pockets.size()}
	pockets.append(e)
	_cross(e)
	if is_instance_valid(source) and source.alive and is_instance_valid(source.torso) \
			and source.torso.global_position.distance_to(at) <= radius and sees(at, source.torso.global_position):
		_quench(source)
	_scatter(at, radius)
	if not told.has("snuff"):
		_fixtures = Lamps.fixtures(court)
		note("snuff", at)
		cue("bubble_pop", at)
		cue("snow_wind", at)
	splash(at, UP, 5 if spec.form == "wall" else 13, 2.13, 0.064, Art.COAL)
	if spec.form != "wall":
		_lighting()


func _cross(e: Dictionary) -> void:
	# The lamps go out as the bells appear. A runner can still
	# step clear of the descending hoods before the cold front hits.
	if spec.form == "wall" and age < float(cfg.arm_s):
		return
	for entry: Array in near(e.at, float(e.r)):
		var f: Fighter = entry[0]
		if struck.has(f.get_instance_id()):
			continue
		var part: VoxelPart = entry[2]
		var dir: Vector3 = (e.at as Vector3).direction_to(part.global_position)
		if spec.form in ["burst", "beam", "wall", "bolt"]:
			dir = flat_aim()
		_hit(f, part, part.global_position, dir)


func _inside(at: Vector3) -> bool:
	for e: Dictionary in pockets:
		if at.distance_squared_to(e.at) <= float(e.r) * float(e.r) and sees(e.at, at):
			return true
	return false


func _lighting() -> void:
	for lamp in _fixtures:
		if not is_instance_valid(lamp) or not lamp.is_inside_tree():
			continue
		var id := int(lamp.get_instance_id())
		if _inside(lamp.global_position):
			if not _claimed.has(id) and Lamps.claim(lamp, get_instance_id(), court):
				_claimed[id] = lamp
				note("lamp", lamp.global_position)
				splash(lamp.global_position, flat_aim(), 9, 1.44, 0.078, Art.COAL)
		elif _claimed.erase(id):
			Lamps.release(lamp, get_instance_id())


func _relight(at: Vector3, r: float) -> void:
	var lifted := false
	for e: Dictionary in pockets.duplicate():
		if at.distance_to(e.at) <= float(e.r) + r and sees(e.at, at):
			pockets.erase(e)
			lifted = true
	if lifted:
		_lighting()
		cue("orb_seat", at)
		note("relit", at)


func flame(at: Vector3, r: float) -> void:
	_relight(at, r)


func shatter(_at: Vector3, _r: float) -> void:
	pass


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school == "light":
		Wisp.bend(self, look, at, r, from)
		_relight(at, r)


func obscures(a: Vector3, b: Vector3) -> bool:
	# Sight is directional. A moving cloud would block the whole segment.
	# This leaves the attacker's view and near-field duels readable.
	return not retired and a.distance_to(b) > float(cfg.veil_m) and _inside(b) and not _inside(a)


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	if not is_instance_valid(viewer) or not is_instance_valid(author) or viewer == author:
		return false
	if not is_instance_valid(viewer.f) or not is_instance_valid(author.f) \
			or not is_instance_valid(viewer.f.torso) or not is_instance_valid(author.f.torso):
		return false
	return obscures(viewer.f.torso.global_position, author.f.torso.global_position)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if spec.form in ["wall", "raise"]:
		for e: Dictionary in pockets:
			if near_flat(e.at, at, float(e.r)):
				return e.at
	return Vector3.INF

func work(dt: float) -> void:
	if retired:
		return
	Wisp.travel(self, look)
	if _pending:
		_unfold()
	if held >= 0.0:
		_line(dt)
	if not trap.is_empty() and sprung(true) != null:
		var at: Vector3 = trap.at + UP * 0.77
		trap.clear()
		_open(at, _radius, float(cfg.life_s))
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		coat = 0.0
		_shed = source.torso.global_position
		note("shed")
	if _shed.is_finite():
		_open(_shed, float(cfg.coat_m), float(cfg.coat_s))
		_shed = Vector3.INF
	if age < _scan:
		return
	_scan = age + float(cfg.scan_s)
	if coat > 0.0:
		_quench(source)
	for e: Dictionary in pockets.duplicate():
		if age >= float(e.end):
			pockets.erase(e)
		elif spec.form in ["wall", "raise"]:
			_cross(e)
	if not _claimed.is_empty() or not pockets.is_empty():
		_lighting()


func busy() -> bool:
	return _pending or _shed.is_finite() or not pockets.is_empty()


func _restore() -> void:
	for lamp in _claimed.values():
		if is_instance_valid(lamp):
			Lamps.release(lamp, get_instance_id())
	_claimed.clear()
	_fixtures.clear()


func retire() -> void:
	super()
	_restore()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	_pending = false
	_shed = Vector3.INF
	pockets.clear()
	trap.clear()
	jet.clear()
	held = -1.0
	coat = 0.0


func _exit_tree() -> void:
	_restore()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
