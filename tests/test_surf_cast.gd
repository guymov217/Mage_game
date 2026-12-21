extends "res://tests/duel_a_kit.gd"
## From clean glyphs through real bolts to an isolated replica.
const Kit := preload("res://tests/duel_c_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Slide := preload("res://scripts/duel/party_slide.gd")
const OPTS := {"mode": "net", "party": true, "dedicated": true, "probe": true, "clear_lane": true}
const SYMBOL := {"water": "wave", "ice": "triangle"}


func _launch(m: DuelMatch, origin: Vector3, target: Vector3, school := "water", payload := "") -> bool:
	var ev := CastEvent.new()
	ev.caster = m.wizard(0)
	ev.tip = origin
	ev.aim_dir = origin.direction_to(target)
	ev.lock_point = target
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = ev.aim_dir
	var rec := Recognizer.new()
	var symbols := [SYMBOL[school]]
	if not payload.is_empty():
		symbols.append(SYMBOL[payload])
	for salt in 60:
		var pen := stroke(symbols[0], "bolt", 0.25, 0.12, hash(school + "bolt") % 100000 + salt,
			{"screen": Vector2(1600, 900), "symbols": symbols, "comma_s": 0.55})
		var s := Grammar.compose(rec.recognize(pen, {"symbols": Caster.mvp_symbols()}), ctx)
		if s != null and s.subject == school and s.payload == payload and s.form == "bolt" \
				and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL and not s.backfire:
			ev.spec = s
			break
	if not t.check(ev.spec != null, "recognized a clean bolt " + str(symbols)):
		return false
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	return t.check(spells.execute(ev) != null, "real bolt launched " + str(symbols))


func test_ice_and_both_orders_of_the_freezing_bolt_reach_the_floor() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 48)
	var slide := m.court.get_node("PartySlide") as Slide
	var patch_types := []
	slide.patch_started.connect(func(kind, start, end, _radius, _life): patch_types.append([kind, start == end]))
	for pair in [["ice", ""], ["water", "ice"], ["ice", "water"]]:
		if _launch(m, m.wizard(0).tip(), Vector3(6, -0.1, 1), pair[0], pair[1]):
			await Kit.steps(self, 68)
	t.eq(patch_types, [["ice", false], ["ice", false], ["frost_star", true]], "single lane, frozen lane, radial star")
	await Kit.close(self, m)


func test_water_bolt_hits_the_floor_and_crosses_the_wire_only_once() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 48)
	var wire := World.new()
	wire.bind(m, true)
	var slide := m.court.get_node("PartySlide") as Slide
	var patches := []
	slide.patch_started.connect(func(kind, start, end, radius, life): patches.append(["slide", 0, kind, start, end, radius, life]))
	var contacts := []
	m.court.solid.contacted.connect(func(p, hit):
		if p.form == "bolt" and p.school == "water" and hit.first:
			contacts.append([hit.at, hit.normal, hit.floor]))
	if not _launch(m, m.wizard(0).tip(), Vector3(6, -0.1, 1)):
		await Kit.close(self, m)
		return
	var cues := []
	for tick in 80:
		await Kit.steps(self, 1)
		for event: Array in wire.drain():
			if event[0] == "slide":
				cues.append(event)
	print("   water contacts=", contacts, " cues=", cues)
	if not t.check(not contacts.is_empty() and patches.size() == 1 and cues.size() == 1, "one physical landing, patch and cue"):
		await Kit.close(self, m)
		return
	t.eq(cues, patches, "serialized footprint matches the authoritative shape")
	var start: Vector3 = cues[0][3]
	var end: Vector3 = cues[0][4]
	t.check(cues[0][2] == "water" and start.distance_to(contacts[0][0]) < 0.25 and end.z < start.z - 1.0, "current follows actual impact and aim")
	t.check(not wire.apply(cues), "authority never consumes its own event")
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "party": true, "replica": true, "local_slot": 1})
	Pose.new().freeze(m, 1)
	wire.bind(m, false)
	var body := m.wizard(1).f
	var before := body.torso.global_transform
	t.check(wire.apply(bytes_to_var(var_to_bytes(cues))), "replica accepts the host footprint")
	t.check(body.torso.global_transform == before and m.court.get_node_or_null("PartySlide") == null \
		and wire.drain().is_empty(), "no second simulation or echo")
	for change in [[1, 2], [2, "lava"], [3, Vector3.INF], [4, start + Vector3.UP], [4, start + Vector3.RIGHT * 8.0], [5, 0.0], [5, 4.0], [6, NAN], [6, 5.0]]:
		var bad: Array = cues[0].duplicate()
		bad[change[0]] = change[1]
		t.check(not wire.apply([bad]), "invalid footprint rejected before presentation")
	var flood := []
	flood.resize(World.MAX_SLAMS + 1)
	flood.fill(cues[0])
	t.check(not wire.apply(flood), "cue count cannot exceed the shared party event limit")
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "ranked": true, "replica": true})
	wire.bind(m, false)
	t.check(not wire.apply(cues), "no social fields in a ranked duel")
	await Kit.close(self, m)


func test_ward_intercepts_water_before_it_can_create_a_patch() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 48)
	var wire := World.new()
	wire.bind(m, true)
	var slide := m.court.get_node("PartySlide") as Slide
	var patches := []
	slide.patch_started.connect(func(kind, _a, _b, _radius, _life): patches.append(kind))
	var victim := m.wizard(1)
	var ward := DuelWard.of(victim)
	var input: CasterInput = m.inputs[1]
	input.press(1 - input.wand_hand())
	await Kit.steps(self, 3)
	t.check(ward.up, "defender raised the pane")
	var at := victim.f.torso.global_position
	if _launch(m, at + ward.facing() * 2.1, at):
		await Kit.steps(self, 90)
		t.check(not ward.strikes.is_empty(), "the bolt actually reached the ward")
		t.check(patches.is_empty() and slide._patches.is_empty() and wire._slams.is_empty(), "interception leaves no hidden or replicated current")
	input.unpress(1 - input.wand_hand())
	await Kit.close(self, m)
