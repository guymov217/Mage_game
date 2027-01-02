extends Node
## What a friends' room lets every seat draw, and what it never does: a school with nothing open, a mix with an academy
## glyph, a shared spell of two partners, a scroll won for the campaign. The real pen, from the last seat too.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const Charge := preload("res://scripts/duel/charge_view.gd")
const SEVEN := ["M", "wave", "square", "spiral", "triangle", "C", "barb"]
var t
var _open: Dictionary


## The table for this suite alone, whatever the game's holds today.
func _table(rows: Dictionary) -> void:
	var magic: Dictionary = Tuning.value("party.magic")
	if _open.is_empty():
		_open = magic.open.duplicate(true)
	magic.open = rows


func _restore() -> void:
	(Tuning.value("party.magic") as Dictionary).open = _open.duplicate(true)


func test_an_empty_table_leaves_the_seven() -> void:
	_table({})
	var m := await Room.room(self)
	t.check(Room.home(m) != null and m.casters.size() == 4, "a room of four")
	for cs: Caster in m.casters:
		t.eq(cs.symbols, SEVEN, "seat %d reads the seven" % cs.wizard.slot)
		t.check(cs.forms_here().has("raise") and not cs.forms_here().has("orbit"), "the room's own forms")
	await Kit.close(self, m)
	_restore()


func _only_space(teams: bool) -> void:
	_table({"space:bolt:1":{"wire":false}})
	var m := await Room.room(self, {"teams":true, "party":false} if teams else {})
	var line := "in pairs" if teams else "free for all"
	for seat in [0, 3]:
		var cs: Caster = m.casters[seat]
		t.eq(cs.symbols, SEVEN + ["two_bars"], "seat %d, %s: the seven, then Space" % [seat, line])
		var ev := await Room.cast(self, m, seat, ["space"], "bolt", Vector3(0, 0, 0))
		t.check(ev != null and ev.spec.subject == "space" and ev.spec.quality == Room.CLEAN and ev.spec.mana_cost > 0.0, "seat %d, %s: draws it and pays" % [seat, line])
		await Kit.steps(self, 40)
		# The second glyph of the same school has its own row, and this table has none.
		ev = await Room.cast(self, m, seat, ["space", "space"], "bolt", Vector3(0, 0, 0))
		t.check(ev != null and ev.spec.quality == RecognitionResult.Quality.CRUMBLE, "seat %d, %s: the double crumbles" % [seat, line])
		ev = await Room.cast(self, m, seat, ["space"], "rune", Vector3(0, 0, 0))
		t.check(ev != null and ev.spec.quality == RecognitionResult.Quality.CRUMBLE, "seat %d, %s: its rune crumbles" % [seat, line])
		ev = await Room.cast(self, m, seat, ["fire", "space"], "bolt", Vector3(0, 0, 0))
		t.check(ev != null and ev.spec.quality == RecognitionResult.Quality.CRUMBLE, "seat %d, %s: a mix with it crumbles" % [seat, line])
		ev = await Room.cast(self, m, seat, ["fire", "ice"], "bolt", Vector3(0, 6, 0))
		t.check(ev != null and ev.spec.quality == Room.CLEAN and ev.spec.payload == "ice", "seat %d, %s: mixes of the seven stay" % [seat, line])
	await Kit.close(self, m)
	_restore()


func test_every_seat_draws_the_open_school() -> void:
	await _only_space(false)


func test_partners_draw_it_too() -> void:
	await _only_space(true)


func test_partners_never_share_an_academy_glyph() -> void:
	_table({"space:bolt:1":{"wire":false}})
	var m := await Room.room(self, {"teams":true, "party":false})
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	var at := Vector3(0, 0, 0)
	await Room.cast(self, m, 0, ["space"], "bolt", at)
	var ev := await Room.cast(self, m, 1, ["fire"], "bolt", at)
	t.check(spells.team_cast != null and ev != null and ev.spec.payload == "" and not ev.has_meta("shared_with"), "the partner's fire stays fire")
	ev = await Room.cast(self, m, 0, ["space"], "bolt", at)
	t.check(ev != null and ev.spec.subject == "space" and ev.spec.payload == "" and not ev.has_meta("shared_with"), "and Space after it stays Space")
	await Kit.close(self, m)
	_restore()


func test_an_echo_of_a_closed_glyph_is_free() -> void:
	_table({"space:bolt:1":{"wire":false}})
	var m := await Room.room(self)
	var cs: Caster = m.casters[2]
	await Room.cast(self, m, 2, ["space"], "bolt", Vector3(0, 0, 0))
	await Kit.steps(self, 60)
	var echo := RecognitionResult.new()
	echo.echo = true
	t.check(cs.form_allowed("bolt", echo), "an open one may be repeated: its glyph is shown first")
	_table({})
	t.check(not cs.form_allowed("bolt", echo), "a closed one may not")
	var tap := Stroke.new()
	tap.hand = m.inputs[2].wand_hand()
	tap.screen_size = Vector2(1280, 720)
	tap.crosshair = tap.screen_size * 0.5
	for i in 4:
		tap.points.append(tap.crosshair)
		tap.times.append(i * 0.02)
	tap.released_at = 0.08
	var mana := cs.pool.mana
	var events := cs.events.size()
	var why := []
	cs.fizzled.connect(func(_s, _at, reason): why.append(reason))
	cs._on_released(tap, Vector3.ZERO)
	t.check(is_equal_approx(cs.pool.mana, mana) and cs.events.size() == events and why.size() == 1, "nothing paid, nothing cast (%s)" % [why])
	await Kit.close(self, m)
	_restore()


func test_nothing_is_written_for_the_campaign() -> void:
	_table({"space:bolt:1":{"wire":false}})
	var m := await Room.room(self)
	var record := preload("res://scripts/ordan/book/cast_record.gd").attach(m.court, m.casters)
	var before := var_to_str(Save.data)
	var ink = record.study
	t.check(ink != null, "the room has its observer")
	await Room.cast(self, m, 1, ["space"], "bolt", Vector3(0, 0, 0))
	await Room.cast(self, m, 0, ["space"], "bolt", Vector3(0, 0, 0))
	await Room.cast(self, m, 0, ["space"], "rune", Vector3(0, 0, 0))
	await Kit.steps(self, 60)
	t.check(not preload("res://scripts/ordan/book/rival_ink.gd").receive(m, 0, {"rival":1, "student":0, "learned":true, "school":"space"}), "no scroll out of a room of friends")
	t.eq(var_to_str(Save.data), before, "the save is what it was")
	await Kit.close(self, m)
	_restore()


## A guest's court has no home and no simulation, and still shows what the foe holds.
func test_a_guest_knows_by_the_option_alone() -> void:
	_table({"space:bolt:1":{"wire":true}})
	var o := {"mode":"net", "foe":"dummy", "party":true, "replica":true, "players":3, "arena":"lake", "full_magic":true, "local_slot":2}
	var m := Kit.start(self, o)
	t.check(Friends.on(m) and Room.home(m) == null, "no authority in a guest")
	t.eq(m.casters[1].symbols, SEVEN + ["two_bars"], "the same book as the host's")
	await Kit.close(self, m)
	_table({"space:bolt:1":{"wire":false}})
	m = Kit.start(self, o)
	t.eq(m.casters[1].symbols, SEVEN, "over the network only what has a wire")
	await Kit.close(self, m)
	_restore()
