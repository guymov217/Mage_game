extends RefCounted
## Bind to one physical wand. A change of owner or of hand always wins.
## No input flags or charge state are changed by the hand.
const Recall := preload("res://scripts/duel/pairs/iron_skid.gd")
const Hand := preload("res://scripts/duel/pairs/iron_hand.gd")
const WARD := &"pinch_lacquer"
const FLOAT := &"pinch_transit"
var f: Fighter
var wiz: Wizard
var side := ""
var wand: Weapon
var arm: VoxelPart
var at := Vector3.INF
var last := Vector3.INF
var anchor := Vector3.INF
var until := 0.0
var loose := {}
var trims := []
var falling := false


static func wizard_of(c: Node, body: Fighter) -> Wizard:
	if body is Creature or not is_instance_valid(body):
		return null
	var h: Caster = c.home.room.hand(body.slot)
	if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f != body:
		return null
	return h.wizard


static func varnish(c: Node) -> Dictionary:
	var body: Fighter = c.source
	var w := wizard_of(c, body)
	if not is_instance_valid(w) or not is_instance_valid(w.held_wand()):
		return {}
	var sd := w.wand_side()
	var weapon := w.held_wand()
	var owners: Dictionary = body.get_meta(WARD, {})
	if not owners.has(sd):
		owners[sd] = {"previous": bool(body.fixed_hand[sd]), "casts": {}}
	owners[sd].casts[c.get_instance_id()] = true
	body.set_meta(WARD, owners)
	body.fixed_hand[sd] = true
	c.note("lacquer", weapon)
	return {"f": body, "weapon": weapon, "side": sd, "id": c.get_instance_id()}


static func uncoat(s: Dictionary) -> void:
	if s.is_empty():
		return
	if not is_instance_valid(s.f):
		s.clear()
		return
	var body: Fighter = s.f
	var owners: Dictionary = body.get_meta(WARD, {})
	if not owners.has(s.side):
		s.clear()
		return
	owners[s.side].casts.erase(s.id)
	if owners[s.side].casts.is_empty():
		body.fixed_hand[s.side] = bool(owners[s.side].previous)
		owners.erase(s.side)
	if owners.is_empty():
		body.remove_meta(WARD)
	else:
		body.set_meta(WARD, owners)
	s.clear()


func take(c: Node, body: Fighter, point: VoxelPart, power: float) -> bool:
	if Knockback.guarded(body) or body.torso.freeze or not c._eligible(body):
		return false
	f = body
	arm = point
	if not body is Creature:
		wiz = wizard_of(c, body)
		if not is_instance_valid(wiz) or body.state != "stand":
			return false
		wand = wiz.held_wand()
		side = wiz.wand_side()
		if f.has_meta(&"ord_tide_grip"):
			var brace: Variant = f.get_meta(&"ord_tide_grip")
			if is_instance_valid(brace) and brace.keeps(wiz,wand,side):
				return false
		if not is_instance_valid(wand) or wand.freeze or wand.holder != f or wiz.hauled.has(side) or f.fixed_hand[side]:
			return false
		arm = f.arm[side].fore
		at = wiz.tip()
		if not c.sees(point.global_position, at):
			return false
	else:
		at = arm.global_position
	if not is_instance_valid(arm) or arm.severed or arm.missing or arm.freeze:
		return false
	var life := Tuning.f("combo.wand_pinch.hold_s")
	var weight := clampf(sqrt(power * c.spec.power), 0.52, 1.0)
	var span := maxf(float(c.cfg.hold_floor_s), life * weight) * clampf(float(c.home.room.dazes(f)), 0.0, 1.0)
	if span <= 0.0 or not RuneTrap.claim_control(f, span):
		return false
	until = c.age + span
	anchor = at
	if wiz != null:
		wiz.hauled[side] = at
		last = at
		if c.spec.form == "burst":
			_trim(c, f.head, "brim")
			_trim(c, f.arm["L" if side == "R" else "R"].fore, "sleeve")
		c.note("pinch", wand)
	else:
		c.note("clasp", arm)
	c.cue("hand_close", at)
	return true


func _trim(c: Node, p: VoxelPart, label: String) -> void:
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze or not c.sees(c.ev.tip, p.global_position):
		return
	var mark := p.global_position + (Vector3.UP * p.half_ext.y if label == "brim" else Vector3.ZERO)
	if not c.gleam(c.ev.tip, mark):
		return
	trims.append({"part": p, "origin": p.global_position, "at": mark})
	c.note(label, mark)


func _free() -> void:
	if is_instance_valid(wiz) and wiz.hauled.get(side) == last:
		wiz.hauled.erase(side)


func _drift(c: Node) -> bool:
	if not is_instance_valid(wand) or not is_instance_valid(f) or is_instance_valid(wand.holder) or wand.freeze or wand.has_meta(FLOAT):
		return false
	if not is_instance_valid(arm) or arm.severed or arm.missing or not f.alive:
		return false
	_free()
	trims.clear()
	at = wand.tip_world()
	loose = {"f": f, "w": wand, "side": side, "saved": {"layer": wand.collision_layer, "mask": wand.collision_mask}}
	wand.set_meta(FLOAT, c.get_instance_id())
	wand.freeze = true
	wand.collision_mask = 0
	wand.collision_layer = 0
	wand.linear_velocity = Vector3.ZERO
	wand.angular_velocity = Vector3.ZERO
	c.note("floating", wand)
	return true


func _fall(c: Node) -> bool:
	if not is_instance_valid(wand) or not is_instance_valid(f) or not f.alive or is_instance_valid(wand.holder) or wand.get_meta(FLOAT, -1) != c.get_instance_id():
		return false
	if c.age < until:
		return true
	if falling:
		return false
	falling = true
	wand.collision_layer = loose.saved.layer
	wand.collision_mask = loose.saved.mask
	wand.freeze = false
	wand.sleeping = false
	until = c.age + float(c.cfg.fall_s)
	c.note("fell", wand)
	return true


func release(c: Node) -> void:
	_free()
	trims.clear()
	if not loose.is_empty() and is_instance_valid(wand) and wand.get_meta(FLOAT, -1) == c.get_instance_id():
		wand.remove_meta(FLOAT)
		if is_instance_valid(wand.holder):
			# An ordinary pickup can win the race with the fall.
			wand.collision_layer = loose.saved.layer
			wand.collision_mask = loose.saved.mask
		else:
			Recall.retrieve(loose)
		loose.clear()


func step(c: Node, dt: float) -> bool:
	var leg: Dictionary = {}
	if c.spec.form == "beam":
		if c.held >= 0.0 and is_instance_valid(f):
			leg = c.beam_legs.get(f.get_instance_id(), {})
		if leg.is_empty():
			if loose.is_empty():
				return false
			if not falling:
				until = c.age  # Release a loose wand to gravity, then use normal recovery.
	if not loose.is_empty():
		return _fall(c)
	if not is_instance_valid(f) or not c.home.can_hit(f) or not is_instance_valid(c.source) or not c.source.alive:
		return false
	if not f is Creature:
		if not is_instance_valid(wiz) or not is_instance_valid(wand) or wiz.f != f:
			return false
		if not is_instance_valid(wand.holder):
			return _drift(c)
		if wiz.held_wand() != wand or wiz.wand_side() != side or wiz.hauled.get(side) != last or f.fixed_hand[side] or f.state != "stand":
			return false
	if c.age >= until or not is_instance_valid(arm) or arm.severed or arm.missing or arm.freeze or DuelDodge.passing(f):
		return false
	var pos := arm.global_position if f is Creature else wiz.tip()
	if not leg.is_empty():
		var aim := Geometry3D.get_closest_point_to_segment(anchor, leg.a, leg.b)
		var next := at.move_toward(aim, dt * float(c.cfg.drag_mps))
		if c.sees(at, next):
			at = next
	if at.distance_to(pos) > float(c.cfg.break_m) or not c.sees(at, pos):
		return false
	if is_instance_valid(wiz):
		wiz.hauled[side] = at
		last = at
	var share := Tuning.f("combo.payload_share") * clampf(float(c.home.room.yields(f)), 0.0, 1.0)
	var target := ((at - pos) * float(c.cfg.pull_hz)).limit_length(Hand.cap(c))
	var change := (target - arm.linear_velocity).limit_length(dt * float(c.cfg.accel_mps2))
	arm.apply_central_impulse(change * arm.mass * share)
	for e: Dictionary in trims.duplicate():
		var p: VoxelPart = e.part
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze or e.origin.distance_to(p.global_position) > float(c.cfg.break_m):
			trims.erase(e)
			continue
		var toward: Vector3 = (e.origin - p.global_position) * float(c.cfg.pull_hz)
		var tug := (toward - p.linear_velocity).limit_length(dt * float(c.cfg.accel_mps2) * 0.29)
		p.apply_central_impulse(tug * p.mass * share)
	return true
