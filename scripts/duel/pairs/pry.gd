extends "res://scripts/duel/pairs/force_order.gd"
## An opening hand, not a throw. The enemy loses their actual wand at
## their feet. A teammate keeps both hands and only loses hostile grips.
const Open := preload("res://scripts/duel/pairs/pry_grips.gd")
const Recall := preload("res://scripts/duel/pairs/iron_skid.gd")
var drops := {}
var _fend := {}
var _grip_at := 0.0


func stations(_at: Vector3) -> void:
	help(source)


func help(f: Fighter) -> bool:
	var count := Open.free_person(self, f)
	if count <= 0:
		return false
	note("rescued", f)
	note("grips", count)
	cue("hand_open", f.torso.global_position)
	return true


func answer(h: HitEvent, p: VoxelPart) -> void:
	if h.has_meta(&"attacking_creature") and _fend.is_empty():
		_fend = coat_hit(h, p.global_position)


func _mantle() -> void:
	if coat <= 0.0:
		return
	if not _fend.is_empty():
		var hit := _fend
		_fend = {}
		for f: Fighter in others():
			if not f is Creature or not coat_from(f, hit) or not _allowed(f):
				continue
			var p := brushes(f, hit.at, float(cfg.coat_m))
			if not _live(p):
				break
			var point := p.to_global(p.to_local(hit.at).clamp(-p.half_ext, p.half_ext))
			if sees(hit.at, point) and point.distance_to(hit.at) <= float(cfg.coat_m):
				coat = 0.0
				_touch(f, p, point, point - (hit.at as Vector3), 0.59)
				note("rebutted", f)
			break
	if coat <= 0.0 or (age < _grip_at and not is_instance_valid(source.grabbed_by)):
		return
	_grip_at = age + float(cfg.scan_s)
	if help(source):
		coat = 0.0
		_open(source.torso.global_position, flat_aim())


func _beast(a: Creature) -> void:
	if a.reactor().guarded() or float(home.room.yields(a)) <= 0.0:
		return
	var span := float(cfg.creature_s) * float(home.room.dazes(a))
	if span <= 0.0 or not RuneTrap.claim_control(a, span):
		return
	if Open.leech(a, source):
		note("unlatched", a)
	Open.leave(self, a)
	a.stagger = maxf(a.stagger, span)
	note("flinch", a)


func _fallen(f: Fighter, side: String, w: Weapon) -> bool:
	if f.fixed_hand[side] or not is_instance_valid(w) or w.holder != f or w.freeze:
		return false
	if f.release(side) != w:
		return false
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO
	note("loose", w)
	return true


func deliver(f: Fighter, _p: VoxelPart) -> void:
	if f is Creature:
		_beast(f)
		return
	var pen: Caster = home.room.hand(f.slot)
	if not is_instance_valid(pen) or pen.wizard.f != f or not is_instance_valid(pen.input):
		return
	var hand := pen.input.dominant_hand
	var side := CastBody.side_of(hand)
	var wand: Weapon = pen.wizard._wand
	var held: Weapon = f.weapons.get(side)
	var can_drop: bool = is_instance_valid(wand) and held == wand and not f.fixed_hand[side] and wand.holder == f and not wand.freeze
	var cargo := []
	for s: String in ["R", "L"]:
		var w: Weapon = f.weapons.get(s)
		if is_instance_valid(w) and w != wand and w.holder == f and not f.fixed_hand[s] and not w.freeze:
			cargo.append([s, w])
	var floor_at := Vector3.INF
	if can_drop:
		floor_at = ground(wand.global_position, 5.0)
		can_drop = floor_at.is_finite() and sees(wand.global_position, floor_at + UP * 0.073)
	if not can_drop and cargo.is_empty() and not f.holding is Dictionary:
		note("safe_hand", f)
		return
	var pickup := Tuning.f("combo.pry.pickup_s")
	var lease := float(cfg.hold_s) if spec.form == "beam" and can_drop else pickup
	if Knockback.guarded(f) or not RuneTrap.claim_control(f, lease):
		note("immune", f)
		return
	if Open.leave(self, f):
		note("let_go", f)
	for item: Array in cargo:
		_fallen(f, item[0], item[1])
	if not can_drop:
		return
	var saved := {"layer": wand.collision_layer, "mask": wand.collision_mask}
	var tr := wand.global_transform
	if not _fallen(f, side, wand):
		return
	pen.lost_wand(hand)
	wand.freeze = true
	wand.collision_layer = 0
	wand.collision_mask = 0
	drops[f.get_instance_id()] = {"id": f.get_instance_id(), "f": f, "side": side, "w": wand, "saved": saved, "start": tr,
		"at": floor_at + UP * 0.053, "born": age, "end": age + pickup, "cap": age + lease, "clacked": false}
	note("dropped", wand)
	cue("hand_open", tr.origin)


func sustain(f: Fighter, dt: float) -> void:
	var q: Dictionary = drops.get(f.get_instance_id(), {})
	if q.is_empty() or age >= float(q.end):
		return
	q.end = minf(float(q.cap), float(q.end) + dt)
	if not told.has("held_open"):
		note("held_open", f)


func _release(q: Dictionary) -> void:
	drops.erase(q.id)
	if Recall.retrieve(q) and is_instance_valid(q.w) and is_instance_valid(q.f) and q.w.holder == q.f:
		note("recovered", q.w)
	else:
		# No viable hands left. The original becomes ordinary loose matter.
		note("loose", q.w)


func _falling(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.w) or is_instance_valid(q.w.holder) or age >= float(q.end):
		_release(q)
		return
	var u := clampf((age - float(q.born)) / float(cfg.fall_s), 0.0, 1.0)
	var tr: Transform3D = q.start
	var flat := Basis(flat_aim().cross(UP), PI * 0.5)
	var point := tr.origin.lerp(q.at, u * u)
	q.w.global_transform = Transform3D(tr.basis.orthonormalized().slerp(flat, u), point)
	if u >= 1.0 and not q.clacked:
		q.clacked = true
		cue("brand_clang", q.at)
		note("clack", q.at)


func advance(_dt: float) -> void:
	_mantle()
	for q: Dictionary in drops.values():
		_falling(q)


func active() -> bool:
	return not drops.is_empty()


func cancel_at(at: Vector3, r: float, _school: String) -> void:
	if is_instance_valid(source) and coat > 0.0 and brushes(source, at, r) != null:
		coat = 0.0
		note("swallowed", at)
	for q: Dictionary in drops.values():
		if is_instance_valid(q.w) and ((q.w.global_position as Vector3).distance_to(at) <= r or (is_instance_valid(q.f) and brushes(q.f, at, r) != null)):
			_release(q)
			note("swallowed", at)


func clear_objects() -> void:
	for q: Dictionary in drops.values():
		_release(q)
	_fend.clear()


func picture(out: Array, t: float) -> void:
	for q: Dictionary in drops.values():
		if is_instance_valid(q.w):
			Art.cradle(out, q.w.global_position, t)
	if coat > 0.0 and is_instance_valid(source) and _live(source.torso):
		for i in 3:
			var d := flat_aim().rotated(UP, TAU * i / 3.0 + 0.21 * sin(t))
			Art.palm(out, source.torso.global_position + d * 0.35, d, 0.34, 0.2)
