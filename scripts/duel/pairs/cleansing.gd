extends "res://scripts/duel/pairs/water_garden.gd"
## Water first. Rinse one fresh mark on an ally, unroll pale knots
## only under boots actually touching wet ground on the far side.
var _since := -1
var _wait_to := -1.0
var _shards := {}
var _brittle_to := 0.0


func release_look() -> Dictionary:
	return {"chunks": Art.SURF, "sparks": Art.ROOT, "light": Art.SURF[2], "n": 13}


func bolt() -> void:
	_shot(Art.ribbon)
	cue("rain_blown", ev.tip)


func beam() -> void:
	super()
	cue("rain_fall", ev.tip)


func burst() -> void:
	rain(true)
	var at := ground(ev.tip + flat_aim() * 1.64)
	if at.is_finite() and sees(ev.tip, at + UP * 0.19):
		basin(at, float(cfg.edge_m))


func nova() -> void:
	rain(false)


func wall() -> void:
	fence()
	cue("rain_fall", ev.lock_point)


func rune() -> void:
	_rune()


func raise() -> void:
	spring(spot_ahead())


func imbue() -> void:
	_since = Engine.get_physics_frames()
	_wait_to = age + spec.duration_s
	set_coat(_shed)
	cue("bubble_in", source.torso.global_position)


func friend_contact(f: Fighter, at: Vector3) -> void:
	if ev.has_meta(&"ord_bloom_patient") and (not is_instance_valid(f) or ev.get_meta(&"ord_bloom_patient")!=f.get_instance_id()):
		return
	var id := f.get_instance_id()
	if tended.has(id):
		return
	tended[id] = true
	mend(f, at)
	cleanse_one(f, -1)
	splash(at, UP, 14, 2.63, 0.074, Art.SURF)
	note("rinsed", f)


func on_water(f: Fighter, at: Vector3) -> void:
	if Suture.friendly(self, f):
		return
	var strength := float(cfg.grip_k) * Tuning.f("combo.payload_share")
	snag(f, at, 1.0 - strength, float(cfg.root_s))


# Only live surfaces that explicitly offer a wound-free wash participate.
# Mud removes actual added mass. Ink releases only its own view token.
# Do not treat every spell's colourful Payoff as removable plaster.
func cleanse_one(f: Fighter, since: int) -> bool:
	var options := []
	for c: Node in home._alive():
		if not c.retired and c.has_method(&"offer_rinse"):
			c.offer_rinse(f, options)
	for p: Node in get_tree().get_nodes_in_group("pair_payoffs"):
		if p is Payoff and not p.is_queued_for_deletion() and p.f == f and p.look.has("wash"):
			options.append({"tick": int(p.look.frame), "kind": p.look.wash, "remove": p.queue_free})
	var pick := {}
	for q: Dictionary in options:
		if int(q.tick) > since and (pick.is_empty() or int(q.tick) >= int(pick.tick)):
			pick = q
	if pick.is_empty():
		return false
	pick.remove.call()
	note("washed", pick.kind)
	cue("bubble_pop", f.torso.global_position)
	return true


func shedding(request: Dictionary) -> void:
	# Quiet splashback, never the bystander beside a missing attacker.
	for q: Array in near(request.at, float(cfg.coat_m)):
		var f: Fighter = q[0]
		if coat_from(f, request) and not Suture.friendly(self, f):
			var at := skin_at(f, request.at)
			if _touch(f, q[2], at, at - request.at):
				splash(at, UP, 8, 2.05, 0.057, Art.ROOT)
			break


func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"jet_turned") or at.distance_to(p.pos) > r + p.radius or not sees(at, p.pos):
			continue
		var d := p.vel.normalized()
		var side := d.cross(UP if absf(d.y) < 0.98 else Vector3.RIGHT).normalized()
		if (p.pos - at).dot(side) < 0.0:
			side = -side
		p.vel = (d + side * float(cfg.ice_turn)).normalized() * p.vel.length()
		p.basis = SolidPieces.basis_fwd(p.vel)
		p.set_meta(&"jet_turned", true)
		cue("snow_glint", p.pos)
		note("deflected")
	super(at, r)
	if ice != null:
		for k: Vector2i in ice.cells:
			_shards[k] = true
		_brittle_to = age + float(cfg.ice_s)


func special(_dt: float) -> void:
	if _since >= 0 and age <= _wait_to and cleanse_one(source, _since):
		_since = -1
		coat = 0.0
		splash(source.torso.global_position, UP, 12, 2.36, 0.071, Art.SURF)
		note("shed")
	if ice == null or _shards.is_empty() or age > _brittle_to:
		return
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or f.in_air():
			continue
		for k: Vector2i in ice.under(f):
			if _shards.has(k):
				var at := ice.place(k)
				for key: Vector2i in ice.around(at, 0.47):
					_shards.erase(key)
				splash(at, UP, 5, 1.76, 0.069, Art.ROOT)
				note("snapped")
				break


func busy() -> bool:
	return super() or (not retired and _since >= 0 and age < _wait_to)


func paint(out: Array) -> void:
	Art.common(self, out, false)
	Art.cascade(self, out)
