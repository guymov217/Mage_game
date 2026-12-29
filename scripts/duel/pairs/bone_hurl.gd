extends "res://scripts/duel/pairs/pair_forms.gd"
## The hand and the wrestler share only delivery, collision and the
## ordinary summoned body. Each order owns its control and release.
const Walker := preload("res://scripts/duel/pairs/rib_walker.gd")
const Frame := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Art := preload("res://scripts/duel/pairs/hurl_art.gd")
var jet := {}
var frames := []
var posts := []
var prints := []
var controls := 0
var _scan := 0.0
var _open := false
var _answer := {}


func start() -> void:
	lasting = true
	court.solid.contacted.connect(_contact)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.BONES, "sparks": Art.PALM, "light": Art.PALM[1], "n": 13}


func eligible(f: Fighter) -> bool:
	return is_instance_valid(f) and home.can_hit(f) and not DuelDodge.passing(f) \
			and (f is Creature or not friend(f)) and not blocked.has(f.get_instance_id())


func assemble(stock: Dictionary, at: Vector3, way: Vector3, hovering: bool, health_k: float) -> Dictionary:
	if stock.is_empty() or not at.is_finite() or not is_instance_valid(source) or Hands.buried(self, at):
		return {}
	if duel == null:
		if not home.room.d.projectiles.summon_space():
			return {}
	else:
		var left := Tuning.i("duel.max_summons")
		for child: Node in court.get_children():
			if child.get_meta(&"raised_by", -1) == source.get_instance_id() and not child.is_queued_for_deletion():
				left -= 1
		if left <= 0:
			return {}
	var w := Walker.new()
	if (not hovering and not w.can_stand(self, at)) or not Hands.spend(stock):
		w.free()
		return {}
	w.wake(self, at, way, stock.at, Tuning.f("necromancy.skeleton_J") * health_k)
	if hovering:
		w.air = true
		w.collision_layer = 0
		w.collision_mask = 0
	if duel == null:
		home.room.d.projectiles.register_summon(w)
	var e := {"w": w, "mode": "held" if hovering else "walk", "piece": null, "victim": null,
		"cool": age + float(cfg.rise_s), "swings": 0, "wind": 0.0, "target": null}
	frames.append(e)
	note("gathered", stock.at)
	cue("bone_click", at)
	return e


# A CharacterBody3D receives no rigid-body impulse from SolidPieces.
# Use the incoming momentum for both walker damage and stagger.
func walker_impact(p: SolidPieces.Piece, hit: Dictionary) -> float:
	return maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0)))


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or p.ward_hit or p in thrown:
		return
	for e: Dictionary in frames.duplicate():
		var w: Walker = e.w
		if not is_instance_valid(w):
			continue
		if hit.get("collider") != w and (e.mode != "pin" or w.gap(hit.at) > p.radius + 0.13):
			continue
		w.hp -= walker_impact(p, hit)
		note("rattled")
		if p.school == "life" or w.hp <= 0.0:
			w.retire()


func dismiss(w: Walker) -> void:
	for e: Dictionary in frames.duplicate():
		if e.w == w:
			dropped(e)
			frames.erase(e)
			if not retired:
				splash(w.global_position + UP, UP, 14, 2.44, 0.075, Art.BONES)
				note("shattered", w.global_position)
			return


func dropped(_e: Dictionary) -> void: pass
func opening() -> void: pass
func tick(_dt: float) -> void: pass
func actor(_e: Dictionary, _dt: float) -> void: pass
func more() -> bool: return false
func counter(_school: String, _at: Vector3, _r: float) -> void: pass
func reach(_f: Fighter, _p: VoxelPart, _at: Vector3, _way: Vector3, _e: Dictionary) -> void: pass


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school not in ["arcane", "life"]:
		return
	counter(school, at, r)
	if school == "life":
		for e: Dictionary in frames.duplicate():
			var w: Walker = e.w
			if is_instance_valid(w) and w.gap(at) <= r and w.clear_to(at):
				note("dust", at)
				w.retire()


func _shot(way: Vector3, look: Callable, e := {}) -> void:
	var k := 1.0 / 3.0 if spec.form == "burst" else 1.0
	var p := throw_body(spec.subject, budget * k, _land, look, ev.tip, way, float(cfg.strike_mps))
	if p == null:
		if not e.is_empty():
			e.w.retire()
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.g = 0.0
	if not e.is_empty():
		e.mode = "flight"
		e.piece = p


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	# Match by projectile identity. Binding the whole frame into the
	# projectile callback would retain both after a miss or cancellation.
	var e := {}
	for frame: Dictionary in frames:
		if frame.piece == p:
			e = frame
			break
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif is_instance_valid(hit.get("fighter")):
		reach(hit.fighter, hit.part, hit.at, hit.dir, e if e in frames else {})
	else:
		note("cover")
	if e in frames and e.mode == "flight":
		e.w.retire()


func _pulse(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, school: String, speed: float, again := false) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.severed or p.missing:
		return false
	if not again and struck.has(f.get_instance_id()):
		return false
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	if warded(f, way, at, spec.subject):
		return false
	var h := blow(f, p, at, way, budget * k, "necromancy" if f is Creature else school)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	var power := clampf(sqrt(spec.power), 0.72, 1.0)
	eats(h, float(cfg.bite_m) * power * minf(1.0, sqrt(k / float(cfg.hit_k))))
	# Wound school stays on the hit. Recoil must never start the ordinary telekinetic grip.
	var side := way.slide(UP).normalized()
	pay_off(f, flat_aim() if side.is_zero_approx() else side, speed * power / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.print_of(), "necromancy")
	prints.append({"at": at, "dir": way, "t": age})
	cue("hand_close", at)
	return true


func _reserve(f: Fighter, duration: float) -> bool:
	if controls >= Tuning.i("combo.summon_control_hits") or not eligible(f) or Knockback.guarded(f) or home.room.yields(f) <= 0.0:
		return false
	if f is Creature:
		if (f as Creature).boss or (f as Creature).reactor().guarded():
			return false
	elif f.state != "stand" or f.in_air() or is_instance_valid(f.grabbed_by) or f.holding != null:
		return false
	if not RuneTrap.claim_control(f, duration):
		return false
	controls += 1
	return true


func _trap() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.32):
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	coat = 0.0
	_answer = coat_hit(h, p.global_position)
	note("shed")


func _wall() -> void:
	_scan = float(cfg.arm_s)
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		if sees(ev.tip, foot + UP):
			posts.append(foot)


func _nearby(at: Vector3, r: float, limit: int, reply := {}) -> void:
	var targets := near(at, r)
	targets.sort_custom(func(a, b): return a[1] < b[1])
	for row_: Array in targets:
		var f: Fighter = row_[0]
		# A pulse can seek the nearest bodies. An Imbue answers its attacker alone.
		if not reply.is_empty() and not coat_from(f, reply):
			continue
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var p: VoxelPart = row_[2]
		var lip := skin_at(f, at)
		var way := at.direction_to(lip)
		reach(f, p, lip, flat_aim() if spec.form == "wall" else way, {})
		limit -= 1
		if limit <= 0:
			break

func _walk(e: Dictionary, dt: float) -> Fighter:
	var w: Walker = e.w
	var target: Fighter = e.target if is_instance_valid(e.target) else null
	if age < float(e.cool):
		w.recover_hand(dt)
		w.fist = move_toward(w.fist, 0.0, dt * 5.2)
		return null
	if float(e.wind) > 0.0:
		w.fist = 1.0 - clampf((float(e.wind) - age) / float(cfg.telegraph_s), 0.0, 1.0)
		var touch := w.swing_hand(w.fist)
		if not touch.is_empty() and eligible(target) and touch.part.fighter == target:
			e["grip"] = touch
			e.wind = 0.0
			e.target = null
			return target
		if age < float(e.wind):
			return null
		e.wind = 0.0
		e.target = null
		e.cool = age + float(cfg.telegraph_s)
		note("miss")
		return null
	var best := float(cfg.notice_m)
	for f: Fighter in others():
		if not eligible(f):
			continue
		# Do not waste the follow-up on an opponent still protected by
		# the get-up animation after a pin.
		if not f is Creature and f.state == "rising":
			continue
		var gap := flat_gap(f, w.global_position)
		if gap < float(cfg.notice_m) and preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, source, target, gap, best) and w.clear_to(skin_at(f, w.global_position + UP)):
			best = gap
			target = f
	if not is_instance_valid(target):
		return null
	var to := skin_at(target, w.global_position + UP) - w.global_position
	if to.slide(UP).length() > 0.02:
		w.face = to.slide(UP).normalized()
	if best < float(cfg.swing_m):
		w.wind_hand(to + w.global_position,float(cfg.swing_m),1.0)
		e.target = target
		e.wind = age + float(cfg.telegraph_s)
		cue("bone_click", w.global_position + UP)
	else:
		var delta := w.face * float(cfg.walk_mps) * dt
		var pos := w.global_position
		var next := w.floor_at(pos + delta)
		if next.is_finite() and absf(next.y - pos.y) < 0.19:
			w.move_and_collide(next - pos)
			w.stride += w.global_position.distance_to(pos) * 6.78
	return null


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if _open:
		_open = false
		opening()
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and jet.hit.get("fighter") != null:
			reach(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, {})
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_answer = coat_grab(source.grabbed_by, source.torso.global_position)
		if not _answer.is_empty():
			coat = 0.0
			note("shed")
	if not _answer.is_empty():
		var reply := _answer
		_answer = {}
		_nearby(reply.at, float(cfg.coat_m), 1, reply)
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var from: Vector3 = trap.at + UP * 0.17
			trap.clear()
			if sees(from, skin_at(f, from)):
				var part := brushes(f, from, 4.0) if f is Creature else leg(f)
				if is_instance_valid(part):
					reach(f, part, skin_at(f, from) if f is Creature else part.global_position, flat_aim(), {})
	if age >= float(cfg.wall_s):
		posts.clear()
	elif age >= _scan:
		_scan = age + float(cfg.scan_s)
		for foot: Vector3 in posts:
			_nearby(foot + UP, float(cfg.wall_m), 1)
	for e: Dictionary in frames.duplicate():
		var w: Walker = e.w
		if is_instance_valid(w) and w.step(dt):
			actor(e, dt)
	tick(dt)
	prints = prints.filter(func(p): return age - float(p.t) < 0.4)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.wall_m)):
			return foot
	for e: Dictionary in frames:
		if is_instance_valid(e.w) and near_flat(e.w.global_position, at, float(cfg.swing_m)):
			return e.w.global_position
	return Vector3.INF


func busy() -> bool:
	return _open or not _answer.is_empty() or not frames.is_empty() or not prints.is_empty() or not posts.is_empty() or more()


func retire() -> void:
	super()
	for e: Dictionary in frames.duplicate():
		if is_instance_valid(e.w):
			e.w.retire()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	_open = false
	_answer.clear()
	posts.clear()
	prints.clear()
	trap.clear()
	jet.clear()
	coat = 0.0
	held = -1.0


func _exit_tree() -> void:
	for e: Dictionary in frames.duplicate():
		if is_instance_valid(e.w):
			e.w.pair = null
			e.w.retire()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
