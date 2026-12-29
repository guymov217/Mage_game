extends "res://scripts/duel/pairs/pair_forms.gd"
## Open Grave. The spear marks a fixed mouth. Step out before the fingers
## close. The lit exit never changes after a player has seen it.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Art := preload("res://scripts/duel/pairs/open_grave_art.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
## The ordinary duel summon budget evicts direct children in age order.
class Mouth extends Node:
	var cast: Node
	func retire() -> void:
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		queue_free()
		if is_instance_valid(cast) and not cast.is_queued_for_deletion():
			cast._evict(self)


var graves := []
var posts := []
var jet := {}
var marker := Vector3.INF
var _seen := {}
var _reply := -1
var _check := 0.0
var _sample := 0.0


func release_look() -> Dictionary:
	return {"chunks": Art.BONES, "sparks": [Art.EMERALD, Art.TEAL], "light": Art.TEAL, "n": 15}


func busy() -> bool:
	return not graves.is_empty() or not posts.is_empty() or marker.is_finite() or _reply >= 0


## Each pair of hands belongs to one linked entrance and exit. Other
## necromancy summons by this caster share the two live slots.
func _free_slot() -> bool:
	if not is_instance_valid(source):
		return false
	if duel == null:
		return home.room.d.projectiles.summon_space()
	var cap := Tuning.i("duel.max_summons")
	for child: Node in court.get_children():
		if child.get_meta(&"raised_by", -1) == source.get_instance_id() and not child.is_queued_for_deletion():
			cap -= 1
	return cap > 0


func _evict(slot: Node) -> void:
	for g: Dictionary in graves:
		if g.get("slot") == slot:
			_close(g, "evicted")
			return


func _free_mouth(g: Dictionary) -> void:
	if is_instance_valid(g.get("slot")) and not g.slot.is_queued_for_deletion():
		g.slot.cast = null
		g.slot.retire()


func _exit_tree() -> void:
	for g: Dictionary in graves:
		_free_mouth(g)
	super()


func bolt() -> void:
	_spear(ev.aim_dir, 1.0)


func burst() -> void:
	for i in [-1, 0, 1]:
		_spear(ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.burst_deg))), 1.0 / 3.0)


func _spear(dir: Vector3, k: float) -> void:
	var p := throw_body("necromancy", budget * k, _arrive.bind(k), Art.spear, ev.tip, dir, by_size("speed_mps"))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	cue("bone_click", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or hit.get("curtain", false) or not hit.get("first", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f == null:
		splash(hit.at, hit.normal, 11, 2.36, 0.068, Art.BONES)
		note("screen", hit.at)
		return
	_mark(f, hit.part, hit.at, hit.dir, k)


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	for base: Vector3 in row(int(cfg.wall_n), spec.radius_m):
		if sees(at + UP * 0.19, base + UP * 0.19):
			posts.append(base)
	lasting = not posts.is_empty()
	cue("bone_click", at)


func nova() -> void:
	var at := source.torso.global_position
	for target: Array in near(at, maxf(float(cfg.nova_m), spec.radius_m)):
		_reach(target[0], at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func raise() -> void:
	marker = spot_ahead()
	if marker.is_finite():
		lasting = true
		cue("hand_out", marker)


func imbue() -> void:
	set_coat(_shed)
	cue("bone_click", feet_point())


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	# No queue writes from the landed signal. A ranged hit shakes loose
	# a few phalanges but cannot mark its owner across the arena.
	_reply = h.caster_id
	splash(p.global_position, -h.velocity.normalized(), 7, 1.68, 0.045, Art.BONES)
	note("shed", p)


func _grabber() -> Fighter:
	for g: Node in get_tree().get_nodes_in_group("pair_grips"):
		if not g.done and g.f == source:
			var owner_cast := g.get_parent()
			if is_instance_valid(owner_cast) and is_instance_valid(owner_cast.source) and owner_cast.source != source:
				return owner_cast.source
	var spells := court.get_node_or_null("DuelSpells")
	if spells != null:
		for mix in spells.get_children():
			if mix is Mix and is_instance_valid(mix.source) and mix.source != source:
				for g: Dictionary in mix.grips:
					if g.f == source and float(g.end) > float(mix.age):
						return mix.source
	if is_instance_valid(court.knock):
		for g: Dictionary in court.knock.grips:
			if g.f == source and g.has("thrower"):
				_reply = int(g.thrower)
				for f: Fighter in others():
					if f.slot == _reply:
						return f
	if _reply >= 0:
		for f: Fighter in others():
			if f.slot == _reply and flat_gap(f, source.torso.global_position) < float(cfg.grab_m):
				return f
	return null


func _reach(f: Fighter, from: Vector3) -> void:
	if not home.can_hit(f) or _seen.has(f.get_instance_id()):
		return
	var p := leg(f)
	if p == null:
		return
	var at := p.global_position
	if sees(from, at):
		_mark(f, p, at, (at - from).slide(UP), 1.0)


func _mark(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not home.can_hit(f) or f == source or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return
	if not is_instance_valid(p) or p.severed or p.missing or _seen.has(f.get_instance_id()):
		return
	dir = flat_aim() if dir.is_zero_approx() else dir.normalized()
	if spec.form in ["beam", "bolt", "burst"] and warded(f, dir, at, "necromancy"):
		return
	_seen[f.get_instance_id()] = true
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k) * k, "necromancy", "stab")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	var power := clampf(sqrt(k * spec.power), 0.55, 1.0)
	eats(h, float(cfg.groove_m) * power)
	var away := dir.slide(UP).normalized()
	if away.is_zero_approx():
		away = flat_aim()
	var speed := float(cfg.recoil_mps) * power / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, away, speed, Art.handprint(), "necromancy")
	note("marked", f)
	var base := ground(f.torso.global_position)
	if not base.is_finite() or not _eligible(f) or not sees(f.torso.global_position, base + UP * 0.14):
		return
	var exit := Path.opens(self, f, base)
	if exit.is_empty():
		note("blocked", base)
		return
	var g := {"f": f, "base": base, "to": exit.at, "rise": exit.rise, "bone": exit.bone, "stage": "wait",
		"born": age, "until": age + float(cfg.warn_s) * 3.0, "hook": null, "k": k, "passes": 0}
	graves.append(g)
	if _free_slot():
		_warn(g)


func _warn(g: Dictionary) -> void:
	if Hands.buried(self, g.base) or Hands.buried(self, g.to):
		_close(g, "dust")
		return
	var slot := Mouth.new()
	slot.cast = self
	slot.set_meta(&"raised_by", source.get_instance_id())
	court.add_child(slot)
	g.slot = slot
	if duel == null:
		home.room.d.projectiles.register_summon(slot)
	g.stage = "warn"
	g.born = age
	g.until = age + float(cfg.warn_s)
	note("warn", g.base)
	note("empty" if g.bone.is_empty() else "grave", g.to)
	cue("hand_out", g.base)


func _eligible(f: Fighter) -> bool:
	if not home.can_hit(f) or f.in_air() or DuelDodge.passing(f) or Knockback.guarded(f) or home.room.yields(f) <= 0.0:
		return false
	if f is Creature:
		return not (f as Creature).boss and afloat(f).is_empty()
	return f.state == "stand" and f.jump_t <= 0.0 and f.holding == null and not is_instance_valid(f.grabbed_by) and "step" not in RuneTrap.takes(f)


func _cross(g: Dictionary) -> void:
	var f: Fighter = g.f
	if int(g.passes) >= int(cfg.pass_limit) or not Path.available(self, g):
		_close(g, "blocked")
		return
	var ankle := leg(f)
	if ankle == null:
		_close(g, "escaped")
		return
	var empty: bool = g.bone.is_empty()
	var span := float(cfg.fall_s if empty else cfg.hold_s) * float(home.room.dazes(f))
	if not RuneTrap.claim_control(f, span):
		_close(g, "immune")
		return
	g.passes += 1
	Path.move(self, g)
	g.born = age
	g.stage = "drop" if empty else "hold"
	g.until = age + span
	if not empty:
		# Exactly one shared claim above, including the move. Never ask
		# hold() to claim the same fighter again at the exit.
		var grip := Grip.new()
		grip.setup(self, f, g.to, span, {"strands": 1, "colors": Art.BONES, "width_m": 0.046, "wrap_s": 0.11})
		g.hook = grip
		add_child(grip)
	var way := Vector3.DOWN if empty else (UP * 0.67 + (g.to - g.base as Vector3).slide(UP).normalized()).normalized()
	var hit := blow(f, ankle, ankle.global_position, way, budget * float(cfg.drag_k) * float(g.k), "space", "blunt")
	if hit != null:
		hit.set_meta(&"bone_safe", true)
		hit.set_meta(&"school_trial", true)
		note("ankle", ankle.part_name)
	cue("hand_close", g.to)
	note("drop" if empty else "pass", g.to)


func _close(g: Dictionary, reason: String) -> void:
	if is_instance_valid(g.hook) and not g.hook.done:
		g.hook.release(reason)
	_free_mouth(g)
	graves.erase(g)
	if reason != "time":
		note(reason, g.base)
		cue("hand_open", g.base)
		splash(g.base, UP, 14, 2.36, 0.065, Art.BONES)


func _tick(g: Dictionary) -> void:
	if not is_instance_valid(g.f) or not home.can_hit(g.f):
		_close(g, "gone")
		return
	if g.stage in ["drop", "hold"]:
		if age >= float(g.until) or (is_instance_valid(g.hook) and g.hook.done):
			_close(g, "time")
		return
	if not _eligible(g.f) or flat_gap(g.f, g.base) > float(cfg.mouth_m):
		_close(g, "escaped")
		return
	if not g.bone.is_empty():
		var at := Hands.position(g.bone)
		if not at.is_finite() or at.distance_to(g.bone.at) > float(cfg.anchor_shift_m):
			_close(g, "cleared")
			return
	if g.stage == "wait":
		if age >= float(g.until):
			_close(g, "full")
		elif _free_slot():
			_warn(g)
	elif age >= float(g.until):
		_cross(g)


func _scan() -> void:
	if marker.is_finite():
		var target: Fighter
		var r := float(cfg.raise_m)
		for f: Fighter in others():
			var gap := flat_gap(f, marker)
			if gap < r and sees(marker + UP * 0.2, skin_at(f, marker)) and (f is Creature or not friend(f)):
				r = gap
				target = f
		if target != null:
			_reach(target, marker + UP * 0.2)
			if _seen.has(target.get_instance_id()):
				marker = Vector3.INF
	if not posts.is_empty():
		for f: Fighter in others():
			for base: Vector3 in posts:
				if flat_gap(f, base) <= float(cfg.wall_m) and absf(f.torso.global_position.y - base.y) < 2.8:
					_reach(f, base + UP * 0.22)
					break
	if coat > 0.0:
		var f := _grabber()
		_reply = -1
		if f != null and home.can_hit(f):
			_reach(f, source.torso.global_position)
			if _seen.has(f.get_instance_id()):
				coat = 0.0
				note("burst_coat", f)
	else:
		_reply = -1


func work(dt: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	jet = stream(dt)
	if not jet.is_empty() and age >= _sample:
		_sample = age + float(cfg.sample_s)
		var f: Fighter = jet.hit.get("fighter")
		if f != null:
			_mark(f, jet.hit.part, jet.to, jet.dir, 1.0)
	var stepper := sprung()
	if stepper != null:
		_reach(stepper, trap.at + UP * 0.15)
		if _seen.has(stepper.get_instance_id()):
			trap.clear()
	if age >= spec.duration_s:
		posts.clear()
		marker = Vector3.INF
	if age >= _check or _reply >= 0:
		_check = age + float(cfg.check_s)
		_scan()
	for g: Dictionary in graves.duplicate():
		_tick(g)


func _unmake(at: Vector3, r: float, why: String) -> void:
	if retired:
		return
	for g: Dictionary in graves.duplicate():
		var near_in: bool = at.distance_to(g.base) <= r + float(cfg.mouth_m) and sees(at + UP * 0.08, g.base + UP * 0.08)
		var near_out: bool = at.distance_to(g.to) <= r + float(cfg.mouth_m) and sees(at + UP * 0.08, g.to + UP * 0.08)
		if near_in or near_out:
			_close(g, why)
	if not trap.is_empty() and at.distance_to(trap.at) < r + float(trap.r):
		trap.clear()
	if marker.is_finite() and at.distance_to(marker) <= r + 0.5:
		marker = Vector3.INF
	posts = posts.filter(func(p): return p.distance_to(at) > r + 0.56)
	if coat > 0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(at) <= r:
		coat = 0.0


func arcane(at: Vector3, r: float) -> void:
	_unmake(at, r, "closed")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school not in ["life", "fire"]:
		return
	if school == "life":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and at.distance_to(p.pos) <= r and sees(at, p.pos):
				p.state = SolidPieces.GONE
				note("dust", p.pos)
	for g: Dictionary in graves.duplicate():
		if g.bone.is_empty():
			continue
		var p := Hands.position(g.bone)
		if p.is_finite() and at.distance_to(p) <= r and sees(at, p) and Hands.spend(g.bone):
			_close(g, "cleared")
	if school == "life":
		_unmake(at, r, "dust")


func hazard(at: Vector3) -> Vector3:
	for g: Dictionary in graves:
		if g.stage == "warn" and near_flat(g.base, at, float(cfg.mouth_m)):
			return g.base
	for base: Vector3 in posts:
		if near_flat(base, at, float(cfg.wall_m)):
			return base
	if marker.is_finite() and near_flat(marker, at, float(cfg.raise_m)):
		return marker
	return Vector3.INF


func retire() -> void:
	super()
	for g: Dictionary in graves.duplicate():
		_close(g, "time")
	posts.clear()
	marker = Vector3.INF
	trap.clear()
	coat = 0.0
	_reply = -1
	held = -1.0
	jet.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Art.paint(self, out)
