extends Node3D
## What a friends' room shows of the academy's spells on the other machines. One of these under the court on each side.
## The host's listens to the room (FriendsMagic.told) and gives DuelWorld rows; a guest's turns the rows into pictures and
## decides nothing: no body, no push, no status comes from here (bodies come with the pose, blows on props with "hit").
##
##   spell  id, slot, first, second, from, velocity, radius     an academy bolt has left the wand
##   turn   id, at, velocity                                     it came out of a door
##   bend   id, at, velocity                                     the same for an ordinary bolt, by its effect's id; or a
##                                                               ring of Time slowed it, or let it go again
##   ring, ring_spend, ring_end                                  a seat's orbit: school, bodies, size, charge, seconds;
##                                                               the body it spent, where, on a man or on a shot; the end
##   land   id, at, normal, first, second                        it met something
##   lost   id                                                   it is gone and met nothing
##   doors  slot, [at, n, at, n], seconds left                   that seat's doors as they now stand ([] none)
##   cross  slot, from, to                                       that wizard went through
##   boots  slot, seconds left                                   glass on his boots (0: off)
##   skid   slot, sat                                            the glass ran away with him: he saved himself, or sat down
##   cork   slot, seconds left                                   no drawing and no click with that wand (0: popped)
##   images slot, [places round him], seconds left               the images of that wizard as they now stand ([] none)
##   mark, stamp, unmark, rime                                   a dart that writes flies; where it wrote; it is gone
##                                                               (cleared by, or cashed by); the joint its ice stiffens
##   cord, cord_a, cord_b, cord_pull, cord_end                   a Tether's head flies; what it holds; what its other end
##                                                               holds; how hard, and frozen stiff; it broke or let go
##   march  prop, phase, foot, yaw, line, foe, hops, seconds in  a piece of furniture that woke (phase -1: asleep there)
##   cue    slot (whose body it goes with, or 99), school, at, seconds, drift    a warning or a mark
##   pen    slot                                                 the moths let go of that drawing
##   book   tick, doors, boots, march, images, stamps, cords                       all that lasts, once a second: who missed any of it, or has
##                                                               just come back, builds what he lacks and drops the rest
const Art := preload("res://scripts/duel/school_fx.gd")
const Missile := preload("res://scripts/duel/school_missile.gd")
const Vision := preload("res://scripts/ordan/vfx/vision_impact.gd")
const Gate := preload("res://scripts/duel/school_portal_art.gd")
const Doors := preload("res://scripts/duel/school_portals.gd")
const Glaze := preload("res://scripts/duel/glass_boot_art.gd")
const Glass := preload("res://scripts/duel/glass_boots.gd")
const March := preload("res://scripts/duel/furniture_march.gd")
const Hush := preload("res://scripts/duel/root_quiet_art.gd")
const Cord := preload("res://scripts/duel/school_tether.gd")
const Pictures := preload("res://scripts/duel/friends_mirage.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const NAMES := ["spell", "turn", "bend", "land", "lost", "doors", "cross", "boots", "skid", "cork", "ring", "ring_spend", "ring_end", "images", "mark", "stamp", "unmark", "rime", "cord", "cord_a", "cord_b", "cord_pull", "cord_end", "march", "cue", "pen", "book"]
const LIMIT := 64              # rows waiting: past it the cues go first, never what lasts
const SHOTS := 32
const NOBODY := 99
const BOOK_S := 1.0

var duel: DuelMatch
var host := false
var home: Node
var props: Array = []          # DuelWorld's own list: the same index on every side
var dropped := 0               # (tests) rows of the host's own that were not fit to send
var _rows: Array = []
var _said := {}                # what the others were last told: "doors<slot>" -> signature
var _book_at := 0.0
var _tick := 0
# a guest's
var shots := {}                # id -> {art, at, v, out}
var doors := {}                # slot -> {gates, left, art: [Gate, Gate]}
var boots := {}                # slot -> {art, end, f}
var rings := {}                # slot -> its effect
var mirage: Pictures
var marks := {}                # id -> {fx, at, v, stuck}
var cords := {}                # slot -> {fx, at, v, stuck, ring, till}
var corks := {}                # slot -> {end, art}
var march: March
var _snap := {}                # slot -> steps left without interpolation


static func attach(m: DuelMatch, is_host: bool, world_props: Array) -> Node3D:
	if not Friends.on(m) or (is_host and m.court.get_node_or_null("FriendsMagic") == null):
		return null
	var old := m.court.get_node_or_null("FriendsWire")
	if old != null:   # (the connection was made anew within the round)
		m.court.remove_child(old)
		old.free()
	var w := new()
	w.name = "FriendsWire"
	w.duel = m
	w.host = is_host
	w.props = world_props
	w.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.court.add_child(w)
	if is_host:
		w.home = m.court.get_node("FriendsMagic")
		w.home.told.connect(w._tell)
		for i in world_props.size():
			w.home._index[(world_props[i] as Node).get_instance_id()] = i
	else:
		w.mirage = Pictures.new()
		w.mirage.duel = m
		w.add_child(w.mirage)
		w.march = March.new()
		w.march.duel = m
		w.march.guest = true
		w.add_child(w.march)
	return w


# ------------------------------------------------------------------------------------------------ the host

func _tell(row: Array) -> void:
	if row[0] in ["cue", "turn", "bend"] and _rows.size() >= LIMIT:
		return
	_put(row)


func _put(row: Array) -> void:
	if valid(row):
		_rows.append(row)
	else:
		dropped += 1
		push_warning("FriendsWire: not sent: %s" % [row])


func drain() -> Array:
	for slot in duel.opts.players:
		var now: Array = home.gate_rows(slot)
		var key := "doors%d" % slot
		if _said.get(key, []) != now:
			_said[key] = now
			_put(["doors", slot, now, home.gate_left(slot)])
		var left: float = home.boots_left(slot)
		key = "boots%d" % slot
		if bool(_said.get(key, false)) != (left > 0.0):
			_said[key] = left > 0.0
			_put(["boots", slot, left])
		key = "images%d" % slot
		var spots := _spots(slot)
		if _said.get(key, []) != spots:
			_said[key] = spots
			_put(["images", slot, spots, home.mirage.left(slot)])
		left = home.cork_left(slot)
		key = "cork%d" % slot
		if bool(_said.get(key, false)) != (left > 0.0):
			_said[key] = left > 0.0
			_put(["cork", slot, left])
	if duel.clock >= _book_at:
		_book_at = duel.clock + BOOK_S
		_tick += 1
		_put(["book", _tick, _all_doors(), _all_boots(), march_rows(), _all_images(), home.stamps(), home.cords()])
	var out := _rows.slice(0, 48)
	_rows = _rows.slice(48)
	return out


func _spots(slot: int) -> Array:
	return (home.mirage.rows[slot].spots as Array).duplicate() if home.mirage != null and home.mirage.rows.has(slot) else []


func _all_images() -> Array:
	var out := []
	for slot in duel.opts.players:
		if not _spots(slot).is_empty():
			out.append([slot, _spots(slot), home.mirage.left(slot)])
	return out


func _all_doors() -> Array:
	var out := []
	for slot in duel.opts.players:
		var g: Array = home.gate_rows(slot)
		if not g.is_empty():
			out.append([slot, g, home.gate_left(slot)])
	return out


func _all_boots() -> Array:
	var out := []
	for slot in duel.opts.players:
		if home.boots_left(slot) > 0.0:
			out.append([slot, home.boots_left(slot)])
	return out


## Everything that walks, and everything that walked and sleeps elsewhere now.
func march_rows() -> Array:
	var out := []
	for i in props.size():
		var b: Variant = props[i]
		if not is_instance_valid(b) or b.broken or not b.has_meta(&"walked"):
			continue
		out.append(home.march.wire(b, i))
	return out


# ------------------------------------------------------------------------------------------------ what may come in

static func _vec(v: Variant, limit := 80.0) -> bool:
	return v is Vector3 and v.is_finite() and v.length() <= limit


static func _num(v: Variant, limit: float, least := 0.0) -> bool:
	return v is float and is_finite(v) and v >= least and v <= limit


func _seat(v: Variant) -> bool:
	return v is int and v >= 0 and v < duel.opts.players


static func _id(v: Variant) -> bool:
	return v is int and v > 0 and v < 1 << 30


## Two glyphs as they may leave a wand here: the academy's own, one or the same twice.
func _pair(a: Variant, b: Variant) -> bool:
	return a is String and b is String and (b == "" or b == a) and Friends.academy(a) \
		and Friends.opens(a, "bolt", 1 if b == "" else 2, duel.networked or not host)


func _gates(v: Variant) -> bool:
	if not v is Array or v.size() not in [0, 2, 4]:
		return false
	for i in range(0, v.size(), 2):
		if not _vec(v[i]) or not _vec(v[i + 1], 1.001) or not is_zero_approx(v[i + 1].y) or not v[i + 1].is_normalized():
			return false
	return true


func _writes(id: Variant) -> bool:
	return id is String and Friends.opens(id, "mark", 1, duel.networked or not host)


## slot, id, school, size, the marked wizard's seat (or -1), his part, the prop (or -1), where on it, its normal, seconds left
func _stamp(a: Array) -> bool:
	return a.size() == 10 and _seat(a[0]) and _id(a[1]) and _writes(a[2]) and a[3] is int and a[3] in [0, 1, 2] and a[5] is String and a[6] is int \
		and ((_seat(a[4]) and a[6] == -1) or (a[4] is int and a[4] == -1 and a[6] >= 0 and a[6] < props.size())) and a[5].length() < 20 \
		and _vec(a[7], 6.0) and _vec(a[8], 1.01) and _num(a[9], 60.0)


func _ties(id: Variant) -> bool:
	return id is String and Friends.opens(id, "tether", 1, duel.networked or not host)


## One end of a cord: a seat and his part, or a prop, and where on it; or a place in the world (-1, "", -1).
func _end(v: Variant) -> bool:
	return v is Array and v.size() == 4 and v[1] is String and v[1].length() < 20 and v[2] is int and _vec(v[3]) \
		and ((_seat(v[0]) and v[2] == -1) or (v[0] is int and v[0] == -1 and v[2] >= -1 and v[2] < props.size()))


func _places(v: Variant) -> bool:
	return v is Array and v.size() <= 4 and v.all(func(p): return _vec(p, 3.0))


func _marcher(a: Array) -> bool:
	return a.size() == 8 and a[1] is int and a[1] >= 0 and a[1] < props.size() and a[2] is int and a[2] >= -1 and a[2] < March.PHASES.size() \
		and _vec(a[3]) and _num(a[4], 7.0, -7.0) and _vec(a[5]) and (a[6] == NOBODY or _seat(a[6])) and a[7] is int and a[7] >= 0 and a[7] < 1000 \
		and (host or not is_instance_valid(props[a[1]]) or (props[a[1]] as Node).is_in_group(March.FURNITURE))


func valid(a: Variant) -> bool:
	if not a is Array or a.size() < 2 or a[0] not in NAMES or not a[1] is int:
		return false
	match a[0]:
		"spell":
			return a.size() == 8 and _id(a[1]) and _seat(a[2]) and _pair(a[3], a[4]) and _vec(a[5]) and _vec(a[6], 90.0) and a[6].length() > 0.5 and _num(a[7], 2.0)
		"turn":
			return a.size() == 4 and _id(a[1]) and _vec(a[2]) and _vec(a[3], 90.0) and a[3].length() > 0.01
		"bend":
			return a.size() == 4 and _id(a[1]) and _vec(a[2]) and _vec(a[3], 90.0) and a[3].length() > 0.05
		"ring":
			return a.size() == 7 and _seat(a[1]) and a[2] is String and Friends.opens(a[2], "orbit", 1, duel.networked or not host) \
				and a[3] is int and a[3] >= 3 and a[3] <= 5 and a[4] is int and a[4] in [0, 1, 2] and _num(a[5], 100.0) and _num(a[6], 60.0)
		"ring_spend":
			return a.size() == 5 and _seat(a[1]) and a[2] is int and a[2] >= 0 and a[2] < 5 and _vec(a[3]) and a[4] is bool
		"ring_end":
			return a.size() == 3 and _seat(a[1]) and a[2] is bool
		"land":
			return a.size() == 6 and _id(a[1]) and _vec(a[2]) and _vec(a[3], 1.01) and _pair(a[4], a[5])
		"lost":
			return a.size() == 2 and _id(a[1])
		"doors":
			return a.size() == 4 and _seat(a[1]) and _gates(a[2]) and _num(a[3], 20.0)
		"cross":
			return a.size() == 4 and _seat(a[1]) and _vec(a[2]) and _vec(a[3])
		"boots", "cork":
			return a.size() == 3 and _seat(a[1]) and _num(a[2], 20.0)
		"skid":
			return a.size() == 3 and _seat(a[1]) and a[2] is bool
		"march":
			return _marcher(a)
		"mark":
			return a.size() == 7 and _seat(a[1]) and _id(a[2]) and _writes(a[3]) and _vec(a[4]) and _vec(a[5], 90.0) and a[5].length() > 0.5 and a[6] is int and a[6] in [0, 1, 2]
		"stamp":
			return _stamp(a.slice(1))
		"unmark":
			return a.size() == 6 and _seat(a[1]) and _id(a[2]) and a[3] in ["", "fire", "water", "earth"] and a[4] is String \
				and (a[4] == "" or not Grammar.school(a[4]).is_empty()) and _vec(a[5], 1.01)
		"rime":
			return a.size() == 5 and _seat(a[1]) and _id(a[2]) and _seat(a[3]) and a[4] is String and a[4] in Friends.Marks.LIMBS
		"cord":
			return a.size() == 7 and _seat(a[1]) and _ties(a[2]) and a[3] is bool and a[4] is int and a[4] in [0, 1, 2] and _vec(a[5]) and _vec(a[6], 90.0) and a[6].length() > 0.5
		"cord_a", "cord_b":
			return a.size() == 6 and _seat(a[1]) and _end(a.slice(2))
		"cord_pull":
			return a.size() == 4 and _seat(a[1]) and _num(a[2], 2.0) and a[3] is bool
		"cord_end":
			return a.size() == 4 and _seat(a[1]) and a[2] is bool and _num(a[3], 1.0)
		"images":
			return a.size() == 4 and _seat(a[1]) and _places(a[2]) and _num(a[3], 20.0)
		"cue":
			return a.size() == 6 and (_seat(a[1]) or a[1] == NOBODY) and a[2] is String and not Grammar.school(a[2]).is_empty() \
				and _vec(a[3]) and _num(a[4], 10.0) and _vec(a[5])
		"pen":
			return a.size() == 2 and _seat(a[1])
		"book":
			if a.size() != 8 or not _id(a[1]) or not a[2] is Array or not a[3] is Array or not a[4] is Array or not a[5] is Array or a[5].size() > 4 or not a[6] is Array or a[6].size() > 12 or not a[7] is Array or a[7].size() > 4 \
					or a[2].size() > 4 or a[3].size() > 4 or a[4].size() > 24:
				return false
			return a[2].all(func(r): return r is Array and r.size() == 3 and _seat(r[0]) and _gates(r[1]) and _num(r[2], 20.0)) \
				and a[3].all(func(r): return r is Array and r.size() == 2 and _seat(r[0]) and _num(r[1], 20.0)) \
				and a[4].all(func(r): return r is Array and r.size() == 8 and _marcher(r)) \
				and a[5].all(func(r): return r is Array and r.size() == 3 and _seat(r[0]) and _places(r[1]) and _num(r[2], 20.0)) \
				and a[6].all(func(r): return r is Array and _stamp(r)) \
				and a[7].all(func(r): return r is Array and r.size() == 7 and _seat(r[0]) and _ties(r[1]) and r[2] is bool and r[3] is int and r[3] in [0, 1, 2] \
					and _end(r[4]) and (r[5] is Array and r[5].is_empty() or _end(r[5])) and r[6] is bool)
	return false


# ------------------------------------------------------------------------------------------------ a guest

func apply(a: Array) -> void:
	match a[0]:
		"spell":
			if shots.size() >= SHOTS or shots.has(a[1]):
				return
			var w := duel.wizard(a[2])
			var row := {"at": a[5], "v": a[6], "art": null, "out": false, "age": 0.0}
			if DisplayServer.get_name() != "headless":
				row.art = Missile.trial(duel.court, a[5], a[6], a[7], a[3], a[4])
			shots[a[1]] = row
			if is_instance_valid(duel.court.sound):
				duel.court.sound.spell_release(a[3], a[4], "bolt", a[5], String(w.name))
		"turn":
			if shots.has(a[1]):
				shots[a[1]].at = a[2]
				shots[a[1]].v = a[3]
				_pulse(a[2])
		"land", "lost":
			if shots.has(a[1]):
				shots[a[1]].out = true
			if a[0] == "land":
				Art.Impact.play(duel.court, a[2], a[4], a[5])
				Vision.play(duel.court, a[2], a[3], a[4], a[5])
		"doors":
			_doors(a[1], a[2], a[3])
		"cross":
			_snap[a[1]] = 14
			_pulse(a[2])
			_pulse(a[3])
			if is_instance_valid(duel.court.sound):
				duel.court.sound.play("spell.air.cast", a[2], "portal_in", -6.0)
				duel.court.sound.play("spell.air.impact", a[3], "portal_out", -5.0)
		"boots":
			_boots(a[1], a[2])
		"skid":
			Glass.skid(duel, duel.wizard(a[1]).f, a[2])      # (how he falls comes with the pose)
		"cork":
			_cork(a[1], a[2])
		"images":
			mirage.set_row(a[1], a[2], a[3])
		"mark":
			_dart(a[1], a[2], a[3], a[4], a[5], a[6])
		"stamp":
			_written(a.slice(1))
		"unmark":
			var mark := _written_fx(a[2])
			if mark != null and mark.state == "idle":
				if a[4] == "":
					mark.clear(a[3])
				else:
					mark.fx.set_meta(&"defer_ice_shell", true)
					mark.host = null
					mark.detonate(a[4], a[5])
			elif mark != null:
				mark.fx.finish_now()
			if marks.has(a[2]):
				marks[a[2]].v = Vector3.ZERO
				marks[a[2]].gone = true
		"cord":
			_cord(a[1], a[2], a[3], a[4], a[5], a[6])
		"cord_a":
			_hook(a[1], a.slice(2))
		"cord_b":
			_tie(a[1], a.slice(2))
		"cord_pull":
			_stiff(a[1], a[3])
			if _corded(a[1]) != null:
				_corded(a[1]).set_pull(a[2], 0.0)
		"cord_end":
			_untie(a[1], a[2], a[3])
		"rime":
			var mark := _written_fx(a[2])
			var limb := duel.wizard(a[3]).f.by_name.get(a[4]) as VoxelPart
			if mark != null and is_instance_valid(limb):
				mark._shell(limb)
		"ring":
			_ring(a)
		"ring_spend":
			var ring: OrbitFx = _turning(a[1])
			for b: Dictionary in (ring.bodies if ring != null else []):
				if int(b.k) == a[2] and b.state in ["circle", "fly"]:
					ring.spend_body(b, a[3], a[4])
			if a[4] and ring != null:
				SpellPresenter.director(duel.court).play({"school":ring.school, "form":"hit", "size":0, "from":ring.centre(),
					"to":a[3], "normal":(ring.centre() - (a[3] as Vector3)).normalized(), "surface":"body", "k":float(NfData.dict("nf.orbit.strike").burst_k)})
		"ring_end":
			var ring: OrbitFx = _turning(a[1])
			if ring != null:
				if a[2] and ring.state == "circling":
					ring._expire()
				else:
					rings[a[1]].finish_now()
			rings.erase(a[1])
		"march":
			if is_instance_valid(props[a[1]]):
				march.told(props[a[1]], a)
		"cue":
			var part: Node3D = duel.wizard(a[1]).f.torso if a[1] != NOBODY else null
			Art.mark(duel.court, a[3], a[2], a[4], part, a[5])
		"pen":
			# His line went with the pose. What is left on his own screen is the ink under his own mouse.
			duel.inputs[a[1]].set_meta(&"pen_taken", true)
		"book":
			_book(a)


func _book(a: Array) -> void:
	var seen := {}
	for r: Array in a[2]:
		seen[r[0]] = true
		_doors(r[0], r[1], r[2])
	for slot: int in doors.keys():
		if not seen.has(slot):
			_doors(slot, [], 0.0)
	seen.clear()
	for r: Array in a[3]:
		seen[r[0]] = true
		_boots(r[0], r[1])
	for slot: int in boots.keys():
		if not seen.has(slot):
			_boots(slot, 0.0)
	seen.clear()
	for r: Array in a[5]:
		seen[r[0]] = true
		mirage.set_row(r[0], r[1], r[2])
	for slot: int in mirage.rows.keys():
		if not seen.has(slot):
			mirage.set_row(slot, [], 0.0)
	seen.clear()
	for r: Array in a[7]:
		seen[r[0]] = true
		if _corded(r[0]) == null:
			var at := _place(r[4])
			_cord(r[0], r[1], r[2], r[3], at, Vector3.DOWN * 10.0)
			_hook(r[0], r[4])
		if not r[5].is_empty():
			_tie(r[0], r[5])
		_stiff(r[0], r[6])
	for slot: int in cords.keys():
		if not seen.has(slot) and cords[slot].stuck:
			_untie(slot, false, 0.5)
	seen.clear()
	for r: Array in a[6]:
		seen[r[1]] = true
		_written(r)
	for id: int in marks.keys():
		if not seen.has(id) and marks[id].stuck and not marks[id].gone:
			marks[id].gone = true
			var old := _written_fx(id)
			if old != null:
				old.clear("")
	for r: Array in a[4]:
		if is_instance_valid(props[r[1]]):
			march.told(props[r[1]], r, true)


func _doors(slot: int, flat: Array, left: float) -> void:
	var old: Dictionary = doors.get(slot, {})
	if not old.is_empty() and old.flat == flat:
		old.end = duel.clock + left
		return
	for art: Variant in old.get("art", []):
		if is_instance_valid(art):
			art.queue_free()
	doors.erase(slot)
	if flat.is_empty():
		return
	var row := {"flat": flat, "end": duel.clock + left, "art": []}
	if not duel.headless():
		for i in range(0, flat.size(), 2):
			var art := Gate.new()
			add_child(art)
			art.build(flat[i], flat[i + 1], Doors.WIDTH, Doors.HEIGHT, i / 2)
			art.pulse(false)
			row.art.append(art)
	doors[slot] = row


func _pulse(at: Vector3) -> void:
	for slot: int in doors:
		var row: Dictionary = doors[slot]
		for i in row.art.size():
			if is_instance_valid(row.art[i]) and (row.flat[i * 2] as Vector3).distance_to(at) < 3.2:
				row.art[i].pulse(false)


func _boots(slot: int, left: float) -> void:
	var f := duel.wizard(slot).f
	var row: Dictionary = boots.get(slot, {})
	if left > 0.0 and not row.is_empty() and row.f == f:
		row.end = duel.clock + left
		return
	if not row.is_empty():
		if is_instance_valid(row.art):
			row.art.queue_free()
		boots.erase(slot)
		if left <= 0.0 and duel.clock < float(row.end) - 0.1:   # (before its time: it broke or was rinsed)
			Art.Impact.play(duel.court, f.torso.global_position - Vector3.UP * 0.9, "ice", "alchemy", 0.36, 0.5)
	if left <= 0.0:
		return
	row = {"f": f, "end": duel.clock + left, "art": null, "was": f.torso.global_position}
	if not duel.headless():
		var art := Glaze.new()
		duel.court.add_child(art)
		art.fit(f, is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion)
		row.art = art
	boots[slot] = row


func _turning(slot: int) -> OrbitFx:
	var fx: Variant = rings.get(slot)
	return fx.nf as OrbitFx if is_instance_valid(fx) and not fx.done else null


func _corded(slot: int) -> TetherFx:
	var fx: Variant = cords[slot].fx if cords.has(slot) else null
	return fx.nf as TetherFx if is_instance_valid(fx) and not fx.done else null


func _host_of(end: Array) -> Node3D:
	if end[2] >= 0:
		return props[end[2]] if is_instance_valid(props[end[2]]) else null
	return duel.wizard(end[0]).f.by_name.get(end[1]) if end[0] >= 0 else null


func _place(end: Array) -> Vector3:
	var on := _host_of(end)
	return on.global_transform * (end[3] as Vector3) if is_instance_valid(on) else end[3]


func _cord(slot: int, school: String, strut: bool, size: int, from: Vector3, v: Vector3) -> void:
	_untie(slot, false, 0.5)
	var w := duel.wizard(slot)
	var fx: SpellFx = SpellPresenter.director(duel.court).play({"form":"tether", "school":SpellPresenter.fx_school(school), "spell_school":school, "size":size,
		"from":from, "to":from + v.normalized() * 12.0, "view":"", "caster_fighter":w.f, "draw_only":true, "surface":"none", "tip":w.tip})
	if not is_instance_valid(fx):
		return
	if strut:
		fx.set_meta(&"earth_strut", true)
	fx.set_meta(&"tether_head", from)
	fx.impact_f = 1 << 30
	fx.at_release()
	fx.advance(1.0 / TetherFx.FPS, false, from)
	cords[slot] = {"fx": fx, "at": from, "v": v, "stuck": false, "strut": strut, "ring": null, "till": 0.0}


## It holds something: whoever cast it sees on his own screen how long he has for the other end.
func _hook(slot: int, end: Array) -> void:
	var line := _corded(slot)
	if line == null or cords[slot].stuck:
		return
	var row: Dictionary = cords[slot]
	var on := _host_of(end)
	row.stuck = true
	row.at = _place(end)
	line.fx.set_meta(&"tether_head", row.at)
	line.fx.to = row.at
	line.fx.normal = -(row.v as Vector3).normalized()
	line.fx.surface = SpellPresenter.surface_of(on) if on != null else "stone"
	line.fx.set_meta(&"nf_host", on)
	line._latch()
	line.fx.physical_contact.emit(line.fx.surface)
	if slot == int(duel.opts.get("local_slot", 1)):
		duel.casters[slot].set_meta(&"tether_tap", Callable())   # (his next press is the second end, not the end of a spell: Caster.in_grace)
		row.till = duel.clock + Tuning.f("tether.second_end_s")
		if not duel.headless() and is_instance_valid(duel.court.hud):
			row.ring = Cord.TieTimer.new()
			row.ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.ring.outward = row.strut
			duel.court.hud.add_child(row.ring)


func _shut(slot: int) -> void:
	var row: Dictionary = cords.get(slot, {})
	if row.is_empty():
		return
	if is_instance_valid(row.ring):
		row.ring.queue_free()
		row.ring = null
	if row.till > 0.0:
		row.till = 0.0
		duel.casters[slot].remove_meta(&"tether_tap")


func _tie(slot: int, end: Array) -> void:
	var line := _corded(slot)
	_shut(slot)
	if line != null:
		line.anchor_b(_host_of(end), _place(end))


func _stiff(slot: int, frozen: bool) -> void:
	var line := _corded(slot)
	if line == null or line.fx.has_meta(&"ice_rigid") == frozen:
		return
	if frozen:
		line.fx.set_meta(&"ice_rigid", true)
	else:
		line.fx.remove_meta(&"ice_rigid")
		line.fx._spawn("ice.impact", "thaw", line.mid(), Vector3.UP, line.fx.mult * 0.35, "")
	line.fx._cue("tether_snap" if not frozen else "impact", line.mid())


func _untie(slot: int, broke: bool, where: float) -> void:
	_shut(slot)
	var line := _corded(slot)
	if line != null:
		if line.state in ["latched", "tied"] and broke:
			line.snap(where)
		elif line.state in ["latched", "tied"]:
			line._end()
		else:
			line.fx.finish_now()
	cords.erase(slot)


func _written_fx(id: int) -> MarkFx:
	var fx: Variant = marks[id].fx if marks.has(id) else null
	return fx.nf as MarkFx if is_instance_valid(fx) and not fx.done else null


func _dart(slot: int, id: int, school: String, from: Vector3, v: Vector3, size: int) -> void:
	var fx: SpellFx = SpellPresenter.director(duel.court).play({"form":"mark", "school":SpellPresenter.fx_school(school), "spell_school":school, "size":size,
		"from":from, "to":from + v.normalized() * 30.0, "view":"", "caster_fighter":duel.wizard(slot).f, "draw_only":true, "surface":"none"})
	if not is_instance_valid(fx):
		return
	fx.set_meta(&"mark_position", from)
	fx.impact_f = 1 << 30
	fx.at_release()
	fx.advance(1.0 / MarkFx.FPS, false, from)
	marks[id] = {"fx": fx, "at": from, "v": v, "stuck": false, "gone": false}


## Where it sits: on the same limb or the same prop, at the same place of it. One who came late sees it there at once.
func _written(a: Array) -> void:
	if marks.has(a[1]) and (marks[a[1]].stuck or marks[a[1]].gone):
		return
	var on: Node3D = props[a[6]] if a[6] >= 0 else duel.wizard(a[4]).f.by_name.get(a[5])
	if not is_instance_valid(on):
		return
	var at := on.global_transform * (a[7] as Vector3)
	if not marks.has(a[1]):
		_dart(a[0], a[1], a[2], at, -(on.global_basis * (a[8] as Vector3)).normalized() * 10.0, a[3])
	var mark := _written_fx(a[1])
	if mark == null:
		return
	marks[a[1]].stuck = true
	marks[a[1]].on = on
	mark.fx.to = at
	mark.fx.normal = (on.global_basis * (a[8] as Vector3)).normalized()
	mark.fx.set_meta("nf_host", on)
	mark._land()
	mark.fx.physical_contact.emit(SpellPresenter.surface_of(on))


## The same slots, the same turn: the ring's clock starts with the row, half a delay after the host's.
func _ring(a: Array) -> void:
	var w := duel.wizard(a[1])
	if _turning(a[1]) != null:
		rings[a[1]].finish_now()
	var fx: SpellFx = SpellPresenter.director(duel.court).play({"form":"orbit", "school":SpellPresenter.fx_school(a[2]), "spell_school":a[2], "size":a[4],
		"charge":a[5], "from":w.tip(), "to":w.tip() + Vector3.FORWARD, "view":"", "caster_fighter":w.f, "draw_only":true, "surface":"none"})
	if not is_instance_valid(fx):
		return
	fx.set_meta(&"nf_centre", func() -> Vector3: return w.f.torso.global_position if is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso) else Vector3.ZERO)
	fx.set_meta(&"nf_copies", a[3] - 3)
	fx.at_release()
	fx.advance(1.0 / OrbitFx.FPS, false, w.tip())
	var ring := fx.nf as OrbitFx
	if ring == null:
		return
	if a[2] == "time":
		preload("res://scripts/duel/hour_orbit.gd").dress(ring)
	rings[a[1]] = fx


## The wand's own screen: his pen does not begin (DuelCommands), and everybody sees why.
func _cork(slot: int, left: float) -> void:
	var w := duel.wizard(slot)
	if corks.has(slot):
		if is_instance_valid(corks[slot].art):
			corks[slot].art.queue_free()
		if is_instance_valid(corks[slot].w):
			corks[slot].w.tip_light_off = false
		corks.erase(slot)
		duel.inputs[slot].remove_meta(&"corked")
	if left > 0.0:
		corks[slot] = {"end": duel.clock + left, "w": w, "art": Hush.mute(duel.court, w, left)}
		w.tip_light_off = true
		duel.inputs[slot].set_meta(&"corked", true)


func _physics_process(dt: float) -> void:
	if host:
		return
	for slot: int in corks.keys():
		if duel.clock >= float(corks[slot].end) + 0.3:   # (its last word was lost)
			_cork(slot, 0.0)
		elif is_instance_valid(corks[slot].art):
			corks[slot].art.track(duel.wizard(slot).tip(), float(corks[slot].end) - duel.clock)
	for slot: int in cords.keys():
		var row: Dictionary = cords[slot]
		if not row.stuck and _corded(slot) != null:
			row.at += (row.v as Vector3) * dt
			row.fx.set_meta(&"tether_head", row.at)
		elif is_instance_valid(row.ring):
			row.ring.ratio = clampf((float(row.till) - duel.clock) / Tuning.f("tether.second_end_s"), 0.0, 1.0)
			row.ring.queue_redraw()
	for id: int in marks.keys():
		var row: Dictionary = marks[id]
		if not is_instance_valid(row.fx) or row.fx.done:
			if row.gone or not row.stuck:
				marks.erase(id)
		elif not row.stuck and not row.gone:
			row.at += (row.v as Vector3) * dt
			row.fx.set_meta(&"mark_position", row.at)
	for slot: int in rings.keys():
		var ring := _turning(slot)
		if ring == null:
			rings.erase(slot)
		elif ring.state == "circling":
			ring.expire_f = 1 << 30   # (the host says when)
	for slot: int in _snap.keys():
		_snap[slot] -= 1
		for limb: VoxelPart in duel.wizard(slot).f.parts:
			if is_instance_valid(limb):
				limb.snap_drawing()
		if _snap[slot] <= 0:
			_snap.erase(slot)
	for id: int in shots.keys():
		var row: Dictionary = shots[id]
		row.age += dt
		if not row.out:
			row.at += row.v * dt
		if row.age > 5.0:
			row.out = true
		if is_instance_valid(row.art):
			row.art.follow(dt, row.at, row.v, not row.out)
		elif row.out:
			shots.erase(id)
	for slot: int in doors.keys():
		for art: Variant in doors[slot].art:
			if is_instance_valid(art):
				art.pose(duel.clock, doors[slot].art.size() == 2, float(doors[slot].end) - duel.clock)
	for slot: int in boots.keys():
		var row: Dictionary = boots[slot]
		if not is_instance_valid(row.f) or not row.f.alive:
			_boots(slot, 0.0)
			continue
		if is_instance_valid(row.art):
			# (his speed as the poses tell it: a still pose keeps the last one)
			var now: Vector3 = row.f.torso.global_position
			row.art.paint(row.f, now.distance_to(row.was) > 0.004, float(row.end) - duel.clock)
			row.was = now


func _exit_tree() -> void:
	for slot: int in boots:
		if is_instance_valid(boots[slot].art):
			boots[slot].art.queue_free()
	boots.clear()
