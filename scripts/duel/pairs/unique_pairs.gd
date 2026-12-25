extends Node
## The room for ordered pairs that own their whole spell, in every form. Offline School Lab only, like its peers
## (shadow_wire, spring_pair, tides): ranked, network and story duels never attach it. One paid drawing = one PairCast.
## docs/tech/unique_pairs.md says how to add a pair.
const NAME := "UniquePairs"
const Wire := preload("res://scripts/duel/shadow_wire.gd")
const Bolt := preload("res://scripts/duel/school_bolt.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const Release := preload("res://scripts/duel/pairs/release.gd")
const Scar := preload("res://scripts/duel/pairs/scar.gd")
const TABLE := {
	"nature+fire": {"script": "res://scripts/duel/pairs/wildfire.gd", "tuning": "lab.wildfire",
		"forms": ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]},
	"nature+": {"script": "res://scripts/duel/pairs/rootline.gd", "tuning": "lab.rootline", "forms": ["tether"]},
	"life+telekinesis": {"script": "res://scripts/duel/pairs/lifeline.gd", "tuning": "lab.lifeline",
		"forms": ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]},
	"telekinesis+life": {"script": "res://scripts/duel/pairs/bonesetter.gd", "tuning": "lab.bonesetter",
		"forms": ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]},
	"light+ice": {"script": "res://scripts/duel/pairs/prism.gd", "tuning": "lab.prism",
		"forms": ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]},
	"ice+light": {"script": "res://scripts/duel/pairs/snowblind.gd", "tuning": "lab.snowblind",
		"forms": ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]},
	"metal+fire": {"script": "res://scripts/duel/pairs/brand.gd", "tuning": "lab.brand",
		"forms": ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]},
	"sound+ice": {"script": "res://scripts/duel/pairs/splinter.gd", "tuning": "lab.splinter",
		"forms": ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]},
	"fire+nature": {"script": "res://scripts/duel/pairs/wildfire.gd", "tuning": "lab.wildfire",
		"forms": ["bolt", "wall", "nova", "rune", "raise"]},
}

signal said(cast: Node, event: String)
var court: Courtyard
var duel: DuelMatch
var serial := 200000000
var casts: Array = []
var scar: Node3D                     # the floor's memory: scorch, frost, smoke
var last: Node
var _spread_in := 0.0


## Extra endings a chosen pair of symbols may be drawn with ([]: nothing of its own).
static func forms_of(symbols: Array) -> Array:
	if symbols.size() not in [1, 2]:
		return []
	var ids := symbols.map(func(sym): return GlyphBank.school_entry(sym).get("id", ""))
	return (TABLE.get(ids[0] + "+" + (ids[1] if ids.size() == 2 else ""), {}).get("forms", []) as Array).duplicate()


static func attach(c: Courtyard) -> Node:
	var m := c.get_parent() as DuelMatch
	if m == null or m.networked or not m.opts.get("school_lab", false) or m.opts.get("ranked", false) or m.opts.players != 2:
		return null
	if c.has_node(NAME):
		return c.get_node(NAME)
	var u := new()
	u.name = NAME
	u.court = c
	u.duel = m
	c.add_child(u)
	u.scar = Scar.new()
	u.scar.life = float(Tuning.value("lab.pairs").scar_s)
	u.add_child(u.scar)
	c.solid.contacted.connect(u._contact)
	(c.get_node("DuelSpells") as DuelSpells).released.connect(u._other_spell)
	return u


func lab() -> Node:
	var magic := court.get_node_or_null("PartyMagic")
	return magic.lab if magic != null else null


func live() -> bool:
	return is_instance_valid(duel) and duel.court == court and is_instance_valid(lab()) and lab()._active()


func can_hit(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.untouchable:
		return false
	return f is Creature or lab()._live(f)


## Takes the cast only when the pair, its form and the payment are real. Anything else keeps its ordinary road.
## The row of a cast these pairs own, or {}.
func row_of(ev: CastEvent) -> Dictionary:
	var s := ev.spec
	var row: Dictionary = TABLE.get(s.subject + "+" + s.payload, {})
	if row.is_empty() or s.form not in row.forms or s.backfire or s.quality != RecognitionResult.Quality.CLEAN \
			or s.polarity != RecognitionResult.Polarity.NORMAL or s.power <= 0.0 or not is_finite(s.power) \
			or ev.result == null or ev.result.echo or ev.has_meta(&"unique_pair") or not live() \
			or not is_instance_valid(ev.caster) or not lab()._live(ev.caster.f) or not _paid(ev):
		return {}
	return row


## The lab's own rule: only the player's seat casts its trials. `pairs_both_seats` (off unless a match asks for it) lets the rival's
## paid drawing count too, so that what a pair does to the player himself can be tried.
func _paid(ev: CastEvent) -> bool:
	if Wire.paid(duel, ev):
		return true
	return duel.opts.get("pairs_both_seats", false) and ev.slot in [0, 1] and ev.caster == duel.wizard(ev.slot) \
		and (duel.casters[ev.slot] as Caster).last_event == ev and ev.mana_before - ev.mana_after + ev.blood_debt > 0.0


## The Caster asks before it shows the common flash: an owned pair throws its own matter from the wand instead.
func own_release(ev: CastEvent) -> bool:
	return not row_of(ev).is_empty()


func launch(ev: CastEvent) -> bool:
	var s := ev.spec
	var row := row_of(ev)
	if row.is_empty():
		return false
	var plan := Bolt.recipe(s, Tuning.value("party.lab"))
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
	c.rng = VfxSeed.rng(serial, "pair", int(duel.opts.get("seed", 0)))
	ev.set_meta(&"unique_pair", serial)
	add_child(c)
	casts = casts.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
	casts.append(c)
	last = c
	Release.spawn(self, ev.tip, ev.aim_dir, s.size_class, c.release_look(), serial)
	c.start()
	if c.lasting:
		var mine := casts.filter(func(x): return x.lasting and not x.retired and x.source == c.source)
		while mine.size() > Tuning.i("combo.max_zones_per_player"):
			mine.pop_front().retire()
	return true


## The same ceiling for every form: what the lab lets one Bolt of this drawing carry.
func _budget(s: SpellSpec, plan: Dictionary) -> float:
	var J := float(plan.momentum)
	if J <= 0.0:
		J = SpellPhysics.momentum(s.subject, "bolt", s.size_class, s.charge) * clampf(s.power, 0.0, 1.5)
	return minf(float(Tuning.value("party.lab").max_J), J)


func play(id: String, at: Vector3, seed_: int) -> void:
	var d := VfxDirector.current
	if is_instance_valid(d) and DisplayServer.get_name() != "headless":
		d.cues.schedule(id, d.frame, at, seed_)


## One cast's burning wood lights another's where they touch: a Wildfire that crosses a root cord climbs it.
func _physics_process(dt: float) -> void:
	for hand: Variant in duel.casters:
		if is_instance_valid(hand) and not (hand as Caster).own_release.is_valid():
			hand.own_release = own_release     # (a Caster exists only once the round is played)
	_spread_in -= dt
	if _spread_in > 0.0:
		return
	_spread_in = float(Tuning.value("lab.pairs").spread_s)
	var reach := float(Tuning.value("lab.pairs").spread_m)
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
	if p.has_meta(&"unique_pair") or p.ward_hit or not hit.get("first", false):
		return
	touch(p.school, p.kind, hit.at, 0.5 * p.mass_kg * p.vel.length_squared() if p.vel != Vector3.ZERO else float(hit.J) * 10.0, p.prev)


func touch(school: String, kind: String, at: Vector3, energy := 0.0, from := Vector3.INF) -> void:
	var r := float(Tuning.value("lab.pairs").touch_m)
	for c in _alive():
		match school:
			"water", "ice": c.water(at, r)
			"fire": c.flame(at, r)
			"arcane": c.arcane(at, r)
			"shadow": c.shade(at, r)
			"lightning": c.spark(at, r)
			"air": c.gust(at, r)
		if kind == "cut" or school == "blades" or (school in ["earth", "metal"] and energy >= Tuning.f("tether.cut_J")):
			c.blade(from if from.is_finite() and from.distance_to(at) < r * 2.0 else at, at, r * 0.5)


## Area water, fire and blades do not leave a piece behind. Read them from the release.
func _other_spell(ev: CastEvent, _effects: Array) -> void:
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
		touch(s.subject, "cut" if s.subject == "blades" else "", foot)


func throw_mps() -> float:
	return float(Tuning.value("lab.pairs").throw_mps)


## Eyes. A bot that is blind sees nobody: it keeps what it remembers and guesses (SchoolBolt.perceived asks here).
func blind(f: Fighter, secs: float) -> void:
	f.set_meta(&"pair_blind", duel.clock + secs)


func blinded(f: Fighter) -> bool:
	return is_instance_valid(f) and duel.clock < float(f.get_meta(&"pair_blind", -1.0))


func soaked(at: Vector3) -> bool:
	for node in court.get_node("DuelSpells").get_children():
		if node is Mix:
			return node._wet_floor(at + Vector3.UP * 0.2)   # (it asks every live pool of the court, not only its own)
	return false


## For a bot: the spot of the nearest live danger under or beside it, or INF.
func hazard(at: Vector3) -> Vector3:
	for c in _alive():
		var spot: Vector3 = c.hazard(at)
		if spot.is_finite():
			return spot
	return Vector3.INF
