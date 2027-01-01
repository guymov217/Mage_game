extends "res://tests/root_floor_kit.gd"
## The School Lab's first seat, drawing for real: the ordered pair owns the paid cast, whole. The Lab's older handlers for the same two
## schools (paper birds, ordered ground, spring and wind machine, the mixed floor and reply) must not also answer it.
## Not a suite: a suite makes one with `with(self, t)`, uses `owned` and frees it.
const Trap := preload("res://scripts/spells/rune_trap.gd")
const NativeRising := preload("res://scripts/spells/duel_raise.gd")


static func with(holder: Node, checks: Variant) -> Node:
	var kit: Node = new()
	kit.t = checks
	holder.add_child(kit)
	return kit


## Draws BOOK[id] with `form` in the Lab, at the rival, and waits for `sign` (told -> bool): the pair's own mark on him.
## Returns {lift, side, down, hits, told} of the rival over the three seconds after the release ({} : the cast never came).
func owned(id: String, form: String, sign: Callable, gap := 6.2, off := Vector3.ZERO, z := 2.6) -> Dictionary:
	var m := await lab_match(BOOK[id], {"foe": "still"})
	await lane(m, gap, z)     # (past the fountain, no bronze beside it to draw lightning off)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var lab: Node = m.court.get_node("PartyMagic").lab
	var pairs := pairs_of(m)
	var before := [int(pairs.serial), int(lab.serial)]
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if who == f and h.caster_id == me.slot:
			hits.append(h))
	var foot := foot_of(f)
	if form == "rune":
		_arc_stance(f, foot + Vector3(0, 0, -4.4))
	var at := (foot if form in ["rune", "raise"] else f.torso.global_position) + off
	var out := {}
	var c := await cast_pair(m, BOOK[id], form, at)
	if windy_paid(c, id, form):
		var told: Dictionary = c.told
		var ev: CastEvent = c.ev
		var row: Dictionary = Pairs.table()[c.spec.subject + "+" + c.spec.payload]
		t.check((c.get_script() as Script).resource_path == row.script and ev.get_meta(&"unique_pair", -1) == c.cast_id and pairs.serial == before[0] + 1,
			"%s %s: one paid drawing, one ordered pair" % [id, form])
		_alone(m, lab, c, before[1], "%s %s" % [id, form])
		if form == "rune":
			await Kit.steps(self, HZ)
			t.check(is_instance_valid(c) and hits.is_empty(), "%s rune waits for a foot" % id)
			_arc_stance(f, foot)
		var from := f.torso.global_position
		var side := 0.0
		var top := from.y
		var low := from.y
		var seen := false
		for i in HZ * 3:
			await Kit.steps(self, 1)
			top = maxf(top, f.torso.global_position.y)
			low = minf(low, f.torso.global_position.y)
			side = maxf(side, (f.torso.global_position - from).slide(UP).length())
			seen = seen or bool(sign.call(told))
		if form == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		print("   LAB_PAIR %s %s: lift %.2f, side %.2f, down %.2f, hits %d, %s" % [id, form, top - from.y, side, from.y - low, hits.size(), told.keys()])
		t.check(seen, "%s %s answers with its own effect (%s)" % [id, form, told.keys()])
		t.check(lab.serial == before[1] and pairs.serial == before[0] + 1, "%s %s: nothing else was cast" % [id, form])
		_quiet(lab, "%s %s" % [id, form])
		out = {"lift": top - from.y, "side": side, "down": from.y - low, "hits": hits.size(), "told": told}
	await Kit.close(self, m)
	return out


func _alone(m: DuelMatch, lab: Node, c: Node, serial: int, who: String) -> void:
	t.check(lab.serial == serial and not c.ev.has_meta(&"wind_machine") and not c.ev.has_meta(&"spring_paving"), who + ": no second carrier from the Lab")
	for node: Node in m.court.get_children():
		if node is Trap and node.caster == c.source:
			t.check(node.ordered == null and node.coupling == null, who + ": no old mixed rune")
		elif node is NativeRising and node.spec == c.spec:
			t.check(node.coupling == null and (node.ordered == null or node.ordered == c), who + ": no old mixed column")
	_quiet(lab, who)


func _quiet(lab: Node, who: String) -> void:
	t.check((lab.contact == null or (lab.contact.pending.is_empty() and lab.contact.last.is_empty())) and lab.machine == null
		and (lab.kiln == null or lab.kiln.fields.is_empty()), who + ": no old reply, machine or spring")
