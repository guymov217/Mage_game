extends "res://scripts/duel/pairs/pair_forms.gd"
## The two Blood payloads share physical delivery. A blow under the skin
## cannot start a cut even when the body's blunt crater takes voxels.
const Art := preload("res://scripts/duel/pairs/blood_body_art.gd")
const Palm := preload("res://scripts/duel/pairs/searing_lips.gd")
var fluid := false
var jet := {}
var wave := {}
var posts := []
var spring := Vector3.INF
var _parts := {}
var _receipt := {}
var _probe_at := 0.0
var _await_until := 0.0
var _swept := false


func start() -> void:
	lasting = true
	fluid = spec.subject == "water"
	court.hits.landed.connect(_landed)
	court.solid.contacted.connect(_wall_struck)
	super()


func release_look() -> Dictionary:
	var wet := spec.subject == "water"
	return {"chunks": Art.WATER if wet else Art.ROCK, "light": Art.FOAM if wet else Art.GOLD,
		"sparks": [Art.FOAM, Art.PINK] if wet else [Art.GOLD, Art.HEART], "shape": "scale" if wet else "block", "n": 14}


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("bubble_out" if fluid else "rock_roll", ev.tip)


func burst() -> void:
	# Three swept stones, or a fan of blue ribbons. Share the momentum
	# if more than one connects. Each limb can feel this cast only once.
	for i in [-1, 0, 1]:
		var side := flat_aim().cross(UP) * (float(i) * (1.0 if fluid else 0.53))
		var arc := (side + UP * (0.0 if fluid else float(i) * 0.83)) * tan(deg_to_rad(float(cfg.burst_deg)))
		_send((ev.aim_dir + arc).normalized(), 1.0 / 3.0)
	cue("rain_blown" if fluid else "stone_burst", ev.tip)


func _send(d: Vector3, k: float) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body(spec.subject, budget * k, _impact.bind(k), Art.flying.bind(fluid, calm), ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.g = 0.0
		p.kind = "blunt"


func _impact(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif hit.get("fighter") != null:
		_strike(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		floor_contact(ground(hit.at + hit.normal * 0.09))
		splash(hit.at, hit.normal, 12, 2.9, 0.056, Art.WATER if fluid else Art.ROCK)
		cue("mud_splat" if fluid else "rock_knock", hit.at)
		note("miss", hit.at)


func bend(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.ward_hit and not p.has_meta(&"turned_blood") and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			var sign_ := 1.0 if (p.pos - at).cross(p.vel).y > 0.0 else -1.0
			p.vel = p.vel.rotated(UP, float(cfg.deflect) * sign_)
			p.set_meta(&"turned_blood", true)
			splash(p.pos, UP, 8, 1.9, 0.056, Art.WATER if fluid else Art.ROCK)
			note("deflected", p.pos)


func beam() -> void:
	super()
	_channel(0.0)
	cue("rain_blown" if fluid else "rock_roll", ev.tip)


func _channel(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f) and _allowed(f):
		if not struck.has(f.get_instance_id()):
			_strike(f, jet.hit.part, jet.hit.at, jet.dir, 1.0)
		elif not warded(f, jet.dir, jet.hit.at, spec.subject):
			bathing(f, dt)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func nova() -> void:
	wave = {"at": source.torso.global_position, "r": 0.0}
	cue("rain_fall" if fluid else "stone_burst", wave.at)


func _front(dt: float) -> void:
	var at: Vector3 = wave.at
	var next := minf(float(cfg.nova_m), float(wave.r) + float(cfg.wave_mps) * dt)
	for q: Array in near(at, next):
		# brushes() only admits a creature once the front reaches its actual
		# skin. Testing its earlier bounding sphere against the trailing edge
		# can reject a wide limb on every frame. Use that same box for both.
		var part: VoxelPart = q[2]
		var beast := q[0] is Creature
		var point := part.to_global(part.to_local(at).clamp(-part.half_ext, part.half_ext)) if beast else part.global_position
		var edge := at.distance_to(point) if beast else float(q[1])
		if edge < float(wave.r) - 0.24:
			continue
		_strike(q[0], part, point, point - at, 1.0)
	wave.r = next
	if next >= float(cfg.nova_m):
		wave.clear()


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.26):
		spring = at
		cue("bubble_out" if fluid else "chunk_rise", at)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.post_n), float(cfg.half_m)):
		if sees(ev.tip, foot + UP * 0.76):
			posts.append({"at": foot, "body": null})
	if not posts.is_empty():
		cue("rain_fall" if fluid else "chunk_rise", posts[posts.size() >> 1].at)


func _close(post: Dictionary) -> void:
	if fluid:
		floor_contact(post.at)
		return
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.79, float(cfg.post_h), 0.43)
	var tr := Transform3D(Basis.looking_at(flat_aim(), UP), post.at + UP * (shape.size.y * 0.5 + 0.044))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = tr
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		_drop(post)
		return
	var frame := CollisionShape3D.new()
	frame.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.add_child(frame)
	court.add_child(body)
	body.global_transform = tr
	post.body = body


func _drop(post: Dictionary) -> void:
	if is_instance_valid(post.body):
		post.body.collision_layer = 0
		post.body.queue_free()
	posts.erase(post)


func _wall_struck(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or fluid or not hit.get("first", false) or p.ward_hit:
		return
	for post: Dictionary in posts.duplicate():
		if not is_instance_valid(post.body) or post.body != hit.get("collider"):
			continue
		# A distant spell may break the stone, never bruise the hand
		# holding it. Only a hand physically beside that bay is at risk.
		if p.caster is Fighter and _allowed(p.caster):
			var fore := Palm.hand(p.caster, hit.at)
			if is_instance_valid(fore) and fore.global_position.distance_to(hit.at) < 0.63:
				_strike(p.caster, fore, fore.global_position, fore.global_position - hit.at, 1.0)
		if float(hit.get("J", 0.0)) > float(cfg.bone_J) or p.school == "arcane":
			_drop(post)
			note("breach", hit.at)
			splash(hit.at, UP, 14, 2.6, 0.079, Art.ROCK)
		return


func _zone(at: Vector3, range_m: float, solid := false) -> void:
	var centre := at + UP * 0.89
	for f: Fighter in others():
		if not _allowed(f) or struck.has(f.get_instance_id()) or flat_gap(f, at) > range_m:
			continue
		var p := brushes(f, centre, range_m + 0.35) if f is Creature else f.torso
		if not fluid and not f is Creature and spec.form == "wall":
			var arm := Palm.hand(f, centre)
			if is_instance_valid(arm) and arm.global_position.distance_to(centre) <= 0.86:
				p = arm
		if not is_instance_valid(p):
			continue
		var point := skin_at(f, centre) if f is Creature else p.global_position
		if absf(point.y - centre.y) > 1.17:
			continue
		var dir := point - centre
		var face := flat_aim() if dir.dot(flat_aim()) > 0.0 else -flat_aim()
		if solid and absf(dir.dot(face)) < 0.21:
			continue
		var start := centre + face * 0.24 if solid else centre
		if sees(start, point):
			_strike(f, p, point, point - start, 1.0)


func imbue() -> void:
	set_coat(_guard)
	cue("rain_blown" if fluid else "chunk_rise", source.torso.global_position)
	note("fists", source)


func _guard(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p) or not is_instance_valid(source):
		return
	# A few outer drops or pebbles fall off. A close punch or grab
	# can meet the actual hand, never an unrelated person.
	if not told.has("shed"):
		splash(p.global_position, UP, 7, 1.6, 0.047, Art.WATER if fluid else Art.ROCK)
		note("shed", p)
	_receipt = coat_hit(h, p.global_position)


func _counter() -> void:
	# A physical jab is resolved by melee combat, outside the spell
	# hit queue. Test the actual fist rather than an invisible reach.
	for side: String in ["R", "L"]:
		if not source.arm.has(side) or (float(source.fist_swing[side]) <= 0.0 and float(source.jab_t[side]) <= 0.0):
			continue
		var fore: VoxelPart = source.arm[side].fore
		if not is_instance_valid(fore) or fore.missing or fore.severed:
			continue
		var fist := source.hand_world(side)
		for victim: Fighter in others():
			if not _allowed(victim) or struck.has(victim.get_instance_id()):
				continue
			var limb := brushes(victim, fist, 0.184)
			if not is_instance_valid(limb) or not sees(fist, limb.global_position):
				continue
			var pos := limb.to_global(limb.to_local(fist).clamp(-limb.half_ext, limb.half_ext))
			if _strike(victim, limb, pos, limb.global_position - fore.global_position, 0.75):
				note("jab", limb)
				break
	if not _receipt.is_empty():
		var from_hit := _receipt
		_receipt = {}
		for f: Fighter in others():
			if coat_from(f, from_hit):
				_hand_contact(f, from_hit.at, false)
				break
	if is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter and _allowed(source.grabbed_by):
		_hand_contact(source.grabbed_by, source.torso.global_position, true)


func _hand_contact(f: Fighter, at: Vector3, held_now: bool) -> void:
	if not _allowed(f) or struck.has(f.get_instance_id()):
		return
	var arm := brushes(f, at, float(cfg.coat_m)) if f is Creature else Palm.hand(f, at)
	if held_now and f.holding is Dictionary and f.arm.has(f.holding.get("side", "")):
		arm = f.arm[f.holding.side].fore
	if not is_instance_valid(arm):
		return
	var point := arm.to_global(arm.to_local(at).clamp(-arm.half_ext, arm.half_ext))
	if at.distance_to(point) <= float(cfg.coat_m) and sees(at, point) and _strike(f, arm, point, point - at, 0.72):
		note("knuckles", arm)


func _allowed(f: Fighter) -> bool:
	return not retired and home.can_hit(f) and f != source and not DuelDodge.passing(f) \
		and (f is Creature or not friend(f)) and not blocked.has(f.get_instance_id())


func _strike(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> bool:
	if not _allowed(f) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed or _parts.has(p.get_instance_id()):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "burst":
		return false
	var dir := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, dir, at, spec.subject):
		return false
	_parts[p.get_instance_id()] = true
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k) * k, spec.subject, "blunt")
	if h == null:
		return false
	h.set_meta(&"blood_body", get_instance_id())
	h.set_meta(&"closed_contact", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"body_k", k)
	if fluid or spec.form == "rune" or h.momentum() < float(cfg.bone_J):
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.gouge_m) * clampf(sqrt(spec.power * k), 0.55, 1.0))
	if fluid:
		h.wet = float(cfg.soak)
	before_touch(f, p, h)
	_await_until = age + 0.19
	if first:
		var along := dir.slide(UP).normalized()
		var dv := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.65, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
		pay_off(f, flat_aim() if along.is_zero_approx() else along, dv, Art.pay(fluid), spec.subject)
	if f is Creature:
		touched(f, p, h, k)
	splash(h.point, UP * 0.26 - dir, 10, 2.6, 0.052, Art.WATER if fluid else Art.ROCK)
	cue("bubble_pop" if fluid else "rock_knock", h.point)
	note("hit", p)
	return true


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if not _allowed(f) or f is Creature or not is_instance_valid(p) or p.severed or p.missing \
			or res.is_empty() or res.get("blocked", false) or res.get("cocoon", false) or res.get("clot", false):
		return
	if int(h.get_meta(&"blood_body", 0)) == get_instance_id():
		touched(f, p, h, float(h.get_meta(&"body_k")))
	elif coat > 0.0 and h.caster_id == source.slot and not h.has_meta(&"attacking_creature") and h.momentum() > 0.05:
		# Lend only the payload to a real outgoing hit. Never deal a
		# second physical blow or use the attacker's own casting wound.
		if not fluid and (h.kind != "blunt" or source.torso.global_position.distance_to(h.point) > float(cfg.coat_m)):
			return
		touched(f, p, h, 0.71)
		note("lent", p)


func before_touch(_f: Fighter, _p: VoxelPart, _h: HitEvent) -> void: pass
func bathing(_f: Fighter, _dt: float) -> void: pass
func floor_contact(_at: Vector3) -> void: pass
func touched(_f: Fighter, _p: VoxelPart, _h: HitEvent, _k: float) -> void: pass
func linger() -> bool: return false
func pulse(_dt: float) -> void: pass
func release_marks() -> void: pass


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if held >= 0.0:
		_channel(dt)
	else:
		jet.clear()
	if not wave.is_empty():
		_front(dt)
	if coat > 0.0:
		_counter()
	if age >= spec.duration_s:
		for post: Dictionary in posts.duplicate():
			_drop(post)
		spring = Vector3.INF
	var f := sprung(true)
	if f != null and _allowed(f):
		var at: Vector3 = trap.at
		var p := brushes(f, at + UP * 0.45, float(trap.r) + 0.32) if f is Creature else leg(f)
		if is_instance_valid(p) and sees(at + UP * 0.15, p.global_position):
			_strike(f, p, p.global_position, p.global_position - at, 1.0)
			trap.clear()
	if age >= _probe_at:
		_probe_at = age + float(cfg.scan_s)
		if spring.is_finite() and age >= float(cfg.rise_s):
			if not _swept:
				floor_contact(spring)
				_swept = true
			_zone(spring, float(cfg.reach_m))
		if age >= float(cfg.arm_s):
			for post: Dictionary in posts.duplicate():
				_zone(post.at, 0.86, is_instance_valid(post.body))
				if not _swept and age >= float(cfg.arm_s) + 0.11:
					_close(post)
			if spec.form == "wall" and age >= float(cfg.arm_s) + 0.11:
				_swept = true
	pulse(dt)


func busy() -> bool:
	return linger() or not posts.is_empty() or not wave.is_empty() or spring.is_finite() or age < _await_until


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if spring.is_finite() and near_flat(spring, at, float(cfg.reach_m)):
		return spring
	for post: Dictionary in posts:
		if near_flat(post.at, at, 0.86):
			return post.at
	return Vector3.INF


func _cleanup() -> void:
	release_marks()
	for post: Dictionary in posts.duplicate():
		_drop(post)


func retire() -> void:
	super()
	_cleanup()
	wave.clear()
	jet.clear()
	spring = Vector3.INF
	trap.clear()
	coat = 0.0
	held = -1.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	_cleanup()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not posts.is_empty():
		return [{"at": posts[posts.size() >> 1].at + UP, "c": Art.BLUE if fluid else Art.GOLD, "e": 2.08, "r": 2.94}]
	if spring.is_finite():
		return [{"at": spring + UP, "c": Art.BLUE if fluid else Art.HEART, "e": 1.76, "r": 2.55}]
	return []
