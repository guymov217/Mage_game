extends Node
## Counts what the fun plan wants to happen in a match while it is played, and how long each seat has no control of its body
## (docs/plans/fun_plan_he.md, appendix D5). It only listens and reads: no push, no random draw, nothing for the bodies to
## feel. One row per round. Used by the fun_census probe and by the bell suite. It judges nothing: that a man flew through a
## table can be counted, that somebody laughed cannot.
##
## COUNTS are raw events of the engine. A MOMENT is one of them that somebody could have seen: big enough (a nudge, a hat
## that only slips, a floor tile under a man are none), and on another player's screen: before his eyes, not behind a wall
## or in the fog, and not a speck. One throw that goes by the wall into the table is one moment with two kinds in it
## (CHAIN_S), not two.

const WINDOW_S := 10.0
const COUNTS := ["tk_bolts", "grips", "throws", "slams", "props_hit", "props_broken", "second_beats", "body_into_body",
	"bells_by_body", "bells_by_spell", "bell_victims", "pulses", "falls", "hats", "kos", "kos_by_throw", "kos_charged", "backfires", "fizzles", "casts"]
## A knockout belongs to a throw while he flies and for this long after it (the wall, the floor).
const THROW_KO_S := 1.0
const KINDS := ["hang", "wall", "furniture", "prop", "body", "second", "bell_body", "bell_launch", "hat", "backfire", "ko_throw", "ko_charged", "pulse"]
## The arena's own pulse is nobody's doing: told apart, never part of a chain and not in the sum.
const NOT_OURS := ["pulse"]
const LOOK_S := 0.8            # a moment is looked at for this long from its start
const LOOK_EVERY := 6          # physics steps between two looks
const LOOK_MIN := 4            # looks (0.2 s of them) that make it seen
const SCREEN_MIN := 0.08       # a man of 1.8 m takes at least this share of the screen's height
const ASPECT := 16.0 / 9.0
const MOVED_M := 0.5           # what a push has to do to a man, or a hat's way from his head, to be a sight
const CHAIN_S := 1.5

var duel: DuelMatch
var rows: Array = []
var row := {}
var _court: Courtyard
var _log_i := 0
var _seats: Array = []
var _open_moments: Array = []  ## {kind, slot, with, t, from, moved, need, seen: slot -> looks}
var _told: Array = []          ## the same, judged: {kind, slot, with, t, big, by: slots who saw it}
var _over := {}
var _pulse_at := -INF


static func attach(m: DuelMatch) -> Node:
	var meter := new()
	meter.name = "FunMeter"
	meter.duel = m
	meter.process_physics_priority = 30    # (after the knockback's own step)
	m.round_ended.connect(meter._close)
	m.add_child(meter)
	return meter


func _open() -> void:
	_court = duel.court
	_log_i = duel.round_log.size()
	row = {"round": duel.round_i}
	for what: String in COUNTS:
		row[what] = 0
	_seats.clear()
	_open_moments.clear()
	_told.clear()
	_pulse_at = -INF
	for s in duel.score.size():
		_seats.append({"out": [], "out_now": 0, "worst": 0, "lost": 0, "steps": 0, "down": 0, "hurt": 0, "rising": 0, "stuck": 0, "gripped": 0,
			"thrown": 0, "reeling": 0, "falls": 0, "wide": [], "wide_now": 0, "wide_worst": 0, "state": "stand", "hat": false, "alive": true, "charged": false, "throw_until": -1.0})
		var cs: Caster = duel.casters[s]
		cs.cast.connect(_cast)
		cs.fizzled.connect(func(_a, _b, _c): _add("fizzles"))
	_court.knock.pushed.connect(_pushed)
	_court.knock.impact.connect(_impact)
	_court.knock.slammed.connect(func(f: Fighter, _hit: Dictionary, who: int):
		_add("slams")
		_moment("wall", f.slot, who))


func _add(what: String, n := 1) -> void:
	if not row.is_empty():
		row[what] += n


## Why his body is not his own right now ("" when it is): gripped, thrown, rising, down, hurt (he lies because his wounds do
## not let him stand: no joke did that, and he fights on from the floor), or only reeling on his feet.
static func lost(f: Fighter, knock: Knockback) -> String:
	if knock.gripped(f):
		return "gripped"
	var fl: Dictionary = knock.flights.get(f.get_instance_id(), {})
	if not fl.is_empty() and not fl.has("landed"):
		return "thrown"
	if f.state != "stand":
		return "rising" if f.state == "rising" else ("down" if f.can_stand() else "hurt")
	return "reeling" if f.reel_t > 0.0 else ""


## Something happened to `slot` (and `with` had a part in it). `need`: how far it has to carry him to count, 0: it counts.
func _moment(kind: String, slot: int, with := -1, need := 0.0) -> void:
	if row.is_empty() or not _over.is_empty() or slot < 0 or slot >= _seats.size():
		return
	var at := _where(kind, slot)
	if at.is_finite():
		_open_moments.append({"kind": kind, "slot": slot, "with": with, "t": duel.clock, "age": 0, "from": at, "moved": 0.0, "need": need, "seen": {}})


func _where(kind: String, slot: int) -> Vector3:
	var w := duel.wizard(slot)
	if not is_instance_valid(w) or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso) or not w.f.torso.is_inside_tree():
		return Vector3.INF
	if kind == "hat" and is_instance_valid(w.hat) and is_instance_valid(w.hat.body_) and w.hat.body_.is_inside_tree():
		return w.hat.body_.global_position
	return w.f.torso.global_position


func _look() -> void:
	for e: Dictionary in _open_moments:
		var at := _where(e.kind, e.slot)
		if at.is_finite():
			# (A hat: how far from his head. A man: how far from where he was.)
			e.moved = maxf(e.moved, at.distance_to(_where("", e.slot) + Vector3.UP * 0.6 if e.kind == "hat" else e.from))
			if e.age % LOOK_EVERY == 0:
				for s in _seats.size():
					if s != int(e.slot) and _sees(s, at):
						e.seen[s] = int(e.seen.get(s, 0)) + 1
		e.age += 1
		if e.age >= LOOK_S * Engine.physics_ticks_per_second or not at.is_finite():
			_judge(e)
	_open_moments = _open_moments.filter(func(e): return not e.has("big"))


func _judge(e: Dictionary) -> void:
	e.big = float(e.moved) >= float(e.need)
	e.by = e.seen.keys().filter(func(s): return e.seen[s] >= LOOK_MIN)
	_told.append(e)


## Whether seat `s`, still playing, has what is at `at` before his eyes: in his picture, large enough, nothing solid between.
func _sees(s: int, at: Vector3) -> bool:
	var w := duel.wizard(s)
	if duel.is_out(s) or not is_instance_valid(w) or not w.f.alive or s >= duel.cams.size() or not is_instance_valid(duel.cams[s]):
		return false
	var cam: MagisterCam = duel.cams[s]
	var to := cam.global_transform.affine_inverse() * at
	var half := tan(deg_to_rad(cam.fov * 0.5))
	if to.z > -0.1 or absf(to.y / to.z) > half or absf(to.x / to.z) > half * ASPECT or 0.9 / (half * -to.z) < SCREEN_MIN:
		return false
	if _court.relics != null and _court.relics.fog > 0.0 and w.f.torso.global_position.distance_to(at) > _court.relics.fog:
		return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, at, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	return _court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _cast(ev: CastEvent) -> void:
	_add("casts")
	if ev.spec == null:
		return
	if ev.spec.backfire:
		_add("backfires")
		_moment("backfire", ev.slot, -1, MOVED_M)
	elif ev.spec.form == "bolt" and ev.spec.subject == "telekinesis":
		_add("tk_bolts")


func _pushed(f: Fighter, info: Dictionary) -> void:
	if not info.has("thrower") or f.slot >= _seats.size():
		return
	if info.get("grip", false):
		_add("grips")
		_seats[f.slot].by = int(info.thrower)
	else:
		_add("throws")
		_seats[f.slot].throw_until = duel.clock + THROW_KO_S


func _impact(f: Fighter, what: Object, _J: float) -> void:
	if what == null:
		return
	var flight: Dictionary = _court.knock.flights.get(f.get_instance_id(), {})
	var by := int(flight.get("thrower", -1))
	if flight.has("slammed"):
		_add("second_beats")
	if what is Breakable:
		var b := what as Breakable
		# (The tiles he comes down on are part of the building, and so is the wall he brushes: no prop.)
		if b.structure != null:
			return
		_add("props_hit")
		if b.broken:
			_add("props_broken")
			_moment("furniture" if b.is_in_group(&"party_furniture") else "prop", f.slot, by)
			if flight.has("slammed"):
				_moment("second", f.slot, by)
	elif what is Fighter:
		_add("body_into_body")
		_moment("body", (what as Fighter).slot, f.slot, MOVED_M)
		if flight.has("slammed"):
			_moment("second", (what as Fighter).slot, f.slot, MOVED_M)


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(duel) or duel._building or not is_instance_valid(duel.court):
		return
	if duel.court != _court:
		if not _over.is_empty():
			_finish()
		_open()
	if row.is_empty():
		return
	if not _over.is_empty():
		# (The verdict is in; what began before it is still looked at.)
		_look()
		if _open_moments.is_empty():
			_finish()
		return
	if duel.phase not in ["fight", "final_test"]:
		return
	while _log_i < duel.round_log.size():
		_read(duel.round_log[_log_i])
		_log_i += 1
	for s in _seats.size():
		_seat(s)
	_look()


func _read(e: Dictionary) -> void:
	match e.what:
		"body_bell":
			_add("bells_by_body")
			_moment("bell_body", int(e.slot), int(e.thrower))
		"party":
			_add("pulses")
			_pulse_at = duel.clock
			for s in _seats.size():
				if s != int(e.get("holder", -1)) and _on_his_feet(s):
					_moment("pulse", s, -1, MOVED_M)
		"fixture":
			if e.kind == "bell" and e.state == 1 and int(e.slot) >= 0:
				_add("bells_by_spell")
		"hazard":
			if e.kind == "bell":
				_add("bell_victims", e.victims.size())
				for s: int in e.victims:
					_moment("bell_launch", s, int(e.victims[0]), MOVED_M)    # (one toll is one moment, whoever flies)


func _on_his_feet(s: int) -> bool:
	var w := duel.wizard(s)
	return is_instance_valid(w) and is_instance_valid(w.f) and w.f.alive and w.f.state == "stand" and not duel.is_out(s)


func _seat(s: int) -> void:
	var w := duel.wizard(s)
	var q: Dictionary = _seats[s]
	if not is_instance_valid(w) or not is_instance_valid(w.f):
		return
	var f := w.f
	var knock := _court.knock
	var fl: Dictionary = knock.flights.get(f.get_instance_id(), {})
	if not fl.is_empty() and not fl.has("landed"):
		if fl.has("thrower"):
			q.throw_until = maxf(q.throw_until, duel.clock + THROW_KO_S)
	if q.alive and not f.alive:
		q.alive = false
		_add("kos")
		if duel.clock <= float(q.throw_until):
			_add("kos_by_throw")
			_moment("ko_throw", s, int(q.get("by", -1)))
		if q.charged:
			_add("kos_charged")
			_moment("ko_charged", s)
	if is_instance_valid(w.hat) and w.hat.flown and not q.hat:
		q.hat = true
		_add("hats")
		# (The arena's own pulse jolts the hats of all of them off: that one is no doing of anybody's.)
		_moment("pulse" if duel.clock - _pulse_at < 0.6 and fl.is_empty() else "hat", s, -1, 1.0)
	if not f.alive or duel.is_out(s):
		return
	var ci: CasterInput = duel.inputs[s]
	q.charged = ci != null and ci.charged()
	if f.state == "down" and q.state != "down":
		_add("falls")
		q.falls += 1
	q.state = f.state
	# He hangs by the part that was struck, his head no higher than his middle.
	var upside: bool = knock.gripped(f) and is_instance_valid(f.head) and f.head.global_position.y < f.torso.global_position.y
	q.hang = int(q.get("hang", 0)) + 1 if upside else 0
	if q.hang == 24:
		_moment("hang", s, int(q.get("by", -1)))
	var why := lost(f, knock)
	q.steps += 1
	if why != "":
		q[why] += 1
	q.stuck += int(why == "rising" and f.rise_stall > 0.0)
	var out := int(not why in ["", "reeling", "hurt"])
	q.lost += out
	q.out_now = _slide(q.out, q.out_now, out)
	q.worst = maxi(q.worst, q.out_now)
	q.wide_now = _slide(q.wide, q.wide_now, int(not why in ["", "hurt"]))
	q.wide_worst = maxi(q.wide_worst, q.wide_now)


## The sum of the last WINDOW_S of `row_` with `now` added.
func _slide(row_: Array, sum: int, now: int) -> int:
	row_.append(now)
	var size := int(WINDOW_S * Engine.physics_ticks_per_second)
	return sum + now - (int(row_[row_.size() - size - 1]) if row_.size() > size else 0)


func _close(info: Dictionary) -> void:
	if row.is_empty():
		return
	while _log_i < duel.round_log.size():
		_read(duel.round_log[_log_i])
		_log_i += 1
	for s in _seats.size():
		_seat(s)
	_over = {"time_s": info.time_s, "cause": info.cause, "winner": info.winner_slot}


func _finish() -> void:
	for e: Dictionary in _open_moments:
		_judge(e)
	_open_moments.clear()
	rows.append(report().merged(_over))
	row = {}
	_over = {}


## The moments as people had them: what follows within CHAIN_S and shares somebody with it is the same one.
## [{kinds, slots, t}], in order. Only what was big enough and was seen.
func chains() -> Array:
	var seen := _told.filter(func(e): return e.big and not e.by.is_empty() and not e.kind in NOT_OURS)
	seen.sort_custom(func(a, b): return a.t < b.t)
	var out := []
	for e: Dictionary in seen:
		var who := [e.slot, e.with].filter(func(s): return s >= 0)
		var found := {}
		for c: Dictionary in out:
			if e.t - float(c.t) <= CHAIN_S and who.any(func(s): return s in c.slots):
				found = c
		if found.is_empty():
			found = {"kinds": [], "slots": []}
			out.append(found)
		found.t = e.t
		if not e.kind in found.kinds:
			found.kinds.append(e.kind)
		for s: int in who:
			if not s in found.slots:
				found.slots.append(s)
	return out


## The running row: counts, and per seat the worst 10 s window, the total and its parts, in seconds. Reeling on his feet is
## counted apart (worst10_reel_s has it too).
func report() -> Dictionary:
	var hz := float(Engine.physics_ticks_per_second)
	var seats := []
	for q: Dictionary in _seats:
		seats.append({"worst10_s": snappedf(q.worst / hz, 0.01), "lost_s": snappedf(q.lost / hz, 0.01), "alive_s": snappedf(q.steps / hz, 0.01),
			"down_s": snappedf(q.down / hz, 0.01), "rising_s": snappedf(q.rising / hz, 0.01), "gripped_s": snappedf(q.gripped / hz, 0.01), "thrown_s": snappedf(q.thrown / hz, 0.01),
			"hurt_s": snappedf(q.hurt / hz, 0.01), "stuck_s": snappedf(q.stuck / hz, 0.01),
			"reeling_s": snappedf(q.reeling / hz, 0.01), "worst10_reel_s": snappedf(q.wide_worst / hz, 0.01), "falls": q.falls})
	# kind -> [happened, big enough, and seen by another player]
	var moments := {}
	for kind: String in KINDS:
		var of := _told.filter(func(e): return e.kind == kind)
		var big := of.filter(func(e): return e.big)
		moments[kind] = [of.size(), big.size(), big.filter(func(e): return not e.by.is_empty()).size()]
	return row.merged({"seats": seats, "moments": moments, "chains": chains().map(func(c): return "+".join(PackedStringArray(c.kinds)))})
