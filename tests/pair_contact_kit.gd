extends "res://tests/pair_robe_kit.gd"
## Arm a paid coat through the real pen. A director strike has no wizard
## seat. An unowned fall also has no seat, but must not pick a bystander.
const Forms := preload("res://scripts/duel/pairs/pair_forms.gd")


func story_contact(id: String, fall := false, trigger := "shed", remote := false) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[id])
	if not t.check(is_instance_valid(c) and c.coat > 0.0 and c.lasting and c.ev.stroke != null
			and c.ev.mana_before > c.ev.mana_after and c.spec.form == "imbue"
			and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]), id + " paid and counted at release"):
		await shut(d)
		return
	var marks: Dictionary = c.told
	var affected := []
	c.body_affected.connect(func(target: Fighter): affected.append(target.get_instance_id()))
	f.teleport(Vector3(a.pos().x, 0.0, a.pos().z) + a.brain.gaze_axis().slide(UP).normalized() * (3.4 if remote else 1.44), true)
	await Kit.steps(self, 3)
	var delivered := []
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if body == f and h.school == "earth":
			delivered.append(Forms.coat_hit(h, h.point)))
	var beast := a.get_instance_id()
	f.untouchable = false
	if fall:
		t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), id + " fell on the wearer")
	else:
		d.strike(a, "earth", 0.4)
	d.yard.hits.drain()
	if t.check(delivered.size() == 1, id + " received one actual blow"):
		var q: Dictionary = delivered[0]
		t.check(q.slot == -1 and q.beast == (0 if fall else beast), id + " attack origin survives contact")
		t.check(c.coat <= 0.0 and marks.has(trigger) and c.struck.is_empty() and affected.is_empty(),
			id + " spends the coat once without a nested hit")
		if fall or remote:
			await Kit.steps(self, 16)
			t.check(affected.is_empty() and not marks.has("paid_off") and not marks.has("pool"),
				id + " no return to a distant or innocent toad")
		elif id == "hood_down":
			t.check(not c.shelter_flash(f) and not c.flaps.is_empty(), "the lining came off before a flash")
			await Kit.steps(self, 8)
			t.check(affected.is_empty() and not marks.has("shaded"), "no second use and no offensive tug")
		else:
			if t.check(await until(HZ, func(): return marks.has("paid_off")), id + " reacted to the attacker"):
				t.check(marks.paid_off == a and affected == [beast], id + " reached the right creature once")
				contact_effect(id, marks, c)
	await shut(d)


func contact_effect(_id: String, _marks: Dictionary, _cast: Node) -> void:
	pass
