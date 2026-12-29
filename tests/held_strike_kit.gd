extends "res://tests/aperture_kit.gd"
## Preserve real payment, movement, event, health and count assertions.
## Add the reserved strike delay only to waits that need the real hit.


func moving_aperture(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(4*HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			t.check(notes.has("pressure") and hits.size()==1,"one hit on this moving body")
	await Kit.close(self,m)


func from_the_other_seat(ids: Array) -> void:
	for id: String in ids if ONLY == "" else [ONLY]:
		var m := await plain({"book": wide()})
		await lane(m, 6.0)
		var me := m.wizard(0).f
		var c := await rival_casts(m, BOOK[id])
		if t.check(c != null, "%s from the other seat" % id):
			var told: Dictionary = c.told
			t.check(await until(4 * HZ, func(): return told.has("paid_off")), "%s reaches me: %s" % [id, told.keys()])
			t.check(me.alive, "and I live")
		await Kit.close(self, m)


func beast_bolt_and_coat(id: String) -> void:
	for form: String in ["bolt", "imbue"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var cells: int = a.visual.cell_count()
		var c := await coat_in_room(d, a, BOOK[id]) if form == "imbue" else await cast_at(d, a, BOOK[id])
		if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
				and c.spec.form == form and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
				and c.spec.payload == GlyphBank.school_of(BOOK[id][1]), id + " paid " + form + " in a real creature room"):
			if form == "bolt":
				var marks: Dictionary = c.told
				t.check(await until(4 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), id + " takes matter from the moving toad")
				t.check(marks.has("paid_off"), id + " reached the director")
			else:
				t.check(c.coat > 0.0 and c.struck.is_empty(), id + " stays on the wizard until a blow")
		await shut(d)


func windy_sleeve(id: String) -> void:
	await _held_cloth(id, false)
	await _held_cloth(id, true)


func _held_cloth(id: String, close: bool) -> void:
	var m := await lab_match(BOOK[id], {"foe":"still"})
	await lane(m, 1.61 if close else 5.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[id], "imbue", f.torso.global_position, 0.16)
	if windy_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		# Recheck the distance after both hands finish the draw.
		if close:
			f.teleport(foot_of(me) + Vector3.RIGHT * 1.43, true)
			await Kit.steps(self, 9)
		_wind_gap(c, me, f, close, id)
		var origin := me.torso.global_position
		var limb: VoxelPart = c.brushes(f, origin, float(c.cfg.reach_m))
		var visible: bool = is_instance_valid(limb) and c.sees(origin, limb.global_position)
		t.check(c.targetable(f) and visible == close, "only the near sender is exposed within reach")
		var sender := f.get_instance_id()
		var receipts := []
		var key: String = c.spec.subject + "+" + c.spec.payload
		m.court.hits.landed.connect(func(hit: HitEvent, who: Fighter, part: VoxelPart, _result: Dictionary) -> void:
			if hit.caster_id == me.slot and hit.get_meta(&"pair","") == key:
				t.check(part.fighter == who and hit.point.is_finite() and hit.momentum() > 0.0, "physical return")
				receipts.append(who.get_instance_id()))
		for i in 2:
			var h := HitEvent.new()
			h.caster_id = f.slot
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3.LEFT * 9.0
			h.mass_kg = 1.0
			HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3.RIGHT * 0.1, 77 + i, Vector3.LEFT)
		m.court.hits.drain()
		t.check(c.coat <= 0.0 and marks.has("shed") and applied.is_empty(), "one deferred reply")
		if close:
			t.check(await until(4*HZ, func(): return marks.has("returned")), "the delayed response reaches its sender")
			await Kit.steps(self, 10)
			t.check(applied == [f.get_instance_id()] and marks.get("pressure") == f.get_instance_id(), "the right wizard once")
			t.eq(marks.get("waiting"), sender, "the sleeve reserved its attacker")
			t.eq(marks.get("returned"), sender, "the return names the original attacker")
			t.eq(receipts, [sender], "exactly one landed return to the attacker")
		else:
			await Kit.steps(self, 4*HZ)
			t.check(applied.is_empty() and receipts.is_empty() and not marks.has("waiting")
				and not marks.has("returned") and not marks.has("pressure"), "the distant sender spends the coat without a reply")
		print("HELD_SLEEVE close=", close, " sender=", sender, " receipts=", receipts,
			" affected=", applied, " events=", marks.keys())
	await Kit.close(self, m)


func windy_beast(id: String, stray: bool) -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var target := beast.get_instance_id()
	var me := d.wizard.f
	var c := await coat_in_room(d, beast, BOOK[id])
	if windy_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		me.teleport(Vector3(beast.pos().x, 0.0, beast.pos().z) + beast.brain.gaze_axis().slide(UP).normalized() * 1.41, true)
		await Kit.steps(self, 3)
		var before: int = beast.visual.cell_count()
		me.untouchable = false
		if stray:
			t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "falling debris")
		else:
			d.strike(beast, "earth", 0.4)
		d.yard.hits.drain()
		t.check(marks.has("shed") and c.coat <= 0.0 and applied.is_empty(), "no re-entry from the hit queue")
		if stray:
			await Kit.steps(self, 3*HZ)
			t.check(applied.is_empty() and not marks.has("returned"), "never choose a nearby bystander")
		else:
			t.check(await until(4*HZ, func(): return not is_instance_valid(beast) or not beast.alive or beast.visual.cell_count() < before), "the attacking beast loses cells")
			t.check(applied == [target] and marks.get("returned") == target and marks.get("pressure") == target, "one reply to the real attacker")
	await shut(d)
