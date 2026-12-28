extends RefCounted
## WHERE A PAIR IS CAST. The pairs ask their room: who may cast now, who may be struck, what a drawing may carry, what time it is.
## Lab: the School Lab, as it always was. Duel: an offline duel of two seats, either of them. Story: a creature room of the
## campaign, where a blow must also pass the creature's own puzzle (Boss.protects).
const Wire := preload("res://scripts/duel/shadow_wire.gd")
const Rules := preload("res://scripts/duel/party_rules.gd")


## An offline duel of two whose books are wide enough for a pair. Null: this duel keeps its ordinary spells.
static func of_match(c: Courtyard) -> Room:
	var m := c.get_parent() as DuelMatch
	if m == null or m.networked or m.opts.get("ranked", false) or m.opts.get("cup", false) or m.opts.players != 2:
		return null
	var r: Room = Lab.new() if m.opts.get("school_lab", false) else Duel.new()
	r.duel = m
	r.court = c
	return r


static func of_story(d: CreatureDirector) -> Room:
	var r := Story.new()
	r.court = d.yard
	r.d = d
	return r


class Room extends RefCounted:
	var court: Courtyard
	var duel: DuelMatch

	func live() -> bool: return false                    # a cast may begin
	func stands() -> bool: return live()                 # what was cast goes on
	func paused() -> bool: return false                  # the world waits for a reader
	func can_hit(_f: Fighter) -> bool: return false
	func can_cast(f: Fighter) -> bool: return can_hit(f)
	func limits() -> Dictionary: return Tuning.value("pairs.play")
	func clock() -> float: return duel.clock
	func seed_of() -> int: return int(duel.opts.get("seed", 0))
	func hands() -> Array: return duel.casters
	func hand(slot: int) -> Caster: return duel.casters[slot] if slot >= 0 and slot < duel.casters.size() else null
	func own_rids(slot: int) -> Array[RID]: return duel.inputs[slot].cam.own_rids()
	func mine(f: Fighter) -> bool: return duel.wizard(int(duel.opts.get("local_slot", 0))).f == f
	func fighting() -> bool: return is_instance_valid(duel) and duel.phase == "fight"
	func paid(ev: CastEvent) -> bool:
		return ev.slot in [0, 1] and ev.caster == duel.wizard(ev.slot) and hand(ev.slot).last_event == ev and spent(ev)
	func spent(ev: CastEvent) -> bool: return ev.mana_before - ev.mana_after + ev.blood_debt > 0.0
	func any_way() -> bool: return true                  # a glyph drawn the other way round still makes the pair
	func bends(_tip: Vector3, aim: Vector3) -> Vector3: return aim   # what the room itself does to a Bolt's way at the wand
	func yields(_f: Fighter) -> float: return 1.0        # the share of a steady pull that moves this body
	func dazes(_f: Fighter) -> float: return 1.0         # the share of a daze it feels
	func drop_m() -> float: return 0.0                   # how far under the mark the floor may be (a mark on a tall beast)
	func scorches() -> bool: return false                # flame that climbs a beast eats into it, part by part
	func strike(_cast: Node, _f: Fighter, _ev: HitEvent, _J: float) -> bool: return false   # true: the room lands it its own way
	func step(_home: Node) -> void: pass


## School Lab: the player's seat only, unless `pairs_both_seats` asks for the rival's drawings too.
class Lab extends Room:
	func lab() -> Node:
		var magic := court.get_node_or_null("PartyMagic")
		return magic.lab if magic != null else null

	func live() -> bool: return is_instance_valid(duel) and duel.court == court and is_instance_valid(lab()) and lab()._active()
	func can_hit(f: Fighter) -> bool: return f is Creature or lab()._live(f)
	func can_cast(f: Fighter) -> bool: return lab()._live(f)
	func limits() -> Dictionary: return Tuning.value("party.lab")
	func any_way() -> bool: return false
	func paid(ev: CastEvent) -> bool: return Wire.paid(duel, ev) or (duel.opts.get("pairs_both_seats", false) and super(ev))


class Duel extends Room:
	func live() -> bool: return stands() and not duel.decided and duel.phase in ["fight", "final_test"] and not court.rules.over
	## A round that has ended keeps its fire, ice and vines standing through the last beat. They strike nobody.
	func stands() -> bool: return is_instance_valid(duel) and duel.court == court and not duel.networked and not duel.opts.get("replica", false)
	func fighting() -> bool: return live()
	func can_hit(f: Fighter) -> bool:
		return live() and (f is Creature or (not duel.is_out(f.slot) and duel.wizard(f.slot).f == f and not Rules.shielded(duel, f.slot)))


class Story extends Room:
	var d: CreatureDirector
	var waiting: Array = []                              # {a, school, kind, heat, at, way, J, mps, cast}: one lands on a creature a step

	func live() -> bool: return stands() and d.mystery == null and d.visitors == null and d.wizard.f.alive
	func stands() -> bool: return is_instance_valid(d) and d._started and (not d.finished or d.victory)
	func bends(tip: Vector3, aim: Vector3) -> Vector3:      # (the storm that breathes in)
		return preload("res://scripts/creatures/storm_boss.gd").bend(d.active, tip, aim) if d.yard.name == "Observatory" else aim
	func paused() -> bool: return not d.finished and d.guide != null and d.guide.calm()
	func can_hit(f: Fighter) -> bool: return (f is Creature and d.active.has(f)) or f == d.wizard.f
	func clock() -> float: return d.clock
	func seed_of() -> int: return d.room
	func hands() -> Array: return [d.caster]
	func hand(_slot: int) -> Caster: return d.caster
	func own_rids(_slot: int) -> Array[RID]: return d.yard.magister.own_rids()
	func mine(f: Fighter) -> bool: return f == d.wizard.f
	func fighting() -> bool: return is_instance_valid(d) and not d.finished
	func paid(ev: CastEvent) -> bool: return ev.caster == d.wizard and spent(ev)

	## Roots, vines and hands pull at a boss as hard as its own rule for a push allows; what is rooted stays rooted.
	func yields(f: Fighter) -> float:
		if not f is Creature:
			return 1.0
		if String(((f as Creature).react_row().mount as Array)[0]) == "rooted":
			return 0.0
		return float(Creature._body.react.boss_k) if (f as Creature).boss else 1.0

	func dazes(f: Fighter) -> float: return float(Creature._body.react.boss_flinch_k) if f is Creature and (f as Creature).boss else 1.0
	func scorches() -> bool: return true
	func drop_m() -> float: return float(Tuning.value("pairs.afloat").top_m)

	func strike(cast: Node, f: Fighter, ev: HitEvent, J: float) -> bool:
		if not f is Creature:
			return false
		for e: Dictionary in waiting:
			if e.a == f and e.cast == cast and e.school == ev.school:
				e.J += J
				return true
		waiting.append({"a": f, "school": ev.school, "contact": ev, "at": ev.point, "way": -ev.normal, "J": J,
			"mps": maxf(1.0, ev.velocity.length()), "cast": cast, "spec": cast.spec, "id": cast.trial_id})
		return true

	## Thrown matter reaches a creature through SolidPieces: its blow is taken there and lands here.
	func thrown(p: SolidPieces.Piece, body: Object, _part: Variant, _at: Vector3, J: float, _way: Vector3, ev: Variant) -> float:
		if not body is Creature or not p.has_meta(&"unique_pair") or not is_instance_valid(p.get_meta(&"unique_pair")):
			return J
		strike(p.get_meta(&"unique_pair"), body, ev, J)
		return 0.0

	func step(_home: Node) -> void:
		if not d.yard.solid.mark_boost.is_valid():
			d.yard.solid.mark_boost = thrown
		var struck := {}
		for e: Dictionary in waiting.duplicate():
			if is_instance_valid(e.a) and struck.has(e.a):
				continue
			waiting.erase(e)
			if not is_instance_valid(e.a) or d.finished:
				continue
			struck[e.a] = true
			_land(e)

	## The director's own road for a spell's blow (impact): guarded puzzle parts, weaknesses, chips, push and cry.
	func _land(e: Dictionary) -> void:
		var s: SpellSpec = e.spec
		var one := SpellSpec.new()
		for p in s.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				one.set(p.name, s.get(p.name))
		one.mass_kg = float(e.J) / float(e.mps)
		# A pair finishes dressing its HitEvent after strike() returns.
		# Read the contact here. The first hit defines the point and its
		# material, later hits in this step only contribute momentum.
		var hit: HitEvent = e.contact
		one.damage_kind = hit.kind
		one.heat = hit.heat
		one.wet = hit.wet
		one.charge_e = hit.charge_e
		one.set_meta(&"pair_contact", hit)
		var other: String = s.payload if e.school == s.subject else s.subject
		var arrival: Dictionary = hit.get_meta(&"forge_arrival", {})
		if not arrival.is_empty():
			if arrival.status != 0 or arrival.target != e.a.get_instance_id() or arrival.trial != e.id \
					or not is_instance_valid(e.cast) or e.cast.retired or not is_instance_valid(e.cast.source) \
					or hit.caster_id != e.cast.source.slot or not e.cast.source.alive or not e.a.alive or not e.cast.eligible(e.a):
				arrival.status = -1
				return
		d.projectiles.landed(e.id)
		# Only this accepted contact can confirm a queued discovery.
		if is_instance_valid(e.cast) and not e.cast.retired:
			if e.cast.ev.has_meta(&"field_cast"):
				e.cast.set_meta(&"field_landed", true)
			if hit.has_meta(&"charged_step") and not e.cast.told.has("charged_step"):
				e.cast.note("charged_step", e.a)
		var cells := -1
		if not arrival.is_empty():
			# The Story path bypasses CreatureSpells._contact. Do not borrow
			# a previous boulder's rebound for an Alchemy-first bead.
			e.a.memory.chunk_hit = s.subject == "earth" and s.form == "bolt" and s.size_class == RecognitionResult.Size.LARGE
			cells = int(e.a.visual.cell_count())
		d.impact(e.a, e.school, s.form, s.power, e.at, e.way, other, "", e.id, one, e.mps)
		if cells >= 0:
			arrival.status = 1 if is_instance_valid(e.a) and e.a.last_spell_id == e.id and e.a.visual.cell_count() < cells else -1
