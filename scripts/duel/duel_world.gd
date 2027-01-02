extends RefCounted
## Ordered, reliable world events for one seeded DuelMatch court. The round number
## lives in the transport envelope. No Object, callable or scene path on the wire.
## Slots in the initial Breakable array stay fixed even as entries disappear.
## Spell walls have their own lifetimes. Only the host executes DuelSpells.

const MAX_BATCH := 512
const MAX_PROPS := 4096
const MAX_FX := 128
const Curl := preload("res://scripts/duel/party_shaving.gd")
const Spring := preload("res://scripts/duel/party_spring.gd")
const Smash := preload("res://scripts/duel/party_smash.gd")
const Heave := preload("res://scripts/duel/party_heave.gd")
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const Wire := preload("res://scripts/duel/friends_wire.gd")
const MAX_SLAMS := 16 # One landing per player across two physics ticks.
const SHAPES := ["front", "cone", "corridor", "cloud", "pool", "roll", "ring", "burst", "fan",
	"wave", "vortex", "star", "lift", "drip", "line", "plane", "orbit", "grip"]
const SURFACES := ["body", "ward", "floor", "wood", "stone", "none", "water", "metal"]
var _court: Courtyard
var _host := false
var _local_slot := 1
var _director: VfxDirector
var _props: Array = []
var _fuel := {}
var _surfaces: SurfaceView
var _pending: Array = []
var _party := false
var _spring_enabled := false
var _shavings: Curl
var _curls: Array = []
var _prefer_curls := true
var _slams: Array = []
var _heaves: Heave
var _whole: Whole
var _ahead := 0      # a guest: props the batch he is reading brings with it
var _slam_due := false
var _live := {}
var _last_id := 0
var _last_bolt := []
var _fan_count := 0
var _generation := 0
var _lethal := {}
var _mixes := {}
var _fields := {}
var _next_field := 0
var _magic: Wire               # a friends' room's own rows (null in every other)


# A replica's Matter node is frozen. Replay only the host's removals,
# feedback and steam, never a second heat or damage simulation.
class SurfaceView extends Node:
	var paint := preload("res://scripts/spells/prop_fire.gd").new()
	var clouds := []

	func obscures(a: Vector3, b: Vector3) -> bool:
		return Matter.clouds_obscure(clouds, a, b)

	func apply(b: Breakable, a: Array) -> void:
		match a[0]:
			"light":
				if not paint.fires.has(b.pid) and paint.fires.size() >= MAX_FX:
					return
				paint.fires[b.pid] = {"body": b, "at": a[2], "time": 0.0, "life": Tuning.f("matter.burn_spot_s")}
			"char":
				b._assemble()
				if a[3] >= 0:
					b.burn_away(a[3])
				b.hp = a[4]
				if b.hp <= 0.0 and not b.broken:
					b.collapse(a[2], Vector3.DOWN, Breakable.J_MIN)
				if paint.fires.has(b.pid):
					paint.fires[b.pid].at = a[2]
			"douse":
				paint._out(b.pid)
			"steam":
				paint._cloud(self, b.pid, a[2])
		set_physics_process(not paint.fires.is_empty() or not clouds.is_empty())

	func _physics_process(dt: float) -> void:
		for id: int in paint.fires.keys():
			var f: Dictionary = paint.fires[id]
			f.life -= dt
			f.time += dt
			if not is_instance_valid(f.body) or f.body.broken or f.life <= 0.0:
				paint._out(id)
			else:
				paint._show_fire(self, id, f)
		paint._tick_steam(self, dt)
		if paint.fires.is_empty() and clouds.is_empty():
			set_physics_process(false)


# A replica has no SpellMix node, so a pool can never apply a second hit locally.
class Field extends VoxelShape:
	const Art := preload("res://scripts/ordan/vfx/mixed_fx.gd")
	var rules: Dictionary = Tuning.value("combo.duel")
	var data := {}
	var age := 0.0
	var kind := ""
	var schools: PackedStringArray

	func obscures(a: Vector3, b: Vector3) -> bool:
		return age < float(data.life) and DuelSpells.SpellMix.field_obscures(kind, data, age, rules, a, b)

	func refresh(a: Array) -> void:
		schools = a[2].split("+")
		kind = a[3]
		data = {"shape": a[4], "at": a[5], "to": a[6], "radius": a[7], "life": a[9]}
		age = a[8]
		_process(0.0)

	func _process(dt: float) -> void:
		age += dt
		if age >= float(data.life):
			queue_free()
		else:
			Art.draw(self, data, age, kind, schools[0], schools[1])


func bind(m: DuelMatch, is_host: bool) -> void:
	_local_slot = int(m.opts.get("local_slot", 1))
	# A resumed connection keeps the original prop indices and running effects.
	if is_instance_valid(_court) and _court == m.court and is_host == _host:
		return
	_generation += 1
	_host = is_host
	_spring_enabled = Spring.enabled(m.opts)
	_party = m.opts.get("party", false) and not m.opts.get("ranked", false)
	_court = m.court
	_director = SpellPresenter.director(_court)
	_pending = []
	_curls = []
	_prefer_curls = true
	_shavings = null
	if Curl.enabled(m.opts):
		if is_host:
			_shavings = _court.get_node_or_null("PartyShavings") as Curl
			if _shavings != null:
				_shavings.peeled.connect(_curl.bind(_generation))
				_shavings.trimmed.connect(_trim.bind(_generation))
		else:
			_shavings = Curl.attach(m, false) as Curl
	_slams = []
	_slam_due = false
	_live.clear()
	_props.clear()
	_fuel.clear()
	_surfaces = null
	_last_id = 0
	_last_bolt.clear()
	_fan_count = 0
	_lethal.clear()
	_mixes.clear()
	_fields.clear()
	_next_field = 0
	for b: Breakable in Breakable.all:
		if not _court.is_ancestor_of(b):
			continue
		_register(b, _props.size())
	_magic = Wire.attach(m, is_host, _props) as Wire
	_whole = Whole.of(_court)
	if is_host:
		_whole.told.connect(_moved.bind(_generation))
	_heaves = _court.get_node_or_null(^"PartyHeave")
	if is_host:
		if _heaves != null:
			_heaves.told.connect(_heave.bind(_generation))
		_court.matter.surface.reaction.connect(_surface.bind(_generation))
		_court.knock.crash.wounded.connect(_crash.bind(_generation))
		if _party:
			_court.knock.wall_slam.connect(_slam.bind(_generation))
			_court.knock.saw_stars.connect(_stars.bind(_generation))
			_court.knock.smashed.connect(_smash.bind(_generation))
			var slide := _court.get_node_or_null("PartySlide")
			if slide != null:
				slide.patch_started.connect(_slide.bind(_generation))
		for slot in _court.wizards.size():
			var caster: Caster = m.casters[slot]
			# Connected after DuelSpells.execute, so this sees the actual copies,
			# placements and backfires, never an uncommitted orb or preview.
			caster.cast.connect(_cast.bind(slot, _generation))
	else:
		_court.structure.set_physics_process(false)
		_court.child_entered_tree.connect(_cosmetic_rubble)
		# Nested venues (the Great Library) emit their debris under the hall.
		var room := _court.structure.get_parent()
		if room != _court:
			room.child_entered_tree.connect(_cosmetic_rubble)


## The world's own number for a thing that can break; one that a spell brings in the middle of a round gets the next.
func _register(b: Breakable, i: int) -> void:
	while _props.size() <= i:
		_props.append(null)
	_props[i] = b
	# Servers look up slots by local prop ID. Guests retain each slot's
	# limit even after a prop vanishes, so a late douse cannot invalidate
	# a whole batch of legitimate events for other objects.
	if b.kind in _court.matter.surface.FUEL:
		if _host:
			_fuel[b.pid] = i
		else:
			var model := Breakable.template(b.model) if b.has_chunk_model else {}
			_fuel[i] = {"hp": b.hp_max, "parts": model.get("names", []).size()}
	if _host:
		b.hit.connect(_hit.bind(i, _generation))
		# Stacked drums and whole falling blocks leave without emitting broke.
		b.tree_exiting.connect(_gone.bind(i, _generation))
	if is_instance_valid(_magic):
		_magic.home._index[b.get_instance_id()] = i   # (a table a spell brought can be woken and marked like the hall's own)


## A whole thing a spell moves (WholeMover), in the one queue with its blows.
func _moved(op: String, b: Breakable, d: Array, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var i := _props.find(b)
	if op == "new" and i < 0:
		i = _props.size()
		_register(b, i)
	var event := ["whole", i, op] + d
	if _valid(event):
		_pending.append(event)


func _curl(serial: int, at: Vector3, line: Vector3, hand: int, born: float, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var event := ["wood_curl", serial, at, line, hand, born]
	if _curls.size() < Curl.LIMIT * 2 and _valid(event):
		_curls.append(event)


func _trim(serial: int, reach: float, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var event := ["wood_trim", serial, reach]
	if not _valid(event):
		return
	for row: Array in _curls:
		if row[0] == "wood_trim" and row[1] == serial:
			row[2] = minf(row[2], reach)
			return
	if _curls.size() < Curl.LIMIT * 2:
		_curls.append(event)


func _slide(kind: String, start: Vector3, end: Vector3, radius: float, life: float, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var event := ["slide", 0, kind, start, end, radius, life]
	if _slams.size() < MAX_SLAMS and _valid(event):
		_slams.append(event)


func _slam(at: Vector3, normal: Vector3, speed: float, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	# No object or spell ID is needed. The host already resolved the collision.
	var event := ["slam", 0, at, normal, speed]
	if _slams.size() < MAX_SLAMS and _valid(event):
		_slams.append(event)


## It was his head: the stars go round it for the guests too.
func _stars(slot: int, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var event := ["stars", slot]
	if _slams.size() < MAX_SLAMS and _valid(event):
		_slams.append(event)


## An aimed throw's crash or the floor he ploughs (PartySmash.show): a picture for the guests.
func _smash(what: String, at: Vector3, dir: Vector3, mps: float, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var event := ["smash", 0, what, at, dir.normalized(), mps]
	if _slams.size() < MAX_SLAMS and _valid(event):
		_slams.append(event)


## A piece of furniture in somebody's telekinetic grip (PartyHeave). In the one queue with its blows: the place of the
## break must come before the break.
func _heave(b: Breakable, phase: String, slot: int, at: Vector3, yaw: float, v: Vector3, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var event := ["heave", _props.find(b), phase, slot, at, yaw, v]
	if _valid(event):
		_pending.append(event)


## For a guest who comes back into the round: where the furniture stands now.
func again() -> void:
	if _host and is_instance_valid(_heaves):
		for row: Array in _heaves.rows():
			_heave(row[0], row[1], row[2], row[3], row[4], row[5], _generation)
	if _host and is_instance_valid(_whole):
		for row: Array in _whole.rows():
			_moved(row[0], row[1], row[2], _generation)


func _crash(slot: int, part: int, on: Vector3, n: Vector3, kind: String, over: float, tear: float, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	var event := ["crash", slot, part, on, n, kind, over, tear]
	if _slams.size() < MAX_SLAMS and _valid(event):
		_slams.append(event)


func _surface(pid: int, cue: Array, gen: int) -> void:
	if not _host or gen != _generation or not _fuel.has(pid):
		return
	var event := cue.duplicate()
	event.insert(1, _fuel[pid])
	_pending.append(event)


func _cosmetic_rubble(child: Node) -> void:
	# Debris can settle against the scenery. It may not strike either wizard.
	if child is Breakable.Piece or child is FallingBlock or child is FallingShaft:
		var body := child as RigidBody3D
		body.collision_layer = 0
		body.collision_mask = VoxelPart.LAYER_WORLD


func _hit(b: Breakable, at: Vector3, J: float, dir: Vector3, index: int, gen: int) -> void:
	if _host and gen == _generation:
		if b.hp <= 0.0:
			_lethal[index] = true
		_pending.append(["hit", index, at, J, dir, maxf(b.hp, 0.0), mini(b.crowd, 255)])


func _gone(index: int, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_court) or _court.is_queued_for_deletion():
		return
	if _lethal.has(index) or not is_instance_valid(_court.structure):
		return
	var b: Breakable = _props[index]
	var falling := b.node >= 0 and _court.structure.state[b.node] == Structure.FALLING
	_pending.append(["gone", index, falling])


func _cast(ev: CastEvent, slot: int, gen: int) -> void:
	if not _host or gen != _generation or not is_instance_valid(_director):
		return
	if ev.has_meta("shared_with") and _court.rules.teams:
		_pending.append(["shared", slot, ev.spec.subject, ev.spec.payload])
	for fx: SpellFx in _director.effects:
		if not is_instance_valid(fx) or fx.id <= _last_id or not fx.has_meta("spell_form"):
			continue
		if fx.form not in SpellPresenter.FORMS_FX and not (_spring_enabled and fx is RaiseFx and fx.has_meta("party_spring")) \
				and not (fx is RaiseFx and _risen(fx.school, fx.school2)):
			continue
		if not fx.has_meta("caster_fighter") or fx.get_meta("caster_fighter") != ev.caster.f:
			continue
		_last_id = fx.id
		if fx.has_meta("mixed_cast"):
			var mix: Node = fx.get_meta("mixed_cast")
			_mixes[mix.get_instance_id()] = mix
		_pending.append(["cast", fx.id, slot, fx.form, fx.school, fx.school2, fx.from, fx.to,
			fx.size, fx.charge, fx.J, ev.spec.duration_s, fx.variant])
		_live[fx.id] = {"fx": fx, "reported": false, "sample": -1}


## What comes up from the floor only in a friends' room.
func _risen(school: Variant, second: Variant) -> bool:
	return _magic != null and school is String and second is String and second == "" and Friends.opens(school, "raise", 1, true)


func drain() -> Array:
	if not _host or not is_instance_valid(_court):
		return []
	if is_instance_valid(_magic):
		_pending.append_array(_magic.drain())
	for id: int in _live.keys():
		var state: Dictionary = _live[id]
		if not is_instance_valid(state.fx) or state.fx.done:
			_pending.append(["end", id])
			_live.erase(id)
			continue
		var fx: SpellFx = state.fx
		if state.reported:
			continue
		match fx.form:
			"bolt":
				if fx.solid_hit.has("at") and fx.solid_hit.has("normal"):
					_pending.append(["impact", id, fx.solid_hit.at, fx.solid_hit.normal, fx.surface])
					state.reported = true
				elif fx.struck_at.is_finite():
					_pending.append(["impact", id, fx.struck_at, -fx.aim, fx.surface])
					state.reported = true
			"wall":
				if fx.wall != null and fx.wall.break_f >= 0:
					_pending.append(["break", id])
					state.reported = true
			"rune":
				if fx.rune != null and (fx.rune.trig_f > 0 or fx.rune.expired):
					_pending.append(["rune", id, fx.rune.C, fx.rune.expired])
					state.reported = true
			"beam":
				var beam := fx as BeamFx
				if beam != null and beam.f >= beam.stop_f:
					_pending.append(["stop", id])
					state.reported = true
				elif beam != null and beam.f >= int(state.sample) + 4 and beam.contact.has("point"):
					state.sample = beam.f
					_pending.append(["aim", id, beam.contact.point])
	_fields_tick()
	# Unknown events can invalidate a whole batch on an older peer.
	# Keep each cosmetic family separate and alternate under constant
	# load, leaving at least every other tick for ordinary world events.
	if _pending.is_empty() or _slam_due:
		if not _curls.is_empty() and (_prefer_curls or _slams.is_empty()):
			var shavings := _curls
			_curls = []
			_prefer_curls = false
			_slam_due = false
			return shavings
		if not _slams.is_empty():
			var cues := _slams
			_slams = []
			_prefer_curls = true
			_slam_due = false
			return cues
	_slam_due = not _slams.is_empty() or not _curls.is_empty()
	var out := _pending
	_pending = []
	return out


# Active reactions may outlive the missile. Send their footprint at birth,
# after motion (at most 20 Hz), and at removal, including early dispersal.
func _fields_tick() -> void:
	var seen := {}
	for key: int in _mixes.keys():
		if not is_instance_valid(_mixes[key]):
			_mixes.erase(key)
			continue
		var mix: Variant = _mixes[key]
		for v: Dictionary in mix.active:
			if float(v["until"]) <= mix.age:
				continue
			var id := -1
			for n: int in _fields:
				if is_same(_fields[n].field, v):
					id = n
					break
			if id < 0:
				_next_field += 1
				id = _next_field
				_fields[id] = {"field": v, "sample": -1.0, "previous": []}
			seen[id] = true
			var state: Dictionary = _fields[id]
			if mix.age - float(state.sample) < 0.05:
				continue
			state.sample = mix.age
			var pose := [v.shape, v.at, v.to, v.radius, v["until"]]
			if pose == state.previous:
				continue
			state.previous = pose
			_pending.append(["field", id, mix.key, mix.kind, v.shape, v.at, v.to,
				v.radius, mix.age - float(v.born), float(v["until"]) - float(v.born)])
	for id: int in _fields.keys():
		if not seen.has(id):
			_pending.append(["clear", id])
			_fields.erase(id)


static func _vec(v: Variant) -> bool:
	return v is Vector3 and v.is_finite() and v.length_squared() < 1.0e8


static func _scalar(v: Variant, limit: float) -> bool:
	return (v is float or v is int) and is_finite(v) and v >= 0.0 and v <= limit


func _valid(a: Variant) -> bool:
	if not a is Array or a.size() < 2 or not a[0] is String or not a[1] is int or a[1] < 0 or a[1] > 2147483647:
		return false
	match a[0]:
		"light", "char", "steam", "douse":
			if not _fuel.has(a[1]):
				return false
			if a[0] == "douse":
				return a.size() == 2
			if a[0] == "char":
				return a.size() == 5 and _vec(a[2]) and a[3] is int and a[3] >= -1 and a[3] < _fuel[a[1]].parts and _scalar(a[4], _fuel[a[1]].hp)
			return a.size() == 3 and _vec(a[2])
		"hit":
			return a.size() == 7 and a[1] < maxi(_props.size(), _ahead) and _vec(a[2]) and _scalar(a[3], 1.0e6) and _vec(a[4]) and _scalar(a[5], 1.0e7) \
				and a[6] is int and a[6] >= 0 and a[6] <= 255
		"gone":
			return a.size() == 3 and a[1] < maxi(_props.size(), _ahead) and a[2] is bool
		"shared":
			return _court.rules.teams and a.size() == 4 and a[1] < _court.wizards.size() \
				and a[2] is String and a[3] is String and a[2] in VfxData.arr("vfx.bolt_schools") and a[3] in VfxData.arr("vfx.bolt_schools")
		"cast":
			if a.size() != 13 or not a[2] is int or a[2] < 0 or a[2] >= _court.wizards.size() or not a[3] is String:
				return false
			if a[3] not in SpellPresenter.FORMS_FX and not (_spring_enabled and a[3] == "raise" \
					and a[4] is String and a[4] == "earth" and a[5] is String and a[5] == "" and a[12] in ["", "perfect"]) \
					and not (a[3] == "raise" and _risen(a[4], a[5]) and a[12] in ["", "perfect"]):
				return false
			var schools := VfxData.arr("vfx.bolt_schools")
			if a[3] == "rune" and a[4] is String and _magic != null and Friends.academy(a[4]) and Friends.opens(a[4], "rune", 1, true):
				schools = schools + [a[4]]
			if not a[4] is String or a[4] not in schools or not a[5] is String or (a[5] != "" and a[5] not in schools):
				return false
			return _vec(a[6]) and _vec(a[7]) and a[8] is int and a[8] in [0,1,2] and _scalar(a[9], 100.0) and _scalar(a[10], 1.0e6) and _scalar(a[11], 180.0) and a[12] is String and a[12] in ["", "backfire", "crumble", "perfect", "mix:" + a[5]]
		"impact":
			return a.size() == 5 and _vec(a[2]) and _vec(a[3]) and a[4] is String and a[4] in SURFACES
		"wood_curl":
			return _party and is_instance_valid(_shavings) and a.size() == 6 and a[1] > 0 \
				and _vec(a[2]) and a[2].y >= 0.16 and a[2].y <= 1.9 and _vec(a[3]) and is_zero_approx(a[3].y) \
				and a[3].length() >= Curl.LANE_MIN - 0.00001 and a[3].length() <= Curl.REACH + 0.00001 \
				and a[4] is int and a[4] in [-1, 1] and a[5] is float and _scalar(a[5], 3600.0)
		"wood_trim":
			return _party and is_instance_valid(_shavings) and a.size() == 3 and a[1] > 0 \
				and a[2] is float and _scalar(a[2], Curl.REACH + 0.00001) and (a[2] == 0.0 or a[2] >= Curl.LANE_MIN - 0.00001)
		"slide":
			return _party and a.size() == 7 and a[1] == 0 and a[2] is String and a[2] in ["water", "ice", "frost_star"] \
				and _vec(a[3]) and _vec(a[4]) and a[3].distance_to(a[4]) <= 5.0 and absf(a[3].y) <= 0.2 \
				and absf(a[3].y - a[4].y) <= 0.05 and _scalar(a[5], 2.0) and a[5] > 0.0 and _scalar(a[6], 3.0) and a[6] > 0.0
		"slam":
			return _party and a.size() == 5 and a[1] == 0 and _vec(a[2]) and _vec(a[3]) \
				and a[3].is_normalized() and absf(a[3].y) <= 0.5 and _scalar(a[4], 40.0) and a[4] >= 0.1
		"stars":
			return _party and a.size() == 2 and a[1] >= 0 and a[1] < _court.wizards.size()
		"smash":
			return _party and a.size() == 6 and a[1] == 0 and a[2] is String and a[2] in Smash.KINDS and _vec(a[3]) and _vec(a[4]) \
				and a[4].is_normalized() and _scalar(a[5], 40.0) and a[5] >= 0.1
		"heave":
			return _party and is_instance_valid(_heaves) and a.size() == 7 and a[1] < maxi(_props.size(), _ahead) and a[2] is String and a[2] in Heave.PHASES \
				and a[3] is int and a[3] >= 0 and a[3] < _court.wizards.size() and _vec(a[4]) and a[5] is float and is_finite(a[5]) and absf(a[5]) <= 3.2 \
				and _vec(a[6]) and a[6].length() <= 12.0 and (a[1] >= _props.size() or not is_instance_valid(_props[a[1]]) or _props[a[1]].is_in_group(Heave.GROUP))
		"whole":
			return is_instance_valid(_whole) and a.size() > 3 and a[2] is String and a[1] < (MAX_PROPS if a[2] == "new" else maxi(_props.size(), _ahead)) \
				and Whole.row_ok(a[2], a.slice(3)) and (a[2] == "new" or a[1] >= _props.size() or not is_instance_valid(_props[a[1]]) or not _props[a[1]].masonry)
		"crash":
			return a.size() == 8 and a[1] < _court.wizards.size() and a[2] is int and a[2] >= 0 and a[2] < _court.wizards[a[1]].f.parts.size() and _vec(a[3]) and a[3].length() <= 2.0 \
				and _vec(a[4]) and a[4].is_normalized() and a[5] is String and (Tuning.value("knockback.crash").matter as Dictionary).has(a[5]) \
				and _scalar(a[6], 20.0) and _scalar(a[7], 20.0)
		"rune":
			return a.size() == 4 and _vec(a[2]) and a[3] is bool
		"aim":
			return a.size() == 3 and _vec(a[2])
		"field":
			if a.size() != 10 or not a[2] is String or not a[3] is String or not a[4] is String or a[4] not in SHAPES:
				return false
			var rules: Dictionary = Tuning.value("combo.duel_profiles")
			return rules.has(a[2]) and a[3] in [rules[a[2]].id, "inverse"] and _vec(a[5]) and _vec(a[6]) \
				and _scalar(a[7], 128.0) and _scalar(a[8], 180.0) and _scalar(a[9], 180.0) and a[8] < a[9]
		"break", "stop", "end", "clear":
			return a.size() == 2
	return is_instance_valid(_magic) and _magic.valid(a)


func apply(events: Array) -> bool:
	if _host or not is_instance_valid(_court) or not is_instance_valid(_director) or events.size() > MAX_BATCH:
		return false
	var slams := 0
	var curls := 0
	var trims := 0
	_ahead = 0
	for a in events:
		if not _valid(a):
			return false
		if a[0] == "whole" and a[2] == "new":
			_ahead = maxi(_ahead, a[1] + 1)
		if a[0] == "wood_curl":
			curls += 1
			if curls > Curl.LIMIT:
				return false
		if a[0] == "wood_trim":
			trims += 1
			if trims > Curl.LIMIT:
				return false
		if a[0] in ["slam", "slide", "crash", "smash", "stars"]:
			slams += 1
			if slams > MAX_SLAMS:
				return false
	for a: Array in events:
		match a[0]:
			"hit", "gone":
				_prop(a)
			"heave":
				if is_instance_valid(_props[a[1]]):
					_heaves.receive(_props[a[1]], a[2], a[3], a[4], a[5], a[6])
			"whole":
				if a[2] == "new":
					if a[1] >= _props.size() or not is_instance_valid(_props[a[1]]):
						var b: Breakable = _whole.receive("new", null, a.slice(3))
						if b != null:
							_register(b, a[1])
				elif a[1] < _props.size() and is_instance_valid(_props[a[1]]):
					_whole.receive(a[2], _props[a[1]], a.slice(3))
			"wood_curl", "wood_trim":
				_shavings.receive(a)
			"slide":
				preload("res://scripts/duel/school_fx.gd").patch(_court, a[2], a[3], a[4], a[5], a[6])
			"slam":
				preload("res://scripts/duel/party_throw.gd").show_slam(a[2], a[3], a[4])
			"stars":
				var struck: Wizard = _court.wizards[a[1]]
				if is_instance_valid(struck):
					preload("res://scripts/duel/party_throw.gd").show_stars(struck.f)
			"smash":
				Smash.show(a[2], a[3], a[4], a[5])
			"crash":
				preload("res://scripts/spells/crash_wounds.gd").receive(_court.wizards[a[1]].f, a[2], a[3], a[4], a[5], a[6], a[7])
			"light", "char", "steam", "douse":
				if not is_instance_valid(_props[a[1]]):
					continue
				if _props[a[1]].broken and a[0] in ["light", "char"]:
					continue
				if not is_instance_valid(_surfaces):
					_surfaces = SurfaceView.new()
					_court.get_node("DuelSpells").add_child(_surfaces)
				_surfaces.apply(_props[a[1]], a)
			"shared":
				var players := _court.wizards.size()
				if RoundRules.team_leader(a[1], players) == RoundRules.team_leader(_local_slot, players):
					preload("res://scripts/duel/team_cast.gd").show_pair(_court.hud, a[2], a[3])
			"cast":
				_play(a)
			"field", "clear":
				_field(a)
			"bend":
				_bend(a)
			"spell", "turn", "land", "lost", "doors", "cross", "boots", "cork", "ring", "ring_spend", "ring_end", "images", "mark", "stamp", "unmark", "rime", "cord", "cord_a", "cord_b", "cord_pull", "cord_end", "march", "cue", "pen", "book":
				_magic.apply(a)
			_:
				_update(a)
	return true


func _field(a: Array) -> void:
	var id: int = a[1]
	if a[0] == "clear":
		if is_instance_valid(_fields.get(id)):
			_fields[id].queue_free()
		_fields.erase(id)
		return
	if not is_instance_valid(_fields.get(id)) or _fields[id].is_queued_for_deletion():
		if _fields.size() >= MAX_FX:
			return
		var node := Field.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_court.get_node("DuelSpells").add_child(node)
		_fields[id] = node
	_fields[id].refresh(a)


func _prop(a: Array) -> void:
	if a[1] >= _props.size() or not is_instance_valid(_props[a[1]]):
		return
	var b: Breakable = _props[a[1]]
	if b.broken:
		return
	if a[0] == "gone":
		if a[2] and b.masonry:
			b.fall_whole(Structure.CAUSE_FELL)
		else:
			Breakable.Smash.crumble(b)
		return
	var hp := float(a[5])
	# told() cannot emit hit, which would run gameplay callbacks again.
	# The same lean must precede the chip on both sides of the connection.
	var venue := b.get_parent()
	if venue is GreatLibrary and b in venue.cases:
		venue._on_case_hit(b, a[2], a[3], a[4])
	if hp == 0.0 and b.masonry:
		# Structure is not ticking here. Do not leave a burst on its deferred queue.
		b.broken = true
		b.burst_now(a[2], a[4], a[3])
	else:
		b.told(a[2], a[3], a[4], hp == 0.0, a[6])
	b.hp = hp


# One host drawing can fan out into adjacent Bolt events. Keep only the last
# accepted Bolt across packet boundaries. The server can split a batch at 128.
# Match its exact cast data and the angular step that DuelSpells uses for copies.
func _fan_copy(a: Array) -> bool:
	if _last_bolt.is_empty() or _fan_count >= Tuning.i("casting.max_copies"):
		return false
	var last_id: int = _last_bolt[1]
	if a[1] != last_id + 1 or not _live.has(last_id):
		return false
	for index in [2, 4, 5, 6, 8, 9, 10, 11, 12]:
		if a[index] != _last_bolt[index]:
			return false
	var old_ray: Vector3 = _last_bolt[7] - _last_bolt[6]
	var new_ray: Vector3 = a[7] - a[6]
	var expected := old_ray.rotated(Vector3.UP, deg_to_rad(Tuning.f("spell.copy_spread_deg")))
	return old_ray.length_squared() > 0.99 and new_ray.distance_squared_to(expected) < 0.000001


func _guest_release(a: Array, w: Wizard, fx: SpellFx) -> void:
	if a[12] in ["backfire", "crumble"] or not is_instance_valid(_court.sound):
		return
	if a[3] == "bolt":
		var copy := _fan_copy(a)
		_last_bolt = a.duplicate()
		_fan_count = _fan_count + 1 if copy else 1
		if copy:
			return
	# Only the host knows the drawn spell. Preserve its transmitted pair order.
	# A missing second school is never inferred from a pose or a colour.
	_court.sound.spell_release(a[4], a[5], a[3], a[6], String(w.name), fx)


func _play(a: Array) -> void:
	var id: int = a[1]
	if id <= _last_id or _live.size() >= MAX_FX:
		return
	_last_id = id
	var w: Wizard = _court.wizards[a[2]]
	var mine := w.slot == _local_slot
	var o := {"draw_only": true, "caster_fighter": w.f, "view": "caster" if mine else "",
		"threat": not mine, "school": a[4], "school2": a[5], "from": a[6], "to": a[7],
		"size": a[8], "charge": a[9], "J": a[10], "hold_s": a[11], "variant": a[12]}
	match a[3]:
		"wall":
			o["meta"] = {"wall_hold_s": a[11], "wall_preview": false}
		"rune":
			o["meta"] = {"rune_wait_s": a[11], "rune_preview": false, "rune_auto": false}
			o["surface"] = "stone"
		"nova":
			o["origin"] = Vector3(w.f.torso.global_position.x, 0, w.f.torso.global_position.z)
		"beam":
			o["tip"] = w.tip
	var fx := SpellPresenter.play(_director, a[3], o)
	if not is_instance_valid(fx):
		return
	_live[id] = fx
	if fx is RaiseFx:
		# Only the authority owns the column, the riders and their impulses.
		fx.at = a[7]
		if a[4] == "earth":
			Spring.configure(fx, a[11])
		else:
			fx.hold_end_f = fx.top_f + roundi(a[11] * fx.FPS)
			fx.end_done_f = fx.hold_end_f + int(RaiseData.dict("raise.frames").end)
	if fx is BeamFx:
		var beam := fx as BeamFx
		var target := {"point": a[7]}
		beam.set_meta("remote_target", target)
		beam.aim_fn = func(_time: float) -> Vector3: return target.point
		beam.contact_fn = func(_from: Vector3, dir: Vector3, _range: float) -> Dictionary:
			return {"point": target.point, "hit": true, "normal": -dir, "surface": "stone", "collider": null}
	_guest_release(a, w, fx)


## An ordinary bolt came out of a friend's door: its picture goes on from there along its new way.
func _bend(a: Array) -> void:
	var fx: Variant = _live.get(a[1])
	if not is_instance_valid(fx) or fx.form != "bolt" or fx.struck_at.is_finite():
		return
	var bolt: SpellFx = fx
	var from: Vector3 = a[2]
	var pace: float = a[3].length()
	var way: Vector3 = a[3] / pace
	var began := bolt.t
	bolt.aim = way
	bolt.to = from + way * 30.0
	bolt.impact_f = bolt.f + int(ceil(30.0 / pace * SpellFx.FPS))
	bolt._ride_prev = Vector3.INF
	bolt._flight_path = func() -> Vector3: return from + way * pace * (bolt.t - began)
	_magic._pulse(a[2])


func _update(a: Array) -> void:
	var id: int = a[1]
	if not is_instance_valid(_live.get(id)):
		_live.erase(id)
		return
	var fx: SpellFx = _live[id]
	match a[0]:
		"impact":
			if fx.form == "bolt":
				fx.strike(a[2], a[3], a[4])
		"break":
			if fx.wall != null:
				fx.wall.start_break(true, fx.wall.fwd)
		"rune":
			if fx.rune != null and not fx.rune.expired and fx.rune.trig_f < 0:
				if a[3]:
					fx.rune._expire()
				else:
					fx.rune.C = a[2]
					fx.rune.trig_f = maxi(fx.f + 1, fx.rune.carved_f + 1)
		"aim":
			if fx is BeamFx:
				fx.get_meta("remote_target").point = a[2]
		"stop":
			if fx is BeamFx:
				var beam := fx as BeamFx
				beam.stop_f = mini(beam.stop_f, beam.f + 1)
		"end":
			_live.erase(id)
			if fx is RaiseFx and fx.school == "ice" and fx.f < fx.hold_end_f and not fx._shattered:
				fx._shatter()       # (before its time: it was broken. It goes by its own clock after that)
				fx.end_done_f = fx.f + 30
				return
			SpellPresenter.drop(fx)
