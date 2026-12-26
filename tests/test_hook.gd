extends "res://tests/pair_wave_kit.gd"
## The blade must reach the vulnerable part. Discovering a broken arm
## elsewhere on the fighter is never a valid substitute.
const BATCH := ["hook"]
const Art := preload("res://scripts/duel/pairs/hook_art.gd")
const Line := preload("res://scripts/duel/pairs/hook_line.gd")
const Rescue := preload("res://scripts/duel/pairs/lifeline.gd")


func test_each_hook_ending_reaches_a_body() -> void:
	t.eq(Pairs.forms_of(BOOK.hook), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], "the whole school desk")
	await forms_on_a_man(BATCH)


func test_hook_against_moving_creatures() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_uses_the_same_hook() -> void:
	await from_the_other_seat(BATCH)


func test_a_noisy_first_hand_fires_the_hook_without_a_retry() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var pen := Guide.GuidePen.new(24)
	pen.direction = Picker.flick("C").rotated(deg_to_rad(-4.0))
	var path := pen.draw({"symbols":BOOK.hook, "ending":"bolt", "size":0.23,
		"speed":1.24, "noise":0.28, "comma_s":0.55, "events":true, "hz":HZ,
		"screen":get_viewport().get_visible_rect().size})
	var ci := m.court.caster
	await draw(m.court, path, ci.wand_hand())
	if ci.charged():
		await tap(m.court, ci.wand_hand())
	var ev: CastEvent = m.casters[0].last_event
	var c: Variant = pairs_of(m).last
	t.check(ev != null and ev.spec != null and ev.spec.subject == "blades" and ev.spec.payload == "telekinesis"
		and ev.spec.form == "bolt" and ev.mana_before > ev.mana_after and is_instance_valid(c) and c.ev == ev,
		"first-pass barb then C with a tilted finishing stroke")
	await Kit.close(self, m)


func test_a_close_attacker_meets_the_barbed_sleeves() -> void:
	var m := await lab_match(BOOK.hook)
	await lane(m, 2.2)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.hook, "imbue", f.torso.global_position, 0.16)
	if t.check(c != null and c.coat > 0.0, "the sleeves are armed"):
		var told: Dictionary = c.told
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3(-9, 0, 0)
		h.mass_kg = 1.0
		HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3.RIGHT * 0.1, 77, Vector3.LEFT)
		t.check(await until(HZ, func(): return told.has("reeled")), "close contact earns a real answering pull")
		t.check(told.has("burst_coat") and told.get("paid_off") == f and not told.has("returned"),
			"the sleeves caught the attacker without severing")
	await Kit.close(self, m)


func test_the_shot_hauls_a_whole_wizard_after_the_barb() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hook, "bolt", f.torso.global_position)
	if t.check(c != null, "barb then C"):
		var told: Dictionary = c.told
		t.check(c.ev.stroke != null and c.ev.spec.subject == "blades" and c.ev.spec.payload == "telekinesis"
			and c.ev.mana_before > c.ev.mana_after, "paid for in that order")
		if t.check(await until(HZ, func(): return told.has("gripped")), "the blade landed and the hand took it"):
			var limb: VoxelPart = told.lodged
			var from := foot_of(f)
			var toward := from.direction_to(foot_of(m.wizard(0).f))
			t.check(told.gripped == limb and not told.has("reeled"), "a visible windup on the part actually struck")
			t.check(not RuneTrap.claim_control(f, 0.1), "one shared control window already occupied")
			var geometry := []
			c.paint(geometry)
			t.check(geometry.size() > 210 and geometry.size() < 680, "a bounded blade, hand and chain")
			await Kit.steps(self, HZ)
			var d := (foot_of(f) - from).dot(toward)
			t.check(told.get("reeled") == limb and told.has("released") and f.alive and not limb.severed,
				"the victim travels with the caught part, then regains control")
			t.check(d > 0.40 and d < 4.5, "finite real pull toward the wielder, %.2f m" % d)
	await Kit.close(self, m)


func test_earth_stops_the_blade_but_arcane_only_opens_the_hand() -> void:
	for school: String in ["earth", "arcane"]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.hook, "bolt", f.torso.global_position)
		if t.check(c != null and c.thrown.size() == 1, "a single flying hook"):
			var told: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown[0]
			if school == "earth":
				pairs_of(m).touch(school, "blunt", p.pos)
				t.check(not p.in_flight() and told.has("blunted"), "stone blunts the incoming blade")
			elif t.check(await until(HZ, func(): return told.has("gripped")), "the hand has closed"):
				var at: Vector3 = c.line.point()
				pairs_of(m).touch(school, "blunt", at)
				t.check(told.has("dispelled") and told.has("released") and c.line.valid(), "the barb stays after the grip breaks")
			await Kit.steps(self, HZ)
			t.eq(told.has("lodged"), school == "arcane", "only the dispelled hand left a cut")
			t.check(not told.has("reeled") and not told.has("returned"), "no delayed pull")
		await Kit.close(self, m)


func test_lifeline_releases_the_hand_without_erasing_the_barb() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hook, "bolt", f.torso.global_position)
	if t.check(c != null, "paid hook"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("gripped")), "a live hook grip"):
			var grip: Line = c.line
			t.check(grip.is_in_group("pair_grips"), "same group as other rescuable hands")
			var rescue := Rescue.new()
			rescue.process_mode = Node.PROCESS_MODE_DISABLED
			m.court.add_child(rescue)
			rescue._free(f)
			rescue.queue_free()
			t.check(told.has("rescued") and grip.valid() and not grip.held, "the cut remains after the rescue")
			t.check(not grip.is_in_group("pair_grips") and not RuneTrap.claim_control(f, 0.1), "rescue preserves immunity")
			await Kit.steps(self, HZ)
			t.check(not told.has("reeled") and not told.has("returned"), "no delayed yank")
	await Kit.close(self, m)


func test_only_a_large_barb_on_a_prior_wound_can_tear_off_the_part() -> void:
	# All three large shots are paid for and drawn. The first two hit
	# a prior wound. The final one is a fresh hit on sound flesh.
	for row: Array in [["bolt", 0.41, true], ["beam", 0.41, true], ["bolt", 0.41, false], ["bolt", 0.23, true]]:
		var m := await plain()
		await lane(m, 5.5)
		var f := m.wizard(1).f
		var shin: VoxelPart = f.by_name.shinR
		var other: VoxelPart = f.by_name.shinL
		# Use the fighter's fracture path. The wrong leg is also cracked
		# in the negative case, so a scan over all limbs cannot pass.
		var damaged := shin if bool(row[2]) else other
		f._fracture(damaged, Vector3.ZERO, 13.0, {}, 1)
		t.eq(Line.prepared(f, shin, shin.global_position), bool(row[2]), "stage one is local to the targeted leg")
		# A fracture changes the stance. Let the feet settle before sighting
		# along the outside edge so the swept blade clears the nearer boot.
		await Kit.steps(self, 2 * HZ)
		var ankle := shin.global_position + (shin.global_position - other.global_position).slide(UP).normalized() * 0.10 - UP * 0.045
		var c := await cast_pair(m, BOOK.hook, row[0], ankle, row[1])
		if t.check(c != null, "cast %s at the exposed shin" % row[0]):
			var big := float(row[1]) > 0.35
			var qualifies := big and bool(row[2])
			t.eq(c.spec.size_class == RecognitionResult.Size.LARGE, big, "the hand drew the requested blade size")
			var told: Dictionary = c.told
			if t.check(await until(HZ, func(): return told.has("lodged")), "hit the offered leg"):
				t.check(told.lodged == shin, "contact on the selected shin, got %s" % told.lodged.part_name)
				var old := shin.global_position
				var toward := old.direction_to(m.wizard(0).f.torso.global_position).slide(UP).normalized()
				await Kit.steps(self, HZ / 2)
				t.eq(told.has("qualified"), qualifies, "the wound is read before the first cut")
				t.eq(shin.severed, qualifies, "only a qualified yank separates this joint")
				t.check(not other.severed and not f.head.severed and f.alive, "no second body part and no automatic knockout")
				if qualifies:
					t.check(told.get("returned") == shin and shin.joint == null, "same physical part, freed from its joint")
					t.check((shin.global_position - old).dot(toward) > 0.55, "the freed part actually travels back")
				else:
					t.check(told.get("reeled") == shin and not told.has("returned"), "the whole body comes instead")
		if row[0] == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.close(self, m)


func test_a_ward_intercepts_the_actual_barb() -> void:
	var m := await plain({"book":wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.hook)
	if t.check(c != null and c.thrown.size() == 1, "a real enemy shot"):
		var p: SolidPieces.Piece = c.thrown[0]
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(p.ward_hit and p.ward_f == m.wizard(0).f.get_instance_id(), "the pane took the contact")
		t.check(not told.has("lodged") and not told.has("reeled"), "nothing behind it was caught")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_held_ray_cannot_renew_its_pull() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var count := []
	pairs_of(m).said.connect(func(_cast: Node, event: String) -> void:
		if event in ["gripped", "reeled"]:
			count.append(event))
	var c := await cast_pair(m, BOOK.hook, "beam", f.torso.global_position)
	if t.check(c != null, "a real held Ray"):
		var told: Dictionary = c.told
		var spent: Dictionary = c._given
		var budget: float = c.budget
		await Kit.steps(self, HZ)
		t.eq(count, ["gripped","reeled"], "no second control from keeping the button down")
		t.check(told.get("cuts", 0) >= 2 and not told.has("returned"), "the barb keeps cutting but never escalates")
		t.check(float(spent.get(f.get_instance_id(), 0.0)) <= budget + 0.001, "every Ray beat shares one budget")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_the_toad_loses_matter_without_a_humanoid_tear() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var whole: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.hook)
	if t.check(c != null, "draw the hook in a creature room"):
		var told: Dictionary = c.told
		t.check(await until(3 * HZ, func(): return told.has("lodged")), "the hook reached a beast")
		t.check(await until(HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < whole),
			"the story director takes the cut from the creature")
		t.check(not told.has("qualified") and not told.has("returned"), "never detach a creature proxy")
	await shut(d)


func test_hook_reads_as_a_barb_and_a_chain_without_colour() -> void:
	var shot := Art.flying(0.01, 16.0)
	var later := Art.flying(0.21, 16.0)
	t.check(shot.size() > 90 and shot.size() < 170, "bounded curved blade")
	t.check(shot.map(func(q): return q[0]) != later.map(func(q): return q[0]), "the blade turns in flight")
	var loose := []
	var taut := []
	Art.chain(loose, Vector3.ZERO, Vector3.RIGHT * 8.0, 0.0, 0.0)
	Art.chain(taut, Vector3.ZERO, Vector3.RIGHT * 8.0, 1.0, 0.2)
	t.check(loose.any(func(q): return q[0].y < -0.42) and taut.all(func(q): return absf(q[0].y) < 0.1), "the open links snap straight")
