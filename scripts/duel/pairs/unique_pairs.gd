extends Node
## The home of ordered pairs that own their whole spell, in every form. The School Lab, an offline duel of two whose books hold
## both schools of a pair, and the campaign's creature rooms attach it (rooms.gd says what each allows); ranked and network
## duels do not. One paid drawing = one PairCast.
## docs/tech/unique_pairs.md says how to add a pair.
const NAME := "UniquePairs"
const Rooms := preload("res://scripts/duel/pairs/rooms.gd")
const Bolt := preload("res://scripts/duel/school_bolt.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const Release := preload("res://scripts/duel/pairs/release.gd")
const RoomWater := preload("res://scripts/duel/pairs/room_water.gd")
const Scar := preload("res://scripts/duel/pairs/scar.gd")
const FieldNotes := preload("res://scripts/ordan/book/field_notes.gd")
const FILE := "res://data/pairs.json"
static var _table := {}

signal said(cast: Node, event: String)
var court: Courtyard
var duel: DuelMatch                   # null in a story room
var room: Rooms.Room
var serial := 200000000
var casts: Array = []
var water_floor: RoomWater
var scar: Node3D                     # the floor's memory: scorch, frost, smoke
var last: Node
var _spread_in := 0.0
var _waits := false
var met_J := 0.0                      # while a contact is told (touch): the momentum that body came with, N s


## Every pair that owns its spell: "first+second" -> {script, tuning, forms, bot}. One row of data and one script per pair.
static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_table.erase("_about")
	return _table


## Extra endings a chosen pair of symbols may be drawn with ([]: nothing of its own).
static func forms_of(symbols: Array) -> Array:
	if symbols.size() not in [1, 2]:
		return []
	var ids := symbols.map(func(sym): return GlyphBank.school_entry(sym).get("id", ""))
	return (table().get(ids[0] + "+" + (ids[1] if ids.size() == 2 else ""), {}).get("forms", []) as Array).duplicate()


## The pairs whose two schools these symbols hold: ["nature+fire", ...]. Only what a duel may draw counts (`forms` empty: any form).
static func in_book(symbols: Array, forms := []) -> Array:
	var ids := symbols.map(func(sym): return GlyphBank.school_entry(sym).get("id", ""))
	return table().keys().filter(func(key):
		var two: PackedStringArray = key.split("+")
		return two[0] in ids and (two[1] == "" or two[1] in ids) \
			and (forms.is_empty() or (table()[key].forms as Array).any(func(f): return f in forms)))


static func attach(c: Courtyard) -> Node:
	return _join(c, Rooms.of_match(c))


## An ordinary offline duel, at the start of each round: only where a book holds a pair.
static func attach_books(c: Courtyard, casters: Array) -> Node:
	for cs: Variant in casters:
		if is_instance_valid(cs) and not in_book(cs.symbols, cs.forms_allowed).is_empty():
			return attach(c)
	return null


## A creature room of the campaign.
static func enter(d: CreatureDirector) -> Node:
	var u := _join(d.yard, Rooms.of_story(d))
	d.projectiles.pairs = u
	return u


static func _join(c: Courtyard, r: Rooms.Room) -> Node:
	if r == null:
		return null
	if c.has_node(NAME):
		return c.get_node(NAME)
	var u := new()
	u.name = NAME
	u.court = c
	u.duel = r.duel
	u.room = r
	c.add_child(u)
	u.scar = Scar.new()
	u.scar.life = float(Tuning.value("lab.pairs").scar_s)
	u.add_child(u.scar)
	u.water_floor = RoomWater.new()
	u.add_child(u.water_floor)
	c.solid.contacted.connect(u._contact)
	var spells := c.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		spells.released.connect(u._other_spell)
	return u


func lab() -> Node:
	return room.lab() if room is Rooms.Lab else null


func live() -> bool:
	return room.live()


func can_hit(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.untouchable:
		return false
	return room.can_hit(f)


## Takes the cast only when the pair, its form and the payment are real. Anything else keeps its ordinary road.
## The row of a cast these pairs own, or {}.
func row_of(ev: CastEvent) -> Dictionary:
	var s := ev.spec
	# Keep the paid School Lab pressure lesson and its single-use serial.
	if ev.has_meta(&"pressure_cast") or (room is Rooms.Lab and ev.slot == 0 and Bolt.Pressure.matches(ev)):
		return {}
	var row: Dictionary = table().get(s.subject + "+" + s.payload, {})
	# The native paid Academy Bolt has its own school ticket. The other
	# seat, endings, duels and campaign keep the ordered pair.
	if ev.has_meta(&"tide_cast") or (room is Rooms.Lab and ev.slot == 0 and Bolt.Tides.matches(ev) and Bolt.Wire.paid(duel, ev)):
		return {}
	# The native C/X school exercises consume the paid first-seat Bolt.
	# Keep the school ticket exclusive even after another charge replaces it.
	if ev.has_meta(&"trawl_cast") or ev.has_meta(&"palm_cast"):
		return {}
	if room is Rooms.Lab and ev.slot == 0 and (Bolt.Trawl.matches(ev) or Bolt.Palm.matches(ev)) and Bolt.Wire.paid(duel, ev):
		return {}
	if row.is_empty() or s.form not in row.forms or s.backfire or s.quality != RecognitionResult.Quality.CLEAN \
			or (s.polarity != RecognitionResult.Polarity.NORMAL and not room.any_way() and not (s.subject == "size" and s.payload in ["ice", "fire", "water", "air", "telekinesis", "necromancy", "blades", "lightning", "levitation", "psychic", "metal", "life", "shadow", "blood", "earth", "arcane", "time", "gravity", "sound", "space", "illusion", "chaos", "light", "alchemy", "nature", "animation", "beasts"] and s.polarity == RecognitionResult.Polarity.REVERSED)) or s.power <= 0.0 or not is_finite(s.power) \
			or ev.result == null or ev.result.echo or ev.has_meta(&"unique_pair") or not live() \
			or not is_instance_valid(ev.caster) or not is_instance_valid(ev.caster.f) or not ev.caster.f.alive or not room.can_cast(ev.caster.f) or not room.paid(ev):
		return {}
	# The paid Academy exercise owns the ordinary Storm Bolt in
	# either order. The other forms, duels and story keep their pair.
	if ev.has_meta(&"storm_cast"):
		return {}
	if room is Rooms.Lab and ev.slot == 0 and Bolt.Storm.matches(ev) and Bolt.Wire.paid(duel,ev):
		return {}
	# The paid Lab has its own resonance score. Both clean
	# first-seat Bolts belong to that single physical handler.
	# The paid School Lab still owns the existing native column.
	if room is Rooms.Lab and ev.slot==0 and s.polarity==RecognitionResult.Polarity.NORMAL and s.form=="raise" and s.subject=="fire" and s.payload=="beasts" and Bolt.Wire.paid(duel,ev):
		return {}
	if ev.has_meta(&"beast_ticket"):
		return {}
	if room is Rooms.Lab and ev.slot == 0 and Bolt.GateBeast.matches(ev) and Bolt.Wire.paid(duel,ev):
		return {}
	if ev.has_meta(&"fold_cast"):
		return {}
	if room is Rooms.Lab and ev.slot == 0 and Bolt.Fold.matches(ev) and Bolt.Wire.paid(duel,ev):
		return {}
	if ev.has_meta(&"resonance"):
		return {}
	if room is Rooms.Lab and ev.slot == 0 and Bolt.Resonance.matches(ev) and Bolt.Wire.paid(duel,ev):
		return {}
	# The Lab mixes this Bolt with shared paving and glaze. Let that floor
	# own the payment once. Duel and story Murk use the moving mist.
	if ev.has_meta(&"murk_cast") or ev.has_meta(&"wind_machine"):
		return {}
	if room is Rooms.Lab and ev.slot == 0 and s.subject == "ice" and s.payload == "shadow" \
			and Bolt.Murk.matches(ev) and Bolt.Wire.paid(duel, ev):
		return {}
	# The Lab's Air then Metal Bolt drives the floor turbine. Scrapwind
	# keeps the other endings here and every ending in duels and story.
	if room is Rooms.Lab and ev.slot == 0 and s.subject == "air" and s.payload == "metal" \
			and Bolt.Machine.matches(ev) and Bolt.Wire.paid(duel, ev):
		return {}
	return row


## The Caster asks before it shows the common flash: an owned pair throws its own matter from the wand instead.
func own_release(ev: CastEvent) -> bool:
	return not row_of(ev).is_empty()


func launch(ev: CastEvent) -> bool:
	var s := ev.spec
	var row := row_of(ev)
	if row.is_empty():
		if room is Rooms.Story:
			_other_spell(ev, [])     # (its ordinary spells are not DuelSpells')
		return false
	var plan := Bolt.recipe(s, room.limits())
	serial += 1
	var c = load(row.script).new()
	c.name = "Pair_%d" % serial
	c.home = self
	c.ev = ev
	c.spec = s
	c.source = ev.caster.f
	c.court = court
	c.duel = duel
	c.cfg = Tuning.value(row.tuning)
	c.budget = _budget(s, plan)
	c.share = plan.effects
	c.cast_id = serial
	c.trial_id = room.d.projectiles.enroll(ev) if room is Rooms.Story else 0
	c.rng = VfxSeed.rng(serial, "pair", room.seed_of())
	ev.set_meta(&"unique_pair", serial)
	add_child(c)
	if s.form == "bolt":
		ev.aim_dir = room.bends(ev.tip, ev.aim_dir)
	casts = casts.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
	casts.append(c)
	last = c
	Release.spawn(self, ev.tip, ev.aim_dir, s.size_class, c.release_look(), serial)
	FieldNotes.watch(c)
	if is_instance_valid(court.sound):
		c.body_affected.connect(court.sound.pair_contact.bind(s.payload, ev.slot))
	c.tree_exiting.connect(_left.bind(c))
	c.start()
	if c.lasting:
		var mine := casts.filter(func(x): return x.lasting and not x.retired and x.source == c.source)
		while mine.size() > Tuning.i("combo.max_zones_per_player"):
			mine.pop_front().retire()
	return true


## A cast is gone. One that found its place taken and did nothing at all gives its mana back: a paid spell never just vanishes.
func _left(c: Node) -> void:
	if not is_inside_tree() or not live() or not c.in_vain():
		return
	var hand := room.hand(c.ev.slot)
	var paid := maxf(0.0, c.ev.mana_before - c.ev.mana_after)
	if hand == null or paid <= 0.0 or hand.wizard != c.ev.caster:
		return
	hand.pool.mana = minf(Tuning.f("mana.max"), hand.pool.mana + paid)
	c.note("mana_back", paid)
	c.cue("orb_seat", hand.wizard.tip())


## The same ceiling for every form: what the room lets one Bolt of this drawing carry.
func _budget(s: SpellSpec, plan: Dictionary) -> float:
	var J := float(plan.momentum)
	if J <= 0.0:
		J = SpellPhysics.momentum(s.subject, "bolt", s.size_class, s.charge) * clampf(s.power, 0.0, 1.5)
	return minf(float(room.limits().max_J), J)


func play(id: String, at: Vector3, seed_: int) -> void:
	var d := VfxDirector.current
	if is_instance_valid(d) and DisplayServer.get_name() != "headless":
		d.cues.schedule(id, d.frame, at, seed_)


## One cast's burning wood lights another's where they touch: a Wildfire that crosses a root cord climbs it.
func _physics_process(dt: float) -> void:
	room.step(self)
	var waits := room.paused()
	if waits != _waits:
		_waits = waits
		for c in get_children():         # (the world stands still for a reader: so does what was cast)
			c.process_mode = Node.PROCESS_MODE_DISABLED if waits else Node.PROCESS_MODE_INHERIT
	if waits:
		return
	for hand: Variant in room.hands():
		if is_instance_valid(hand) and not (hand as Caster).own_release.is_valid():
			hand.own_release = own_release     # (a Caster exists only once the round is played)
	preload("res://scripts/duel/pairs/grave_tape.gd").record(self,dt)
	_spread_in -= dt
	if _spread_in > 0.0:
		return
	_spread_in = float(Tuning.value("lab.pairs").spread_s)
	var reach := float(Tuning.value("lab.pairs").spread_m)
	# Real floor spills exist only in rooms with this pair in the book.
	if not has_node("PairedBlood"):
		for pen: Caster in room.hands():
			if is_instance_valid(pen) and "drop" in pen.symbols and ("T" in pen.symbols or "C" in pen.symbols or "two_bars" in pen.symbols or "three_arcs" in pen.symbols or "omega" in pen.symbols):
				preload("res://scripts/duel/pairs/blood_ledger.gd").ensure(self)
				break
	var woods := _alive().filter(func(c): return c.burning_roots() != null)
	for a in woods:
		var hot: Node3D = a.burning_roots()
		if hot.burning == 0:
			continue
		for b in woods:
			if a == b:
				continue
			for p: Vector3 in b.burning_roots().pos:
				var i: int = hot.fire_at(p, reach)
				if i >= 0:
					b.flame(p, 0.1)


func _alive() -> Array:
	return casts.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())


## Counters arrive as real contacts: what touched, where. The pair decides what it does to its own matter.
func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.ward_hit or not hit.get("first", false):
		return
	if p.get_meta(&"peel_bead", false) and p.school == "alchemy" and not hit.get("curtain", false) and live() and can_hit(p.caster):
		alchemy_contact(hit.at)
	var own: Node = null
	if p.has_meta(&"unique_pair"):
		if not is_instance_valid(p.get_meta(&"unique_pair")) or not p.get_meta(&"unique_pair").meets():
			return
		own = p.get_meta(&"unique_pair")
		if own.has_meta(&"rolled_receipt"):
			own = own.get_parent()
	if own == null and p.school == "water" and p.form == "bolt" and not p.has_meta(&"mix") and not p.has_meta(&"school_trial") \
			and hit.get("floor", false) and not hit.get("curtain", false) and live():
		water_floor.splash_at(hit.at)
	met_J = maxf(float(hit.J), p.mass_kg * float(hit.get("speed", 0.0)))
	touch(p.school, p.kind, hit.at, 0.5 * p.mass_kg * p.vel.length_squared() if p.vel != Vector3.ZERO else float(hit.J) * 10.0, p.prev, own, p.caster.slot if is_instance_valid(p.caster) else -1, hit.get("fighter") as Fighter)
	met_J = 0.0


func touch(school: String, kind: String, at: Vector3, energy := 0.0, from := Vector3.INF, own: Node = null, seat := -1, direct: Fighter = null) -> void:
	var r := float(Tuning.value("lab.pairs").touch_m)
	water_floor.contact(school, at, r)
	if school=="lightning":
		preload("res://scripts/duel/pairs/live_rods.gd").nearest(self,at,own,seat)
	for c in _alive():
		if c == own:
			continue
		c.felt(school, at, r, energy, from)
		if kind=="blunt" and c.has_method("crack_track") and not c.retired:
			c.crack_track(at,r,energy)
		if kind=="blunt" and c.has_method("break_eel") and not c.retired:
			c.break_eel(at,r,energy)
		if kind=="blunt" and c.has_method("pyrite_blow") and not c.retired:
			c.pyrite_blow(at,r,energy)
		if kind=="blunt" and c.has_method("bone_blow") and not c.retired:
			c.bone_blow(at,r,energy)
		match school:
			"water":
				# A selective rinse already chose one layer, not every nearby coat.
				if own == null or not own.has_method(&"cleanse_one") or not c.has_method(&"offer_rinse"):
					c.water(at, r)
			"ice":
				# The ice carrier touching a body is not proof that the
				# queued blow reached it. Other globes still feel the spray.
				if is_instance_valid(direct) and c.has_method(&"cold_carrier"):
					c.cold_carrier(at, r, direct)
				else:
					c.cold(at, r)
			"fire": c.flame(at, r)
			"arcane": c.arcane(at, r)
			"shadow": c.shade(at, r)
			"lightning":
				if c.has_method(&"conduct"):
					c.conduct(at, r, seat)
				else:
					c.spark(at, r)
			"air": c.gust(at, r)
		if kind == "cut" and c.has_method(&"hopvine_edge"):
			c.hopvine_edge(from, at, r * 0.5)
		if kind == "cut" or school == "blades" or (school in ["earth", "metal"] and energy >= Tuning.f("tether.cut_J")):
			if (kind=="cut" or school=="blades") and c.has_method("bloom_cut"):
				c.bloom_cut(from if from.is_finite() and from.distance_to(at)<r*2.0 else at,at,r*0.5,seat)
			c.blade(from if from.is_finite() and from.distance_to(at) < r * 2.0 else at, at, r * 0.5)


## Area water, fire and blades do not leave a piece behind. Read them from the release.
func alchemy_contact(at: Vector3) -> void:
	if not live() or not at.is_finite():
		return
	var touch_m := float(Tuning.value("lab.pairs").touch_m)
	for actor: Node in _alive():
		if not actor.retired and actor.has_method("unmake"):
			actor.unmake(at, touch_m)


func _other_spell(ev: CastEvent, _effects: Array) -> void:
	if ev.spec.subject == "alchemy" and ev.spec.form == "bolt" and live() and room.spent(ev) and preload("res://scripts/duel/pairs/alchemy_bead.gd").reverse(ev):
		for fx in _effects:
			if fx is SpellFx and fx.piece is SolidPieces.Piece and fx.piece.caster == ev.caster.f and fx.piece.school == "alchemy":
				fx.piece.set_meta(&"peel_bead", true)
	if ev.has_meta(&"unique_pair") or ev.spec.backfire or ev.spec.form not in ["burst", "nova", "wall"] or not live():
		return
	var s := ev.spec
	var at := ev.lock_point
	if s.form == "nova":
		at = ev.caster.f.torso.global_position
	elif s.form == "burst":
		at = ev.tip + ev.aim_dir * s.radius_m * 0.6
	for i in 6 if s.form != "wall" else 3:
		var off := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0)) * s.radius_m * 0.6
		if s.form == "wall":
			off = ev.aim_dir.cross(Vector3.UP).normalized() * s.radius_m * (i - 1)
		var foot := at + off
		foot.y = 0.0
		touch(s.subject, "cut" if s.subject == "blades" else "", foot, 0.0, Vector3.INF, null, ev.slot)


func throw_mps() -> float:
	return float(Tuning.value("lab.pairs").throw_mps)


## Eyes. A bot that is blind sees nobody: it keeps what it remembers and guesses (SchoolBolt.perceived asks here).
func blind(f: Fighter, secs: float) -> void:
	f.set_meta(&"pair_blind", room.clock() + secs)


## Matter in the air that hides what is behind it (a bot's eyes ask through BotEyes.visible).
func obscures(a: Vector3, b: Vector3) -> bool:
	return _alive().any(func(c): return c.obscures(a, b))


func blinded(f: Fighter) -> bool:
	return is_instance_valid(f) and room.clock() < float(f.get_meta(&"pair_blind", -1.0))


func soaked(at: Vector3) -> bool:
	if preload("res://scripts/duel/pairs/salt_ground.gd").here(self, at):
		return false
	if water_floor.wet_at(at):
		return true
	for c in _alive():
		if c.has_method("wet_at") and c.wet_at(at):
			return true
	var spells := court.get_node_or_null("DuelSpells")
	for node in spells.get_children() if spells != null else []:
		if node is Mix:
			return node._wet_floor(at + Vector3.UP * 0.2)   # (it asks every live pool of the court, not only its own)
	return false


## For a bot: the spot of a live danger under or beside it, or INF. `own`: whose zones do not count.
func hazard(at: Vector3, own: Fighter = null) -> Vector3:
	for c in _alive():
		if own != null and c.source == own and c.burning_roots() == null:
			continue      # (his own fire burns him like anybody's)
		var spot: Vector3 = c.hazard(at)
		if spot.is_finite():
			# A low bank hides floor traps even from a rival's tactical reader.
			if is_instance_valid(own) and _alive().any(func(bank): return bank != c and bank.has_method(&"hides_floor") and bank.hides_floor(spot, own)):
				continue
			return spot
	return Vector3.INF
