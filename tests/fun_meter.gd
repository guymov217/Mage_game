extends Node
## Counts the funny things of a match while it is played, and how long each seat has no control of its body
## (docs/plans/fun_plan_he.md, appendix D5). It only listens and reads: no push, no random draw, nothing for the bodies to
## feel. One row per round. Used by the fun_census probe and by the bell suite.

const WINDOW_S := 10.0
const COUNTS := ["tk_bolts", "grips", "throws", "slams", "props_hit", "props_broken", "second_beats", "body_into_body",
	"bells_by_body", "bells_by_spell", "bell_victims", "pulses", "falls", "hats", "kos", "kos_by_throw", "kos_charged", "backfires", "fizzles", "casts"]
## A knockout belongs to a throw while he flies and for this long after it (the wall, the floor).
const THROW_KO_S := 1.0

var duel: DuelMatch
var rows: Array = []
var row := {}
var _court: Courtyard
var _log_i := 0
var _seats: Array = []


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
	for s in duel.score.size():
		_seats.append({"out": [], "out_now": 0, "worst": 0, "lost": 0, "steps": 0, "down": 0, "rising": 0, "gripped": 0,
			"thrown": 0, "reeling": 0, "falls": 0, "wide": [], "wide_now": 0, "wide_worst": 0, "state": "stand", "hat": false, "alive": true, "charged": false, "throw_until": -1.0})
		var cs: Caster = duel.casters[s]
		cs.cast.connect(_cast)
		cs.fizzled.connect(func(_a, _b, _c): _add("fizzles"))
	_court.knock.pushed.connect(_pushed)
	_court.knock.impact.connect(_impact)
	_court.knock.slammed.connect(func(_f, _hit, _who): _add("slams"))


func _add(what: String, n := 1) -> void:
	if not row.is_empty():
		row[what] += n


## Why his body is not his own right now ("" when it is): gripped, thrown, rising, down, or only reeling on his feet.
static func lost(f: Fighter, knock: Knockback) -> String:
	if knock.gripped(f):
		return "gripped"
	var fl: Dictionary = knock.flights.get(f.get_instance_id(), {})
	if not fl.is_empty() and not fl.has("landed"):
		return "thrown"
	if f.state != "stand":
		return "rising" if f.state == "rising" else "down"
	return "reeling" if f.reel_t > 0.0 else ""


func _cast(ev: CastEvent) -> void:
	_add("casts")
	if ev.spec == null:
		return
	if ev.spec.backfire:
		_add("backfires")
	elif ev.spec.form == "bolt" and ev.spec.subject == "telekinesis":
		_add("tk_bolts")


func _pushed(f: Fighter, info: Dictionary) -> void:
	if not info.has("thrower") or f.slot >= _seats.size():
		return
	if info.get("grip", false):
		_add("grips")
	else:
		_add("throws")
		_seats[f.slot].throw_until = duel.clock + THROW_KO_S


func _impact(f: Fighter, what: Object, _J: float) -> void:
	if what == null:
		return
	var flight: Dictionary = _court.knock.flights.get(f.get_instance_id(), {})
	if flight.has("slammed"):
		_add("second_beats")
	if what is Breakable:
		_add("props_hit")
		if (what as Breakable).broken:
			_add("props_broken")
	elif what is Fighter:
		_add("body_into_body")


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(duel) or duel._building or not is_instance_valid(duel.court):
		return
	if duel.court != _court:
		_open()
	if duel.phase not in ["fight", "final_test"]:
		return
	while _log_i < duel.round_log.size():
		_read(duel.round_log[_log_i])
		_log_i += 1
	for s in _seats.size():
		_seat(s)


func _read(e: Dictionary) -> void:
	match e.what:
		"body_bell": _add("bells_by_body")
		"party": _add("pulses")
		"fixture":
			if e.kind == "bell" and e.state == 1 and int(e.slot) >= 0:
				_add("bells_by_spell")
		"hazard":
			if e.kind == "bell":
				_add("bell_victims", e.victims.size())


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
		if q.charged:
			_add("kos_charged")
	if is_instance_valid(w.hat) and w.hat.flown and not q.hat:
		q.hat = true
		_add("hats")
	if not f.alive or duel.is_out(s):
		return
	var ci: CasterInput = duel.inputs[s]
	q.charged = ci != null and ci.charged()
	if f.state == "down" and q.state != "down":
		_add("falls")
		q.falls += 1
	q.state = f.state
	var why := lost(f, knock)
	q.steps += 1
	if why != "":
		q[why] += 1
	var out := int(why != "" and why != "reeling")
	q.lost += out
	q.out_now = _slide(q.out, q.out_now, out)
	q.worst = maxi(q.worst, q.out_now)
	q.wide_now = _slide(q.wide, q.wide_now, int(why != ""))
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
	rows.append(report().merged({"time_s": info.time_s, "cause": info.cause, "winner": info.winner_slot}))
	row = {}


## The running row: counts, and per seat the worst 10 s window, the total and its parts, in seconds. Reeling on his feet is
## counted apart (worst10_reel_s has it too).
func report() -> Dictionary:
	var hz := float(Engine.physics_ticks_per_second)
	var seats := []
	for q: Dictionary in _seats:
		seats.append({"worst10_s": snappedf(q.worst / hz, 0.01), "lost_s": snappedf(q.lost / hz, 0.01), "alive_s": snappedf(q.steps / hz, 0.01),
			"down_s": snappedf(q.down / hz, 0.01), "rising_s": snappedf(q.rising / hz, 0.01), "gripped_s": snappedf(q.gripped / hz, 0.01), "thrown_s": snappedf(q.thrown / hz, 0.01),
			"reeling_s": snappedf(q.reeling / hz, 0.01), "worst10_reel_s": snappedf(q.wide_worst / hz, 0.01), "falls": q.falls})
	return row.merged({"seats": seats})
