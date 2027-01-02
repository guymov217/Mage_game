extends Node3D
## The special physical thing of each social map: the shared part (docs/tech/map_things.md). It places the thing, keeps its one
## row of numbers (host's, in every pose), hears what sets it off, carries and frees the man it holds, holds the one limit on
## how long anybody is without control, and says which ground is dangerous. What the thing is and does is map_thing.gd's.
##   sets it off   a thrown body, always (`meet`, from Knockback's flights); a strong spell, or a second one after a first that
##                 only loosened it (`blow`, from its solid, thing_shell.gd); a dash into it (`_dashes`)
##   the limit     from the first touch to standing party.things limit_s at most, one loss of control at a time (`lost`)
## Social rooms only: made by DuelMatch for a party court, and nowhere else.
enum { READY, LOOSE, ACTIVE, SPENT }
const Thing := preload("res://scripts/ordan/maps/map_thing.gd")
const Mark := preload("res://scripts/ordan/maps/danger_mark.gd")
const Rules := preload("res://scripts/duel/party_rules.gd")
const Rise := preload("res://scripts/duel/party_rise.gd")
const DIR := "res://scripts/ordan/maps/things/"
## The kinds: the file in things/, the switch in party.fun and, by its place here, the number on the wire. Add at the end only.
const KINDS := ["fountain", "open_book", "ice_block", "boiler", "cactus", "tomb_angel"]
## arena -> [kind, where it stands with two seats, where with more, {seats: so many metres off that} (`spot`)]. With two seats, and
## wherever it stands in the middle, every seat is as far from it as any other.
const SPOTS := {
	"courtyard": ["fountain", Vector3.ZERO, Vector3.ZERO],
	"library": ["open_book", Vector3.ZERO, Vector3.ZERO],
	"lake": ["ice_block", Vector3(0, 0, 3.2), Vector3.ZERO, {4: 2.1, 6: 2.5, 8: 3.4}],
	"alchemy_lab": ["boiler", Vector3(0, 0, 3.9), Vector3.ZERO],
	"greenhouse": ["cactus", Vector3(0, 0, 3.9), Vector3.ZERO, {4: 1.0, 6: 1.6, 8: 2.0}],
	"graveyard": ["tomb_angel", Vector3(0, 0, 3.9), Vector3.ZERO],
}
const STRIDE := 7             # kind, state, due, bearing, strength, seat, extra
const BLOW_MAX := 16.0
const ENDED := ["over", "match_over"]       # the round is decided; the last one of a match goes on into the second of them
const TRIAL := 90             # the number of a test's own thing
static var trial := []        # tests: [[kind, script, foot], ...], placed instead of the map's own

var things: Array = []
var court: Courtyard
var lost := {}                # fighter id -> {f, t0, by}: who has been without control since when, by a thing's doing ("else": by something else while one plays)
var _down := {}               # fighter id -> since when he is not on his feet, whatever it was
var holds := {}               # fighter id -> {f, thing, rel, was, stiff, loose}
var spans: Array = []         # (tests) {slot, by, s}: each finished loss of control
var log_: Array = []          # (tests) {what, slot, t}
var _match: DuelMatch
var _replica := false
var _jumps := {}              # slot -> true: Space since the last step
var _apart: Array = []        # men let go inside the solid that held them: [f, shell], till they are clear of it
var _passing := {}            # [fighter id, solid id] -> {f, b, parts}: whom which solid lets through now
var _after := 0.0             # seconds since the round was decided (the match's own count starts again between "over" and "match_over")
var _let_go := false          # whoever a thing still held then has been let go
var _over_age := {}           # thing -> its age at the last step after the round's end
var _righting := {}           # fighter id -> {f, s, most}: on his feet at the last moment, his back still coming up
var _marks := {}              # thing -> danger_mark.gd
var _dashed := {}             # wizard id -> the dash that already struck


static func cfg() -> Dictionary:
	return Tuning.value("party.things")


## Before the wizards and the wire's list of props, the same on every peer. Null: this room has none.
static func place(c: Courtyard, opts: Dictionary) -> Node3D:
	if not opts.get("party", false) or opts.get("ranked", false) or opts.get("teams", false) or opts.get("cup", false) or opts.get("coop", false) or opts.get("school_lab", false):
		return null
	var list := []
	for row: Array in trial:
		list.append([row[0], row[1], row[2], TRIAL])
	if trial.is_empty() and SPOTS.has(opts.get("arena", "")):
		var spot: Array = SPOTS[opts.arena]
		var path := DIR + String(spot[0]) + ".gd"
		if Rules.gag(spot[0]) and ResourceLoader.exists(path):
			list.append([spot[0], load(path), foot_of(spot, c.spawns), KINDS.find(spot[0])])
	if list.is_empty():
		return null
	var board: Node3D = new()
	board.name = "MapThings"
	board.set(&"court", c)
	c.add_child(board)
	for row: Array in list:
		board.call(&"_put", row[0], row[1], row[2], row[3])
	c.things = board
	return board


## Where a thing stands. In a hall with an even number of seats everybody looks at the one across right through the middle, and a thing
## there hides him: it stands off the middle, halfway between two seats (the two nearest straight ahead, +Z, or right of that), so
## that none of those lines meets it. tests/thing_kit.gd measures what each seat then sees of the others.
static func foot_of(spot: Array, spawns: Array) -> Vector3:
	var seats := spawns.size()
	var off: float = (spot[3] as Dictionary).get(seats, 0.0) if spot.size() > 3 else 0.0
	if seats == 2 or off == 0.0:
		return spot[1] if seats == 2 else spot[2]
	var best := INF
	for s: Marker3D in spawns:
		var turn := wrapf(atan2(s.position.x, s.position.z) + PI / seats, -PI, PI)
		if absf(turn) < absf(best) - 0.01 or (absf(turn) < absf(best) + 0.01 and turn > best):
			best = turn
	return (spot[2] as Vector3) + Vector3(sin(best), 0, cos(best)) * off


func _put(kind: String, script: Script, foot: Vector3, number: int) -> void:
	if court.relics != null:
		court.relics.take_down(foot, 1.5)   # (a hanging sign where it stands: it goes before anybody has counted the signs)
		court.relics.make_way(foot, cfg().signs_m, float(cfg().signs_up_m))   # (those around it: out of the sight of it)
	var t: Thing = script.new()
	t.board = self
	t.kind = kind
	t.number = number
	t.drawn = not court.headless
	t.name = kind.capitalize().replace(" ", "")
	t.position = foot
	add_child(t)
	t.build()
	t.pose(0.0)
	things.append(t)
	if t.drawn:
		var mark := Mark.new()
		add_child(mark)
		_marks[t] = mark


## Part of the room's fingerprint (DuelArenas.layout).
func layout() -> Array:
	return things.map(func(t: Thing) -> Array: return [t.kind, t.position])


func bind(m: DuelMatch) -> void:
	_match = m
	_replica = m.opts.get("replica", false)
	if _replica:
		return
	court.solid.contacted.connect(_piece)
	court.knock.impact.connect(_struck_down)
	for slot in m.inputs.size():
		if is_instance_valid(m.inputs[slot]):
			m.inputs[slot].jump_pressed.connect(func() -> void: _jumps[slot] = true)


func fighting() -> bool:
	return is_instance_valid(_match) and _match.phase in ["fight", "final_test"] and not _match.decided and not court.rules.over


## The round's clock; when the round is over, or the match, it runs on by this board's own, so that nothing hangs in the air.
func now() -> float:
	return _match.clock + _after if is_instance_valid(_match) else 0.0


func over() -> bool:
	return is_instance_valid(_match) and _match.phase in ENDED


static func started(t: Thing) -> float:
	match t.state:
		ACTIVE: return t.due - t.play_s()
		SPENT: return t.due - float(cfg().rearm_s) - t.play_s()
	return INF


## Seconds since it was set off; it goes on after it is over (what still rolls and settles). 0 before.
func age_of(t: Thing) -> float:
	return maxf(0.0, now() - started(t)) if t.state in [ACTIVE, SPENT] else 0.0


# ------------------------------------------------------------------------------------------------- what sets it off

## The host. `hit`: {by: "body" | "dash" | "spell", at, normal, incoming (its velocity), speed, f, slot, part}.
func set_off(t: Thing, hit: Dictionary) -> bool:
	if _replica or not fighting() or not t.state in [READY, LOOSE]:
		return false
	var flat := (hit.incoming as Vector3).slide(Vector3.UP)
	t.blow = flat.normalized() * clampf(float(hit.speed), 0.1, BLOW_MAX) if flat.length() > 0.01 else Vector3.ZERO
	t.seat = int(hit.get("slot", -1))
	t.extra = 0.0
	t.armed(hit)
	_match._log("map_thing", {"kind": t.kind, "by": hit.by, "slot": t.seat, "thrower": hit.get("thrower", -1), "speed": hit.speed, "at": hit.at})
	_stage(t, ACTIVE, _match.clock + t.play_s())
	if hit.has("f"):
		t.took(hit.f, hit)
	return true


## A flying man meets a thing (Knockback._flights, before furniture and walls). True: this step of his flight is dealt with.
## Any part of him, any face of it, whoever threw him; the plain wall's bounce is off for it.
static func meet(k: Knockback, f: Fighter, fl: Dictionary, incoming: Vector3) -> bool:
	var m := DuelMatch.current
	if not is_instance_valid(m) or not is_instance_valid(m.court) or m.court.things == null or not m.court.is_ancestor_of(f):
		return false
	return m.court.things._meet(k, f, fl, incoming)


func _meet(k: Knockback, f: Fighter, fl: Dictionary, incoming: Vector3) -> bool:
	if _replica or not fighting() or f.untouchable or holds.has(f.get_instance_id()):
		return false
	var hit := touch_of(f, incoming)
	if hit.is_empty() or not (hit.thing as Thing).state in [READY, LOOSE]:
		return false
	var t: Thing = hit.thing
	hit.merge({"by": "body", "f": f, "slot": f.slot, "thrower": int(fl.get("thrower", -1))})
	if not f.alive:
		hit.erase("f")   # (a dead man thrown into it sets it off as well)
		fl.slammed = true
		return set_off(t, hit)
	_lose(f, t.kind)
	# (He is down for this one fall: no bounce, no second slam; and he is helped up as after any aimed throw, inside the limit.)
	fl.slammed = true
	fl.landed = true
	if not fl.has("thrower"):
		fl.thrower = -1
		fl.launch = incoming
	fl.t = maxf(float(fl.t), Tuning.f("knockback.flight_s"))   # (watched till he is on his feet: the help up is the flight's)
	fl.held = _spent(f) - float(fl.age)
	var J := Tuning.f("knockback.impact_J_k") * Knockback.body_mass(f) * float(hit.speed)
	k.hits.append({"f": f, "what": hit.shell, "part": hit.part, "at": hit.at, "wall_at": hit.at, "speed": hit.speed, "J": J, "thing": t.kind})
	(hit.shell as Breakable).hit.emit(hit.shell, hit.at, J, incoming.normalized())
	(hit.shell as Breakable)._show_blow(hit.at, J, incoming.normalized())
	k.impact.emit(f, hit.shell, J)
	set_off(t, hit)
	return true


## Where a flying man touches a thing now, and how fast he came: the hardest of the solver's own contacts. Empty: he does not.
static func touch_of(f: Fighter, incoming: Vector3) -> Dictionary:
	var c := cfg()
	if incoming.length() < float(c.body_mps):
		return {}
	var best := {}
	var most := float(c.into_mps)
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed or q.missing or not q.is_inside_tree():
			continue
		var s := PhysicsServer3D.body_get_direct_state(q.get_rid())
		if s == null:
			continue
		for i in s.get_contact_count():
			var b := s.get_contact_collider_object(i)
			if not is_instance_valid(b) or not b.has_meta(&"map_thing"):
				continue
			var n := s.get_contact_local_normal(i).normalized()
			var into := -incoming.dot(n)
			if into < most:
				continue
			most = into
			best = {"thing": b.get_meta(&"map_thing"), "shell": b, "part": q.host_part(s.get_contact_local_shape(i)),
				"at": s.get_contact_collider_position(i), "normal": n, "into": into, "incoming": incoming, "speed": minf(incoming.length(), BLOW_MAX)}
	return best


## A blow of a spell, a blast, a flying table (thing_shell.gd), N s. What one cast lands within one_cast_s is one blow.
func blow(t: Thing, at: Vector3, J: float, dir: Vector3) -> void:
	if _replica or not fighting() or not t.state in [READY, LOOSE]:
		return
	var c := cfg()
	var clock := _match.clock
	var second := false
	if clock - t.first_t > float(c.one_cast_s):
		second = t.state == LOOSE and J >= float(c.loosen_J)
		t.first_t = clock
		t.sum_J = 0.0
	t.sum_J += J
	if second or t.sum_J >= float(c.strong_J):
		var mps: Array = c.spell_mps
		set_off(t, {"by": "spell", "at": at, "normal": -dir, "incoming": dir, "slot": int(t.get_meta(&"last_cast", -1)),
			"speed": lerpf(float(mps[0]), float(mps[1]), clampf(t.sum_J / (2.0 * float(c.strong_J)), 0.0, 1.0))})
	elif t.state == READY and t.sum_J >= float(c.loosen_J):
		_match._log("map_thing_loose", {"kind": t.kind, "J": t.sum_J})
		_stage(t, LOOSE, 0.0)


func _piece(piece: SolidPieces.Piece, hit: Dictionary) -> void:
	var b: Object = hit.get("collider")
	if not hit.first or not is_instance_valid(b) or not b.has_meta(&"map_thing"):
		return
	var t: Thing = b.get_meta(&"map_thing")
	var slot := piece.caster.slot if is_instance_valid(piece.caster) else -1
	t.set_meta(&"last_cast", slot)
	if t.spelled(piece.school, slot, hit.at, piece.heat):
		t.first_t = _match.clock
		t.sum_J = -1.0e6   # (answered: the blow that comes with it does not count)


## Who dashes into it. A dash stops a hand's breadth before anything solid (DuelDodge._clear), so it is felt for, at three heights.
func _dashes() -> void:
	for w: Wizard in court.wizards:
		var d := DuelDodge.of(w)
		if d == null or not d.dashing() or _dashed.get(w.get_instance_id(), -1.0) == d.dash_until or not w.f.alive:
			continue
		var reach := Tuning.f("defense.dodge_wall_m") + float(cfg().dash_reach_m)
		var space := get_world_3d().direct_space_state
		for up: float in cfg().dash_up_m:
			var from := Vector3(w.f.torso.global_position.x, w.f.ground_level + up, w.f.torso.global_position.z)
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d.dash_dir * reach, VoxelPart.LAYER_WORLD))
			if r.is_empty() or not r.collider.has_meta(&"map_thing") or -(r.normal as Vector3).dot(d.dash_dir) < float(cfg().dash_square):
				continue
			_dashed[w.get_instance_id()] = d.dash_until
			var v := d.dash_dir * Tuning.f("defense.dodge_m") / Tuning.f("defense.dodge_s")
			set_off(r.collider.get_meta(&"map_thing"), {"by": "dash", "at": r.position, "normal": r.normal, "incoming": v,
				"speed": float(cfg().dash_mps), "f": w.f, "slot": w.slot, "part": w.f.torso})
			break


# ------------------------------------------------------------------------------------------- its state and its row

func _stage(t: Thing, state: int, due: float) -> void:
	t.due = due
	if state in [READY, LOOSE]:
		t.blow = Vector3.ZERO
		t.seat = -1
		t.extra = 0.0
	if t.state == state:
		return
	var old: int = t.state
	t.state = state
	if state == READY:
		t.first_t = -INF
		t.mend()
		t.stand(true)
		_all_solid(t)
	t.pose(age_of(t))
	t.look(state, old)
	if t.drawn and state in [ACTIVE, SPENT]:
		t.draw(age_of(t))


## The host, every step of the fight (DuelMatch).
func advance(dt: float) -> void:
	if _replica or not is_instance_valid(_match) or court.rules.over:
		return
	_over_age.clear()
	_dashes()
	for t: Thing in things:
		match t.state:
			ACTIVE:
				var age := age_of(t)
				t.pose(age)
				t.step(age, dt)
				if _match.clock >= t.due:
					for h: Dictionary in holds.values():
						if h.thing == t:
							release(h.f)
					t.ended()
					_stage(t, SPENT, t.due + float(cfg().rearm_s))
			SPENT:
				_tail(t, dt)
				if _match.opts.open_arena and _match.clock >= maxf(t.due, t.retry_t):
					if _empty(t):
						_stage(t, READY, 0.0)
					else:
						t.retry_t = _match.clock + 1.0
	_carry(dt)
	_watch(dt)
	_rightings(dt)
	_jumps.clear()


## The round is over and something of a thing is still to come: it comes, and whoever is in its way is only moved aside (no blow,
## no fall, nothing that could change a round that is decided).
func _physics_process(dt: float) -> void:
	if not over():
		return
	_after += dt
	if _replica:
		return
	if not _let_go:
		_let_go = true
		for h: Dictionary in holds.values():
			(h.thing as Thing).let_go(h.f)
	for t: Thing in things:
		if t.state == SPENT:                            # (the bell rang after its play was over: its tail goes on as in the fight)
			_tail(t, dt)
			continue
		if not _plays(t):
			_all_solid(t)
			continue
		var age := age_of(t)
		t.pose(age)
		t.aftermath(age, float(_over_age.get(t, age - dt)), dt)
		_over_age[t] = age
	_watch(dt)
	_rightings(dt)


## The host, a thing that is over: what still lies there and settles; then it is solid to everybody again.
func _tail(t: Thing, dt: float) -> void:
	if _plays(t):
		t.pose(age_of(t))
		t.settle(age_of(t), dt)
	else:
		_all_solid(t)


## Something of it still moves: while it plays, and for its tail after.
func _plays(t: Thing) -> bool:
	return t.state in [ACTIVE, SPENT] and age_of(t) < t.play_s() + t.tail_s


func _process(_dt: float) -> void:
	if not is_instance_valid(_match):
		return
	for t: Thing in things:
		var age := age_of(t)
		var on := _plays(t)
		if on:
			if _replica or over():
				t.pose(age)
			if t.drawn:
				t.draw(age)
		if _marks.has(t):
			_marks[t].visible = on and t.marks and t.state == ACTIVE
			_marks[t].lay(t.danger(age) if _marks[t].visible else [])


## Nobody stands and nothing solid lies where it would stand (its own ruin does not count: that goes as it comes).
func _empty(t: Thing) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = Thing.box(t.room)
	q.transform = t.global_transform.translated(Vector3.UP * (t.room.y * 0.5 + 0.05))
	q.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY
	var own: Array[RID] = []
	for b: Variant in t.shells:
		if is_instance_valid(b):
			own.append((b as Breakable).get_rid())
	q.exclude = own
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func capture() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for t: Thing in things:
		out.append_array([t.number, t.state, t.due, atan2(t.blow.x, t.blow.z), t.blow.length(), t.seat, t.extra])
	return out


func valid(v: Variant) -> bool:
	if not v is PackedFloat32Array or v.size() != things.size() * STRIDE:
		return false
	for x: float in v:
		if not is_finite(x):
			return false
	for i in things.size():
		var t: Thing = things[i]
		var a: PackedFloat32Array = v.slice(i * STRIDE, (i + 1) * STRIDE)
		if a[0] != t.number or a[1] != floorf(a[1]) or a[1] < READY or a[1] > SPENT or a[2] < 0.0 \
				or a[2] > _match.round_s() + float(cfg().rearm_s) + float(cfg().play_most_s) + 1.0 \
				or absf(a[3]) > PI + 0.001 or a[4] < 0.0 or a[4] > BLOW_MAX + 0.01 \
				or a[5] != floorf(a[5]) or a[5] < -1 or a[5] >= _match.score.size() or a[6] < 0.0 or a[6] > t.extra_most:
			return false
	return true


## A guest: the host's row, in every pose; one that comes in the middle, or missed the beginning, is right at once.
func restore(v: PackedFloat32Array) -> void:
	if not _replica or not valid(v):
		return
	for i in things.size():
		var t: Thing = things[i]
		var a := v.slice(i * STRIDE, (i + 1) * STRIDE)
		if int(a[1]) in [ACTIVE, SPENT]:
			t.blow = Vector3(sin(a[3]), 0.0, cos(a[3])) * a[4]
			t.seat = int(a[5])
			t.extra = a[6]
		_stage(t, int(a[1]), a[2])


# ------------------------------------------------------------------------------------- who is without control, how long

func _lose(f: Fighter, by: String) -> void:
	var id := f.get_instance_id()
	if not lost.has(id):
		lost[id] = {"f": f, "t0": _match.clock, "by": by, "cord": f.cord_mark(), "pelvis": f.pelvis_f}


## He came down from a thing's throw, on the floor, on a prop or on somebody: it hurts him as ever, and never cuts his spine
## (he would lie there for the rest of the round), nor does it at the next scratch. What a rival's spell did to it meanwhile stays.
func _struck_down(f: Fighter, _what: Object, _J: float) -> void:
	if lost.has(f.get_instance_id()) and lost[f.get_instance_id()].by != "else":
		f.cord_back(lost[f.get_instance_id()].cord)
		f.pelvis_f = maxf(f.pelvis_f, float(lost[f.get_instance_id()].pelvis))      # (nor breaks his pelvis: half his legs for the round)


## What of the limit is gone when he begins to rise now: the time since the touch and the rise itself.
func _spent(f: Fighter) -> float:
	return now() - float(lost[f.get_instance_id()].t0) + float(cfg().rise_s) - (float(cfg().limit_s) - float(Tuning.arr("party.lie_there")[1]))


## Whether anything may take his control from him now: not he who has lost it, and nobody whom the no-juggling guard protects.
func may_take(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and not f.untouchable and not lost.has(f.get_instance_id()) and not Knockback.guarded(f) \
		and not _match.is_out(f.slot) and not Rules.shielded(_match, f.slot)


## Whoever goes down while a thing plays, by a body that flew into him or a rival's spell, is counted too, from his own fall on:
## he is up again inside the same limit. (Not he who cannot stand: his legs are gone, or he is dying.)
func _felled_besides() -> void:
	var plays := things.any(func(t: Thing) -> bool: return t.state == ACTIVE and (not over() or _plays(t)))
	for w: Wizard in court.wizards:
		var f := w.f
		var id := f.get_instance_id()
		if not f.alive or f.state == "stand" or f.kneeling or f.torso == null:
			_down.erase(id)
			continue
		_down.get_or_add(id, now())
		if not plays or lost.has(id):
			continue
		var rung := f.concussion
		f.concussion = minf(rung, 0.8)
		if f.can_stand():
			lost[id] = {"f": f, "t0": _down[id], "by": "else", "cord": f.cord_mark(), "pelvis": f.pelvis_f}
		f.concussion = rung


func _watch(dt: float) -> void:
	_felled_besides()
	for id: int in lost.keys():
		var row: Dictionary = lost[id]
		var f: Fighter = row.f if is_instance_valid(row.f) else null
		if f == null or not f.alive or not f.is_inside_tree():
			lost.erase(id)
			continue
		row.cord = f.cord_mark()
		row.pelvis = f.pelvis_f
		var gone := now() - float(row.t0)
		_in_time(f, gone, dt)
		if f.state == "stand" and not holds.has(id) and gone > 0.05:
			spans.append({"slot": f.slot, "by": row.by, "s": gone})
			lost.erase(id)
	if Engine.get_physics_frames() % 4 != 0:
		return                                             # (whether he is clear of it: often enough)
	for i in range(_apart.size() - 1, -1, -1):
		var f: Variant = _apart[i][0]
		var b: Variant = _apart[i][1]
		if not is_instance_valid(f) or not is_instance_valid(b) or (f as Fighter).torso == null:
			_apart.remove_at(i)
		elif not holds.has((f as Fighter).get_instance_id()) and not _inside(f, b):
			_through(f, b, false)
			_apart.remove_at(i)


## The limit is kept, not hoped for: a rise that begins late, is knocked down again or comes to nothing (somebody lay on him, a
## wall at his back) is taken up where the time that is left puts it; in the last moment his back is straightened as hard as it
## needs, and at the limit he is on his feet.
func _in_time(f: Fighter, gone: float, dt: float) -> void:
	var c := cfg()
	var id := f.get_instance_id()
	var left := float(c.limit_s) - gone
	if left < float(c.rise_s) and f.concussion >= 0.8 and f.alive:
		f.concussion = 0.8                                 # (rung by the thing itself: his head clears in time; a leg or his blood lost is a wound)
	if holds.has(id) or f.limp or not f.can_stand() or court.knock.gripped(f) or is_instance_valid(f.grabbed_by) or left > float(c.rise_s):
		return
	if f.state == "down" and (f.torso.global_position.y - f.ground_level < 0.7 * f.S or left < float(c.rise_least_s)):
		if left < float(c.rise_s) - 0.1:               # (else he is about to, by himself: PartyThrow.recover)
			f.down_timer = 0.0
		if not court.knock.risers.has(id):
			court.knock.risers[id] = Rise.new(f)
	elif f.state == "rising":
		f.help_t = maxf(f.help_t, 2.0 * dt)
		f.rise_t = maxf(f.rise_t, 1.0 - maxf(0.0, left - 0.1) / float(c.rise_least_s))
		if left < float(c.rise_right_s):
			_right(f, 1.0, dt)
			if left < 2.0 * dt or (f.rise_t >= 1.0 and f.torso.global_basis.y.angle_to(Vector3.UP) < 0.6):
				f.rise_stall = 0.0
				f.set_standing(true)
				_righting[id] = {"f": f, "s": float(c.rise_right_s), "most": float(c.rise_right_s) * 3.0}


func _right(f: Fighter, hard: float, dt: float) -> void:
	var up := f.torso.global_basis.y.normalized()
	var turn := up.cross(Vector3.UP)
	turn = turn.normalized() * up.angle_to(Vector3.UP) if turn.length() > 0.01 else (f.torso.global_basis.x if up.y < 0.0 else Vector3.ZERO)
	f.torso.apply_torque_impulse((turn * 64.0 - f.torso.angular_velocity.slide(Vector3.UP) * 16.0) * 4.0 * f.S * f.S * hard * dt)


## Set on his feet while he still leant, or lay across something: his back is brought up all the way, and while it comes up he
## does not tip over for the time he has lain (only a new blow fells him).
func _rightings(dt: float) -> void:
	for id: int in _righting.keys():
		var r: Dictionary = _righting[id]
		r.s -= dt
		r.most -= dt
		if is_instance_valid(r.f) and (r.f as Fighter).torso != null and float(r.most) > 0.0 and (r.f as Fighter).torso.global_basis.y.angle_to(Vector3.UP) > 0.6:
			r.s = maxf(float(r.s), float(cfg().rise_right_s))
		if not is_instance_valid(r.f) or not (r.f as Fighter).alive or (r.f as Fighter).state != "stand" or float(r.s) <= 0.0:
			_righting.erase(id)
		else:
			(r.f as Fighter).tilt_t = 0.0
			_right(r.f, clampf(float(r.s) / float(cfg().rise_right_s), 0.0, 1.0), dt)


static func _inside(f: Fighter, b: Breakable) -> bool:
	if not b.standing():
		return false
	var space := b.get_world_3d().direct_space_state
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed:
			continue
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = Thing.box(q.half_ext * 1.8)
		ask.transform = q.global_transform.orthonormalized()
		ask.collision_mask = VoxelPart.LAYER_WORLD
		if space.intersect_shape(ask, 8).any(func(r: Dictionary) -> bool: return r.collider == b):
			return true
	return false


## The solid `b` lets him through, or is solid to him again. Written down here and asked first: the engine keeps a list, and who is
## in it twice stays in it when he is taken out once (he walked and flew through the whole cactus for the rest of his life).
func _through(f: Fighter, b: Breakable, on: bool) -> void:
	var key := [f.get_instance_id(), b.get_instance_id()]
	if on == _passing.has(key):
		return
	if on:
		_passing[key] = {"f": f, "b": b, "parts": f.parts.filter(func(q: Variant) -> bool: return is_instance_valid(q))}
		for q: VoxelPart in _passing[key].parts:
			q.add_collision_exception_with(b)
		return
	for q: Variant in _passing[key].parts:
		if is_instance_valid(q):
			(q as VoxelPart).remove_collision_exception_with(b)
	_passing.erase(key)


## Solid to him again as soon as he is clear of it (`_watch`).
func part(f: Fighter, b: Breakable) -> void:
	if not _apart.any(func(a: Array) -> bool: return is_same(a[0], f) and is_same(a[1], b)):
		_apart.append([f, b])


## The thing is done with everybody: whomever a solid of it still lets through it does not any more once he is clear of it.
func _all_solid(t: Thing) -> void:
	for key: Array in _passing.keys():
		var row: Dictionary = _passing[key]
		if not is_instance_valid(row.f) or not is_instance_valid(row.b):
			_passing.erase(key)
		elif row.b in t.shells:
			part(row.f, row.b)


# ------------------------------------------------------------------------------------------------------- the hold

## The thing takes a man along: every part of him keeps its place in the frame the thing says it is at (map_thing.carrier), by
## the telekinesis grip's own method, impulses that draw each part to one common motion and carry its weight. His trunk and hips
## go stiffly, his arms, legs and head swing after (`loose`: their share; 1: as if glued). He is free by jump or a direction key,
## when the thing lets go, and in any case in time to stand within the limit. False: he may not be held.
func hold(t: Thing, f: Fighter, loose := 0.35) -> bool:
	var id := f.get_instance_id()
	if _replica or holds.has(id) or not f.alive or not (lost.has(id) or may_take(f)):
		return false
	_lose(f, t.kind)
	if f.state != "down":
		f.fall(float(cfg().limit_s), true)
	court.knock.downs[id] = f
	court.knock.flights.erase(id)
	court.knock.risers.erase(id)
	var frame := t.carrier(age_of(t)).affine_inverse()
	var rel := {}
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			rel[q] = frame * q.global_transform
			q.continuous_cd = true
	for b: Breakable in t.shells:
		_through(f, b, true)
		part(f, b)
	var w := _match.wizard(f.slot)
	holds[id] = {"f": f, "thing": t, "rel": rel, "loose": loose, "was": w.move_world.length() > 0.3, "t": _match.clock}
	_jumps.erase(f.slot)
	return true


func held(f: Fighter) -> bool:
	return holds.has(f.get_instance_id())


## Let go, with `v` (m/s) more than the thing's own motion. `thrown`: it is a throw, he flies, strikes who is in his way and is a
## man in flight as after any throw (`by`: whose, -1 nobody's); otherwise he falls where he is and is helped up inside the limit.
func release(f: Fighter, v := Vector3.ZERO, thrown := false, by := -1) -> void:
	var id := f.get_instance_id()
	if not holds.has(id):
		return
	var t: Thing = holds[id].thing
	holds.erase(id)
	var knock := court.knock
	knock.downs[id] = f
	if thrown:
		Knockback._throw(knock, f, v, {"P": 0.0, "dv": v.length(), "tier": Knockback.DOWN, "dir": v.normalized(), "at": f.torso.global_position,
			"blast": false, "tk": true, "school": "telekinesis", "thrower": by})
	else:
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				q.apply_central_impulse(v * q.mass)
		_fly(f, v)
		knock.flights[id].slammed = true
	knock.flights[id].held = _spent(f)
	log_.append({"what": "release", "slot": f.slot, "t": _match.clock, "kind": t.kind})


## A flight of his own from here, helped up at its end as after an aimed throw.
func _fly(f: Fighter, v: Vector3) -> void:
	f.thrown_t = maxf(f.thrown_t, Tuning.f("knockback.flight_s"))
	court.knock.flights[f.get_instance_id()] = {"f": f, "t": Tuning.f("knockback.flight_s"), "peak": 0.0, "v": v, "struck": {}, "dv": v.length(),
		"tamed": {}, "age": 0.0, "vy0": 0.0, "thrower": -1, "launch": v}


func _carry(dt: float) -> void:
	var c := cfg()
	for id: int in holds.keys():
		var h: Dictionary = holds[id]
		if not is_instance_valid(h.f) or not (h.f as Fighter).is_inside_tree() or not (h.f as Fighter).alive or (h.f as Fighter).torso.severed:
			holds.erase(id)
			continue
		var f: Fighter = h.f
		var t: Thing = h.thing
		var wish := _match.wizard(f.slot).move_world
		if wish.length() < 0.3:
			h.was = false
		if _match.clock - float(h.t) >= float(c.free_after_s) and (_jumps.has(f.slot) or (not h.was and wish.length() > 0.5)):
			var way := wish.slide(Vector3.UP).normalized()
			if way.is_zero_approx():
				way = (Knockback.com(f) - t.global_position).slide(Vector3.UP).normalized()
			release(f, way * float(c.free_mps[0]) + Vector3.UP * float(c.free_mps[1]))
			log_.append({"what": "freed", "slot": f.slot, "t": _match.clock, "kind": t.kind})
			_match._log("map_thing_freed", {"kind": t.kind, "slot": f.slot})
			t.freed(f, way)
			continue
		# (In time for the way down from where he is, and the rise.)
		var down := sqrt(2.0 * maxf(0.0, f.torso.global_position.y - f.ground_level - 0.3) / f.gravity)
		if _match.clock - float(lost[id].t0) > float(c.limit_s) - float(c.rise_s) - float(c.let_down_s) - down:
			release(f)
			continue
		f.down_timer = maxf(f.down_timer, 0.3)
		f.push_t = maxf(f.push_t, 0.1)
		var age := age_of(t)
		var was := t.carrier(age)
		var will := t.carrier(age + dt)
		var turn := (will.basis * was.basis.inverse()).orthonormalized().get_rotation_quaternion()
		var spin := turn.get_axis() * turn.get_angle() / dt if turn.get_angle() > 1.0e-6 else Vector3.ZERO
		for q: Variant in h.rel:
			if not is_instance_valid(q) or q.severed:
				continue
			var part: VoxelPart = q
			var spot: Vector3 = (h.rel[q] as Transform3D).origin
			var core := part == f.torso or String(part.part_name).begins_with("thigh")
			var k := 1.0 if core else float(h.loose)
			var here := was * spot
			var v := (will * spot - here) / dt + ((here - part.global_position) * float(c.hold_pull)).limit_length(float(c.hold_pull_mps))
			var fix := (v - part.linear_velocity) * minf(1.0, dt * float(c.hold_rate)) + Vector3.UP * f.gravity * dt
			part.apply_central_impulse(fix.limit_length(float(c.hold_step_mps)) * k * part.mass)
			part.angular_velocity = part.angular_velocity.lerp(spin, minf(1.0, dt * float(c.hold_rate)) * k)


# ------------------------------------------------------------------------------------------- whom it pushes and fells

## A push `v` (m/s) for whoever is in its way, as the arena's own pulses give it: a raised Ward turned to `from` takes it, a dash
## passes, one who is down, rising or just up is only nudged. `fell`: it takes his feet from him, if he may be taken; then he is up
## again inside the limit. Returns "" (nothing), "ward", "nudge", "push" or "fell".
func push(f: Fighter, v: Vector3, from: Vector3, fell := false) -> String:
	if _replica or not is_instance_valid(f) or not f.alive or f.untouchable or _match.is_out(f.slot) or Rules.shielded(_match, f.slot) \
			or DuelDodge.passing(f) or holds.has(f.get_instance_id()):
		return ""
	if DuelWard.area_take(f, from, 1.0, 1.0, "earth"):
		return "ward"
	if not may_take(f):
		Rules._push(f, v.normalized() * gentle(f, v.length()))
		return "nudge"
	if fell:
		var id := f.get_instance_id()
		_lose(f, "push")
		f.fall(float(Tuning.arr("knockback.down_s")[0]), true)
		court.knock.downs[id] = f
		_fly(f, v)
		court.knock.flights[id].held = _spent(f)
	Rules._push(f, v)
	return "fell" if fell else "push"


## Moved along the floor, whatever he is doing, after the round is over.
func shove(f: Fighter, v: Vector3) -> void:
	Rules._push(f, v)


## A push of `speed` for him whom the no-juggling guard protects: under a stagger; while he lies or rises, hardly anything (as
## Knockback._push has it). The market's bell asks the same.
static func gentle(f: Fighter, speed: float) -> float:
	var tiers := Tuning.arr("knockback.tier_dv")
	if f.state == "down" or f.state == "rising":
		return minf(speed, float(tiers[0]) * Tuning.f("knockback.lying_k"))
	return minf(speed, float(tiers[1]) * Tuning.f("knockback.tier_edge_k"))


# ------------------------------------------------------------------------------------------------- dangerous ground

## Nobody comes back into the open arena where a thing is about to strike (Courtyard.safe_return).
func safe(at: Vector3) -> bool:
	return way_out(at, Tuning.f("open.return_margin_m")).is_zero_approx()


## The way out of the danger he stands in, as long as it is far (m, along the floor); zero where it is safe.
func way_out(at: Vector3, margin := 0.0) -> Vector3:
	var out := Vector3.ZERO
	for t: Thing in things:
		if t.state != ACTIVE:
			continue
		for a: Dictionary in t.danger(age_of(t)):
			var way := _leave(a, at, margin)
			if way.length() > out.length():
				out = way
	return out


static func _leave(a: Dictionary, at: Vector3, margin: float) -> Vector3:
	var mid: Vector3 = a.at if a.has("at") else Geometry3D.get_closest_point_to_segment(Vector3(at.x, a.from.y, at.z), a.from, a.to)
	var d := (at - mid).slide(Vector3.UP)
	var far := d.length()
	var r := float(a.r) + margin
	var inner := float(a.get("inner", 0.0)) - margin
	if far >= r or far < inner:
		return Vector3.ZERO
	var way: Vector3 = d / far if far > 0.01 else ((a.to - a.from).slide(Vector3.UP).normalized().cross(Vector3.UP) if a.has("from") else Vector3.RIGHT)
	if inner > 0.0 and far - inner < r - far:
		return -way * (far - inner + 0.05)
	return way * (r - far)


## Whether a thing near `at` has the eye now, in play or a ruin: the floor's jets there sink to a low bubble (spring_view.gd). They rinse as ever.
func hushes(at: Vector3) -> bool:
	return things.any(func(t: Thing) -> bool: return t.state in [ACTIVE, SPENT] and t.position.distance_to(at) < float(cfg().jets_m))


## The arena's own pulses are silent for one that would come while a thing plays (PartyRules.current): not before it, not late.
func quiet(at: float) -> bool:
	for t: Thing in things:
		if t.state in [ACTIVE, SPENT]:
			var from := started(t)
			if at >= from and at <= from + t.play_s() + float(cfg().pulse_after_s):
				return true
	return false
