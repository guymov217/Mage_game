extends "res://tests/pair_beast_kit.gd"
## The unique pairs in the campaign's creature rooms: a real room, its own creature with its own rules, the drawn spell.


## What is loose in a creature room stands by its walls: benches, notice boards and lecterns, 7 m and more from both, no iron. A pair
## that charges iron or drops a thing that stands by the foe is given one here, at the places its own suite gives it (clutter_kit,
## test_pairs_live_conductor): without one it rightly says so and does nothing. Steered Prop wakes the room's own furniture.
const LOOSE := ["iron_guard", "live_conductor", "prop_drop"]


func _furnish(d: CreatureDirector, id: String) -> void:
	var at := (d.active[0].pos() as Vector3).slide(UP)
	var me := d.player()
	var way := (me - at).slide(UP).normalized()
	if id == "prop_drop":
		for gap: float in [1.31, 2.63, 4.83]:
			_thing(d, "wood", at + way * gap + way.cross(UP) * 1.12, Vector3(0.43, 0.62, 0.46), UP * 0.36)
	else:
		_thing(d, "iron", d.wizard.f.torso.global_position - way * 1.34 - way.cross(UP) * 0.19, Vector3(0.18, 0.21, 0.21), Vector3.ZERO)
	await Kit.steps(self, 3)


func _thing(d: CreatureDirector, matter: String, at: Vector3, size: Vector3, mid: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	Breakable.make(d.yard, "ac_low_wall", matter, at, 0.0, box, mid, [], {}, false, 0.31).has_chunk_model = false


func answers(key: String, forms := ["bolt"], ids := BOOK.keys()) -> void:
	for id: String in ids:
		for form: String in forms:
			var d: CreatureDirector
			if id=="washdown" and form=="bolt" and key=="moth_mother":
				d=await preload("res://tests/test_pairs_washdown_height.gd").mother_hall(self)
			else:
				d=await room(key)
			# Match AcademyCourse.open_prepared. Without the charged phase,
			# cast_at cannot refresh the crosshair after drawing a long pair.
			d.caster.draw_then_aim = true
			var a: Creature = d.active[0]
			# Water stays on the floor. Earn a low opening through the actual
			# support breaking or the target's own movement. Count only the
			# subsequent paid crest, starting with a fresh cell baseline.
			var tide := id=="washdown" and form=="bolt" and key in ["living_bell","moth_mother"]
			var landed := []
			if id == "steered_prop" and key == "living_bell":
				# (A lectern that walks on the floor meets the bell once it is down. In some swings it dies by its clapper as the mount gives way: another room then.)
				var down := false
				for attempt in 4:
					down = await preload("res://tests/test_pairs_washdown_height.gd").prepare(self, d, a, key, true)
					if down:
						break
					await shut(d)
					d = await room(key)
					d.caster.draw_then_aim = true
					a = d.active[0]
					await Kit.steps(self, attempt)
				if not t.check(down, "the bell is down before the lectern is called"):
					await shut(d)
					continue
			if tide:
				var prepared: bool = await preload("res://tests/test_pairs_washdown_height.gd").prepare(self,d,a,key,true)
				if not t.check(prepared and is_instance_valid(a) and a.alive,"the live target comes into reach before the paid crest"):
					await shut(d)
					continue
				d.impact_landed.connect(func(h: HitEvent, victim: Creature, part: VoxelPart, answer: Dictionary, trial: int):
					if victim==a and trial>0 and is_instance_valid(part):
						landed.append({"trial":trial,"loss":answer.get("dmg",0.0),"dv":victim.last_knock.get("dv",0.0),"at":h.point}))
			if id in LOOSE:
				await _furnish(d, id)
			var cells: int = a.visual.cell_count()
			var start := a.pos()
			var c := await cast_at(d, a, BOOK[id], form)
			if t.check(c != null, "%s %s in the room of %s" % [id, form, key]):
				var tide_trial: int = c.trial_id
				var ev: CastEvent = c.ev
				var release := a.pos() if is_instance_valid(a) else start
				t.check(ev.stroke != null and c.source == d.wizard.f and ev == d.caster.last_event
					and c.trial_id > 0 and d.projectiles.event_for(c.trial_id) == ev and c.home.room.spent(ev)
					and ev.spec.subject == GlyphBank.school_of(BOOK[id][0]) and ev.spec.payload == GlyphBank.school_of(BOOK[id][1])
					and ev.spec.form == form and (form != "bolt" or (not ev.auto_fired and ev.charged_at >= 0.0 and ev.fired_at > ev.charged_at)),
					"%s %s is the paid drawing and actual campaign release on %s" % [id, form, key])
				var told := {}
				var fast := 0.0
				for i in roundi(2.5 * HZ):
					await get_tree().physics_frame
					if is_instance_valid(c):
						told = c.told
					if not is_instance_valid(a) or not a.alive:
						break
					fast = maxf(fast, float(a.last_knock.get("dv", 0.0)))
				var left: int = a.visual.cell_count() if is_instance_valid(a) and a.alive else 0
				if tide:
					var accepted := landed.filter(func(r):return r.trial==tide_trial)
					t.check(accepted.size()==1 and float(accepted[0].loss)>0.0 and (float(accepted[0].dv)>0.0 or left==0),
						"only this paid crest supplies the creature wound and push")
				print("BEAST %-14s %-10s %-5s cells %d of %d, push %.8f m/s, cry %s, %s" % [key, id, form, cells - left, cells, fast,
					a.reactor().last_cry if is_instance_valid(a) else "-", told.keys()])
				t.check(left < cells, "%s %s takes matter off %s: %d of %d" % [id, form, key, cells - left, cells])
				t.check(fast > 0.0 or left == 0, "%s %s is felt by %s" % [id, form, key])
				if left >= cells or (fast <= 0.0 and left > 0):
					print("AIM_MISS ", key, " ", id, " ", form, " start=", start, " after_draw=", release,
						" lock=", ev.lock_point, " tip=", ev.tip, " way=", ev.aim_dir, " paid_at=", ev.charged_at, " fired_at=", ev.fired_at)
			await shut(d)


func test_small() -> void:
	await answers("alchemy_toad")


func test_large() -> void:
	await answers("living_bell")


func test_pot_heart() -> void:
	await answers("pot_heart")


func test_moth_mother() -> void:
	await answers("moth_mother")


func test_a_placed_pair_waits_under_a_great_beast() -> void:
	for row: Array in [["pot_heart", "brand", "rune"], ["pot_heart", "lifeline", "wall"], ["moth_mother", "wildfire", "rune"], ["moth_mother", "prism", "nova"]]:
		var d := await room(row[0])
		var a: Creature = d.active[0]
		var way := (d.player() - a.pos()).slide(UP).normalized()
		d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * (3.0 if row[2] == "nova" else 5.0), true)
		await Kit.steps(self, 20)
		var cells: int = a.visual.cell_count()
		var c := await cast_at(d, a, BOOK[row[1]], row[2])
		if t.check(c != null, "%s %s before %s" % [row[1], row[2], row[0]]):
			t.check(await until(4 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "%s %s reaches %s" % [row[1], row[2], row[0]])
		await shut(d)


func test_the_room_keeps_its_own_spells_and_its_own_silence() -> void:
	var d := await room("pot_heart")
	var a: Creature = d.active[0]
	t.check(await cast_at(d, a, ["M"]) == null and pairs_in(d).casts.is_empty(), "one school alone goes the room's ordinary way")
	var c := await cast_at(d, a, BOOK.wildfire, "wall")
	if t.check(c != null, "a hedge"):
		d.guide.wait = TrialGuide.STORY      # (the world stands still for a reader)
		d.guide.left = 9.0
		await Kit.steps(self, 3)
		var was: float = c.age
		await Kit.steps(self, 30)
		t.check(c.age == was, "while the room waits the hedge waits: %.2f s" % (c.age - was))
		d.guide.go()
		await Kit.steps(self, 5)
		t.check(is_instance_valid(c) and c.age > was, "and goes on with it")
	d.mystery = Node.new()                   # (a puzzle room answers to its own spells only)
	d.add_child(d.mystery)
	t.check(not pairs_in(d).live(), "a puzzle keeps the ordinary mixes")
	d.set_physics_process(false)
	await shut(d)


## The nearest thing from where he starts is a lectern, taller than its walker: it stood on the lectern's own top, found no floor and
## was gone before its first step (Steered Prop did nothing in any creature room, from there and from most places). From both ends of
## the room, with nothing but the room's own furniture, what wakes reaches the creature.
func test_the_rooms_own_furniture_walks_to_the_creature() -> void:
	for row: Array in [["alchemy_toad", 0.0], ["lantern_eater", 0.0], ["open_tome", 0.0], ["alchemy_toad", 2.0], ["pot_heart", 2.0]]:
		var d := await room(row[0])
		d.caster.draw_then_aim = true
		var a: Creature = d.active[0]
		if float(row[1]) > 0.0:
			var way := (a.pos() - d.player()).slide(UP)
			d.wizard.f.teleport(d.wizard.f.torso.global_position.slide(UP) + way.normalized().cross(UP) * float(row[1]) + way * 0.25, true)
			await Kit.steps(self, 20)
		var cells: int = a.visual.cell_count()
		var c := await cast_at(d, a, BOOK.steered_prop)
		if t.check(c != null and not c.walkers.is_empty(), "%s: something of the room wakes" % row[0]):
			var w: Node3D = c.walkers[0]
			t.check(w.global_position.y < 1.0, "%s: it stands on the floor, %.2f m" % [row[0], w.global_position.y])
			t.check(await until(4 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "%s, %.0f m aside: it walks there and takes matter off it" % row)
		await shut(d)
