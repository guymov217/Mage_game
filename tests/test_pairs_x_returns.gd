extends "res://tests/pair_attacker_kit.gd"
## Verify the different meanings of a paid sleeve in a creature room.
## The contacts use Director.strike and the normal queue, never a spell callback.


func _x_armed(d: CreatureDirector, c: Node, watch: Dictionary, id: String) -> bool:
	return t.check(not watch.is_empty(), id + " tracked in the direct sweep") \
		and _paid_sweep(watch, d.caster, c, id + " coat") \
		and t.check(c.lasting and c.coat > 0.0 and c.struck.is_empty(), id + " paid and armed before contact")


func _x_return(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var watch := _watch_sweep(pairs_in(d), d.caster, a, id, "imbue")
	var c := await coat_in_room(d, a, BOOK[id])
	if not _x_armed(d, c, watch, id):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var key := a.get_instance_id()
	var axis := a.brain.gaze_axis().slide(UP).normalized()
	f.teleport(a.pos().slide(UP) + axis * 1.08, true)
	await Kit.steps(self, 3)
	t.check(c.brushes(a, d.player(), 1.8) != null, id + " in reach")
	f.untouchable = false
	d.strike(a, "earth", 0.4)
	d.yard.hits.drain()
	t.check(c.coat <= 0.0 and c.struck.is_empty() and not notes.has("paid_off"), id + " consumed before reply")
	var hit := await until(HZ, func(): return _sweep_loss(watch, a))
	t.check(hit and watch.struck.has(key), "%s needs a matching physical hit and lost creature cells, saw %s" % [id, notes.keys()])
	match id:
		"glint":
			t.check(notes.has("caught") and notes.has("cut") and notes.has("plane"), "the returning blade projects a plane")
		"shutter":
			t.check(notes.has("grip") and notes.has("closed") and int(notes.get("opened", 0)) == 1 and not notes.has("dimmed"), "one real shutter flash")
		"glitter_wake":
			t.check(is_instance_valid(c) and c.lanes.any(func(row): return row.kind == "imbue"), "glitter remains in the lane of the hit")
	print("BEAST-IMBUE ", id, " cells ", watch.lost, " ", notes.keys())
	await shut(d)


func test_glint_replies_to_the_attacker_and_projects_a_plane() -> void:
	await _x_return("glint")
	await coat_reply("glint")
	await coat_reply("glint", "gone")


func test_shutter_bursts_on_a_live_contact() -> void:
	await _x_return("shutter")


func test_glitter_answers_the_attacker_and_leaves_a_lane() -> void:
	await _x_return("glitter_wake")
	await coat_reply("glitter_wake")


func test_thermal_lifts_the_wearer_without_a_creature_hit() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var watch := _watch_sweep(pairs_in(d), d.caster, a, "thermal", "imbue")
	var c := await coat_in_room(d, a, BOOK.thermal)
	if _x_armed(d, c, watch, "thermal"):
		var notes: Dictionary = c.told
		var y := f.torso.global_position.y
		var rise := await until(HZ * 4, func(): return notes.get("soared") == f and f.torso.global_position.y > y + 0.10)
		t.check(notes.has("chimney") and rise, "a paid current physically lifted its owner, saw %s" % [notes.keys()])
		t.check(watch.struck.is_empty() and not notes.has("paid_off") and not notes.has("hop"), "no hostile hit from a self lift")
	await shut(d)


func test_wand_pinch_guards_the_wearer_then_frees_the_same_hand() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := d.wizard
	var side := w.wand_side()
	var wand := w.held_wand()
	var watch := _watch_sweep(pairs_in(d), d.caster, a, "wand_pinch", "imbue")
	var c := await coat_in_room(d, a, BOOK.wand_pinch)
	if _x_armed(d, c, watch, "wand_pinch") and t.check(is_instance_valid(wand) and c.told.get("lacquer") == wand, "lacquer on a real wand"):
		w.f.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		t.check(c.told.get("shed") == wand and w.f.fixed_hand[side] and w.f.release(side) == null and w.held_wand() == wand, "a hit leaves the guarded wand secure")
		c.retire()
		t.check(not w.f.fixed_hand[side] and not w.f.has_meta(&"pinch_lacquer") and w.held_wand() == wand and wand.holder == w.f, "retirement frees the same hand without dropping the weapon")
		t.check(watch.struck.is_empty() and not watch.affected, "no retaliatory wound from lacquer")
	await shut(d)


func test_surgical_scores_a_live_creature_with_a_short_wand_sweep() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := d.wizard
	var watch := _watch_sweep(pairs_in(d), d.caster, a, "surgical", "imbue")
	var c := await coat_in_room(d, a, BOOK.surgical)
	if _x_armed(d, c, watch, "surgical"):
		var notes: Dictionary = c.told
		var hand: VoxelPart = c.casting_arm()
		if t.check(is_instance_valid(hand), "intact casting arm"):
			# The second body has to enter the physics space before the
			# crossing. The reader still measures both ends of the real tip.
			var axis := hand.global_position.direction_to(w.tip())
			var side := axis.cross(UP).normalized()
			if side.is_zero_approx():
				side = Vector3.RIGHT
			var target := d.spawn("alchemy_toad", w.tip() + side * 0.62)
			if t.check(is_instance_valid(target) and target != a, "a new target at the wand"):
				var key := target.get_instance_id()
				var cells: int = target.visual.cell_count()
				var trial := int(watch.trial)
				var struck: Dictionary = c.struck
				var touched := []
				c.body_affected.connect(func(body: Fighter) -> void:
					if body == target:
						touched.append(key))
				await Kit.steps(self, 3)
				if t.check(await until(20, func(): return c.age >= c._optic_next), "the paid blade is ready"):
					var origin := w.tip()
					var way := origin.direction_to(target.pos()).slide(UP).normalized()
					var before := int(c._beam_serial)
					var sight := SpellPhysics.beam_contact(origin, origin + way * 0.64, w.f)
					var gap := origin.distance_to(sight.get("at", origin))
					var stride := clampf(gap + 0.026, 0.20, 0.58)
					var start := target.pos() - origin
					var log_tip: Vector3 = c._wand_prev
					w.f.teleport(w.f.torso.global_position + way * stride)
					var step := w.tip() - log_tip
					var contact := await until(HZ / 2, func(): return is_instance_valid(target) and target.last_spell_id == trial and target.visual.cell_count() < cells)
					var ok := contact and notes.has("score") and touched.has(key) and struck.has(key)
					if not ok:
						print("TIP relative=", start, " ray=", sight.get("fighter") == target, " gap=", gap, " step=", step, " beams=", int(c._beam_serial) - before, " hit=", struck.has(key), " trial=", trial, " affected=", touched, " notes=", notes.keys())
					t.check(ok, "the paid moving tip cuts the creature in its path")
	await shut(d)
