extends "res://scripts/duel/pairs/lime_cast.gd"
## First a low bead, then a hand from the debris to the target. The hand
## snapshots the mark at release. A missed stone hits the floor, not a
## replacement victim. Subsequent ordinary throws from either side stick.
var sent_n := 0


func nova() -> void:
	for at: Vector3 in ring(6, float(cfg.ring_m)):
		_point(at, 1.48, 0.75, 0.12)


func present(q: Dictionary) -> void:
	if spec.form in ["wall", "nova", "raise"]:
		q["next"] = age + 0.071


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	super(q, dt, read)
	if read and q.has("next") and age >= float(q.next) and not filled(q) and has_space():
		q.next = age + float(cfg.feed_s)
		feed(q)


func primer(h: Dictionary) -> void:
	# An empty hall still has a sticky receiver. The hand takes no stone
	# from the structural floor in this order.
	note("primed", h.p)
	if h.floor or (int(h.id) != _focus and spec.form == "beam"):
		h.next = INF


func feed(q: Dictionary) -> void:
	if grip_lost or sent_n >= Tuning.i("combo.birdlime.debris_n") or int(q.get("sent", 0)) >= Tuning.i("combo.birdlime.pieces"):
		return
	var at := centre(q)
	var obj := Cargo.pick(self, at, false)
	if obj.is_empty():
		# After the first empty sweep the receiver remains passive.
		# An active beam alone may try again a little later.
		q.next = age + 0.32 if spec.form == "beam" else INF
		return
	var from: Vector3 = obj.at + UP * 0.092
	# Sample the moving surface once when the hand releases. A dodge,
	# a Ward or a real obstacle can still intercept the straight flight.
	var goal := at
	if q.has("p") and valid_bond(q):
		var limb: VoxelPart = q.p
		var speed := limb.velocity_at(at)
		var flight := minf(float(cfg.feed_s), from.distance_to(at) / float(cfg.speed_feed))
		var ahead := at + (speed * flight).limit_length(float(cfg.skin_m))
		if sees(from, ahead):
			goal = ahead
	var dir := from.direction_to(goal)
	if not sees(from, at) or dir.is_zero_approx():
		Cargo.drop(self, obj, from)
		return
	var p := throw_body("telekinesis", budget * 0.069, _miss, Amber.flight.bind(obj, quiet), from, dir, float(cfg.speed_feed))
	if p == null:
		Cargo.drop(self, obj, from)
		return
	p.kind = "blunt"
	p.energy = false
	p.hits = p.bounces + 1
	p.g = 0.0
	p.g_after = 0.0
	p.can_sever = false
	p.set_meta(&"lime_block", obj)
	p.set_meta(&"lime_feed", get_instance_id())
	p.set_meta(&"lime_destination", q)
	p.set_meta(&"lime_until", age + (from.distance_to(goal) + 0.19) / float(cfg.speed_feed))
	sent_n += 1
	q["sent"] = int(q.get("sent", 0)) + 1
	trips.append({"at":from, "to":goal, "born":age})
	note("feeding", p.id)
	cue("hand_open", from)


func _miss(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if hit.get("curtain", false) or not hit.get("first", false):
		return
	# A feed that reached actual skin before the intercept path was
	# evaluated can only stick to the specific part under the glue.
	p.state = SolidPieces.GONE
	if is_instance_valid(hit.get("fighter")) and not p.ward_hit and not hit.get("ward", false):
		var h: Dictionary = bonds.get(hit.fighter.get_instance_id(), {})
		if valid_bond(h) and is_same(h, p.get_meta(&"lime_destination")) and h.p == hit.part and _touches(h, hit.at, 0.06) and receive(h, hit.at, p):
			return
	Cargo.drop(self, p.get_meta(&"lime_block", {}), hit.at + hit.normal * 0.13)


func travel(dt: float) -> void:
	super(dt)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.has_meta(&"lime_feed") and age >= float(p.get_meta(&"lime_until")):
			p.state = SolidPieces.GONE
			Cargo.drop(self, p.get_meta(&"lime_block", {}), p.pos)


func counter(at: Vector3, r: float) -> void:
	super(at, r)
	for p: SolidPieces.Piece in thrown:
		if not p.has_meta(&"lime_feed") or not p.in_flight():
			continue
		var target: Dictionary = p.get_meta(&"lime_destination")
		if p.pos.distance_to(at) <= r + p.radius or (target.has("p") and not bonds.has(target.id)) or (not target.has("p") and target not in fields):
			p.state = SolidPieces.GONE
			Cargo.drop(self, p.get_meta(&"lime_block", {}), p.pos)
