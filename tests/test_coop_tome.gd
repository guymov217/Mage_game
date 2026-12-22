extends "res://tests/duel_a_kit.gd"
## Keep the actual expedition, gates and hit queue. Speed only the existing
## waits and defeat earlier waves using the same kit as the ENet probe.
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Tome := preload("res://scripts/duel/coop_tome.gd")


func _start(seats: int, level: int, replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net" if seats > 1 else "coop", "arena":"library", "coop":true,
		"difficulty":level, "players":seats, "dedicated":seats > 1 and not replica, "replica":replica, "seed":16})
	m._fight()
	await Kit.steps(self, 10)
	return m


func _reach(m: DuelMatch) -> Creature:
	var r: Variant = m.coop_rules
	for i in 800:
		Fast.accelerate(m)
		if r.wave == 10 and not r.beasts.active.is_empty():
			var a: Creature = r.beasts.active[0]
			if t.eq(a.cid, Tome.ID, "Library final gate, wave 10"):
				return a
			return null
		Fast.defeat(m)
		await Kit.steps(self, 1)
	t.check(false, "no library gate became stuck before the finale")
	return null


func _element(school: String, slot := 0, shared: Variant = null) -> HitEvent:
	var ev := HitEvent.new()
	ev.school = school
	ev.caster_id = slot
	ev.velocity = Vector3.RIGHT * 22.0
	ev.mass_kg = 1.0
	if shared is Dictionary:
		SpellHits.set_cast(ev, shared)
	return ev


func _land(m: DuelMatch, a: Creature, school: String, slot: int) -> void:
	var ev := _element(school, slot)
	ev.point = a.part_target("spine")
	m.court.hits.push(ev, a, a.torso)
	m.court.hits.drain()


func _lock(m: DuelMatch, a: Creature, at: Vector3) -> void:
	var flight: float = m.coop_rules.beasts._lock_attack(a, at)
	a.memory.started = m.clock
	a.memory.target_slot = 0
	a.memory.launched = false
	a.memory.warn_until = m.clock + float(a.cfg.windup) + flight


func test_binding_is_timed_once_per_cast_and_per_turn() -> void:
	var s := {"singe_until":0.0, "rebinding":false, "stress":0.0, "launched":false,
			"warn_until":6.0, "started":4.0, "target_slot":0}
	var cast := {}
	t.eq(Tome.contact(s, _element("earth"), 0.0, 0.0, 0.8, 1), "", "Earth alone never earns combo wear")
	t.eq(Tome.contact(s, _element("fire", 0, cast), 0.0, 0.0, 0.8, 1), "ignited", "Fire lights the ribbon")
	t.eq(Tome.contact(s, _element("earth", 0, cast), 0.1, 0.1, 0.8, 1), "", "one cast cannot break its own seal")
	Tome.contact(s, _element("fire"), 1.0, 1.0, 0.8, 1)
	t.eq(s.singe_until, Tome.OPEN_FOR, "successive sparks never extend the opening")
	t.eq(Tome.contact(s, _element("earth"), 4.0, 4.0, 0.8, 1), "", "late stone gets normal wear only")
	Tome.contact(s, _element("fire"), 4.1, 4.1, 0.8, 1)
	t.eq(Tome.contact(s, _element("earth"), 4.2, 4.2, 0.8, 1), "interrupted", "the unlaunched warning can be stopped")
	t.check(s.warn_until == 0.0 and s.target_slot == -1 and is_equal_approx(s.stress, 1.8), "bounded solo break")
	t.eq(Tome.contact(s, _element("fire"), 4.5, 4.5, 0.8, 1), "", "cannot stunlock the next page")
	s.rebinding = false
	s.warn_until = 6.0
	s.launched = true
	Tome.contact(s, _element("fire"), 5.0, 5.0, 0.8, 4)
	t.eq(Tome.contact(s, _element("earth", 3), 5.2, 5.2, 0.8, 4), "cracked", "a committed impression survives")
	t.check(s.warn_until == 6.0 and is_equal_approx(s.stress, 4.8), "four players get at most three bonus blows")


func test_locked_footprint_and_readable_floor_art() -> void:
	var s := {"page":2, "aim":Vector3(1.0,1.0,1.0), "phase":1, "impact_at":Vector3.ZERO}
	Tome.turn(s, Vector3(-4.0,3.0,1.0))
	t.eq(s.page, 0, "the opening page is Earth")
	t.eq(Tome.share(s, s.aim), 1.0, "centre")
	t.eq(Tome.share(s, s.aim + Vector3.RIGHT * 1.3), 0.0, "side of the open strip")
	t.eq(Tome.share(s, s.aim + Vector3.BACK * 3.5), 0.0, "past the tip")
	t.check(Tome.share(s, s.aim + Vector3.BACK * 3.2) > 0.0, "tip is still dangerous")
	t.eq(Tome.share(s, s.aim + Vector3.UP * 1.2), 0.0, "a raised wizard clears a floor strike")
	var marks := []
	Tome.outline(marks, s, 0.52)
	var single := marks.size()
	s.phase = 2
	t.eq(Tome.share(s, s.aim), 1.0, "cross cannot double hit")
	t.check(Tome.share(s, s.aim + Vector3.RIGHT * 1.3) > 0.0, "second arm is live")
	t.eq(Tome.share(s, s.aim + Vector3(1.4,0,1.4)), 0.0, "the diagonal leaves an escape lane")
	for i in 3:
		s.page = i
		marks.clear()
		Tome.outline(marks, s, 0.55)
		t.check(marks.size() > single and marks.size() < 720, "two visible strips within the instance budget")
		Tome.burst(marks, s, 0.5)
		for cell: Array in marks:
			if not (cell[0] as Vector3).is_finite() or cell[1] <= 0.0:
				t.check(false, "no invalid warning or impact cells")
				return


func test_library_wave_runner_scales_and_can_clear_by_wear() -> void:
	var capacity := 0.0
	var speed := 0.0
	for trial in [[1,1], [2,2], [4,3]]:
		var m := await _start(trial[0], trial[1])
		var a := await _reach(m)
		if a == null:
			await Kit.close(self,m)
			return
		t.check(a.boss and a.memory.capacity > capacity and float(a.cfg.speed) > speed, "boss endurance and tempo scale")
		t.check(is_equal_approx(a.torso.part_scale, Tome.SCALE) and is_equal_approx(a.visual.scale.x, Tome.SCALE), "occupied body fits the visible book")
		capacity = a.memory.capacity
		speed = a.cfg.speed
		for i in 140:
			if m.decided:
				break
			Fast.defeat(m)
			Fast.accelerate(m)
			await Kit.steps(self,1)
		t.check(m.decided and m.coop_rules.stage == "won" and m.score.count(10) == trial[0], "ordinary wear and final support produce one shared victory")
		await Kit.close(self,m)


func test_actual_party_contacts_and_guest_recovery_after_a_lost_gate() -> void:
	var m := await _start(2,2)
	var a := await _reach(m)
	if a == null:
		await Kit.close(self,m)
		return
	var pose := Pose.new()
	var layout := DuelMatch.Arenas.layout(m.court)
	var roster: Array = m.court.get_meta(&"coop_boss_roster")
	m.court.remove_meta(&"coop_boss_roster")
	t.check(layout != DuelMatch.Arenas.layout(m.court), "a pre-Tome Library is rejected at ready")
	m.court.set_meta(&"coop_boss_roster",roster)
	var at := m.wizard(0).f.torso.global_position
	_lock(m,a,at)
	var s := a.memory
	var heading: Vector3 = s.quill
	s.hp_ratio = 0.46
	t.eq(s.phase,1,"losing health does not change a written warning")
	_land(m,a,"fire",0)
	t.check(s.stress > 0 and s.singe_until > a.age, "a real Fire hit chips and lights the book")
	var snap := pose.capture(m,0)
	t.check(pose.valid_beasts(m,snap),"the active first page is valid")
	var stress := float(s.stress)
	_land(m,a,"earth",1)
	t.check(s.rebinding and s.warn_until == 0.0 and s.stress > stress + 2.0, "the ally breaks and interrupts with a real hit")
	_lock(m,a,at)
	t.check(s.phase == 2 and s.page == 1,"the next impression changes pattern and element")
	var second := pose.capture(m,0)
	await Kit.close(self,m)
	var guest := await _start(2,2,true)
	pose.freeze(guest)
	t.eq(DuelMatch.Arenas.layout(guest.court),layout,"client and referee agree on the roster")
	for bad in [["page",3],["page",1.0],["quill",Vector3.UP],["quill",Vector3.ZERO],
			["singe_until",NAN],["singe_until",99999.0],["rebinding",true],["cid","moth_mother"]]:
		var broken := snap.duplicate(true)
		broken.beasts[0][bad[0]] = bad[1]
		t.check(not pose.apply(guest,broken) and guest.coop_rules.cleared == 0,"reject invalid " + str(bad[0]) + " before mutation")
	if t.check(pose.apply(guest,snap), "missed Library arrival recovered from a complete snapshot"):
		var actor: Creature = guest.coop_rules.beasts.active[0]
		t.check(actor.cid == Tome.ID and actor.torso.freeze and actor.memory.quill == heading, "frozen replica has identical lanes")
		var view: Variant = preload("res://scripts/duel/coop_view.gd").attach(guest)
		view._process(0.0)
		t.check(view._tome_name == Tome.title() and view._flame > 0 and view._charge < 0,"localized Fire opening on the replica HUD")
		t.check(pose.apply(guest,second) and actor.memory.phase == 2 and actor.memory.rebinding, "lost binding break and new crossed pattern recovered")
		view._process(0.0)
		t.eq(view._flame,0,"the stale flame disappears")
	await Kit.close(self,guest)


func test_committed_page_hits_real_bodies_and_respects_a_dodge_and_ward() -> void:
	var m := await _start(1,2)
	var a := await _reach(m)
	if a == null:
		await Kit.close(self,m)
		return
	var wiz := m.wizard(0)
	var f := wiz.f
	var at := f.torso.global_position
	var ward := DuelWard.of(wiz)
	var dash := DuelDodge.of(wiz)
	a.set_pose(Transform3D(Basis.IDENTITY, at + Vector3.UP * 3.2 + ward.facing() * 1.2))
	var hits := []
	m.court.hits.landed.connect(func(ev: HitEvent, who: Fighter, _part: VoxelPart, _res: Dictionary):
		if ev.spell_name == Tome.ID and who == f:
			hits.append(ev))
	for i in 5:
		_lock(m,a,at)
		if i == 0:
			dash.pass_until = dash.clock + 0.2
		if i == 1:
			dash.pass_until = -1.0
			ward._raise()
		m.coop_rules.beasts._impact(a)
		m.court.hits.drain()
		if i == 1:
			t.check(hits.is_empty() and ward.hp < Tuning.f("defense.ward_durability"),"dash and facing Ward stop their respective pages")
			ward._lower()
	if t.eq(hits.size(),3,"a single real hit per unguarded impression"):
		t.check(hits[0].school == "water" and hits[0].wet > 0.0, "tidal page soaks")
		t.eq(hits[1].school,"earth","stone page")
		t.check(hits[2].school == "fire" and hits[2].heat > 0.0,"flame page burns")
	await Kit.close(self,m)
