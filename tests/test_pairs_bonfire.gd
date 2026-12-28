extends "res://tests/measure_kit.gd"
const ID := "bonfire"
const ORDER := "size+fire"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await measure_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_close_spark_far_bonfire_and_a_real_reverse() -> void:
	await ranged(ID, true)


func test_a_distant_splash_catches_an_offset_crate() -> void:
	var m := await duel()
	await lane(m, 11.46, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.76)
	# A growing orb touches the floor before its centre reaches the aim
	# point. Put two identical crates alongside the actual flight lane.
	var aside := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.59)
	var size := Vector3(0.57,0.82,0.53)
	var wood := kiln_wood(m, aside + Vector3(0,0.41,1.05), size)
	var outside := kiln_wood(m, at + Vector3(0,0.41,1.05), size)
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", at)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("bonfire")), "a real field at full range"):
			t.check(notes.has("burning_prop") and Matter.current.prop_state(wood).burning and c.timbers.is_empty(), "side splash never grows the obstacle")
			var q: Dictionary = c.fields[0]
			var centre: Vector3 = q.at + Vector3.UP * 0.42
			for b: Breakable in [wood, outside]:
				var local := b.to_local(centre)
				var gap := local.distance_to(local.clamp(b.local_box.position,b.local_box.end))
				t.check((gap < q.r) == (b == wood), "actual footprint includes only the near side crate")
			t.check(not Matter.current.prop_state(outside).burning and not c.lit_props.has(outside.pid), "fire stays inside its advertised area")
			pairs_of(m).touch("water", "bolt", q.at)
			t.check(notes.has("cleared") and c.fields.is_empty(), "douse the real field")
	await Kit.close(self, m)
