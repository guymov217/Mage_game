extends "res://scripts/duel/pairs/pair_forms.gd"
## A floor-first mass and a sky-first mass share the aiming, receipt,
## charge and roof rules. A sky impact always resolves a fixed footprint.
const Chart := preload("res://scripts/duel/pairs/gravity_marks.gd")
var sky := false
var wet := false
var marks := []
var fields := []
var jet := {}
var _reply := {}
var _sampled := false
var _next_read := 0.0
var _count := 0
var used := {}


func start() -> void:
	sky = spec.subject == "gravity"
	wet = spec.subject == "water" or spec.payload == "water"
	lasting = true
	super()


func release_look() -> Dictionary:
	return Chart.release(spec.subject, spec.payload)


func eligible(f: Fighter, single := 0) -> bool:
	if retired or not home.can_hit(f) or f == source or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if single != 0 and single != f.get_instance_id():
		return false
	if f is Creature:
		return not _allied_summon(f)
	return not friend(f)


func mobile(f: Fighter) -> bool:
	if Knockback.guarded(f) or f.state in ["down", "rising"] or is_instance_valid(f.grabbed_by):
		return false
	return not f is Creature or (not (f as Creature).boss and not (f as Creature).reactor().guarded() and float(home.room.yields(f)) > 0.0)


func control(f: Fighter, span: float) -> float:
	var id := f.get_instance_id()
	if used.has(id) or not mobile(f) or Tuning.i("combo.zone_control_hits") < 1:
		return 0.0
	used[id] = true
	span *= clampf(float(home.room.dazes(f)), 0.0, 1.0)
	return span if span >= 0.055 and RuneTrap.claim_control(f, span) else 0.0


func _point(at: Vector3, r: float, k: float, wait := 0.0, single := 0) -> void:
	if not at.is_finite() or retired or _count >= int(cfg.damage_n):
		return
	if sky:
		if not sees(at + UP * 0.08, at + UP * float(cfg.drop_m)):
			note("roof", at)
			return
		wait = Tuning.f("combo.gravity_drop_delay_s")
	_count += 1
	var q := {"at":at, "r":r, "k":k, "single":single, "born":age, "due":age + wait,
		"frozen":false, "lifted":false, "radius":r, "t":0.0, "stock":[], "seen":{}}
	marks.append(q)
	if _count == 1:
		cue("charge_hum_rise", at)
	note("marker", at)


func bolt() -> void:
	if sky:
		var a := spot_ahead()
		if a.is_finite() and sees(ev.tip, a + UP * 0.4):
			_point(a, float(cfg.bolt_m), 1.0)
		return
	var p := throw_body(spec.subject, budget, _arrive, Chart.flight.bind(wet), ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.kind = "blunt"
		p.g = 0.0
		p.g_after = 0.0


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		var f: Fighter = hit.fighter
		_impact(f, hit.part, hit.at, hit.dir, 1.0, false)
		if blocked.has(f.get_instance_id()):
			return
	var a := ground(hit.at + hit.normal * 0.09)
	if a.is_finite() and sees(hit.at + hit.normal * 0.09, a + UP * 0.11):
		_point(a, float(cfg.bolt_m), 1.0)


func burst() -> void:
	var feet := feet_point()
	if not sky:
		if wet:
			for i: int in [0, -1, 1]:
				var eddy := ground(feet + flat_aim().rotated(UP, i * 0.68) * 1.75)
				if eddy.is_finite() and sees(feet + UP * 0.54, eddy + UP * 0.54):
					_point(eddy, 1.14, 0.8, 0.047 * absi(i))
		else:
			_point(feet, maxf(float(cfg.burst_m), 1.92), 0.81)
		return
	var mid := feet + flat_aim() * float(cfg.ring_m)
	for i: int in [0, -1, 1]:
		var a := ground(mid + flat_aim().cross(UP) * float(i) * float(cfg.fan_m))
		if a.is_finite() and sees(feet + UP * 0.54, a + UP * 0.54):
			_point(a, float(cfg.burst_m), 0.71)


func wall() -> void:
	for a: Vector3 in row(int(cfg.wall_n), float(cfg.half_m)):
		if sees(ev.tip, a + UP * 0.51):
			_point(a, float(cfg.wall_m), 0.81, float(cfg.arm_s))


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.49):
		_point(at, float(cfg.raise_m), 0.94, float(cfg.arm_s))


func nova() -> void:
	if wet and not sky:
		_point(feet_point(), 1.24, 0.87, 0.11)
		for eddy: Vector3 in ring(4, 1.27):
			_point(eddy, minf(1.28, float(cfg.nova_m)), 0.77, 0.14)
		return
	for a: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		_point(a, float(cfg.nova_m), 0.77, 0.12)


func beam() -> void:
	super()
	cue("prism_ray", ev.tip)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if _sampled or jet.is_empty():
		return
	if not sky and is_instance_valid(jet.hit.get("fighter")):
		var f: Fighter = jet.hit.fighter
		if not eligible(f) or warded(f, jet.dir, jet.to, spec.subject):
			_sampled = true
			return
	var at := ground(jet.to - jet.dir * 0.1 if not jet.hit.is_empty() else ev.lock_point)
	if not at.is_finite():
		return
	_sampled = true
	var run := (at - feet_point()).slide(UP) # walk the strip back from the first contact
	var n := mini(4, maxi(1, floori(run.length() / 1.28)))
	for i in n:
		var lane_at := ground(at - run.normalized() * 1.27 * i)
		if lane_at.is_finite() and sees(jet.from, lane_at + UP * 0.53):
			_point(lane_at, maxf(0.97, float(cfg.bolt_m)), 0.89 - float(i) * 0.07, 0.1)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.27):
		set_trap(a, maxf(float(cfg.rune_m), spec.radius_m))
		cue("rune_carve", a)


func _stepper() -> void:
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f, trap.at) > float(trap.r) or not sees(trap.at + UP * 0.17, f.torso.global_position):
			continue
		if trap.get("landing", 0) != f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return
		_point(trap.at, float(trap.r), 0.93, 0.061)
		trap.clear()
		note("sprung", f)
		return
	trap.erase("landing")


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or coat <= 0.0 or h.kind == "burn" or h.momentum() <= 0.0:
		return
	coat = 0.0
	_reply = coat_hit(h, part.global_position if is_instance_valid(part) else source.torso.global_position)
	note("shed")


func _answer() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_reply = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	if _reply.is_empty():
		return
	var a: Vector3 = _reply.at
	for f: Fighter in others():
		if not eligible(f) or not coat_from(f, _reply):
			continue
		var p := brushes(f, a, float(cfg.coat_m))
		if p != null and sees(a, p.global_position):
			var at := ground(p.global_position)
			if at.is_finite():
				_point(at, float(cfg.reach_m), 0.86, 0.05, f.get_instance_id())
		break
	_reply.clear()


func _impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter != f:
		return false
	d = flat_aim() if d.is_zero_approx() else d.normalized()
	if not sky and warded(f, d, at, spec.subject):
		return false
	var h := blow(f, p, at, d, budget * float(cfg.hit_k) * k, spec.subject)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	if wet or p == f.head or p == f.torso or spec.form in ["rune", "imbue", "beam"] or spec.size_class == RecognitionResult.Size.SMALL or k < 0.74:
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power * k), 0.65, 1.0))
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var speed := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.69, 1.0)
	pay_off(f, push, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Chart.coating(wet, frozen), spec.subject)
	note("pressure", f.get_instance_id())
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	landed(f, p, frozen)
	return true


# A Chaos Bolt or Ray can become a side gate or a fall. The visible
# approach from the wand can still meet a Ward. Resolve this for
# each actual arrival. Shared blocked IDs prevent repeat lane contacts.
func _caught_roll(q: Dictionary) -> bool:
	if spec.form not in ["bolt", "beam"] or get_meta(&"rolled_receipt", "") != "chaos+size":
		return false
	var portal := spec.subject == "space"
	if not portal and spec.subject != "gravity":
		return false
	var centre: Vector3 = q.exit if portal else q.at + UP * 2.1
	for f: Fighter in others():
		if f is Creature or not eligible(f,q.single) or struck.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var mid := f.torso.global_position
		if flat_gap(f,q.at) > float(q.r) or not sees(centre,mid):
			continue
		if portal:
			if absf(mid.y-centre.y) >= 1.83 or (mid-centre).slide(UP).length() >= Tuning.f("combo.stretch.radius_m"):
				continue
		elif absf(mid.y-float(q.at.y)) > float(cfg.drop_m) or not sees(q.at+UP*0.16,mid):
			continue
		var approach := ev.tip.direction_to(mid)
		if warded(f,approach,mid,"chaos") or (portal and warded(f,centre.direction_to(mid),mid,"chaos")):
			note("caught_roll",f.get_instance_id())
			return true
	return false


func _open(q: Dictionary) -> void:
	var a: Vector3 = q.at
	if sky:
		if q.lifted:
			suspended(q)
			return
		var support := ground(a)
		if not support.is_finite() or absf(a.y - support.y) > 0.16 or not sees(a + UP * 0.08, a + UP * float(cfg.drop_m)):
			note("roof", a)
			return
	if sky and _caught_roll(q):
		return
	q.t = age
	q["end"] = age + float(cfg.span_s)
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, a) > float(q.r):
			continue
		var centre := a + UP * (2.1 if sky else 0.72)
		var p := brushes(f, centre, float(q.r) + 1.81) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		if sky and not f is Creature:
			var shoulder := brushes(f, f.torso.global_position + UP * 0.27 + flat_aim().cross(UP) * 0.31, 0.44)
			if shoulder != null and shoulder != f.head:
				p = shoulder
		var at := p.to_global(p.to_local(centre).clamp(-p.half_ext, p.half_ext)) if f is Creature else p.global_position
		if absf(at.y - a.y) <= float(cfg.drop_m) and sees(centre, at) and sees(a + UP * 0.16, at):
			_impact(f, p, at, Vector3.DOWN if sky else at - a, q.k, q.frozen)
	note("landed", a)
	cue("impact_floor", a)
	splash(a + UP * 0.15, UP, 15, 2.67, 0.071, Chart.foam(wet), 0.61)
	if not q.frozen:
		fields.append(q)
		opened(q)


func landed(_f: Fighter, _p: VoxelPart, _frozen: bool) -> void: pass
func suspended(_q: Dictionary) -> void: pass
func opened(_q: Dictionary) -> void: pass
func refresh(_q: Dictionary, _dt: float, _read: bool) -> void: pass
func closed(_q: Dictionary) -> void: pass
func after(_dt: float) -> void: pass
func details(_out: Array) -> void: pass


func finish(q: Dictionary) -> void:
	fields.erase(q)
	q.end = age
	closed(q)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if held >= 0.0:
		_lane(dt)
	else:
		jet.clear()
	if not trap.is_empty():
		_stepper()
	if coat > 0.0 or not _reply.is_empty():
		_answer()
	for q: Dictionary in marks.duplicate():
		if age >= float(q.due):
			marks.erase(q)
			_open(q)
	var read := age >= _next_read
	if read:
		_next_read = age + float(cfg.read_s)
	for q: Dictionary in fields.duplicate():
		if age >= float(q.end):
			finish(q)
		else:
			refresh(q, dt, read)
	after(dt)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "levitation" or not sky:
		return
	for q: Dictionary in marks:
		if not q.lifted and (q.at - at).slide(UP).length() <= r + 0.37 and absf(q.at.y - at.y) <= float(cfg.drop_m):
			q.lifted = true
			q.due = age + 0.68
			note("held_up", q.at)
			cue("bubble_pop", at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for q: Dictionary in marks:
		if not q.lifted and near_flat(q.at, at, float(q.r)):
			return q.at
	for q: Dictionary in fields:
		if not sky and near_flat(q.at, at, float(q.radius)):
			return q.at
	return Vector3.INF


func busy() -> bool:
	return not marks.is_empty() or not fields.is_empty() or not _reply.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	_reply.clear()
	jet.clear()
	trap.clear()
	marks.clear()
	for q: Dictionary in fields.duplicate():
		finish(q)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func paint(out: Array) -> void:
	Chart.paint(self, out)
	details(out)


func glows() -> Array:
	var lights := []
	for q: Dictionary in marks + fields:
		lights.append({"at":q.at + UP * 0.57, "e":1.26, "r":2.3, "c":Chart.FROST if wet else Chart.SUN})
		if lights.size() >= 3:
			break
	return lights
