extends "res://scripts/duel/pairs/sky_cast.gd"
## The lock is tied to the original wand side. Releasing it can never
## undo a later kneel, a different player's action or the other hand.
const Hand := preload("res://scripts/duel/pairs/weight_hand.gd")
var pins := {}


func release_look() -> Dictionary:
	return Hand.look()


func _pen(f: Fighter) -> CasterInput:
	if f is Creature:
		return null
	if is_instance_valid(duel) and f.slot >= 0 and f.slot < duel.inputs.size():
		var pen: CasterInput = duel.inputs[f.slot]
		if is_instance_valid(pen) and is_instance_valid(pen.wizard) and pen.wizard.f == f:
			return pen
	if is_instance_valid(court.caster) and is_instance_valid(court.caster.wizard) and court.caster.wizard.f == f:
		return court.caster
	return null


func warning(q: Dictionary) -> void:
	q["original"] = {}
	for f: Fighter in others():
		var pen := _pen(f)
		if pen != null:
			q.original[f.get_instance_id()] = pen.wand_hand()
	if marks.size() == 1:
		cue("hand_out", q.at)


func _valid_hand(pen: CasterInput, hand: int) -> bool:
	return is_instance_valid(pen) and is_instance_valid(pen.wizard) and hand >= 0 and pen.wand_hand() == hand and pen.holds_wand(hand) and CastBody.hand_there(pen.wizard, CastBody.side_of(hand))


func contact(q: Dictionary, f: Fighter, late: bool) -> void:
	var id := f.get_instance_id()
	var pen := _pen(f)
	var hand := int(q.original.get(id, -1))
	var p: VoxelPart
	if f is Creature:
		p = brushes(f, q.at + UP * 1.16, float(q.r) + 0.89)
	elif pen != null:
		if not _valid_hand(pen, hand):
			q.seen[id] = true
			note("switched", f)
			return
		p = f.arm[CastBody.side_of(hand)].fore
	else:
		# A non-wand wizard still has a physical forearm to press.
		p = brushes(f, q.at + UP * 1.19, float(q.r) + 0.43)
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze or p.hanging:
		return
	var centre: Vector3 = q.at + UP * 1.16
	var at := p.to_global(p.to_local(centre).clamp(-p.half_ext, p.half_ext)) if f is Creature else p.global_position
	if not _clear(q, at) or (at - (q.at as Vector3)).slide(UP).length() > float(q.r) + 0.21:
		return
	q.seen[id] = true
	var k := float(q.k) * (0.67 if late else 1.0)
	var h := blow(f, p, at, Vector3.DOWN, budget * float(cfg.hit_k) * k, "gravity")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	if spec.size_class != RecognitionResult.Size.LARGE or spec.form in ["rune", "wall", "raise", "imbue"] or p == f.torso or p == f.head:
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.68, 1.0))
	# A vertical press, no horizontal fallback from clamp_way and no
	# automatic telekinesis yank. The torso takes the weight of the arm.
	var v := minf(float(cfg.tilt_mps), float(cfg.push_mps) * sqrt(k * spec.power))
	var dv := v * clampf(float(home.room.yields(f)), 0.0, 1.0)
	var arm_j := minf(h.momentum(), dv * p.mass)
	p.apply_central_impulse(Vector3.DOWN * arm_j)
	if not f.torso.freeze and f.torso != p:
		var torso_j := minf(maxf(0.0, h.momentum() - arm_j), f.torso.mass * dv * 0.68)
		f.torso.apply_central_impulse(Vector3.DOWN * torso_j)
	pay_off(f, Vector3.DOWN, 0.0, Hand.print_of(), "gravity")
	note("downward", Vector3.DOWN * arm_j)
	note("pressure", id)
	if spec.form == "imbue":
		note("returned", id)
	if pen != null and (not pen.can_cast or not pen.holds.is_empty() or pen.held_from("draw") or pen.charged() or pen.swap_t >= 0.0):
		return
	if f.in_air() or (not f is Creature and (pen == null or f.state != "stand")):
		return
	var span := control(f, Tuning.f("combo.palm_pin.s"))
	if span <= 0.0:
		return
	var s := {"f":f, "p":p, "pen":pen, "hand":hand, "until":age + span, "at":q.at, "pose":[], "tag":""}
	pins[id] = s
	if pen != null:
		s.tag = "palm_pin_" + CastBody.side_of(hand)
		f.set_meta(s.tag, self)
		var now := RuneTrap.clock()
		if not RuneTrap._reacts.has(id):
			RuneTrap._reacts[id] = {}
		var pose: Dictionary = RuneTrap._reacts[id]
		if not pose.has("kneel") or float(pose.kneel[1]) <= now:
			s.pose = [now, now + span, Vector3.ZERO]
			pose.kneel = s.pose
		if pen.drawing:
			pen.cancel("held")
	else:
		f.stagger = maxf(f.stagger, span)
	note("pinned", p)
	cue("palm_runes_seal", at)


func _release(id: int) -> void:
	var s: Dictionary = pins[id]
	pins.erase(id)
	if is_instance_valid(s.f) and s.tag != "" and s.f.has_meta(s.tag) and s.f.get_meta(s.tag) == self:
		s.f.remove_meta(s.tag)
	var row: Dictionary = RuneTrap._reacts.get(id, {})
	if not s.pose.is_empty() and is_same(s.pose, row.get("kneel")):
		row.erase("kneel")
	note("released", id)


func after(dt: float) -> void:
	for id: int in pins.keys():
		var s: Dictionary = pins[id]
		if age >= float(s.until) or not is_instance_valid(s.f) or not is_instance_valid(s.p) or not eligible(s.f) or s.p.severed or s.p.missing or s.p.freeze:
			_release(id)
			continue
		var p: VoxelPart = s.p
		var at := p.global_position
		if (not s.f is Creature and not _valid_hand(s.pen, s.hand)) or (at - (s.at as Vector3)).slide(UP).length() > float(cfg.pin_m) + 0.52 or not _clear(s, at):
			_release(id)
			continue
		var speed := minf(float(cfg.tilt_mps), maxf(0.0, at.y - s.at.y - 0.11) * 6.14)
		var dv := clampf(speed + p.linear_velocity.y, 0.0, float(cfg.force_hz) * dt * Tuning.f("combo.payload_share"))
		p.apply_central_impulse(Vector3.DOWN * dv * p.mass)


func _disperse(at: Vector3, r: float) -> void:
	for id: int in pins.keys():
		var s: Dictionary = pins[id]
		if is_instance_valid(s.p) and (s.p.global_position.distance_to(at) < r + 0.2 or s.at.distance_to(at) < r + 0.24):
			_release(id)
			note("rescued", id)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school == "levitation" and not retired:
		_disperse(at, r)


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	_disperse(at, r)
	for q: Dictionary in marks.duplicate():
		if (at - (q.at as Vector3)).slide(UP).length() < r + 0.18 and absf(at.y - q.at.y) < float(cfg.drop_m):
			marks.erase(q)
			note("broken", q.at)
	for q: Dictionary in fields.duplicate():
		if at.distance_to(q.at) < r + 0.29:
			finish(q)


func busy() -> bool:
	return super() or not pins.is_empty()


func retire() -> void:
	for id: int in pins.keys():
		_release(id)
	super()


func paint(out: Array) -> void:
	Hand.seals(self, out)
	for q: Dictionary in marks:
		Hand.sign_at(self, q, out)
	for q: Dictionary in fields:
		Hand.palm(out, q.at + UP * 0.057, q.axis, 0.81, 0.0, true)
		if spec.form in ["wall", "raise"]:
			var h := 0.18 + 0.27 * (0.5 + 0.5 * sin(age * 4.2))
			Hand.palm(out, q.at + UP * h, q.axis, 0.72, 0.74)
	for s: Dictionary in pins.values():
		if is_instance_valid(s.p):
			Hand.palm(out, s.p.global_position + UP * 0.21, flat_aim(), 0.49, 0.54)


func glows() -> Array:
	var lights := super()
	for light: Dictionary in lights:
		light.c = Hand.LILAC
	return lights
