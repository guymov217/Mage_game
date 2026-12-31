extends Node
## Friends' battles play with the academy's book (Guy, 31 Dec): what used to work only in the School Lab. One option of
## DuelMatch, `full_magic`, opens it: the room asks and this file alone decides. Ranked, exams, the cup, co-op, the
## campaign, the deathmatch and the public party queue never hold it.

## A room that is any of these is never a friends' room, whatever it asks for. `book`: it chose its own symbols.
const CLOSED := ["ranked", "doubles", "cup", "coop", "open_arena", "rector", "rival_lesson", "evaluate_maps", "playback",
	"ghost", "school_lab", "book", "scroll_trial", "demo"]


## `o`: what the caller asked for. `m`: the match once its players, teams and party are settled.
static func accepts(o: Dictionary, m: DuelMatch) -> bool:
	if not is_same(o.get("full_magic"), true) or m.rector:
		return false
	for key: String in CLOSED:
		var v: Variant = o.get(key, false)
		if not (v is bool and v == false):
			return false
	if m.opts.teams:
		if m.opts.players != 4:
			return false
	elif not m.opts.party or m.opts.players not in [2, 3, 4]:
		return false
	# Bots in the seats of a networked room (docs/plans/friends_room.md) are not built yet. Closed until they are.
	return not (m.networked and bool(o.get("hosted", false)))


static func on(m: DuelMatch) -> bool:
	return is_instance_valid(m) and is_same(m.opts.get("full_magic"), true)


# ------------------------------------------------------------------------------------------------ what is open
# Both sides of a connection ask these: the option and the table, never the node, which only the authority has.

static func _rows() -> Dictionary:
	return (Tuning.value("party.magic") as Dictionary).open


static func opens(school: String, form: String, glyphs: int, networked: bool) -> bool:
	var row: Variant = _rows().get("%s:%s:%d" % [school, form, glyphs])
	return row is Dictionary and (not networked or bool(row.get("wire", false)))


## The academy's schools with anything open, in the glyph bank's order.
static func schools(networked: bool) -> Array:
	var open_ := {}
	for key: String in _rows():
		if not networked or bool(_rows()[key].get("wire", false)):
			open_[key.get_slice(":", 0)] = true
	return (GlyphBank.launch_symbols() + GlyphBank.academy_symbols()).map(GlyphBank.school_of).filter(func(id): return open_.has(id) and academy(id))


static func academy(id: String) -> bool:
	return id != "" and not Grammar.school(id).get("mvp", false)


## A lesson in the journal, a learned scroll: neither comes out of a friends' room for a glyph of the academy.
static func unwritten(m: DuelMatch, one: String, two := "") -> bool:
	return on(m) and (academy(one) or academy(two))


## A page of the book of glances, looked at in such a room.
static func page_open(one: String, two: String, form: String) -> bool:
	if not academy(one) and not academy(two):
		return true
	var m := DuelMatch.current
	return (two == "" or two == one) and opens(one, form, 1 if two == "" else 2, m != null and m.networked)


## The Caster asks (Caster.open_magic). null: not our business. An Echo is asked by the drawing it repeats.
static func gate(form: String, r: RecognitionResult, cs: Caster, networked: bool) -> Variant:
	var read := cs.ctx.last_result if r != null and r.echo else r
	if read == null or read.glyphs.is_empty():
		return null
	var ids: Array = read.glyphs.map(func(g): return Grammar.school_of(g))
	if form in ["raise", "orbit", "mark", "tether"]:
		# Alone, clean and the right way up, or it is what it was before (the seven) and nothing (the academy's).
		var clean: bool = ids.size() == 1 and not r.echo and Grammar.judge_quality(r, cs.ctx) == RecognitionResult.Quality.CLEAN \
			and read.glyphs[0].polarity in ([RecognitionResult.Polarity.NORMAL] if form != "tether" or ids[0] != "earth" \
			else [RecognitionResult.Polarity.NORMAL, RecognitionResult.Polarity.REVERSED]) and opens(ids[0], form, 1, networked)
		return clean if clean or academy(ids[0]) else null
	if not ids.any(academy):
		return null
	return ids.count(ids[0]) == ids.size() and opens(ids[0], form, ids.size(), networked)


## Every seat reads the seven first, in their own order, then what is open: the bots count from the front.
static func _books(m: DuelMatch) -> void:
	var more: Array = schools(m.networked).map(func(id): return String(Grammar.school(id).symbol))
	var forms: Array = []
	for key: String in _rows():
		var form: String = key.get_slice(":", 1)
		if form not in forms and form not in Tuning.arr("duel.forms") and (not m.networked or bool(_rows()[key].get("wire", false))):
			forms.append(form)
	for cs: Caster in m.casters:
		cs.open_magic = gate.bind(cs, m.networked)
		cs.open_forms = forms
		if not more.is_empty():
			cs.recognizer = preload("res://scripts/casting/recognizer/academy_reader.gd").new()
			cs.symbols = cs.symbols + more.filter(func(sym): return sym not in cs.symbols)


# ------------------------------------------------------------------------------------------------ the home
# One node of the round's court, on the authority's side only.

signal told(row: Array)       ## for the other machines (friends_wire.gd)

var duel: DuelMatch
var slide: Node               ## the court's slippery patches (null in teams, which have none)


static func attach(m: DuelMatch) -> Node:
	if not on(m):
		return null
	_books(m)
	if m.opts.get("replica", false):
		return null
	var home := new()
	home.name = "FriendsMagic"
	home.duel = m
	m.court.add_child(home)
	home.slide = m.court.get_node_or_null("PartySlide")
	home.lab = load("res://scripts/duel/school_bolt.gd").new()
	home.lab.duel = m
	home.lab.friends = home
	home.add_child(home.lab)
	preload("res://scripts/duel/school_fx.gd").heard = home._cue
	return home


## Who `slot` fights and may touch: not himself, not his partner, nobody who is out. (Never by Fighter.team: that is his
## seat, in pairs too.)
func foes(slot: int) -> Array:
	var out: Array = []
	for w: Wizard in duel.court.wizards:
		if w.slot != slot and is_instance_valid(w.f) and w.f.alive and is_instance_valid(w.f.torso) \
				and not duel.is_out(w.slot) and not SpellHits.teammate(slot, w.f):
			out.append(w.f)
	return out


func playing() -> bool:
	return is_instance_valid(duel) and not duel.decided and duel.phase in ["fight", "final_test"] \
		and duel.court == get_parent() and not duel.court.rules.over


## The nearest foe of `slot` in the lab's reach of `at`, with nothing between them. A tie goes to the lower seat.
func nearest(slot: int, at: Vector3) -> Fighter:
	var best: Fighter = null
	var gap := float(lab.cfg.radius_m)
	for f: Fighter in foes(slot):
		var d := f.torso.global_position.distance_to(at)
		if d < gap and lab._live(f) and lab._clear(at, f.torso.global_position):
			gap = d
			best = f
	return best


# ------------------------------------------------------------------------------------------------ the academy's bolts

const DOORS := preload("res://scripts/duel/school_portals.gd")
var lab: Node                  ## school_bolt.gd: the paid bolts themselves
var march: Node                ## the furniture that walks
var _pairs := {}               ## seat -> its pair of doors
var _at := {}                  ## one memory for every pair: where each body was, and when it may cross again
var _again := {}
var _later: Array = []


func allows(s: SpellSpec) -> bool:
	return s != null and (s.payload == "" or s.payload == s.subject) \
		and opens(s.subject, s.form, 1 if s.payload == "" else 2, duel.networked)


## DuelSpells asks for every bolt: true, it was the academy's and has been dealt with.
func launch(ev: CastEvent) -> bool:
	return lab.launch(ev)


## An Animation bolt met something of the court that can walk (furniture_march.gd).
func wake(struck: Object, slot: int, at: Vector3, double: bool) -> bool:
	if march == null:
		march = preload("res://scripts/duel/furniture_march.gd").new()
		march.duel = duel
		march.home = self
		add_child(march)
	return march.wake(SolidPieces.breakable_of(struck), slot, at, double)


func doors(slot: int) -> Node:
	if not is_instance_valid(_pairs.get(slot)):
		var d := DOORS.new()
		d.home = self
		d.owner_slot = slot
		d._positions = _at
		d._ready_after = _again
		d.crossed.connect(func(who, _pair, from, to): told.emit(["cross", who, from, to]))
		d.turned.connect(_turned)
		lab.add_child(d)
		_pairs[slot] = d
	return _pairs[slot]


# ------------------------------------------------------------------------------------------------ what the others are told

var _shots := {}               ## number -> the academy's piece in the air
var _shot_n := 0
var _index := {}               ## a prop's instance id -> its number in the world's list (friends_wire.gd fills it)


func shot(p: SolidPieces.Piece, slot: int, first: String, second: String) -> void:
	_shot_n += 1
	p.set_meta(&"wire", _shot_n)
	_shots[_shot_n] = p
	told.emit(["spell", _shot_n, slot, first, second, p.pos, p.vel, p.radius])


func landed(p: SolidPieces.Piece, at: Vector3, normal: Vector3, first: String, second: String) -> void:
	var n := int(p.get_meta(&"wire", 0))
	if _shots.erase(n):
		told.emit(["land", n, at, normal.normalized(), first, second])


func _turned(p: SolidPieces.Piece, end: Vector3) -> void:
	if p.has_meta(&"wire"):
		told.emit(["turn", int(p.get_meta(&"wire")), end, p.vel])
	elif p.in_flight() and p.cast > 0 and p.vel.length() > 0.1:
		told.emit(["bend", p.cast, end, p.vel])


func tell_march(b: Breakable) -> void:
	told.emit(march.wire(b, int(_index.get(b.get_instance_id(), -1))))


func _cue(court: Node3D, at: Vector3, id: String, seconds: float, part: Node3D, drift: Vector3) -> void:
	if court == duel.court:
		var f: Variant = part.get("fighter") if part != null else null
		told.emit(["cue", f.slot if f is Fighter else 99, id, at, seconds, drift])


## One seat's doors, flat: place and way, place and way.
func gate_rows(slot: int) -> Array:
	var out: Array = []
	if is_instance_valid(_pairs.get(slot)):
		for g: Dictionary in _pairs[slot].gates:
			out.append_array([g.at, g.n])
	return out


func gate_left(slot: int) -> float:
	return maxf(0.0, _pairs[slot]._until - duel.clock) if is_instance_valid(_pairs.get(slot)) else 0.0


func boots_left(slot: int) -> float:
	if lab.glass != null:
		var row: Variant = lab.glass.boots.get(duel.wizard(slot).f.get_instance_id())
		if row is Dictionary:
			return maxf(0.0, float(row.end) - duel.clock)
	return 0.0


# ------------------------------------------------------------------------------------------------ what comes up from the floor
# Water, Air and Ice drawn alone with the ending that rises (duel_raise.gd). The mark on the floor comes first: whoever
# steps off it stays down.

var _carried := {}             ## a body's id -> [seconds the wind has carried it, when it last did]


## A geyser throws him once: one hold like any other, never on top of another one.
func thrown_up(f: Fighter) -> bool:
	var v: float = Tuning.value("party.magic").raise.geyser_mps
	return not Knockback.guarded(f) and not _warded(f) and RuneTrap.claim_control(f, 2.0 * v / f.gravity)


## The wind asks at every step. Two winds side by side carry him no longer than one: then he comes down, and has his peace
## for as long as after any hold. He walks, draws and wards all the while.
func carried(f: Fighter, dt: float) -> bool:
	var id := f.get_instance_id()
	var row: Array = _carried.get(id, [0.0, duel.clock])
	if duel.clock - float(row[1]) > Tuning.f("defense.cc_immunity_s"):
		row = [0.0, duel.clock]
	if float(row[0]) >= float(Tuning.value("party.magic").raise.most_s) or _warded(f):
		return false
	_carried[id] = [float(row[0]) + dt, duel.clock]
	return true


func _warded(f: Fighter) -> bool:
	var w := duel.wizard(f.slot)
	return w.f == f and DuelWard.held(w)


# ------------------------------------------------------------------------------------------------ what circles its caster

var _rings := {}               ## seat -> its own ring (school_orbit.gd)


func orbit(ev: CastEvent, copies: Array) -> SpellFx:
	if not is_instance_valid(_rings.get(ev.slot)):
		_rings[ev.slot] = preload("res://scripts/duel/school_orbit.gd").attach_to(self, ev.slot)
	return _rings[ev.slot].launch(ev, copies)


## Nothing has hold of him, he stands, and no shield is up.
func at_rest(f: Fighter) -> bool:
	return lab._live(f) and f.state == "stand" and not Knockback.guarded(f) and Knockback.rune_ward_k(f) >= 1.0 \
		and duel.wizard(f.slot).f == f and duel.wizard(f.slot).dash_v.is_zero_approx()


# ------------------------------------------------------------------------------------------------ what a dart writes on a body

const Marks := preload("res://scripts/duel/school_marks.gd")
var _marks := {}               ## seat -> its own stamps. A shot cashes only its own caster's, so two never add up
var _ids := 0
var _older := Callable()       ## who else asked for the court's one ear for a landing blow


func marks(slot: int) -> Node:
	if not is_instance_valid(_marks.get(slot)):
		_marks[slot] = Marks.attach_to(self, slot)
	return _marks[slot]


func mark(ev: CastEvent, copies: Array) -> SpellFx:
	return marks(ev.slot).launch(ev, copies)


# ------------------------------------------------------------------------------------------------ a cord between two things

var _cords := {}               ## seat -> its own cord (school_tether.gd)


func tether(ev: CastEvent, copies: Array) -> SpellFx:
	if not is_instance_valid(_cords.get(ev.slot)):
		_cords[ev.slot] = preload("res://scripts/duel/school_tether.gd").attach_to(self, ev.slot)
	return _cords[ev.slot].launch(ev, copies)


func cords() -> Array:
	return _cords.values().map(func(c): return c.row()).filter(func(r): return not r.is_empty())


func next_id() -> int:
	_ids += 1
	return _ids


func prop_index(b: Node) -> int:
	return int(_index.get(b.get_instance_id(), -1))


func stamps() -> Array:
	var out := []
	for own: Node in _marks.values():
		for s: Marks.Stamp in own.stamps:
			if s.stuck and is_instance_valid(s.host):
				out.append(own.row(s).slice(1))
	return out


func boosting(on_: bool) -> void:
	var solid := duel.court.solid
	if on_ and solid.mark_boost != boost:
		_older = solid.mark_boost
		solid.mark_boost = boost
	elif not on_ and solid.mark_boost == boost and _marks.values().all(func(m): return m.stamps.is_empty()):
		solid.mark_boost = _older
		_older = Callable()


func boost(p: SolidPieces.Piece, target: Node, part: VoxelPart, at: Vector3, J: float, way: Vector3, ev: HitEvent) -> float:
	if _older.is_valid():
		J = _older.call(p, target, part, at, J, way, ev)
	for own: Node in _marks.values():
		J = own._boost(p, target, part, at, J, way, ev)
	return J


# ------------------------------------------------------------------------------------------------ images

var mirage: Node               ## friends_mirage.gd


## Illusion near a foe: images of whoever cast it, and none again for a while. Light near them: they go, whoever cast it.
func vision(id: String, caster: Fighter, at: Vector3, double: bool) -> void:
	if id == "light" and mirage != null:
		mirage.light(at, float(lab.cfg.radius_m))
	if id != "illusion" or not lab._live(caster) or duel.clock < float(_images_after.get(caster.slot, -1.0)):
		return
	if mirage == null:
		mirage = preload("res://scripts/duel/friends_mirage.gd").new()
		mirage.duel = duel
		add_child(mirage)
	var cfg: Dictionary = Tuning.value("party.magic").mirage
	if mirage.cast(caster, int(cfg.copies[1 if double else 0]), lab):
		_images_after[caster.slot] = duel.clock + float(cfg.life_s) + Tuning.f("defense.cc_immunity_s")


var _images_after := {}


## What a bot takes a foe for (BotEyes).
func seen_as(viewer: int, human: Dictionary) -> Dictionary:
	return human if mirage == null else mirage.seen_as(viewer, human)


# ------------------------------------------------------------------------------------------------ the corked wand

var _corks := {}               ## seat -> the lab's own quiet wand (double_support.gd), one for each


## Sound twice: no drawing and no click for a moment. He walks, jumps and dashes, a stored spell still leaves by its own
## time, and raising the Ward pops it at once. Never two in a row (one hold at a time, then the immunity).
func cork(f: Fighter, k: float) -> void:
	if not is_instance_valid(_corks.get(f.slot)):
		_corks[f.slot] = load("res://scripts/duel/double_support.gd").new()
		lab.add_child(_corks[f.slot])
	_corks[f.slot]._quiet_wand(lab, f, k)


func cork_left(slot: int) -> float:
	var c: Variant = _corks.get(slot)
	return maxf(0.0, c._remaining) if is_instance_valid(c) and is_instance_valid(c._quiet) else 0.0


## `what` happens `seconds` from now on the match's own clock: a match that waits for a dropped friend holds it back too.
func later(seconds: float, what: Callable) -> void:
	_later.append([duel.clock + seconds, what])


func _physics_process(dt: float) -> void:
	if mirage != null:
		mirage.sweep(duel.court.solid, dt)
	for row: Array in _later.duplicate():
		if duel.clock >= float(row[0]):
			_later.erase(row)
			(row[1] as Callable).call()
	for n: int in _shots.keys():
		if not (_shots[n] as SolidPieces.Piece).in_flight():
			_shots.erase(n)
			told.emit(["lost", n])
	var open_: Array = []
	for slot in duel.opts.players:
		var d: Variant = _pairs.get(slot)
		if is_instance_valid(d) and d.gates.size() == 2:
			open_.append(d)
	if not open_.is_empty() and playing():
		DOORS.sweep(open_)
	elif not _at.is_empty():
		_at.clear()
