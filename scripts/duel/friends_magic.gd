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
	return (GlyphBank.launch_symbols() + GlyphBank.academy_symbols()).map(GlyphBank.school_of).filter(func(id): return open_.has(id))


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
		lab.add_child(d)
		_pairs[slot] = d
	return _pairs[slot]


func _physics_process(_dt: float) -> void:
	var open_: Array = []
	for slot in duel.opts.players:
		var d: Variant = _pairs.get(slot)
		if is_instance_valid(d) and d.gates.size() == 2:
			open_.append(d)
	if not open_.is_empty() and playing():
		DOORS.sweep(open_)
	elif not _at.is_empty():
		_at.clear()
