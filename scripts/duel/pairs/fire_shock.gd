extends "res://scripts/duel/pairs/pair_forms.gd"
## An orange discharge seeks a hot gas column before looking for cold metal
## or water. The flame at the impact and its one outgoing arc are separate.
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Art := preload("res://scripts/duel/pairs/fire_shock_art.gd")
var sparks := []
var lamps := []
var wave := []
var ray := {}
var _hot := {}
var _zapped := {}
var _props := {}
var _next := 0.0
var _earthed := []


func release_look() -> Dictionary:
	return {"shape": "block", "chunks": [Art.RED, Art.ORANGE], "sparks": [Art.YELLOW, Art.SUN], "light": Art.ORANGE, "n": 19}


func busy() -> bool:
	return not sparks.is_empty() or not lamps.is_empty() or not wave.is_empty()


func bolt() -> void:
	var p := throw_body("fire", budget, _land, Art.ball, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("fire_wave", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f := hit.get("fighter") as Fighter
	var prop := SolidPieces.breakable_of(hit.collider)
	if f != null:
		if not _burn(f, hit.part, hit.at, hit.dir, 1.0):
			return
	elif prop != null:
		_light_prop(prop, hit.at)
	var at: Vector3 = hit.at + hit.normal * 0.054
	splash(at, hit.normal, 17, 4.4, 0.083, [Art.RED, Art.YELLOW, Art.ORANGE], 0.86)
	_jump(at, {"f": f, "collider": hit.collider, "prop": prop})


func burst() -> void:
	wave = [ev.tip, flat_aim(), float(cfg.burst_m), deg_to_rad(float(cfg.fan_deg))]
	cue("fire_wave", ev.tip)


func nova() -> void:
	wave = [feet_point() + UP * 0.65, flat_aim(), float(cfg.nova_m), PI]
	cue("wildfire_blast", feet_point())


func wall() -> void:
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		lamps.append(at)
	lasting = not lamps.is_empty()
	if lasting:
		cue("fuse_light", lamps[lamps.size() / 2])


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		lamps.append(foot)
		lasting = true
		cue("fire_in", foot)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func imbue() -> void:
	set_coat(_grasp)
	cue("fuse_light", source.torso.global_position)


func _grasp(h: HitEvent, hand: VoxelPart) -> void:
	coat = 0.0
	note("shed")
	var start := hand.global_position
	_flash(start, source.torso.global_position + UP * 0.46)
	for item: Array in near(start, float(cfg.grab_m)):
		var f: Fighter = item[0]
		if not f is Creature and f.slot != h.caster_id:
			continue
		var p := brushes(f, start, float(cfg.grab_m))
		if p != null and _burn(f, p, p.global_position, start.direction_to(p.global_position), 0.75):
			# Resolve after HitQueue has had a chance to ignite the sleeve.
			_grabber = {"f": f, "p": p, "from": start, "due": age + 0.08}
		return


var _grabber := {}


func _dry(f: Fighter) -> void:
	if not Arc.wet(self, f):
		return
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.severed and not limb.missing and is_instance_valid(Matter.current):
			Matter.current.add_part(limb, "wet", -1.0)
	if not f is Creature and ClothLayer.on():
		for surf: ClothSurface in ClothLayer.surfaces_of(f):
			if surf.live():
				ClothLayer.current._op(f, surf, "soak", {"c": Vector3.ZERO, "r": 2.0, "k": -1.0})
		ClothLayer.current._soak.erase(f.get_instance_id())
	note("dried", f)
	cue("steam_hiss", f.torso.global_position)


func _burn(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float) -> bool:
	if not home.can_hit(f) or not is_instance_valid(part) or part.severed or part.missing or DuelDodge.passing(f):
		return false
	if way.is_zero_approx():
		way = flat_aim()
	var id := f.get_instance_id()
	if warded(f, way, at, "fire") or (_hot.has(id) and spec.form != "beam"):
		return false
	var first := not _hot.has(id)
	if int(_hot.get(id, 0)) >= int(cfg.burn_cap):
		return false
	if first:
		_dry(f)
	var kJ := float(cfg.beam_k) if spec.form == "beam" else float(cfg.entry_k)
	var h := blow(f, part, at, way, budget * kJ * k, "fire", "burn", float(cfg.heat) * k * (1.0 if first else 0.15))
	if h == null:
		return false
	_hot[id] = int(_hot.get(id, 0)) + 1
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	if first:
		eats(h, float(cfg.pit_m))
		var away := way.slide(UP).normalized()
		pay_off(f, (away if not away.is_zero_approx() else flat_aim()) + UP * 0.13, float(cfg.recoil_mps), {"kind":"smoulder", "burn_s":0.6, "linger_s":0.8}, "fire")
		note("entry", f)
		cue("fire_in", at)
	return true


func _light_prop(p: Breakable, at: Vector3) -> void:
	if is_instance_valid(p) and not p.broken and is_instance_valid(Matter.current):
		Matter.current.contact_prop(p, at, "fire", null, float(cfg.heat))


## Real fires only. Roll, a wet sleeve or a doused prop disappears on the next query.
func flames() -> Array:
	var out := []
	for f: Fighter in others():
		if not DuelDodge.passing(f) and ClothLayer.on_fire(f):
			out.append({"f": f, "at": f.torso.global_position, "kind": "flame"})
	if is_instance_valid(Matter.current):
		for fire: Dictionary in Matter.current.surface.fires.values():
			if is_instance_valid(fire.body) and not fire.body.broken:
				out.append({"at": fire.at, "kind": "flame", "prop": fire.body})
	if is_instance_valid(SpellPhysics.current):
		for m: Dictionary in SpellPhysics.current.media:
			if m.school == "fire" and float(m.until) > SpellPhysics.current.clock:
				out.append({"at": m.centre, "kind": "flame"})
	for c: Node in home._alive():
		if c != self and not c.retired and c.has_method(&"live_wicks"):
			for at: Vector3 in c.live_wicks():
				out.append({"at": at, "kind": "flame"})
	return out


func live_wicks() -> Array:
	var out := []
	for foot: Vector3 in lamps:
		out.append(foot + UP * 0.86)
	return out


func _elsewhere(points: Array, prior: Dictionary) -> Array:
	return points.filter(func(v):
		return (v.get("f") == null or v.f != prior.get("f")) and (v.get("prop") == null or v.prop != prior.get("prop")))


func _jump(at: Vector3, prior: Dictionary) -> void:
	var reach := Tuning.f("lightning.chain_range_m")
	var best := Arc.nearest(self, _elsewhere(flames(), prior), at, reach, Vector3.ZERO, prior)
	if best.is_empty():
		best = Arc.nearest(self, _elsewhere(Arc.conductors(self, at), prior), at, reach, Vector3.ZERO, prior)
	if not best.is_empty():
		_link(at, best, prior, 1.0)


func _flash(a: Vector3, b: Vector3, ground_ := false) -> void:
	sparks.append({"a": a, "b": b, "born": age, "grounded": ground_})
	cue("impact_earth" if ground_ else "fuse_spit", b)


## A single real segment. A metal intercept or a grounded arc cannot also
## strike the destination behind it. The arc never ignites its fallback.
func _link(at: Vector3, end: Dictionary, prior := {}, k := 1.0) -> void:
	for ground_: Vector3 in _earthed:
		var close := Geometry3D.get_closest_point_to_segment(ground_, at, end.at)
		if ground_.distance_to(close) < float(cfg.gate_m):
			_flash(at, ground_, true)
			note("grounded", ground_)
			return
	var hit := Arc.segment(self, at, end.at, prior, end, true)
	_flash(at, hit.at, hit.kind == "grounded")
	if hit.kind in ["miss", "ward", "grounded"] or (hit.kind in ["ground", "wall"] and hit.prop == null):
		return
	if end.has("f") and hit.f != end.f:
		return
	if end.has("prop") and hit.prop != end.prop:
		return
	note("link", end.kind)
	note("links", int(told.get("links", 0)) + 1)
	if hit.f == null:
		if hit.prop != null:
			_light_prop(hit.prop, hit.at)
		home.touch("lightning", "burn", hit.at, 0.0, at, self, source.slot)
		return
	var f: Fighter = hit.f
	var id := f.get_instance_id()
	if _zapped.has(id):
		return
	var d := at.direction_to(hit.at)
	var h := blow(f, hit.part, hit.at, d, budget * Tuning.f("combo.payload_share") * k, "lightning", "burn", 0.0)
	if h == null:
		return
	_zapped[id] = true
	h.charge_e = float(cfg.shock_k) * k
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m) * 0.62)
	if not _hot.has(id):
		pay_off(f, d, float(cfg.recoil_mps) * k, {"kind":"smoulder", "burn_s":0.2}, "lightning")
	var dur := float(cfg.limp_s) * float(home.room.dazes(f))
	if dur > 0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f, dur):
		f.stagger = maxf(f.stagger, dur)
		note("limp", f)


func _fan() -> void:
	var start: Vector3 = wave[0]
	var prior := {}
	var last := start
	var links := []
	for hit: Array in near(start, float(wave[2])):
		var f: Fighter = hit[0]
		var p: VoxelPart = hit[2]
		var way := start.direction_to(p.global_position)
		if flat_aim().angle_to(way.slide(UP)) > float(wave[3]):
			continue
		if _burn(f, p, p.global_position, way, 0.8):
			links.append({"at": p.global_position, "f": f, "kind": "flame"})
	if spec.form == "nova":
		for item: Dictionary in flames():
			if not item.has("f") and start.distance_to(item.at) <= float(wave[2]):
				links.append(item)
	for point: Dictionary in links:
		_link(last, point, prior, 1.0 / maxi(1, links.size()))
		last = point.at
		prior = point


func _beam_step(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty() or age < _next:
		return
	_next = age + float(cfg.beam_step_s)
	var hit: Dictionary = ray.hit
	if hit.get("fighter") != null:
		_burn(hit.fighter, hit.part, ray.to, ray.dir, 1.0)
	elif hit.has("collider"):
		var b := SolidPieces.breakable_of(hit.collider)
		if b != null:
			_light_prop(b, ray.to)
	for v: Dictionary in flames():
		if not v.has("prop") or _props.has(v.prop):
			continue
		var start := Geometry3D.get_closest_point_to_segment(v.at, ray.from, ray.to)
		if start.distance_to(v.at) <= float(cfg.beam_reach_m) and cull_back(start, v.at):
			_props[v.prop] = true
			_link(start, v)


func cull_back(a: Vector3, b: Vector3) -> bool:
	return a.distance_squared_to(b) > 0.0004 and sees(a, b.lerp(a, 0.06))


func _posts() -> void:
	for at: Vector3 in lamps:
		for item: Array in near(at + UP * 0.83, float(cfg.post_m) if spec.form == "raise" else float(cfg.gate_m)):
			var f: Fighter = item[0]
			var id := f.get_instance_id()
			if _zapped.has(id):
				continue
			var p: VoxelPart = item[2]
			var start := at + UP * 1.36
			var on_fire := ClothLayer.on_fire(f)
			if not _hot.has(id):
				if not _burn(f, p, p.global_position, start.direction_to(p.global_position), 0.78):
					continue
			elif spec.form == "wall":
				continue
			if on_fire:
				_link(start, {"at": p.global_position, "f": f, "kind": "flame"})


func work(dt: float) -> void:
	sparks = sparks.filter(func(s): return age - s.born < float(cfg.flash_s))
	if retired or age >= spec.duration_s:
		lamps.clear()
		coat = 0.0
	if not _grabber.is_empty() and age >= float(_grabber.due):
		if is_instance_valid(_grabber.f) and _grabber.f.alive and is_instance_valid(_grabber.p) and ClothLayer.on_fire(_grabber.f):
			_link(_grabber.from, {"at": _grabber.p.global_position, "f": _grabber.f, "kind": "flame"})
		_grabber.clear()
	if not wave.is_empty():
		if age >= float(cfg.pause_s) and not told.has("swept"):
			note("swept")
			_fan()
		if age > 0.52:
			wave.clear()
	if not lamps.is_empty() and age >= _next:
		_next = age + float(cfg.pause_s)
		_posts()
	if held >= 0.0:
		_beam_step(dt)
	var f := sprung()
	if f != null:
		var start: Vector3 = trap.at + UP * 0.1
		trap.clear()
		var p := leg(f)
		if p != null and _burn(f, p, p.global_position, UP, 1.0):
			_flash(start, p.global_position)
			_jump(p.global_position, {"f": f})


func water(at: Vector3, r: float) -> void:
	var old := lamps.size()
	lamps = lamps.filter(func(p): return p.distance_to(at) > r + 0.45)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
		old += 1
	if old > lamps.size():
		note("doused", at)
		cue("steam_hiss", at)
		splash(at, UP, 15, 2.0, 0.11, [Color("d1e1e9"), Color("9aaebb")])


func felt(school: String, at: Vector3, _r: float, _energy: float, _from: Vector3) -> void:
	if school == "earth" and _earthed.size() < 8:
		_earthed.append(at)


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in lamps:
		if at.distance_to(foot) < 1.6:
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not sparks.is_empty():
		return [{"at": sparks.back().b, "c": Art.SUN, "e": 2.7, "r": 2.1}]
	if not lamps.is_empty():
		return [{"at": lamps[0] + UP, "c": Art.ORANGE, "e": 2.2, "r": 3.6}]
	return []
