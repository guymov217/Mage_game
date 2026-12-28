extends "res://tests/pair_robe_kit.gd"
## A Director attack is not a SolidPieces projectile. Feed two separate
## hostile bolt fixtures through the moving cubes after the actual bite.


func test_force_cube_takes_a_bite_without_losing_the_two_projectile_guards() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var watch := _watch_sweep(pairs_in(d), d.caster, a, "force_cube", "imbue")
	var c := await coat_in_room(d, a, BOOK.force_cube)
	if not t.check(not watch.is_empty(), "force_cube in DIRECT_SWEEP") \
			or not _paid_sweep(watch, d.caster, c, "force_cube") \
			or not t.check(_story_receipt(c, "force_cube", "imbue") and c.lasting and c.coat > 0.0
				and c.orbit.size() == 2, "both guards arrived on one paid stroke"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var orbit: Array = c.orbit
	var origin: Vector3 = orbit.front().at
	f.untouchable = false
	d.strike(a, "earth", 0.4)
	d.yard.hits.drain()
	t.check(notes.has("shed") and not notes.has("blocked") and orbit.size() == 2, "the bite cannot spend a projectile guard")
	await Kit.steps(self, 6)
	if t.check(orbit.size() == 2 and origin.distance_to(orbit.front().at) > 0.03, "the guards moved after contact"):
		var physical := []
		var stopped := []
		var last_start := Vector3.INF
		d.yard.solid.contacted.connect(func(piece: SolidPieces.Piece,hit: Dictionary) -> void:
			if piece.cast in [387020,387021,387022] and hit.get("fighter")==f and is_instance_valid(hit.get("part")):
				physical.append(piece.cast))
		for i in 2:
			if not t.check(orbit.size() == 2 - i and orbit.front().visible, "an exposed guard remains"):
				break
			var guard: Dictionary = orbit.front()
			var at: Vector3 = guard.at
			var aim := f.torso.global_position
			var start := at + aim.direction_to(at) * 0.87
			last_start = start
			var p := SpellPhysics.bolt({"cast": 387020 + i, "school": "earth", "from": start, "to": aim,
				"caster": a, "size": 1, "charge": 1.0, "draw": false, "speed": 27.0, "J": 12.0})
			if not t.check(p != null and await until(HZ / 5, func(): return p.outcome == "blocked"), "the moving cube intercepts the real bolt"):
				break
			t.check(not p.in_flight() and orbit.size() == 1 - i, "each projectile costs exactly one guard")
			t.check(not orbit.has(guard) and not stopped.has(guard.phase) and physical.is_empty(), "a distinct guard consumed without a body hit")
			stopped.append(guard.phase)
		t.check(orbit.is_empty() and notes.has("blocked") and c.coat <= 0.0, "no third block")
		if t.check(stopped.size()==2 and last_start.is_finite(),"both physical guards paid separately"):
			# Repeat the spent guard's lane toward the actual moving torso.
			var third := SpellPhysics.bolt({"cast":387022,"school":"earth","from":last_start,"to":f.torso.global_position,
				"caster":a,"size":1,"charge":1.0,"draw":false,"speed":27.0,"J":12.0})
			if t.check(third!=null and await until(HZ/3,func():return not physical.is_empty()),"the unguarded Earth shot reached the wearer"):
				t.check(physical[0]==third.cast and third.outcome!="blocked" and orbit.is_empty(),"the third real contact bypasses the depleted coat")
	t.check(not watch.affected and watch.struck.is_empty() and not notes.has("paid_off"), "no invented return hit")
	await shut(d)
