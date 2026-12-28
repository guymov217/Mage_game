extends "res://scripts/duel/pairs/stepped_slab.gd"
## Telekinesis then Size. The travelling grip has a fixed radius. Shrink
## the payload on contact, or spend the same impulse over a wider patch.
const Hand := preload("res://scripts/duel/pairs/weight_hand.gd")
const PRESSED := &"ord_pressed_once"
var grips := {}
var awaiting_stamp := {}
var ray_item := {}
var sent := false
var cancelled := false


func _pick(a: Vector3, dir: Vector3) -> Dictionary:
	var best := INF
	var found: Breakable.Piece
	for b: Node in get_tree().get_nodes_in_group(&"ammo"):
		if not Haul.available(self, b) or not Loose.available(self, b) or b.has_meta(PRESSED):
			continue
		var spot := (b as Node3D).global_position
		var distance := a.distance_to(spot)
		var axis := (spot - a).dot(dir)
		if (spot - a).slide(dir).length() > 1.83 or distance > Tuning.f("telekinesis.reach") or axis < -0.61:
			continue
		var rating := distance + (spot - a).slide(dir).length() * 2.31
		if rating < best and Haul.clear(self, a, spot, b):
			best = rating
			found = b
	if is_instance_valid(found):
		var e := Haul.adopt(self, found)
		if not e.is_empty():
			if Haul.move(self, e, a):
				note("gripped", found.get_instance_id())
				return e
			Haul.drop(self, e, e.v)
	return {}


func _weight(e: Dictionary) -> float:
	return 0.65 if e.is_empty() else clampf(0.61 + sqrt(float(e.mass)) * 0.29, 0.65, 1.0)


func _finish_grip(e: Dictionary, stamp: bool) -> void:
	if e.is_empty() or not Haul.live(self, e):
		return
	var b: Breakable.Piece = e.body
	var scale_to := Tuning.f("size.payload_step_up" if reverse else "size.payload_step_down")
	var q := Loose.change(self, b, scale_to, 0.0, true) if stamp and not b.has_meta(PRESSED) else {}
	if not q.is_empty():
		# This specific object stays altered but may not be ratcheted.
		b.remove_meta(Loose.TAG)
		b.set_meta(PRESSED, true)
		note("stamped", b.get_instance_id())
	Haul.drop(self, e, Vector3.DOWN * 0.61)


func _send(dir: Vector3, part: float) -> void:
	var item := _pick(ev.tip, dir)
	_shoot(ev.tip, dir, item, part * _weight(item), false)


func _shoot(at: Vector3, dir: Vector3, item: Dictionary, power: float, pierced: bool) -> bool:
	var impulse := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.impact) * power)
	var p := throw_body("telekinesis", impulse, _arrive, _flight, at, dir, float(cfg.speed_mps))
	if p == null:
		_finish_grip(item, false)
		return false
	p.hits = p.bounces + 1
	p.can_sever = false
	p.kind = "blunt"
	p.g = 0.0
	p.g_after = 0.0
	if pierced:
		p.radius = 0.043
		p.clash_r = 0.056
		p.half = Vector3.ZERO
	grips[p.id] = {"p":p, "item":item, "power":power, "pierced":pierced, "dir":dir, "at":at}
	note("launched", p.id)
	return true


func _flight(t: float, v: float) -> Array:
	var out := Hand.jet(0.0 if quiet else t, v)
	out.append(VoxelShape.cube(Vector3.FORWARD * 0.05, 0.13, DrawGauge.GOLD, 0.93))
	return out


## The hand aims at the front of the plank. Extending the wand-to-plank
## angle beyond it would miss the reticle. Only the original, undeflected
## Bolt can resume the frozen sight line at the surface it actually struck.
func _resumes_sight(hit: Dictionary, shot: Dictionary, radius: float) -> bool:
	var d: Vector3 = hit.dir
	if spec.form != "bolt" or shot.pierced or reverse or ev.sight_surface == 0:
		return false
	if not is_instance_valid(hit.get("collider")) or hit.collider.get_instance_id() != ev.sight_surface:
		return false
	if d.dot(shot.dir) < 0.999 or d.dot(ev.aim_dir) < 0.999 or ev.lock_point.distance_to(hit.at) > 2.0 * radius:
		return false
	return ev.sight_dir.is_normalized() and ev.sight_dir.dot(d) > 0.0 and ev.sight_dir.dot(hit.normal) < 0.0


func _thickness(face: CollisionShape3D, d: Vector3) -> float:
	var axis := (face.global_basis.inverse() * d).abs()
	var sz := (face.shape as BoxShape3D).size
	return minf(sz.x / maxf(0.0001, axis.x), minf(sz.y / maxf(0.0001, axis.y), sz.z / maxf(0.0001, axis.z)))


func _through(hit: Dictionary, d: Vector3, entry: Vector3) -> Vector3:
	if reverse or not is_instance_valid(hit.get("collider")):
		return Vector3.INF
	var b := SolidPieces.breakable_of(hit.collider)
	if not is_instance_valid(b) or b.kind not in ["wood","paper","glass"] or b.masonry or b._assembled:
		return Vector3.INF
	var face := b.whole_shape
	if not is_instance_valid(face) or not face.shape is BoxShape3D:
		return Vector3.INF
	# The local thickness along the real oblique trajectory must fit.
	var m := _thickness(face, d)
	if maxf(m, _thickness(face, hit.dir)) > float(cfg.screen_m):
		return Vector3.INF
	var exit_at := entry + d * (m + 0.063)
	var test := PhysicsRayQueryParameters3D.create(entry - d * 0.041, exit_at, Loose.MASK)
	test.exclude = [b.get_rid()]
	test.hit_from_inside = true
	if not get_world_3d().direct_space_state.intersect_ray(test).is_empty():
		return Vector3.INF
	return exit_at


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or not grips.has(p.id):
		return
	var q: Dictionary = grips[p.id]
	grips.erase(p.id)
	if not _original_body(p):
		_finish_grip(q.item, false)
		return
	p.state = SolidPieces.GONE
	if not q.item.is_empty() and not Haul.live(self, q.item):
		return
	if hit.get("ward",false) or p.ward_hit or hit.get("curtain",false) or p.caster != source:
		_finish_grip(q.item, false)
		note("ward" if p.ward_hit or hit.get("ward",false) else "deflected")
		return
	if ev.tip.distance_to(hit.at) > float(cfg.reach_flight_m):
		_finish_grip(q.item, false)
		return
	if is_instance_valid(hit.get("fighter")):
		var landed_ := _impact(hit.fighter, hit.part, hit.at, hit.dir, q.power, false)
		_await_stamp(hit.fighter, q.item, landed_)
		return
	_finish_grip(q.item, true)
	var resume := _resumes_sight(hit, q, p.radius)
	var bore: Vector3 = ev.sight_dir if resume else hit.dir
	# A swept corner may report the edge of the projectile. The
	# crosshair hit is the centre of the bore on this same face.
	var entry: Vector3 = ev.lock_point if resume else hit.at
	var exit_at := Vector3.INF if q.pierced else _through(hit, bore, entry)
	if exit_at.is_finite() and exit_at.distance_to(ev.tip) + 0.22 < float(cfg.reach_flight_m):
		# A single continuation through the same surface, with energy already
		# spent in the plank removed. No second grip and no second bore.
		if _shoot(exit_at, bore, {}, float(q.power) * 0.61, true):
			note("through", exit_at)
	flare(hit.at, 1.52 if reverse else 0.53)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or sent or cancelled:
		return
	if not _sampled:
		_sampled = true
		ray_item = _pick(jet.from,jet.dir)
	if not ray_item.is_empty():
		var metres: float = jet.from.distance_to(jet.to)
		var next: Vector3 = jet.from + jet.dir * minf(maxf(0.0, metres - 0.32), held * float(cfg.speed_mps))
		if not Haul.move(self, ray_item, next):
			_finish_grip(ray_item, false)
			ray_item = {}
			cancelled = true
			return
		elif held * float(cfg.speed_mps) < metres:
			return
	if is_instance_valid(jet.hit.get("fighter")):
		sent = true
		var ok := _impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, _weight(ray_item), false)
		_await_stamp(jet.hit.fighter, ray_item, ok)
		ray_item = {}


func _await_stamp(f: Fighter, item: Dictionary, offered: bool) -> void:
	if item.is_empty():
		return
	if offered:
		for h: HitEvent in _measure_hits.waiting:
			if _measure_hits.waiting[h].f == f:
				awaiting_stamp[h] = item
				return
	_finish_grip(item, false)


func _held_contact(h: HitEvent) -> bool:
	if not awaiting_stamp.has(h):
		return true
	var item: Dictionary = awaiting_stamp[h]
	awaiting_stamp.erase(h)
	if not Haul.live(self, item):
		return false
	_finish_grip(item, true)
	return true


func _finish_measures() -> void:
	super()
	for h: HitEvent in awaiting_stamp.keys():
		if not _measure_hits.waiting.has(h):
			_finish_grip(awaiting_stamp[h], false)
			awaiting_stamp.erase(h)


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal", ev.tip)


func nova() -> void:
	_point(feet_point(), float(cfg.nova_m), 0.78, 0.12)


func setup_site(q: Dictionary) -> void:
	var at: Vector3 = q.at
	match spec.form:
		"wall": slab(at, Vector3(0.51,0.61,0.51), false, float(cfg.zone_s))
		"raise": slab(at, Vector3(0.88,float(cfg.slab_m),0.88), false, float(cfg.zone_s), true)
		"imbue":
			if is_instance_valid(source.torso):
				var foot := ground(source.torso.global_position + flat_aim() * 0.87)
				if foot.is_finite() and sees(source.torso.global_position, foot + UP * 0.64):
					slab(foot, Vector3(0.72,1.32,0.72), false, 0.82, true)
		"nova":
			for b: Node3D in Loose.objects(self):
				if taken >= 5:
					break
				if not b is Breakable.Piece or b.has_meta(PRESSED) or b.global_position.distance_to(at) > float(q.r):
					continue
				if Haul.clear(self, at + UP * 0.29, b.global_position, b):
					borrow(b, Tuning.f("size.payload_step_up" if reverse else "size.payload_step_down"), float(cfg.zone_s))


func received(f: Fighter, _p: VoxelPart, at: Vector3, _flat: Vector3, k: float) -> void:
	flare(at, k)
	note("slab" if reverse else "pellet", f.get_instance_id())
	if spec.form == "rune" and mobile(f) and control(f, 0.24) > 0.0:
		for limb: VoxelPart in f.parts:
			if is_instance_valid(limb) and not limb.severed and not limb.missing and not limb.freeze:
				limb.apply_central_impulse(UP * limb.mass * 1.41)
		note("heaved", f.get_instance_id())
	elif reverse:
		var span := control(f, float(cfg.down_s))
		if span > 0.0:
			if f is Creature:
				f.stagger = maxf(f.stagger, span)
			else:
				f.fall(span)
			note("flattened", f.get_instance_id())


func upkeep(_dt: float) -> void:
	for q: Dictionary in grips.values():
		var p: SolidPieces.Piece = q.p
		if not p.in_flight() or not _original_body(p) or ev.tip.distance_to(p.pos) > float(cfg.reach_flight_m):
			if _original_body(p) and p.in_flight():
				p.state = SolidPieces.GONE
			_finish_grip(q.item, false)
			grips.erase(p.id)
		elif not q.item.is_empty():
			var dist: float = q.at.distance_to(p.pos)
			var next: Vector3 = q.at + q.dir * maxf(0.0, dist - 0.44)
			if not Haul.move(self, q.item, next):
				_finish_grip(q.item, false)
				grips.erase(p.id)
				p.state = SolidPieces.GONE
	if held < 0.0 and not ray_item.is_empty():
		_finish_grip(ray_item, false)
		ray_item = {}


func arcane(at: Vector3, r: float) -> void:
	if held >= 0.0 and not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to).distance_to(at) <= r:
		held = -1.0
		cancelled = true
		_finish_grip(ray_item,false)
		ray_item = {}
		note("deflected")
	disperse(at, r)


func stop_all() -> void:
	for item: Dictionary in awaiting_stamp.values():
		_finish_grip(item, false)
	awaiting_stamp.clear()
	_finish_grip(ray_item, false)
	ray_item = {}
	for q: Dictionary in grips.values():
		_finish_grip(q.item, false)
	grips.clear()


func details(out: Array) -> void:
	super(out)
	if coat > 0.0:
		var phase := 0.0 if quiet else age * 2.51
		var a := source.torso.global_position + Vector3.RIGHT.rotated(UP, phase) * 0.58
		Hand.palm(out, a, flat_aim(), 0.37, 0.92)
		out.append(VoxelShape.cube(a + UP * 0.14, 0.15, DrawGauge.GOLD, 0.73))
	for q: Dictionary in pops:
		Hand.palm(out, q.at, flat_aim(), 0.76 if reverse else 0.31, 0.45 if reverse else 1.22)
	if not jet.is_empty():
		Hand.palm(out, jet.to - jet.dir * 0.21, jet.dir, 0.38, 1.06)
