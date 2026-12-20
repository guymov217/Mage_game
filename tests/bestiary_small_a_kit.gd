extends Node
## Shared helpers for group A's gate suites (tests/test_bestiary_<id>.gd): a trial room on its creature with its brain wired
## (CreatureDirector.spawn -> SmallABrain.wire), physics steps, blows through the game's path (HitQueue -> SpellHits -> Knockback ->
## CreatureKnock), a move run from its tell to its end with the phase times, and the tell floor on every tier.
var t


func steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func secs(s: float) -> void:
	await steps(int(ceil(s * Engine.physics_ticks_per_second)))


## The room of `key` with its first creature (the others held), the wizard still.
func room(key: String) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of(key), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	return d


func first(d: CreatureDirector) -> Creature:
	var a: Creature = d.active[0]
	for b: Creature in d.active:
		if b != a:
			b.stagger = 600.0
	return a


## Moves creature `a` to `m` metres from the wizard (flat, on the side it stands), at height `y` (< 0: its own).
func place(d: CreatureDirector, a: Creature, m: float, y := -1.0) -> void:
	var p := d.player()
	var off := a.pos() - p
	off.y = 0.0
	off = off.normalized() if off.length() > 0.01 else Vector3.FORWARD
	var at := p + off * m
	at.y = a.pos().y if y < 0.0 else y
	a.set_pose(Transform3D(a.torso.global_basis, at))
	a.torso.linear_velocity = Vector3.ZERO


## A blow of `school` with momentum `J` from the wizard's side on `a`'s torso, through HitQueue.
func blow(d: CreatureDirector, a: Creature, school: String, J: float, kind := "blunt") -> HitEvent:
	var shot := a.pos() - d.player()
	shot.y = 0.0
	shot = shot.normalized() if shot.length() > 0.01 else Vector3.FORWARD
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = kind
	ev.mass_kg = J / 30.0
	ev.velocity = shot * 30.0
	ev.normal = -shot
	ev.point = a.pos() - shot * a.extent.z * 0.4
	ev.can_sever = kind == "cut"
	d.yard.hits.push(ev, a, a.torso, J)
	return ev


## Starts move `id` through the brain and steps until it is done (or `limit` s). Returns {tell_s, phases, hits}.
func run_move(a: Creature, id: String, limit := 6.0) -> Dictionary:
	var b: SmallABrain = a.brain
	b.target = b.wiz()
	var from := a.moves.trail.size()
	if not begin(a, id):
		return {"started": false, "tell_s": 0.0, "phases": [], "hits": []}
	var n := 0
	var mv := a.moves
	while is_instance_valid(a) and mv.busy() and n < int(limit * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		n += 1
	var phases := []
	var at := {}
	for e: Dictionary in mv.trail.slice(from):
		if String(e.id) == id:
			phases.append(String(e.phase))
			at[String(e.phase)] = float(e.at)
	var hits := []
	for h: Dictionary in mv.hits:
		if String(h.get("id", "")) == id:
			hits.append(h)
	return {"started": true, "tell_s": float(at.get("active", 0.0)) - float(at.get("tell", 0.0)), "phases": phases, "hits": hits}


## Its own moves held (no move running, none ready) so a test drives it.
func hold_moves(a: Creature) -> void:
	a.moves.cur = {}
	a.telegraph = 0.0
	for id: String in a.moves.list:
		a.moves.ready_at[id] = INF


## Starts move `id` now through the brain (whatever it was doing: its own move dropped, cooldowns cleared).
func begin(a: Creature, id: String) -> bool:
	var b: SmallABrain = a.brain
	a.moves.cur = {}
	a.moves.ready_at.clear()
	a.telegraph = 0.0
	b.target = b.wiz()
	return b.start(id)


## Every move's tell on every tier is at least 0.3 s (CreatureMoves floor; the design's 12 m read).
func tells_floor(a: Creature) -> void:
	var low := INF
	var worst := ""
	for tier: String in CreatureDef.TIERS:
		var mv := CreatureMoves.new(a, a.def, tier)
		mv.list = a.moves.list
		for id: String in a.moves.list:
			var s := mv.telegraph_of(id)
			if s < low:
				low = s
				worst = "%s on %s" % [id, tier]
	t.check(low >= 0.3 - 1e-6, "every tell on every tier is 0.3 s or more (shortest %.2f s: %s)" % [low, worst])


func has_event(b: SmallABrain, prefix: String) -> bool:
	for e: Dictionary in b.events:
		if String(e.what).begins_with(prefix):
			return true
	return false
