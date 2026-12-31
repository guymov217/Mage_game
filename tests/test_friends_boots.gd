extends Node
## The glass boots in a friends' room: any seat's rune shoes any foe who steps on it, any seat's mirrored bolt takes them
## off again, and a partner is never shod.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
var t


func _rune(m: DuelMatch, seat: int, at_seat: int) -> bool:
	var feet := RuneTrap.feet_of(m.wizard(at_seat).f)
	var at: Vector3 = ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5
	var ev := await Room.cast(self, m, seat, ["alchemy"], "rune", at)
	return t.check(ev != null and ev.spec.subject == "alchemy" and ev.spec.form == "rune" and ev.spec.quality == Room.CLEAN, "seat %d draws the rune under seat %d" % [seat, at_seat])


func _shod(m: DuelMatch, seat: int, steps := 140) -> bool:
	var home := Room.home(m)
	var id := m.wizard(seat).f.get_instance_id()
	for i in steps:
		await Kit.steps(self, 1)
		if home.lab.glass != null and home.lab.glass.boots.has(id):
			return true
	return false


func test_the_last_seat_shoes_a_foe_and_another_rinses_him() -> void:
	var m := await Room.room(self)
	Room.put(m, 1, Vector3(1.5, 0, 0))
	Room.put(m, 3, Vector3(1.5, 0, 4.5))
	Room.put(m, 2, Vector3(-3.0, 0, 0.5))
	Room.put(m, 0, Vector3(-4.5, 0, -4.5))
	await Kit.steps(self, 60)
	var f := m.wizard(1).f
	var base := float(f.mods.accel)
	if await _rune(m, 3, 1) and t.check(await _shod(m, 1), "his boots are glass"):
		await Kit.steps(self, 2)
		t.check(is_equal_approx(float(f.mods.accel), base * 0.15), "and he cannot stop on them")
		t.check(Room.home(m).lab.glass.boots.size() == 1, "nobody else's")
		await Kit.steps(self, 60)
		var ev := await Room.cast(self, m, 2, ["alchemy"], "bolt", f.torso.global_position, {"polarity":"mirrored"})
		t.check(ev != null and ev.spec.polarity == RecognitionResult.Polarity.MIRRORED, "a third friend mirrors the glyph")
		var before: float = Room.home(m).lab.glass.boots.values()[0].end if not Room.home(m).lab.glass.boots.is_empty() else m.clock
		await Kit.steps(self, 60)
		t.check(Room.home(m).lab.glass.boots.is_empty() and m.clock < before, "rinsed before their time")
		t.check(is_equal_approx(float(f.mods.accel), base) and not RuneTrap.has_status(f, "glassed"), "his step is his own again")
	await Kit.close(self, m)


func test_never_a_partner() -> void:
	var m := await Room.room(self, {"teams":true, "party":false})
	Room.put(m, 2, Vector3(1.5, 0, 0))
	Room.put(m, 3, Vector3(1.5, 0, 4.5))
	Room.put(m, 0, Vector3(-4.5, 0, -4.5))
	Room.put(m, 1, Vector3(-4.5, 0, 0))
	await Kit.steps(self, 60)
	var base := float(m.wizard(2).f.mods.accel)
	if await _rune(m, 3, 2):
		t.check(not await _shod(m, 2), "his partner keeps his boots")
		t.check(is_equal_approx(float(m.wizard(2).f.mods.accel), base) and not RuneTrap.has_status(m.wizard(2).f, "glassed"), "and his step")
	await Kit.close(self, m)


## The student's exercises of the laboratory stay there: a rune in a friends' room binds the boots and nothing else.
func test_no_exercise_of_the_lab() -> void:
	var m := await Room.room(self)
	var ev := await Room.cast(self, m, 1, ["alchemy"], "rune", Vector3(2, 0, 2))
	await Kit.steps(self, 30)
	t.check(ev != null and Room.home(m).lab.contact == null, "no mixed contacts of the lab")
	t.check(m.court.get_node_or_null("SchoolMarks") == null and m.court.get_node_or_null("UniquePairs/Lab") == null, "nor its marks")
	await Kit.close(self, m)
